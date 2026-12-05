import AlmanacKit
import SharedUI
import SwiftUI

/// Everything about one day: forecast, moon, tarot card and its events.
struct DaySheet: View {
    let model: AppModel
    let day: Date
    let onSelectEvent: (CalEvent) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    Text(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .titleFace(size: 28, relativeTo: .title, bold: true)
                        .foregroundStyle(ThemeColor.accent)
                    if let forecast = model.forecast(on: day) { weather(forecast) }
                    moon
                    if let card = model.tarot(on: day) { tarot(card) }
                    events
                }
                .padding(Space.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .screenSurface()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .sharedTheme(.almanac)
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 560)
        #endif
    }

    private func weather(_ forecast: DayForecast) -> some View {
        HStack(spacing: Space.l) {
            Image(systemName: forecast.colorSymbol).symbolRenderingMode(.multicolor).font(.title)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("\(Int(forecast.high.rounded()))° / \(Int(forecast.low.rounded()))°")
                    .textRole(.headline).foregroundStyle(ThemeColor.text)
                Text(weatherDetail(forecast)).textRole(.footnote).foregroundStyle(ThemeColor.dim)
            }
        }
    }

    private func weatherDetail(_ forecast: DayForecast) -> String {
        var parts = ["\(Int((forecast.precipChance * 100).rounded()))% chance of rain"]
        if let sunrise = forecast.sunrise { parts.append("Sunrise \(sunrise.formatted(date: .omitted, time: .shortened))") }
        if let sunset = forecast.sunset { parts.append("Sunset \(sunset.formatted(date: .omitted, time: .shortened))") }
        return DisplayFormat.summary(parts)
    }

    private var moon: some View {
        let phase = MoonPhase.on(day)
        return HStack(spacing: Space.l) {
            Image(systemName: phase.symbol).font(.title).foregroundStyle(ThemeColor.text)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(phase.name).textRole(.headline).foregroundStyle(ThemeColor.text)
                Text("\(Int((phase.illumination * 100).rounded()))% lit").textRole(.footnote).foregroundStyle(ThemeColor.dim)
            }
        }
    }

    private func tarot(_ card: TarotCard) -> some View {
        HStack(alignment: .top, spacing: Space.l) {
            if let image = Image(fileURL: TarotDeck.imageURL(card.id)) {
                image.resizable().aspectRatio(contentMode: .fit).frame(width: 90)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            }
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(card.name).titleFace(size: 20, relativeTo: .title3, bold: true).foregroundStyle(ThemeColor.accent)
                Text(card.keywords).font(.caption.italic()).foregroundStyle(ThemeColor.dim)
                Text(card.meaning).titleFace(size: 15, relativeTo: .subheadline, bold: false).foregroundStyle(ThemeColor.text)
            }
        }
    }

    private var events: some View {
        let list = model.events(on: day)
        return VStack(alignment: .leading, spacing: Space.m) {
            if list.isEmpty {
                Text("No events").titleFace(size: 15, relativeTo: .subheadline, bold: false).foregroundStyle(ThemeColor.dim)
            }
            ForEach(list) { event in
                Button { onSelectEvent(event) } label: {
                    HStack(spacing: Space.m) {
                        Capsule().fill(model.color(for: event)).frame(width: 3, height: 32)
                        VStack(alignment: .leading, spacing: Space.xxs) {
                            Text(event.title).font(.subheadline.weight(.semibold)).foregroundStyle(ThemeColor.text)
                            Text(event.isAllDay ? "All day" : event.start.formatted(date: .omitted, time: .shortened)
                                 + (event.location.map { " · \($0)" } ?? ""))
                                .textRole(.caption).foregroundStyle(ThemeColor.dim)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
