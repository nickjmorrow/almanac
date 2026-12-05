import AlmanacKit
import SharedUI
import SwiftUI

/// Weeks that scroll continuously up and down, snapping to whole weeks; tapping a day opens it.
struct MonthView: View {
    let model: AppModel
    /// Sunday of the top visible week.
    @Binding var firstDay: Date
    let onOpenDay: (Date) -> Void

    private static let visibleWeeks = 5

    init(model: AppModel, firstDay: Binding<Date>, onOpenDay: @escaping (Date) -> Void) {
        self.model = model
        _firstDay = firstDay
        self.onOpenDay = onOpenDay
        _weeks = State(initialValue: Self.shownWeeks(model.shownDays))
    }

    @State private var weeks: [Date]
    /// The top week, kept by the scroll view itself.
    @State private var topWeek: Date?

    var body: some View {
        let focusMonth = Self.focusDate(top: firstDay)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Array(Calendar.current.veryShortWeekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                    Text(symbol)
                        .textRole(.label)
                        .foregroundStyle(ThemeColor.dim)
                        .padding(.vertical, Space.s)
                        .frame(maxWidth: .infinity)
                        .background(Weekend.fill.opacity(Weekend.contains(weekdayIndex: index) ? 1 : 0))
                }
            }
            GeometryReader { geometry in
                let height = max(geometry.size.height / CGFloat(Self.visibleWeeks), 1)
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0) {
                            ForEach(weeks, id: \.self) { week in
                                WeekRow(model: model, weekStart: week, focusMonth: focusMonth, height: height, onOpenDay: onOpenDay)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollIndicators(.hidden)
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $topWeek, anchor: .top)
                    #if os(macOS)
                    // On the Mac the scroll view can ignore the position it is given while it first lays out (opening
                    // March from the year view left the grid on the first week), so scroll there once that is done.
                    .task {
                        await Task.yield()
                        if let target = shownWeek(firstDay) { proxy.scrollTo(target, anchor: .top) }
                    }
                    #endif
                }
            }
        }
        .onAppear { topWeek = shownWeek(firstDay) }
        .onChange(of: model.shown) { _, _ in weeks = Self.shownWeeks(model.shownDays) }
        .onChange(of: topWeek) { _, week in
            if let week, week != firstDay { firstDay = week }
        }
        .onChange(of: firstDay) { _, day in
            let target = shownWeek(day)
            if target != topWeek {
                withAnimation(Motion.standard) { topWeek = target }
            }
        }
    }

    /// The month the screen is mostly showing: the middle row's Wednesday.
    static func focusDate(top: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: 7 * (visibleWeeks / 2) + 3, to: top) ?? top
    }

    /// The top row that puts a month in focus: the week holding its first day.
    static func top(forMonthOf day: Date) -> Date {
        let calendar = Calendar.current
        let first = calendar.dateInterval(of: .month, for: day)?.start ?? day
        return weekStart(of: first)
    }

    static func weekStart(of day: Date) -> Date {
        var calendar = Calendar.current
        calendar.firstWeekday = 1
        return calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? day
    }

    static func shownWeeks(_ days: [Date]) -> [Date] {
        guard let first = days.first, let last = days.last else { return [] }
        var weeks: [Date] = []
        var week = weekStart(of: first)
        while week <= last {
            weeks.append(week)
            week = Calendar.current.date(byAdding: .day, value: 7, to: week) ?? last + 1
        }
        return weeks
    }

    /// The matching week in the scrolled list, so ids compare equal.
    private func shownWeek(_ day: Date) -> Date? {
        guard let first = weeks.first else { return nil }
        let days = Calendar.current.dateComponents([.day], from: first, to: Self.weekStart(of: day)).day ?? 0
        return weeks[min(max(days / 7, 0), weeks.count - 1)]
    }
}

