# Pattern: A new "completed" column defaults to now()

## Problem

You add onboarding (or any first-run flow) to an app that is already in the store, with a column
like `users.onboarding_completed_at` — `NULL` means "show onboarding". Backfilling existing rows is
not enough: **the old version is still installed and still creating accounts**, and it knows
nothing about the column. Every account it opens is `NULL`, and when that user updates, the new
version greets a months-old user with the first-run flow.

## Mechanism

Invert the default. The column defaults to `now()`, so any writer that does not know about it —
the old client, an admin insert — produces a "done" row. The new client, the only one that has an
onboarding, writes `NULL` explicitly when it creates an account:

```sql
alter table public.users alter column onboarding_completed_at set default now();
update public.users set onboarding_completed_at = now() where onboarding_completed_at is null;
```

Run it **before** the new version ships and never again — once the new client is out, the
`update` would also erase its new accounts' `NULL`.

The same shape fits any per-user "has seen X" flag introduced after launch: the default describes
the clients that cannot set it.

## When it does not apply

A first release has no older client: a plain `NULL` default is fine. The seed's onboarding
equivalent (`SetupFlow`) tracks completion on the device (`has_completed_setup`) and needs none
of this until it moves to the server.
