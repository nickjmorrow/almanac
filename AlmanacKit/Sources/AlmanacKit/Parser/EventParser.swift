import Foundation

/// What the input bar understood from one line of text.
public struct ParsedEvent: Equatable, Sendable {
    public var title: String
    /// nil when the text names neither a date nor a time; saving then picks the next whole hour.
    public var start: Date?
    /// Exclusive, like `CalEvent.end`.
    public var end: Date?
    public var isAllDay: Bool
    public var location: String?
    /// The word after "/", lowercased; matched by prefix against calendar names.
    public var calendarHint: String?
    public var recurrence: Recurrence?
    /// Minutes before the start.
    public var alertMinutes: Int?

    public init(title: String, start: Date? = nil, end: Date? = nil, isAllDay: Bool = false, location: String? = nil,
                calendarHint: String? = nil, recurrence: Recurrence? = nil, alertMinutes: Int? = nil) {
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.location = location
        self.calendarHint = calendarHint
        self.recurrence = recurrence
        self.alertMinutes = alertMinutes
    }
}

/// Turns "dinner with Priya fri 7pm at Bistro" into an event. It runs on every keystroke, so it stays on device.
public enum EventParser {
    static let defaultLengthMinutes = 60

    public static func parse(_ text: String, now: Date, calendar: Calendar = .current) -> ParsedEvent {
        let scanner = TokenScanner(text)
        var found = Found()
        var titleWords: [String] = []
        var index = 0
        while index < scanner.tokens.count {
            if let match = scanner.match(at: index) {
                found.add(match.piece)
                if let extra = match.extra { found.add(extra) }
                index += match.length
            } else if let end = scanner.locationEnd(at: index) {
                found.location = found.location ?? scanner.text(in: index + 1 ..< end)
                index = end
            } else {
                titleWords.append(scanner.tokens[index].text)
                index += 1
            }
        }
        var event = found.resolve(now: now, calendar: calendar)
        event.title = cleanTitle(titleWords)
        return event
    }

    /// Left behind when the phrase after them was consumed: "meet on", "dinner at".
    private static let danglingWords: Set<String> = ["on", "at", "from", "@", "the", "and", "&"]

    private static func cleanTitle(_ words: [String]) -> String {
        var words = words
        while let last = words.last, danglingWords.contains(last.lowercased()) {
            words.removeLast()
        }
        return words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-"))
    }
}

// MARK: - Vocabulary

private enum Vocabulary {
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

// MARK: - Pieces

private enum DayRef: Equatable {
    case today, tonight, tomorrow
    /// "fri": the coming Friday, or today while the time is still ahead.
    case weekday(Int)
    /// "next fri": Friday of next week.
    case nextWeekday(Int)
    case monthDay(month: Int, day: Int)
    /// "the 15th": the next one.
    case dayOfMonth(Int)
    case date(year: Int, month: Int, day: Int)
    case daysAhead(Int)
    case monthsAhead(Int)
}

/// "fri morning": a time of day when no clock time is typed, and a morning-or-evening hint when one is.
private enum Daypart {
    case morning, afternoon, evening, night

    var startMinute: Int {
        switch self {
        case .morning: 9 * 60
        case .afternoon: 13 * 60
        case .evening: 18 * 60
        case .night: 20 * 60
        }
    }

    var meridiem: ClockTime.Meridiem { self == .morning ? .am : .pm }
}

/// A time of day as written, before deciding morning or evening.
private struct ClockTime {
    enum Meridiem { case am, pm }

    var hour: Int
    var minute: Int
    var meridiem: Meridiem?
    /// "19:00", "07:30", "midnight": the hour is already on a 24-hour clock.
    var isTwentyFourHour = false
    /// Just a number like "7": a time only after "at" or "from", or beside a clearer time.
    var isBareNumber = false

    /// "at 7" and "at 8" mean evening (dinner, calls); 9 to 11 read as morning.
    static let latestEveningHour = 8

