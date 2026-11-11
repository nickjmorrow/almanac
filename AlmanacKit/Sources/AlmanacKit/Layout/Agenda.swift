import Foundation

/// One day of the agenda list: the events on it, all-day first.
public struct AgendaDay: Identifiable, Sendable {
    public var day: Date
    public var events: [CalEvent]
    public var id: Date { day }
}

public enum Agenda {
    /// Days from `first` through `last` that have events, plus `including` even when it's empty.
    /// An event shows on every day it covers; an all-day event ends exclusive, so it doesn't spill onto the next day.
    public static func days(events: [CalEvent], from first: Date, through last: Date,
                            including: Date? = nil, calendar: Calendar = .current) -> [AgendaDay] {
        let firstDay = calendar.startOfDay(for: first)
        let lastDay = calendar.startOfDay(for: last)
        var byDay: [Date: [CalEvent]] = [:]
        for event in events {
            let lastCovered = calendar.startOfDay(for: event.end > event.start ? event.end.addingTimeInterval(-1) : event.start)
            var day = max(calendar.startOfDay(for: event.start), firstDay)
            while day <= min(lastCovered, lastDay) {
                byDay[day, default: []].append(event)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }
        if let including {
            let day = calendar.startOfDay(for: including)
            if day >= firstDay && day <= lastDay { byDay[day, default: []] += [] }
        }
        return byDay.keys.sorted().map { day in
            AgendaDay(day: day, events: byDay[day, default: []].sorted(by: order))
        }
    }

    private static func order(_ a: CalEvent, _ b: CalEvent) -> Bool {
        if a.isAllDay != b.isAllDay { return a.isAllDay }
        if a.start != b.start { return a.start < b.start }
        return a.title < b.title
    }
}
