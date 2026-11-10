//
//  SupabaseAppConfigHelper.swift
//  AppSeed
//
//  Created by Claude on 31.03.2026.
//

import Foundation
import Supabase

final class SupabaseAppConfigHelper {

    // MARK: - Shared
    static let shared = SupabaseAppConfigHelper()

    // MARK: - Properties
    private var cache: [String: String] = [:]
    private var needsRetry = false

    // MARK: - Init
    private init() {}

    // MARK: - Keys
    enum ConfigKey: String {
        case minimumSupportedVersion = "minimum_supported_version"
        case termsContent = "terms_content"
        case privacyContent = "privacy_content"
        case oneTimeOfferEnabled = "one_time_offer_enabled"
    }

    // MARK: - Fetch
    func fetchAll(completion: BoolClosure? = nil) {
        Task {
            do {
                // Selecting * breaks decoding as soon as the table grows a non-text column.
                let configs: [[String: String]] = try await SupabaseManager.shared.client
                    .from("app_config")
                    .select("key,value")
                    .execute()
                    .value

                // getValue reads on main — cache writes must land there too.
                await MainActor.run {
                    for config in configs {
                        if let key = config["key"], let value = config["value"] {
                            self.cache[key] = value
                        }
                    }
                    self.needsRetry = false
                    completion?(true)
                }
            } catch {
                log(.error, .supabase, "AppConfig fetch failed: \(error.localizedDescription)")
                await MainActor.run {
                    self.needsRetry = true
                    completion?(false)
                }
            }
        }
    }

    // The splash read is the only one; if it failed (offline launch), the next foreground tries again.
    func retryIfFailed() {
        guard needsRetry else { return }
        needsRetry = false
        fetchAll()
    }

    // MARK: - Get
    func getValue<T>(for key: ConfigKey, as type: T.Type = T.self) -> T? {
        guard let stringValue = cache[key.rawValue] else { return nil }

        if type == String.self { return stringValue as? T }
        if type == Bool.self { return (stringValue == "true") as? T }
        if type == Int.self { return Int(stringValue) as? T }
        if type == Double.self { return Double(stringValue) as? T }

        return nil
    }
}
