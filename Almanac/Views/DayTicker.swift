import AlmanacKit
import SharedUI
import SwiftUI

/// The iPhone list's week strip: a page of seven days with a dot per event, pulled down into a month.
struct DayTicker: View {
    let model: AppModel
    @Binding var firstDay: Date
    @Binding var isExpanded: Bool

    private static let pullThreshold: CGFloat = 20

    @State private var weeks: [Date]
    @State private var shownWeek: Date?

    init(model: AppModel, firstDay: Binding<Date>, isExpanded: Binding<Bool>) {
        self.model = model
        _firstDay = firstDay
        _isExpanded = isExpanded
        _weeks = State(initialValue: MonthView.shownWeeks(model.shownDays))
    }

    var body: some View {
        VStack(spacing: 0) {
            if isExpanded {
                MiniMonth(model: model, month: firstDay, selected: firstDay, highlightDays: 1) { firstDay = $0 }
                    .padding(.horizontal, Space.s)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(weeks, id: \.self) { week in
                            WeekTiles(model: model, weekStart: week, selected: firstDay) { firstDay = $0 }
                                .containerRelativeFrame(.horizontal)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $shownWeek, anchor: .leading)
                .frame(height: 62)
            }
            Button { withAnimation(Motion.standard) { isExpanded.toggle() } } label: {
                Capsule().fill(ThemeColor.dim.opacity(0.6)).frame(width: 36, height: 4)
                    .frame(maxWidth: .infinity, minHeight: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isExpanded ? "Show week" : "Show month")
        }
        .simultaneousGesture(DragGesture(minimumDistance: 12).onEnded { value in
            guard abs(value.translation.height) > abs(value.translation.width) else { return }
            if value.translation.height > Self.pullThreshold && !isExpanded {
                withAnimation(Motion.standard) { isExpanded = true }
            } else if value.translation.height < -Self.pullThreshold && isExpanded {
                withAnimation(Motion.standard) { isExpanded = false }
            }
        })
        .onAppear { shownWeek = weekOf(firstDay) }
        .onChange(of: model.shown) { _, _ in weeks = MonthView.shownWeeks(model.shownDays) }
        .onChange(of: firstDay) { _, day in
            let week = weekOf(day)
            if week != shownWeek { withAnimation(Motion.standard) { shownWeek = week } }
        }
        .onChange(of: shownWeek) { _, week in
            // A swipe to another page: land on today if it's there, otherwise the page's first day.
            guard let week, week != weekOf(firstDay) else { return }
            let today = Calendar.current.startOfDay(for: .now)
            let inWeek = today >= week && today < (Calendar.current.date(byAdding: .day, value: 7, to: week) ?? week)
            firstDay = inWeek ? today : week
        }
    }

    /// The matching week in the scrolled list, so ids compare equal.
    private func weekOf(_ day: Date) -> Date? {
        let start = MonthView.weekStart(of: day)
        return weeks.first { $0 == start } ?? weeks.last
    }
}

private struct WeekTiles: View {
    let model: AppModel
    let weekStart: Date
    let selected: Date
    let onSelect: (Date) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { offset in
                let day = Calendar.current.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                DayTile(model: model, day: day, isSelected: Calendar.current.isDate(day, inSameDayAs: selected), onSelect: onSelect)
            }
        }
    }
}

private struct DayTile: View {
    let model: AppModel
    let day: Date
    let isSelected: Bool
    let onSelect: (Date) -> Void

    private static let maxDots = 4

    var body: some View {
        let isToday = Calendar.current.isDateInToday(day)
        let events = model.events(on: day)
        Button { onSelect(day) } label: {
            VStack(spacing: Space.xs) {
                Text(day.formatted(.dateTime.weekday(.narrow)))
                    .textRole(.label)
                    .foregroundStyle(ThemeColor.dim)
                Text(day.formatted(.dateTime.day()))
                    .titleFace(size: 18, relativeTo: .title3, bold: isSelected || isToday)
                    .foregroundStyle(isSelected ? ThemeColor.onAccent : isToday ? ThemeColor.accent : ThemeColor.text)
                    .frame(width: 34, height: 34)
                    .background(ThemeColor.accent.opacity(isSelected ? 1 : 0), in: Circle())
                HStack(spacing: Space.xxs) {
                    ForEach(Array(events.prefix(Self.maxDots).enumerated()), id: \.offset) { _, event in
                        Circle().fill(model.color(for: event)).frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity)
            .background(Weekend.fill.opacity(Weekend.contains(day) ? 1 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
    }
}
