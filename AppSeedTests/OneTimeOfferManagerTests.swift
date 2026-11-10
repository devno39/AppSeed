//
//  OneTimeOfferManagerTests.swift
//  AppSeedTests
//
//  Created by Claude on 10.11.2026.
//

import XCTest
@testable import AppSeed

final class OneTimeOfferManagerTests: XCTestCase {

    // MARK: - Window
    func testTheOfferIsOpenForADayFromItsFirstShowing() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertNil(OneTimeOfferManager.remaining(startedAt: 0, now: start))
        XCTAssertEqual(OneTimeOfferManager.remaining(startedAt: start.timeIntervalSince1970, now: start), 24 * 3600)
        XCTAssertEqual(OneTimeOfferManager.remaining(startedAt: start.timeIntervalSince1970, now: start.addingTimeInterval(23 * 3600)), 3600)
        XCTAssertNil(OneTimeOfferManager.remaining(startedAt: start.timeIntervalSince1970, now: start.addingTimeInterval(24 * 3600)))
    }

    func testTheOfferCountsDownAsAClockRoundedUp() {
        XCTAssertEqual(OneTimeOfferManager.remainingText(24 * 3600 - 0.4), "24:00:00")
        XCTAssertEqual(OneTimeOfferManager.remainingText(23 * 3600 + 58 * 60 + 45), "23:58:45")
        XCTAssertEqual(OneTimeOfferManager.remainingText(59), "00:00:59")
    }

    func testOnlyTheFirstShowingStartsTheClock() {
        let saved = (UserDefaultsWrapper.paywall_dismiss_count, UserDefaultsWrapper.one_time_offer_asked, UserDefaultsWrapper.one_time_offer_started_at)
        defer {
            (UserDefaultsWrapper.paywall_dismiss_count, UserDefaultsWrapper.one_time_offer_asked, UserDefaultsWrapper.one_time_offer_started_at) = saved
        }

        OneTimeOfferManager.reset()
        OneTimeOfferManager.startWindow()
        let first = UserDefaultsWrapper.one_time_offer_started_at
        XCTAssertGreaterThan(first, 0)
        OneTimeOfferManager.startWindow()
        XCTAssertEqual(UserDefaultsWrapper.one_time_offer_started_at, first)
        OneTimeOfferManager.reset()
        XCTAssertEqual(UserDefaultsWrapper.one_time_offer_started_at, 0)
    }

    // MARK: - Gate
    func testTheThirdCloseAsksEvenWhileTheOfferIsOff() {
        XCTAssertEqual(OneTimeOfferManager.step(dismissals: 2, isEligible: true, wasAsked: false, isOfferEnabled: true, wasOfferShown: false), .none)
        XCTAssertEqual(OneTimeOfferManager.step(dismissals: 3, isEligible: true, wasAsked: false, isOfferEnabled: false, wasOfferShown: false), .ask)
        XCTAssertEqual(OneTimeOfferManager.step(dismissals: 3, isEligible: false, wasAsked: false, isOfferEnabled: true, wasOfferShown: false), .none)
    }

    func testSomeoneWhoAnsweredWhileTheOfferWasOffGetsItOnceItIsOn() {
        XCTAssertEqual(OneTimeOfferManager.step(dismissals: 4, isEligible: true, wasAsked: true, isOfferEnabled: false, wasOfferShown: false), .none)
        XCTAssertEqual(OneTimeOfferManager.step(dismissals: 5, isEligible: true, wasAsked: true, isOfferEnabled: true, wasOfferShown: false), .offerOnly)
        XCTAssertEqual(OneTimeOfferManager.step(dismissals: 6, isEligible: true, wasAsked: true, isOfferEnabled: true, wasOfferShown: true), .none)
    }

    // MARK: - Decline Reasons
    func testDeclineReasonsMatchTheSQLCheck() {
        XCTAssertEqual(PaywallDeclineReason.allCases.map(\.rawValue), ["price", "try_first", "just_looking"])
    }
}
