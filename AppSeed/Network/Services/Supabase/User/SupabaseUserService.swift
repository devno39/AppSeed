//
//  SupabaseUserService.swift
//  AppSeed
//
//  Created by Claude on 31.03.2026.
//

import Foundation
import Supabase

final class SupabaseUserService: UserServiceProtocol {

    // MARK: - Client
    private var client: SupabaseClient { SupabaseManager.shared.client }

    // MARK: - Auth
    var currentUserId: String? {
        client.auth.currentUser?.id.uuidString.lowercased()
    }

    var isLoggedIn: Bool {
        client.auth.currentUser != nil
    }

    var signedInWithApple: Bool {
        client.auth.currentUser?.identities?.contains { $0.provider == "apple" } == true
    }

    func signOut() async throws {
        try await client.auth.signOut()
    }

    // MARK: - Read
    func getUser(id: String, completion: @escaping AnyClosure<User?>) {
        SupabaseDatabaseHelper.get(.users, id: id, idColumn: "user_id", as: User.self, completion: completion)
    }

    func listenUser(id: String, completion: @escaping AnyClosure<User?>) -> ListenerHandle {
        let channel = client.realtimeV2.channel("user-\(UUID().uuidString.prefix(8))")

        let onChange = channel.postgresChange(
            AnyAction.self,
            table: "users",
            filter: .eq("user_id", value: id)
        )

        Task { [weak self] in
            do {
                try await channel.subscribeWithError()
                log(.success, .supabase, "Realtime subscribed: users")
            } catch {
                log(.error, .supabase, "Realtime subscribe failed: users - \(error.localizedDescription)")
            }

            self?.getUserSkippingFailure(id: id, completion: completion)

            for await action in onChange {
                if let user = SupabaseRealtimeDecoder.decode(User.self, from: action) {
                    await MainActor.run { completion(user) }
                } else {
                    self?.getUserSkippingFailure(id: id, completion: completion)
                }
            }
        }

        return ListenerHandle {
            Task { await channel.unsubscribe() }
        }
    }

    // Listener path only: a transient fetch error must not surface as "user row gone" —
    // UserSessionManager would run the false-wipe branch (e.g. airplane-mode cold launch).
    private func getUserSkippingFailure(id: String, completion: @escaping AnyClosure<User?>) {
        SupabaseDatabaseHelper.getResult(.users, id: id, idColumn: "user_id", as: User.self) { result in
            if case .success(let user) = result { completion(user) }
        }
    }

    // MARK: - Write
    // Apple shares the name only on the first sign-in, and it is only a new account's: an insert that
    // skips existing rows carries it, so a name the user picked later is never overwritten.
    func upsertOnLogin(userId: String, data: [String: Any], newAccountName: String?, completion: AnyClosure<Error?>?) {
        var jsonData: [String: AnyJSON] = [:]
        for (key, value) in data {
            if let string = value as? String {
                jsonData[key] = .string(string)
            } else if let date = value as? Date {
                jsonData[key] = .string(ISO8601DateFormatter().string(from: date))
            }
        }
        jsonData["user_id"] = .string(userId)

        var newAccount = jsonData
        newAccount["display_name"] = newAccountName.map { .string($0) }
        SupabaseDatabaseHelper.upsert(.users, data: newAccount, ignoreDuplicates: true) { error in
            guard error == nil else {
                completion?(error)
                return
            }
            SupabaseDatabaseHelper.upsert(.users, data: jsonData, completion: completion)
        }
    }

    func updateProfile(userId: String, fields: [String: Any?], completion: AnyClosure<Error?>?) {
        SupabaseDatabaseHelper.update(.users, id: userId, idColumn: "user_id", fields: Self.json(from: fields), completion: completion)
    }

    // A nil value is sent as null: an omitted key leaves a cleared field on the server.
    static func json(from fields: [String: Any?]) -> [String: AnyJSON] {
        var json: [String: AnyJSON] = [:]
        for (key, value) in fields {
            switch value {
            case nil:
                json[key] = .null
            case let string as String:
                json[key] = .string(string)
            case let double as Double:
                json[key] = .double(double)
            case let date as Date:
                json[key] = .string(ISO8601DateFormatter().string(from: date))
            default:
                log(.warning, .supabase, "updateProfile: unsupported value for \(key)")
            }
        }
        return json
    }

    // MARK: - Delete
    // delete_my_account (SECURITY DEFINER, 005) purges the account's rows and queues its storage
    // files in the same transaction — a client delete after it would run without a session.
    // With an Apple code, revoke-apple-token runs the same RPC, then revokes the Apple token.
    func deleteAccount(userId: String, appleAuthorizationCode: String?, completion: @escaping AnyClosure<Error?>) {
        Task {
            do {
                if let appleAuthorizationCode {
                    try await client.functions.invoke(
                        "revoke-apple-token",
                        options: FunctionInvokeOptions(body: ["authorization_code": appleAuthorizationCode])
                    )
                } else {
                    try await client.rpc("delete_my_account").execute()
                }
                // The account is gone; a failed /logout only leaves a session the SDK already dropped.
                try? await client.auth.signOut()

                await MainActor.run { completion(nil) }
            } catch {
                log(.error, .supabase, "Delete account failed: \(error.localizedDescription)")
                await MainActor.run { completion(error) }
            }
        }
    }
}