    static func read(_ word: String) -> ClockTime? {
        if word == "noon" { return ClockTime(hour: 12, minute: 0, meridiem: .pm) }
        if word == "midnight" { return ClockTime(hour: 0, minute: 0, isTwentyFourHour: true) }
        // "930am": only with a suffix, so a plain "930" stays a number.
        if let match = word.wholeMatch(of: /(\d{1,2})(\d{2})(am|pm|a|p)/) {
            return read("\(match.1):\(match.2)\(match.3)")
        }
        guard let match = word.wholeMatch(of: /(\d{1,2})(?::(\d{2}))?(am|pm|a|p)?/), let hour = Int(match.1) else { return nil }
        let minute = match.2.flatMap { Int($0) } ?? 0
        guard minute < 60 else { return nil }
        if let suffix = match.3 {
            guard (1...12).contains(hour) else { return nil }
            return ClockTime(hour: hour, minute: minute, meridiem: suffix.hasPrefix("a") ? .am : .pm)
        }
        if match.2 != nil, hour == 0 || hour > 12 || match.1.hasPrefix("0") {
            guard hour < 24 else { return nil }
            return ClockTime(hour: hour, minute: minute, isTwentyFourHour: true)
        }
        guard (1...12).contains(hour) else { return nil }
        return ClockTime(hour: hour, minute: minute, isBareNumber: match.2 == nil)
    }

    var isSettled: Bool { meridiem != nil || isTwentyFourHour }

    func minuteOfDay(as meridiem: Meridiem) -> Int {
        guard !isTwentyFourHour else { return hour * 60 + minute }
        return (hour % 12 + (meridiem == .pm ? 12 : 0)) * 60 + minute
    }

    /// `hint` is what the day said: "tonight" and "fri evening" mean pm, "sat morning" means am.
    func minuteOfDay(hint: Meridiem?) -> Int {
        if let meridiem = meridiem ?? hint { return minuteOfDay(as: meridiem) }
        let evening = hour == 12 || hour <= Self.latestEveningHour
        return minuteOfDay(as: evening ? .pm : .am)
    }

    /// Every way to read this time: one when settled, morning and evening when not.
    var readings: [Int] {
        isSettled ? [minuteOfDay(as: meridiem ?? .am)] : [minuteOfDay(as: .am), minuteOfDay(as: .pm)]
    }
}

private enum TimeSpec {
    case at(ClockTime)
    case range(ClockTime, ClockTime)
    case until(ClockTime)

    /// Minutes after midnight for whichever ends the text pins down.
    func minutes(hint: ClockTime.Meridiem?) -> (start: Int?, end: Int?) {
        switch self {
        case .at(let time):
            return (time.minuteOfDay(hint: hint), nil)
        case .until(let end):
            return (nil, end.minuteOfDay(hint: hint))
        case .range(let start, let end) where end.isSettled:
            // "11 to 1pm": the unsettled start takes whichever reading leads closest into the end.
            let endMinute = end.minuteOfDay(hint: hint)
            let startMinute = start.readings.min { gap($0, endMinute) < gap($1, endMinute) }
            return (startMinute, endMinute)
        case .range(let start, let end):
            let startMinute = start.minuteOfDay(hint: hint)
            let endMinute = end.readings.min { gap(startMinute, $0) < gap(startMinute, $1) }
            return (startMinute, endMinute)
        }
    }

    /// Minutes forward from one time of day to the next, wrapping past midnight; never zero.
    private func gap(_ from: Int, _ to: Int) -> Int {
        let day = Vocabulary.minutesPerDay
        let gap = (to - from + day) % day
        return gap == 0 ? day : gap
    }
}

private enum Piece {
    case day(DayRef)
    /// "mon to wed", "from 1/21 to 2/23".
    case dayRange(DayRef, DayRef)
    /// "until 2/5": where a repeat stops, or the last day of a stretch of days.
    case lastDay(DayRef)
    case daypart(Daypart)
    case allDay
    /// "in 2 hours".
    case minutesFromNow(Int)
    case time(TimeSpec)
    case duration(minutes: Int)
    case repetition(Recurrence)
    case alert(minutes: Int)
    case calendar(String)
}

// MARK: - Scanner

private struct Token {
    /// As typed, for the title and location.
    let text: String
    /// Lowercased without trailing punctuation, for matching.
    let word: String

