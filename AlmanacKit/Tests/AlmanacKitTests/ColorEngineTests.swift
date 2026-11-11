import Foundation
import Testing
@testable import AlmanacKit

private let day = Date(timeIntervalSince1970: 1_793_000_000)

private func event(_ id: String, _ title: String, calendar: String = "me", colorId: String? = nil,
                   series: String? = nil) -> CalEvent {
    CalEvent(id: id, calendarId: calendar, title: title, start: day, end: day.addingTimeInterval(3600),
             colorId: colorId, recurringEventId: series)
}

private func cache(_ events: [CalEvent]) -> AlmanacCache {
    var cache = AlmanacCache()
    cache.calendars = [
        CalendarInfo(id: "me", name: "Personal", colorHex: "#9fe1e7"),
        CalendarInfo(id: "work", name: "Acme Corp", colorHex: "#cabdbf"),
        CalendarInfo(id: "holidays", name: "Holiday Off", colorHex: "#16a765"),
    ]
    cache.events = events
    return cache
}

private func classified(_ cache: inout AlmanacCache, _ e: CalEvent, _ categoryId: String?) {
    cache.classifications[e.id] = ClassificationEntry(key: ColorEngine.classificationKey(e), categoryId: categoryId)
}

@Test func googleColorWins() {
    let e = event("a", "Drinks", colorId: "3")
    var c = cache([e])
    c.eventColors["3"] = "#dbadff"
    classified(&c, e, "health")
    #expect(ColorEngine.decide(e, cache: c) == ColorDecision(categoryId: "social", hex: "#dbadff", source: .google))

    // No palette from Google yet: fall back to the standard hex.
    c.eventColors = [:]
    #expect(ColorEngine.decide(e, cache: c).hex == "#8e24aa")
}

@Test func overrideBeatsClaude() {
    let e = event("a", "Massage")
    var c = cache([e])
    classified(&c, e, "health")
    c.overrides["a"] = "social"
    #expect(ColorEngine.decide(e, cache: c) == ColorDecision(categoryId: "social", hex: "#8e24aa", source: .override))

    // Recurring events are overridden by series id.
    let weekly = event("w_20261103", "Yoga class", series: "w")
    c.overrides["w"] = "health"
    #expect(ColorEngine.decide(weekly, cache: c).categoryId == "health")
    #expect(ColorEngine.needsClassification(c).isEmpty)
}

@Test func claudeCachedUsedWhenKeyMatches() {
    let e = event("a", "Design review")
    var c = cache([e])
    classified(&c, e, "professional")
    #expect(ColorEngine.decide(e, cache: c) == ColorDecision(categoryId: "professional", hex: "#f6bf26", source: .claude))
    #expect(ColorEngine.needsClassification(c).isEmpty)
}

@Test func staleKeyNeedsReclassification() {
    var e = event("a", "Design review")
    var c = cache([e])
    classified(&c, e, "professional")
    e.title = "Dinner with Ines"
    c.events = [e]
    #expect(ColorEngine.needsClassification(c).map(\.id) == ["a"])
    #expect(ColorEngine.decide(e, cache: c).source == .calendar)
}

@Test func pinnedCalendarSkipsClaude() {
    let offsite = event("a", "Offsite", calendar: "work")
    let holiday = event("b", "Thanksgiving", calendar: "holidays")
    let hidden = event("c", "Someone's birthday", calendar: "me")
    var c = cache([offsite, holiday, hidden])
    c.pinnedCalendars = ["work": "work", "holidays": ""]
    c.hiddenCalendarIds = ["me"]
    #expect(ColorEngine.decide(offsite, cache: c) == ColorDecision(categoryId: "work", hex: "#616161", source: .calendar))
    #expect(ColorEngine.decide(holiday, cache: c) == ColorDecision(categoryId: nil, hex: "#16a765", source: .calendar))
    #expect(ColorEngine.needsClassification(c).isEmpty)
}

@Test func noMatchFallsBackToCalendarColor() {
    let e = event("a", "Pick up package")
    var c = cache([e])
    classified(&c, e, nil)
    #expect(ColorEngine.decide(e, cache: c) == ColorDecision(categoryId: nil, hex: "#9fe1e7", source: .calendar))
    #expect(ColorEngine.needsClassification(c).isEmpty)
}

/// EventKit gives the same calendar a different id on each device, so the key can't depend on it.
@Test func classificationKeyIsTheSameOnEveryDevice() {
    let onMac = CalEvent(id: "x|1", calendarId: "MAC-CAL-ID", title: "Hang with Kai", start: day, end: day)
    var onPhone = onMac
    onPhone.calendarId = "PHONE-CAL-ID"
    #expect(ColorEngine.classificationKey(onMac) == ColorEngine.classificationKey(onPhone))
}
