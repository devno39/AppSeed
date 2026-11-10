# Pattern: The splash's config read decides the whole first session

## Problem

Remote config is read once, on the splash, before sign-in — it has to be, because the
force-update gate must run for users who cannot get past login. If any row is readable only
when signed in, a **first install never sees it for its entire first session**: the read
happened signed out and nothing reads again. In CoupleOS this shipped twice:

1. The table was `authenticated`-only: the force-update gate never fired on signed-out
   devices, and a panel-switched lifetime offer read as off for every new user — App Review
   included, which rejected the build (Guideline 2.1(b)).
2. The fix opened two keys to `anon`. The third was still signed-in-only: the demo code App
   Review was given in the notes lived there, so on a fresh install it read as invalid, and
   limits fell back to the client's defaults for the first session.

## Mechanism

- **Make the whole table readable signed out** (`for select to anon, authenticated using
  (true)`) and adopt the rule that makes that safe: **no secrets in the config table.** Signing
  in is free, so a signed-in-only row was never hiding anything from an attacker — only from new
  users. Secrets live in edge-function env.
- Do not gate rows one by one (`is_public`): each new key is one more chance to forget it.
- If the one read fails (offline launch), read again on the next foreground. Keep it to a
  retry-on-failure flag so a cold launch does not fetch twice.

## Where it lives

`supabase/templates/sql/003_app_config.sql`, `SupabaseAppConfigHelper` (`fetchAll`,
`retryIfFailed`), `SplashViewModel.checkUpdate`. Test: fresh install, stay signed out, flip a
flag in the panel, relaunch — the flag must be visible before you sign in.
