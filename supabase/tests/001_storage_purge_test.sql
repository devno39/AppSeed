-- 001_storage_purge_test.sql — the purge queue must never delete a live file.
--
-- Usage: paste into the Supabase SQL Editor after the templates have been applied
-- (runs as postgres). One transaction, ROLLBACK at the end; synthetic paths only.
-- Same pattern as 000_rls_baseline_test.sql.
--
-- now() is fixed for the whole transaction, so every "before/after" below is an
-- explicit offset from it.

begin;

create temp table t(no int, name text, expected text, actual text) on commit drop;

-- =====================================================
-- claim_storage_purge — a path rewritten after it was queued is dropped, not claimed
-- =====================================================
insert into storage.objects (bucket_id, name, created_at, updated_at) values
    ('avatars', 'user_files/test-purge/rewritten.png', now() - interval '3 hours', now()),
    ('avatars', 'user_files/test-purge/stale.png',     now() - interval '3 hours', now() - interval '2 hours');

insert into public.storage_purge_queue (path, enqueued_at) values
    ('user_files/test-purge/rewritten.png', now() - interval '1 hour'),
    ('user_files/test-purge/stale.png',     now() - interval '1 hour'),
    ('user_files/test-purge/gone.png',      now() - interval '1 hour');

insert into t values (12, 'dry run lists what a claim would', '2',
    (select count(*) from public.claim_storage_purge(500, true) where path like 'user_files/test-purge/%')::text);

insert into t values (13, 'dry run leaves the queue alone', '1',
    (select count(*) from public.storage_purge_queue where path = 'user_files/test-purge/rewritten.png')::text);

create temp table claimed on commit drop as
    select * from public.claim_storage_purge(500) where path like 'user_files/test-purge/%';

insert into t values (1, 'rewritten path is not claimed', '0',
    (select count(*) from claimed where path = 'user_files/test-purge/rewritten.png')::text);

insert into t values (2, 'rewritten path leaves the queue', '0',
    (select count(*) from public.storage_purge_queue where path = 'user_files/test-purge/rewritten.png')::text);

insert into t values (3, 'stale and missing paths are claimed', '2',
    (select count(*) from claimed)::text);

-- =====================================================
-- finish_storage_purge — a row queued again mid-run keeps waiting
-- =====================================================
select public.enqueue_storage_paths(array['user_files/test-purge/stale.png']);

select public.finish_storage_purge(
    array(select id from claimed order by id),
    array(select enqueued_at from claimed order by id));

insert into t values (4, 're-queued row is not marked purged', 'null',
    coalesce((select purged_at::text from public.storage_purge_queue where path = 'user_files/test-purge/stale.png'), 'null'));

insert into t values (5, 'untouched claimed row is marked purged', 'true',
    (select (purged_at is not null)::text from public.storage_purge_queue where path = 'user_files/test-purge/gone.png'));

-- =====================================================
-- enqueue_storage_paths — a purged path that comes back waits again
-- =====================================================
select public.enqueue_storage_paths(array['user_files/test-purge/gone.png']);

insert into t values (6, 'purged path queued again is pending', 'null',
    coalesce((select purged_at::text from public.storage_purge_queue where path = 'user_files/test-purge/gone.png'), 'null'));

-- =====================================================
-- avatar_url change — the other extension is queued, the kept file is not
-- =====================================================
insert into auth.users (id) values ('aaaaaaaa-0000-0000-0000-000000000002');
insert into public.users (user_id, display_name, avatar_url) values
    ('aaaaaaaa-0000-0000-0000-000000000002', 'Test Avatar', null);

insert into storage.objects (bucket_id, name, created_at, updated_at) values
    ('avatars', 'profile_images/aaaaaaaa-0000-0000-0000-000000000002.png', now() - interval '2 hours', now() - interval '2 hours'),
    ('avatars', 'profile_images/aaaaaaaa-0000-0000-0000-000000000002.jpg', now(), now());

update public.users
set avatar_url = 'https://example.supabase.co/storage/v1/object/sign/avatars/profile_images/aaaaaaaa-0000-0000-0000-000000000002.jpg?token=x'
where user_id = 'aaaaaaaa-0000-0000-0000-000000000002';

insert into t values (9, 'replaced extension is queued', '1',
    (select count(*) from public.storage_purge_queue
     where path = 'profile_images/aaaaaaaa-0000-0000-0000-000000000002.png' and purged_at is null)::text);

insert into t values (10, 'kept file is not queued', '0',
    (select count(*) from public.storage_purge_queue
     where path = 'profile_images/aaaaaaaa-0000-0000-0000-000000000002.jpg')::text);

update public.users set avatar_url = null where user_id = 'aaaaaaaa-0000-0000-0000-000000000002';

insert into t values (11, 'removed picture queues every profile image', '2',
    (select count(*) from public.storage_purge_queue
     where path like 'profile_images/aaaaaaaa-0000-0000-0000-000000000002.%' and purged_at is null)::text);

-- =====================================================
-- Privileges — only service_role drives the queue
-- =====================================================
insert into t values (7, 'authenticated cannot claim', 'false',
    has_function_privilege('authenticated', 'public.claim_storage_purge(integer, boolean)', 'execute')::text);

insert into t values (8, 'anon cannot finish', 'false',
    has_function_privilege('anon', 'public.finish_storage_purge(bigint[], timestamptz[])', 'execute')::text);

-- =====================================================
-- Results
-- =====================================================
select no, name, expected, actual,
       case when expected is not distinct from actual then 'PASS' else '*** FAIL ***' end as result
from t order by no;

rollback;
