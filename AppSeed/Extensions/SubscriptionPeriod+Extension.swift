//
//  SubscriptionPeriod+Extension.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import RevenueCat

extension SubscriptionPeriod {
    // Trials are sold in days or weeks; longer units have no fixed day count.
    var days: Int? {
        switch unit {
        case .day:  return value
        case .week: return value * 7
        default:    return nil
        }
    }
}
