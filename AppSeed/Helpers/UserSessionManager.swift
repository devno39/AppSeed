//
//  UserSessionManager.swift
//  AppSeed
//
//  Created by Claude on 17.03.2026.
//

import UIKit
import AuthenticationServices
import Supabase

// MARK: - Notifications
extension Notification.Name {
    static let userDidChange = Notification.Name("userDidChange")
    static let sessionRevoked = Notification.Name("sessionRevoked")
    static let sessionDidEndRemotely = Notification.Name("sessionDidEndRemotely")
    static let realtimeDidReconnect = Notification.Name("realtimeDidReconnect")
}

// MARK: - UserSessionManager
final class UserSessionManager {
    static let shared = UserSessionManager()

    // Cached on first use — ISO8601DateFormatter init is one of the more
    // expensive Foundation allocations. Thread-safe for read-only string(from:).
    private static let iso8601Formatter = ISO8601DateFormatter()
    // A write per activation buys nothing but database load.
    private static let lastSeenWriteInterval: TimeInterval = 5 * 60
    private static let reconcileInterval: TimeInterval = 60

    // MARK: - Properties
    private(set) var currentUser: User?
    private var userListener: ListenerHandle?
    private var isFirstSnapshot = true
    // Stale-callback guard: ListenerHandle.remove() unsubscribes async, so an in-flight fetch can
    // complete AFTER stopListening and resurrect the old session. Callbacks compare their captured
    // generation and bail if start/stop advanced it.
    private var sessionGeneration = 0
    private var lastSeenWrittenAt: Date?
    private var lastReconcileAt: Date?
    private var authStateTask: Task<Void, Never>?
    // Set by this device's own sign-out or delete, whose signedOut event is not a remote one.
    var isEndingSessionLocally = false
    private let userService: UserServiceProtocol

