//
//  OneTimeOfferManager.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import Foundation
import RevenueCat

enum OneTimeOfferManager {

    // MARK: - Rules
    private static let dismissalsBeforeAsking = 3
    static let window: TimeInterval = 24 * 60 * 60

    // MARK: - Gate
    enum Step {
        case none
        case ask
        // Answered while the offer was off; once it is on, the offer comes without asking again.
        case offerOnly
    }

    // Counts one paywall closed without a purchase and answers what this close leads to.
    static func registerDismissal() -> Step {
        UserDefaultsWrapper.paywall_dismiss_count += 1
        if LaunchArgument.oneTimeOfferPreview.isEnabled { return .ask }
        return step(dismissals: UserDefaultsWrapper.paywall_dismiss_count,
                    isEligible: IAPHelper.shared.entitlementsKnown && !IAPHelper.shared.premiumIncludingLastKnown,
                    wasAsked: UserDefaultsWrapper.one_time_offer_asked,
                    isOfferEnabled: isOfferEnabled,
                    wasOfferShown: UserDefaultsWrapper.one_time_offer_started_at > 0)
    }

    static func step(dismissals: Int, isEligible: Bool, wasAsked: Bool, isOfferEnabled: Bool, wasOfferShown: Bool) -> Step {
        guard dismissals >= dismissalsBeforeAsking, isEligible else { return .none }
        if !wasAsked { return .ask }
        return isOfferEnabled && !wasOfferShown ? .offerOnly : .none
    }

    // Whether an answer is followed by the offer. Asking does not wait on it: the answers are the data.
    static var isOfferEnabled: Bool {
        LaunchArgument.oneTimeOfferPreview.isEnabled || LaunchArgument.oneTimeOfferOn.isEnabled
            || SupabaseAppConfigHelper.shared.getValue(for: .oneTimeOfferEnabled, as: Bool.self) ?? false
    }

    // MARK: - Window
    // Open for a day from the first showing; every way back into the paywall reads the same clock.
    static var remaining: TimeInterval? {
        guard isOfferEnabled, !IAPHelper.shared.premiumIncludingLastKnown else { return nil }
        return remaining(startedAt: UserDefaultsWrapper.one_time_offer_started_at, now: Date())
    }

    static func remaining(startedAt: Double, now: Date) -> TimeInterval? {
        guard startedAt > 0 else { return nil }
        let left = startedAt + window - now.timeIntervalSince1970
        return left > 0 ? left : nil
    }

    // A ticking clock, rounded up so a fresh offer reads 24:00:00.
    static func remainingText(_ remaining: TimeInterval) -> String {
        let seconds = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d:%02d", seconds / 3600, seconds % 3600 / 60, seconds % 60)
    }

    // MARK: - Offering
    static func offer(from offerings: Offerings?) -> OneTimeOffer? {
        // A missing package is a dashboard setup gap, not a user state — say so in the log.
        guard let package = offerings?.offering(identifier: OneTimeOffer.offeringId)?.lifetime else {
            log(.warning, .iap, "'\(OneTimeOffer.offeringId)' has no lifetime package")
            return nil
        }
        return OneTimeOffer(package: package)
    }

    // MARK: - Tracking
    static func markAsked() {
        UserDefaultsWrapper.one_time_offer_asked = true
    }

    // Only the first showing starts the clock; reopening the offer does not extend it.
    static func startWindow() {
        guard UserDefaultsWrapper.one_time_offer_started_at == 0 else { return }
        UserDefaultsWrapper.one_time_offer_started_at = Date().timeIntervalSince1970
    }

    static func reset() {
        UserDefaultsWrapper.paywall_dismiss_count = 0
        UserDefaultsWrapper.one_time_offer_asked = false
        UserDefaultsWrapper.one_time_offer_started_at = 0
    }
}
