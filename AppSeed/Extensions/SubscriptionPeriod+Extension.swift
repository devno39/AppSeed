//
//  SubscriptionPeriod+Extension.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import RevenueCat

extension SubscriptionPeriod {
    // The copy states trials in days: a month counts as 30, a year as 365.
    var days: Int {
        switch unit {
        case .day:   return value
        case .week:  return value * 7
        case .month: return value * 30
        case .year:  return value * 365
        }
    }
}

extension StoreProductDiscount {
    // Pay-as-you-go and pay-up-front intro prices are not trials and must never read as one.
    var freeTrialDays: Int? {
        paymentMode == .freeTrial ? subscriptionPeriod.days : nil
    }
}
