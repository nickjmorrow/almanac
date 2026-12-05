import AlmanacKit
import SharedUI
import SwiftUI

/// Day columns that scroll continuously sideways, snapping to whole days.
struct WeekView: View {
    let model: AppModel
    @Binding var firstDay: Date
    let dayCount: Int
    let onSelectEvent: (CalEvent) -> Void
    let onSelectDay: (Date) -> Void
    let onCreate: (DateInterval) -> Void

    static let hourHeight: CGFloat = 48
    private static let gridSpace = "week-grid"
    #if os(macOS)
    /// Hour labels sit on both edges on the Mac, where the columns are wide enough to read across.
    private static let gutterWidth: CGFloat = 56
    private static let gutterCount: CGFloat = 2
    #else
    private static let gutterWidth: CGFloat = 40
    private static let gutterCount: CGFloat = 1
    #endif

    @State private var days: [Date]
    @State private var scroll = ScrollOffset()
    /// The leftmost day, kept by the scroll view itself.
    @State private var leadingDay: Date?
    #if os(iOS)
    @State private var dragStart = DragStart()
    #endif

    #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    #endif

    init(model: AppModel, firstDay: Binding<Date>, dayCount: Int, onSelectEvent: @escaping (CalEvent) -> Void,
         onSelectDay: @escaping (Date) -> Void, onCreate: @escaping (DateInterval) -> Void) {
        self.model = model
        _firstDay = firstDay
        self.dayCount = dayCount
        self.onSelectEvent = onSelectEvent
        self.onSelectDay = onSelectDay
        self.onCreate = onCreate
        _days = State(initialValue: model.shownDays)
    }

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
                ThemeColor.line.view.frame(height: 1)
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        HStack(alignment: .top, spacing: 0) {
                            HourGutter(width: Self.gutterWidth, showsNow: Self.gutterCount > 1)
                            ScrollView(.horizontal) {
                                LazyHStack(spacing: 0) {
                                    ForEach(Array(days.enumerated()), id: \.element) { index, day in
                                        DayColumn(model: model, day: day, onSelectEvent: onSelectEvent, onCreate: onCreate)
                                            .frame(width: width, height: Self.hourHeight * 24)
                                            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.gridSpace)) }) { frame in
                                                // The column straddling the left edge says where the grid really is.
                                                // The scroll view's own contentOffset drifts from what's drawn after
                                                // long programmatic jumps, which put the header on the wrong days.
                                                scroll.header.report(columnIndex: index, minX: frame.minX,
                                                                     frameWidth: frame.width, columnWidth: width)
                                            }
                                    }
                                }
                                .scrollTargetLayout()
                            }
                            .coordinateSpace(.named(Self.gridSpace))
                            .scrollIndicators(.hidden)
                            #if os(iOS)
                            .scrollTargetBehavior(ColumnPager(columnWidth: width, columnsPerPage: dayCount,
                                                              firstPageColumn: firstPageColumn, columnCount: days.count,
                                                              dragStart: dragStart))
                            .onScrollPhaseChange { _, phase, context in
                                switch phase {
                                case .interacting:
                                    dragStart.x = context.geometry.contentOffset.x
                                    scroll.header.userScrolled()
                                case .idle, .animating: dragStart.x = nil
                                default: break
                                }
                            }
                            #else
                            .scrollTargetBehavior(.viewAligned)
                            .onScrollPhaseChange { _, phase in
                                if phase == .interacting { scroll.header.userScrolled() }
                            }
                            #endif
                            .scrollPosition(id: $leadingDay, anchor: .leading)
                            #if os(macOS)
                            HourGutter(width: Self.gutterWidth, isTrailing: true, showsNow: true)
                            #endif
                        }
                        .frame(height: Self.hourHeight * 24)
                    }
                    .onAppear { scrollToNow(proxy) }
                }
            }
            // A new column width relays the grid out; until the user scrolls, its frames can't be trusted.
            .onChange(of: width) { _, _ in pinHeader() }
        }
        .onAppear {
            alignToWeek()
            leadingDay = shownDay(firstDay)
            pinHeader()
        }
        .onChange(of: dayCount) { _, _ in
            alignToWeek()
            pinHeader()
        }
        .onChange(of: model.shown) { _, _ in
            days = model.shownDays
            pinHeader()
        }
        .onChange(of: leadingDay) { _, day in
            if let day, day != firstDay { firstDay = day }
        }
        .onChange(of: firstDay) { _, day in
            let target = shownDay(day)
            if target != leadingDay {
                scroll.header.move(to: days.firstIndex(of: target) ?? 0)
                withAnimation(Motion.standard) { leadingDay = target }
            }
        }
        #if os(macOS)
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step(1); return .handled }
        #endif
    }

    /// Puts the header on the day the grid was told to show (see `HeaderPosition`).
    private func pinHeader() {
        let day = leadingDay ?? shownDay(firstDay)
        scroll.header.pin(to: days.firstIndex(of: day) ?? 0)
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

    /// Where a swipe's pages begin: the first Sunday for whole weeks, the first day otherwise.
    private var firstPageColumn: Int {
        guard dayCount == 7 else { return 0 }
        return days.firstIndex { Calendar.current.component(.weekday, from: $0) == 1 } ?? 0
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

#if os(iOS)
/// A swipe turns one page (a day, or a whole week) however hard the flick.
private struct ColumnPager: ScrollTargetBehavior {
    let columnWidth: CGFloat
    let columnsPerPage: Int
    let firstPageColumn: Int
    let columnCount: Int
    let dragStart: DragStart

    func updateTarget(_ target: inout ScrollTarget, context _: TargetContext) {
        // Also called for resizes and jumps made in code, which already land where they should.
        guard let start = dragStart.x else { return }
        target.rect.origin.x = ColumnPaging.restingOffset(
            start: start, predicted: target.rect.minX, columnWidth: columnWidth,
            columnsPerPage: columnsPerPage, firstPageColumn: firstPageColumn, columnCount: columnCount)
    }
}

/// Where the grid sat when a finger last went down on it; nil unless a swipe is under way.
/// Only the scroll view touches it, on the main thread.
private final class DragStart: @unchecked Sendable {
    var x: CGFloat?
}
#endif

/// The grid's sideways position in columns (see `HeaderPosition`), kept apart so only the strips that follow it
/// redraw while scrolling.
@MainActor @Observable
final class ScrollOffset {
    var header = HeaderPosition()
    var column: Double { header.column }
}

/// Header-style cells that move with the grid's sideways scroll; only the visible ones are built.
private struct DayStrip<Cell: View>: View {
    let days: [Date]
    let columnWidth: CGFloat
    let visibleCount: Int
    let scroll: ScrollOffset
    @ViewBuilder let cell: (Date) -> Cell

    var body: some View {
        let range = ColumnPaging.visibleRange(position: scroll.column, visibleCount: visibleCount, total: days.count)
        ZStack(alignment: .topLeading) {
            ForEach(range, id: \.self) { index in
                cell(days[index])
                    .frame(width: columnWidth)
                    .offset(x: (CGFloat(index) - scroll.column) * columnWidth)
            }
        }
        .frame(width: columnWidth * CGFloat(visibleCount), alignment: .topLeading)
        .clipped()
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
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(ThemeColor.dim)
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
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColor.accent)
                .frame(width: width - 6, alignment: isTrailing ? .leading : .trailing)
                .background(ThemeColor.background)
                .padding(.leading, isTrailing ? Space.s : 0)
                .offset(y: minutes / 60 * WeekView.hourHeight - 7)
        }
    }
}

