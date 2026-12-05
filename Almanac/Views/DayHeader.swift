import AlmanacKit
import SwiftUI

/// Date, weather, moon and tarot card at the top of a day column.
struct DayHeader: View {
    let model: AppModel
    let day: Date
    /// Landscape iPhone: two short lines so the grid keeps its height.
    var compact = false
    /// Mac columns are wide: date on the left, forecast, moon and card on the right.
    var leading = false

    private static let cardSize = CGSize(width: 13, height: 22)
    private static let compactCardSize = CGSize(width: 9, height: 15)
    private static let dateDisc: CGFloat = 32
    private static let compactDateDisc: CGFloat = 24
    private static let leadingDateDisc: CGFloat = 28
    /// Reserved even when a day has no forecast, so every column's rows line up.
    private static let forecastRowHeight: CGFloat = 14

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        Group {
            if leading {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        weekday
                        Spacer(minLength: 0)
                        moonAndCard(Self.cardSize).frame(height: Self.cardSize.height)
                    }
                    HStack(spacing: 4) {
                        date(disc: Self.leadingDateDisc, size: 18)
                        Spacer(minLength: 0)
                        forecastHigh
                    }
                }
                .padding(.horizontal, 8)
            } else if compact {
                VStack(spacing: 3) {
                    HStack(spacing: 5) { weekday; date(disc: Self.compactDateDisc, size: 16) }
                    HStack(spacing: 5) { forecastRow; moonAndCard(Self.compactCardSize) }
                        .frame(height: Self.forecastRowHeight)
                }
            } else {
                VStack(spacing: 3) {
                    weekday
                    date(disc: Self.dateDisc, size: 20)
                    forecastRow.frame(height: Self.forecastRowHeight)
                    moonAndCard(Self.cardSize).frame(height: Self.cardSize.height)
                }
            }
        }
        .padding(.vertical, compact ? 4 : 6)
        .frame(maxWidth: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenSummary)
        .accessibilityHint("Shows the day's forecast, moon, card and events")
    }

    private var spokenSummary: String {
        var parts = [day.formatted(.dateTime.weekday(.wide).month(.wide).day())]
        if Calendar.current.isDateInToday(day) { parts.insert("Today", at: 0) }
        if let forecast = model.forecast(on: day) {
            parts.append("high \(Int(forecast.high.rounded()))°, low \(Int(forecast.low.rounded()))°")
        }
        parts.append(MoonPhase.on(day).name)
        if let card = model.tarot(on: day) { parts.append(card.name) }
        return parts.joined(separator: ", ")
    }

    private var weekday: some View {
        Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
            .font(.system(size: 10, weight: .semibold))
            .kerning(0.8)
            .foregroundStyle(isToday ? Theme.gold : Theme.muted)
    }

    private func date(disc: CGFloat, size: CGFloat) -> some View {
        Text(day.formatted(.dateTime.day()))
            .font(Theme.serif(size, bold: isToday))
            .foregroundStyle(isToday ? Theme.ink : Theme.text)
            .frame(width: disc, height: disc)
            .background(isToday ? Theme.gold : .clear, in: Circle())
    }

    @ViewBuilder private var forecastRow: some View {
        if let forecast = model.forecast(on: day) {
            // A portrait iPhone's week columns only have room for the high.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 3) {
                    Image(systemName: forecast.symbol).symbolRenderingMode(.multicolor)
                    Text("\(Int(forecast.high.rounded()))°")
                        .foregroundStyle(Theme.text)
                    + Text("/\(Int(forecast.low.rounded()))°")
                        .foregroundStyle(Theme.muted)
                }
                forecastHigh
            }
            .font(.system(size: 10))
            .lineLimit(1)
        } else {
            // Past days and days beyond the forecast still hold the row, so columns line up.
            Color.clear.frame(width: 1)
        }
    }

    /// Mac columns are too narrow for the high and low as well; the day sheet has both.
    @ViewBuilder private var forecastHigh: some View {
        if let forecast = model.forecast(on: day) {
            HStack(spacing: 3) {
                Image(systemName: forecast.symbol).symbolRenderingMode(.multicolor)
                Text("\(Int(forecast.high.rounded()))°").foregroundStyle(Theme.text)
            }
            .font(.system(size: 10))
            .lineLimit(1)
        }
    }

    private func moonAndCard(_ cardSize: CGSize) -> some View {
        HStack(spacing: 5) {
            Image(systemName: MoonPhase.on(day).symbol)
                .font(.system(size: 11))
                .foregroundStyle(Theme.text.opacity(0.85))
                .help(Tooltip.moon(day))
            if let card = model.tarot(on: day), let image = Image(fileURL: TarotDeck.imageURL(card.id)) {
                image.resizable().aspectRatio(contentMode: .fill)
                    .frame(width: cardSize.width, height: cardSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 1.5))
                    .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(Theme.gold.opacity(0.6), lineWidth: 0.5))
                    .help(Tooltip.card(card))
            }
        }
    }
}
