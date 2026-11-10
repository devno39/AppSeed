//
//  PaywallPricingTests.swift
//  AppSeedTests
//
//  Created by Claude on 10.11.2026.
//

import XCTest
import RevenueCat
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

    // MARK: - Trial
    func testTrialLengthInDaysForEveryUnit() {
        XCTAssertEqual(SubscriptionPeriod(value: 3, unit: .day).days, 3)
        XCTAssertEqual(SubscriptionPeriod(value: 2, unit: .week).days, 14)
        XCTAssertEqual(SubscriptionPeriod(value: 1, unit: .month).days, 30)
        XCTAssertEqual(SubscriptionPeriod(value: 1, unit: .year).days, 365)
    }

    func testOnlyAFreeTrialReadsAsATrial() {
        XCTAssertEqual(discount(.freeTrial, SubscriptionPeriod(value: 1, unit: .week)).freeTrialDays, 7)
        XCTAssertNil(discount(.payAsYouGo, SubscriptionPeriod(value: 1, unit: .month)).freeTrialDays)
        XCTAssertNil(discount(.payUpFront, SubscriptionPeriod(value: 1, unit: .year)).freeTrialDays)
    }

    private func discount(_ mode: StoreProductDiscount.PaymentMode, _ period: SubscriptionPeriod) -> StoreProductDiscount {
        TestStoreProductDiscount(
            identifier: "intro",
            price: mode == .freeTrial ? 0 : Decimal(string: "9.99")!,
            localizedPriceString: "",
            paymentMode: mode,
            subscriptionPeriod: period,
            numberOfPeriods: 1,
            type: .introductory
        ).toStoreProductDiscount()
    }
}
