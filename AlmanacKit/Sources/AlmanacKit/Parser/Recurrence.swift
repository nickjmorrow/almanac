import Foundation

/// How an event repeats, in the shapes the input bar understands.
public enum Recurrence: Equatable, Sendable {
    case daily
    case weekdays
    /// Weekdays numbered like `Calendar`: 1 = Sunday … 7 = Saturday.
    case weekly([Int])
    case monthly
    case yearly

    /// The Google Calendar `recurrence` line.
    public var rrule: String {
        switch self {
        case .daily: "RRULE:FREQ=DAILY"
        case .weekdays: "RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR"
        case .weekly(let days) where days.isEmpty: "RRULE:FREQ=WEEKLY"
        case .weekly(let days): "RRULE:FREQ=WEEKLY;BYDAY=" + days.sorted().map { Self.byDay[$0 - 1] }.joined(separator: ",")
        case .monthly: "RRULE:FREQ=MONTHLY"
        case .yearly: "RRULE:FREQ=YEARLY"
        }
    }

    private static let byDay = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]
}
