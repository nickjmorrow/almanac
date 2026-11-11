import Foundation

/// A timed event clipped to one day and given a column among the events it overlaps.
public struct PlacedEvent: Identifiable, Sendable {
    public var id: String
    public var event: CalEvent
    /// Clipped to the day.
    public var start: Date
    public var end: Date
    public var column: Int
    /// Columns in this event's overlap cluster; its width is 1/columns of the day.
    public var columns: Int
}

public enum DayLayout {
    /// Timed events touching the day, clipped to it, soonest first.
    public static func place(_ events: [CalEvent], on day: Date, calendar: Calendar = .current) -> [PlacedEvent] {
        let (dayStart, dayEnd) = bounds(of: day, calendar: calendar)
        let clipped = events
            .filter { !$0.isAllDay && $0.start < dayEnd && $0.end > dayStart }
            .map { PlacedEvent(id: $0.id, event: $0, start: max($0.start, dayStart), end: min($0.end, dayEnd), column: 0, columns: 1) }
            .sorted { ($0.start, $1.end, $0.id) < ($1.start, $0.end, $1.id) }

        var placed: [PlacedEvent] = []
        var cluster: [PlacedEvent] = []
        var columnEnds: [Date] = []
        var clusterEnd = Date.distantPast

        func closeCluster() {
            placed += cluster.map { var event = $0; event.columns = columnEnds.count; return event }
            cluster = []
            columnEnds = []
        }

        for var event in clipped {
            if event.start >= clusterEnd { closeCluster() }
            if let free = columnEnds.firstIndex(where: { $0 <= event.start }) {
                event.column = free
                columnEnds[free] = event.end
            } else {
                event.column = columnEnds.count
                columnEnds.append(event.end)
            }
            cluster.append(event)
            clusterEnd = max(clusterEnd, event.end)
        }
        closeCluster()
        return placed
    }

    /// All-day events covering the day (their end is exclusive).
    public static func allDay(_ events: [CalEvent], on day: Date, calendar: Calendar = .current) -> [CalEvent] {
        let (dayStart, dayEnd) = bounds(of: day, calendar: calendar)
        return events.filter { $0.isAllDay && $0.start < dayEnd && $0.end > dayStart }
    }

    static func bounds(of day: Date, calendar: Calendar) -> (Date, Date) {
        let start = calendar.startOfDay(for: day)
        return (start, calendar.date(byAdding: .day, value: 1, to: start)!)
    }
}
