# Helpers

Cross-cutting utilities and integrations: Supabase backend, the App Group bridge to
widgets, push, IAP, theming, localization, and general helpers. Full standards live in
the root `CLAUDE.md`.

## Layout

```
Helpers/
├── Supabase/                # Primary backend
│   ├── SupabaseManager.swift        # configured SupabaseClient
│   ├── Auth/                        # Apple Sign-In → Supabase token exchange
│   │   ├── SupabaseAppleSignInService.swift
│   │   ├── SupabaseAppleAuthorizationDelegate.swift
│   │   ├── AppleReauthorizationDelegate.swift   # authorizationCode only, for the revoke at deletion
│   │   ├── SupabaseAppleSignInError.swift
│   │   └── NonceGenerator.swift
│   ├── Database/                    # SupabaseDatabaseHelper, SupabaseAppConfigHelper (min-version gate), SupabaseDatabaseErrorMapper
│   └── Storage/                     # SupabaseStorageHelper (avatars bucket, per-image PNG/JPEG, upload retry + deadline)
├── Firebase/                # Shelf — kept, wire only if needed
│   ├── Firestore/                   # FirestoreHelper
│   └── RemoteConfig/                # RemoteConfigHelper, RemoteConfigCacher, RemoteConfigKeys
├── AppGroup/                # Widget ↔ app shared state
│   ├── AppGroupStorage.swift        # atomic vintage-UUID writes, freshness/session guards, wipe
│   ├── DemoWidgetMetadata.swift     # example snapshot struct
│   └── PendingSharedItem.swift      # share-extension → app handoff (compiled into both targets)
├── WidgetSync/             # App → widget snapshot pipeline
│   ├── WidgetSyncService.swift, WidgetSyncHandler.swift, WidgetSyncKind.swift, WidgetSyncContext.swift
│   └── Handlers/DemoWidgetSyncHandler.swift
├── Push/                   # PushNotificationManager (APNs token registration)
├── IAP/                    # IAPHelper (RevenueCat), UserPlan, OneTimeOffer, StoreKitConfig.storekit
├── Language/              # LanguageHelper + LanguageManager
├── Toast/                # ToastHelper + ToastView (global, accent surface, palette-aware)
├── UserSessionManager.swift    # Supabase user listener, sign-out, Apple credential state
├── PaletteManager.swift        # accent selection + .paletteDidChange
├── ThemeManager.swift          # light/dark + .themeDidChange
├── PermissionManager.swift     # notification / location / photos permission flows
├── LaunchPromptManager.swift   # the launch-prompt queue — one owner for everything that wants the screen
├── PermissionPromptManager.swift  # when the permission sheet is due
├── PaywallPromptManager.swift     # when the scheduled paywall is due
├── OneTimeOfferManager.swift      # third-close decline sheet + 24-hour lifetime offer (IAP/OneTimeOffer)
├── WhatsNewManager.swift          # per-minor-version release notes gate
├── ReviewPromptManager.swift   # App Store review-prompt eligibility
├── DeepLinkRouter.swift        # scheme guard + host allowlist + cold-launch drain
├── PushNotificationManager  (under Push/)
├── NotificationHelper.swift    # notification authorization
├── LocalReminderHelper.swift   # prefix-scoped local reminder scheduling
├── FeedbackHelper.swift        # support-channel handoff (generic)
├── AlertHelper.swift, LoadingHelper.swift, KeychainHelper.swift
├── UserDefaultsWrapper.swift   # type-safe UserDefaults (tutorials_seen, has_completed_setup, …)
├── EmojiHelper.swift           # emoji catalog + keyword search (warmup on splash)
├── EmojiRenderer.swift         # emoji → outlined UIImage (cached); font metrics cannot size one
├── QRHelper.swift, DateHelper.swift, FormatHelper.swift, HapticHelper.swift
├── JsonCleaner.swift, TrackingHelper.swift
├── AnalyticsHelper.swift       # flow_failed {flow, reason} + one event name per funnel / review step
├── LaunchArgument.swift        # scheme switches (-ForcePro, -ShowPaywall, …), disabled in AppSeed-develop
└── Logger.swift                # log(_:_:_:) → os.Logger (subsystem = bundle id, category = LogType); also in widget + NSE
```

