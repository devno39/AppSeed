-- 002_device_tokens_outbox.sql — APNs device tokens + the push outbox the edge
-- function drains. Template. Copy into the app's migration sequence.

-- =====================================================
-- device_tokens
-- The APNs token is the natural key: it is globally unique per app install, so it
-- is the PRIMARY KEY. Re-registration from the same device upserts the same row
-- (client upsert conflicts on the token PK); a different account signing in on the
-- same device flips user_id to the new owner. This subsumes the (user_id, token)
-- uniqueness — a token can only ever exist in one row.
-- =====================================================
create table if not exists public.device_tokens (
    token       text primary key,
    user_id     uuid not null references public.users (user_id) on delete cascade,
    platform    text not null default 'ios',
    environment text not null default 'production',
    updated_at  timestamptz not null default now()
);

-- The APNs host the token belongs to. A sandbox token sent to the production host (or the other
-- way round) gets 400 BadDeviceToken, which send-push treats as dead and deletes. The client reads
-- it from the provisioning profile's aps-environment, never from the build configuration.
-- Add the column before shipping a client that writes it: PostgREST rejects an unknown column,
-- and the fire-and-forget token upsert would fail silently.
alter table public.device_tokens add column if not exists environment text not null default 'production';
alter table public.device_tokens drop constraint if exists device_tokens_environment_check;
alter table public.device_tokens add constraint device_tokens_environment_check
    check (environment in ('sandbox', 'production'));

create index if not exists device_tokens_user_id_idx on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;

drop policy if exists device_tokens_select_own on public.device_tokens;
create policy device_tokens_select_own on public.device_tokens
    for select using (auth.uid() = user_id);

drop policy if exists device_tokens_insert_own on public.device_tokens;
create policy device_tokens_insert_own on public.device_tokens
    for insert with check (auth.uid() = user_id);

drop policy if exists device_tokens_update_own on public.device_tokens;
create policy device_tokens_update_own on public.device_tokens
    for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists device_tokens_delete_own on public.device_tokens;
create policy device_tokens_delete_own on public.device_tokens
    for delete using (auth.uid() = user_id);

-- Sign-out invalidation. The client deletes its own rows directly under the
-- delete-own RLS policy (SupabaseDatabaseHelper.delete on user_id); no RPC needed.
-- Run it BEFORE auth.signOut() so auth.uid() still resolves.

-- =====================================================
-- push_outbox
-- One row = one event (hard rule #2). channel decides the APNs push type; kinds
-- tells the NSE which widget timelines to reload. loc-key columns carry only keys +
-- args — never rendered strings — so no user data lives in the payload.
-- =====================================================
create table if not exists public.push_outbox (
    id                bigint generated always as identity primary key,
    recipient_user_id uuid not null references public.users (user_id) on delete cascade,
    channel           text not null check (channel in ('visible', 'silent')),
    kinds             text[] not null default '{}',
    visible_title_key text,
    visible_body_key  text,
    visible_loc_args  jsonb,
    created_at        timestamptz not null default now(),
    attempts          int not null default 0,
    next_attempt_at   timestamptz not null default now(),
    dispatched_at     timestamptz,
    failed_at         timestamptz,
    last_error        text
);

-- Drain query index: pending = not dispatched, not failed, attempt window open.
create index if not exists push_outbox_pending_idx
    on public.push_outbox (next_attempt_at)
    where dispatched_at is null and failed_at is null;

-- push_outbox is written only by triggers / SECURITY DEFINER functions and drained
-- only by the service-role edge function — no direct client access. RLS on with no
-- policies = deny all for anon/authenticated.
alter table public.push_outbox enable row level security;

-- =====================================================
-- claim_push_outbox — send-push takes its batch only through this.
-- One statement locks the due rows (SKIP LOCKED) and moves their attempt window forward, so
-- overlapping runs never get the same row and a row in backoff is not due, whoever asks.
-- The bump lands before the send: a run that dies mid-send leaves the row waiting out its
-- backoff (30 s doubling, max 300 s) instead of hot-looping.
-- =====================================================
create or replace function public.claim_push_outbox(p_limit integer)
returns setof public.push_outbox
language sql
security definer
set search_path = pg_catalog, public
as $$
    with due as (
        select id from public.push_outbox
        where dispatched_at is null and failed_at is null and next_attempt_at <= now()
        order by next_attempt_at
        limit p_limit
        for update skip locked
    )
    update public.push_outbox o
    set attempts = o.attempts + 1,
        next_attempt_at = now() + make_interval(secs => least(300, 30 * power(2, o.attempts)))
    from due
    where o.id = due.id
    returning o.*;
$$;

alter function public.claim_push_outbox(integer) owner to postgres;
revoke all on function public.claim_push_outbox(integer) from public, anon, authenticated;
grant execute on function public.claim_push_outbox(integer) to service_role;

-- =====================================================
-- Example: AFTER INSERT trigger that enqueues one visible push (hard rule #2:
-- exactly one push_outbox row per event — never a silent + a visible row for the
-- same event). Commented out; adapt the source table + loc-keys per app, then have
-- pg_cron invoke the send-push edge function (it claims due rows itself), passing the
-- x-internal-secret header (INTERNAL_FUNCTION_SECRET) — see 005's cron block.
-- =====================================================
-- create or replace function public.enqueue_example_push()
-- returns trigger
-- language plpgsql
-- security definer
-- set search_path = public
-- as $$
-- begin
--     insert into public.push_outbox (
--         recipient_user_id, channel, kinds, visible_title_key, visible_body_key, visible_loc_args
--     ) values (
--         NEW.recipient_user_id,           -- who receives it
--         'visible',                       -- ONE row — banner + widget refresh together
--         array['DemoWidget'],             -- NSE reloads these timelines
--         'push.example.title',            -- client must ship this loc-key first (hard rule #3)
--         'push.example.body',
--         to_jsonb(array[NEW.some_arg]::text[])
--     );
--     return NEW;
-- end;
-- $$;
--
-- create trigger example_after_insert
--     after insert on public.some_source_table
--     for each row execute function public.enqueue_example_push();
