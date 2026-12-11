import Foundation
import Testing
@testable import AlmanacKit

private let now = Date(timeIntervalSince1970: 1_793_000_000)

private func event(_ id: String, _ title: String, calendar: String, hoursAhead: Double = 1, colorId: String? = nil)
    -> CalEvent {
    let start = now.addingTimeInterval(hoursAhead * 3600)
    return CalEvent(id: id, calendarId: calendar, title: title, start: start, end: start.addingTimeInterval(1800),
                    colorId: colorId)
}

/// A personal calendar and a work calendar shared to the same account, with invented events.
private func cache() -> AlmanacCache {
    var cache = AlmanacCache()
    cache.calendars = [
        CalendarInfo(id: "home", name: "Personal", colorHex: "#9fe1e7", account: "someone@example.com"),
        CalendarInfo(id: "job", name: "colleague@example.org", colorHex: "#cabdbf", canWrite: false,
                     account: "someone@example.com"),
    ]
    cache.events = [
        event("p1", "Dentist", calendar: "home"),
        event("w1", "Quarterly planning", calendar: "job", hoursAhead: 2, colorId: "11"),
        event("w2", "Team standup", calendar: "job", hoursAhead: 3),
    ]
    cache.setWork(true, calendarId: "job")
    return cache
}

@Test func markingAWorkCalendarPinsItToWork() {
    var c = cache()
    #expect(c.workCalendarIds == ["job"])
    #expect(c.pinnedCalendars["job"] == "work")

    // Work comes back if it was deleted.
    c.categories.removeAll { $0.id == "work" }
    c.setWork(true, calendarId: "job")
    #expect(c.categories.contains { $0.id == "work" })

    // Unmarked, it keeps its own color rather than going to Claude.
    c.setWork(false, calendarId: "job")
    #expect(c.workCalendarIds.isEmpty)
    #expect(c.pinnedCalendars["job"] == "")
}

@Test func workEventsAreWorkWhateverColorTheyCameWith() {
    var c = cache()
    let planning = c.events.first { $0.id == "w1" }!
    #expect(ColorEngine.decide(planning, cache: c).categoryId == "work")

    // A pick made in Almanac still wins.
    c.overrides["w1"] = "social"
    #expect(ColorEngine.decide(planning, cache: c).categoryId == "social")
}

@Test func workEventsNeverGoToClaude() async throws {
    var c = cache()
    // Even if the calendar's coloring is set back to auto, or a work event is colored by hand.
    c.pinnedCalendars["job"] = nil
    c.overrides["w2"] = "professional"
    #expect(!ColorEngine.needsClassification(c).contains { c.isWork($0) })
    #expect(!ClaudeClassifier.examples(c).contains { $0.title == "Team standup" })

    let sent = Sent()
    let classifier = ClaudeClassifier { prompt in
        sent.append(prompt)
        return "{}"
    }
    _ = try await classifier.classify(c.events, cache: c)
    #expect(sent.text.contains("Dentist"))
    #expect(!sent.text.contains("Quarterly planning"))
    #expect(!sent.text.contains("Team standup"))
}

/// What the stand-in for Claude was sent.
private final class Sent: @unchecked Sendable {
    private let lock = NSLock()
    private var prompts: [String] = []
    func append(_ prompt: String) { lock.withLock { prompts.append(prompt) } }
    var text: String { lock.withLock { prompts.joined(separator: "\n") } }
}

@Test func workCanBeLeftOutOfEachView() {
    var c = cache()
    #expect(c.visibleEvents(on: .week).count == 3)

    c.workHiddenIn = [.month, .widgets]
    #expect(c.visibleEvents(on: .week).count == 3)
    #expect(c.visibleEvents(on: .month).map(\.id) == ["p1"])
    #expect(WidgetModel.entry(cache: c, now: now).rows.map(\.title) == ["Dentist"])

    c.workHiddenIn = []
    #expect(WidgetModel.entry(cache: c, now: now).rows.map(\.title) == ["Dentist", "Quarterly planning", "Team standup"])
}

@Test func anOlderCacheWithoutWorkSettingsStillLoads() throws {
    // Written before work calendars existed: no work keys at all.
    var old = AlmanacCache()
    old.hiddenCalendarIds = ["x"]
    var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
    json.removeValue(forKey: "storedWorkCalendarIds")
    json.removeValue(forKey: "storedWorkHiddenIn")
    let loaded = try JSONDecoder().decode(AlmanacCache.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(loaded.hiddenCalendarIds == ["x"])
    #expect(loaded.workCalendarIds.isEmpty)
    #expect(loaded.workHiddenIn.isEmpty)

    // And the settings round-trip.
    var c = cache()
    c.workHiddenIn = [.year]
    let back = try JSONDecoder().decode(AlmanacCache.self, from: JSONEncoder().encode(c))
    #expect(back.workCalendarIds == ["job"])
    #expect(back.workHiddenIn == [.year])
}

@Test func aNewReadOnlyCalendarKeepsItsColorUntilMarked() {
    var c = AlmanacCache()
    let personal = CalendarInfo(id: "home", name: "Personal", colorHex: "#9fe1e7", isPrimary: true,
                                account: "someone@example.com")
    c.updateCalendars([personal])
    c.updateCalendars([personal, CalendarInfo(id: "job", name: "colleague@example.org", colorHex: "#cabdbf",
                                              canWrite: false, account: "someone@example.com")])
    #expect(c.pinnedCalendars == ["job": ""])
    #expect(!c.hiddenCalendarIds.contains("job"))
    c.events = [event("w1", "Quarterly planning", calendar: "job")]
    #expect(ColorEngine.needsClassification(c).isEmpty)
}