## UserSessionManager

Singleton owning the current user's Supabase row listener. `startListening()` (Splash +
post-auth) / `stopListening()` (logout + delete). Publishes `.userDidChange`. All view
models read the current user from `UserSessionManager.shared` rather than fetching directly.
Callbacks are guarded by a session generation counter — a stale listener callback after
sign-out is dropped (see `docs/patterns/listener-generation-guard.md`).

### Sign-out and revoked credentials

`signOut()` is the one sign-out sequence — device tokens go first (the RLS delete-own
policy needs `auth.uid()`, which `signOut` clears), then the SDK sign-out, then
`endSessionLocally()`: the listener stops, RevenueCat logs out, review tracking resets and the
stored Apple user id goes. The SDK drops its local session *before* the `/logout` call, so a
failure offline still ends the session — `signOut()` only throws when the SDK kept it. Remote
sign-out and account deletion run the same `endSessionLocally()`. Scenes call it and handle
their own UI.

Apple can revoke a Sign in with Apple credential from iOS Settings while the app is
closed; the Supabase session stays valid on its own, so nothing else notices. Two paths
cover it: `ASAuthorizationAppleIDProvider.credentialRevokedNotification` while running,
and `verifyAppleCredential()` on every activation (`SceneDelegate`) for the closed case —
which needs Apple's own user identifier, stored in the Keychain at sign-in
(`KeychainKeys.appleUserId`). Either path signs out and posts `.sessionRevoked`;
`SceneDelegate` routes back to Login.

**A sign-out somewhere else** (refresh token revoked, user deleted from the dashboard,
session expired) reaches the app only as the SDK's `.signedOut` auth event — possibly at
launch. `observeAuthState()` (AppDelegate, from launch on) turns it into a full wipe and
`.sessionDidEndRemotely`; `SceneDelegate` routes to Login unless Splash or Login is already
on screen. This device's own sign-out emits the same event, so `isEndingSessionLocally`
tells them apart: `signOut()` sets it (and clears it when it throws), Profile's
delete sets it around `deleteAccount`, `startListening()` clears it. A new path that ends
the session locally must set it too, or it is routed twice. The Apple revocation path checks it
as well: deleting an Apple account revokes the credential, and iOS reports that while the
deletion is still running.

**Deleting an Apple account revokes its Apple token** (Guideline 5.1.1(v)). Apple revokes only
a refresh token the app never holds, so `ProfileViewModel.deleteAccount()` first asks Apple
again (`AppleSignInServiceProtocol.reauthorize`, a fresh single-use `authorizationCode`) and
`deleteAccount(appleAuthorizationCode:)` sends it to the `revoke-apple-token` edge function,
which runs `delete_my_account` and only then exchanges and revokes — a failed delete keeps
the Apple link. Cancelling the Apple sheet stops
the deletion; any other failure deletes without the revoke. Accounts without an Apple identity
call the RPC directly.

### Last seen and reconnects

- `updateLastSeen()` writes at most once per 5 minutes, and only in the foreground — a silent
  push's background launch is not an open. It writes with `reportsError: false`: nobody is
  looking at an alert for it. The server turns the first write of each UTC day into a
  `daily_activity` row (`001_users.sql`), which is the DAU count.
- `reconcileAfterReconnect()` (the realtime status loop in AppDelegate) refreshes the user at
  most once a minute — every network change drops and rejoins the socket — and posts
  `.realtimeDidReconnect`. Realtime does not replay what changed while the socket was down,
  so a screen with a listener refetches on it (`ItemsViewController`).
- Sign in with Apple shares the name only on the first sign-in. `upsertOnLogin(newAccountName:)`
  writes it with an insert that skips existing rows, then upserts the rest — Apple's name never
  overwrites one the user picked. `PersonNameComponentsFormatter` keeps the locale's name order.

## Supabase