private struct WeekRow: View {
    let model: AppModel
    let weekStart: Date
    let focusMonth: Date
    let height: CGFloat
    let onOpenDay: (Date) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { offset in
                let day = Calendar.current.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                Button { onOpenDay(day) } label: {
                    MonthCell(model: model, day: day, height: height,
                              isInFocus: Calendar.current.isDate(day, equalTo: focusMonth, toGranularity: .month))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(height: height)
        .overlay(alignment: .top) { ThemeColor.line.view.frame(height: 0.5) }
    }
}

private struct MonthCell: View {
    let model: AppModel
    let day: Date
    let height: CGFloat
    let isInFocus: Bool

    private static let dateRowHeight: CGFloat = 26
    private static let lineHeight: CGFloat = 15
    private static let outOfMonthOpacity = 0.4

    private var isToday: Bool { Calendar.current.isDateInToday(day) }
    private var isWeekend: Bool { Weekend.contains(day) }

    var body: some View {
        let events = model.events(on: day)
        let capacity = max(Int((height - Self.dateRowHeight) / Self.lineHeight), 0)
        let shown = events.count > capacity ? max(capacity - 1, 0) : events.count
        VStack(alignment: .leading, spacing: Space.xxs) {
            dateRow
            ForEach(events.prefix(shown)) { event in
                line(event)
            }
            if shown < events.count {
                Text("+\(events.count - shown)")
                    .font(.caption2).foregroundStyle(ThemeColor.dim)
                    .padding(.leading, Space.xs)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.xxs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .opacity(isInFocus ? 1 : Self.outOfMonthOpacity)
        .background(Weekend.fill.opacity(isWeekend ? 1 : 0))
        .overlay(alignment: .leading) { ThemeColor.line.view.frame(width: 0.5) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenSummary(events))
    }

    #if os(macOS)
    /// Forecast on the left, date on the right, as in Fantastical.
    private var dateRow: some View {
        HStack(spacing: Space.xs) {
            if let forecast = model.forecast(on: day) {
                Image(systemName: forecast.colorSymbol).symbolRenderingMode(.multicolor).font(.caption2)
                Text("\(Int(forecast.high.rounded()))°/\(Int(forecast.low.rounded()))°")
                    .font(.caption2).foregroundStyle(ThemeColor.dim)
            }
            Spacer(minLength: 0)
            dateNumber
        }
    }
    #else
    private var dateRow: some View { dateNumber }
    #endif

    private var dateNumber: some View {
        Text(day.formatted(.dateTime.day()))
            .titleFace(size: 13, relativeTo: .footnote, bold: isToday)
            .foregroundStyle(isToday ? AnyShapeStyle(TodayInk()) : AnyShapeStyle(isWeekend ? ThemeColor.dim : ThemeColor.text))
            .frame(width: 22, height: 22)
            .background(ThemeExtra.accentFill.opacity(isToday ? 1 : 0), in: Circle())
    }

    private func line(_ event: CalEvent) -> some View {
        let color = model.color(for: event)
        return HStack(spacing: Space.xs) {
            if !event.isAllDay { color.frame(width: 2, height: 10) }
            Text(event.title)
                .font(.caption2.weight(event.isAllDay ? .semibold : .regular))
                .foregroundStyle(ThemeColor.text)
                .lineLimit(1)
            #if os(macOS)
            if !event.isAllDay {
                Spacer(minLength: 2)
                Text(event.start.compactTime).font(.caption2).foregroundStyle(ThemeColor.dim).lineLimit(1)
            }
            #endif
        }
        .padding(.horizontal, event.isAllDay ? Space.xs : Space.xxs)
        .frame(maxWidth: .infinity, minHeight: Self.lineHeight - 2, alignment: .leading)
        .background(event.isAllDay ? color.opacity(0.35) : .clear, in: RoundedRectangle(cornerRadius: Radius.xs, style: .continuous))
    }

    private func spokenSummary(_ events: [CalEvent]) -> String {
        let date = day.formatted(.dateTime.weekday(.wide).month(.wide).day())
        let count = events.isEmpty ? "no events" : events.count == 1 ? "1 event" : "\(events.count) events"
        return "\(isToday ? "Today, " : "")\(date), \(count)"
    }
}
