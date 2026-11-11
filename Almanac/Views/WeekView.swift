import AlmanacKit
import SwiftUI

/// Day columns that scroll continuously sideways, snapping to whole days.
struct WeekView: View {
    let model: AppModel
    @Binding var firstDay: Date
    let dayCount: Int
    let onSelectEvent: (CalEvent) -> Void
    let onSelectDay: (Date) -> Void

    static let hourHeight: CGFloat = 48
    #if os(macOS)
    /// Hour labels sit on both edges on the Mac, where the columns are wide enough to read across.
    private static let gutterWidth: CGFloat = 56
    private static let gutterCount: CGFloat = 2
    #else
    private static let gutterWidth: CGFloat = 40
    private static let gutterCount: CGFloat = 1
    #endif

    @State private var days = AppModel.shownDays()
    @State private var scroll = ScrollOffset()
    /// The leftmost day, kept by the scroll view itself.
    @State private var leadingDay: Date?

    #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    #endif

    var body: some View {
        GeometryReader { geometry in
            let width = max((geometry.size.width - Self.gutterWidth * Self.gutterCount) / CGFloat(dayCount), 1)
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    Color.clear.frame(width: Self.gutterWidth, height: 1)
                    DayStrip(days: days, columnWidth: width, visibleCount: dayCount, scroll: scroll) { day in
                        Button { onSelectDay(day) } label: {
                            DayHeader(model: model, day: day, compact: isCompactHeight, leading: Self.gutterCount > 1)
                        }
                        .buttonStyle(.plain)
                    }
                    #if os(macOS)
                    Color.clear.frame(width: Self.gutterWidth, height: 1)
                    #endif
                }
                AllDayRow(model: model, days: days, columnWidth: width, visibleCount: dayCount,
                          scroll: scroll, gutterWidth: Self.gutterWidth, onSelectEvent: onSelectEvent)
                Theme.line.frame(height: 1)
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        HStack(alignment: .top, spacing: 0) {
                            HourGutter(width: Self.gutterWidth, showsNow: Self.gutterCount > 1)
                            ScrollView(.horizontal) {
                                LazyHStack(spacing: 0) {
                                    ForEach(days, id: \.self) { day in
                                        DayColumn(model: model, day: day, onSelectEvent: onSelectEvent)
                                            .frame(width: width, height: Self.hourHeight * 24)
                                    }
                                }
                                .scrollTargetLayout()
                            }
                            .scrollIndicators(.hidden)
                            .scrollTargetBehavior(.viewAligned)
                            .scrollPosition(id: $leadingDay, anchor: .leading)
                            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.x }) { _, x in
                                scroll.x = x
                            }
                            #if os(macOS)
                            HourGutter(width: Self.gutterWidth, isTrailing: true, showsNow: true)
                            #endif
                        }
                        .frame(height: Self.hourHeight * 24)
                    }
                    .onAppear { scrollToNow(proxy) }
                }
            }
        }
        .onAppear {
            alignToWeek()
            leadingDay = shownDay(firstDay)
        }
        .onChange(of: dayCount) { _, _ in alignToWeek() }
        .onChange(of: leadingDay) { _, day in
            if let day, day != firstDay { firstDay = day }
        }
        .onChange(of: firstDay) { _, day in
            let target = shownDay(day)
            if target != leadingDay {
                withAnimation(.easeInOut(duration: 0.25)) { leadingDay = target }
            }
        }
        #if os(macOS)
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step(1); return .handled }
        #endif
    }

    private var isCompactHeight: Bool {
        #if os(iOS)
        verticalSizeClass == .compact
        #else
        false
        #endif
    }

    /// Days one chevron moves: a week when seven are shown, otherwise one.
    static func stepDays(forDayCount count: Int) -> Int {
        count == 7 ? 7 : 1
    }

    /// The matching day in the scrolled list, so ids compare equal.
    private func shownDay(_ day: Date) -> Date {
        let target = Calendar.current.startOfDay(for: day)
        let count = Calendar.current.dateComponents([.day], from: days[0], to: target).day ?? 0
        return days[min(max(count, 0), days.count - 1)]
    }

    /// The 7-day view starts on Sunday; fewer days start wherever you are.
    private func alignToWeek() {
        guard dayCount == 7 else { return }
        var calendar = Calendar.current
        calendar.firstWeekday = 1
        if let week = calendar.dateInterval(of: .weekOfYear, for: firstDay) { firstDay = week.start }
    }

    private func step(_ direction: Int) {
        let amount = Self.stepDays(forDayCount: dayCount)
        firstDay = Calendar.current.date(byAdding: .day, value: direction * amount, to: firstDay) ?? firstDay
    }

    private func scrollToNow(_ proxy: ScrollViewProxy) {
        let hour = max(Calendar.current.component(.hour, from: .now) - 1, 0)
        proxy.scrollTo("hour-\(hour)", anchor: .top)
    }
}

/// The grid's sideways offset, kept apart so only the strips that follow it redraw while scrolling.
@MainActor @Observable
final class ScrollOffset {
    var x: CGFloat = 0
}

/// Header-style cells that move with the grid's sideways scroll; only the visible ones are built.
private struct DayStrip<Cell: View>: View {
    let days: [Date]
    let columnWidth: CGFloat
    let visibleCount: Int
    let scroll: ScrollOffset
    @ViewBuilder let cell: (Date) -> Cell

