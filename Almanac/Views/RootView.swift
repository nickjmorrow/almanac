import AlmanacKit
import SwiftUI

enum CalendarMode: String, CaseIterable, Identifiable {
    case list, day, week, month
    var id: Self { self }

    var label: String { rawValue.capitalized }
}

struct RootView: View {
    @Bindable var model: AppModel
    @AppStorage("calendarMode") private var mode = CalendarMode.week
    /// Leftmost day in Day and Week; the selected day in List; Sunday of the top row in Month.
    @State private var firstDay = Calendar.current.startOfDay(for: .now)
    @State private var showingSettings = false
    @State private var showingAdd = false
    @State private var isTickerExpanded = false
    @State private var showingMonthJump = false
    @State private var selectedEvent: CalEvent?
    @State private var selectedDay: DaySelection?
    @State private var draggedSlot: SlotSelection?
    #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    #endif

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            #if os(macOS)
            HStack(spacing: 0) {
                Sidebar(model: model, firstDay: $firstDay, highlightDays: highlightDays,
                        showingAdd: $showingAdd, showingSettings: $showingSettings,
                        onSelectDay: select, onSelectEvent: { selectedEvent = $0 })
                Theme.line.frame(width: 0.5)
                VStack(spacing: 0) {
                    MacToolbar(model: model, mode: modeBinding, modes: pickerModes, onStep: step, onToday: goToToday)
                    content
                }
            }
            #else
            VStack(spacing: 0) {
                TopBar(model: model, mode: modeBinding, modes: pickerModes, title: title,
                       showingSettings: $showingSettings, onStep: step, onToday: goToToday,
                       onTitle: { showingMonthJump = true })
                content
            }
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    AddButton { showingAdd = true }
                }
            }
            .padding(20)
            #endif
            if let banner = model.banner {
                VStack {
                    Banner(text: banner) { model.banner = nil }
                    Spacer()
                }
                .padding(.top, 52)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .newEvent)) { _ in showingAdd = true }
        #if os(iOS)
        .sheet(isPresented: $showingAdd) { AddEventSheet(model: model) }
        .sheet(isPresented: $showingMonthJump) { MonthJump(shown: title, range: shownRange, onPick: jump) }
        #endif
        .sheet(isPresented: $showingSettings) { SettingsView(model: model) }
        .sheet(item: $draggedSlot) { AddEventSheet(model: model, slot: $0.interval) }
        .sheet(item: $selectedEvent) { EventDetailSheet(model: model, event: $0) }
        .sheet(item: $selectedDay) { DaySheet(model: model, day: $0.date, onSelectEvent: { event in
            selectedDay = nil
            selectedEvent = event
        }) }
    }

    @ViewBuilder private var content: some View {
        if model.hasCalendarAccess || model.isSample {
            switch shownMode {
            case .month:
                MonthView(model: model, firstDay: $firstDay, onOpenDay: open)
                    .onSidewaysSwipe(step)
            case .list:
                VStack(spacing: 0) {
                    DayTicker(model: model, firstDay: $firstDay, isExpanded: $isTickerExpanded)
                    Theme.line.frame(height: 0.5)
                    AgendaList(model: model, firstDay: $firstDay, followsScroll: true,
                               onSelectEvent: { selectedEvent = $0 })
                        .onSidewaysSwipe(stepDay)
                }
            case .day, .week:
                WeekView(model: model, firstDay: $firstDay, dayCount: shownMode == .day ? 1 : 7,
                         onSelectEvent: { selectedEvent = $0 },
                         onSelectDay: { selectedDay = DaySelection(date: $0) },
                         onCreate: { draggedSlot = SlotSelection(interval: $0) })
            }
        } else {
            AccessPrompt(model: model)
        }
    }

    /// A portrait iPhone has List, Day, Week and Month; landscape and the Mac have Day, Week and Month.
    private var isPhonePortrait: Bool {
        #if os(iOS)
        verticalSizeClass != .compact
        #else
        false
        #endif
    }

    private var pickerModes: [CalendarMode] { isPhonePortrait ? [.list, .day, .week, .month] : [.day, .week, .month] }

    /// The stored choice, mapped to what this screen can show: Week stands in for List off a portrait iPhone.
    private var shownMode: CalendarMode {
        mode == .list && !isPhonePortrait ? .week : mode
    }

    private var modeBinding: Binding<CalendarMode> {
        // A closure, not `set: switchTo`: Swift 6.3 crashes generating the thunk for the method reference.
        Binding(get: { shownMode }, set: { switchTo($0) })
    }

    /// The month the title names: for a week, the one most of its days fall in.
    private var title: Date {
        switch shownMode {
        case .month: MonthView.focusDate(top: firstDay)
        case .week: Calendar.current.date(byAdding: .day, value: 3, to: firstDay) ?? firstDay
        case .day, .list: firstDay
        }
    }

    /// How many days the mini month shades as the current view.
    private var highlightDays: Int {
        switch shownMode {
        case .day, .list: 1
        case .week: 7
        case .month: 0
        }
    }

    /// Keeps the same stretch of time in view when switching.
    private func switchTo(_ new: CalendarMode) {
        let old = shownMode
        guard new != old else { return }
        if new == .month {
            firstDay = MonthView.top(forMonthOf: firstDay)
        } else if old == .month {
            let focus = MonthView.focusDate(top: firstDay)
            let today = Calendar.current.startOfDay(for: .now)
            firstDay = Calendar.current.isDate(today, equalTo: focus, toGranularity: .month)
                ? today
                : Calendar.current.dateInterval(of: .month, for: focus)?.start ?? focus
        }
        withAnimation(.easeInOut(duration: 0.2)) { mode = new }
    }

    private func open(_ day: Date) {
        firstDay = day
        withAnimation(.easeInOut(duration: 0.2)) { mode = .day }
    }

    /// A day picked in the mini month, in whatever way the current view wants it.
    private func select(_ day: Date) {
        switch shownMode {
        case .week: firstDay = MonthView.weekStart(of: day)
        case .month: firstDay = MonthView.top(forMonthOf: day)
        case .day, .list: firstDay = Calendar.current.startOfDay(for: day)
        }
    }

    private func step(_ direction: Int) {
        let calendar = Calendar.current
        switch shownMode {
        case .month:
            let focus = MonthView.focusDate(top: firstDay)
            let month = calendar.date(byAdding: .month, value: direction, to: focus) ?? focus
            firstDay = MonthView.top(forMonthOf: month)
        case .list where isTickerExpanded:
            firstDay = calendar.date(byAdding: .month, value: direction, to: firstDay) ?? firstDay
        case .list, .week:
            firstDay = calendar.date(byAdding: .day, value: direction * 7, to: firstDay) ?? firstDay
        case .day:
            firstDay = calendar.date(byAdding: .day, value: direction, to: firstDay) ?? firstDay
        }
    }

    private func stepDay(_ direction: Int) {
        firstDay = Calendar.current.date(byAdding: .day, value: direction, to: firstDay) ?? firstDay
    }

    #if os(iOS)
    private var shownRange: ClosedRange<Date> {
        let days = AppModel.shownDays()
        return (days.first ?? .now)...(days.last ?? .now)
    }

    /// A month picked from the title: today when it's this month, otherwise the month's first day.
    private func jump(toMonth month: Date) {
        let today = Calendar.current.startOfDay(for: .now)
        select(Calendar.current.isDate(today, equalTo: month, toGranularity: .month) ? today : month)
    }
    #endif

    private func goToToday() {
        let today = Calendar.current.startOfDay(for: .now)
        switch shownMode {
        case .month: firstDay = MonthView.top(forMonthOf: today)
        case .week: firstDay = MonthView.weekStart(of: today)
        case .day, .list: firstDay = today
        }
    }
}

