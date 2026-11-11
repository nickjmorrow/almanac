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
    private static let danglingWords: Set<String> = ["on", "at", "from"]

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
    static let workWeek: Set<Int> = [2, 3, 4, 5, 6]
    static let saturday = 7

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
    ]
    static let unitDays: [String: Int] = ["day": 1, "days": 1, "week": 7, "weeks": 7]

    static let timeLeads: Set<String> = ["at", "from", "@"]
    static let untilWords: Set<String> = ["until", "till", "til"]
    static let rangeJoiners: Set<String> = untilWords.union(["-", "to"])
    static let listJoiners: Set<String> = ["and", "&"]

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
    case daysAhead(Int)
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

    func minuteOfDay(tonight: Bool) -> Int {
        if let meridiem { return minuteOfDay(as: meridiem) }
        let evening = tonight || hour == 12 || hour <= Self.latestEveningHour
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
    func minutes(tonight: Bool) -> (start: Int?, end: Int?) {
        switch self {
        case .at(let time):
            return (time.minuteOfDay(tonight: tonight), nil)
        case .until(let end):
            return (nil, end.minuteOfDay(tonight: tonight))
        case .range(let start, let end) where end.isSettled:
            // "11 to 1pm": the unsettled start takes whichever reading leads closest into the end.
            let endMinute = end.minuteOfDay(tonight: tonight)
            let startMinute = start.readings.min { gap($0, endMinute) < gap($1, endMinute) }
            return (startMinute, endMinute)
        case .range(let start, let end):
            let startMinute = start.minuteOfDay(tonight: tonight)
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
}

private struct TokenScanner {
    struct Match {
        var piece: Piece
        var length: Int
    }

    let tokens: [Token]

    init(_ text: String) {
        tokens = text.replacing("–", with: "-").replacing("—", with: "-")
            .split(whereSeparator: \.isWhitespace)
            .flatMap(Self.splitTimeRange)
    }

    /// "8-10pm" arrives as one word; split it so it reads like "8 - 10pm".
    private static func splitTimeRange(_ text: Substring) -> [Token] {
        let halves = text.lowercased().split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard halves.count == 2,
              ClockTime.read(String(halves[0])) != nil,
              ClockTime.read(String(halves[1])) != nil
        else { return [Token(text)] }
        return [Token(halves[0]), Token("-"), Token(halves[1])]
    }

    func word(_ index: Int) -> String {
        tokens.indices.contains(index) ? tokens[index].word : ""
    }

    func text(in range: Range<Int>) -> String {
        tokens[range].map(\.text).joined(separator: " ")
    }

    func match(at index: Int) -> Match? {
        repetition(at: index) ?? alert(at: index) ?? duration(at: index)
            ?? calendar(at: index) ?? day(at: index) ?? time(at: index)
    }

    /// "at <words>" that aren't a time: a location running to the end or to the next recognized phrase.
    func locationEnd(at index: Int) -> Int? {
        guard word(index) == "at", tokens.indices.contains(index + 1), match(at: index + 1) == nil else { return nil }
        var end = index + 1
        while end < tokens.count, match(at: end) == nil {
            end += 1
        }
        return end
    }

    // MARK: Matchers

    private func repetition(at index: Int) -> Match? {
        switch word(index) {
        case "daily": return Match(piece: .repetition(.daily), length: 1)
        case "weekly": return Match(piece: .repetition(.weekly([])), length: 1)
        case "monthly": return Match(piece: .repetition(.monthly), length: 1)
        case "yearly", "annually": return Match(piece: .repetition(.yearly), length: 1)
        case "every": break
        default: return nil
        }
        switch word(index + 1) {
        case "day": return Match(piece: .repetition(.daily), length: 2)
        case "weekday", "weekdays": return Match(piece: .repetition(.weekdays), length: 2)
        case "week": return Match(piece: .repetition(.weekly([])), length: 2)
        case "month": return Match(piece: .repetition(.monthly), length: 2)
        case "year": return Match(piece: .repetition(.yearly), length: 2)
        default: break
        }
        guard let first = Vocabulary.weekdays[word(index + 1)] else { return nil }
        // "every mon, wed and fri"
        var weekdays = [first]
        var next = index + 2
        while true {
            if let weekday = Vocabulary.weekdays[word(next)] {
                weekdays.append(weekday)
                next += 1
            } else if Vocabulary.listJoiners.contains(word(next)), let weekday = Vocabulary.weekdays[word(next + 1)] {
                weekdays.append(weekday)
                next += 2
            } else {
                break
            }
        }
        return Match(piece: .repetition(.weekly(weekdays)), length: next - index)
    }

    private func alert(at index: Int) -> Match? {
        var next = index
        if word(next) == "alert" {
            next += 1
        } else if word(next) == "remind", word(next + 1) == "me" {
            next += 2
        } else {
            return nil
        }
        guard let amount = amount(at: next) else { return nil }
        next += amount.length
        if word(next) == "before" { next += 1 }
        return Match(piece: .alert(minutes: amount.minutes), length: next - index)
    }

    private func duration(at index: Int) -> Match? {
        guard word(index) == "for", let amount = amount(at: index + 1) else { return nil }
        return Match(piece: .duration(minutes: amount.minutes), length: 1 + amount.length)
    }

    /// "90 min", "90min", "an hour", "1.5h", "1 day".
    private func amount(at index: Int) -> (minutes: Int, length: Int)? {
        if let match = word(index).wholeMatch(of: /(\d+(?:\.\d+)?)([a-z]+)/),
           let value = Double(match.1), let unit = Vocabulary.unitMinutes[String(match.2)] {
            return (Int((value * Double(unit)).rounded()), 1)
        }
        guard let value = Double(word(index)) ?? Vocabulary.count(word(index)).map(Double.init),
              let unit = Vocabulary.unitMinutes[word(index + 1)]
        else { return nil }
        return (Int((value * Double(unit)).rounded()), 2)
    }

    private func calendar(at index: Int) -> Match? {
        let name = word(index).dropFirst()
        guard word(index).hasPrefix("/"), !name.isEmpty,
              name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
        else { return nil }
        return Match(piece: .calendar(String(name)), length: 1)
    }

    private func day(at index: Int) -> Match? {
        guard word(index) == "on", let match = bareDay(at: index + 1) else { return bareDay(at: index) }
        return Match(piece: match.piece, length: match.length + 1)
    }

    private func bareDay(at index: Int) -> Match? {
        let first = word(index), second = word(index + 1)
        func found(_ day: DayRef, _ length: Int) -> Match { Match(piece: .day(day), length: length) }

        switch first {
        case "today": return found(.today, 1)
        case "tonight": return found(.tonight, 1)
        case "tomorrow", "tmrw": return found(.tomorrow, 1)
        default: break
        }
        if let weekday = Vocabulary.weekdays[first] { return found(.weekday(weekday), 1) }
        if first == "this", second == "weekend" { return found(.weekday(Vocabulary.saturday), 2) }
        if first == "this", let weekday = Vocabulary.weekdays[second] { return found(.weekday(weekday), 2) }
        if first == "next", let weekday = Vocabulary.weekdays[second] { return found(.nextWeekday(weekday), 2) }
        if first == "in", let count = Vocabulary.count(second), let unit = Vocabulary.unitDays[word(index + 2)] {
            return found(.daysAhead(count * unit), 3)
        }
        if let month = Vocabulary.months[first], let day = Vocabulary.dayOfMonth(second), Vocabulary.isValid(month: month, day: day) {
            return found(.monthDay(month: month, day: day), 2)
        }
        if let day = Vocabulary.dayOfMonth(first), let month = Vocabulary.months[second], Vocabulary.isValid(month: month, day: day) {
            return found(.monthDay(month: month, day: day), 2)
        }
        if let match = first.wholeMatch(of: /(\d{1,2})\/(\d{1,2})/), let month = Int(match.1), let day = Int(match.2),
           Vocabulary.isValid(month: month, day: day) {
            return found(.monthDay(month: month, day: day), 1)
        }
        return nil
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
        if case .weekly(let weekdays)? = recurrence, weekdays.isEmpty {
            event.recurrence = .weekly([days.weekday(of: timing?.start ?? now)])
        }
        return event
    }

    private func timing(_ days: DayMath) -> (start: Date, end: Date, isAllDay: Bool)? {
        let minutes = time?.minutes(tonight: day == .tonight)
        guard let date = startDay(days, timeOfDay: minutes?.start ?? minutes?.end) else { return nil }

        guard let minutes else {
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
        switch day {
        case .today?, .tonight?: return days.today
        case .tomorrow?: return days.adding(days: 1, to: days.today)
        case .daysAhead(let count)?: return days.adding(days: count, to: days.today)
        case .weekday(let weekday)?: return days.firstDay { days.weekday(of: $0) == weekday && isOpen($0) }
        case .nextWeekday(let weekday)?: return days.inNextWeek(weekday)
        case .monthDay(let month, let day)?: return days.next(month: month, day: day)
        case nil: break
        }
        switch recurrence {
        case .weekly(let weekdays)? where !weekdays.isEmpty:
            return days.firstDay { weekdays.contains(days.weekday(of: $0)) && isOpen($0) }
        case .weekdays?:
            return days.firstDay { Vocabulary.workWeek.contains(days.weekday(of: $0)) && isOpen($0) }
        default:
            return timeOfDay == nil ? nil : days.firstDay(where: isOpen)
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

    /// Searches a week ahead, which covers any weekday rule.
    func firstDay(where matches: (Date) -> Bool) -> Date? {
        (0...7).lazy.map { adding(days: $0, to: today) }.first(where: matches)
    }

    func inNextWeek(_ weekday: Int) -> Date? {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return nil }
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        return adding(days: 7 + offset, to: thisWeek)
    }

    /// The next occurrence of a month and day, today included.
    func next(month: Int, day: Int) -> Date? {
        let wanted = DateComponents(month: month, day: day)
        if calendar.date(today, matchesComponents: wanted) { return today }
        return calendar.nextDate(after: today, matching: wanted, matchingPolicy: .strict)
    }

    var nowRoundedUpToQuarterHour: Date {
        let hourStart = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        let quarters = (now.timeIntervalSince(hourStart) / Self.quarterHour).rounded(.up)
        return hourStart.addingTimeInterval(quarters * Self.quarterHour)
    }
}