    var body: some View {
        let range = DayStrip.visibleRange(scroll.x, columnWidth: columnWidth, visibleCount: visibleCount, total: days.count)
        ZStack(alignment: .topLeading) {
            ForEach(range, id: \.self) { index in
                cell(days[index])
                    .frame(width: columnWidth)
                    .offset(x: CGFloat(index) * columnWidth - scroll.x)
            }
        }
        .frame(width: columnWidth * CGFloat(visibleCount), alignment: .topLeading)
        .clipped()
    }

    static func visibleRange(_ x: CGFloat, columnWidth: CGFloat, visibleCount: Int, total: Int) -> Range<Int> {
        guard columnWidth > 0, total > 0 else { return 0..<0 }
        let first = min(max(Int(floor(x / columnWidth)), 0), total - 1)
        return first..<min(first + visibleCount + 1, total)
    }
}

private struct HourGutter: View {
    let width: CGFloat
    /// The right-hand copy: labels sit against the column instead of away from it.
    var isTrailing = false
    var showsNow = false

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { hour in
                Text(Self.label(hour))
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.muted)
                    .frame(width: width - 6, height: WeekView.hourHeight, alignment: isTrailing ? .topLeading : .topTrailing)
                    .offset(y: -6)
                    .id("hour-\(hour)")
            }
        }
        .frame(width: width, alignment: isTrailing ? .trailing : .leading)
        .overlay(alignment: .topLeading) {
            if showsNow { NowLabel(width: width, isTrailing: isTrailing) }
        }
    }

    private static func label(_ hour: Int) -> String {
        guard hour > 0 else { return "" }
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return date.formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)))
    }
}

/// The current time, in gold over the hour labels where the now-line meets the gutter.
private struct NowLabel: View {
    let width: CGFloat
    let isTrailing: Bool

    var body: some View {
        TimelineView(.everyMinute) { context in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: context.date)
            let minutes = CGFloat((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
            Text(context.date.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.gold)
                .frame(width: width - 6, alignment: isTrailing ? .leading : .trailing)
                .background(Theme.ink)
                .padding(.leading, isTrailing ? 6 : 0)
                .offset(y: minutes / 60 * WeekView.hourHeight - 7)
        }
    }
}

private struct DayColumn: View {
    private static let narrowWidth: CGFloat = 72

    let model: AppModel
    let day: Date
    let onSelectEvent: (CalEvent) -> Void

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<24, id: \.self) { _ in
                        Theme.line.opacity(0.6).frame(height: 0.5)
                        Spacer(minLength: 0)
                    }
                }
                .frame(height: WeekView.hourHeight * 24)
                Theme.line.frame(width: 0.5).frame(maxHeight: .infinity)

                ForEach(DayLayout.place(model.events(on: day), on: day)) { placed in
                    let columnWidth = width / CGFloat(placed.columns)
                    Button { onSelectEvent(placed.event) } label: {
                        EventBlock(event: placed.event, color: model.color(for: placed.event),
                                   height: height(placed), isNarrow: columnWidth < Self.narrowWidth)
                    }
                    .buttonStyle(.plain)
                    .frame(width: max(columnWidth - 2, 0), height: height(placed))
                    .offset(x: columnWidth * CGFloat(placed.column) + 1, y: offset(placed.start))
                }

                if Calendar.current.isDateInToday(day) {
                    TimelineView(.everyMinute) { context in
                        NowLine().offset(y: offset(context.date) - 3)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(Calendar.current.isDateInToday(day) ? Theme.panel : Color.clear)
    }

    /// Wall-clock position, so days when clocks change still line up with the hour labels.
    private func offset(_ date: Date) -> CGFloat {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day)
        guard date > dayStart else { return 0 }
        guard calendar.isDate(date, inSameDayAs: day) else { return WeekView.hourHeight * 24 }
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        return CGFloat(minutes / 60) * WeekView.hourHeight
    }

    private func height(_ placed: PlacedEvent) -> CGFloat {
        max(offset(placed.end) - offset(placed.start) - 1, 16)
    }
}

private struct NowLine: View {
    var body: some View {
        HStack(spacing: 0) {
            Circle().fill(Theme.gold).frame(width: 6, height: 6)
            Theme.gold.frame(height: 1.5)
        }
    }
}

private struct AllDayRow: View {
    let model: AppModel
    let days: [Date]
    let columnWidth: CGFloat
    let visibleCount: Int
    let scroll: ScrollOffset
    let gutterWidth: CGFloat
    let onSelectEvent: (CalEvent) -> Void

    private static let maxShown = 2

    var body: some View {
        let range = DayStrip<EmptyView>.visibleRange(scroll.x, columnWidth: columnWidth, visibleCount: visibleCount, total: days.count)
        if range.contains(where: { !DayLayout.allDay(model.visibleEvents, on: days[$0]).isEmpty }) {
            HStack(alignment: .top, spacing: 0) {
                Color.clear.frame(width: gutterWidth, height: 1)
                DayStrip(days: days, columnWidth: columnWidth, visibleCount: visibleCount, scroll: scroll) { day in
                    cell(DayLayout.allDay(model.visibleEvents, on: day))
                }
                #if os(macOS)
                Color.clear.frame(width: gutterWidth, height: 1)
                #endif
            }
            .padding(.bottom, 4)
        }
    }

    private func cell(_ events: [CalEvent]) -> some View {
        VStack(spacing: 2) {
            ForEach(events.prefix(Self.maxShown)) { event in
                Button { onSelectEvent(event) } label: {
                    Text(event.title)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(model.color(for: event).opacity(0.35), in: RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
            }
            if events.count > Self.maxShown {
                Text("+\(events.count - Self.maxShown)")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, 1)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}