struct DaySelection: Identifiable {
    let date: Date
    var id: Date { date }
}

struct SlotSelection: Identifiable {
    let interval: DateInterval
    var id: Date { interval.start }
}

private struct Navigation: View {
    let onStep: (Int) -> Void
    let onToday: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button { onStep(-1) } label: { Image(systemName: "chevron.left").frame(width: 28, height: 28).contentShape(Rectangle()) }
                .accessibilityLabel("Previous")
            Button("Today", action: onToday)
                .font(.system(size: 13, weight: .semibold))
            Button { onStep(1) } label: { Image(systemName: "chevron.right").frame(width: 28, height: 28).contentShape(Rectangle()) }
                .accessibilityLabel("Next")
        }
        // Never squeezed: a long month name shortens instead of wrapping "Today".
        .fixedSize()
        .contentShape(Rectangle())
    }
}

private struct ModePicker: View {
    @Binding var mode: CalendarMode
    let modes: [CalendarMode]

    var body: some View {
        Picker("View", selection: $mode) {
            ForEach(modes) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

@MainActor private func statusText(_ model: AppModel) -> String? {
    guard let error = model.cache.lastError else { return nil }
    guard let last = model.cache.lastSync else { return error }
    return "\(error) · Updated \(last.formatted(date: .omitted, time: .shortened))"
}

#if os(macOS)
/// Back, Today and forward on the left, the view picker in the middle.
private struct MacToolbar: View {
    let model: AppModel
    @Binding var mode: CalendarMode
    let modes: [CalendarMode]
    let onStep: (Int) -> Void
    let onToday: () -> Void

    var body: some View {
        ZStack {
            HStack(spacing: 10) {
                Navigation(onStep: onStep, onToday: onToday)
                Spacer()
                if let status = statusText(model) {
                    Text(status).font(.system(size: 11)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                RefreshButton(model: model)
            }
            ModePicker(mode: $mode, modes: modes).frame(width: 240)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.gold)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
#else
private struct TopBar: View {
    let model: AppModel
    @Binding var mode: CalendarMode
    let modes: [CalendarMode]
    let title: Date
    @Binding var showingSettings: Bool
    let onStep: (Int) -> Void
    let onToday: () -> Void
    let onTitle: () -> Void

    var body: some View {
        // One row when it fits (landscape); the view picker drops to its own row in portrait.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                titleButton
                Spacer(minLength: 8)
                status
                ModePicker(mode: $mode, modes: modes).fixedSize()
                Navigation(onStep: onStep, onToday: onToday)
                RefreshButton(model: model)
                settingsButton
            }
            VStack(spacing: 8) {
                HStack(spacing: 14) {
                    titleButton
                    Spacer(minLength: 8)
                    status
                    Navigation(onStep: onStep, onToday: onToday)
                    RefreshButton(model: model)
                    settingsButton
                }
                ModePicker(mode: $mode, modes: modes)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.gold)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    /// Opens the month jump; the month shortens ("Sep") when the full name would crowd the buttons.
    private var titleButton: some View {
        Button(action: onTitle) {
            ViewThatFits(in: .horizontal) {
                titleText(month: .wide)
                titleText(month: .abbreviated)
            }
            .contentShape(Rectangle())
        }
        .layoutPriority(1)
        .accessibilityLabel(title.formatted(.dateTime.month(.wide).year()))
        .accessibilityHint("Jumps to another month")
    }

    private func titleText(month: Date.FormatStyle.Symbol.Month) -> some View {
        HStack(spacing: 5) {
            (Text(title.formatted(.dateTime.month(month))).foregroundStyle(Theme.text)
             + Text(" " + title.formatted(.dateTime.year())).foregroundStyle(Theme.gold))
                .font(Theme.serif(24, bold: true))
                .lineLimit(1)
            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }
        .fixedSize()
    }

    @ViewBuilder private var status: some View {
        if let status = statusText(model) {
            Text(status).font(.system(size: 11)).foregroundStyle(Theme.muted).lineLimit(1)
        }
    }

    private var settingsButton: some View {
        Button { showingSettings = true } label: { Image(systemName: "gearshape") }
            .accessibilityLabel("Settings")
    }
}

private struct AddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 56, height: 56)
                .background(Theme.gold, in: Circle())
                .shadow(color: .black.opacity(0.4), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New event")
    }
}
#endif

private struct AccessPrompt: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Text("Almanac").font(Theme.serif(34, bold: true)).foregroundStyle(Theme.gold)
            if model.accessDenied {
                Text(Self.deniedHelp)
                    .font(.system(size: 13)).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            } else {
                Button { Task { await model.requestAccess() } } label: {
                    Text("Allow Calendar Access")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Theme.gold, in: Capsule())
                }
                .buttonStyle(.plain)
                Text(Self.accountHelp)
                    .font(.system(size: 13)).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            Spacer()
        }
        .padding(24)
    }

    #if os(iOS)
    static let accountHelp = "Almanac shows the Google account added in Settings → Calendar → Accounts."
    static let deniedHelp = "Calendar access is off. Turn on Full Access in Settings → Privacy & Security → Calendars → Almanac."
    #else
    static let accountHelp = "Almanac shows the Google account added in System Settings → Internet Accounts."
    static let deniedHelp = "Calendar access is off. Turn on Full Access in System Settings → Privacy & Security → Calendars → Almanac."
    #endif
}

private struct Banner: View {
    let text: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(text).font(.system(size: 13)).foregroundStyle(Theme.text)
            Spacer(minLength: 0)
            Button(action: dismiss) { Image(systemName: "xmark") }
                .buttonStyle(.plain).foregroundStyle(Theme.muted)
                .accessibilityLabel("Dismiss")
        }
        .padding(12)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.gold.opacity(0.5)))
        .padding(.horizontal, 16)
    }
}

/// Refetches from the calendars; a spinner stands in for it from the click until the fetch is read.
private struct RefreshButton: View {
    let model: AppModel

    var body: some View {
        Button { model.startRefresh() } label: {
            ZStack {
                if model.refreshing || model.syncing {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
        }
        .disabled(model.refreshing || model.isSample)
        .accessibilityLabel("Refresh")
        .help("Refresh from calendars (⌘R)")
    }
}