    init(_ text: some StringProtocol) {
        self.text = String(text)
        word = text.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ",;.!?"))
    }

    /// Text typed inside quotes: kept as written and never read as a date, time or keyword.
    init(quoted text: some StringProtocol) {
        self.text = String(text)
        word = ""
    }
}

private struct TokenScanner {
    struct Match {
        var piece: Piece
        var length: Int
        /// A second thing the same words said: the "morning" of "fri morning".
        var extra: Piece?
    }

    let tokens: [Token]

    init(_ text: String) {
        let plain = text.replacing("–", with: "-").replacing("—", with: "-").replacing("’", with: "'")
            .replacing("“", with: "\"").replacing("”", with: "\"")
        let segments = plain.split(separator: "\"", omittingEmptySubsequences: false)
        var tokens: [Token] = []
        for (position, segment) in segments.enumerated() {
            // Odd segments sit between a pair of quotes; a quote still open at the end is just a character.
            let isQuoted = position % 2 == 1 && position < segments.count - 1
            if isQuoted {
                let quoted = segment.trimmingCharacters(in: .whitespaces)
                if !quoted.isEmpty { tokens.append(Token(quoted: quoted)) }
            } else {
                tokens += segment.split(whereSeparator: \.isWhitespace).flatMap(Self.splitCompound)
            }
        }
        self.tokens = tokens
    }

    /// "8-10pm", "mon-wed", "11/3-11/5" and "@Bistro" arrive as one word; split them so they read like
    /// "8 - 10pm" and "@ Bistro".
    private static func splitCompound(_ text: Substring) -> [Token] {
        if text.hasPrefix("@"), text.count > 1 {
            return [Token("@")] + splitCompound(text.dropFirst())
        }
        let halves = text.lowercased().split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard halves.count == 2 else { return [Token(text)] }
        let areTimes = halves.allSatisfy { ClockTime.read(String($0)) != nil }
        let areDays = halves.allSatisfy { Vocabulary.weekdays[String($0)] != nil || $0.wholeMatch(of: /\d{1,2}\/\d{1,2}/) != nil }
        guard areTimes || areDays else { return [Token(text)] }
        return [Token(halves[0]), Token("-"), Token(halves[1])]
    }

    func word(_ index: Int) -> String {
        tokens.indices.contains(index) ? tokens[index].word : ""
    }

    func text(in range: Range<Int>) -> String {
        tokens[range].map(\.text).joined(separator: " ")
    }

    func match(at index: Int) -> Match? {
        repetition(at: index) ?? alert(at: index) ?? duration(at: index) ?? allDay(at: index)
            ?? calendar(at: index) ?? day(at: index) ?? lastDay(at: index) ?? minutesFromNow(at: index)
            ?? time(at: index)
    }

    /// "at <words>" that aren't a time: a location running to the end, to the next recognized phrase,
    /// or to "with", which goes back to the title ("dinner at Bistro with Priya").
    func locationEnd(at index: Int) -> Int? {
        guard Vocabulary.locationLeads.contains(word(index)), tokens.indices.contains(index + 1),
              match(at: index + 1) == nil
        else { return nil }
        var end = index + 1
        while end < tokens.count, match(at: end) == nil, !(word(end) == "with" && end > index + 1) {
            end += 1
        }
        return end
    }

    // MARK: Matchers

    private func repetition(at index: Int) -> Match? {
        func found(_ rule: Recurrence, _ length: Int) -> Match { Match(piece: .repetition(rule), length: length) }

        switch word(index) {
        case "daily": return found(.daily, 1)
        case "weekly": return found(.weekly([]), 1)
        case "biweekly", "fortnightly": return found(Recurrence(.weekly([]), interval: 2), 1)
        case "monthly": return found(.monthly, 1)
        case "yearly", "annually": return found(.yearly, 1)
        case "weekdays": return found(.weekdays, 1)
        case "every", "each": return everyRule(at: index)
        default: break
        }
        if let rule = ordinalWeekday(at: index) { return rule }
        // "tuesdays and thursdays", "on fridays"
        let start = word(index) == "on" ? index + 1 : index
        guard Vocabulary.pluralWeekdays[word(start)] != nil, let list = weekdayList(at: start) else { return nil }
        return found(.weekly(list.weekdays), start + list.length - index)
    }

