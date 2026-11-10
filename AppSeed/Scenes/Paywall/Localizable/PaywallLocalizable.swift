//
//  PaywallLocalizable.swift
//  AppSeed
//
//  Created by Claude on 25.07.2026.
//

import Foundation

enum PaywallLocalizable {
    private static func localized(_ key: String) -> String {
        NSLocalizedString(key, tableName: "PaywallLocalizable", bundle: LanguageManager.shared.bundle, value: "", comment: "")
    }

    // MARK: - Header
    static var title: String { localized("title") }
    static var subtitle: String { localized("subtitle") }

    // MARK: - Features
    static var feature_1_title: String { localized("feature_1_title") }
    static var feature_1_subtitle: String { localized("feature_1_subtitle") }
    static var feature_2_title: String { localized("feature_2_title") }
    static var feature_2_subtitle: String { localized("feature_2_subtitle") }
    static var feature_3_title: String { localized("feature_3_title") }
    static var feature_3_subtitle: String { localized("feature_3_subtitle") }

    // MARK: - Plans
    static var plan_monthly: String { localized("plan_monthly") }
    static var plan_per_month: String { localized("plan_per_month") }
    static var plan_yearly: String { localized("plan_yearly") }
    static var plan_per_year: String { localized("plan_per_year") }
    static var plan_save: String { localized("plan_save") }
    static var plan_popular: String { localized("plan_popular") }
    static var yearly_caption_trial: String { localized("yearly_caption_trial") }

    // MARK: - Actions
    static var cta_continue: String { localized("cta_continue") }
    static var cta_trial: String { localized("cta_trial") }
    static var restore: String { localized("restore") }
    static var terms: String { localized("terms") }
    static var privacy: String { localized("privacy") }

    // MARK: - Success
    static var success_title: String { localized("success_title") }
    static var success_subtitle: String { localized("success_subtitle") }

    // MARK: - Failure
    static var purchase_failed_title: String { localized("purchase_failed_title") }
    static var purchase_failed_subtitle: String { localized("purchase_failed_subtitle") }
    static var purchase_pending_title: String { localized("purchase_pending_title") }
    static var purchase_pending_subtitle: String { localized("purchase_pending_subtitle") }
    static var restore_nothing_title: String { localized("restore_nothing_title") }
    static var restore_nothing_subtitle: String { localized("restore_nothing_subtitle") }

    // MARK: - Decline Reason
    static var reason_title: String { localized("reason_title") }
    static var reason_subtitle: String { localized("reason_subtitle") }
    static var reason_price: String { localized("reason_price") }
    static var reason_price_subtitle: String { localized("reason_price_subtitle") }
    static var reason_try_first: String { localized("reason_try_first") }
    static var reason_try_first_subtitle: String { localized("reason_try_first_subtitle") }
    static var reason_just_looking: String { localized("reason_just_looking") }
    static var reason_just_looking_subtitle: String { localized("reason_just_looking_subtitle") }

    // MARK: - One-Time Offer
    static var offer_title: String { localized("offer_title") }
    static var offer_caption: String { localized("offer_caption") }
    static var offer_badge: String { localized("offer_badge") }
    static var offer_cta: String { localized("offer_cta") }
    static var offer_all_plans: String { localized("offer_all_plans") }
}
