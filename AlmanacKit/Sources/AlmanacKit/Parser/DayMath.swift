import Foundation

/// Calendar arithmetic relative to one moment.
struct DayMath {
    let calendar: Calendar
    let now: Date
    let today: Date

    static let quarterHour: TimeInterval = 15 * 60

    init(calendar: Calendar, now: Date) {
        self.calendar = calendar
        self.now = now
        today = calendar.startOfDay(for: now)
    }

    func weekday(of date: Date) -> Int {
        calendar.component(.weekday, from: date)
    }

    func adding(days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    func adding(minutes: Int, to date: Date) -> Date {
        date.addingTimeInterval(TimeInterval(minutes * 60))
    }

    /// Wall-clock time on a day, so DST changes don't shift it.
    func moment(_ day: Date, _ minuteOfDay: Int) -> Date {
        calendar.date(bySettingHour: minuteOfDay / 60, minute: minuteOfDay % 60, second: 0, of: day)
            ?? adding(minutes: minuteOfDay, to: day)
    }

    /// The first time of day at or after `start`, rolling to the next day if needed.
    func moment(after start: Date, _ minuteOfDay: Int) -> Date {
        let sameDay = moment(calendar.startOfDay(for: start), minuteOfDay)
        return sameDay > start ? sameDay : adding(days: 1, to: sameDay)
    }

    static let twoMonths = 62

    /// Searches a week ahead by default, which covers any weekday rule.
    func firstDay(from base: Date? = nil, within dayCount: Int = 7, where matches: (Date) -> Bool) -> Date? {
        (0...dayCount).lazy.map { adding(days: $0, to: base ?? today) }.first(where: matches)
    }

    /// The date a day reference means. Weekdays and month days are the first on or after `base`;
    /// "tomorrow" and "in 3 days" always count from today.
    func day(_ ref: DayRef, from base: Date, isOpen: (Date) -> Bool = { _ in true }) -> Date? {
        switch ref {
        case .today, .tonight: return today
        case .tomorrow: return adding(days: 1, to: today)
        case .daysAhead(let count): return adding(days: count, to: today)
        case .monthsAhead(let count): return calendar.date(byAdding: .month, value: count, to: today)
        case .weekday(let weekday): return firstDay(from: base) { self.weekday(of: $0) == weekday && isOpen($0) }
        case .nextWeekday(let weekday): return inNextWeek(weekday)
        case .monthDay(let month, let day): return next(DateComponents(month: month, day: day), from: base)
        case .dayOfMonth(let day): return next(DateComponents(day: day), from: base)
        case .date(let year, let month, let day):
            return calendar.date(from: DateComponents(year: year, month: month, day: day))
        }
    }

    /// Whether a date is the nth (or last) of its weekday in its month.
    func `is`(_ date: Date, the ordinal: Int, _ weekday: Int) -> Bool {
        guard self.weekday(of: date) == weekday else { return false }
        if ordinal == Recurrence.lastOrdinal {
            return !calendar.isDate(adding(days: 7, to: date), equalTo: date, toGranularity: .month)
        }
        return calendar.component(.weekdayOrdinal, from: date) == ordinal
    }

    func inNextWeek(_ weekday: Int) -> Date? {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return nil }
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        return adding(days: 7 + offset, to: thisWeek)
    }

    /// The next date matching a month and day, or a day of any month, `base` included.
    func next(_ wanted: DateComponents, from base: Date) -> Date? {
        if calendar.date(base, matchesComponents: wanted) { return base }
        return calendar.nextDate(after: base, matching: wanted, matchingPolicy: .strict)
    }

    var nowToTheMinute: Date {
        calendar.dateInterval(of: .minute, for: now)?.start ?? now
    }

    var nowRoundedUpToQuarterHour: Date {
        let hourStart = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        let quarters = (now.timeIntervalSince(hourStart) / Self.quarterHour).rounded(.up)
        return hourStart.addingTimeInterval(quarters * Self.quarterHour)
    }
}