    /// "every day", "every other week", "every 3 months", "every mon, wed and fri", "every weekend".
    private func everyRule(at index: Int) -> Match? {
        var next = index + 1
        var interval = 1
        if word(next) == "other" {
            interval = 2
            next += 1
        } else if let count = Int(word(next)), count > 0 {
            interval = count
            next += 1
        }
        func found(_ pattern: Recurrence.Pattern) -> Match {
            Match(piece: .repetition(Recurrence(pattern, interval: interval)), length: next + 1 - index)
        }
        switch word(next) {
        case "day", "days": return found(.daily)
        case "weekday", "weekdays": return found(.weekdays)
        case "week", "weeks": return found(.weekly([]))
        case "weekend", "weekends": return found(.weekly(Vocabulary.weekend))
        case "month", "months": return found(.monthly)
        case "year", "years": return found(.yearly)
        default: break
        }
        guard let list = weekdayList(at: next) else { return nil }
        return Match(piece: .repetition(Recurrence(.weekly(list.weekdays), interval: interval)),
                     length: next + list.length - index)
    }

    /// "mon, wed and fri", "tuesdays & thursdays".
    private func weekdayList(at index: Int) -> (weekdays: [Int], length: Int)? {
        func weekday(_ index: Int) -> Int? {
            Vocabulary.weekdays[word(index)] ?? Vocabulary.pluralWeekdays[word(index)]
        }
        guard let first = weekday(index) else { return nil }
        var weekdays = [first]
        var next = index + 1
        while true {
            if let another = weekday(next) {
                weekdays.append(another)
                next += 1
            } else if Vocabulary.listJoiners.contains(word(next)), let another = weekday(next + 1) {
                weekdays.append(another)
                next += 2
            } else {
                break
            }
        }
        return (weekdays, next - index)
    }

    /// "on the 2nd friday of every month", "last thursday of the month".
    private func ordinalWeekday(at index: Int) -> Match? {
        var next = index
        if word(next) == "on" { next += 1 }
        if word(next) == "the" { next += 1 }
        guard let ordinal = Vocabulary.ordinals[word(next)], let weekday = Vocabulary.weekdays[word(next + 1)],
              word(next + 2) == "of", ["every", "each", "the"].contains(word(next + 3)), word(next + 4) == "month"
        else { return nil }
        return Match(piece: .repetition(Recurrence(.monthlyOn(ordinal: ordinal, weekday: weekday))),
                     length: next + 5 - index)
    }

    /// "alert 30 min", "remind me 1h before", "with a reminder 10 minutes ahead".
    private func alert(at index: Int) -> Match? {
        var next = index
        if word(next) == "with" {
            next += ["a", "an"].contains(word(next + 1)) ? 2 : 1
        }
        if Vocabulary.alertWords.contains(word(next)) {
            next += 1
        } else if word(next) == "remind", word(next + 1) == "me" {
            next += 2
        } else {
            return nil
        }
        guard let amount = amount(at: next) else { return nil }
        next += amount.length
        if Vocabulary.beforeWords.contains(word(next)) { next += 1 }
        return Match(piece: .alert(minutes: amount.minutes), length: next - index)
    }

    private func duration(at index: Int) -> Match? {
        guard word(index) == "for", let amount = amount(at: index + 1) else { return nil }
        return Match(piece: .duration(minutes: amount.minutes), length: 1 + amount.length)
    }

    private func allDay(at index: Int) -> Match? {
        if ["all-day", "allday"].contains(word(index)) { return Match(piece: .allDay, length: 1) }
        guard word(index) == "all", word(index + 1) == "day" else { return nil }
        return Match(piece: .allDay, length: 2)
    }

