-- 002_daily_activity_test.sql — one row per user per active UTC day.
--
-- Usage: paste into the Supabase SQL Editor after the templates have been applied
-- (runs as postgres). One transaction, ROLLBACK at the end; synthetic user only.

begin;

create temp table t(no int, name text, expected text, actual text) on commit drop;

insert into auth.users (id) values ('dddddddd-0000-0000-0000-000000000001');
insert into public.users (user_id, display_name) values ('dddddddd-0000-0000-0000-000000000001', 'Test DAU');

update public.users set last_seen_at = '2026-01-01 08:00+00' where user_id = 'dddddddd-0000-0000-0000-000000000001';
update public.users set last_seen_at = '2026-01-01 20:00+00' where user_id = 'dddddddd-0000-0000-0000-000000000001';

insert into t values (1, 'same day writes one row', '1',
    (select count(*) from public.daily_activity where user_id = 'dddddddd-0000-0000-0000-000000000001')::text);

update public.users set last_seen_at = '2026-01-02 00:05+00' where user_id = 'dddddddd-0000-0000-0000-000000000001';

insert into t values (2, 'next UTC day adds a row', '2',
    (select count(*) from public.daily_activity where user_id = 'dddddddd-0000-0000-0000-000000000001')::text);

insert into t values (3, 'clients cannot read it', 'false',
    has_table_privilege('authenticated', 'public.daily_activity', 'select')::text);

delete from public.users where user_id = 'dddddddd-0000-0000-0000-000000000001';

insert into t values (4, 'rows go with the account', '0',
    (select count(*) from public.daily_activity where user_id = 'dddddddd-0000-0000-0000-000000000001')::text);

select no, name, expected, actual,
       case when expected is not distinct from actual then 'PASS' else '*** FAIL ***' end as result
from t order by no;

rollback;
