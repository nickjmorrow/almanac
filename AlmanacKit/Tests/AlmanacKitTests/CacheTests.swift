import Foundation
import Testing
@testable import AlmanacKit

private func temporaryCacheURL() -> URL {
    FileManager.default.temporaryDirectory
        .appending(path: "almanac-tests-\(UUID().uuidString)")
        .appending(path: "cache.json")
}

@Test func cacheRoundTrips() throws {
    var cache = AlmanacCache()
    cache.calendars = [CalendarInfo(id: "cal", name: "Rowan", colorHex: "#9fe1e7", defaultReminders: [30], isPrimary: true)]
    cache.events = [CalEvent(id: "e1", calendarId: "cal", title: "Dinner", start: Date(timeIntervalSince1970: 1_800_000_000),
                             end: Date(timeIntervalSince1970: 1_800_003_600), colorId: "3", reminders: [60])]
    cache.eventColors = ["3": "#dbadff"]
    cache.overrides = ["e1": "social"]
    cache.classifications = ["e1": ClassificationEntry(key: "e1|abc", categoryId: "social")]
    cache.hiddenCalendarIds = ["cal"]
    cache.lastSync = Date(timeIntervalSince1970: 1_800_000_123.5)
    cache.tarotDraws = [TarotDraw(cardID: "the-fool", date: Date(timeIntervalSince1970: 1_800_000_000))]

    let url = temporaryCacheURL()
    CacheStore.save(cache, to: url)
    let loaded = CacheStore.load(from: url)

    #expect(loaded.calendars == cache.calendars)
    #expect(loaded.events == cache.events)
    #expect(loaded.eventColors == cache.eventColors)
    #expect(loaded.overrides == cache.overrides)
    #expect(loaded.classifications == cache.classifications)
    #expect(loaded.hiddenCalendarIds == cache.hiddenCalendarIds)
    #expect(loaded.lastSync == cache.lastSync)
    #expect(loaded.tarotDraws == cache.tarotDraws)
}

@Test func missingOrCorruptCacheLoadsEmpty() throws {
    let url = temporaryCacheURL()
    #expect(CacheStore.load(from: url).events.isEmpty)

    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("not json".utf8).write(to: url)
    #expect(CacheStore.load(from: url).categories == EventCategory.defaults)
}

@Test func cacheFileFallsBackToApplicationSupport() {
    let group = URL(filePath: "/tmp/group-container")
    #expect(CacheStore.fileURL(groupContainer: group).path == "/tmp/group-container/cache.json")
    #expect(CacheStore.fileURL(groupContainer: nil).path.hasSuffix("Application Support/Almanac/cache.json"))
}

@Test func timeOffCalendarsArePinnedWhenFirstSeen() {
    var cache = AlmanacCache()
    let personal = CalendarInfo(id: "me", name: "Personal", colorHex: "#9fe1e7", isPrimary: true)
    let pto = CalendarInfo(id: "pto", name: "PTO", colorHex: "#d06b64")
    let vacation = CalendarInfo(id: "vac", name: "Vacation", colorHex: "#42d692")
    cache.updateCalendars([personal, pto])
    #expect(cache.pinnedCalendars == ["pto": ""])

    // Once seen, the user's choice stands: an unpinned PTO stays unpinned.
    cache.pinnedCalendars["pto"] = nil
    cache.updateCalendars([personal, pto, vacation])
    #expect(cache.pinnedCalendars == ["vac": ""])
    #expect(cache.calendars.map(\.id) == ["me", "pto", "vac"])
}
