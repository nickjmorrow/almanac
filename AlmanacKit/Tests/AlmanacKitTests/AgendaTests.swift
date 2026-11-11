import Foundation
import Testing
@testable import AlmanacKit

private let local: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}()

/// 2026-11-01 plus the day offset, at the given hour.
private func at(_ dayOffset: Int, _ hour: Int = 0) -> Date {
    let day = local.date(from: DateComponents(year: 2026, month: 11, day: 1 + dayOffset))!
    return local.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
}

private func event(_ id: String, _ start: Date, _ end: Date, allDay: Bool = false) -> CalEvent {
    CalEvent(id: id, calendarId: "personal", title: id, start: start, end: end, isAllDay: allDay)
}

@Test func daysWithoutEventsAreLeftOut() {
    let days = Agenda.days(events: [event("a", at(0, 9), at(0, 10)), event("b", at(3, 9), at(3, 10))],
                           from: at(0), through: at(6), calendar: local)
    #expect(days.map(\.day) == [at(0), at(3)])
}

@Test func allDayComesFirstThenByStart() {
    let events = [event("late", at(0, 15), at(0, 16)), event("early", at(0, 8), at(0, 9)),
                  event("holiday", at(0), at(1), allDay: true)]
    let days = Agenda.days(events: events, from: at(0), through: at(0), calendar: local)
    #expect(days[0].events.map(\.id) == ["holiday", "early", "late"])
}

@Test func multiDayEventShowsOnEachDayButNotTheExclusiveEnd() {
    let trip = event("trip", at(1), at(3), allDay: true)
    let days = Agenda.days(events: [trip], from: at(0), through: at(6), calendar: local)
    #expect(days.map(\.day) == [at(1), at(2)])
}

@Test func eventPastMidnightShowsOnBothDays() {
    let party = event("party", at(0, 22), at(1, 2))
    let days = Agenda.days(events: [party], from: at(0), through: at(1), calendar: local)
    #expect(days.map(\.day) == [at(0), at(1)])
}

@Test func clampedToTheRange() {
    let trip = event("trip", at(-5), at(10), allDay: true)
    let days = Agenda.days(events: [trip], from: at(0), through: at(2), calendar: local)
    #expect(days.map(\.day) == [at(0), at(1), at(2)])
}

@Test func includedDayShowsEvenWhenEmpty() {
    let days = Agenda.days(events: [event("a", at(3, 9), at(3, 10))], from: at(0), through: at(6),
                           including: at(1, 12), calendar: local)
    #expect(days.map(\.day) == [at(1), at(3)])
    #expect(days[0].events.isEmpty)
}
