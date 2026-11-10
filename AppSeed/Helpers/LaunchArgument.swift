//
//  LaunchArgument.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import Foundation

// Testing switches set from Xcode's scheme (Run › Arguments). Only Xcode can pass launch
// arguments, so App Store and TestFlight installs never see them.
enum LaunchArgument: String {
    // Pin the plan — Free wins if both are on.
    case forcePro = "-ForcePro"
    case forceFree = "-ForceFree"
    // Opens the paywall once on Home.
    case showPaywall = "-ShowPaywall"
    // The tour runs on every launch, even after it was seen.
    case forceTutorial = "-ForceTutorial"
    // Every paywall close asks why and offers the one-time price, even when premium or already asked.
    case oneTimeOfferPreview = "-OneTimeOfferPreview"
    // The offer counts as switched on; everything else follows the real rules (third close, 24 hours).
    case oneTimeOfferOn = "-OneTimeOfferOn"

    var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains(rawValue)
    }
}