    /// "in 2 hours", "in 45 min". Days and weeks are dates and are read by `bareDay`.
    private func minutesFromNow(at index: Int) -> Match? {
        guard word(index) == "in", let amount = amount(at: index + 1), amount.minutes < Vocabulary.minutesPerDay
        else { return nil }
        return Match(piece: .minutesFromNow(amount.minutes), length: 1 + amount.length)
    }

    /// "90 min", "an hour", "1.5h", "1h30m", "1 hour 30 minutes", "an hour and a half", "half an hour".
    private func amount(at index: Int) -> (minutes: Int, length: Int)? {
        if word(index) == "half" {
            let unitIndex = ["a", "an"].contains(word(index + 1)) ? index + 2 : index + 1
            guard let unit = Vocabulary.unitMinutes[word(unitIndex)] else { return nil }
            return (unit / 2, unitIndex + 1 - index)
        }
        guard let first = simpleAmount(at: index) else { return nil }
        var minutes = first.minutes
        var smallestUnit = first.unit
        var next = index + first.length
        if word(next) == "and", word(next + 1) == "a", word(next + 2) == "half" {
            return (minutes + smallestUnit / 2, next + 3 - index)
        }
        while true {
            let skip = word(next) == "and" ? 1 : 0
            guard let more = simpleAmount(at: next + skip), more.unit < smallestUnit else { break }
            minutes += more.minutes
            smallestUnit = more.unit
            next += skip + more.length
        }
        return (minutes, next - index)
    }

    /// One number and unit ("90 min", "an hour"), or a run written as one word ("1h30m").
    private func simpleAmount(at index: Int) -> (minutes: Int, unit: Int, length: Int)? {
        if word(index).wholeMatch(of: /(?:\d+(?:\.\d+)?[a-z]+)+/) != nil {
            var minutes = 0.0
            var unit = 0
            for part in word(index).matches(of: /(\d+(?:\.\d+)?)([a-z]+)/) {
                guard let value = Double(part.1), let partUnit = Vocabulary.unitMinutes[String(part.2)] else { return nil }
                minutes += value * Double(partUnit)
                unit = partUnit
            }
            return (Int(minutes.rounded()), unit, 1)
        }
        guard let value = Double(word(index)) ?? Vocabulary.count(word(index)).map(Double.init),
              let unit = Vocabulary.unitMinutes[word(index + 1)]
        else { return nil }
        return (Int((value * Double(unit)).rounded()), unit, 2)
    }

    private func calendar(at index: Int) -> Match? {
        let name = word(index).dropFirst()
        guard word(index).hasPrefix("/"), !name.isEmpty,
              name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
        else { return nil }
        return Match(piece: .calendar(String(name)), length: 1)
    }

    /// A day, a stretch of days ("mon to wed"), or a day with its part ("fri morning").
    private func day(at index: Int) -> Match? {
        let hasLead = Vocabulary.dayLeads.contains(word(index)) && bareDay(at: index + 1) != nil
        let start = hasLead ? index + 1 : index
        guard var match = bareDay(at: start) else { return nil }
        var next = start + match.length
        if case .day(let first) = match.piece {
            if Vocabulary.dayRangeJoiners.contains(word(next)), let second = bareDay(at: next + 1),
               case .day(let last) = second.piece {
                match.piece = .dayRange(first, last)
                next += 1 + second.length
            } else if case .monthDay(let month, _) = first, Vocabulary.dayNumberJoiners.contains(word(next)),
                      let lastDay = Int(word(next + 1)), Vocabulary.isValid(month: month, day: lastDay) {
                // "aug 8 - 10"
                match.piece = .dayRange(first, .monthDay(month: month, day: lastDay))
                next += 2
            } else if match.extra == nil, let part = Vocabulary.dayparts[word(next)] {
                match.extra = .daypart(part)
                next += 1
            }
        }
        match.length = next - index
        return match
    }

    /// "until 2/5", "through friday".
    private func lastDay(at index: Int) -> Match? {
        guard Vocabulary.untilWords.contains(word(index)) || ["through", "thru"].contains(word(index)),
              let match = bareDay(at: index + 1), case .day(let day) = match.piece, match.extra == nil
        else { return nil }
        return Match(piece: .lastDay(day), length: 1 + match.length)
    }

