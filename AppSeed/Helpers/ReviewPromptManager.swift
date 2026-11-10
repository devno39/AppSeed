//
//  ReviewPromptManager.swift
//  AppSeed
//
//  Created by Claude on 03.06.2026.
//

import StoreKit
import UIKit

enum ReviewPromptManager {

    // MARK: - Rules
    private static let opensBeforeAsking = 2
    private static let opensBeforeSecondChance = 5

    // MARK: - Tracking
    static func incrementSession() {
        UserDefaultsWrapper.review_session_count += 1
    }

    static func recordMilestone() {
        guard UserDefaultsWrapper.review_milestone_session_index == 0 else { return }
        UserDefaultsWrapper.review_milestone_session_index = UserDefaultsWrapper.review_session_count
        UserDefaultsWrapper.review_opens = 0
    }

    // Every return to the foreground, not just cold launches: iOS keeps the app alive in the
    // background, so cold launches can be weeks apart.
    static func recordOpen() {
        guard UserDefaultsWrapper.review_milestone_session_index > 0 else { return }
        UserDefaultsWrapper.review_opens += 1
    }

    // The shown count survives this reset — re-reaching the milestone must not re-ask.
    static func clearMilestoneTracking() {
        UserDefaultsWrapper.review_milestone_session_index = 0
        UserDefaultsWrapper.review_opens = 0
    }

    // MARK: - Gate
    // Asked on the second open after the milestone. Closing the sheet without answering earns one
    // more ask five opens later; an answer, or a second close, ends it.
    static func shouldShow() -> Bool {
        guard UserDefaultsWrapper.review_milestone_session_index > 0 else { return false }
        switch UserDefaultsWrapper.review_shown_count {
        case 0:  return UserDefaultsWrapper.review_opens >= opensBeforeAsking
        case 1:  return UserDefaultsWrapper.review_skipped && UserDefaultsWrapper.review_opens >= opensBeforeSecondChance
        default: return false
        }
    }

    // Counted as skipped until a button is tapped, so a close by any route keeps the second chance.
    static func markShown() {
        UserDefaultsWrapper.review_shown_count += 1
        UserDefaultsWrapper.review_opens = 0
        UserDefaultsWrapper.review_skipped = true
    }

    static func markAnswered() {
        UserDefaultsWrapper.review_skipped = false
    }

    // MARK: - Apple Review
    // Stars in place beat a trip to the App Store; iOS caps it at 3 a year, and we ask at most twice.
    @MainActor static func requestAppleReview() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first else { return }
        AppStore.requestReview(in: scene)
    }
}
