import Foundation
import Testing
@testable import AlmanacKit

private let chicago: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Chicago")!
    return calendar
}()

private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    chicago.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
}

private func slot(from: Double, to: Double) -> DateInterval {
    DragSlot.interval(on: at(3, 0), fromMinute: from, toMinute: to, calendar: chicago)
}

@Test func dragDownGivesTheDraggedRange() {
    #expect(slot(from: 9 * 60, to: 10 * 60 + 30) == DateInterval(start: at(3, 9), end: at(3, 10, 30)))
}

@Test func endsSnapToTheNearestQuarterHour() {
    #expect(slot(from: 9 * 60 + 7, to: 10 * 60 + 22) == DateInterval(start: at(3, 9), end: at(3, 10, 15)))
}

@Test func dragUpGivesTheSameRange() {
    #expect(slot(from: 10 * 60 + 30, to: 9 * 60) == DateInterval(start: at(3, 9), end: at(3, 10, 30)))
}

@Test func aTinyDragBecomesThirtyMinutes() {
    #expect(slot(from: 14 * 60 + 2, to: 14 * 60 + 6) == DateInterval(start: at(3, 14), end: at(3, 14, 30)))
}

@Test func dragPastMidnightEndsAtMidnight() {
    #expect(slot(from: 22 * 60, to: 1_600) == DateInterval(start: at(3, 22), end: at(4, 0)))
}

@Test func aTinyDragAtTheBottomKeepsThirtyMinutesInsideTheDay() {
    #expect(slot(from: 23 * 60 + 50, to: 23 * 60 + 55) == DateInterval(start: at(3, 23, 30), end: at(4, 0)))
}

@Test func dragAboveTheTopStartsAtMidnight() {
    #expect(slot(from: 120, to: -40) == DateInterval(start: at(3, 0), end: at(3, 2)))
}
