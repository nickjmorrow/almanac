import AlmanacKit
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
            if next != topDay { withAnimation(.easeInOut(duration: 0.25)) { topDay = next } }
        }
        .onChange(of: topDay) { _, day in
            // A selected day with no events lands on the next one that has some; that's not a scroll.
            guard followsScroll, let day, day != target(in: days) else { return }
            firstDay = day
        }
    }

    private var sections: [AgendaDay] {
        let all = AppModel.shownDays()
        guard let first = all.first, let last = all.last else { return [] }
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
        VStack(alignment: .leading, spacing: 4) {
            heading
            if section.events.isEmpty {
                Text("No events").font(.system(size: 13)).foregroundStyle(Theme.muted).padding(.top, 2)
            }
            ForEach(allDay) { event in
                Button { onSelectEvent(event) } label: {
                    Text(event.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(model.color(for: event).opacity(0.4), in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
            }
            ForEach(timed) { event in row(event) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private var heading: some View {
        let weekday = isToday ? "TODAY" : section.day.formatted(.dateTime.weekday(.wide)).uppercased()
        let date = section.day.formatted(Date.FormatStyle().month(.defaultDigits).day())
        return HStack(spacing: 6) {
            Text("\(weekday) \(date)")
                .font(.system(size: 11, weight: .bold))
                .kerning(0.4)
                .foregroundStyle(isToday ? Theme.gold : Theme.text)
            Spacer(minLength: 4)
            if let forecast = model.forecast(on: section.day) {
                HStack(spacing: 3) {
                    Image(systemName: forecast.symbol).symbolRenderingMode(.multicolor)
                    Text("\(Int(forecast.high.rounded()))°/\(Int(forecast.low.rounded()))°")
                }
                .font(.system(size: 10))
                .foregroundStyle(Theme.muted)
            }
            Image(systemName: MoonPhase.on(section.day).symbol)
                .font(.system(size: 10))
                .foregroundStyle(Theme.muted)
                .help(Tooltip.moon(section.day))
            if let card = model.tarot(on: section.day), let image = Image(fileURL: TarotDeck.imageURL(card.id)) {
                image.resizable().aspectRatio(contentMode: .fill)
                    .frame(width: 11, height: 18)
                    .clipShape(RoundedRectangle(cornerRadius: 1.5))
                    .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(Theme.gold.opacity(0.6), lineWidth: 0.5))
                    .help(Tooltip.card(card))
            }
        }
        .padding(.top, 14)
        .padding(.bottom, 2)
        .overlay(alignment: .top) { Theme.line.frame(height: 0.5) }
        .accessibilityElement(children: .combine)
    }

    private func row(_ event: CalEvent) -> some View {
        let link = event.conference
        return HStack(alignment: .center, spacing: 8) {
            rowButton(event, link: link)
            // Only today's calls that haven't ended, so the list isn't a column of buttons.
            if let link, isToday, event.end > .now {
                JoinButton(link: link, style: .pill)
            }
        }
    }

    private func rowButton(_ event: CalEvent, link: ConferenceLink?) -> some View {
        Button { onSelectEvent(event) } label: {
            HStack(alignment: .top, spacing: 10) {
                Circle().fill(model.color(for: event)).frame(width: 9, height: 9).padding(.top, 4)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(event.start.formatted(date: .omitted, time: .shortened)) – \(event.end.formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                    Text(event.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                    if let place = place(event, link: link) {
                        Text(place).font(.system(size: 11)).foregroundStyle(Theme.muted).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 3)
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
