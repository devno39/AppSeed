-- 008_paywall_declines.sql — "what held you back?" answers from the paywall.
-- Template. Copy into the app's migration sequence.
--
-- Why this exists: the reason sheet after the third paywall close is the cheapest
-- pricing research an app gets. RevenueCat keeps the answer beside revenue
-- (customer attribute paywall_decline_reason); this table keeps it beside storefront
-- and app version, so it can be sliced with plain SQL.
--
-- The client never touches the table: the only way in is record_paywall_decline(),
-- which takes the user from auth.uid() itself — nobody can answer for someone else.
--
-- Deploy order: before the client. A missing RPC makes the answer disappear silently
-- (the client call is fire-and-forget).

begin;

-- =====================================================
-- Table
-- =====================================================
create table if not exists public.paywall_declines (
    id          bigint generated always as identity primary key,
    user_id     uuid not null references public.users (user_id) on delete cascade,
    -- Must match PaywallDeclineReason's raw values.
    reason      text not null check (reason in ('price', 'try_first', 'just_looking')),
    storefront  text,
    app_version text,
    created_at  timestamptz not null default now()
);

create index if not exists idx_paywall_declines_created
    on public.paywall_declines (created_at);

-- RLS on, no policies: the client neither reads nor writes.
alter table public.paywall_declines enable row level security;
revoke all on public.paywall_declines from anon, authenticated;

-- =====================================================
-- record_paywall_decline
-- =====================================================
create or replace function public.record_paywall_decline(
    p_reason      text,
    p_storefront  text default null,
    p_app_version text default null
)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
    if auth.uid() is null then
        raise exception 'not authenticated';
    end if;

    insert into public.paywall_declines (user_id, reason, storefront, app_version)
    values (auth.uid(), p_reason, p_storefront, p_app_version);
end $$;

revoke all on function public.record_paywall_decline(text, text, text) from public, anon;
grant execute on function public.record_paywall_decline(text, text, text) to authenticated;

commit;

-- Verification:
--   A) Distribution:
--      select reason, count(*) from public.paywall_declines group by 1 order by 2 desc;
--
--   B) By storefront:
--      select storefront, reason, count(*) from public.paywall_declines group by 1, 2 order by 1, 3 desc;
--
--   C) The client cannot read the table (permission denied):
--      set role authenticated;
--      select * from public.paywall_declines;
--      reset role;
