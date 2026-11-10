//
//  UserPlan.swift
//  AppSeed
//
//  Created by tunay alver on 12.07.2025.
//

import Foundation

enum UserPlan: CaseIterable {
    case free, monthly, yearly, lifetime

    // Several store products can grant one plan — a discounted twin sells the same yearly plan.
    var productIds: [String] {
        switch self {
        case .free:     return []
        case .monthly:  return ["subscription_monthly"]
        case .yearly:   return ["subscription_yearly"]
        case .lifetime: return ["lifetime_offer"]
        }
    }

    var isPremium: Bool {
        self != .free
    }

    var gptMaxTokens: Int {
        switch self {
        case .free: return 500
        case .monthly, .yearly, .lifetime: return 1000
        }
    }
}
