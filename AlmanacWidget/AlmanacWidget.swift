import AlmanacKit
import SharedUI
import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    let content: WidgetContent
    let cardID: String?
}

struct TodayProvider: TimelineProvider {
    func placeholder(in _: Context) -> TodayEntry { entry(at: .now) }

    func getSnapshot(in _: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(entry(at: .now))
    }

    func getTimeline(in _: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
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
        let image = entry.cardID.flatMap(cardImage)
        // No eyebrow: the card and the day's heading are headings of their own, and the content has the whole plate.
        WidgetFrame(element: Plate.element, size: .medium) {
            HStack(spacing: 0) {
                if let image {
                    image.resizable().widgetAccentedRenderingMode(.accentedDesaturated).scaledToFill()
                        .frame(width: 69, height: 123)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                            .stroke(PlateInk.brass.opacity(0.55), lineWidth: 0.6))
                    PlateDivider()
                        .padding(.vertical, 12)
                        .padding(.horizontal, 8)
                }
                VStack(alignment: .leading, spacing: 0) {
                    header(content, showCardName: image == nil)
                    SectionLabel(text: content.heading).padding(.top, PlateMetrics.labelGap)
                    EventTimeline(lines: content.timelineLines(maxEvents: 3), firstDayCount: content.firstDayCount)
                        .padding(.top, PlateMetrics.timelineGap)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .widgetURL(URL(string: "almanac://today"))
        .themeOnly(.almanac)
    }

    /// The day in the frame's eyebrow, then the weather, the moon and (with no card shown) the card's name.
    private func header(_ content: WidgetContent, showCardName: Bool) -> some View {
        HStack(spacing: 4) {
            WidgetEyebrow(content.dayLabel).fixedSize()
            HStack(spacing: 4) {
                if let symbol = content.weatherSymbol, let temps = content.temperatures {
                    Text("·")
                    Image(systemName: symbol)
                    Text(temps).monospacedDigit()
                }
                Text("·")
                Image(systemName: content.moonSymbol)
                if showCardName, let card = content.cardName {
                    Text("·")
                    Text(card).textCase(.uppercase).tracking(1.8)
                }
            }
            .font(.drawing(size: 8.5))
            .foregroundStyle(PlateInk.brass)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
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

/// Small: just what's coming up, hung off a brass timeline, under the day in the frame's eyebrow.
struct NextWidgetView: View {
    let entry: TodayEntry

    var body: some View {
        let content = entry.content
        WidgetFrame(content.dayLabel, element: Plate.element, size: .small) {
            VStack(alignment: .leading, spacing: 0) {
                SectionLabel(text: content.heading)
                EventTimeline(lines: content.timelineLines(maxEvents: 3), firstDayCount: content.firstDayCount)
                    .padding(.top, PlateMetrics.timelineGap)
            }
        }
        .widgetURL(URL(string: "almanac://today"))
        .themeOnly(.almanac)
    }
}

/// Gaps inside the content, under the frame's eyebrow (the frame sets the insets).
enum PlateMetrics {
    static let labelGap: CGFloat = 2
    static let timelineGap: CGFloat = 6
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
    init() { SharedTheme.appDefault = .almanac }

    var body: some Widget {
        NextWidget()
        TodayWidget()
    }
}
