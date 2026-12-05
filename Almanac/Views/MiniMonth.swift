import AlmanacKit
import SharedUI
import SwiftUI

/// A six-week month grid with a dot under each day that has events.
struct MiniMonth: View {
    let model: AppModel
    /// Any date in the month to show.
    let month: Date
    let selected: Date
    /// Days from `selected` shaded as a band: 1 picks out one day, 7 a week, 0 nothing.
    let highlightDays: Int
    let onSelect: (Date) -> Void

    private static let rowCount = 6
    private static let maxDots = 3

    var body: some View {
        let weeks = gridWeeks
        let last = Calendar.current.date(byAdding: .day, value: Self.rowCount * 7 - 1, to: weeks[0]) ?? weeks[0]
        let eventsByDay = Dictionary(uniqueKeysWithValues:
            Agenda.days(events: model.visibleEvents, from: weeks[0], through: last).map { ($0.day, $0.events) })
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Array(Calendar.current.veryShortWeekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                    Text(symbol)
                        .textRole(.label)
                        .foregroundStyle(ThemeColor.dim)
                        .padding(.vertical, Space.xs)
                        .frame(maxWidth: .infinity)
                        .background(Weekend.fill.opacity(Weekend.contains(weekdayIndex: index) ? 1 : 0))
                }
            }
            ForEach(weeks, id: \.self) { week in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { offset in
                        let day = Calendar.current.date(byAdding: .day, value: offset, to: week) ?? week
                        cell(day, events: eventsByDay[day] ?? [])
                    }
                }
            }
        }
    }

    private var gridWeeks: [Date] {
        let first = MonthView.top(forMonthOf: month)
        return (0..<Self.rowCount).compactMap { Calendar.current.date(byAdding: .day, value: $0 * 7, to: first) }
    }

    private func isHighlighted(_ day: Date) -> Bool {
        guard highlightDays > 0 else { return false }
        let start = Calendar.current.startOfDay(for: selected)
        let end = Calendar.current.date(byAdding: .day, value: highlightDays, to: start) ?? start
        return day >= start && day < end
    }

    private func cell(_ day: Date, events: [CalEvent]) -> some View {
        let isToday = Calendar.current.isDateInToday(day)
        let isPicked = highlightDays == 1 && isHighlighted(day)
        let inMonth = Calendar.current.isDate(day, equalTo: month, toGranularity: .month)
        let isWeekend = Weekend.contains(day)
        let isInBand = highlightDays > 1 && isHighlighted(day)
        return Button { onSelect(day) } label: {
            VStack(spacing: Space.xxs) {
                Text(day.formatted(.dateTime.day()))
                    .font(.caption.weight(isToday || isPicked ? .semibold : .regular))
                    .foregroundStyle(isPicked ? ThemeColor.onAccent : isToday ? ThemeColor.accent : isWeekend ? ThemeColor.dim : ThemeColor.text)
                    .frame(width: 24, height: 24)
                    .background(ThemeColor.accent.opacity(isPicked ? 1 : 0), in: Circle())
                HStack(spacing: Space.xxs) {
                    ForEach(Array(events.prefix(Self.maxDots).enumerated()), id: \.offset) { _, event in
                        Circle().fill(model.color(for: event)).frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .padding(.vertical, Space.xxs)
            .frame(maxWidth: .infinity)
            .opacity(inMonth ? 1 : 0.4)
            .background(Weekend.fill.opacity(isWeekend && !isInBand ? 1 : 0))
            .background(ThemeColor.line.opacity(isInBand ? 0.8 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
    }
}