    private func bareDay(at index: Int) -> Match? {
        let first = word(index), second = word(index + 1), third = word(index + 2)
        func found(_ day: DayRef, _ length: Int) -> Match { Match(piece: .day(day), length: length) }

        switch first {
        case "today": return found(.today, 1)
        case "tonight": return found(.tonight, 1)
        default: break
        }
        if Vocabulary.tomorrowWords.contains(first) { return found(.tomorrow, 1) }
        if first == "day", second == "after", Vocabulary.tomorrowWords.contains(third) { return found(.daysAhead(2), 3) }
        if first == "the", second == "day", third == "after", Vocabulary.tomorrowWords.contains(word(index + 3)) {
            return found(.daysAhead(2), 4)
        }
        if let weekday = Vocabulary.weekdays[first] { return found(.weekday(weekday), 1) }
        if first == "this", second == "weekend" { return found(.weekday(Vocabulary.saturday), 2) }
        if first == "this", let weekday = Vocabulary.weekdays[second] { return found(.weekday(weekday), 2) }
        if first == "this", let part = Vocabulary.dayparts[second] {
            return Match(piece: .day(.today), length: 2, extra: .daypart(part))
        }
        if first == "next", let weekday = Vocabulary.weekdays[second] { return found(.nextWeekday(weekday), 2) }
        if first == "next", second == "weekend" { return found(.nextWeekday(Vocabulary.saturday), 2) }
        if first == "next", second == "week" { return found(.daysAhead(7), 2) }
        if first == "next", second == "month" { return found(.monthsAhead(1), 2) }
        if first == "in", let count = Vocabulary.count(second) {
            if let unit = Vocabulary.unitDays[third] { return found(.daysAhead(count * unit), 3) }
            if Vocabulary.monthUnits.contains(third) { return found(.monthsAhead(count), 3) }
        }
        return monthAndDay(at: index) ?? numericDate(first) ?? ordinalDay(at: index)
    }

    /// "nov 3", "3rd november", "the 3rd of november", each with an optional year; "aug 9-18".
    private func monthAndDay(at index: Int) -> Match? {
        let first = word(index), second = word(index + 1)
        func found(month: Int, day: Int, length: Int) -> Match? {
            guard Vocabulary.isValid(month: month, day: day) else { return nil }
            if let year = word(index + length).wholeMatch(of: /20\d{2}/).flatMap({ Vocabulary.year($0.0) }) {
                return Match(piece: .day(.date(year: year, month: month, day: day)), length: length + 1)
            }
            return Match(piece: .day(.monthDay(month: month, day: day)), length: length)
        }
        if let month = Vocabulary.months[first] {
            if let span = second.wholeMatch(of: /(\d{1,2})-(\d{1,2})/), let from = Int(span.1), let to = Int(span.2),
               Vocabulary.isValid(month: month, day: from), Vocabulary.isValid(month: month, day: to) {
                return Match(piece: .dayRange(.monthDay(month: month, day: from), .monthDay(month: month, day: to)), length: 2)
            }
            if let day = Vocabulary.dayOfMonth(second) { return found(month: month, day: day, length: 2) }
            return nil
        }
        var next = index
        if word(next) == "the" { next += 1 }
        guard let day = Vocabulary.dayOfMonth(word(next)) else { return nil }
        next += 1
        if word(next) == "of" { next += 1 }
        guard let month = Vocabulary.months[word(next)] else { return nil }
        return found(month: month, day: day, length: next + 1 - index)
    }

    /// "11/3", "11/3/27", "2027-11-03".
    private func numericDate(_ word: String) -> Match? {
        if let match = word.wholeMatch(of: /(\d{1,2})\/(\d{1,2})(?:\/(\d{2}|\d{4}))?/),
           let month = Int(match.1), let day = Int(match.2), Vocabulary.isValid(month: month, day: day) {
            guard let yearText = match.3 else { return Match(piece: .day(.monthDay(month: month, day: day)), length: 1) }
            guard let year = Vocabulary.year(yearText) else { return nil }
            return Match(piece: .day(.date(year: year, month: month, day: day)), length: 1)
        }
        if let match = word.wholeMatch(of: /(20\d{2})-(\d{2})-(\d{2})/),
           let year = Int(match.1), let month = Int(match.2), let day = Int(match.3),
           Vocabulary.isValid(month: month, day: day) {
            return Match(piece: .day(.date(year: year, month: month, day: day)), length: 1)
        }
        return nil
    }

