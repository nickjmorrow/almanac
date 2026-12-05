import Foundation

/// How much time a calendar view shows at once.
public enum ViewSpan: Sendable {
    case day, week, month, year
}

/// The dates behind the calendar views: each view keeps one stored day (its first day), and the title names the
/// month of its focus day.
public enum ViewDates {
    /// Rows of weeks the month grid shows at once.
    public static let monthRows = 5

    /// The Sunday starting the week that holds `day`.
    public static func weekStart(of day: Date, calendar: Calendar = .current) -> Date {
        var calendar = calendar
        calendar.firstWeekday = 1
        return calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? day
    }

    /// The month grid's top row that puts a month in focus: the week holding its first day.
    public static func monthTop(forMonthOf day: Date, calendar: Calendar = .current) -> Date {
        let first = calendar.dateInterval(of: .month, for: day)?.start ?? day
        return weekStart(of: first, calendar: calendar)
    }

    /// The month the grid is mostly showing: the middle row's Wednesday.
    public static func monthFocus(top: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: 7 * (monthRows / 2) + 3, to: top) ?? top
    }

    /// The day the title names: for a week, its Wednesday, so the month is the one most of its days fall in.
    public static func focus(of firstDay: Date, in span: ViewSpan, calendar: Calendar = .current) -> Date {
        switch span {
        case .month: monthFocus(top: firstDay, calendar: calendar)
        case .week: calendar.date(byAdding: .day, value: 3, to: firstDay) ?? firstDay
        case .day, .year: firstDay
        }
    }

    /// The first day of `new` after switching from `old`, keeping the month the title names in view.
    ///
    /// Leaving Month or Year lands on today when it is in that month, otherwise on the month's first day; Day and
    /// Week keep their day between each other.
    public static func switching(from old: ViewSpan, to new: ViewSpan, firstDay: Date, today: Date,
                                 calendar: Calendar = .current) -> Date {
        let focus = focus(of: firstDay, in: old, calendar: calendar)
        switch new {
        case .month:
            return monthTop(forMonthOf: focus, calendar: calendar)
        case .year:
            return calendar.startOfDay(for: focus)
        case .day, .week:
            guard old == .month || old == .year else { return firstDay }
            if calendar.isDate(today, equalTo: focus, toGranularity: .month) { return calendar.startOfDay(for: today) }
            return calendar.dateInterval(of: .month, for: focus)?.start ?? focus
        }
    }
}