private struct DayColumn: View {
    private static let narrowWidth: CGFloat = 72

    let model: AppModel
    let day: Date
    let onSelectEvent: (CalEvent) -> Void
    let onCreate: (DateInterval) -> Void

    /// The range being dragged out, shown until the mouse or finger lets go.
    @State private var draft: DateInterval?

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<24, id: \.self) { _ in
                        ThemeColor.line.view.opacity(0.6).frame(height: 0.5)
                        Spacer(minLength: 0)
                    }
                }
                .frame(height: WeekView.hourHeight * 24)
                .contentShape(Rectangle())
                #if os(macOS)
                .gesture(createGesture)
                #else
                .gesture(HoldDrag(onChange: { draft = slot(from: $0, to: $1) },
                                  onEnd: { start, end in
                                      draft = nil
                                      if let start, let end { onCreate(slot(from: start, to: end)) }
                                  }))
                #endif
                ThemeColor.line.view.frame(width: 0.5).frame(maxHeight: .infinity)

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

                if let draft {
                    DraftBlock(interval: draft)
                        .frame(width: max(width - 2, 0), height: offset(draft.end) - offset(draft.start))
                        .offset(x: 1, y: offset(draft.start))
                        .allowsHitTesting(false)
                }

                if Calendar.current.isDateInToday(day) {
                    TimelineView(.everyMinute) { context in
                        NowLine().offset(y: offset(context.date) - 3)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(ThemeColor.card.opacity(Calendar.current.isDateInToday(day) ? 1 : 0))
        .background(Weekend.fill.opacity(Weekend.contains(day) && !Calendar.current.isDateInToday(day) ? 1 : 0))
    }

    #if os(macOS)
    private var createGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { draft = slot(from: $0.startLocation.y, to: $0.location.y) }
            .onEnded { value in
                draft = nil
                onCreate(slot(from: value.startLocation.y, to: value.location.y))
            }
    }
    #endif

    /// The time range between two heights in the column.
    private func slot(from startY: CGFloat, to endY: CGFloat) -> DateInterval {
        DragSlot.interval(on: day,
                          fromMinute: startY / WeekView.hourHeight * 60,
                          toMinute: endY / WeekView.hourHeight * 60)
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

#if os(iOS)
/// A hold, then a drag, reported as the heights it started and now sits at. UIKit's long press,
/// because a SwiftUI long-press-then-drag on the grid swallows the swipes that scroll it.
private struct HoldDrag: UIGestureRecognizerRepresentable {
    private static let holdSeconds = 0.3

    let onChange: (_ startY: CGFloat, _ currentY: CGFloat) -> Void
    /// Both nil when the hold was cancelled.
    let onEnd: (_ startY: CGFloat?, _ endY: CGFloat?) -> Void

    final class Coordinator {
        var startY: CGFloat?
    }

    func makeCoordinator(converter _: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context _: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = Self.holdSeconds
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let currentY = context.converter.localLocation.y
        let coordinator = context.coordinator
        switch recognizer.state {
        case .began:
            coordinator.startY = currentY
            onChange(currentY, currentY)
        case .changed:
            if let startY = coordinator.startY { onChange(startY, currentY) }
        case .ended:
            onEnd(coordinator.startY, currentY)
            coordinator.startY = nil
        default:
            onEnd(nil, nil)
            coordinator.startY = nil
        }
    }
}
#endif

private struct DraftBlock: View {
    let interval: DateInterval

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ThemeColor.accent.view.frame(width: 3)
            Text(interval.start.formatted(date: .omitted, time: .shortened) + " – " + interval.end.formatted(date: .omitted, time: .shortened))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColor.text)
                .lineLimit(1)
                .padding(.horizontal, Space.xs)
                .padding(.vertical, Space.xxs)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(ThemeColor.accent.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: Radius.xs, style: .continuous))
    }
}

private struct NowLine: View {
    var body: some View {
        HStack(spacing: 0) {
            Circle().fill(ThemeExtra.accentFill).frame(width: 6, height: 6)
            ThemeExtra.accentFill.view.frame(height: 1.5)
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
        let range = ColumnPaging.visibleRange(position: scroll.column, visibleCount: visibleCount, total: days.count)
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
            .padding(.bottom, Space.xs)
        }
    }

    private func cell(_ events: [CalEvent]) -> some View {
        VStack(spacing: Space.xxs) {
            ForEach(events.prefix(Self.maxShown)) { event in
                Button { onSelectEvent(event) } label: {
                    Text(event.title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ThemeColor.text)
                        .lineLimit(1)
                        .padding(.horizontal, Space.xs)
                        .padding(.vertical, Space.xxs)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(model.color(for: event).opacity(0.35), in: RoundedRectangle(cornerRadius: Radius.xs, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            if events.count > Self.maxShown {
                Text("+\(events.count - Self.maxShown)")
                    .font(.caption2).foregroundStyle(ThemeColor.dim)
            }
        }
        .padding(.horizontal, Space.xxs)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}