    /// "the 15th", only where it can't be part of the title: at the end, or right before another phrase
    /// ("the 2nd interview" stays a title).
    private func ordinalDay(at index: Int) -> Match? {
        guard word(index) == "the", word(index + 1).wholeMatch(of: /\d{1,2}(?:st|nd|rd|th)/) != nil,
              let day = Vocabulary.dayOfMonth(word(index + 1)), (1...31).contains(day),
              index + 2 == tokens.count || match(at: index + 2) != nil
        else { return nil }
        return Match(piece: .day(.dayOfMonth(day)), length: 2)
    }

    private func time(at index: Int) -> Match? {
        if Vocabulary.untilWords.contains(word(index)), let end = clock(at: index + 1) {
            return Match(piece: .time(.until(end.time)), length: 1 + end.length)
        }
        let hasLead = Vocabulary.timeLeads.contains(word(index))
        var next = hasLead ? index + 1 : index
        guard let start = clock(at: next) else { return nil }
        next += start.length
        if Vocabulary.rangeJoiners.contains(word(next)), let end = clock(at: next + 1),
           hasLead || !(start.time.isBareNumber && end.time.isBareNumber) {
            return Match(piece: .time(.range(start.time, end.time)), length: next + 1 + end.length - index)
        }
        guard hasLead || !start.time.isBareNumber else { return nil }
        return Match(piece: .time(.at(start.time)), length: next - index)
    }

    /// "7pm", "19:00", "noon", or "7 pm" across two words.
    private func clock(at index: Int) -> (time: ClockTime, length: Int)? {
        guard var time = ClockTime.read(word(index)) else { return nil }
        if time.isBareNumber, Vocabulary.oclockWords.contains(word(index + 1)) {
            time.isBareNumber = false
            return (time, 2)
        }
        guard !time.isSettled, ["am", "pm"].contains(word(index + 1)) else { return (time, 1) }
        time.meridiem = word(index + 1) == "am" ? .am : .pm
        time.isBareNumber = false
        return (time, 2)
    }
}

// MARK: - Resolving

/// Everything the scanner recognized, before it becomes dates.
private struct Found {
    var day: DayRef?
    /// The last day of "mon to wed".
    var rangeEnd: DayRef?
    /// From "until 2/5".
    var lastDay: DayRef?
    var daypart: Daypart?
    var isAllDay = false
    var minutesFromNow: Int?
    var time: TimeSpec?
    var durationMinutes: Int?
    var location: String?
    var calendarHint: String?
    var recurrence: Recurrence?
    var alertMinutes: Int?

    /// The first mention of each part wins; repeats are still consumed so they stay out of the title.
    mutating func add(_ piece: Piece) {
        switch piece {
        case .day(let value): day = day ?? value
        case .dayRange(let first, let last):
            if day == nil {
                day = first
                rangeEnd = last
            }
        case .lastDay(let value): lastDay = lastDay ?? value
        case .daypart(let value): daypart = daypart ?? value
        case .allDay: isAllDay = true
        case .minutesFromNow(let minutes): minutesFromNow = minutesFromNow ?? minutes
        case .time(let value): time = time ?? value
        case .duration(let minutes): durationMinutes = durationMinutes ?? minutes
        case .repetition(let value): recurrence = recurrence ?? value
        case .alert(let minutes): alertMinutes = alertMinutes ?? minutes
        case .calendar(let name): calendarHint = calendarHint ?? name
        }
    }

