//
//  PaywallDeclineReason.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import UIKit

// Raw values are stored in Supabase (paywall_declines.reason) and RevenueCat; never rename them.
enum PaywallDeclineReason: String, CaseIterable {
    case price
    case tryFirst = "try_first"
    case justLooking = "just_looking"
}

// MARK: - Record
extension PaywallDeclineReason {
    // Kept twice on purpose: RevenueCat shows it beside revenue, Supabase slices it by country and version.
    func record(with service: PaywallServiceProtocol) {
        IAPHelper.shared.setPaywallDeclineReason(rawValue)
        service.recordDecline(
            reason: self,
            storefront: IAPHelper.shared.storefrontCountryCode,
            appVersion: UIApplication.appVersion
        )
    }
}
