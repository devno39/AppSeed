//
//  LocalReminderHelper.swift
//  AppSeed
//
//  Created by Claude on 28.07.2026.
//

import Foundation
import UserNotifications

enum ReminderRepeatRule {
    case none
    case daily
    case weekly
    case monthly
    case yearly

    // The day this rule next lands on, on or after `start` and never before `date` itself. A day the
    // month lacks (31st, Feb 29) lands on that month's last day instead of skipping it.
    func nextOccurrence(of date: Date, from start: Date, calendar: Calendar) -> Date? {
        let step: Calendar.Component
        switch self {
        case .monthly: step = .month
        case .yearly: step = .year
        case .none, .daily, .weekly: return nil
        }
        let source = calendar.dateComponents([.year, .month, .day], from: date)
        let from = max(calendar.startOfDay(for: start), calendar.startOfDay(for: date))
        var anchor = DateComponents(year: calendar.component(.year, from: from))
        anchor.month = self == .monthly ? calendar.component(.month, from: from) : source.month
        anchor.day = 1
        guard let firstPeriod = calendar.date(from: anchor), let wanted = source.day else { return nil }

        for offset in 0...1 {
            guard let periodStart = calendar.date(byAdding: step, value: offset, to: firstPeriod),
                  let days = calendar.range(of: .day, in: .month, for: periodStart)?.count,
                  let day = calendar.date(byAdding: .day, value: min(wanted, days) - 1, to: periodStart),
                  day >= from else { continue }
            return day
        }
        return nil
    }
}

struct LocalReminder {
    let id: String
    let title: String
    let body: String
    let date: Date
    let repeatRule: ReminderRepeatRule
    let minutesIntoDay: Int?
    let userInfo: [String: String]

    init(
        id: String,
        title: String,
        body: String,
        date: Date,
        repeatRule: ReminderRepeatRule = .none,
        minutesIntoDay: Int? = nil,
        userInfo: [String: String] = [:]
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.date = date
        self.repeatRule = repeatRule
        self.minutesIntoDay = minutesIntoDay
        self.userInfo = userInfo
    }
}

struct LocalReminderHelper {

    // MARK: - Constants
    static let defaultMinutesIntoDay = 12 * 60
    // iOS keeps 64 pending requests per app; a few one-shots per reminder leave room for the rest.
    static let oneShotCount = 4

    // MARK: - Sync
    // Dropping the previous generation by identifier prefix removes per-item bookkeeping.
    static func sync(prefix: String, reminders: [LocalReminder]) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let obsolete = pending
                .filter { $0.identifier.hasPrefix(prefix) }
                .map(\.identifier)

            if obsolete.isNotEmpty {
                center.removePendingNotificationRequests(withIdentifiers: obsolete)
            }

            reminders.forEach { schedule($0, prefix: prefix) }
        }
    }

    static func cancelAll(prefix: String) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let identifiers = pending
                .filter { $0.identifier.hasPrefix(prefix) }
                .map(\.identifier)
            guard identifiers.isNotEmpty else { return }
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
        }
    }

    // MARK: - Private
    private static func schedule(_ reminder: LocalReminder, prefix: String) {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        content.userInfo = reminder.userInfo

        for (index, trigger) in triggers(for: reminder).enumerated() {
            let suffix = index == 0 ? "" : "_\(index)"
            let request = UNNotificationRequest(
                identifier: "\(prefix)\(reminder.id)\(suffix)",
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(request) { error in
                if let error {
                    log(.error, .notification, "Failed to schedule \(reminder.id): \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - Triggers
    // A repeating trigger on the 29th–31st or Feb 29 silently skips the months or years without
    // that day. Those reminders go out as the next few dates, one-shot, renewed on every sync.
    static func triggers(for reminder: LocalReminder, now: Date = Date(), calendar: Calendar = .current) -> [UNCalendarNotificationTrigger] {
        guard mayBeMissing(reminder, calendar: calendar) else { return [trigger(for: reminder)] }
        return nextFireDates(for: reminder, now: now, calendar: calendar, count: oneShotCount).map {
            UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: $0),
                repeats: false
            )
        }
    }

    static func mayBeMissing(_ reminder: LocalReminder, calendar: Calendar) -> Bool {
        let source = calendar.dateComponents([.month, .day], from: reminder.date)
        let day = source.day ?? 1
        switch reminder.repeatRule {
        case .monthly: return day > 28
        case .yearly: return source.month == 2 && day == 29
        case .none, .daily, .weekly: return false
        }
    }

    static func nextFireDates(for reminder: LocalReminder, now: Date, calendar: Calendar, count: Int) -> [Date] {
        var dates: [Date] = []
        var from = now
        while dates.count < count, let fire = nextFireDate(for: reminder, now: from, calendar: calendar) {
            dates.append(fire)
            from = fire.addingTimeInterval(60)
        }
        return dates
    }

    // The next occurrence at the reminder time; the following one if today's time has passed.
    static func nextFireDate(for reminder: LocalReminder, now: Date, calendar: Calendar) -> Date? {
        let minutes = reminder.minutesIntoDay ?? defaultMinutesIntoDay
        let today = calendar.startOfDay(for: now)
        for start in [today, calendar.date(byAdding: .day, value: 1, to: today)].compactMap({ $0 }) {
            guard let day = reminder.repeatRule.nextOccurrence(of: reminder.date, from: start, calendar: calendar),
                  let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day),
                  fire > now else { continue }
            return fire
        }
        return nil
    }

    static func trigger(for reminder: LocalReminder) -> UNCalendarNotificationTrigger {
        let minutes = reminder.minutesIntoDay ?? defaultMinutesIntoDay
        let calendar = Calendar.current
        let source = calendar.dateComponents([.year, .month, .day, .weekday], from: reminder.date)

        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60

        switch reminder.repeatRule {
        case .none:
            components.year = source.year
            components.month = source.month
            components.day = source.day
        case .daily:
            break
        case .weekly:
            components.weekday = source.weekday
        case .monthly:
            components.day = source.day
        case .yearly:
            components.month = source.month
            components.day = source.day
        }

        return UNCalendarNotificationTrigger(
            dateMatching: components,
            repeats: reminder.repeatRule != .none
        )
    }
}
