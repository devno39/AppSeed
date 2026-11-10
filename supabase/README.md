# Supabase

Server side of the app: Postgres (RLS + SECURITY DEFINER RPCs), Realtime, Storage,
and the edge functions below. This directory is a **template seed** — the SQL and
the edge function are canonical starting points, not a live deployment. Wire them
into the next app's own Supabase project, fill the env placeholders, and deploy.

## Edge functions

| Function | Role |
|---|---|
| `send-push/` | Push pipeline worker. Invoked by pg_cron; claims its own batch of due `push_outbox` rows through `claim_push_outbox` (002 — `FOR UPDATE SKIP LOCKED` plus the attempt/backoff bump in one statement, so overlapping runs never send a row twice), loads recipient device tokens, mints an APNs ES256 JWT (cached), builds channel-specific APNs payloads, fans out to APNs per token environment, prunes dead tokens. |
| `feedback/` | The only path between the app and the support channel. Holds the destination's credentials in env secrets, caps the body at 4KB and rate-limits per IP. Deploy with `--no-verify-jwt`: sign-in failures are worth receiving and happen before a session exists. |
| `revenuecat-webhook/` | Subscription state → `users.is_premium` / `premium_until`. The event only names whom to refresh; the state comes from `GET /v1/subscribers/{id}` (events arrive out of order, `TRANSFER` has no `app_user_id`, lifetime has no expiry). Connects with the service-role key, which is what `006_premium.sql`'s guard trigger lets through. Shared secret in `REVENUECAT_AUTH_HEADER`. |
| `revoke-apple-token/` | Account deletion for a Sign in with Apple account (Guideline 5.1.1(v)): verifies the caller's JWT, runs `delete_my_account()` as the caller, then exchanges the fresh `authorization_code` the app sends for a refresh token with an ES256 `client_secret` and revokes it at `appleid.apple.com/auth/revoke`. Delete first: a failed delete must leave the Apple link intact, or the next activation signs out an account that still exists. A failed revoke after the delete is only logged. Deploy with JWT verification on. |
| `purge-storage/` | Deletes storage objects the database marked as garbage (orphan scan + purge queue). SQL cannot delete storage objects; this function is that half. Scheduled by pg_cron, supports `{"dry_run": true}`, which changes neither storage nor the queue. |

Deploying an edge function change is mandatory before testing from iOS — local edits
do nothing until deployed.

### Secrets

Set with `supabase secrets set NAME=value`; none of them live in the repo. `SUPABASE_URL` and
`SUPABASE_SERVICE_ROLE_KEY` are provided by the platform.

