import AlmanacKit
import Foundation

/// Fictional data for screenshots and previews (`-sample`); never written to disk.
enum SampleData {
    static func cache(now: Date = .now) -> AlmanacCache {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        func at(_ dayOffset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }

        var cache = AlmanacCache()
        cache.calendars = [
            CalendarInfo(id: "personal", name: "Personal", colorHex: "#C2A453", defaultReminders: [30], isPrimary: true),
            CalendarInfo(id: "vacation", name: "Vacation", colorHex: "#4F8A8B"),
            // A work calendar shared to the personal account: read-only, marked as work below.
            CalendarInfo(id: "work", name: "Work", colorHex: "#7986CB", canWrite: false),
        ]
        cache.pinnedCalendars = ["vacation": ""]
        cache.events = [
            CalEvent(id: "s1", calendarId: "personal", title: "Trivia with Ines", location: "The Tavern", start: at(0, 19), end: at(0, 21), colorId: "3"),
            CalEvent(id: "s2", calendarId: "personal", title: "Design review", start: at(1, 10), end: at(1, 10, 30), colorId: "5"),
            CalEvent(id: "s3", calendarId: "personal", title: "Sprint planning", start: at(1, 9), end: at(1, 10, 30), colorId: "5"),
            CalEvent(id: "s4", calendarId: "personal", title: "Yoga class", start: at(2, 15), end: at(2, 16), colorId: "7"),
            CalEvent(id: "s5", calendarId: "personal", title: "Dinner with Maya", location: "Corner Bistro", start: at(2, 19), end: at(2, 20, 30), colorId: "3"),
            CalEvent(id: "s6", calendarId: "personal", title: "Call Theo", start: at(3, 18), end: at(3, 18, 30), colorId: "3"),
            CalEvent(id: "s7", calendarId: "personal", title: "Team offsite", start: at(4, 9), end: at(4, 17), colorId: "8"),
            CalEvent(id: "s8", calendarId: "vacation", title: "Long weekend", start: day(5), end: day(7), isAllDay: true),
            CalEvent(id: "s9", calendarId: "personal", title: "Morning run", start: at(0, 8), end: at(0, 8, 45)),
            CalEvent(id: "s10", calendarId: "personal", title: "Design sync", location: "https://zoom.us/j/123456789",
                     start: at(0, 23), end: at(0, 23, 30), colorId: "5"),
            CalEvent(id: "s11", calendarId: "personal", title: "Project review",
                     notes: "Join with Google Meet: https://meet.google.com/abc-defg-hij",
                     start: at(1, 14), end: at(1, 15), colorId: "5"),
        ]
        cache.events += [
            CalEvent(id: "w1", calendarId: "work", title: "Team standup", start: at(0, 11), end: at(0, 11, 15)),
            CalEvent(id: "w2", calendarId: "work", title: "Roadmap review", start: at(0, 14), end: at(0, 15)),
            CalEvent(id: "w3", calendarId: "work", title: "Team standup", start: at(1, 11), end: at(1, 11, 15)),
        ]
        cache.setWork(true, calendarId: "work")
        // Repeating series for the Repeating Events screen, from a month back to three ahead.
        func series(_ id: String, _ title: String, _ recurrence: Recurrence, from first: Int, hour: Int, colorId: String) -> [CalEvent] {
            let step = switch recurrence.pattern {
            case .monthly, .monthlyOn: DateComponents(month: recurrence.interval)
            default: DateComponents(day: 7 * recurrence.interval)
            }
            var dates: [Date] = []
            var date = at(first, hour)
            while date < at(90, hour) {
                dates.append(date)
                date = calendar.date(byAdding: step, to: date) ?? at(90, hour)
            }
            return dates.map { start in
                CalEvent(id: "\(id)|\(Int(start.timeIntervalSince1970))", calendarId: "personal", title: title, start: start,
                         end: start + 3_600, colorId: colorId, recurringEventId: id, recurrence: recurrence)
            }
        }
        func weekday(_ offset: Int) -> Int { calendar.component(.weekday, from: day(offset)) }
        cache.events += series("piano", "Piano lesson", .weekly([weekday(-27)]), from: -27, hour: 17, colorId: "7")
            + series("club", "Book club", Recurrence(.weekly([weekday(-24)]), interval: 2), from: -24, hour: 19, colorId: "3")
            + series("climb", "Tentative: Climbing with Sam", .weekly([weekday(-20)]), from: -20, hour: 18, colorId: "3")
            + series("checkin", "Monthly check-in", .monthly, from: -14, hour: 10, colorId: "5")
        cache.forecast = (0..<7).map { offset in
            let symbols = ["sun.max", "cloud.sun", "cloud.rain", "cloud", "sun.max", "cloud.drizzle", "snowflake"]
            return DayForecast(date: day(offset), symbol: symbols[offset], high: Double(55 - offset * 2),
                               low: Double(41 - offset), precipChance: offset == 2 ? 0.7 : 0.1)
        }
        cache.tarotDraws = [TarotDraw(cardID: "the-fool", date: at(0, 0, 1)), TarotDraw(cardID: "ace-of-cups", date: at(-1, 0, 1))]
        cache.lastSync = now
        return cache
    }
}
