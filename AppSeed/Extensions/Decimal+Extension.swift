//
//  Decimal+Extension.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import Foundation

// MARK: - Discount
extension Decimal {
    // Whole percent this price saves against a reference price; nil when it saves nothing.
    func discountPercent(against reference: Decimal) -> Int? {
        guard reference > 0 else { return nil }
        let ratio = (self as NSDecimalNumber).doubleValue / (reference as NSDecimalNumber).doubleValue
        let percent = Int(round((1 - ratio) * 100))
        return percent > 0 ? percent : nil
    }
}
