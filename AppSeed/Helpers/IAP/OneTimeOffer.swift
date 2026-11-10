//
//  OneTimeOffer.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import RevenueCat

// A lifetime purchase, offered for a day to someone closing the paywall. Priced above the yearly
// plan, so it carries no "% off" and no struck-through price.
struct OneTimeOffer {
    static let offeringId = "exit_offer"

    let package: Package
}
