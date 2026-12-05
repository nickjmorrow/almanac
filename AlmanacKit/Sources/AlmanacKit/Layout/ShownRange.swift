import Foundation

/// The days the calendar views scroll through: a window around today that grows to take in any year the year view
/// opens, so every month there has its events and can be opened.
public struct ShownRange: Equatable, Sendable {
    /// The first and last day shown, at midnight.
    public private(set) var first: Date
    public private(set) var last: Date
    /// Where the window around today starts, before any year widened it.
    public let windowStart: Date

    public init(around today: Date, pastDays: Int, futureDays: Int, calendar: Calendar = .current) {
        let start = calendar.startOfDay(for: today)
        first = calendar.date(byAdding: .day, value: -pastDays, to: start) ?? start
        last = calendar.date(byAdding: .day, value: futureDays, to: start) ?? start
        windowStart = first
    }

    /// Where a list that follows the selected day starts: the window's start, or the selected day's month if that is
    /// earlier. Months a year view read in before that stay out of it, since inserting them above the list's place
    /// made it lose that place.
    public func listStart(selected: Date, calendar: Calendar = .current) -> Date {
        let month = calendar.dateInterval(of: .month, for: selected)?.start ?? calendar.startOfDay(for: selected)
        return max(first, min(windowStart, month))
    }

    /// Every day from `first` through `last`.
    public func days(calendar: Calendar = .current) -> [Date] {
        var days: [Date] = []
        var day = first
        while day <= last {
            days.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }

    /// Widens the range to cover the whole year `date` falls in; true if it grew.
    @discardableResult
    public mutating func include(yearOf date: Date, calendar: Calendar = .current) -> Bool {
        guard let year = calendar.dateInterval(of: .year, for: date),
              let lastOfYear = calendar.date(byAdding: .day, value: -1, to: year.end) else { return false }
        let before = self
        first = min(first, year.start)
        last = max(last, calendar.startOfDay(for: lastOfYear))
        return self != before
    }
}
