//
//  ReviewPromptManagerTests.swift
//  AppSeedTests
//
//  Created by Claude on 29.07.2026.
//

import XCTest
@testable import AppSeed

final class ReviewPromptManagerTests: XCTestCase {

    override func setUp() {
        super.setUp()
        reset()
    }

    override func tearDown() {
        reset()
        super.tearDown()
    }

    private func reset() {
        UserDefaultsWrapper.review_session_count = 0
        UserDefaultsWrapper.review_milestone_session_index = 0
        UserDefaultsWrapper.review_shown_count = 0
        UserDefaultsWrapper.review_opens = 0
        UserDefaultsWrapper.review_skipped = false
    }

    private func reachMilestone() {
        ReviewPromptManager.incrementSession()
        ReviewPromptManager.recordMilestone()
    }

    private func open(_ times: Int) {
        (0..<times).forEach { _ in ReviewPromptManager.recordOpen() }
    }

    // MARK: - Gate
    func testDoesNotAskBeforeTheMilestone() {
        (0..<10).forEach { _ in ReviewPromptManager.incrementSession() }
        open(10)

        XCTAssertFalse(ReviewPromptManager.shouldShow())
    }

    func testDoesNotAskOnTheOpenThatReachedTheMilestone() {
        open(3)
        reachMilestone()

        XCTAssertFalse(ReviewPromptManager.shouldShow(), "opens before the milestone do not count")
    }

    func testAsksTwoOpensAfterTheMilestone() {
        reachMilestone()
        open(1)

        XCTAssertFalse(ReviewPromptManager.shouldShow(), "one open later is too early")

        open(1)

        XCTAssertTrue(ReviewPromptManager.shouldShow())
    }

    // MARK: - Second Chance
    func testAClosedSheetAsksOnceMoreFiveOpensLater() {
        reachMilestone()
        open(2)
        ReviewPromptManager.markShown()
        open(4)

        XCTAssertFalse(ReviewPromptManager.shouldShow())

        open(1)

        XCTAssertTrue(ReviewPromptManager.shouldShow())
    }

    func testAnAnswerEndsIt() {
        reachMilestone()
        open(2)
        ReviewPromptManager.markShown()
        ReviewPromptManager.markAnswered()
        open(20)

        XCTAssertFalse(ReviewPromptManager.shouldShow())
    }

    func testNeverAsksAThirdTime() {
        reachMilestone()
        open(2)
        ReviewPromptManager.markShown()
        open(5)
        ReviewPromptManager.markShown()
        open(20)

        XCTAssertFalse(ReviewPromptManager.shouldShow())
    }

    // MARK: - Milestone
    func testMilestoneIsRecordedOnlyOnce() {
        reachMilestone()
        let first = UserDefaultsWrapper.review_milestone_session_index
        open(1)

        reachMilestone()

        XCTAssertEqual(UserDefaultsWrapper.review_milestone_session_index, first)
        XCTAssertEqual(UserDefaultsWrapper.review_opens, 1, "a repeated milestone does not restart the count")
    }

    // The shown count has to survive sign-out, otherwise a re-signed-in user is asked again.
    func testClearingMilestoneKeepsTheShownCount() {
        ReviewPromptManager.markShown()
        ReviewPromptManager.markAnswered()
        ReviewPromptManager.clearMilestoneTracking()

        XCTAssertEqual(UserDefaultsWrapper.review_milestone_session_index, 0)
        XCTAssertEqual(UserDefaultsWrapper.review_shown_count, 1)

        reachMilestone()
        open(10)

        XCTAssertFalse(ReviewPromptManager.shouldShow())
    }
}
