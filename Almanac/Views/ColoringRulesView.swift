import AlmanacKit
import SharedUI
import SwiftUI

/// Read-only view of everything that decides an event's color, in the order ColorEngine checks it.
struct ColoringRulesView: View {
    let model: AppModel

    private var cache: AlmanacCache { model.cache }

    var body: some View {
        Form {
            Group {
                orderSection
                calendarSection
                overridesSection
                categoriesSection
                claudeSection
            }
            .listRowBackground(ThemeColor.card.view)
        }
        .formStyle(.grouped)
        .disclosureGroupStyle(.themed)
        .listSurface()
        .navigationTitle("Coloring Rules")
    }

    // MARK: Order

    private var orderSection: some View {
        Section {
            step(1, "Google event color", "A color set on the event in Google Calendar or Fantastical always wins.")
            step(2, "Your choice", "A category you picked in an event's detail sheet (covers the whole series).")
            step(3, "Calendar rule", "A calendar set to \u{201C}Always …\u{201D} or \u{201C}Keep calendar color\u{201D} in Settings.")
            step(4, "Claude", "Claude's answer for the event's title and place. Changing its title or place asks again.")
            step(5, "Calendar color", "Anything else keeps its calendar's own color.")
        } header: {
            Text("How a color is picked")
        } footer: {
            Text("The first rule that applies sets the color.")
        }
    }

    private func step(_ n: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text("\(n)").titleFace(size: 15, relativeTo: .subheadline, bold: true).foregroundStyle(ThemeColor.accent).frame(width: 14)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).textRole(.caption).foregroundStyle(ThemeColor.dim)
            }
        }
    }

    // MARK: Calendars

    private var calendarSection: some View {
        Section {
            ForEach(cache.calendars) { calendar in
                LabeledContent {
                    Text(calendarRule(calendar.id)).foregroundStyle(ThemeColor.dim)
                } label: {
                    Label {
                        Text(calendar.name)
                    } icon: {
                        Image(systemName: "circle.fill").foregroundStyle(Color.stored(calendar.colorHex))
                    }
                }
            }
        } header: {
            Text("Calendars")
        } footer: {
            Text("Change these in Settings → Calendars.")
        }
    }

    private func calendarRule(_ id: String) -> String {
        if cache.hiddenCalendarIds.contains(id) { return "Hidden" }
        guard let pin = cache.pinnedCalendars[id] else { return "Claude" }
        if pin.isEmpty { return "Own color" }
        return "Always " + (cache.categories.first { $0.id == pin }?.name ?? "?")
    }

    // MARK: Overrides

    private var overrides: [(title: String, category: EventCategory)] {
        var titles: [String: String] = [:]
        for event in cache.events { titles[ColorEngine.seriesId(event)] = titles[ColorEngine.seriesId(event)] ?? event.title }
        return cache.overrides.compactMap { seriesId, categoryId in
            guard let title = titles[seriesId], let category = cache.categories.first(where: { $0.id == categoryId })
            else { return nil }
            return (title, category)
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    @ViewBuilder private var overridesSection: some View {
        let rows = overrides
        Section {
            if rows.isEmpty {
                Text("None yet").foregroundStyle(ThemeColor.dim)
            }
            ForEach(rows, id: \.title) { row in
                LabeledContent(row.title) { categoryTag(row.category) }
            }
        } header: {
            Text("Your choices")
        } footer: {
            Text("Set or change one from an event's detail sheet. Only events in the synced window are listed.")
        }
    }

    // MARK: Categories

    private var categoriesSection: some View {
        Section {
            ForEach(cache.categories) { category in
                VStack(alignment: .leading, spacing: Space.xs) {
                    HStack(spacing: Space.s) {
                        Circle().fill(Color.stored(model.categoryHex(category))).frame(width: 9, height: 9)
                        Text(category.name).font(.subheadline.weight(.semibold))
                    }
                    Text(category.details.isEmpty ? "No description" : category.details)
                        .textRole(.caption).foregroundStyle(ThemeColor.dim)
                }
            }
        } header: {
            Text("What Claude is told")
        } footer: {
            Text("Claude gets these descriptions plus up to 30 events you colored by hand as examples. Edit them in Settings → Categories.")
        }
    }

    // MARK: Claude's answers

    /// Unique titles Claude sorted into each category (current answers only).
    private var claudeAnswers: [(category: EventCategory, titles: [String])] {
        var byCategory: [String: Set<String>] = [:]
        for event in cache.events {
            let decision = ColorEngine.decide(event, cache: cache)
            guard decision.source == .claude, let id = decision.categoryId else { continue }
            byCategory[id, default: []].insert(event.title)
        }
        return cache.categories.compactMap { category in
            guard let titles = byCategory[category.id], !titles.isEmpty else { return nil }
            return (category, titles.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
        }
    }

    @ViewBuilder private var claudeSection: some View {
        let groups = claudeAnswers
        Section {
            if groups.isEmpty {
                Text("No answers yet").foregroundStyle(ThemeColor.dim)
            }
            ForEach(groups, id: \.category.id) { group in
                DisclosureGroup {
                    ForEach(group.titles, id: \.self) { Text($0).textRole(.footnote) }
                } label: {
                    HStack {
                        categoryTag(group.category)
                        Spacer()
                        Text("\(group.titles.count)").foregroundStyle(ThemeColor.dim)
                    }
                }
            }
        } header: {
            Text("Claude's answers")
        } footer: {
            Text("To correct one, pick a category in that event's detail sheet; it becomes an example for next time.")
        }
    }

    private func categoryTag(_ category: EventCategory) -> some View {
        HStack(spacing: Space.s) {
            Circle().fill(Color.stored(model.categoryHex(category))).frame(width: 9, height: 9)
            Text(category.name)
        }
    }
}