    func resolve(now: Date, calendar: Calendar) -> ParsedEvent {
        let days = DayMath(calendar: calendar, now: now)
        let timing = timing(days)
        var event = ParsedEvent(title: "", start: timing?.start, end: timing?.end, isAllDay: timing?.isAllDay ?? false,
                                location: location, calendarHint: calendarHint, recurrence: recurrence,
                                alertMinutes: alertMinutes)
        guard var rule = recurrence else { return event }
        let start = timing?.start ?? now
        if case .weekly(let weekdays) = rule.pattern, weekdays.isEmpty {
            rule.pattern = .weekly([days.weekday(of: start)])
        }
        // "every tue until 2/5", "tuesdays from 1/21 to 2/23"
        if let last = lastDay ?? rangeEnd {
            rule.until = days.day(last, from: calendar.startOfDay(for: start))
        }
        event.recurrence = rule
        return event
    }

    private func timing(_ days: DayMath) -> (start: Date, end: Date, isAllDay: Bool)? {
        if let minutesFromNow, day == nil, time == nil, !isAllDay {
            let start = days.adding(minutes: minutesFromNow, to: days.nowToTheMinute)
            return (start, days.adding(minutes: durationMinutes ?? EventParser.defaultLengthMinutes, to: start), false)
        }
        let hint: ClockTime.Meridiem? = day == .tonight ? .pm : daypart?.meridiem
        var minutes = isAllDay ? nil : time?.minutes(hint: hint)
        if minutes == nil, !isAllDay, let daypart {
            minutes = (daypart.startMinute, nil)
        }
        guard let date = startDay(days, timeOfDay: minutes?.start ?? minutes?.end) else { return nil }

        guard let minutes else {
            // "mon to wed", "vacation until fri": all day through the last day.
            if recurrence == nil, let lastRef = rangeEnd ?? lastDay,
               let last = days.day(lastRef, from: days.adding(days: 1, to: date)), last > date {
                return (date, days.adding(days: 1, to: last), true)
            }
            let dayCount = max(1, (durationMinutes ?? 0) / Vocabulary.minutesPerDay)
            return (date, days.adding(days: dayCount, to: date), true)
        }
        if let startMinute = minutes.start {
            let start = days.moment(date, startMinute)
            let end = minutes.end.map { days.moment(after: start, $0) }
                ?? days.adding(minutes: durationMinutes ?? EventParser.defaultLengthMinutes, to: start)
            return (start, end, false)
        }
        // "until 3pm": from now when that's today; on another day, a default-length block ending then.
        guard let endMinute = minutes.end else { return nil }
        let end = days.moment(date, endMinute)
        let start = date == days.today
            ? days.nowRoundedUpToQuarterHour
            : days.adding(minutes: -(durationMinutes ?? EventParser.defaultLengthMinutes), to: end)
        return (start, end, false)
    }

    /// The day the event starts on. Without a named date, a time means today while it's still ahead, else tomorrow.
    private func startDay(_ days: DayMath, timeOfDay: Int?) -> Date? {
        let isOpen = { (date: Date) -> Bool in
            guard date == days.today, let timeOfDay else { return true }
            return days.moment(date, timeOfDay) >= days.now
        }
        if let day {
            guard let named = days.day(day, from: days.today, isOpen: isOpen) else { return nil }
            // "tuesdays from 1/21 to 2/23": the first Tuesday in the stretch.
            if rangeEnd != nil, case .weekly(let weekdays)? = recurrence?.pattern, !weekdays.isEmpty {
                return days.firstDay(from: named) { weekdays.contains(days.weekday(of: $0)) }
            }
            return named
        }
        switch recurrence?.pattern {
        case .weekly(let weekdays)? where !weekdays.isEmpty:
            return days.firstDay { weekdays.contains(days.weekday(of: $0)) && isOpen($0) }
        case .weekdays?:
            return days.firstDay { Vocabulary.workWeek.contains(days.weekday(of: $0)) && isOpen($0) }
        case .monthlyOn(let ordinal, let weekday)?:
            return days.firstDay(within: DayMath.twoMonths) { days.is($0, the: ordinal, weekday) && isOpen($0) }
        default:
            if timeOfDay == nil { return recurrence == nil && lastDay != nil ? days.today : nil }
            return days.firstDay(where: isOpen)
        }
    }
}

/// Calendar arithmetic relative to one moment.
private struct DayMath {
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
