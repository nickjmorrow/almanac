import AlmanacKit
import SharedUI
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
            #if os(macOS)
            HStack(spacing: 0) {
                Sidebar(model: model, firstDay: $firstDay, highlightDays: highlightDays,
                        showingAdd: $showingAdd, showingSettings: $showingSettings,
                        onSelectDay: select, onSelectEvent: { selectedEvent = $0 })
                ThemeColor.line.view.frame(width: 0.5)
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
                    .dynamicTypeSize(...DynamicTypeSize.barLimit)
                content
            }
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    AddButton { showingAdd = true }
                        .dynamicTypeSize(...DynamicTypeSize.barLimit)
                }
            }
            .padding(Space.l)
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
        .focusedSceneValue(\.calendarActions, isModal ? nil : CalendarActions(
            modes: pickerModes, mode: shownMode, show: { switchTo($0) }, step: step, today: goToToday,
            settings: { showingSettings = true }
        ))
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

    /// A sheet or popover is up: keyboard shortcuts belong to it, not the calendar behind.
    private var isModal: Bool {
        showingSettings || showingAdd || showingMonthJump || selectedEvent != nil || selectedDay != nil || draggedSlot != nil
    }

    @ViewBuilder private var content: some View {
        if model.hasCalendarAccess || model.isSample {
            switch shownMode {
            case .month:
                MonthView(model: model, firstDay: $firstDay, onOpenDay: open)
                    .dynamicTypeSize(...DynamicTypeSize.gridLimit)
                    .onSidewaysSwipe(step)
            case .list:
                VStack(spacing: 0) {
                    DayTicker(model: model, firstDay: $firstDay, isExpanded: $isTickerExpanded)
                        .dynamicTypeSize(...DynamicTypeSize.gridLimit)
                    ThemeColor.line.view.frame(height: 0.5)
                    AgendaList(model: model, firstDay: $firstDay, followsScroll: true,
                               onSelectEvent: { selectedEvent = $0 })
                        .onSidewaysSwipe(stepDay)
                }
            case .day, .week:
                WeekView(model: model, firstDay: $firstDay, dayCount: shownMode == .day ? 1 : 7,
                         onSelectEvent: { selectedEvent = $0 },
                         onSelectDay: { selectedDay = DaySelection(date: $0) },
                         onCreate: { draggedSlot = SlotSelection(interval: $0) })
                    .dynamicTypeSize(...DynamicTypeSize.gridLimit)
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
        withAnimation(Motion.standard) { mode = new }
    }

    private func open(_ day: Date) {
        firstDay = day
        withAnimation(Motion.standard) { mode = .day }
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
        HStack(spacing: Space.xs) {
            Button { onStep(-1) } label: { Image(systemName: "chevron.left").frame(width: 28, height: 28).contentShape(Rectangle()) }
                .accessibilityLabel("Previous")
            Button("Today", action: onToday)
                .font(.footnote.weight(.semibold))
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
    return DisplayFormat.summary([error, "Updated \(DisplayFormat.ago(last))"])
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
            HStack(spacing: Space.m) {
                Navigation(onStep: onStep, onToday: onToday)
                Spacer()
                if let status = statusText(model) {
                    Text(status).font(.caption2).foregroundStyle(ThemeColor.dim).lineLimit(1)
                }
                RefreshButton(model: model)
            }
            ModePicker(mode: $mode, modes: modes).frame(width: 240)
        }
        .buttonStyle(.plain)
        .foregroundStyle(ThemeColor.accent)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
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
            HStack(spacing: Space.l) {
                titleButton
                Spacer(minLength: 8)
                status
                ModePicker(mode: $mode, modes: modes).fixedSize()
                Navigation(onStep: onStep, onToday: onToday)
                RefreshButton(model: model)
                settingsButton
            }
            VStack(spacing: Space.s) {
                HStack(spacing: Space.l) {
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
        .foregroundStyle(ThemeColor.accent)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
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
        HStack(spacing: Space.xs) {
            (Text(title.formatted(.dateTime.month(month))).foregroundStyle(ThemeColor.text)
             + Text(" " + title.formatted(.dateTime.year())).foregroundStyle(ThemeColor.accent))
                .font(.baskerville(24, bold: true, relativeTo: .title2))
                .lineLimit(1)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColor.dim)
        }
        .fixedSize()
    }

    @ViewBuilder private var status: some View {
        if let status = statusText(model) {
            Text(status).font(.caption2).foregroundStyle(ThemeColor.dim).lineLimit(1)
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
                .font(.title2.weight(.semibold))
                .foregroundStyle(ThemeColor.onAccent)
                .frame(width: 56, height: 56)
                .background(ThemeColor.accent, in: Circle())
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
        VStack(spacing: Space.l) {
            Spacer()
            Text("Almanac").font(.baskerville(34, bold: true, relativeTo: .largeTitle)).foregroundStyle(ThemeColor.accent)
            if model.accessDenied {
                Text(Self.deniedHelp)
                    .textRole(.footnote).foregroundStyle(ThemeColor.dim)
                    .multilineTextAlignment(.center)
            } else {
                Button("Allow Calendar Access") { Task { await model.requestAccess() } }
                    .buttonStyle(.primary(compact: true))
                Text(Self.accountHelp)
                    .textRole(.footnote).foregroundStyle(ThemeColor.dim)
                    .multilineTextAlignment(.center)
            }
            Spacer()
        }
        .padding(Space.xl)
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
        HStack(alignment: .top, spacing: Space.m) {
            Text(text).textRole(.footnote).foregroundStyle(ThemeColor.text)
            Spacer(minLength: 0)
            Button(action: dismiss) { Image(systemName: "xmark") }
                .buttonStyle(.plain).foregroundStyle(ThemeColor.dim)
                .accessibilityLabel("Dismiss")
        }
        .padding(Space.m)
        .background(ThemeColor.card, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.control, style: .continuous).stroke(ThemeColor.accent.opacity(0.5)))
        .padding(.horizontal, Space.l)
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
