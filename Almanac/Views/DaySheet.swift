import AlmanacKit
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
                VStack(alignment: .leading, spacing: 22) {
                    Text(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .font(Theme.serif(28, bold: true))
                        .foregroundStyle(Theme.gold)
                    if let forecast = model.forecast(on: day) { weather(forecast) }
                    moon
                    if let card = model.tarot(on: day) { tarot(card) }
                    events
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.ink)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 560)
        #endif
    }

    private func weather(_ forecast: DayForecast) -> some View {
        HStack(spacing: 14) {
            Image(systemName: forecast.symbol).symbolRenderingMode(.multicolor).font(.system(size: 30))
            VStack(alignment: .leading, spacing: 3) {
                Text("\(Int(forecast.high.rounded()))° / \(Int(forecast.low.rounded()))°")
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.text)
                Text(weatherDetail(forecast)).font(.system(size: 13)).foregroundStyle(Theme.muted)
            }
        }
    }

    private func weatherDetail(_ forecast: DayForecast) -> String {
        var parts = ["\(Int((forecast.precipChance * 100).rounded()))% chance of rain"]
        if let sunrise = forecast.sunrise { parts.append("Sunrise \(sunrise.formatted(date: .omitted, time: .shortened))") }
        if let sunset = forecast.sunset { parts.append("Sunset \(sunset.formatted(date: .omitted, time: .shortened))") }
        return parts.joined(separator: " · ")
    }

    private var moon: some View {
        let phase = MoonPhase.on(day)
        return HStack(spacing: 14) {
            Image(systemName: phase.symbol).font(.system(size: 28)).foregroundStyle(Theme.text)
            VStack(alignment: .leading, spacing: 3) {
                Text(phase.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.text)
                Text("\(Int((phase.illumination * 100).rounded()))% lit").font(.system(size: 13)).foregroundStyle(Theme.muted)
            }
        }
    }

    private func tarot(_ card: TarotCard) -> some View {
        HStack(alignment: .top, spacing: 14) {
            if let image = Image(fileURL: TarotDeck.imageURL(card.id)) {
                image.resizable().aspectRatio(contentMode: .fit).frame(width: 90)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(card.name).font(Theme.serif(20, bold: true)).foregroundStyle(Theme.gold)
                Text(card.keywords).font(.system(size: 12).italic()).foregroundStyle(Theme.muted)
                Text(card.meaning).font(Theme.serif(15)).foregroundStyle(Theme.text)
            }
        }
    }

    private var events: some View {
        let list = model.events(on: day)
        return VStack(alignment: .leading, spacing: 10) {
            if list.isEmpty {
                Text("No events").font(Theme.serif(15)).foregroundStyle(Theme.muted)
            }
            ForEach(list) { event in
                Button { onSelectEvent(event) } label: {
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 1.5).fill(model.color(for: event)).frame(width: 3, height: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                            Text(event.isAllDay ? "All day" : event.start.formatted(date: .omitted, time: .shortened)
                                 + (event.location.map { " · \($0)" } ?? ""))
                                .font(.system(size: 12)).foregroundStyle(Theme.muted)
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
