import Foundation

/// How an event repeats, in the shapes the input bar understands.
public struct Recurrence: Codable, Hashable, Sendable {
    public enum Pattern: Codable, Hashable, Sendable {
        case daily
        case weekdays
        /// Weekdays numbered like `Calendar`: 1 = Sunday … 7 = Saturday.
        case weekly([Int])
        case monthly
        /// "2nd Friday of every month": ordinal 1 to 4, or `lastOrdinal`.
        case monthlyOn(ordinal: Int, weekday: Int)
        case yearly
    }

    public static let lastOrdinal = -1

    public var pattern: Pattern
    /// 2 for "every other week".
    public var interval: Int
    /// The start of the last day it may fall on.
    public var until: Date?

    public init(_ pattern: Pattern, interval: Int = 1, until: Date? = nil) {
        self.pattern = pattern
        self.interval = interval
        self.until = until
    }

    public static let daily = Recurrence(.daily)
    public static let weekdays = Recurrence(.weekdays)
    public static let monthly = Recurrence(.monthly)
    public static let yearly = Recurrence(.yearly)
    public static func weekly(_ days: [Int]) -> Recurrence { Recurrence(.weekly(days)) }

    /// The Google Calendar `recurrence` line.
    public var rrule: String {
        var parts: [String]
        switch pattern {
        case .daily: parts = ["FREQ=DAILY"]
        case .weekdays: parts = ["FREQ=WEEKLY", "BYDAY=MO,TU,WE,TH,FR"]
        case .weekly(let days) where days.isEmpty: parts = ["FREQ=WEEKLY"]
        case .weekly(let days): parts = ["FREQ=WEEKLY", "BYDAY=" + days.sorted().map { Self.byDay[$0 - 1] }.joined(separator: ",")]
        case .monthly: parts = ["FREQ=MONTHLY"]
        case .monthlyOn(let ordinal, let weekday): parts = ["FREQ=MONTHLY", "BYDAY=\(ordinal)\(Self.byDay[weekday - 1])"]
        case .yearly: parts = ["FREQ=YEARLY"]
        }
        if interval > 1 { parts.insert("INTERVAL=\(interval)", at: 1) }
        if let until { parts.append("UNTIL=" + until.formatted(Self.untilStyle)) }
        return "RRULE:" + parts.joined(separator: ";")
    }

    private static let byDay = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]
    private static let untilStyle = Date.ISO8601FormatStyle(dateSeparator: .omitted, dateTimeSeparator: .standard,
                                                            timeSeparator: .omitted)
}
