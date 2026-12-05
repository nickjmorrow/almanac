import EventKit
import Foundation
import Testing
@testable import AlmanacKit

@Test func eventIdRoundTrips() throws {
    let start = Date(timeIntervalSince1970: 1_793_628_000)
    let id = EventKitMapping.eventId(external: "abc123@google.com", start: start)
    #expect(id == "abc123@google.com|1793628000")
    let parsed = try #require(EventKitMapping.parse(id))
    #expect(parsed.external == "abc123@google.com")
    #expect(parsed.start == start)
}

@Test func eventIdKeepsPipesInExternalId() throws {
    let parsed = try #require(EventKitMapping.parse("a|b|1793628000"))
    #expect(parsed.external == "a|b")
}

@Test func weeklyRuleUsesWeekdays() {
    let rule = EventKitMapping.rule(.weekly([3]))
    #expect(rule.frequency == .weekly)
    #expect(rule.daysOfTheWeek == [EKRecurrenceDayOfWeek(.tuesday)])
}

@Test func weekdaysRuleIsMondayToFriday() {
    let rule = EventKitMapping.rule(.weekdays)
    #expect(rule.frequency == .weekly)
    #expect(rule.daysOfTheWeek?.map(\.dayOfTheWeek) == [.monday, .tuesday, .wednesday, .thursday, .friday])
}

@Test func simpleRulesMapFrequency() {
    #expect(EventKitMapping.rule(.daily).frequency == .daily)
    #expect(EventKitMapping.rule(.monthly).frequency == .monthly)
    #expect(EventKitMapping.rule(.yearly).frequency == .yearly)
}

@Test func ruleCarriesIntervalAndEndOfLastDay() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    let lastDay = try #require(calendar.date(from: DateComponents(year: 2027, month: 2, day: 5)))
    let rule = EventKitMapping.rule(Recurrence(.weekly([3]), interval: 2, until: lastDay), calendar: calendar)
    #expect(rule.interval == 2)
    #expect(rule.recurrenceEnd?.endDate == lastDay.addingTimeInterval(24 * 3_600 - 1))
}

@Test func nthWeekdayRuleUsesWeekNumber() {
    let rule = EventKitMapping.rule(Recurrence(.monthlyOn(ordinal: 2, weekday: 6)))
    #expect(rule.frequency == .monthly)
    #expect(rule.daysOfTheWeek == [EKRecurrenceDayOfWeek(.friday, weekNumber: 2)])
}

@Test func alarmsBecomeMinutesBefore() {
    #expect(EventKitMapping.minutes([EKAlarm(relativeOffset: -1800), EKAlarm(relativeOffset: 0)]) == [30, 0])
    #expect(EventKitMapping.minutes(nil) == [])
}

@Test func googleAccountsAreRecognized() {
    #expect(EventKitMapping.isGoogleAccount("alice@gmail.com"))
    #expect(EventKitMapping.isGoogleAccount("Google"))
    #expect(!EventKitMapping.isGoogleAccount("iCloud"))
    #expect(!EventKitMapping.isGoogleAccount(nil))
}

@Test func newNonGoogleCalendarsStartHidden() {
    var cache = AlmanacCache()
    let personal = CalendarInfo(id: "personal", name: "Personal", colorHex: "#C2A453", account: "alice@gmail.com")
    let home = CalendarInfo(id: "home", name: "Home", colorHex: "#4F8A8B", account: "iCloud")
    cache.updateCalendars([personal, home])
    #expect(cache.hiddenCalendarIds == ["home"])

    // Once the user unhides it, a later refresh leaves it visible.
    cache.hiddenCalendarIds = []
    cache.updateCalendars([personal, home])
    #expect(cache.hiddenCalendarIds.isEmpty)
}

@Test func nothingHiddenWithoutAGoogleAccount() {
    var cache = AlmanacCache()
    cache.updateCalendars([CalendarInfo(id: "home", name: "Home", colorHex: "#4F8A8B", account: "iCloud")])
    #expect(cache.hiddenCalendarIds.isEmpty)
}

@Test func ruleRoundTripsThroughRecurrence() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    let start = calendar.date(from: DateComponents(year: 2026, month: 11, day: 5, hour: 19))!
    let cases: [Recurrence] = [
        .daily, .weekdays, Recurrence(.weekly([2, 5]), interval: 2), .monthly,
        Recurrence(.monthlyOn(ordinal: 1, weekday: 5)), Recurrence(.monthlyOn(ordinal: Recurrence.lastOrdinal, weekday: 6)),
        .yearly,
    ]
    for recurrence in cases {
        let rule = EventKitMapping.rule(recurrence, calendar: calendar)
        #expect(EventKitMapping.recurrence(rule, start: start, calendar: calendar) == recurrence)
    }
}

@Test func aWeeklyRuleWithoutDaysFallsOnTheStartsWeekday() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    // A Thursday.
    let start = calendar.date(from: DateComponents(year: 2026, month: 11, day: 5, hour: 19))!
    let rule = EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil)
    #expect(EventKitMapping.recurrence(rule, start: start, calendar: calendar) == .weekly([5]))
}
