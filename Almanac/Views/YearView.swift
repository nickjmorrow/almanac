import AlmanacKit
import SharedUI
import SwiftUI

/// Twelve small months with a mark under each day that has events; picking a month opens it.
struct YearView: View {
    let model: AppModel
    /// Any date in the year to show.
    let year: Date
    /// The Mac has no title bar naming the year, so the view names it itself.
    var showsYear = false
    /// The days the other views scroll through; months outside them can't be opened.
    let range: ClosedRange<Date>
    let onOpenMonth: (Date) -> Void

    /// Wide enough for four months in a row; narrower screens get three.
    private static let wideWidth: CGFloat = 560
    /// Keeps the last row clear of the iPhone's floating add button.
    private static let addButtonClearance: CGFloat = 72
    private static let outOfRangeOpacity = 0.35

    var body: some View {
        let months = Self.months(inYearOf: year)
        let busy = busyDays(months)
        GeometryReader { geometry in
            let count = geometry.size.width >= Self.wideWidth ? 4 : 3
            let columns = Array(repeating: GridItem(.flexible(), spacing: Space.l, alignment: .top), count: count)
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    if showsYear {
                        Text(year.formatted(.dateTime.year()))
                            .titleFace(size: 28, relativeTo: .title, bold: true)
                            .foregroundStyle(ThemeColor.accent)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if months.contains(where: { !isInRange($0) }) {
                        Label(rangeNote, systemImage: "info.circle")
                            .textRole(.footnote)
                            .foregroundStyle(ThemeColor.dim)
                    }
                    LazyVGrid(columns: columns, spacing: Space.xl) {
                        ForEach(months, id: \.self) { month in
                            let canOpen = isInRange(month)
                            Button { onOpenMonth(month) } label: { YearMonth(month: month, busy: busy) }
                                .buttonStyle(.pressable)
                                .opacity(canOpen ? 1 : Self.outOfRangeOpacity)
                                .disabled(!canOpen)
                        }
                    }
                }
                .padding(Space.l)
                #if os(iOS)
                .padding(.bottom, Self.addButtonClearance)
                #endif
            }
        }
    }

    static func months(inYearOf date: Date) -> [Date] {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: date)
        return (1...12).compactMap { calendar.date(from: DateComponents(year: year, month: $0, day: 1)) }
    }

    /// Why some months are dimmed: Almanac only loads a window of days around today.
    private var rangeNote: String {
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day().year()
        return "Almanac loads \(range.lowerBound.formatted(style)) to \(range.upperBound.formatted(style)); "
            + "months outside that are dimmed and can't be opened."
    }

    private func isInRange(_ month: Date) -> Bool {
        guard let end = Calendar.current.date(byAdding: .month, value: 1, to: month) else { return false }
        return month <= range.upperBound && end > range.lowerBound
    }

    private func busyDays(_ months: [Date]) -> Set<Date> {
        guard let first = months.first, let lastMonth = months.last,
              let last = Calendar.current.date(byAdding: DateComponents(month: 1, day: -1), to: lastMonth) else { return [] }
        return Set(Agenda.days(events: model.visibleEvents, from: first, through: last).map(\.day))
    }
}

private struct YearMonth: View {
    /// The first day of the month.
    let month: Date
    let busy: Set<Date>

    private static let rowCount = 6
    private static let rowHeight: CGFloat = 19
    /// Seven of these fit a third of the narrowest iPhone.
    private static let todayDisc: CGFloat = 15
    private static let markSize: CGFloat = 3

    var body: some View {
        let calendar = Calendar.current
        let top = MonthView.top(forMonthOf: month)
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(month.formatted(.dateTime.month(.wide)))
                .titleFace(size: 17, relativeTo: .headline, bold: true)
                .foregroundStyle(calendar.isDate(month, equalTo: .now, toGranularity: .month) ? ThemeColor.accent : ThemeColor.text)
                .lineLimit(1)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(calendar.veryShortWeekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                        Text(symbol)
                            .textRole(.fine)
                            .foregroundStyle(ThemeColor.dim)
                            .frame(maxWidth: .infinity, minHeight: Self.rowHeight)
                            .background(Weekend.fill.opacity(Weekend.contains(weekdayIndex: index) ? 1 : 0))
                    }
                }
                ForEach(0..<Self.rowCount, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { column in
                            cell(calendar.date(byAdding: .day, value: row * 7 + column, to: top) ?? top)
                        }
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenSummary)
        .accessibilityHint("Opens the month")
    }

    private func cell(_ day: Date) -> some View {
        let calendar = Calendar.current
        let inMonth = calendar.isDate(day, equalTo: month, toGranularity: .month)
        let isToday = inMonth && calendar.isDateInToday(day)
        let isWeekend = Weekend.contains(day)
        return Text(day.formatted(.dateTime.day()))
            .textRole(.fine)
            .fontWeight(isToday ? .semibold : .regular)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(isToday ? AnyShapeStyle(TodayInk()) : AnyShapeStyle(isWeekend ? ThemeColor.dim : ThemeColor.text))
            .frame(width: Self.todayDisc, height: Self.todayDisc)
            .background(ThemeExtra.accentFill.opacity(isToday ? 1 : 0), in: Circle())
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight)
            .overlay(alignment: .bottom) {
                Circle().fill(ThemeColor.accent)
                    .frame(width: Self.markSize, height: Self.markSize)
                    .opacity(inMonth && !isToday && busy.contains(day) ? 1 : 0)
            }
            // Days of the neighboring months keep their place, and their weekend fill, but aren't drawn.
            .opacity(inMonth ? 1 : 0)
            .background(Weekend.fill.opacity(isWeekend ? 1 : 0))
    }

    private var spokenSummary: String {
        let count = busy.count { Calendar.current.isDate($0, equalTo: month, toGranularity: .month) }
        let days = count == 0 ? "no events" : count == 1 ? "1 day with events" : "\(count) days with events"
        return "\(month.formatted(.dateTime.month(.wide).year())), \(days)"
    }
}
