import Foundation

/// A Google calendar on the account.
public struct CalendarInfo: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var colorHex: String
    /// Minutes before an event, from the calendar's default reminders.
    public var defaultReminders: [Int]
    public var isPrimary: Bool
    public var canWrite: Bool
    /// The account it comes from, e.g. "you@gmail.com" or "iCloud".
    public var account: String?

    public init(id: String, name: String, colorHex: String, defaultReminders: [Int] = [], isPrimary: Bool = false,
                canWrite: Bool = true, account: String? = nil) {
        self.id = id
        self.account = account
        self.name = name
        self.colorHex = colorHex
        self.defaultReminders = defaultReminders
        self.isPrimary = isPrimary
        self.canWrite = canWrite
    }
}

/// One event instance (recurring events arrive expanded, one per occurrence).
public struct CalEvent: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var calendarId: String
    public var title: String
    public var location: String?
    public var notes: String?
    public var start: Date
    /// Exclusive: an all-day event on Nov 3 ends Nov 4 00:00 local.
    public var end: Date
    public var isAllDay: Bool
    /// Google's event color id ("1"–"11"); nil means the event uses its calendar's color. EventKit never sets it.
    public var colorId: String?
    public var recurringEventId: String?
    /// The series' rule as the calendar stores it; nil for a one-off event (and in caches written before it was kept).
    public var recurrence: Recurrence?
    /// Minutes before; nil means the calendar's default reminders.
    public var reminders: [Int]?
    /// The event's own link field; Outlook and some Zoom invites put the meeting link here.
    public var url: String?

    public init(id: String, calendarId: String, title: String, location: String? = nil, notes: String? = nil,
                start: Date, end: Date, isAllDay: Bool = false, colorId: String? = nil,
                recurringEventId: String? = nil, recurrence: Recurrence? = nil, reminders: [Int]? = nil, url: String? = nil) {
        self.id = id
        self.calendarId = calendarId
        self.title = title
        self.location = location
        self.notes = notes
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.colorId = colorId
        self.recurringEventId = recurringEventId
        self.recurrence = recurrence
        self.reminders = reminders
        self.url = url
    }

    /// The video-call link to join, if the event has one.
    public var conference: ConferenceLink? {
        Conference.link(url: url, location: location, notes: notes)
    }
}

/// A color category the user describes in plain words; Claude sorts events into these.
public struct EventCategory: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    /// Google event color id this category writes back.
    public var colorId: String
    public var details: String

    public init(id: String, name: String, colorId: String, details: String) {
        self.id = id
        self.name = name
        self.colorId = colorId
        self.details = details
    }

    /// Starter categories; the user can edit them in Settings.
    public static let defaults: [EventCategory] = [
        EventCategory(id: "social", name: "Social", colorId: "3",
                      details: "Friends, hangs, dinners and drinks, trivia, concerts, festivals, parties, birthdays, dates, movies, calls with family."),
        EventCategory(id: "professional", name: "Professional", colorId: "5",
                      details: "Interviews, networking, conferences, career and job-search events."),
        AlmanacCache.workCategory,
        EventCategory(id: "health", name: "Health", colorId: "7",
                      details: "Medical appointments, fitness classes, wellness and self-care."),
    ]
}

public struct ClassificationEntry: Codable, Hashable, Sendable {
    /// `ColorEngine.classificationKey` of the event when it was classified.
    public var key: String
    public var categoryId: String?

    public init(key: String, categoryId: String?) {
        self.key = key
        self.categoryId = categoryId
    }
}

public struct DayForecast: Codable, Hashable, Sendable {
    /// Local midnight of the day.
    public var date: Date
    /// SF Symbol name from WeatherKit.
    public var symbol: String
    /// Degrees in the phone's locale unit.
    public var high: Double
    public var low: Double
    /// 0…1
    public var precipChance: Double
    public var sunrise: Date?
    public var sunset: Date?

    public init(date: Date, symbol: String, high: Double, low: Double, precipChance: Double, sunrise: Date? = nil, sunset: Date? = nil) {
        self.date = date
        self.symbol = symbol
        self.high = high
        self.low = low
        self.precipChance = precipChance
        self.sunrise = sunrise
        self.sunset = sunset
    }
}

/// Same shape the Tarot app stores in its App Group.
public struct TarotDraw: Codable, Hashable, Sendable {
    public var cardID: String
    public var date: Date

    public init(cardID: String, date: Date) {
        self.cardID = cardID
        self.date = date
    }
}

/// Everything Almanac keeps on disk; the app writes it, the widget only reads it.
public struct AlmanacCache: Codable, Sendable {
    public var calendars: [CalendarInfo] = []
    public var events: [CalEvent] = []
    /// Google color id → background hex.
    public var eventColors: [String: String] = [:]
    public var categories: [EventCategory] = EventCategory.defaults
    /// Event id (or series id for recurring events) → category id.
    public var overrides: [String: String] = [:]
    /// Event id → Claude's last answer.
    public var classifications: [String: ClassificationEntry] = [:]
    public var hiddenCalendarIds: Set<String> = []
    /// Where typed events go when no "/calendar" is given; nil means Almanac picks.
    public var defaultCalendarId: String?
    /// Calendar id → category id; "" means keep the calendar's own color and never classify.
    public var pinnedCalendars: [String: String] = [:]
    public var lastSync: Date?
    public var lastError: String?
    public var forecast: [DayForecast] = []
    public var forecastFetched: Date?
    public var tarotDraws: [TarotDraw] = []
    /// Optional on disk, so a cache written before work calendars still decodes (see `workCalendarIds`).
    var storedWorkCalendarIds: Set<String>?
    var storedWorkHiddenIn: Set<String>?

    public init() {}
}
