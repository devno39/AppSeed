//
//  LocalReminderHelperTests.swift
//  AppSeedTests
//
//  Created by Claude on 29.07.2026.
//

import XCTest
@testable import AppSeed

final class LocalReminderHelperTests: XCTestCase {

    private let calendar = Calendar.current

    private func reminder(
        date: Date,
        rule: ReminderRepeatRule,
        minutesIntoDay: Int? = nil
    ) -> LocalReminder {
        LocalReminder(
            id: "1",
            title: "t",
            body: "b",
            date: date,
            repeatRule: rule,
            minutesIntoDay: minutesIntoDay
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    // MARK: - Fire Time
    func testDefaultFireTimeIsMidday() {
        let trigger = LocalReminderHelper.trigger(for: reminder(date: date(2026, 5, 12), rule: .none))

        XCTAssertEqual(trigger.dateComponents.hour, 12)
        XCTAssertEqual(trigger.dateComponents.minute, 0)
    }

    func testMinutesIntoDayBecomesHourAndMinute() {
        let trigger = LocalReminderHelper.trigger(
            for: reminder(date: date(2026, 5, 12), rule: .none, minutesIntoDay: 9 * 60 + 45)
        )

        XCTAssertEqual(trigger.dateComponents.hour, 9)
        XCTAssertEqual(trigger.dateComponents.minute, 45)
    }

    // MARK: - Repeat Rules
    // Each rule drops the components above its period — that is what makes it repeat.
    func testOneOffCarriesTheFullDate() {
        let trigger = LocalReminderHelper.trigger(for: reminder(date: date(2026, 5, 12), rule: .none))

        XCTAssertFalse(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents.year, 2026)
        XCTAssertEqual(trigger.dateComponents.month, 5)
        XCTAssertEqual(trigger.dateComponents.day, 12)
    }

    func testDailyCarriesTimeOnly() {
        let trigger = LocalReminderHelper.trigger(for: reminder(date: date(2026, 5, 12), rule: .daily))

        XCTAssertTrue(trigger.repeats)
        XCTAssertNil(trigger.dateComponents.day)
        XCTAssertNil(trigger.dateComponents.month)
        XCTAssertNil(trigger.dateComponents.year)
    }

    func testWeeklyCarriesWeekdayOnly() {
        let source = date(2026, 5, 12)
        let trigger = LocalReminderHelper.trigger(for: reminder(date: source, rule: .weekly))

        XCTAssertTrue(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents.weekday, calendar.component(.weekday, from: source))
        XCTAssertNil(trigger.dateComponents.day)
    }

    func testMonthlyCarriesDayOnly() {
        let trigger = LocalReminderHelper.trigger(for: reminder(date: date(2026, 5, 12), rule: .monthly))

        XCTAssertTrue(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents.day, 12)
        XCTAssertNil(trigger.dateComponents.month)
    }

    func testYearlyCarriesMonthAndDay() {
        let trigger = LocalReminderHelper.trigger(for: reminder(date: date(2026, 5, 12), rule: .yearly))

        XCTAssertTrue(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents.month, 5)
        XCTAssertEqual(trigger.dateComponents.day, 12)
        XCTAssertNil(trigger.dateComponents.year)
    }

    // MARK: - Month End
    private var istanbul: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testOnlyDaysAMonthCanLackAreMissing() {
        let cal = istanbul
        XCTAssertTrue(LocalReminderHelper.mayBeMissing(reminder(date: date(2025, 1, 31, 0, in: cal), rule: .monthly), calendar: cal))
        XCTAssertFalse(LocalReminderHelper.mayBeMissing(reminder(date: date(2025, 1, 28, 0, in: cal), rule: .monthly), calendar: cal))
        XCTAssertTrue(LocalReminderHelper.mayBeMissing(reminder(date: date(2024, 2, 29, 0, in: cal), rule: .yearly), calendar: cal))
        XCTAssertFalse(LocalReminderHelper.mayBeMissing(reminder(date: date(2024, 3, 31, 0, in: cal), rule: .yearly), calendar: cal))
    }

    func testMonthlyOn31stFiresOnTheLastDayOfAShortMonth() {
        let cal = istanbul
        let model = reminder(date: date(2025, 1, 31, 0, in: cal), rule: .monthly, minutesIntoDay: 20 * 60)

        let fire = LocalReminderHelper.nextFireDate(for: model, now: date(2027, 2, 10, 9, in: cal), calendar: cal)

        XCTAssertEqual(fire, date(2027, 2, 28, 20, in: cal))
    }

    func testAPassedReminderTimeMovesToTheNextOccurrence() {
        let cal = istanbul
        let model = reminder(date: date(2025, 1, 31, 0, in: cal), rule: .monthly, minutesIntoDay: 9 * 60)

        let fire = LocalReminderHelper.nextFireDate(for: model, now: date(2027, 3, 31, 10, in: cal), calendar: cal)

        XCTAssertEqual(fire, date(2027, 4, 30, 9, in: cal))
    }

    func testSeveralDatesAreQueuedAhead() {
        let cal = istanbul
        let model = reminder(date: date(2025, 1, 31, 0, in: cal), rule: .monthly, minutesIntoDay: 9 * 60)

        let dates = LocalReminderHelper.nextFireDates(for: model, now: date(2027, 1, 10, 0, in: cal), calendar: cal, count: 4)

        XCTAssertEqual(dates, [
            date(2027, 1, 31, 9, in: cal),
            date(2027, 2, 28, 9, in: cal),
            date(2027, 3, 31, 9, in: cal),
            date(2027, 4, 30, 9, in: cal)
        ])
    }

    func testLeapDayFiresOnFebruary28thInOtherYears() {
        let cal = istanbul
        let model = reminder(date: date(2024, 2, 29, 0, in: cal), rule: .yearly, minutesIntoDay: 9 * 60)

        let fire = LocalReminderHelper.nextFireDate(for: model, now: date(2027, 1, 10, 0, in: cal), calendar: cal)

        XCTAssertEqual(fire, date(2027, 2, 28, 9, in: cal))
    }

    func testAFutureStartIsNotFiredEarly() {
        let cal = istanbul
        let model = reminder(date: date(2027, 5, 31, 0, in: cal), rule: .monthly, minutesIntoDay: 9 * 60)

        let fire = LocalReminderHelper.nextFireDate(for: model, now: date(2027, 1, 10, 0, in: cal), calendar: cal)

        XCTAssertEqual(fire, date(2027, 5, 31, 9, in: cal))
    }

    func testMonthEndDaysGoOutAsOneShotsAndOtherDaysRepeat() {
        let cal = istanbul
        let monthEnd = LocalReminderHelper.triggers(for: reminder(date: date(2025, 1, 31, 0, in: cal), rule: .monthly), calendar: cal)
        let midMonth = LocalReminderHelper.triggers(for: reminder(date: date(2025, 1, 12, 0, in: cal), rule: .monthly), calendar: cal)

        XCTAssertEqual(monthEnd.count, LocalReminderHelper.oneShotCount)
        XCTAssertTrue(monthEnd.allSatisfy { !$0.repeats })
        XCTAssertEqual(midMonth.count, 1)
        XCTAssertTrue(midMonth[0].repeats)
    }
}
