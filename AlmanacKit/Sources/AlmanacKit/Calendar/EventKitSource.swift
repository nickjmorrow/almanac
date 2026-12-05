import CoreGraphics
import EventKit
import Foundation

public struct NewEvent: Sendable {
    public var title: String
    public var location: String?
    public var start: Date
    /// Exclusive, as in `CalEvent`.
    public var end: Date
    public var isAllDay: Bool
    public var recurrence: Recurrence?
    public var alertMinutes: Int?

    public init(title: String, location: String? = nil, start: Date, end: Date, isAllDay: Bool = false,
                recurrence: Recurrence? = nil, alertMinutes: Int? = nil) {
        self.title = title
        self.location = location
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.recurrence = recurrence
        self.alertMinutes = alertMinutes
    }
}

/// What the event sheet can change.
public struct EventEdit: Sendable {
    public var title: String
    public var location: String
    public var notes: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool

    public init(title: String, location: String, notes: String, start: Date, end: Date, isAllDay: Bool) {
        self.title = title
        self.location = location
        self.notes = notes
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
    }
}

public enum EventKitError: Error {
    case noAccess
    case notFound
    case noWritableCalendar
}

/// Reads and writes the Mac's or iPhone's own calendar accounts (the Google account added in Settings).
@MainActor
public final class EventKitSource {
    public let store = EKEventStore()

    public init() {}

    public var hasAccess: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }

    public var accessDenied: Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        return status == .denied || status == .restricted
    }

    public func requestAccess() async -> Bool {
        (try? await store.requestFullAccessToEvents()) ?? false
    }

    /// Asks the system to fetch from Google now instead of on its own schedule.
    /// New data arrives later as an EKEventStoreChanged notification.
    /// Runs off the caller's thread: the call can block for a moment.
    public func refreshRemote() async {
        // EKEventStore is safe to use from any thread but isn't marked Sendable.
        nonisolated(unsafe) let store = store
        await Task.detached { store.refreshSourcesIfNecessary() }.value
    }

    public func calendars() -> [CalendarInfo] {
        let defaultId = store.defaultCalendarForNewEvents?.calendarIdentifier
        return store.calendars(for: .event).map { calendar in
            CalendarInfo(id: calendar.calendarIdentifier, name: calendar.title,
                         colorHex: EventKitMapping.hex(calendar.cgColor),
                         isPrimary: calendar.calendarIdentifier == defaultId,
                         canWrite: calendar.allowsContentModifications,
                         account: calendar.source?.title)
        }
    }

    public func events(from start: Date, to end: Date) -> [CalEvent] {
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate).compactMap(Self.calEvent)
    }

    public func insert(_ new: NewEvent, calendarId: String) throws -> CalEvent {
        guard let calendar = store.calendar(withIdentifier: calendarId) else { throw EventKitError.noWritableCalendar }
        let event = EKEvent(eventStore: store)
        event.calendar = calendar
        event.title = new.title
        event.location = new.location
        event.isAllDay = new.isAllDay
        event.startDate = new.start
        // EventKit's all-day end is the last day itself, not the day after.
        event.endDate = new.isAllDay ? new.end.addingTimeInterval(-1) : new.end
        if let recurrence = new.recurrence { event.recurrenceRules = [EventKitMapping.rule(recurrence)] }
        if let minutes = new.alertMinutes { event.alarms = [EKAlarm(relativeOffset: TimeInterval(-minutes * 60))] }
        try store.save(event, span: .thisEvent, commit: true)
        guard let saved = Self.calEvent(event) else { throw EventKitError.notFound }
        return saved
    }

    public func update(_ target: CalEvent, with edit: EventEdit, futureEvents: Bool) throws {
        guard let event = occurrence(of: target) else { throw EventKitError.notFound }
        event.title = edit.title
        event.location = edit.location.isEmpty ? nil : edit.location
        event.notes = edit.notes.isEmpty ? nil : edit.notes
        event.isAllDay = edit.isAllDay
        event.startDate = edit.start
        event.endDate = max(edit.end, edit.start)
        try store.save(event, span: futureEvents ? .futureEvents : .thisEvent, commit: true)
    }

    public func delete(_ target: CalEvent, futureEvents: Bool) throws {
        guard let event = occurrence(of: target) else { throw EventKitError.notFound }
        try store.remove(event, span: futureEvents ? .futureEvents : .thisEvent, commit: true)
    }

    /// The live EventKit occurrence behind a cached event.
    private func occurrence(of target: CalEvent) -> EKEvent? {
        guard let id = EventKitMapping.parse(target.id) else { return nil }
        let calendars = store.calendar(withIdentifier: target.calendarId).map { [$0] }
        let predicate = store.predicateForEvents(withStart: id.start.addingTimeInterval(-1),
                                                 end: max(target.end, id.start.addingTimeInterval(60)),
                                                 calendars: calendars)
        return store.events(matching: predicate).first {
            $0.calendarItemExternalIdentifier == id.external && abs($0.startDate.timeIntervalSince(id.start)) < 1
        }
    }

    private static func calEvent(_ event: EKEvent) -> CalEvent? {
        guard event.status != .canceled,
              !(event.attendees ?? []).contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }),
              let external = event.calendarItemExternalIdentifier,
              let calendarId = event.calendar?.calendarIdentifier else { return nil }
        // EventKit's all-day end is 23:59:59 of the last day; the cache uses the next midnight.
        let end: Date = event.isAllDay
            ? (Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: event.endDate)) ?? event.endDate)
            : event.endDate
        return CalEvent(id: EventKitMapping.eventId(external: external, start: event.startDate),
                        calendarId: calendarId,
                        title: event.title ?? "(No title)",
                        location: event.location,
                        notes: event.notes,
                        start: event.startDate,
                        end: end,
                        isAllDay: event.isAllDay,
                        recurringEventId: event.hasRecurrenceRules ? external : nil,
                        recurrence: event.recurrenceRules?.first.flatMap { EventKitMapping.recurrence($0, start: event.startDate) },
                        reminders: EventKitMapping.minutes(event.alarms),
                        url: event.url?.absoluteString)
    }
}

