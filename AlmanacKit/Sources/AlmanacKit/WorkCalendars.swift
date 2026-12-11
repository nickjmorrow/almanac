import Foundation

/// Where Almanac shows events: the app's five views and the home-screen widgets. Work events can be turned off in each.
public enum EventSurface: String, CaseIterable, Codable, Sendable {
    case list, day, week, month, year, widgets

    public var name: String {
        switch self {
        case .list: "List"
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        case .widgets: "Widgets"
        }
    }
}

/// A work calendar (an employer's calendar shared to the personal account) is marked by hand. Its events take the
/// Work category's color, are never sent to Claude to classify or as examples, are never the calendar Almanac picks
/// for a new event, and can be left out of any view.
public extension AlmanacCache {
    /// The category work calendars are colored with. Starter categories include it; marking a calendar adds it back if
    /// it was deleted.
    static let workCategory = EventCategory(id: "work", name: "Work", colorId: "8",
                                            details: "Company events like offsites, and anything from a work calendar.")

    var workCalendarIds: Set<String> {
        get { storedWorkCalendarIds ?? [] }
        set { storedWorkCalendarIds = newValue.isEmpty ? nil : newValue }
    }

    /// The views that leave work events out; empty means work shows everywhere.
    var workHiddenIn: Set<EventSurface> {
        get { Set((storedWorkHiddenIn ?? []).compactMap(EventSurface.init(rawValue:))) }
        set { storedWorkHiddenIn = newValue.isEmpty ? nil : Set(newValue.map(\.rawValue)) }
    }

    func isWork(calendarId: String) -> Bool {
        workCalendarIds.contains(calendarId)
    }

    func isWork(_ event: CalEvent) -> Bool {
        isWork(calendarId: event.calendarId)
    }

    /// Marks a calendar as work (pinned to the Work category) or back to an ordinary one that keeps its own color, so
    /// unmarking never starts sending its events to Claude.
    mutating func setWork(_ isWork: Bool, calendarId: String) {
        if isWork {
            workCalendarIds.insert(calendarId)
            if !categories.contains(where: { $0.id == Self.workCategory.id }) { categories.append(Self.workCategory) }
            pinnedCalendars[calendarId] = Self.workCategory.id
        } else {
            guard workCalendarIds.remove(calendarId) != nil else { return }
            pinnedCalendars[calendarId] = ""
        }
    }

    /// The events a view shows: hidden calendars left out, and work calendars too where work is turned off.
    func visibleEvents(on surface: EventSurface) -> [CalEvent] {
        let hidesWork = workHiddenIn.contains(surface)
        return events.filter { e in
            !hiddenCalendarIds.contains(e.calendarId) && !(hidesWork && isWork(e))
        }
    }
}