`SupabaseManager` exposes the configured `SupabaseClient` (auth + database + storage +
realtime), built from the `SUPABASE_URL` / `SUPABASE_ANON_KEY` xcconfig keys. Auth is
Apple Sign-In → Supabase token exchange (`Auth/`). Feature services live under
`Network/Services/Supabase/` and consume protocols.

`SupabaseStorageHelper` uploads, deletes, and re-signs images. Two traps are handled
inside it, and `UIImageView.setImage(with:)` depends on both:

- **Stored URLs expire.** Rows keep a 365-day signed URL with no refresh path, so reads
  re-sign the embedded storage path with a fresh 24-hour token (memoised per path).
- **Re-uploading to the same path keeps the same URL.** A path-shaped cache key would
  then serve the old bytes forever. Uploads return a URL stamped with `?v=<ms>`; the
  stamp goes into both the request URL and the Kingfisher cache key — a key-only stamp
  still gets the stale body off the network, since the memoised signed URL repeats. The
  upload also seeds the cache with the bytes it just sent. Rows written before the stamp
  existed stay on the bare path until their next save.
- **The format is chosen per image, not per path.** `StoragePath.imageFormat(for:)` asks
  the *original* image whether it `carriesAlpha`: a cut-out avatar flattens to white as
  JPEG, while a camera photo forced through PNG at 512px costs ~950kB against ~50kB. Asked
  of the original because the resize renderer adds an alpha channel whenever told to — and
  because the caller cannot know which extension was written, `deleteImage` removes every
  `ImageFormat` case's path.
- **A dropped connection is not a rejection.** `-1005` and friends arrive wrapped by the
  SDK, so `isTransient` walks the `NSUnderlyingErrorKey` chain rather than casting; both
  upload entry points funnel through one retrying `performUpload`. Without it a large
  upload fails on a perfectly working network.
- **A stalled network is not an answer either.** Each request waits out its own 60 s timeout
  and the retries add to that, behind a spinner. Both entry points answer nil after 60 s
  (`uploadDeadline`); a file that lands later is removed, unless the path is a fixed name
  (`StoragePath.removesLateUpload` false — the avatar), where it is the live file.
- `removeCachedImage(_:)` drops a stored URL's Kingfisher entry under the same key the reads
  use; Profile calls it for the avatar a new upload replaces.

`deleteFiles(relativePaths:)` is the other delete shape — files that carry their own name
rather than one file per owner. `relativePath(fromSignedURL:)` recovers the bucket-relative
path from a stored URL to feed it.

## Firebase (shelf)

Kept as optional infrastructure, never deleted. `RemoteConfig` (feature flags / version
gates) and `Firestore` (helper only) compile in; wire them only if an app needs them.

## AppGroup + WidgetSync (widget bridge)

Widgets can't subscribe to realtime — they read snapshots the app writes.

- `AppGroupStorage` — the shared-container `UserDefaults(suiteName:)` wrapper: atomic
  vintage-UUID writes, freshness + session validation, and a wipe on session change.
- One `*WidgetMetadata` Codable struct per widget kind (the demo ships `DemoWidgetMetadata`).
- `WidgetSyncService` runs per-kind `WidgetSyncHandler`s with a `WidgetSyncContext`; each
  handler builds its widget's snapshot and reloads its timeline. New widget = new
  `WidgetSyncKind` + handler. See `AppSeedWidgets/README.md`.
- Coalescing: a kind already in flight turns callers away, but each keeps its completion — it
  waits for the rerun (`pendingResync` waiters, twice an expensive handler's timeout: the run in
  flight, then the rerun). Every
  run of a kind gets a generation; `WidgetSyncContext.isSuperseded()` turns true once a newer
  run started. An expensive handler checks it right before writing, so a run that timed out
  cannot land over a newer one.
- Each `AppGroupStorage.WidgetKind` has its own `freshnessTTL` (default 7 days). A widget whose
  content rarely changes needs a longer window, or it empties while the app sits unopened.
  A metadata-only write that must keep the current image passes `carryForwardImage: true`
  (`currentImageURL(kind:)` is cloned into the new vintage).

