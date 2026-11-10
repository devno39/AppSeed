//
//  WhatsNewManager.swift
//  AppSeed
//
//  Created by Claude on 16.08.2026.
//

import UIKit

enum WhatsNewManager {

    // MARK: - Content
    // Rewritten every release, alongside the version bump — the sheet is what the release notes
    // say, in the app's own voice.
    static var items: [BottomSheetAction] {
        [
            BottomSheetAction(title: Localizable.whats_new_1, emoji: "✨", style: .info),
            BottomSheetAction(title: Localizable.whats_new_2, emoji: "⚡️", style: .info),
            BottomSheetAction(title: Localizable.whats_new_3, emoji: "🐞", style: .info)
        ]
    }

    // MARK: - Gate
    // A patch release has no notes of its own: coming from 1.2.0, 1.2.1 would repeat the 1.2 list.
    static func shouldShow() -> Bool {
        minorVersion(UserDefaultsWrapper.whats_new_seen_version) != minorVersion(UIApplication.appVersion)
    }

    static func minorVersion(_ version: String) -> String {
        version.split(separator: ".").prefix(2).joined(separator: ".")
    }

    static func markShown() {
        UserDefaultsWrapper.whats_new_seen_version = UIApplication.appVersion
    }

    // A first install has nothing new to announce — stamp the current version so the sheet waits
    // for a real update instead of greeting a user who has seen nothing yet.
    static func markCurrentVersionSeenIfNeeded() {
        guard UserDefaultsWrapper.whats_new_seen_version.isEmpty else { return }
        markShown()
    }
}
