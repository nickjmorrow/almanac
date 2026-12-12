import Foundation

/// What the widgets show, worked out from the cache so the widget views stay dumb.
public struct WidgetContent: Sendable {
    public struct Row: Sendable, Hashable {
        public var colorHex: String
        public var time: String
        public var title: String
        /// "Tomorrow" or "Wed, Nov 4", on the first row of each day after today.
        public var startsDay: String?
    }

    /// A day label or an event, one line of the list.
    public enum Line: Hashable, Sendable {
        case day(String)
        case event(Row)
    }

    /// "SUN · NOV 1"
    public var dayLabel: String
    public var weatherSymbol: String?
    /// "54°/41°"
    public var temperatures: String?
    public var moonSymbol: String
    public var cardName: String?
    /// Upcoming events in order, today's first.
    public var rows: [Row]
    /// Every upcoming event on the first row's day, including any past what `rows` holds: the "and N more" count.
    public var firstDayCount = 0
    public var reloadAt: Date

    /// The rows with a label line before each later day's first event.
    public var lines: [Line] {
        rows.flatMap { row in
            row.startsDay.map { [Line.day($0), .event(row)] } ?? [.event(row)]
        }
    }
}

public enum WidgetModel {
    /// More than either widget fits; each view takes what it has room for.
    private static let maxRows = 8

    public static func entry(cache: AlmanacCache, now: Date, calendar: Calendar = .current) -> WidgetContent {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today

        let visible = cache.visibleEvents(on: .widgets)
        let upcoming = visible.filter { $0.end > now }
            .sorted { order($0, $1, today: today, calendar: calendar) }
        let shown = Array(upcoming.prefix(maxRows))

        let timeStyle = Date.FormatStyle(date: .omitted, time: .shortened, locale: calendar.locale ?? .current,
                                         calendar: calendar, timeZone: calendar.timeZone)
        let dayStyle = Date.FormatStyle(locale: calendar.locale ?? .current, calendar: calendar, timeZone: calendar.timeZone)
        var rows: [WidgetContent.Row] = []
        var lastDay = today
        for event in shown {
            let day = shownDay(event, today: today, calendar: calendar)
            var label: String?
            if day != lastDay {
                label = day == tomorrow ? "Tomorrow" : day.formatted(dayStyle.weekday(.abbreviated).month(.abbreviated).day())
                lastDay = day
            }
            rows.append(WidgetContent.Row(colorHex: ColorEngine.decide(event, cache: cache).hex,
                                          time: event.isAllDay ? "All day" : event.start.formatted(timeStyle),
                                          title: event.title,
                                          startsDay: label))
        }

        let forecast = cache.forecast.first { calendar.isDate($0.date, inSameDayAs: now) }
        let draw = TarotSource.draw(on: now, in: cache.tarotDraws, calendar: calendar)
        let weekday = now.formatted(dayStyle.weekday(.abbreviated)).uppercased()
        let date = now.formatted(dayStyle.month(.abbreviated).day()).uppercased()

        // Refresh when the first shown event ends (it drops off) or at midnight, whichever is sooner.
        let reloadAt = min(shown.first?.end ?? tomorrow, tomorrow)

        return WidgetContent(
            dayLabel: "\(weekday) · \(date)",
            weatherSymbol: forecast?.symbol,
            temperatures: forecast.map { "\(Int($0.high.rounded()))°/\(Int($0.low.rounded()))°" },
            moonSymbol: MoonPhase.on(now, calendar: calendar).symbol,
            cardName: draw.flatMap { TarotDeck.card($0.cardID)?.name },
            rows: rows,
            firstDayCount: upcoming.prefix { event in
                shown.first.map { shownDay($0, today: today, calendar: calendar) == shownDay(event, today: today, calendar: calendar) }
                    ?? false
            }.count,
            reloadAt: reloadAt
        )
    }

    /// The day an event is listed under: an event that started earlier and is still on shows under today.
    private static func shownDay(_ event: CalEvent, today: Date, calendar: Calendar) -> Date {
        max(calendar.startOfDay(for: event.start), today)
    }

    /// By day, then all-day events first, then by start time.
    private static func order(_ a: CalEvent, _ b: CalEvent, today: Date, calendar: Calendar) -> Bool {
        let dayA = shownDay(a, today: today, calendar: calendar)
        let dayB = shownDay(b, today: today, calendar: calendar)
        if dayA != dayB { return dayA < dayB }
        if a.isAllDay != b.isAllDay { return a.isAllDay }
        return a.start < b.start
    }
}
