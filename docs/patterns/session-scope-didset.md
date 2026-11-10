# Pattern: Don't mirror session scope from a property observer

## Problem

Widgets reject ex-session content by comparing a snapshot's scope id with the one the app mirrors
into the App Group. CoupleOS mirrored it from `currentUser`'s `didSet`, so **every assignment** —
including the `currentUser = nil` inside an internal listener restart — rewrote it. The realtime
reconnect at launch restarts the listener; its teardown cleared the cached scope, the next first
snapshot compared against `nil`, read as "a different account", and wiped the App Group: widget
snapshots, avatars, drawings, the widget key, learned places. On nearly every cold launch, from
1.0.5 on, with nothing in the logs to say so.

## Mechanism

Write the scope **where it means something**, explicitly:

- set it where a session starts / a user snapshot lands,
- clear it only in the stop path that also wipes (`stopListening(wipeCache: true)`),
- read any "previous scope" value *before* the write that replaces it.

A `didSet` cannot tell a restart from a sign-out — both are "the property changed". The call site
can, because it knows why it is changing the value.

## Where it lives

The seed never had the bug: `UserSessionManager.startListening()` writes
`AppGroupStorage.currentScopeId`, and only `stopListening(wipeCache: true)` clears it. Keep it that
way — a "tidy-up" that moves the mirror into an observer reintroduces it.
