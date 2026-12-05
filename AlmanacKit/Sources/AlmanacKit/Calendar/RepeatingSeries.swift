import Foundation

/// How often a series comes round: from its rule when the calendar gives one, else read from the gaps between its dates.
public enum Cadence: Hashable, Comparable, Sendable {
    /// Every `n` days.
    case daily(Int)
    /// Every `n` weeks; weekdays-only series sit here too.
    case weekly(Int)
    case monthly(Int)
    case yearly(Int)
    /// Uneven gaps, or too few dates in view to tell.
    case irregular

    /// The heading a group of series sits under.
    public var title: String {
        switch self {
        case .daily(let n): Self.every(n, "day")
        case .weekly(let n): Self.every(n, "week")
        case .monthly(let n): Self.every(n, "month")
        case .yearly(let n): Self.every(n, "year")
        case .irregular: "Other"
        }
    }

    private static func every(_ n: Int, _ unit: String) -> String {
        switch n {
        case 1: "Every \(unit)"
        case 2: "Every other \(unit)"
        default: "Every \(n) \(unit)s"
        }
    }

    init(_ recurrence: Recurrence) {
        let n = max(recurrence.interval, 1)
        switch recurrence.pattern {
        case .daily: self = .daily(n)
        case .weekdays, .weekly: self = .weekly(n)
        case .monthly, .monthlyOn: self = .monthly(n)
        case .yearly: self = .yearly(n)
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

    /// The most recent one, which carries the series' current title, time and rule.
    public var current: CalEvent { next ?? occurrences[occurrences.count - 1] }
    public var title: String { current.title }
    public var calendarId: String { current.calendarId }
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
            let next = sorted.first { $0.end > now }
            let rule = (next ?? sorted.last)?.recurrence
            return RepeatingSeries(id: id, occurrences: sorted,
                                   cadence: rule.map(Cadence.init) ?? cadence(of: sorted.map(\.start), calendar: calendar),
                                   next: next)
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

    /// For series without a rule: the commonest gap between consecutive dates, so one moved or skipped date doesn't
    /// change the answer.
    public static func cadence(of starts: [Date], calendar: Calendar = .current) -> Cadence {
        let days = starts.map { calendar.startOfDay(for: $0) }
        let gaps = zip(days, days.dropFirst()).compactMap { calendar.dateComponents([.day], from: $0, to: $1).day }
            .filter { $0 > 0 }
        let counts = Dictionary(gaps.map { ($0, 1) }, uniquingKeysWith: +)
        guard let gap = counts.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) })?.key else { return .irregular }
        if gap % daysPerWeek == 0 { return .weekly(gap / daysPerWeek) }
        if gap < daysPerWeek { return .daily(gap) }
        if monthGaps.contains(gap) { return .monthly(1) }
        if yearGaps.contains(gap) { return .yearly(1) }
        return .irregular
    }

    private static let ordinalWords = [1: "first", 2: "second", 3: "third", 4: "fourth", 5: "fifth", Recurrence.lastOrdinal: "last"]

    /// When in its period a series falls, from its rule: "Thursdays", "Weekdays", "On the 15th", "On the first Thursday",
    /// "Every Dec 5". Empty for a daily series, whose heading already says it all.
    public static func schedule(_ recurrence: Recurrence, start: Date, calendar: Calendar = .current,
                                locale: Locale = .current) -> String {
        var symbols = calendar
        symbols.locale = locale
        let names = symbols.weekdaySymbols
        func name(_ weekday: Int) -> String { names.indices.contains(weekday - 1) ? names[weekday - 1] : "" }
        switch recurrence.pattern {
        case .daily:
            return ""
        case .weekdays:
            return "Weekdays"
        case .weekly(let days):
            let plural = days.sorted().map { name($0) + "s" }
            return plural.count <= 2 ? plural.joined(separator: " and ") : plural.joined(separator: ", ")
        case .monthly:
            let day = calendar.component(.day, from: start)
            return "On the " + day.formatted(.number.locale(locale)) + ordinalSuffix(day)
        case .monthlyOn(let ordinal, let weekday):
            return "On the \(ordinalWords[ordinal] ?? "\(ordinal)th") \(name(weekday))"
        case .yearly:
            var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()
            style.calendar = calendar
            return "Every " + start.formatted(style)
        }
    }

    private static func ordinalSuffix(_ day: Int) -> String {
        if (11...13).contains(day % 100) { return "th" }
        switch day % 10 {
        case 1: return "st"
        case 2: return "nd"
        case 3: return "rd"
        default: return "th"
        }
    }
}
