import AlmanacKit
import SharedUI
import SwiftUI

/// Every repeating event in view, grouped by how often it comes round; each can be edited, paused or ended.
struct RepeatingEventsView: View {
    let model: AppModel

    @State private var search = ""
    @State private var expanded: String?
    @State private var editing: CalEvent?
    @State private var pausing: RepeatingSeries?
    @State private var ending: RepeatingSeries?

    var body: some View {
        let groups = grouped
        Form {
            if groups.isEmpty {
                EmptyState(search.isEmpty ? "No repeating events" : "No matches", systemImage: "repeat",
                           message: search.isEmpty ? "Repeating events in your calendars show here." : "Nothing repeating has that in its title.")
                    .listRowBackground(Color.clear)
            }
            ForEach(groups, id: \.cadence) { group in
                Section {
                    ForEach(group.series) { series in row(series) }
                } header: {
                    SectionLabel(group.cadence.title, count: group.series.count)
                }
                .listRowBackground(ThemeColor.card.view)
            }
        }
        .formStyle(.grouped)
        .listSurface()
        .navigationTitle("Repeating Events")
        .searchable(text: $search, prompt: "Filter by title")
        .sheet(item: $editing) { EventDetailSheet(model: model, event: $0) }
        .sheet(item: $pausing) { PauseSheet(model: model, series: $0) }
        .confirmationDialog(endTitle, isPresented: endShown, titleVisibility: .visible, presenting: ending) { series in
            Button("End Series", role: .destructive) { Task { await model.end(series) } }
            Button("Cancel", role: .cancel) {}
        } message: { series in
            Text(endMessage(series))
        }
    }

    private var grouped: [(cadence: Cadence, series: [RepeatingSeries])] {
        let query = search.trimmingCharacters(in: .whitespaces)
        let shown = model.repeatingSeries.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
        let byCadence = Dictionary(grouping: shown, by: \.cadence)
        return byCadence.keys.sorted().map { ($0, byCadence[$0] ?? []) }
    }

    private func row(_ series: RepeatingSeries) -> some View {
        let isExpanded = expanded == series.id
        return VStack(alignment: .leading, spacing: Space.m) {
            Button {
                withAnimation(Motion.standard) { expanded = isExpanded ? nil : series.id }
            } label: {
                HStack(alignment: .top, spacing: Space.m) {
                    Circle().fill(model.color(for: series.next ?? series.latest))
                        .frame(width: 10, height: 10)
                        .padding(.top, Space.xs)
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        Text(series.title).font(.subheadline.weight(.semibold)).foregroundStyle(ThemeColor.text)
                        Text(schedule(series)).textRole(.footnote).foregroundStyle(ThemeColor.dim)
                        Text(nextText(series)).textRole(.caption).foregroundStyle(series.next == nil ? ThemeColor.dim : ThemeColor.text)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColor.dim)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isExpanded ? "Hides the actions" : "Shows edit, skip dates and end")
            if isExpanded {
                // Side by side while each label fits on one line, stacked at large text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Space.s) { actions(series).fixedSize() }
                    VStack(spacing: Space.s) { actions(series) }
                }
                .buttonStyle(.secondary)
                .controlSize(.small)
            }
        }
        .padding(.vertical, Space.xxs)
    }

    @ViewBuilder private func actions(_ series: RepeatingSeries) -> some View {
        Button("Edit") { editing = series.next ?? series.latest }
        Button("Skip Dates…") { pausing = series }.disabled(series.next == nil)
        Button("End…", role: .destructive) { ending = series }.disabled(series.next == nil)
    }

    /// "Thursdays · 7:00 PM · Personal": when it falls, from the calendar's own rule for the series.
    private func schedule(_ series: RepeatingSeries) -> String {
        let event = series.current
        var parts: [String] = []
        if let recurrence = event.recurrence {
            parts.append(Series.schedule(recurrence, start: event.start))
            if let until = recurrence.until {
                parts.append("until " + until.formatted(.dateTime.month(.abbreviated).day().year()))
            }
        } else if case .weekly = series.cadence {
            // No rule to read (an older cache): the weekday of its dates.
            parts.append(event.start.formatted(.dateTime.weekday(.wide)) + "s")
        }
        parts.append(event.isAllDay ? "All day" : event.start.formatted(date: .omitted, time: .shortened))
        parts.append(model.calendarName(event.calendarId))
        return DisplayFormat.summary(parts)
    }

    private func nextText(_ series: RepeatingSeries) -> String {
        guard let next = series.next else { return "No more dates" }
        let left = series.upcoming().count
        return "Next: " + next.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            + " · \(left) to come"
    }

    private var endShown: Binding<Bool> {
        Binding(get: { ending != nil }, set: { if !$0 { ending = nil } })
    }

    private var endTitle: String {
        ending.map { "End “\($0.title)”?" } ?? ""
    }

    private func endMessage(_ series: RepeatingSeries) -> String {
        let from = series.next?.start.formatted(.dateTime.month(.abbreviated).day()) ?? ""
        return "This deletes every date from \(from) on from \(model.calendarName(series.calendarId)), "
            + "\(series.upcoming().count) of them in view. Dates already past stay."
    }
}

/// Deletes a series' dates until a day you pick; it carries on by itself after that. Calendars have no way to pause a
/// series, so the dates really go, and the sheet says so before anything is deleted.
private struct PauseSheet: View {
    let model: AppModel
    let series: RepeatingSeries

    @State private var until: Date
    @Environment(\.dismiss) private var dismiss

    private static let defaultWeeks = 4

    init(model: AppModel, series: RepeatingSeries) {
        self.model = model
        self.series = series
        let start = Calendar.current.startOfDay(for: .now)
        _until = State(initialValue: Calendar.current.date(byAdding: .day, value: Self.defaultWeeks * 7, to: start) ?? start)
    }

    var body: some View {
        let skipped = series.upcoming().filter { $0.start < until }
        NavigationStack {
            Form {
                Section {
                    Text(series.title).font(.subheadline.weight(.semibold))
                    DateRow("Skip until", date: $until, in: Date.now...Date.distantFuture)
                } footer: {
                    Text(summary(skipped))
                }
                .listRowBackground(ThemeColor.card.view)
            }
            .formStyle(.grouped)
            .rowsInList()
            .listSurface()
            .navigationTitle("Skip Dates")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(skipped.count == 1 ? "Delete 1 Date" : "Delete \(skipped.count) Dates", role: .destructive) {
                        dismiss()
                        Task { await model.skip(series, until: Calendar.current.startOfDay(for: until)) }
                    }
                    .disabled(skipped.isEmpty)
                }
            }
        }
        .sharedTheme(.almanac)
        #if os(iOS)
        .presentationDetents([.medium])
        #else
        .frame(minWidth: 380, minHeight: 220)
        #endif
    }

    private func summary(_ skipped: [CalEvent]) -> String {
        guard let first = skipped.first, let last = skipped.last else { return "No dates fall before then." }
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        let range = skipped.count == 1 ? first.start.formatted(style) : "\(first.start.formatted(style)) to \(last.start.formatted(style))"
        let dates = skipped.count == 1 ? "1 date" : "\(skipped.count) dates"
        return "Deletes \(dates) (\(range)) from \(model.calendarName(series.calendarId)). The series carries on after that; "
            + "the deleted dates don't come back by themselves."
    }
}
