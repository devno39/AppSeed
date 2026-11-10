# Pattern: pg_cron's run log needs its own retention job

## Problem

`pg_cron` records every run in `cron.job_run_details` (an insert at start, an update at the end)
and **nothing ever deletes those rows**. With a push drain every 10 seconds, CoupleOS reached
1.43 M rows / 235 MB in under six months — almost all of a free-tier 256 MB database. Autovacuum
and the dashboard's Cron page scanned the table constantly, the project hit its Disk IO budget,
and the whole backend slowed to a crawl. Nothing in the app pointed at the cause.

## Mechanism

Schedule the cleanup together with the first cron job, not after the alarm:

```sql
select cron.schedule(
  'purge-cron-log', '15 3 * * *',
  $$ delete from cron.job_run_details where end_time < now() - interval '3 days' $$);
```

Three days is enough to read a failing job's errors and keeps a 10-second job at ~50 K rows. If
the table is already huge, `truncate cron.job_run_details;` once — a big `delete` is itself the IO
spike you are trying to avoid.

Related habits: no high-frequency cron unless something actually needs it, and check
`select pg_size_pretty(pg_total_relation_size('cron.job_run_details'));` when the disk budget
warning arrives.

## Where it lives

`supabase/templates/sql/005_storage_purge.sql` → Scheduling (with the seed's only other cron job),
`supabase/README.md` → pg_cron.
