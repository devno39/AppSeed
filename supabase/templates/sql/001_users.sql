-- 001_users.sql — public.users mirror of auth.users + own-row RLS + account deletion RPC.
-- Template. Copy into the app's migration sequence and adjust columns to the app's User model.

-- =====================================================
-- Table
-- =====================================================
create table if not exists public.users (
    user_id       uuid primary key references auth.users (id) on delete cascade,
    email         text,
    display_name  text,
    avatar_url    text,
    birth_date    date,
    created_at    timestamptz not null default now(),
    last_login_at timestamptz,
    last_seen_at  timestamptz
);

-- =====================================================
-- Row Level Security — own row only
-- =====================================================
alter table public.users enable row level security;

drop policy if exists users_select_own on public.users;
create policy users_select_own on public.users
    for select using (auth.uid() = user_id);

drop policy if exists users_insert_own on public.users;
create policy users_insert_own on public.users
    for insert with check (auth.uid() = user_id);

drop policy if exists users_update_own on public.users;
create policy users_update_own on public.users
    for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- =====================================================
-- delete_my_account() — SECURITY DEFINER account deletion
-- Deletes the caller's public rows, then the auth user. Runs as definer so it can
-- reach auth.users; the WHERE clause is pinned to auth.uid() so a caller can only
-- ever delete themselves. FK cascades from auth.users clean up any child rows that
-- reference user_id (e.g. device_tokens).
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

    -- Delete app-owned public rows first. Add per-app tables here.
    delete from public.users where user_id = uid;

    -- Remove the auth identity last — cascades to anything still referencing it.
    delete from auth.users where id = uid;
end;
$$;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;

-- =====================================================
-- daily_activity — one row per user per active day (DAU)
-- users.last_seen_at is overwritten on every foreground, so past days are lost; this
-- keeps them. The trigger fires only when the UTC day changes (WHEN), so it costs one
-- insert per user per day. No client code: UserSessionManager.updateLastSeen already
-- writes last_seen_at. Reads are service_role / SQL editor only: RLS on, no policy.
-- Rows go with the account (cascade) — they are personal data.
-- =====================================================
create table if not exists public.daily_activity (
    user_id uuid not null references public.users (user_id) on delete cascade,
    day     date not null,
    primary key (user_id, day)
);

alter table public.daily_activity enable row level security;
revoke all on public.daily_activity from public, anon, authenticated;

create or replace function public.record_daily_activity()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
    insert into public.daily_activity (user_id, day)
    values (NEW.user_id, (NEW.last_seen_at at time zone 'UTC')::date)
    on conflict do nothing;
    return null;
exception when others then
    -- Measurement must never fail the user's own row write.
    return null;
end;
$$;

alter function public.record_daily_activity() owner to postgres;
revoke all on function public.record_daily_activity() from public, anon, authenticated;

drop trigger if exists users_record_daily_activity on public.users;
create trigger users_record_daily_activity
    after update of last_seen_at on public.users
    for each row
    when (NEW.last_seen_at is not null
          and (OLD.last_seen_at is null
               or (OLD.last_seen_at at time zone 'UTC')::date <> (NEW.last_seen_at at time zone 'UTC')::date))
    execute function public.record_daily_activity();

-- Daily active users, last two weeks:
--   select day, count(*) from public.daily_activity group by 1 order by 1 desc limit 14;
