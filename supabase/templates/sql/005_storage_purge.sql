-- 005_storage_purge.sql — orphan storage sweep + delete-before-you-lose-the-owner queue.
-- Template. Copy into the app's migration sequence. Requires 004_storage.sql.
--
-- Two mechanisms, because one is not enough:
--
--   1. Orphan sweep — objects whose owner row is gone. Only works when the path
--      carries the owner id (see 004). Runs on a schedule, ignores fresh files.
--
--   2. Purge queue — the row that names the file is about to be deleted, so the
--      path is captured BEFORE the delete. Once the row is gone nobody can ask
--      who the file belonged to; asking afterwards is already too late.
--
-- SQL cannot delete storage objects, so both feed the purge-storage edge function,
-- which does the actual removal with the service-role key.

begin;

-- =====================================================
-- Queue — RLS on with no policies: no client role can read or write it.
-- Reachable only by service_role (bypasses RLS) and SECURITY DEFINER functions.
-- =====================================================
create table if not exists public.storage_purge_queue (
    id          bigserial primary key,
    path        text not null unique,
    enqueued_at timestamptz not null default now(),
    purged_at   timestamptz
);

create index if not exists idx_storage_purge_queue_pending
    on public.storage_purge_queue (id) where purged_at is null;

alter table public.storage_purge_queue enable row level security;
revoke all on public.storage_purge_queue from public, anon, authenticated;

-- =====================================================
-- enqueue_storage_paths — call this from any delete path, before the delete
-- =====================================================
create or replace function public.enqueue_storage_paths(p_paths text[])
returns void
language sql
security definer
set search_path = pg_catalog, public
as $$
    insert into public.storage_purge_queue (path)
    select distinct unnest(p_paths)
    where p_paths is not null
    -- A path can come back (png → jpg → png): queued again, it waits again, even if purged before.
    on conflict (path) do update set enqueued_at = now(), purged_at = null;
$$;
revoke all on function public.enqueue_storage_paths(text[]) from public, anon, authenticated;

-- =====================================================
-- claim_storage_purge / finish_storage_purge — purge-storage reads and marks the
-- queue only through these.
-- claim first drops paths rewritten AFTER they were queued: the same path can hold
-- a new, live file by the time the purge runs, and that file must not go.
-- finish marks only rows whose enqueued_at is still the one claimed: a row queued
-- again while its batch was being deleted keeps waiting for the next run.
-- A dry run reads the same set and leaves the queue as it is.
-- =====================================================
drop function if exists public.claim_storage_purge(integer);
create or replace function public.claim_storage_purge(p_limit integer, p_dry_run boolean default false)
returns table (id bigint, path text, enqueued_at timestamptz)
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
#variable_conflict use_column
begin
    if not p_dry_run then
        delete from public.storage_purge_queue q
        using storage.objects o
        where q.purged_at is null
          and o.bucket_id = 'avatars'
          and o.name = q.path
          and o.updated_at > q.enqueued_at;
    end if;

    return query
    select q.id, q.path, q.enqueued_at from public.storage_purge_queue q
    where q.purged_at is null
      and not exists (
          select 1 from storage.objects o
          where o.bucket_id = 'avatars' and o.name = q.path and o.updated_at > q.enqueued_at
      )
    order by q.id
    limit p_limit;
end;
$$;

create or replace function public.finish_storage_purge(p_ids bigint[], p_enqueued_at timestamptz[])
returns void
language sql
security definer
set search_path = pg_catalog, public
as $$
    update public.storage_purge_queue q
    set purged_at = now()
    from unnest(p_ids, p_enqueued_at) as c(id, enqueued_at)
    where q.id = c.id and q.enqueued_at = c.enqueued_at;
$$;

alter function public.claim_storage_purge(integer, boolean) owner to postgres;
alter function public.finish_storage_purge(bigint[], timestamptz[]) owner to postgres;
revoke all on function public.claim_storage_purge(integer, boolean) from public, anon, authenticated;
revoke all on function public.finish_storage_purge(bigint[], timestamptz[]) from public, anon, authenticated;
grant execute on function public.claim_storage_purge(integer, boolean) to service_role;
grant execute on function public.finish_storage_purge(bigint[], timestamptz[]) to service_role;

-- =====================================================
-- list_orphan_storage_objects — files whose owner no longer exists
-- The empty-users guard is the safety catch: if the users table is empty
-- (restore in progress, wrong database) every file would look orphaned.
-- =====================================================
create or replace function public.list_orphan_storage_objects(p_min_age_hours integer default 24)
returns table(name text)
language plpgsql
stable security definer
set search_path = pg_catalog, public, storage
as $$
declare
    v_cutoff timestamptz := now() - make_interval(hours => greatest(p_min_age_hours, 1));
