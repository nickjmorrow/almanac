import AlmanacKit
import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    let content: WidgetContent
    let cardID: String?
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { entry(at: .now) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let entry = entry(at: .now)
        completion(Timeline(entries: [entry], policy: .after(entry.content.reloadAt)))
    }

    private func entry(at now: Date) -> TodayEntry {
        let cache = CacheStore.load()
        return TodayEntry(date: now,
                          content: WidgetModel.entry(cache: cache, now: now),
                          cardID: TarotSource.draw(on: now, in: cache.tarotDraws)?.cardID)
    }
}

struct TodayWidgetView: View {
    let entry: TodayEntry

    var body: some View {
        let content = entry.content
        HStack(spacing: 12) {
            if let cardID = entry.cardID, let image = cardImage(cardID) {
                image.resizable().aspectRatio(contentMode: .fill)
                    .frame(width: 76, height: 134)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            VStack(alignment: .leading, spacing: 0) {
                header(content)
                if content.rows.isEmpty {
                    Text("Nothing coming up")
                        .font(Theme.serif(15))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 10)
                } else {
                    FittingStack(spacing: 4) {
                        ForEach(content.lines, id: \.self) { line in
                            switch line {
                            case .day(let label):
                                DayLabel(text: label).layoutValue(key: IsDayLabel.self, value: true)
                            case .event(let row):
                                HStack(spacing: 6) {
                                    RoundedRectangle(cornerRadius: 1).fill(Color(hex: row.colorHex)).frame(width: 3, height: 12)
                                    Text(row.time).font(.system(size: 11)).foregroundStyle(Theme.muted)
                                        .frame(width: 54, alignment: .leading)
                                    Text(row.title).font(.system(size: 12)).foregroundStyle(Theme.text).lineLimit(1)
                                }
                            }
                        }
                    }
                    .clipped()
                    .padding(.top, 8)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 14))
        .containerBackground(Theme.ink, for: .widget)
        .widgetURL(URL(string: "almanac://today"))
    }

    private func header(_ content: WidgetContent) -> some View {
        HStack(spacing: 4) {
            Text(content.dayLabel)
            if let symbol = content.weatherSymbol, let temps = content.temperatures {
                Text("·")
                Image(systemName: symbol)
                Text(temps)
            }
            Text("·")
            Image(systemName: content.moonSymbol)
            if let card = content.cardName {
                Text("·")
                Text(card.uppercased()).lineLimit(1)
            }
        }
        .font(.system(size: 9, weight: .semibold))
        .foregroundStyle(Theme.gold.opacity(0.8))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func cardImage(_ id: String) -> Image? {
        guard let path = TarotDeck.imageURL(id)?.path else { return nil }
        #if os(iOS)
        return UIImage(contentsOfFile: path).map { Image(uiImage: $0) }
        #else
        return NSImage(contentsOfFile: path).map { Image(nsImage: $0) }
        #endif
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AlmanacToday", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("Today's weather, moon, card and what's next.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/// Small: just what's coming up.
struct NextWidgetView: View {
    let entry: TodayEntry

    var body: some View {
        let content = entry.content
        VStack(alignment: .leading, spacing: 0) {
            Text(content.dayLabel)
                .font(.system(size: 9, weight: .semibold))
                .kerning(0.6)
                .foregroundStyle(Theme.gold.opacity(0.8))
                .lineLimit(1)
            if content.rows.isEmpty {
                Text("Nothing coming up")
                    .font(Theme.serif(14))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)
            } else {
                FittingStack(spacing: 5) {
                    ForEach(content.lines, id: \.self) { line in
                        switch line {
                        case .day(let label):
                            DayLabel(text: label).layoutValue(key: IsDayLabel.self, value: true)
                        case .event(let row):
                            HStack(alignment: .top, spacing: 6) {
                                RoundedRectangle(cornerRadius: 1).fill(Color(hex: row.colorHex)).frame(width: 3, height: 24)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(row.time).font(.system(size: 9)).foregroundStyle(Theme.muted)
                                    Text(row.title).font(.system(size: 11)).foregroundStyle(Theme.text).lineLimit(1)
                                }
                            }
                        }
                    }
                }
                .clipped()
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
        .containerBackground(Theme.ink, for: .widget)
        .widgetURL(URL(string: "almanac://today"))
    }
}

private struct DayLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold))
            .kerning(0.6)
            .foregroundStyle(Theme.muted)
            .lineLimit(1)
            .padding(.top, 2)
    }
}

private struct IsDayLabel: LayoutValueKey {
    static let defaultValue = false
}

/// Stacks lines top-down and leaves out whatever doesn't fully fit, so the list fills any widget size.
/// A day label is only shown when the event under it fits too.
private struct FittingStack: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)) }
        var y = bounds.minY
        var isFull = false
        for index in subviews.indices {
            var needed = sizes[index].height
            if subviews[index][IsDayLabel.self], index + 1 < subviews.count {
                needed += spacing + sizes[index + 1].height
            }
            if isFull || y + needed > bounds.maxY {
                isFull = true
                // Out of the way; the widget clips it.
                subviews[index].place(at: CGPoint(x: bounds.minX, y: bounds.maxY + 1_000), proposal: .zero)
                continue
            }
            subviews[index].place(at: CGPoint(x: bounds.minX, y: y),
                                  proposal: ProposedViewSize(width: bounds.width, height: sizes[index].height))
            y += sizes[index].height + spacing
        }
    }
}

struct NextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AlmanacNext", provider: TodayProvider()) { entry in
            NextWidgetView(entry: entry)
        }
        .configurationDisplayName("Next")
        .description("Your next few events.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

@main
struct AlmanacWidgets: WidgetBundle {
    var body: some Widget {
        NextWidget()
        TodayWidget()
    }
}
