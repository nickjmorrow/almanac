import Foundation
import Testing
@testable import AlmanacKit

struct ShownRangeTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    @Test func startsAsAWindowAroundToday() {
        let range = ShownRange(around: day(2026, 6, 15), pastDays: 60, futureDays: 400, calendar: calendar)
        #expect(range.first == day(2026, 4, 16))
        #expect(range.last == day(2027, 7, 20))
        #expect(range.days(calendar: calendar).count == 461)
    }

    /// The year view on the current year: January to the window's start was dimmed and couldn't be opened.
    @Test func openingThisYearReachesBackToJanuary() {
        var range = ShownRange(around: day(2026, 6, 15), pastDays: 60, futureDays: 400, calendar: calendar)
        let grew = range.include(yearOf: day(2026, 3, 1), calendar: calendar)
        #expect(grew)
        #expect(range.first == day(2026, 1, 1))
        #expect(range.last == day(2027, 7, 20))
    }

    @Test func aYearFarOutWidensBothWays() {
        var range = ShownRange(around: day(2026, 6, 15), pastDays: 60, futureDays: 400, calendar: calendar)
        range.include(yearOf: day(2024, 8, 1), calendar: calendar)
        range.include(yearOf: day(2028, 2, 1), calendar: calendar)
        #expect(range.first == day(2024, 1, 1))
        #expect(range.last == day(2028, 12, 31))
    }

    @Test func aYearAlreadyShownChangesNothing() {
        var range = ShownRange(around: day(2026, 6, 15), pastDays: 200, futureDays: 400, calendar: calendar)
        let grew = range.include(yearOf: day(2026, 3, 1), calendar: calendar)
        #expect(!grew)
    }

    /// The Mac sidebar's list jumped to late March when the year view opened: the year's months were inserted above
    /// the selected day. Opening the year leaves the list's start where it was.
    @Test func openingAYearDoesNotMoveTheListStart() {
        var range = ShownRange(around: day(2026, 12, 5), pastDays: 60, futureDays: 400, calendar: calendar)
        let before = range.listStart(selected: day(2026, 12, 2), calendar: calendar)
        range.include(yearOf: day(2026, 12, 2), calendar: calendar)
        #expect(range.first == day(2026, 1, 1))
        #expect(range.listStart(selected: day(2026, 12, 2), calendar: calendar) == before)
        #expect(before == day(2026, 10, 6))
    }

    @Test func anEarlierSelectedDayStartsTheListAtItsMonth() {
        var range = ShownRange(around: day(2026, 12, 5), pastDays: 60, futureDays: 400, calendar: calendar)
        range.include(yearOf: day(2026, 3, 1), calendar: calendar)
        #expect(range.listStart(selected: day(2026, 3, 18), calendar: calendar) == day(2026, 3, 1))
    }

    @Test func theListNeverStartsBeforeWhatWasRead() {
        let range = ShownRange(around: day(2026, 12, 5), pastDays: 60, futureDays: 400, calendar: calendar)
        #expect(range.listStart(selected: day(2026, 3, 18), calendar: calendar) == range.first)
    }
}
