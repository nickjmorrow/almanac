import Foundation
import Testing
@testable import AlmanacKit

private let local: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}()

/// Nov 2026: the 6th is a Friday.
private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    local.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
}

private func event(_ id: String, _ start: Date, _ end: Date, allDay: Bool = false) -> CalEvent {
    CalEvent(id: id, calendarId: "primary", title: id, start: start, end: end, isAllDay: allDay)
}

@Test func nonOverlappingGetOneColumn() {
    let placed = DayLayout.place([event("a", at(3, 9), at(3, 10)), event("b", at(3, 10), at(3, 11))], on: at(3, 0), calendar: local)
    #expect(placed.map(\.column) == [0, 0])
    #expect(placed.map(\.columns) == [1, 1])
}

@Test func twoOverlappingSplit() {
    let placed = DayLayout.place([event("b", at(3, 10), at(3, 12)), event("a", at(3, 9), at(3, 11))], on: at(3, 0), calendar: local)
    #expect(placed.map(\.id) == ["a", "b"])
    #expect(placed.map(\.column) == [0, 1])
    #expect(placed.map(\.columns) == [2, 2])
}

@Test func chainOfThreeSharesWidth() {
    // a overlaps b, b overlaps c, a and c don't touch: c reuses a's column.
    let events = [event("a", at(3, 9), at(3, 10)), event("b", at(3, 9, 30), at(3, 10, 30)), event("c", at(3, 10), at(3, 11))]
    let placed = DayLayout.place(events, on: at(3, 0), calendar: local)
    #expect(placed.map(\.column) == [0, 1, 0])
    #expect(placed.map(\.columns) == [2, 2, 2])
}

@Test func multiDayEventSplitsAcrossDays() {
    let late = event("late", at(6, 22), at(7, 2))
    let friday = DayLayout.place([late], on: at(6, 12), calendar: local)
    let saturday = DayLayout.place([late], on: at(7, 12), calendar: local)
    #expect(friday.count == 1 && friday[0].start == at(6, 22) && friday[0].end == at(7, 0))
    #expect(saturday.count == 1 && saturday[0].start == at(7, 0) && saturday[0].end == at(7, 2))
    #expect(DayLayout.place([late], on: at(8, 0), calendar: local).isEmpty)
}

@Test func allDayExcludedFromTimed() {
    let trip = event("trip", at(3, 0), at(5, 0), allDay: true)
    let lunch = event("lunch", at(4, 12), at(4, 13))
    #expect(DayLayout.place([trip, lunch], on: at(4, 0), calendar: local).map(\.id) == ["lunch"])
    #expect(DayLayout.allDay([trip, lunch], on: at(3, 0), calendar: local).map(\.id) == ["trip"])
    #expect(DayLayout.allDay([trip, lunch], on: at(4, 0), calendar: local).map(\.id) == ["trip"])
    // End is exclusive: the trip is over by the 5th.
    #expect(DayLayout.allDay([trip], on: at(5, 0), calendar: local).isEmpty)
}