## Push

`PushNotificationManager` — APNs token registration + device-token upsert. Silent-push
handling must guard cold launches (see the push rules in `supabase/README.md`).

**A token's APNs environment follows the signing, not the build configuration.** A Release
build run from Xcode and every simulator get sandbox tokens; an App Store or TestFlight build
gets production ones. `currentEnvironment()` reads `aps-environment` from
`embedded.mobileprovision` (no profile = App Store = production) and the upsert stores it in
`device_tokens.environment`, which `send-push` uses to pick the host. A token sent to the
wrong host gets `400 BadDeviceToken` and is deleted as dead.

Banner taps: the payload's `t` is the deep-link host and its optional `id` becomes `?id=`
(`DeepLinkRouter.url(for:)`, used by both the warm tap and the cold-launch capture). Logs
carry the host only.
`NotificationHelper` only asks for authorization.

`LocalReminderHelper` schedules the app's own reminders. `sync(prefix:reminders:)`
drops every pending notification whose identifier starts with `prefix` and rebuilds
the set from the given `[LocalReminder]` — so a change anywhere in the model list
needs no per-item bookkeeping between launches. `ReminderRepeatRule` covers
none/daily/weekly/monthly/yearly, and `minutesIntoDay` sets the fire time.

**A repeating trigger on the 29th–31st (monthly) or Feb 29 (yearly) silently skips every
month or year without that day.** Those reminders go out instead as the next
`oneShotCount` (4) dates, one-shot, landing on the month's last day when the day is missing
(31st → Feb 28, Feb 29 → Feb 28) — `ReminderRepeatRule.nextOccurrence`. One-shots run out, so
call `sync` on every foreground, not only when the model changes; and iOS keeps 64 pending
requests per app, which is why there are only four. Any other day keeps one repeating trigger.

## Share extension handoff

`PendingSharedItem` compiles into both the app and `AppSeedShareExtension`. The
extension writes the shared URL/text into the App Group and exits; `SceneDelegate`
posts `.sharedItemReceived` on the next activation and the observing scene calls
`PendingSharedItem.consume()`. The App Group suite name is repeated in the struct
because the extension target cannot see app-target code — keep it in sync with
`AppGroupStorage.groupIdentifier`.

## IAP (RevenueCat)

`IAPHelper.shared` — `configure()` at launch, then `getOfferings()`, `purchase(package:)`,
`restorePurchases()`, `isPremium` → `UserPlan`. `StoreKitConfig.storekit` is the local
simulator config. `apiKey`, the entitlement name and the product ids in `UserPlan.productIds`
are placeholders; fill them before shipping. One plan can list several products (a
discounted twin of the yearly product grants the same plan).

Purchase and restore answer a `PurchaseOutcome`, not a `Bool` — a bare false left every
failure silent. The paywall toasts each one:

- **`.cancelled`** — nothing; the user said no.
- **`.pending`** — Ask to Buy and SCA come back as an *error* (`paymentPendingError`), but
  the payment is waiting, not failed. A purchase that succeeds with the entitlement still
  inactive lands here too: Restore picks it up.
- **`.failed`** / **`.nothingToRestore`** — say so, instead of a spinner that just stops.
- While a request runs the paywall locks Close, Restore and the plan cards: a close
  mid-purchase would count as a dismissal, a plan switch would retitle the CTA.

**Trials are promised only on `.eligible`.** An intro offer is granted once per
subscription group, so a returning subscriber is charged at once.
`isEligibleForIntroOffer(product:)` treats `.unknown` as no — the paywall shows the plain
price first and switches to the trial copy when StoreKit confirms. Only an intro offer whose
`paymentMode` is `.freeTrial` is a trial (`StoreProductDiscount.freeTrialDays`): a pay-as-you-go
or pay-up-front intro price shows the plain price. The trial length comes from the product
(`SubscriptionPeriod.days`, a month as 30 days, a year as 365), not from copy.

