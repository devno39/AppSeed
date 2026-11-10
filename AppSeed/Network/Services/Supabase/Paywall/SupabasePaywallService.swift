//
//  SupabasePaywallService.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import Foundation
import Supabase

final class SupabasePaywallService: PaywallServiceProtocol {

    // MARK: - Client
    private var client: SupabaseClient { SupabaseManager.shared.client }

    // MARK: - Decline
    // Fire and forget: an analytics row must never block or fail the sheet.
    func recordDecline(reason: PaywallDeclineReason, storefront: String?, appVersion: String) {
        Task {
            do {
                let params: [String: String?] = [
                    "p_reason": reason.rawValue,
                    "p_storefront": storefront,
                    "p_app_version": appVersion
                ]
                try await client.rpc("record_paywall_decline", params: params).execute()
            } catch {
                log(.error, .supabase, "record_paywall_decline failed: \(error.localizedDescription)")
            }
        }
    }
}
