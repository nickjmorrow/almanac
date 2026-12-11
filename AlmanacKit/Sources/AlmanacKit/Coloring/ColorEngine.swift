import CryptoKit
import Foundation

public enum ColorSource: Sendable { case google, override, claude, calendar }

public struct ColorDecision: Equatable, Sendable {
    public var categoryId: String?
    public var hex: String
    public var source: ColorSource

    public init(categoryId: String?, hex: String, source: ColorSource) {
        self.categoryId = categoryId
        self.hex = hex
        self.source = source
    }
}

/// Picks each event's color: Google color, then Almanac override, then calendar pin,
/// then Claude's cached answer, then the calendar's own color.
public enum ColorEngine {
    /// Google's standard event palette, used until the account's `colors` response is cached.
    public static let googlePalette: [String: String] = [
        "1": "#7986cb", "2": "#33b679", "3": "#8e24aa", "4": "#e67c73", "5": "#f6bf26", "6": "#f4511e",
        "7": "#039be5", "8": "#616161", "9": "#3f51b5", "10": "#0b8043", "11": "#d50000",
    ]

    /// Stable across launches (unlike `hashValue`), so a renamed or moved event is reclassified.
    public static func classificationKey(_ e: CalEvent) -> String {
        // Not the calendar id: EventKit gives the same calendar a different id on each device.
        let text = [e.title, e.location ?? ""].joined(separator: "|")
        return SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    public static func decide(_ e: CalEvent, cache: AlmanacCache) -> ColorDecision {
        let calendarHex = cache.calendars.first { $0.id == e.calendarId }?.colorHex ?? googlePalette["8"]!
        // A work event is Work, whatever color it was given at work; only a pick made in Almanac changes it.
        if cache.isWork(e) {
            if let picked = category(cache.overrides[seriesId(e)], cache: cache) {
                return ColorDecision(categoryId: picked.id, hex: hex(picked, cache: cache), source: .override)
            }
            let work = category(AlmanacCache.workCategory.id, cache: cache) ?? AlmanacCache.workCategory
            return ColorDecision(categoryId: work.id, hex: hex(work, cache: cache), source: .calendar)
        }
        if let colorId = e.colorId {
            let category = cache.categories.first { $0.colorId == colorId }
            return ColorDecision(categoryId: category?.id, hex: hex(colorId, cache: cache) ?? calendarHex, source: .google)
        }
        if let category = category(cache.overrides[seriesId(e)], cache: cache) {
            return ColorDecision(categoryId: category.id, hex: hex(category, cache: cache), source: .override)
        }
        if let pin = cache.pinnedCalendars[e.calendarId] {
            let category = category(pin, cache: cache)
            return ColorDecision(categoryId: category?.id, hex: category.map { hex($0, cache: cache) } ?? calendarHex, source: .calendar)
        }
        if let entry = cache.classifications[e.id], entry.key == classificationKey(e),
           let category = category(entry.categoryId, cache: cache) {
            return ColorDecision(categoryId: category.id, hex: hex(category, cache: cache), source: .claude)
        }
        return ColorDecision(categoryId: nil, hex: calendarHex, source: .calendar)
    }

    /// Events Claude should (re)classify: on a visible, unpinned calendar, not colored or overridden,
    /// and with no cached answer for their current title and location.
    public static func needsClassification(_ cache: AlmanacCache) -> [CalEvent] {
        cache.events.filter { e in
            !cache.hiddenCalendarIds.contains(e.calendarId)
                && !cache.isWork(e)
                && cache.pinnedCalendars[e.calendarId] == nil
                && e.colorId == nil
                && cache.overrides[seriesId(e)] == nil
                && cache.classifications[e.id]?.key != classificationKey(e)
        }
    }

    public static func seriesId(_ e: CalEvent) -> String { e.recurringEventId ?? e.id }

    static func hex(_ category: EventCategory, cache: AlmanacCache) -> String {
        hex(category.colorId, cache: cache) ?? googlePalette["8"]!
    }

    private static func hex(_ colorId: String, cache: AlmanacCache) -> String? {
        cache.eventColors[colorId] ?? googlePalette[colorId]
    }

    private static func category(_ id: String?, cache: AlmanacCache) -> EventCategory? {
        guard let id, !id.isEmpty else { return nil }
        return cache.categories.first { $0.id == id }
    }
}
