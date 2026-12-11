import Foundation
import os

/// Reads and writes `cache.json` in the shared App Group so the widget sees what the app saved.
public enum CacheStore {
    /// The Mac sandbox only grants team-prefixed group containers to apps outside the App Store.
    /// The prefix comes from the build's team (Info.plist key AlmanacMacAppGroup, set in project.yml).
    #if os(macOS)
    public static let appGroup = Bundle.main.object(forInfoDictionaryKey: "AlmanacMacAppGroup") as? String ?? "group.com.nicholai.almanac"
    #else
    public static let appGroup = "group.com.nicholai.almanac"
    #endif

    public static func load() -> AlmanacCache {
        load(from: fileURL(groupContainer: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)))
    }

    public static func save(_ cache: AlmanacCache) {
        save(cache, to: fileURL(groupContainer: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)))
    }

    /// A missing or unreadable file gives an empty cache; the next sync refills it.
    static func load(from url: URL) -> AlmanacCache {
        guard let data = try? Data(contentsOf: url),
              let cache = try? JSONDecoder().decode(AlmanacCache.self, from: data) else { return AlmanacCache() }
        return cache
    }

    static func save(_ cache: AlmanacCache, to url: URL) {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(cache).write(to: url, options: .atomic)
        } catch {
            Logger(subsystem: "com.nicholai.almanac", category: "cache").error("Couldn't save cache: \(error)")
        }
    }

    /// Without the App Group entitlement (tests, `swift run`) the cache lives in Application Support.
    static func fileURL(groupContainer: URL?) -> URL {
        let folder = groupContainer ?? URL.applicationSupportDirectory.appending(path: "Almanac")
        return folder.appending(path: "cache.json")
    }
}

extension AlmanacCache {
    /// These keep their calendar color and are never classified, unless the user changes the pin.
    static let timeOffCalendarNames: Set<String> = ["Holiday Off", "PTO", "Vacation"]

    /// Replaces the calendar list. The first time a calendar appears, time-off calendars keep their own color,
    /// and calendars from other accounts start hidden when a Google account is present.
    public mutating func updateCalendars(_ fresh: [CalendarInfo]) {
        let known = Set(calendars.map(\.id))
        let hasGoogle = fresh.contains { EventKitMapping.isGoogleAccount($0.account) }
        for calendar in fresh where !known.contains(calendar.id) {
            // A calendar shared in read-only (a work calendar, usually) keeps its own color until the user
            // picks otherwise, so its events never reach Claude before it can be marked as work.
            if Self.timeOffCalendarNames.contains(calendar.name) || (!calendar.canWrite && !calendar.isPrimary) {
                pinnedCalendars[calendar.id] = ""
            }
            if hasGoogle && !EventKitMapping.isGoogleAccount(calendar.account) {
                hiddenCalendarIds.insert(calendar.id)
            }
        }
        calendars = fresh
    }
}