    // MARK: - Init
    private init() {
        self.userService = SupabaseUserService()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCredentialRevoked),
            name: ASAuthorizationAppleIDProvider.credentialRevokedNotification,
            object: nil
        )
    }

    // MARK: - Start / Stop
    func startListening() {
        guard let userId = userService.currentUserId else { return }
        isEndingSessionLocally = false
        if userListener != nil {
            stopListening(wipeCache: false)
        }

        // Scope guard for widget snapshots — writes/reads validate against this.
        AppGroupStorage.currentScopeId = userId

        isFirstSnapshot = true
        sessionGeneration += 1
        let generation = sessionGeneration

        userListener = userService.listenUser(id: userId) { [weak self] user in
            guard let self, generation == self.sessionGeneration else { return }
            self.currentUser = user

            if self.isFirstSnapshot {
                self.isFirstSnapshot = false
                self.updateLastSeen()
                // APNs register runs post-auth so the device_tokens upsert has a valid auth.uid().
                PushNotificationManager.shared.requestAuthorizationAndRegister()
                IAPHelper.shared.logIn(userId: userId)
            }

            NotificationCenter.default.post(name: .userDidChange, object: nil)
        }
    }

    // wipeCache=true on identity change (sign-out/delete); false on internal re-entry.
    func stopListening(wipeCache: Bool) {
        sessionGeneration += 1
        lastSeenWrittenAt = nil
        lastReconcileAt = nil
        if wipeCache {
            // Device tokens are already gone — signOut() drops them while auth.uid() still
            // resolves. A different Apple ID must re-enter setup, permissions and the
            // onboarding paywall.
            UserDefaultsWrapper.has_completed_setup = false
            PermissionPromptManager.reset()
            PaywallPromptManager.reset()
            OneTimeOfferManager.reset()
            UserDefaultsWrapper.onboarding_paywall_shown = false
            // Purge widget snapshots + drop the scope so ex-user content can't render.
            AppGroupStorage.currentScopeId = nil
            AppGroupStorage.wipe()
            // RevenueCat clears its own cache asynchronously — until then widgets would render unlocked.
            AppGroupStorage.isPro = false
        }
        userListener?.remove()
        userListener = nil
        currentUser = nil
        isFirstSnapshot = true
    }

    // MARK: - Sign Out
    // Push tokens must go while auth.uid() still resolves. The SDK drops its session before the
    // /logout call, so a network failure still ends the session: it is only kept when the SDK kept it.
    func signOut() async throws {
        isEndingSessionLocally = true
        if let userId = currentUser?.userId {
            PushNotificationManager.shared.handleSignOut(userId: userId)
        }
        do {
            try await userService.signOut()
        } catch let error where userService.currentUserId == nil {
            log(.warning, .supabase, "Sign-out call failed after the local session ended: \(error.localizedDescription)")
        } catch {
            isEndingSessionLocally = false
            throw error
        }
        endSessionLocally()
    }

    // The one local teardown — sign-out, a remote sign-out and account deletion all end here.
    func endSessionLocally() {
        stopListening(wipeCache: true)
        IAPHelper.shared.logOut()
        ReviewPromptManager.clearMilestoneTracking()
        KeychainHelper.shared.delete(key: .appleUserId)
    }

    // MARK: - Remote Sign-Out
    // A sign-out elsewhere (refresh token revoked, user deleted) arrives only as the SDK's signedOut,
    // possibly at launch — so it is observed from launch on.
    func observeAuthState() {
        guard authStateTask == nil else { return }
        authStateTask = Task {
            for await (event, _) in SupabaseManager.shared.client.auth.authStateChanges where event == .signedOut {
                await MainActor.run { UserSessionManager.shared.handleRemoteSignOut() }
            }
        }
    }

    private func handleRemoteSignOut() {
        guard !isEndingSessionLocally else { return }
        log(.warning, .supabase, "Session ended remotely — back to login")
        endSessionLocally()
        NotificationCenter.default.post(name: .sessionDidEndRemotely, object: nil)
    }

    // MARK: - Apple Credential
    // Apple can revoke from iOS Settings while the app is closed; the Supabase session
    // stays valid on its own, so nothing else would notice.
    func verifyAppleCredential() {
        guard let appleUserId = KeychainHelper.shared.read(key: .appleUserId),
              userService.currentUserId != nil else { return }

        ASAuthorizationAppleIDProvider().getCredentialState(forUserID: appleUserId) { [weak self] state, _ in
            guard state == .revoked || state == .notFound else { return }
            DispatchQueue.main.async { self?.terminateRevokedSession() }
        }
    }

    @objc private func handleCredentialRevoked() {
        terminateRevokedSession()
    }

    // Deleting an Apple account revokes the credential itself; that deletion routes on its own.
    private func terminateRevokedSession() {
        guard userService.currentUserId != nil, !isEndingSessionLocally else { return }
        log(.warning, .supabase, "Apple credential revoked — terminating session")
        KeychainHelper.shared.delete(key: .appleUserId)

        Task { @MainActor [weak self] in
            try? await self?.signOut()
            NotificationCenter.default.post(name: .sessionRevoked, object: nil)
        }
    }

    // MARK: - Refresh
    func refreshUser() {
        guard let userId = currentUser?.userId else { return }
        let generation = sessionGeneration
        userService.getUser(id: userId) { [weak self] user in
            guard let self, let user, generation == self.sessionGeneration else { return }
            self.currentUser = user
            NotificationCenter.default.post(name: .userDidChange, object: nil)
        }
    }

    func reconcileAfterReconnect() {
        // Offline cold launch leaves the session empty (initial fetch skipped on failure) —
        // redo the full start so the first-snapshot side effects run, not just a refresh.
        if currentUser == nil, userService.currentUserId != nil {
            startListening()
            return
        }
        // Every network change drops and rejoins the socket; one catch-up a minute is enough.
        if let lastReconcileAt, Date().timeIntervalSince(lastReconcileAt) < Self.reconcileInterval { return }
        lastReconcileAt = Date()
        refreshUser()
        // Realtime does not replay what changed while the socket was down; screens refetch.
        NotificationCenter.default.post(name: .realtimeDidReconnect, object: nil)
    }

    // MARK: - Last Seen
    // Foreground only: a background launch (silent push) is not the user opening the app.
    func updateLastSeen() {
        guard let userId = currentUser?.userId, UIApplication.shared.applicationState != .background else { return }
        let now = Date()
        if let lastSeenWrittenAt, now.timeIntervalSince(lastSeenWrittenAt) < Self.lastSeenWriteInterval { return }
        lastSeenWrittenAt = now
        currentUser?.lastSeenAt = now
        NotificationCenter.default.post(name: .userDidChange, object: nil)

        let fields: [String: AnyJSON] = [
            "last_seen_at": .string(Self.iso8601Formatter.string(from: now))
        ]
        SupabaseDatabaseHelper.update(.users, id: userId, idColumn: "user_id", fields: fields, reportsError: false)
    }
}
