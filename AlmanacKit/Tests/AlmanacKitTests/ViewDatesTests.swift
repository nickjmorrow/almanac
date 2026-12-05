import Foundation
import Testing
@testable import AlmanacKit

struct ViewDatesTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        return calendar
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func month(of date: Date) -> Int {
        calendar.component(.month, from: date)
    }

    /// The week of Sun Nov 29 – Sat Dec 5 is titled December, but its first day is in November: switching to Month
    /// or to the year opened November.
    @Test func aWeekStartingLastMonthKeepsItsTitlesMonth() {
        let week = day(2026, 11, 29), today = day(2026, 12, 5)
        let monthTop = ViewDates.switching(from: .week, to: .month, firstDay: week, today: today, calendar: calendar)
        #expect(month(of: ViewDates.focus(of: monthTop, in: .month, calendar: calendar)) == 12)
        let year = ViewDates.switching(from: .week, to: .year, firstDay: week, today: today, calendar: calendar)
        #expect(month(of: year) == 12)
    }

    @Test func monthToYearAndBackKeepsTheMonth() {
        let today = day(2026, 12, 5)
        let top = ViewDates.monthTop(forMonthOf: day(2026, 3, 10), calendar: calendar)
        let year = ViewDates.switching(from: .month, to: .year, firstDay: top, today: today, calendar: calendar)
        #expect(month(of: year) == 3)
        let back = ViewDates.switching(from: .year, to: .month, firstDay: year, today: today, calendar: calendar)
        #expect(back == top)
    }

    @Test func leavingMonthLandsOnTodayOrTheFirst() {
        let today = day(2026, 12, 5)
        let december = ViewDates.monthTop(forMonthOf: today, calendar: calendar)
        #expect(ViewDates.switching(from: .month, to: .day, firstDay: december, today: today, calendar: calendar) == today)
        let march = ViewDates.monthTop(forMonthOf: day(2027, 3, 1), calendar: calendar)
        #expect(ViewDates.switching(from: .month, to: .week, firstDay: march, today: today, calendar: calendar)
            == day(2027, 3, 1))
    }

    @Test func dayAndWeekKeepTheirDay() {
        let today = day(2026, 12, 5), week = day(2026, 11, 29)
        #expect(ViewDates.switching(from: .week, to: .day, firstDay: week, today: today, calendar: calendar) == week)
        #expect(ViewDates.switching(from: .day, to: .week, firstDay: today, today: today, calendar: calendar) == today)
    }
}
