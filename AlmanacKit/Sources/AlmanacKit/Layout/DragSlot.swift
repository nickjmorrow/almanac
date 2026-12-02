import Foundation

/// Turns a vertical drag across one day's grid into the time range it covers.
public enum DragSlot {
    public static let snapMinutes = 15.0
    public static let minimumMinutes = 30.0
    private static let minutesPerDay = 24.0 * 60

    /// Minutes are measured from midnight at the top of the grid; either end may be the later one.
    /// Both ends snap to the nearest quarter hour, and a short drag grows to the minimum length.
    public static func interval(on day: Date, fromMinute: Double, toMinute: Double, calendar: Calendar = .current) -> DateInterval {
        let ends = [fromMinute, toMinute].map { snapped(min(max($0, 0), minutesPerDay)) }
        var lower = ends.min() ?? 0
        var upper = ends.max() ?? 0
        if upper - lower < minimumMinutes {
            upper = lower + minimumMinutes
            if upper > minutesPerDay {
                upper = minutesPerDay
                lower = upper - minimumMinutes
            }
        }
        return DateInterval(start: date(on: day, minute: lower, calendar: calendar),
                            end: date(on: day, minute: upper, calendar: calendar))
    }

    private static func snapped(_ minute: Double) -> Double {
        (minute / snapMinutes).rounded() * snapMinutes
    }

    /// Wall-clock time, so days when clocks change still match the hour labels.
    private static func date(on day: Date, minute: Double, calendar: Calendar) -> Date {
        let dayStart = calendar.startOfDay(for: day)
        if minute >= minutesPerDay { return calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart }
        let whole = Int(minute)
        return calendar.date(bySettingHour: whole / 60, minute: whole % 60, second: 0, of: dayStart) ?? dayStart
    }
}
