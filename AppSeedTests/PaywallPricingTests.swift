//
//  PaywallPricingTests.swift
//  AppSeedTests
//
//  Created by Claude on 10.11.2026.
//

import XCTest
@testable import AppSeed

final class PaywallPricingTests: XCTestCase {

    // MARK: - Plans
    func testTheLifetimeProductIsTheLifetimePlan() {
        XCTAssertEqual(UserPlan.allCases.filter { $0.productIds.contains("lifetime_offer") }, [.lifetime])
        XCTAssertTrue(UserPlan.lifetime.isPremium)
        XCTAssertFalse(UserPlan.free.isPremium)
    }

    func testEveryProductGrantsOnePlan() {
        let ids = UserPlan.allCases.flatMap(\.productIds)
        XCTAssertEqual(ids.count, Set(ids).count)
    }

    // MARK: - Discount
    func testYearlyAgainstTwelveMonthsRoundsToAWholePercent() {
        XCTAssertEqual(Decimal(string: "24.99")!.discountPercent(against: Decimal(string: "7.99")! * 12), 74)
    }

    func testNoSavingIsNoBadge() {
        XCTAssertNil(Decimal(120).discountPercent(against: 120))
        XCTAssertNil(Decimal(130).discountPercent(against: 120))
        XCTAssertNil(Decimal(10).discountPercent(against: 0))
    }
}
