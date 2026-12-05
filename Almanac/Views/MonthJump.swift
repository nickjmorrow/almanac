#if os(iOS)
import AlmanacKit
import SharedUI
import SwiftUI

/// A year of months to jump to, opened from the title.
struct MonthJump: View {
    /// Any date in the month on screen.
    let shown: Date
    /// The days the views scroll through; months outside them can't be picked.
    let range: ClosedRange<Date>
    let onPick: (Date) -> Void

    private static let columns = Array(repeating: GridItem(.flexible(), spacing: Space.s), count: 4)
    private static let sheetHeight: CGFloat = 280

    @State private var year: Int
    @Environment(\.dismiss) private var dismiss

    init(shown: Date, range: ClosedRange<Date>, onPick: @escaping (Date) -> Void) {
        self.shown = shown
        self.range = range
        self.onPick = onPick
        _year = State(initialValue: Calendar.current.component(.year, from: shown))
    }

    var body: some View {
        VStack(spacing: Space.l) {
            HStack {
                yearButton(-1, symbol: "chevron.left", label: "Previous year")
                Spacer()
                Text(String(year)).font(.baskerville(24, bold: true, relativeTo: .title2)).foregroundStyle(ThemeColor.accent)
                Spacer()
                yearButton(1, symbol: "chevron.right", label: "Next year")
            }
            LazyVGrid(columns: Self.columns, spacing: Space.s) {
                ForEach(1...12, id: \.self) { month in
                    if let start = Calendar.current.date(from: DateComponents(year: year, month: month, day: 1)) {
                        monthButton(start)
                    }
                }
            }
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .buttonStyle(.plain)
        .presentationDetents([.height(Self.sheetHeight)])
        .sharedTheme(.almanac)
    }

    private func yearButton(_ direction: Int, symbol: String, label: String) -> some View {
        let canGo = (1...12).contains { isInRange(year: year + direction, month: $0) }
        return Button { year += direction } label: {
            Image(systemName: symbol).frame(width: Target.minimum, height: Target.minimum).contentShape(Rectangle())
        }
        .foregroundStyle(ThemeColor.accent)
        .opacity(canGo ? 1 : 0.3)
        .disabled(!canGo)
        .accessibilityLabel(label)
    }

    private func monthButton(_ start: Date) -> some View {
        let calendar = Calendar.current
        let isShown = calendar.isDate(start, equalTo: shown, toGranularity: .month)
        let isNow = calendar.isDate(start, equalTo: .now, toGranularity: .month)
        let canPick = isInRange(year: year, month: calendar.component(.month, from: start))
        return Button {
            onPick(start)
            dismiss()
        } label: {
            Text(start.formatted(.dateTime.month(.abbreviated)))
                .font(.subheadline.weight(isShown || isNow ? .semibold : .regular))
                .foregroundStyle(isShown ? ThemeColor.onAccent : isNow ? ThemeColor.accent : ThemeColor.text)
                .frame(maxWidth: .infinity, minHeight: Target.minimum)
                .background(isShown ? ThemeColor.accent : ThemeColor.card, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        }
        .opacity(canPick ? 1 : 0.3)
        .disabled(!canPick)
        .accessibilityLabel(start.formatted(.dateTime.month(.wide).year()))
    }

    private func isInRange(year: Int, month: Int) -> Bool {
        let calendar = Calendar.current
        guard let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let end = calendar.date(byAdding: .month, value: 1, to: start) else { return false }
        return start <= range.upperBound && end > range.lowerBound
    }
}
#endif
