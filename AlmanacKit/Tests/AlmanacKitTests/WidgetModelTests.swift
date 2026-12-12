import Foundation
import Testing
@testable import AlmanacKit

private let local: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    calendar.locale = Locale(identifier: "en_US")
    return calendar
}()

/// Sunday 2026-11-01 at the given hour.
private func at(_ dayOffset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    let day = local.date(from: DateComponents(year: 2026, month: 11, day: 1 + dayOffset))!
    return local.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
}

private func cache(_ events: [CalEvent]) -> AlmanacCache {
    var cache = AlmanacCache()
    cache.calendars = [CalendarInfo(id: "personal", name: "Personal", colorHex: "#C2A453", isPrimary: true)]
    cache.events = events
    cache.forecast = [DayForecast(date: at(0, 0), symbol: "sun.max", high: 54.4, low: 40.6, precipChance: 0)]
    cache.tarotDraws = [TarotDraw(cardID: "the-fool", date: at(0, 0, 1))]
    return cache
}

private func event(_ id: String, _ start: Date, _ end: Date, colorId: String? = nil) -> CalEvent {
    CalEvent(id: id, calendarId: "personal", title: id, start: start, end: end, colorId: colorId)
}

@Test func labelHasDayDateWeatherMoonAndCard() {
    let content = WidgetModel.entry(cache: cache([]), now: at(0, 10), calendar: local)
    #expect(content.dayLabel == "SUN · NOV 1")
    #expect(content.weatherSymbol == "sun.max")
    #expect(content.temperatures == "54°/41°")
    #expect(content.moonSymbol == MoonPhase.on(at(0, 10), calendar: local).symbol)
    #expect(content.cardName == "The Fool")
}

@Test func upcomingEventsInOrder() {
    let events = [
        event("done", at(0, 8), at(0, 9)),
        event("trivia", at(0, 19), at(0, 21), colorId: "3"),
        event("a", at(0, 11), at(0, 12)),
        event("b", at(0, 13), at(0, 14)),
    ]
    let content = WidgetModel.entry(cache: cache(events), now: at(0, 10), calendar: local)
    #expect(content.rows.map(\.title) == ["a", "b", "trivia"])
    #expect(content.rows.allSatisfy { $0.startsDay == nil })
    #expect(content.reloadAt == at(0, 12))
}

@Test func ongoingEventComesFirst() {
    let events = [event("standup", at(0, 11), at(0, 12)), event("lunch", at(0, 9, 30), at(0, 10, 30))]
    let content = WidgetModel.entry(cache: cache(events), now: at(0, 10), calendar: local)
    #expect(content.rows.map(\.title) == ["lunch", "standup"])
}

@Test func laterDaysCarryADayLabel() {
    let events = [
        event("done", at(0, 8), at(0, 9)),
        event("standup", at(1, 9), at(1, 9, 30)),
        event("review", at(1, 14), at(1, 15)),
        event("dentist", at(2, 9), at(2, 10)),
    ]
    let content = WidgetModel.entry(cache: cache(events), now: at(0, 20), calendar: local)
    #expect(content.rows.map(\.startsDay) == ["Tomorrow", nil, "Tue, Nov 3"])
    #expect(content.reloadAt == at(1, 0))
}

@Test func linesPutDayLabelsBeforeTheirEvents() {
    let events = [
        event("a", at(0, 11), at(0, 12)),
        event("standup", at(1, 9), at(1, 9, 30)),
        event("review", at(1, 14), at(1, 15)),
    ]
    let content = WidgetModel.entry(cache: cache(events), now: at(0, 10), calendar: local)
    let row = { (title: String) in content.rows.first { $0.title == title }! }
    #expect(content.lines == [.event(row("a")), .day("Tomorrow"), .event(row("standup")), .event(row("review"))])
}

@Test func atMostEightRows() {
    let events = (0..<12).map { event("e\($0)", at(0, 11) + Double($0) * 60, at(0, 12)) }
    let content = WidgetModel.entry(cache: cache(events), now: at(0, 10), calendar: local)
    #expect(content.rows.count == 8)
    // "and N more" counts the whole day, past the rows kept.
    #expect(content.firstDayCount == 12)
}

@Test func firstDayCountIsTheHeadingDayOnly() {
    let events = [event("a", at(0, 11), at(0, 12)), event("b", at(0, 14), at(0, 15)), event("c", at(1, 9), at(1, 10))]
    #expect(WidgetModel.entry(cache: cache(events), now: at(0, 10), calendar: local).firstDayCount == 2)
    // With nothing left today, the heading is tomorrow and so is the count.
    #expect(WidgetModel.entry(cache: cache(events), now: at(0, 16), calendar: local).firstDayCount == 1)
}

@Test func emptyShowsNothing() {
    let content = WidgetModel.entry(cache: cache([]), now: at(0, 10), calendar: local)
    #expect(content.rows.isEmpty)
    #expect(content.reloadAt == at(1, 0))
}

@Test func rowsCarryCategoryColor() {
    var c = cache([event("trivia", at(0, 19), at(0, 21), colorId: "3")])
    c.eventColors = ["3": "#8e24aa"]
    let content = WidgetModel.entry(cache: c, now: at(0, 10), calendar: local)
    #expect(content.rows.first?.colorHex == "#8e24aa")
}
