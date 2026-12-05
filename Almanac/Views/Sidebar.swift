#if os(macOS)
import AlmanacKit
import SharedUI
import SwiftUI

/// Fantastical-style left column: a mini month on top, the upcoming events below.
struct Sidebar: View {
    let model: AppModel
    @Binding var firstDay: Date
    /// The month the main view is showing (for Month, the one in the middle of the screen, not the top row's).
    let focus: Date
    let highlightDays: Int
    @Binding var showingAdd: Bool
    @Binding var showingSettings: Bool
    /// The month and year at the top: opens the year view.
    let onTitle: () -> Void
    let onSelectDay: (Date) -> Void
    let onSelectEvent: (CalEvent) -> Void

    static let width: CGFloat = 280

    @State private var displayMonth = Date.now

    var body: some View {
        VStack(spacing: 0) {
            header
            MiniMonth(model: model, month: displayMonth, selected: firstDay, highlightDays: highlightDays, onSelect: onSelectDay)
                .padding(.horizontal, Space.s)
                .padding(.bottom, Space.s)
            ThemeColor.line.view.frame(height: 0.5)
            AgendaList(model: model, firstDay: $firstDay, followsScroll: false, onSelectEvent: onSelectEvent)
            ThemeColor.line.view.frame(height: 0.5)
            footer
        }
        .frame(width: Self.width)
        // The bar ground, so the agenda's event cards stand off it.
        .background(ThemeColor.bar)
        .onChange(of: focus) { _, day in
            if !Calendar.current.isDate(day, equalTo: displayMonth, toGranularity: .month) { displayMonth = day }
        }
        .onAppear { displayMonth = focus }
    }

    private var header: some View {
        HStack(spacing: Space.s) {
            Button(action: onTitle) {
                (Text(displayMonth.formatted(.dateTime.month(.wide))).foregroundStyle(ThemeColor.text)
                 + Text(" " + displayMonth.formatted(.dateTime.year())).foregroundStyle(ThemeColor.accent))
                    .font(.baskerville(22, bold: true, relativeTo: .title2))
                    .lineLimit(1)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(displayMonth.formatted(.dateTime.month(.wide).year()))
            .accessibilityHint("Shows the year")
            .help("Show the year (⌘4)")
            Spacer(minLength: 4)
            Button { stepMonth(-1) } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("Previous month")
            Button { stepMonth(1) } label: { Image(systemName: "chevron.right") }
                .accessibilityLabel("Next month")
            Button { showingAdd = true } label: { Image(systemName: "plus").font(.subheadline.weight(.semibold)) }
                .accessibilityLabel("New event")
                .popover(isPresented: $showingAdd, arrowEdge: .bottom) { AddEventSheet(model: model) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(ThemeColor.accent)
        .padding(.horizontal, Space.l)
        .padding(.top, Space.m)
        .padding(.bottom, Space.s)
    }

    private var footer: some View {
        HStack {
            if let error = model.cache.lastError {
                Text(error).font(.caption2).foregroundStyle(ThemeColor.dim).lineLimit(1)
            }
            Spacer()
            Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                .buttonStyle(.plain)
                .foregroundStyle(ThemeColor.accent)
                .accessibilityLabel("Settings")
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.s)
    }

    private func stepMonth(_ direction: Int) {
        displayMonth = Calendar.current.date(byAdding: .month, value: direction, to: displayMonth) ?? displayMonth
    }
}
#endif
