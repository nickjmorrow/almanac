import Foundation

/// The days the calendar views scroll through: a window around today that grows to take in any year the year view
/// opens, so every month there has its events and can be opened.
public struct ShownRange: Equatable, Sendable {
    /// The first and last day shown, at midnight.
    public private(set) var first: Date
    public private(set) var last: Date

    public init(around today: Date, pastDays: Int, futureDays: Int, calendar: Calendar = .current) {
        let start = calendar.startOfDay(for: today)
        first = calendar.date(byAdding: .day, value: -pastDays, to: start) ?? start
        last = calendar.date(byAdding: .day, value: futureDays, to: start) ?? start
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