| Secret | Used by | What |
|---|---|---|
| `INTERNAL_FUNCTION_SECRET` | `send-push`, `purge-storage` | Shared with the pg_cron job that calls them, sent as `x-internal-secret` (`_shared/internal_secret.ts`). Any long random string; the cron block in `005_storage_purge.sql` carries the same value. |
| `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_P8`, `APNS_TOPIC` | `send-push` | APNs auth key (`.p8` base64-encoded), team id, bundle id |
| `REVENUECAT_AUTH_HEADER` | `revenuecat-webhook` | The Authorization value configured on the RevenueCat webhook |
| `REVENUECAT_SECRET_KEY` | `revenuecat-webhook` | RevenueCat secret API key (v1) for the subscriber read. Without it the event's own expiry decides, which is wrong for out-of-order events and transfers. The entitlement id (`premium`) is a constant in the function and must match `IAPHelper`. |
| `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHANNEL_ID` | `feedback` | Support channel destination |
| `APPLE_TEAM_ID`, `APPLE_CLIENT_ID`, `APPLE_SIWA_KEY_ID`, `APPLE_SIWA_P8` | `revoke-apple-token` | Team id; the bundle id (native Sign in with Apple's `client_id`); a `.p8` key with Sign in with Apple enabled (base64-encoded) and its Key ID. One key can carry both APNs and Sign in with Apple. `SUPABASE_ANON_KEY` is platform-provided. |

**Scheduled functions check `x-internal-secret`, not just the JWT.** The anon key ships inside the
app, and the gateway's JWT check accepts it — so without the header anyone could re-send outbox
rows or trigger a purge. Even then `send-push` only sends rows `claim_push_outbox` hands it: never a
dispatched or failed row, never one still in backoff.

## Push pipeline — 4 hard rules

Every push-related change must respect all four. Each rule exists because breaking it
produced a production-grade bug in the app this seed was harvested from.

### 1. Hybrid payloads are forbidden
Never combine `aps.alert` with `content-available: 1`. iOS launches the app in
background mode and races the banner tap — a cold launch dies before the first scene
renders.
- Visible push (`apns-push-type: alert`): no `content-available`. The NSE fires via
  `mutable-content: 1`, which is enough for widget reloads.
- Silent push (`apns-push-type: background`): `content-available` required.

### 2. One event = one `push_outbox` row
Never write a silent + a visible row for the same event — delivery order is not
guaranteed, the NSE double-fires, and APNs may drop the silent one. Want a banner
**and** a widget refresh? One row: `channel='visible'` + `kinds=['SomeWidget']` — the
NSE reads `kinds` and reloads timelines.
- Review rule: two `INSERT INTO push_outbox` in one trigger → stop and question it.
- A drain coalescer can group pending rows by (recipient, channel, title key) so
  same-window visible pushes of the same kind merge.

### 3. Deploy order for new loc-keys: client first
If a trigger sends a `visible_title_key`/`visible_body_key` the installed client
doesn't have, iOS shows the RAW KEY in the banner.
- New key: xcstrings + translations → client released ("Ready for Sale") → **then**
  deploy the migration.
- Key already present in shipped versions → early deploy is safe.
- Inverse rule (the RPC exception): if the sender is a client button (an RPC the user
  taps), the migration deploys **before** the client — nobody can call the RPC without
  the button, so there is no window where an old client emits an unknown key.
- Loc-keys resolve in the **system** language, not the app's in-app language selection.

### 4. Silent push / cold-launch race
Silent pushes launch the app in the background, which races the splash. The permanent
defense (harvested as `SplashViewController.startWhenForeground()` + a SceneDelegate
fallback) holds the UI until the app is actually foregrounded:
- `handleSilentPush` must guard `currentUser == nil` (cold launch, session not loaded).
- No heavy work (realtime subscribe, multi-fetch) on background launches.
- Any change adding a silent trigger must pass this device test: trigger silent →
  wait 10s → tap the app **icon** (not a banner) → the splash must flow.

## Migration conventions

- Migrations are numbered `NNN_short_name.sql` (`001`, `002`, …) and applied via the
  Supabase SQL editor in order.
- The **latest migration body is the source of truth** for a function/trigger: always
  edit the newest copy of a definition, never an older one. When a definition changes,
  add a new numbered migration that `CREATE OR REPLACE`s it — the history stays as an
  append-only log, and the highest number wins.
- Templates live under `templates/sql/`. Copy them into the app's real migration
  sequence and renumber as needed.

| Template | Contents |
|---|---|
| `001_users.sql` | `public.users` mirror of `auth.users`, own-row RLS, `delete_my_account()`, `daily_activity` (one row per user per active UTC day) |
| `002_device_tokens_outbox.sql` | Device tokens (with their APNs `environment`) + push outbox + `claim_push_outbox` (send-push's only way in) |
| `003_app_config.sql` | Remote config table (readable signed out, no secrets), `admins` registry, `is_admin()`, admin-only writes |
| `004_storage.sql` | Private bucket + owner-scoped storage RLS |
| `005_storage_purge.sql` | Purge queue (claim/finish), orphan scan, cron wiring, `cron.job_run_details` retention |
| `006_premium.sql` | Premium columns + guard trigger (service-role writes only) |
| `007_items.sql` | Per-user collection: owner RLS, server-stamped `updated_at`, realtime publication |
| `008_paywall_declines.sql` | Paywall decline answers; write-only through `record_paywall_decline()` (`auth.uid()` server-side), no client reads |

## Rules the templates encode

Each one is here because breaking it fails *silently* — nothing crashes, the wrong thing
just quietly happens.

### Config

**`app_config` is readable signed out, all of it — so no secrets in `app_config`.** The app
reads it once, on the splash, before sign-in. A signed-in-only row is therefore invisible for a
first install's whole first session: the force-update gate never fires for the users who most
need it, and a flag switched on from the panel reads as off. Signing in is free, so such a row
hides nothing anyway. A secret belongs in an edge function's env (`003_app_config.sql`).

### Storage

**Policies OR together.** One bucket-wide `authenticated` policy cancels every narrow
policy beside it — any signed-in user can then read, overwrite and delete every object in
the bucket. Audit `pg_policy` for leftovers before trusting a narrow policy.

**The owner id goes in the object path from day one** (`profile_images/{user_id}.ext`,
`user_files/{user_id}/…`). Without it a policy has no way to tell who may delete an
object, and retrofitting the segment later means moving every existing file
(`004_storage.sql`).

**Capture file paths before the rows that name them are deleted.** After the delete
there is no way to ask who a file belonged to. `enqueue_storage_paths()` runs inside
the delete path; the orphan scan alone can only catch files whose path carries an owner
(`005_storage_purge.sql`).

A queued path can hold a new file by the time the purge runs (the same avatar path after a
png → jpg → png change). `purge-storage` therefore reads the queue only through
`claim_storage_purge` (drops paths whose object was written after they were queued) and marks it
through `finish_storage_purge` (skips rows queued again mid-run). Never read or update
`storage_purge_queue` directly from the function.

A replaced avatar is the same trap from the other side: the path is `profile_images/{user_id}.{ext}`
and the extension follows the image, so a new picture can leave the old file behind. The
`users_after_avatar_url_purge` trigger (005) queues every profile image the new `avatar_url` does not
point at.

### pg_cron

**`cron.job_run_details` is never pruned on its own.** Every run writes a row; a job every few
seconds filled a 256 MB free-tier database in months and exhausted the disk IO budget. Schedule the
3-day retention job from `005_storage_purge.sql` alongside the first cron job.

## Realtime

A table the app listens to must be in the `supabase_realtime` publication — without it
the channel subscribes happily and never fires. `007_items.sql` shows the idempotent
`alter publication` block to copy.

## Tests

`tests/000_rls_baseline_test.sql` is the regression pattern (`001_storage_purge_test.sql` uses it
for the purge queue): one transaction, a temp
`t(no, name, expected, actual)` table, `set_config('request.jwt.claims', …)` to
impersonate users, a final PASS/FAIL render, then `ROLLBACK`. Write the assertions
before a policy migration goes live — "looks right" and "denies the right rows" are
different claims.