begin
    if not exists (select 1 from public.users) then
        raise warning 'list_orphan_storage_objects: users table is empty, returning nothing';
        return;
    end if;

    return query
    select o.name
    from storage.objects o
    where o.bucket_id = 'avatars'
      and o.created_at < v_cutoff
      and (
            -- profile_images/{user_id}.{ext}
            (o.name like 'profile_images/%'
             and not exists (
                   select 1 from public.users u
                   where lower(u.user_id::text) = lower(split_part(split_part(o.name, '/', 2), '.', 1))))

            -- user_files/{user_id}/…
         or (o.name like 'user_files/%'
             and not exists (
                   select 1 from public.users u
                   where lower(u.user_id::text) = lower(split_part(o.name, '/', 2))))
      );
end;
$$;

alter function public.list_orphan_storage_objects(integer) owner to postgres;
revoke all on function public.list_orphan_storage_objects(integer) from public, anon, authenticated;
grant execute on function public.list_orphan_storage_objects(integer) to service_role;

-- =====================================================
-- queue_replaced_profile_images — avatar_url changed: queue every profile image of
-- this user the new URL does not point at.
-- The avatar is upserted to profile_images/{user_id}.{ext}, but the extension follows
-- the image (png with alpha, else jpeg), so a new picture can leave the old file
-- behind. Removing the picture queues them all. The kept path leaves the queue, and
-- claim_storage_purge protects a path that was written again after it was queued.
-- avatar_url is a signed URL: …/object/sign/avatars/<path>?token=…
-- =====================================================
create or replace function public.queue_replaced_profile_images()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
    v_kept text := split_part(split_part(coalesce(NEW.avatar_url, ''), '/avatars/', 2), '?', 1);
begin
    perform public.enqueue_storage_paths(
        array(
            select o.name from storage.objects o
            where o.bucket_id = 'avatars'
              and o.name like 'profile_images/' || NEW.user_id::text || '.%'
              and o.name <> v_kept
        )
    );

    delete from public.storage_purge_queue where path = v_kept and purged_at is null;
    return NEW;
exception when others then
    -- Cleanup must never fail the user's own profile write.
    raise warning 'queue_replaced_profile_images: %', sqlerrm;
    return NEW;
end;
$$;

alter function public.queue_replaced_profile_images() owner to postgres;
revoke all on function public.queue_replaced_profile_images() from public, anon, authenticated;

drop trigger if exists users_after_avatar_url_purge on public.users;
create trigger users_after_avatar_url_purge
    after update of avatar_url on public.users
    for each row
    when (OLD.avatar_url is distinct from NEW.avatar_url)
    execute function public.queue_replaced_profile_images();

-- =====================================================
-- delete_my_account — 001's body plus the enqueue step.
-- Replaced here rather than edited in 001: the newest definition of a function is
-- the source of truth, and 001 must stay runnable on its own.
-- =====================================================
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare
    uid uuid := auth.uid();
begin
    if uid is null then
        raise exception 'not authenticated';
    end if;

    -- Capture this account's files while the rows that name them still exist.
    perform public.enqueue_storage_paths(
        array(
            select o.name from storage.objects o
            where o.bucket_id = 'avatars'
              and (o.name like 'profile_images/' || uid::text || '.%'
                or o.name like 'user_files/' || uid::text || '/%')
        )
    );

    -- Delete app-owned public rows first. Add per-app tables here.
    delete from public.users where user_id = uid;

    -- Remove the auth identity last — cascades to anything still referencing it.
    delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;

commit;

-- =====================================================
-- Scheduling (run once, in the SQL editor)
-- =====================================================
-- Needs the pg_cron and pg_net extensions, plus the function's own URL, the
-- service-role key and INTERNAL_FUNCTION_SECRET (the same value set with
-- `supabase secrets set`). Keep both out of migrations — paste them here manually.
-- Without the x-internal-secret header the function answers 403: the anon key ships
-- inside the app, so the gateway's JWT check alone would let anyone trigger a purge.
--
--   select cron.schedule(
--     'purge-storage-daily', '17 3 * * *',
--     $$ select net.http_post(
--          url     := 'https://<project-ref>.supabase.co/functions/v1/purge-storage',
--          headers := jsonb_build_object(
--                       'Content-Type', 'application/json',
--                       'Authorization', 'Bearer <service-role-key>',
--                       'x-internal-secret', '<internal-function-secret>'),
--          body    := '{}'::jsonb) $$);
--
-- pg_cron logs every run into cron.job_run_details and nothing prunes it. A job every
-- few seconds (a push drain) grows it by hundreds of MB and burns the disk IO budget;
-- keep three days, enough to read a failing job's errors:
--
--   select cron.schedule(
--     'purge-cron-log', '15 3 * * *',
--     $$ delete from cron.job_run_details where end_time < now() - interval '3 days' $$);
--
-- Dry run first — it deletes nothing and reports what it would remove:
--   curl -X POST .../functions/v1/purge-storage -H 'x-internal-secret: <internal-function-secret>' -d '{"dry_run": true}'
