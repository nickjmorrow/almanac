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
        HStack(spacing: 0) {
            if let image {
                image.resizable().aspectRatio(contentMode: .fill)
                    .frame(width: 71, height: 126)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                        .stroke(Plate.brass.opacity(0.55), lineWidth: 0.6))
                    .padding(.leading, 17)
                PlateDivider()
                    .padding(.vertical, 23)
                    .padding(.horizontal, 9)
            }
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow { header(content, showCardName: image == nil) }
                SectionLabel(text: content.heading).padding(.top, PlateMetrics.labelGap)
                EventTimeline(lines: content.timelineLines(maxEvents: 3))
                    .padding(.top, PlateMetrics.timelineGap)
            }
            .padding(.leading, image == nil ? Plate.leading : 4)
            .padding(.trailing, 14)
            .padding(.top, PlateMetrics.top)
            .padding(.bottom, PlateMetrics.bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PlateFrame())
        .containerBackground(Plate.ink, for: .widget)
        .widgetURL(URL(string: "almanac://today"))
        .themeOnly(.almanac)
    }

    @ViewBuilder
    private func header(_ content: WidgetContent, showCardName: Bool) -> some View {
        Text(content.dayLabel)
        if let symbol = content.weatherSymbol, let temps = content.temperatures {
            Text("·")
            Image(systemName: symbol)
            Text(temps).monospacedDigit()
        }
        Text("·")
        Image(systemName: content.moonSymbol)
        if showCardName, let card = content.cardName {
            Text("·")
            Text(card)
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

/// Small: just what's coming up, hung off a brass timeline.
struct NextWidgetView: View {
    let entry: TodayEntry

    var body: some View {
        let content = entry.content
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow { Text(content.dayLabel) }
            SectionLabel(text: content.heading).padding(.top, PlateMetrics.labelGap)
            EventTimeline(lines: content.timelineLines(maxEvents: 3))
                .padding(.top, PlateMetrics.timelineGap)
        }
        .padding(.leading, Plate.leading)
        .padding(.trailing, 12)
        .padding(.top, PlateMetrics.top)
        .padding(.bottom, PlateMetrics.bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(PlateFrame())
        .containerBackground(Plate.ink, for: .widget)
        .widgetURL(URL(string: "almanac://today"))
        .themeOnly(.almanac)
    }
}

/// Vertical rhythm from the mockup (158pt tall): eyebrow baseline 30, label baseline 46, line 56 to 144.
enum PlateMetrics {
    static let top: CGFloat = 22
    static let labelGap: CGFloat = 2
    static let timelineGap: CGFloat = 6
    static let bottom: CGFloat = 14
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
