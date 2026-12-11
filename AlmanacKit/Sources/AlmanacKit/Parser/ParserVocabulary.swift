import Foundation

/// The words the event parser knows: weekdays, months, numbers and units.
enum Vocabulary {
    static let weekdays: [String: Int] = [
        "sun": 1, "sunday": 1, "mon": 2, "monday": 2, "tue": 3, "tues": 3, "tuesday": 3,
        "wed": 4, "weds": 4, "wednesday": 4, "thu": 5, "thur": 5, "thurs": 5, "thursday": 5,
        "fri": 6, "friday": 6, "sat": 7, "saturday": 7,
    ]
    /// "tuesdays": always a repeat.
    static let pluralWeekdays: [String: Int] = [
        "sundays": 1, "mondays": 2, "tuesdays": 3, "wednesdays": 4, "thursdays": 5, "fridays": 6, "saturdays": 7,
    ]
    static let workWeek: Set<Int> = [2, 3, 4, 5, 6]
    static let saturday = 7
    static let weekend = [7, 1]

    /// "2nd Friday of every month".
    static let ordinals: [String: Int] = [
        "first": 1, "1st": 1, "second": 2, "2nd": 2, "third": 3, "3rd": 3, "fourth": 4, "4th": 4,
        "last": Recurrence.lastOrdinal,
    ]

    static let months: [String: Int] = [
        "jan": 1, "january": 1, "feb": 2, "february": 2, "mar": 3, "march": 3, "apr": 4, "april": 4,
        "may": 5, "jun": 6, "june": 6, "jul": 7, "july": 7, "aug": 8, "august": 8,
        "sep": 9, "sept": 9, "september": 9, "oct": 10, "october": 10, "nov": 11, "november": 11,
        "dec": 12, "december": 12,
    ]
    /// Longest each month gets in any year, so Feb 29 is allowed and resolves to the next leap year.
    static let daysInMonth = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    static let minutesPerDay = 24 * 60
    static let unitMinutes: [String: Int] = [
        "m": 1, "min": 1, "mins": 1, "minute": 1, "minutes": 1,
        "h": 60, "hr": 60, "hrs": 60, "hour": 60, "hours": 60,
        "d": minutesPerDay, "day": minutesPerDay, "days": minutesPerDay,
        "w": 7 * minutesPerDay, "wk": 7 * minutesPerDay, "wks": 7 * minutesPerDay,
        "week": 7 * minutesPerDay, "weeks": 7 * minutesPerDay,
    ]
    static let unitDays: [String: Int] = ["day": 1, "days": 1, "week": 7, "weeks": 7]
    static let monthUnits: Set<String> = ["month", "months"]

    static let timeLeads: Set<String> = ["at", "from", "@"]
    static let locationLeads: Set<String> = ["at", "@"]
    static let dayLeads: Set<String> = ["on", "from", "starting"]
    static let untilWords: Set<String> = ["until", "till", "til"]
    static let rangeJoiners: Set<String> = untilWords.union(["-", "to"])
    static let dayRangeJoiners: Set<String> = rangeJoiners.union(["through", "thru"])
    /// "aug 9 - 18": joiners that let a bare number finish a range of days. "to 5" would read as a time.
    static let dayNumberJoiners: Set<String> = ["-", "through", "thru"]
    static let listJoiners: Set<String> = ["and", "&"]
    static let alertWords: Set<String> = ["alert", "alarm", "reminder"]
    static let beforeWords: Set<String> = ["before", "beforehand", "prior", "early", "ahead"]
    static let tomorrowWords: Set<String> = ["tomorrow", "tmrw", "tmw", "tmr", "tom"]
    static let oclockWords: Set<String> = ["o'clock", "oclock"]

    static let dayparts: [String: Daypart] = [
        "morning": .morning, "afternoon": .afternoon, "evening": .evening, "night": .night,
    ]

    /// "2027", or "27" in a slashed date.
    static func year(_ word: some StringProtocol) -> Int? {
        guard let match = String(word).wholeMatch(of: /(?:20)?(\d{2})/), let year = Int(match.1) else { return nil }
        return 2000 + year
    }

    /// "3", "a", "an".
    static func count(_ word: String) -> Int? {
        word == "a" || word == "an" ? 1 : Int(word)
    }

    /// "3", "3rd", "21st".
    static func dayOfMonth(_ word: String) -> Int? {
        guard let match = word.wholeMatch(of: /(\d{1,2})(?:st|nd|rd|th)?/), let day = Int(match.1) else { return nil }
        return day
    }

    static func isValid(month: Int, day: Int) -> Bool {
        (1...12).contains(month) && (1...daysInMonth[month - 1]).contains(day)
    }
}