`configure()` logs at `.warn` outside DEBUG and turns on Apple Ads (AdServices) token
collection, so RevenueCat can tie a purchase to the campaign and keyword that brought the
install. `storefrontCountryCode` (alpha-3, nil until StoreKit reports it) and
`setPaywallDeclineReason(_:)` (a RevenueCat customer attribute) feed the decline survey
below. `-ForcePro` / `-ForceFree` pin `isPremium` from the scheme; Free wins if both are on.

The premium state is a small state machine, and each part of it exists because of a
failure mode:

- **`logIn(userId:)` / `logOut()`** — `UserSessionManager` calls these on sign-in and
  sign-out. Without them RevenueCat stays on its per-device anonymous id and a purchase
  does not follow the account to a second device.
- **Cached bootstrap in `configure()`** — widgets render before RevenueCat's first
  network answer; an unset flag reads as free.
- **The `AppGroupStorage.isPro` mirror**, rewritten on every plan change, is how the
  widget extension gates itself without linking the SDK. It is skipped while
  RevenueCat's cache is still empty — otherwise every cold launch briefly downgrades a
  paying user and strips their palette. On upgrade it re-runs the widget sync, because
  gated handlers wrote nothing while the user was free and a bare reload would render
  empty widgets.
- **`refreshFromForeground()`** (SceneDelegate) invalidates the cache, so a subscription
  bought or lapsed elsewhere shows up on return.
- **`entitlementsKnown` / `premiumIncludingLastKnown`** — `isPremium` reads false until
  RevenueCat's first response lands. A gate that treats that window as "free" shows the
  paywall to a paying user on every cold launch, so `PaywallPromptManager` asks these two
  instead: has RevenueCat answered at all, and what was the last state we knew.
- Sign-out clears `AppGroupStorage.isPro` in the session wipe — RevenueCat clears its own
  cache asynchronously, and until it does the widgets would keep rendering unlocked.

A plan change posts `.premiumStatusDidChange` and reloads all timelines.
`.openPaywallRequested` is the other half: the `appseed://paywall` deep link posts it and
Home presents the paywall.

## Launch prompts

Everything that wants the screen at launch goes through `LaunchPromptManager.shared` —
permissions, What's New, the onboarding paywall, the review ask, the scheduled paywall, in
that order. Without one owner these race: two sheets present in the same runloop and one
closes the other, or a prompt that never lands blocks the ones behind it forever.

The rules split in two on purpose:

- **The manager owns the order and the retries.** It re-runs on `didBecomeActive`,
  `.setupFlowDidComplete` and `.premiumStatusDidChange`, so calling
  `presentNextIfPossible()` more than once is free.
- **Each prompt owns "am I due?"** — `PermissionPromptManager`, `WhatsNewManager`,
  `PaywallPromptManager`, `ReviewPromptManager`. The two scheduled ones count in
  *sessions* (`review_session_count`, bumped once per launch), not days: `[0, 3, 6]` for
  permissions, `[3, 5, 8]` for the paywall. The review ask counts *opens* after its
  milestone instead (every foreground; 2, then 5 more for a sheet closed unanswered).

Scenes register how to present, they do not decide when — `HomeViewController.registerLaunchPrompts()`
is the seed's example. A scene that lands somewhere other than the first tab registers there
instead. Three rules the registrations encode:

- **Count on presentation, not before it** — a dropped `present` would otherwise spend a
  turn the user never saw. Hence `presentPermissionSheet(onDismiss:onPresented:)`.
- **Report the dismissal** — the presenter's `onDismiss` argument is what lets the next
  prompt take its turn. The paywall is the exception: it is a full screen of its own and
  reports nothing, so the next foreground picks the queue back up.
- **`isSettled`, not "has it been shown"** — `PermissionPromptManager.isSettled` is defined
  as `!shouldShow()`, so a presentation that never lands cannot leave What's New and the
  paywall queued behind it.

**Trim `PermissionType` to what your app actually asks for.** `allGranted` requires every
case, so leaving `.location` in an app that never wants location means the sheet is never
satisfied — it shows its full three rounds before settling.

