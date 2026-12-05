import Foundation

/// How often a series comes round, read from the gaps between its dates.
public enum Cadence: Hashable, Comparable, Sendable {
    case daily
    /// Every `n` weeks.
    case weekly(Int)
    case monthly
    case yearly
    /// Uneven gaps, or too few dates in view to tell.
    case irregular

    /// The heading a group of series sits under.
    public var title: String {
        switch self {
        case .daily: "Every day"
        case .weekly(1): "Every week"
        case .weekly(2): "Every other week"
        case .weekly(let n): "Every \(n) weeks"
        case .monthly: "Every month"
        case .yearly: "Every year"
        case .irregular: "Other"
        }
    }
}

/// One repeating event: all its dates in the synced window.
public struct RepeatingSeries: Identifiable, Sendable {
    public let id: String
    /// Every date in view, earliest first.
    public let occurrences: [CalEvent]
    public let cadence: Cadence
    /// The first date that hasn't ended yet.
    public let next: CalEvent?

    public var title: String { (next ?? latest).title }
    public var calendarId: String { (next ?? latest).calendarId }
    /// The most recent one, which carries the series' current title and time.
    public var latest: CalEvent { occurrences[occurrences.count - 1] }

    /// The dates still to come, `next` first.
    public func upcoming(now: Date = .now) -> [CalEvent] {
        occurrences.filter { $0.end > now }
    }
}

public enum Series {
    private static let daysPerWeek = 7
    private static let monthGaps = 28...31
    private static let yearGaps = 365...366

    /// The repeating events among `events`, ordered by cadence and then by when each comes next.
    public static func all(in events: [CalEvent], now: Date = .now, calendar: Calendar = .current) -> [RepeatingSeries] {
        let grouped = Dictionary(grouping: events.filter { $0.recurringEventId != nil }) { $0.recurringEventId ?? "" }
        let series = grouped.map { id, events -> RepeatingSeries in
            let sorted = events.sorted { $0.start < $1.start }
            return RepeatingSeries(id: id, occurrences: sorted,
                                   cadence: cadence(of: sorted.map(\.start), calendar: calendar),
                                   next: sorted.first { $0.end > now })
        }
        return series.sorted { lhs, rhs in
            if lhs.cadence != rhs.cadence { return lhs.cadence < rhs.cadence }
            // Series with nothing left to come go last, most recent first.
            switch (lhs.next, rhs.next) {
            case let (left?, right?): return left.start < right.start
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return lhs.latest.start > rhs.latest.start
            }
        }
    }

    /// The commonest gap between consecutive dates, so one moved or skipped date doesn't change the answer.
    public static func cadence(of starts: [Date], calendar: Calendar = .current) -> Cadence {
        let days = starts.map { calendar.startOfDay(for: $0) }
        let gaps = zip(days, days.dropFirst()).compactMap { calendar.dateComponents([.day], from: $0, to: $1).day }
            .filter { $0 > 0 }
        let counts = Dictionary(gaps.map { ($0, 1) }, uniquingKeysWith: +)
        guard let gap = counts.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) })?.key else { return .irregular }
        if gap == 1 { return .daily }
        if gap % daysPerWeek == 0 { return .weekly(gap / daysPerWeek) }
        if monthGaps.contains(gap) { return .monthly }
        if yearGaps.contains(gap) { return .yearly }
        return .irregular
    }
}
