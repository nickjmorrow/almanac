import AlmanacKit
import SharedUI
import SwiftUI

/// Upcoming events grouped by day, in one list that scrolls through the whole synced window.
struct AgendaList: View {
    let model: AppModel
    @Binding var firstDay: Date
    /// Scrolling the list moves `firstDay`; off, the list only follows it.
    let followsScroll: Bool
    let onSelectEvent: (CalEvent) -> Void

    @State private var topDay: Date?

    var body: some View {
        let days = sections
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(days) { section in
                    AgendaDaySection(model: model, section: section, onSelectEvent: onSelectEvent)
                        .id(section.day)
                }
            }
            .scrollTargetLayout()
        }
        .scrollPosition(id: $topDay, anchor: .top)
        .onAppear { topDay = target(in: days) }
        .onChange(of: firstDay) { _, _ in
            let next = target(in: days)
            if next != topDay { withAnimation(Motion.standard) { topDay = next } }
        }
        .onChange(of: topDay) { _, day in
            // A selected day with no events lands on the next one that has some; that's not a scroll.
            guard followsScroll, let day, day != target(in: days) else { return }
            firstDay = day
        }
    }

    private var sections: [AgendaDay] {
        let all = model.shownDays
        guard var first = all.first, let last = all.last else { return [] }
        // A list that only follows the selection (the Mac sidebar) keeps its start while the year view reads in
        // earlier months; days inserted above it made it jump to the year's first weeks.
        if !followsScroll { first = model.shown.listStart(selected: firstDay) }
        return Agenda.days(events: model.visibleEvents, from: first, through: last, including: .now)
    }

    /// The first listed day on or after the selected one.
    private func target(in days: [AgendaDay]) -> Date? {
        let selected = Calendar.current.startOfDay(for: firstDay)
        return (days.first { $0.day >= selected } ?? days.last)?.day
    }
}

private struct AgendaDaySection: View {
    let model: AppModel
    let section: AgendaDay
    let onSelectEvent: (CalEvent) -> Void

    private var isToday: Bool { Calendar.current.isDateInToday(section.day) }

    var body: some View {
        let allDay = section.events.filter(\.isAllDay)
        let timed = section.events.filter { !$0.isAllDay }
        VStack(alignment: .leading, spacing: Space.s) {
            heading
            if section.events.isEmpty {
                Text("No events").textRole(.footnote).foregroundStyle(ThemeColor.dim).padding(.top, Space.xxs)
            }
            ForEach(allDay) { event in
                Button { onSelectEvent(event) } label: {
                    Text(event.title)
                        .textRole(.columnHeader)
                        .foregroundStyle(ThemeColor.text)
                        .lineLimit(1)
                        .padding(.horizontal, Space.s)
                        .padding(.vertical, Space.xs)
                        .background(model.color(for: event).opacity(0.4), in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            ForEach(timed) { event in row(event) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.l)
        .padding(.bottom, Space.m)
    }

    private var heading: some View {
        // "Sat, Dec 5", and "Today · Sat, Dec 5" in gold for today.
        let date = section.day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        return HStack(spacing: Space.s) {
            // In the narrow Mac sidebar the forecast chip leaves no room for "Today ·"; the gold still says today.
            ViewThatFits(in: .horizontal) {
                Text(isToday ? "Today · \(date)" : date)
                Text(date)
            }
            .textRole(.headline)
            .foregroundStyle(isToday ? ThemeColor.accent : ThemeColor.text)
            .lineLimit(1)
            Spacer(minLength: 4)
            if let forecast = model.forecast(on: section.day) {
                Chip("\(Int(forecast.high.rounded()))°/\(Int(forecast.low.rounded()))°", systemImage: forecast.colorSymbol).multicolorSymbol()
            }
            Image(systemName: MoonPhase.on(section.day).symbol)
                .font(.caption2)
                .foregroundStyle(ThemeColor.dim)
                .help(Tooltip.moon(section.day))
            if let card = model.tarot(on: section.day), let image = Image(fileURL: TarotDeck.imageURL(card.id)) {
                image.resizable().aspectRatio(contentMode: .fill)
                    .frame(width: 11, height: 18)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.xxs, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.xxs, style: .continuous).stroke(ThemeColor.accent.opacity(0.6), lineWidth: 0.5))
                    .help(Tooltip.card(card))
            }
        }
        .padding(.top, Space.l)
        .accessibilityElement(children: .combine)
    }

    /// A card with the event's color as its leading edge.
    private func row(_ event: CalEvent) -> some View {
        let link = event.conference
        return HStack(alignment: .center, spacing: Space.s) {
            rowButton(event, link: link)
            // Only today's calls that haven't ended, so the list isn't a column of buttons.
            if let link, isToday, event.end > .now {
                JoinButton(link: link, style: .pill)
            }
        }
        .cardSurface(.compact, edge: model.color(for: event))
    }

    private func rowButton(_ event: CalEvent, link: ConferenceLink?) -> some View {
        Button { onSelectEvent(event) } label: {
            HStack(alignment: .top, spacing: Space.m) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text("\(event.start.formatted(date: .omitted, time: .shortened)) – \(event.end.formatted(date: .omitted, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(ThemeColor.dim)
                    Text(event.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColor.text)
                        .lineLimit(2)
                    if let place = place(event, link: link) {
                        Text(place).font(.caption2).foregroundStyle(ThemeColor.dim).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .opacity(event.end < .now ? 0.5 : 1)
        }
        .buttonStyle(.plain)
    }

    /// The location, or the service's name in place of a bare meeting URL.
    private func place(_ event: CalEvent, link: ConferenceLink?) -> String? {
        guard let location = event.location, !location.isEmpty else { return link?.service.name }
        if let link, link.isWholeLocation(location) { return link.service.name }
        return location
    }
}
