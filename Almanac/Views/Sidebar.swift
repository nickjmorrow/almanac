#if os(macOS)
import AlmanacKit
import SwiftUI

/// Fantastical-style left column: a mini month on top, the upcoming events below.
struct Sidebar: View {
    let model: AppModel
    @Binding var firstDay: Date
    let highlightDays: Int
    @Binding var showingAdd: Bool
    @Binding var showingSettings: Bool
    let onSelectDay: (Date) -> Void
    let onSelectEvent: (CalEvent) -> Void

    static let width: CGFloat = 280

    @State private var displayMonth = Date.now

    var body: some View {
        VStack(spacing: 0) {
            header
            MiniMonth(model: model, month: displayMonth, selected: firstDay, highlightDays: highlightDays, onSelect: onSelectDay)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            Theme.line.frame(height: 0.5)
            AgendaList(model: model, firstDay: $firstDay, followsScroll: false, onSelectEvent: onSelectEvent)
            Theme.line.frame(height: 0.5)
            footer
        }
        .frame(width: Self.width)
        .background(Theme.panel)
        .onChange(of: firstDay) { _, day in
            if !Calendar.current.isDate(day, equalTo: displayMonth, toGranularity: .month) { displayMonth = day }
        }
        .onAppear { displayMonth = firstDay }
    }

    private var header: some View {
        HStack(spacing: 6) {
            (Text(displayMonth.formatted(.dateTime.month(.wide))).foregroundStyle(Theme.text)
             + Text(" " + displayMonth.formatted(.dateTime.year())).foregroundStyle(Theme.gold))
                .font(Theme.serif(22, bold: true))
                .lineLimit(1)
            Spacer(minLength: 4)
            Button { stepMonth(-1) } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("Previous month")
            Button { stepMonth(1) } label: { Image(systemName: "chevron.right") }
                .accessibilityLabel("Next month")
            Button { showingAdd = true } label: { Image(systemName: "plus").font(.system(size: 14, weight: .semibold)) }
                .accessibilityLabel("New event")
                .popover(isPresented: $showingAdd, arrowEdge: .bottom) { AddEventSheet(model: model) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.gold)
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var footer: some View {
        HStack {
            if let error = model.cache.lastError {
                Text(error).font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer()
            Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.gold)
                .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func stepMonth(_ direction: Int) {
        displayMonth = Calendar.current.date(byAdding: .month, value: direction, to: displayMonth) ?? displayMonth
    }
}
#endif
