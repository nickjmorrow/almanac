import Foundation
import Testing
@testable import AlmanacKit

private let local: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}()

/// 2026-11-01 plus the day offset, at 7 pm.
private func day(_ offset: Int) -> Date {
    let date = local.date(from: DateComponents(year: 2026, month: 11, day: 1 + offset))!
    return local.date(bySettingHour: 19, minute: 0, second: 0, of: date)!
}

private func occurrence(_ series: String, _ offset: Int, title: String? = nil) -> CalEvent {
    CalEvent(id: "\(series)|\(offset)", calendarId: "personal", title: title ?? series,
             start: day(offset), end: day(offset) + 3_600, recurringEventId: series)
}

@Test func cadenceReadsWeeklyEveryOtherWeekMonthlyAndDaily() {
    #expect(Series.cadence(of: [0, 7, 14, 21].map(day), calendar: local) == .weekly(1))
    #expect(Series.cadence(of: [0, 14, 28].map(day), calendar: local) == .weekly(2))
    #expect(Series.cadence(of: [0, 30, 60, 91].map(day), calendar: local) == .monthly(1))
    #expect(Series.cadence(of: [0, 1, 2].map(day), calendar: local) == .daily(1))
    #expect(Series.cadence(of: [day(0)], calendar: local) == .irregular)
}

@Test func oneMovedDateDoesNotChangeTheCadence() {
    #expect(Series.cadence(of: [0, 7, 15, 21, 28].map(day), calendar: local) == .weekly(1))
}

@Test func oneOffEventsAreNotSeries() {
    let single = CalEvent(id: "x", calendarId: "personal", title: "Once", start: day(0), end: day(0) + 3_600)
    #expect(Series.all(in: [single], now: day(0), calendar: local).isEmpty)
}

@Test func seriesSortByCadenceThenNextDateAndUseTheNextTitle() {
    let events = [
        occurrence("club", 0), occurrence("club", 14), occurrence("club", 28),
        occurrence("lesson", 3), occurrence("lesson", 10), occurrence("lesson", 17, title: "Lesson (moved)"),
        occurrence("run", 1), occurrence("run", 8), occurrence("run", 15),
    ]
    let series = Series.all(in: events, now: day(9), calendar: local)
    #expect(series.map(\.id) == ["lesson", "run", "club"])
    #expect(series[0].next?.start == day(10))
    #expect(series[0].upcoming(now: day(9)).count == 2)
    #expect(series[0].title == "lesson")
}

@Test func aSeriesWithNothingLeftHasNoNextDate() {
    let series = Series.all(in: [occurrence("old", 0), occurrence("old", 7)], now: day(30), calendar: local)
    #expect(series.first?.next == nil)
    #expect(series.first?.latest.start == day(7))
}

@Test func theRuleDecidesTheCadenceOverTheGaps() {
    // Dates a week apart (a moved date, say), but the rule says every other week.
    var events = [occurrence("club", 0), occurrence("club", 7)]
    for index in events.indices { events[index].recurrence = Recurrence(.weekly([1]), interval: 2) }
    #expect(Series.all(in: events, now: day(0), calendar: local).first?.cadence == .weekly(2))
}

@Test func cadenceHeadingsReadInWords() {
    #expect(Cadence.weekly(1).title == "Every week")
    #expect(Cadence.weekly(2).title == "Every other week")
    #expect(Cadence.monthly(3).title == "Every 3 months")
}

@Test func scheduleNamesTheDayInPlainWords() {
    let english = Locale(identifier: "en_US")
    // 2026-11-15 is a Sunday.
    let fifteenth = local.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 19))!
    #expect(Series.schedule(.monthly, start: fifteenth, calendar: local, locale: english) == "On the 15th")
    #expect(Series.schedule(Recurrence(.monthlyOn(ordinal: 1, weekday: 5)), start: fifteenth, calendar: local, locale: english)
        == "On the first Thursday")
    #expect(Series.schedule(Recurrence(.monthlyOn(ordinal: Recurrence.lastOrdinal, weekday: 6)), start: fifteenth,
                            calendar: local, locale: english) == "On the last Friday")
    #expect(Series.schedule(.weekly([2, 5]), start: fifteenth, calendar: local, locale: english) == "Mondays and Thursdays")
    #expect(Series.schedule(.weekdays, start: fifteenth, calendar: local, locale: english) == "Weekdays")
    #expect(Series.schedule(.yearly, start: fifteenth, calendar: local, locale: english) == "Every Nov 15")
}