`WhatsNewManager.items` is rewritten every release alongside the version bump; the strings
live in `Localizable` (`whats_new_*`), each one a `BottomSheetAction(style: .info)` row (emoji or
symbol tile, wrapping text, no tap). The gate compares **minor** versions (`minorVersion`), so a
patch release (1.2.0 → 1.2.1) does not repeat the 1.2 list — a patch with real news needs a minor
bump or its own check. A first install stamps the current version through
`markCurrentVersionSeenIfNeeded()` — called from the setup flow and from the TabBar's
already-set-up path — so the sheet waits for a real update instead of greeting a user who
has seen nothing yet.

### After the paywall closes — the decline sheet and the one-time offer

These are not launch prompts: they follow a paywall the user just closed, so they hang off
the paywall's own dismissal (`PaywallDismissRoute.dismissPaywall(followUp:)`), not the
queue. The paywall is gone by then, so the follow-up is presented from the screen it
covered.

- **Every close without a purchase counts** (`paywall_dismiss_count`). The third one, for a
  user RevenueCat has answered for and who is not premium, asks "what held you back?"
  (`PaywallReasonSheet`). The question is asked even while the offer is off — the answers
  are the data. They go to RevenueCat (`paywall_decline_reason` attribute) and to
  `paywall_declines` (`008_paywall_declines.sql`, with storefront and app version).
- **The offer is a separate switch**: `app_config.one_time_offer_enabled`, so it can go
  live from the panel without a release. It is a lifetime package in the
  `exit_offer` offering (placeholder ids). Asked and offer are tracked apart
  (`one_time_offer_asked` vs `one_time_offer_started_at`): someone who answered while the
  offer was off gets it on a later close once it is on, without being asked again.
- **24 hours from the first showing**, one clock for every way back in: while
  `OneTimeOfferManager.remaining` is non-nil, `presentPaywall()` opens the offer instead
  of the plan picker; "All plans" leaves it without the offer taking the screen over again.
  Closing the offer never counts as a decline. All of it resets with the session wipe.
- The splash reads `app_config` once, before sign-in, and the whole table is readable signed
  out (`003_app_config.sql`) — so a first install sees the flag in its first session. A failed
  splash read is retried on the next foreground (`SupabaseAppConfigHelper.retryIfFailed`).
- `-OneTimeOfferPreview` asks on every close and opens the offer even for a premium user;
  `-OneTimeOfferOn` switches the offer on with the real rules (scheme, disabled by default).

## Theming & language

- `PaletteManager` (accent, `.paletteDidChange`), `ThemeManager` (light/dark, `.themeDidChange`).
- Views outside the BaseViewController hierarchy (e.g. `ToastView` on the key window) self-observe `.paletteDidChange` via `PaletteUpdatable`.

## Toast

`ToastHelper.show(icon:title:subtitle:…)` — global on the key window, or `show(on:)` /
`BaseViewController.showToast` for a local one. The toast is an opaque `AccentSurfaceView` card
(white text, an optional `Symbols` icon in a glass square), in the safe area, at most
`maxContentWidth` wide and centred, so it reads the same over photos, maps and plain pages and
does not stretch across a wide screen. Text wraps to any length.

- `onUserDismiss` fires only when the user swipes the toast away — not when it times out or a
  newer toast replaces it. Use it to count a hint as seen (a "show this tip N times" quota)
  without spending the quota on toasts nobody read. `ToastHelper.dismiss()` is the programmatic
  path and stays silent.
- `LanguageManager` / `LanguageHelper` — in-app language switch (`.languageDidChange`).
  **`AppleLanguages` is the only stored choice.** iOS Settings' per-app language writes it,
  and so does an in-app pick (`setAppLanguage(_:)`, nowhere else); `selectedLanguage` reads it
  back, matched to a supported code. Writing a separately stored language into it on every
  launch froze the first language — the device's later changes never reached a user who never
  picked — and overrode the Settings choice, and a stored in-app pick kept overriding it after.

## Notes

Adding a helper or manager → update this README in the same commit.
