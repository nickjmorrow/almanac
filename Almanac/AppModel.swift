import AlmanacKit
import EventKit
import Foundation
import Observation
import os
import SharedUI
import SwiftUI
import WidgetKit

@MainActor @Observable
final class AppModel {
    var cache: AlmanacCache
    var syncing = false
    /// True from the click of the refresh button until Google's answer is read (or a few seconds pass).
    private(set) var refreshing = false
    /// Counts EKEventStoreChanged notifications, so a refresh can tell when new data has landed.
    private var storeChanges = 0
    /// A short error shown over the week view; cleared on the next success.
    var banner: String?
    /// The view on screen; work events show or not per view (Settings → Work).
    var surface: EventSurface = .week
    private(set) var hasCalendarAccess = false
    private(set) var accessDenied = false
    let isSample: Bool
    /// The days the views scroll through: 60 back and 400 ahead, widened to any year the year view opens.
    private(set) var shown = ShownRange(around: .now, pastDays: AppModel.pastDays, futureDays: AppModel.futureDays)

    private let source = EventKitSource()
    private var storeObserver: NSObjectProtocol?
    private var iCloudObserver: NSObjectProtocol?

    /// The synced window, which is also how far the calendar scrolls.
    private static let pastDays = 60
    private static let futureDays = 400
    /// A -sample launch never writes to a real calendar, whatever ids its made-up events carry.
    private static let sampleBanner = "Sample data: nothing is saved to your calendars."
    private static let weatherMaxAge: TimeInterval = 3_600
    private static let refreshWait: TimeInterval = 4
    /// Long enough to read as "it did something" even when nothing changed.
    private static let minimumSpin: TimeInterval = 0.6
    private static let log = Logger(subsystem: "com.nicholai.almanac", category: "sync")