/// The pure parts of talking to EventKit, kept apart so they can be tested without calendar access.
public enum EventKitMapping {
    /// The external identifier is the server's UID, so it's the same on the Mac and the iPhone.
    public static func eventId(external: String, start: Date) -> String {
        "\(external)|\(Int(start.timeIntervalSince1970))"
    }

    public static func parse(_ id: String) -> (external: String, start: Date)? {
        guard let bar = id.lastIndex(of: "|"), let seconds = Double(id[id.index(after: bar)...]) else { return nil }
        return (String(id[..<bar]), Date(timeIntervalSince1970: seconds))
    }

    public static func rule(_ recurrence: Recurrence, calendar: Calendar = .current) -> EKRecurrenceRule {
        // `until` is the start of the last day; an occurrence later that day still counts.
        let end = recurrence.until
            .map { (calendar.date(byAdding: .day, value: 1, to: $0) ?? $0).addingTimeInterval(-1) }
            .map { EKRecurrenceEnd(end: $0) }
        let interval = recurrence.interval
        func rule(_ frequency: EKRecurrenceFrequency, on days: [EKRecurrenceDayOfWeek]? = nil) -> EKRecurrenceRule {
            EKRecurrenceRule(recurrenceWith: frequency, interval: interval, daysOfTheWeek: days, daysOfTheMonth: nil,
                             monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil, end: end)
        }
        switch recurrence.pattern {
        case .daily:
            return rule(.daily)
        case .weekdays:
            let days: [EKWeekday] = [.monday, .tuesday, .wednesday, .thursday, .friday]
            return rule(.weekly, on: days.map { EKRecurrenceDayOfWeek($0) })
        case .weekly(let weekdays):
            return rule(.weekly, on: weekdays.compactMap { EKWeekday(rawValue: $0) }.map { EKRecurrenceDayOfWeek($0) })
        case .monthly:
            return rule(.monthly)
        case .monthlyOn(let ordinal, let weekday):
            return rule(.monthly, on: EKWeekday(rawValue: weekday).map { [EKRecurrenceDayOfWeek($0, weekNumber: ordinal)] })
        case .yearly:
            return rule(.yearly)
        }
    }

    /// The calendar's rule as a `Recurrence`; nil for a rule it can't express (several months, days of the year).
    public static func recurrence(_ rule: EKRecurrenceRule, start: Date, calendar: Calendar = .current) -> Recurrence? {
        let until = rule.recurrenceEnd?.endDate.map { calendar.startOfDay(for: $0) }
        let days = rule.daysOfTheWeek ?? []
        let pattern: Recurrence.Pattern
        switch rule.frequency {
        case .daily:
            pattern = .daily
        case .weekly:
            let weekdays = days.map(\.dayOfTheWeek.rawValue).sorted()
            if weekdays == [2, 3, 4, 5, 6], rule.interval == 1 {
                pattern = .weekdays
            } else {
                // A weekly rule without days falls on the first date's weekday.
                pattern = .weekly(weekdays.isEmpty ? [calendar.component(.weekday, from: start)] : weekdays)
            }
        case .monthly:
            if let day = days.first {
                // "2nd Friday" comes either as the day's week number or as a set position.
                let ordinal = day.weekNumber != 0 ? day.weekNumber : (rule.setPositions?.first?.intValue ?? 0)
                guard ordinal != 0 else { return nil }
                pattern = .monthlyOn(ordinal: ordinal < 0 ? Recurrence.lastOrdinal : ordinal, weekday: day.dayOfTheWeek.rawValue)
            } else {
                pattern = .monthly
            }
        case .yearly:
            pattern = .yearly
        @unknown default:
            return nil
        }
        return Recurrence(pattern, interval: rule.interval, until: until)
    }

    /// Minutes before the start, from relative alarms.
    public static func minutes(_ alarms: [EKAlarm]?) -> [Int] {
        (alarms ?? []).map { Int((-$0.relativeOffset / 60).rounded()) }
    }

    public static func isGoogleAccount(_ title: String?) -> Bool {
        guard let title = title?.lowercased() else { return false }
        return title.contains("gmail") || title.contains("google")
    }

    static func hex(_ color: CGColor?) -> String {
        guard let color,
              let rgb = color.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil),
              let parts = rgb.components, parts.count >= 3 else { return "#888888" }
        let channels = parts.prefix(3).map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", channels[0], channels[1], channels[2])
    }
}