    init(arguments: [String]) {
        isSample = arguments.contains("-sample")
        cache = isSample ? SampleData.cache() : CacheStore.load()
        guard !isSample else { return }
        refreshAccessState()
        // Edits from Calendar.app, Fantastical or another device arrive here.
        storeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: source.store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.storeChanges += 1
                await self?.sync()
            }
        }
        // Colors the Mac just worked out arrive here on the iPhone.
        iCloudObserver = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.sync() }
        }
    }

    // MARK: Calendar access

    func requestAccess() async {
        _ = await source.requestAccess()
        refreshAccessState()
        await sync()
    }

    private func refreshAccessState() {
        hasCalendarAccess = source.hasAccess
        accessDenied = source.accessDenied
    }

    // MARK: Sync

    func sync() async {
        guard !isSample, !syncing else { return }
        syncing = true
        defer { syncing = false }

        ColoringSync.pull(into: &cache)
        refreshAccessState()
        if hasCalendarAccess {
            readCalendars()
            await classify()
        }
        await refreshWeatherIfStale()
        refreshTarot()
        save()
    }

    /// The refresh button and ⌘R. Sets `refreshing` right away so the spinner shows on the click.
    func startRefresh() {
        guard !isSample, !refreshing else { return }
        refreshing = true
        Task { await refresh() }
    }

    /// Has the system refetch from Google, reads what it has now, then waits for the fetch's
    /// EKEventStoreChanged (EventKit gives no completion), at most a few seconds.
    private func refresh() async {
        defer { refreshing = false }
        let started = Date.now
        let changesBefore = storeChanges
        if hasCalendarAccess {
            await source.refreshRemote()
        }
        NSUbiquitousKeyValueStore.default.synchronize()
        await sync()
        while storeChanges == changesBefore, Date.now.timeIntervalSince(started) < Self.refreshWait {
            try? await Task.sleep(for: .milliseconds(200))
        }
        while syncing { try? await Task.sleep(for: .milliseconds(100)) }
        // A change that landed while another sync was running was skipped by sync's guard.
        if storeChanges != changesBefore { await sync() }
        let shown = Date.now.timeIntervalSince(started)
        if shown < Self.minimumSpin { try? await Task.sleep(for: .seconds(Self.minimumSpin - shown)) }
    }

    private func readCalendars() {
        let now = Date.now
        cache.updateCalendars(source.calendars())
        let end = Calendar.current.date(byAdding: .day, value: 1, to: shown.last) ?? shown.last
        cache.events = source.events(from: shown.first, to: end)
        cache.lastSync = now
        cache.lastError = nil
    }

    /// Only the Mac classifies (with the claude CLI); the iPhone gets the answers through iCloud.
    private func classify() async {
        #if os(macOS)
        guard let classifier = ClaudeClassifier.cli() else { return }
        let pending = ColorEngine.needsClassification(cache)
        guard !pending.isEmpty else { return }
        let answers: [String: String?]
        do {
            answers = try await classifier.classify(pending, cache: cache)
        } catch {
            Self.log.error("Classification failed: \(String(describing: error), privacy: .public)")
            return
        }
        for event in pending where answers.keys.contains(event.id) {
            cache.classifications[event.id] = ClassificationEntry(
                key: ColorEngine.classificationKey(event), categoryId: answers[event.id] ?? nil)
        }
        ColoringSync.push(cache)
        #endif
    }

    private func refreshWeatherIfStale() async {
        if let fetched = cache.forecastFetched, Date.now.timeIntervalSince(fetched) < Self.weatherMaxAge { return }
        guard let location = await LocationFix.current() else { return }
        if let forecast = try? await WeatherProvider.forecast(latitude: location.latitude, longitude: location.longitude) {
            cache.forecast = forecast
            cache.forecastFetched = .now
        }
    }

    private func refreshTarot() {
        #if os(iOS)
        let draws = TarotSource.readTarotApp()
        if !draws.isEmpty {
            TarotSource.mirrorToICloud(draws)
            cache.tarotDraws = draws
            return
        }
        #endif
        let mirrored = TarotSource.readICloud()
        if !mirrored.isEmpty { cache.tarotDraws = mirrored }
    }

    func save() {
        guard !isSample else { return }
        CacheStore.save(cache)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Settings edits to categories and pins; shared with the other device.
    func saveColoring() {
        ColoringSync.push(cache)
        save()
    }

    // MARK: Editing

    func add(_ parsed: ParsedEvent) async {
        guard !isSample else { banner = Self.sampleBanner; return }
        guard let calendar = calendarFor(hint: parsed.calendarHint) else {
            banner = "No calendar to add to. Allow calendar access in Settings."
            return
        }
        let start = parsed.start ?? Self.nextWholeHour()
        let end: Date
        if let parsedEnd = parsed.end {
            end = parsedEnd
        } else if parsed.isAllDay {
            end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        } else {
            end = start + 3_600
        }
        let new = NewEvent(title: parsed.title.isEmpty ? "New event" : parsed.title,
                           location: parsed.location, start: start, end: end, isAllDay: parsed.isAllDay,
                           recurrence: parsed.recurrence, alertMinutes: parsed.alertMinutes)
        do {
            _ = try source.insert(new, calendarId: calendar.id)
            await sync()
        } catch {
            banner = "Couldn't add “\(new.title)”: \(error.localizedDescription)"
        }
    }

    func update(_ event: CalEvent, with edit: EventEdit, futureEvents: Bool) async {
        guard !isSample else { banner = Self.sampleBanner; return }
        do {
            try source.update(event, with: edit, futureEvents: futureEvents)
            await sync()
        } catch {
            banner = "Couldn't save “\(event.title)”: \(error.localizedDescription)"
        }
    }

    func delete(_ event: CalEvent, futureEvents: Bool) async {
        guard !isSample else { await remove([event], futureEvents: futureEvents, title: event.title); return }
        do {
            try source.delete(event, futureEvents: futureEvents)
            await sync()
        } catch {
            banner = "Couldn't delete “\(event.title)”: \(error.localizedDescription)"
        }
    }

    /// Deletes a series' dates from now until `until` (exclusive); it carries on by itself after that.
    func skip(_ series: RepeatingSeries, until: Date) async {
        let skipped = series.upcoming().filter { $0.start < until }
        await remove(skipped, futureEvents: false, title: series.title)
    }

    /// Removes the series' next date and every one after it; the dates already past stay.
    func end(_ series: RepeatingSeries) async {
        guard let next = series.next else { return }
        await remove([next], futureEvents: true, title: series.title)
    }

    private func remove(_ occurrences: [CalEvent], futureEvents: Bool, title: String) async {
        if isSample {
            // Sample data has no calendar behind it: drop the dates from the cache only.
            let ids = Set(occurrences.map(\.id))
            let seriesIds = Set(occurrences.compactMap(\.recurringEventId))
            let from = occurrences.map(\.start).min() ?? .distantFuture
            cache.events.removeAll { ids.contains($0.id) || (futureEvents && seriesIds.contains($0.recurringEventId ?? "") && $0.start >= from) }
            return
        }
        do {
            for occurrence in occurrences {
                try source.delete(occurrence, futureEvents: futureEvents)
            }
        } catch {
            banner = "Couldn't change “\(title)”: \(error.localizedDescription)"
        }
        await sync()
    }

    func setCategory(_ categoryId: String, for event: CalEvent) {
        cache.overrides[event.recurringEventId ?? event.id] = categoryId
        saveColoring()
    }

    // MARK: Reading

    func color(for event: CalEvent) -> Color {
        Color.stored(ColorEngine.decide(event, cache: cache).hex)
    }

    func category(for event: CalEvent) -> EventCategory? {
        guard let id = ColorEngine.decide(event, cache: cache).categoryId else { return nil }
        return cache.categories.first { $0.id == id }
    }

    func categoryHex(_ category: EventCategory) -> String {
        colorHex(id: category.colorId)
    }

    /// A Google event color's hex: the account's own, else Google's palette.
    func colorHex(id: String) -> String {
        cache.eventColors[id] ?? ColorEngine.googlePalette[id] ?? "#888888"
    }

    /// Every repeating event on a shown calendar, work included whatever the view.
    var repeatingSeries: [RepeatingSeries] {
        Series.all(in: cache.events.filter { !cache.hiddenCalendarIds.contains($0.calendarId) })
    }

    var visibleEvents: [CalEvent] {
        cache.visibleEvents(on: surface)
    }

    /// Marks a calendar as work or not; both devices keep their own marks, as with each calendar's coloring.
    func setWork(_ isWork: Bool, calendarId: String) {
        cache.setWork(isWork, calendarId: calendarId)
        saveColoring()
    }

    func events(on day: Date) -> [CalEvent] {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        return visibleEvents.filter { $0.start < end && $0.end > start }.sorted { $0.start < $1.start }
    }

    /// Every day the views scroll through, at midnight.
    var shownDays: [Date] { shown.days() }

    /// The year view calls this for the year it shows, so each of its months has its events and can be opened.
    func show(yearOf date: Date) {
        guard shown.include(yearOf: date), !isSample, hasCalendarAccess else { return }
        readCalendars()
        save()
    }

    func forecast(on day: Date) -> DayForecast? {
        cache.forecast.first { Calendar.current.isDate($0.date, inSameDayAs: day) }
    }

    func tarot(on day: Date) -> TarotCard? {
        TarotSource.draw(on: day, in: cache.tarotDraws).flatMap { TarotDeck.card($0.cardID) }
    }

    func calendarName(_ id: String) -> String {
        cache.calendars.first { $0.id == id }?.name ?? ""
    }

    var writableCalendars: [CalendarInfo] {
        cache.calendars.filter { $0.canWrite && !cache.hiddenCalendarIds.contains($0.id) }
    }

    /// "/vacation" picks a calendar by name; otherwise the chosen default, else the shown Google calendar
    /// with the most events (the system default is often a hidden iCloud calendar).
    func calendarFor(hint: String?) -> CalendarInfo? {
        let writable = writableCalendars
        if let hint = hint?.lowercased(), !hint.isEmpty,
           let match = writable.first(where: { $0.name.lowercased().hasPrefix(hint) }) {
            return match
        }
        if let chosen = writable.first(where: { $0.id == cache.defaultCalendarId }) { return chosen }
        // Almanac never picks a work calendar by itself: it only gets a new event when named or chosen.
        let personal = writable.filter { !cache.isWork(calendarId: $0.id) }
        let eventCounts = Dictionary(grouping: cache.events, by: \.calendarId).mapValues(\.count)
        let google = personal.filter { EventKitMapping.isGoogleAccount($0.account) }
        return google.max { (eventCounts[$0.id] ?? 0) < (eventCounts[$1.id] ?? 0) } ?? personal.first
    }

    private static func nextWholeHour() -> Date {
        let calendar = Calendar.current
        let hour = calendar.dateInterval(of: .hour, for: .now)?.start ?? .now
        return calendar.date(byAdding: .hour, value: 1, to: hour) ?? .now
    }
}
