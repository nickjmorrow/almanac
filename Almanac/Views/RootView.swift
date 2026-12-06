import AlmanacKit
import SharedUI
import SwiftUI

enum CalendarMode: String, CaseIterable, Identifiable {
    case list, day, week, month, year
    var id: Self { self }

    var label: String { rawValue.capitalized }

    /// List keeps a selected day, like Day.
    var span: ViewSpan {
        switch self {
        case .list, .day: .day
        case .week: .week
        case .month: .month
        case .year: .year
        }
    }
}

struct RootView: View {
    @Bindable var model: AppModel
    @AppStorage("calendarMode") private var mode = CalendarMode.week
    /// Leftmost day in Day and Week; the selected day in List; Sunday of the top row in Month.
    @State private var firstDay = Calendar.current.startOfDay(for: .now)
    @State private var showingSettings = false
    @State private var showingAdd = false
    @State private var isTickerExpanded = false
    /// The view the title was clicked in; a month picked from the year lands back in it.
    @State private var yearReturnMode: CalendarMode?
    /// Where that view was, so clicking the title again goes back to it unchanged.
    @State private var yearReturnDay: Date?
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
                Sidebar(model: model, firstDay: $firstDay, focus: title, highlightDays: highlightDays,
                        showingAdd: $showingAdd, showingSettings: $showingSettings,
                        onTitle: toggleYear, onSelectDay: select, onSelectEvent: { selectedEvent = $0 })
                ThemeColor.line.view.frame(width: 0.5)
                VStack(spacing: 0) {
                    MacToolbar(model: model, mode: modeBinding, modes: pickerModes, onStep: step, onToday: goToToday)
                    content
                }
            }
            #else
            VStack(spacing: 0) {
                TopBar(model: model, mode: modeBinding, modes: pickerModes, title: title, showsMonth: shownMode != .year,
                       showingSettings: $showingSettings, onStep: step, onToday: goToToday, onTitle: toggleYear)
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
        showingSettings || showingAdd || selectedEvent != nil || selectedDay != nil || draggedSlot != nil
    }

    @ViewBuilder private var content: some View {
        if model.hasCalendarAccess || model.isSample {
            switch shownMode {
            case .year:
                YearView(model: model, year: firstDay, showsYear: !hasTitle, onOpenMonth: openMonth)
                    .dynamicTypeSize(...DynamicTypeSize.gridLimit)
                    .onSidewaysSwipe(step)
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

    /// A portrait iPhone has List ahead of Day, Week, Month and Year; landscape and the Mac leave it out.
    private var isPhonePortrait: Bool {
        #if os(iOS)
        verticalSizeClass != .compact
        #else
        false
        #endif
    }

    /// The iPhone's top bar names the month or year; the Mac's toolbar doesn't.
    private var hasTitle: Bool {
        #if os(iOS)
        true
        #else
        false
        #endif
    }

    private var pickerModes: [CalendarMode] { isPhonePortrait ? [.list, .day, .week, .month, .year] : [.day, .week, .month, .year] }

    /// The stored choice, mapped to what this screen can show: Week stands in for List off a portrait iPhone.
    private var shownMode: CalendarMode {
        mode == .list && !isPhonePortrait ? .week : mode
    }

    private var modeBinding: Binding<CalendarMode> {
        // A closure, not `set: switchTo`: Swift 6.3 crashes generating the thunk for the method reference.
        Binding(get: { shownMode }, set: { switchTo($0) })
    }

    /// The month the title names: for a week, the one most of its days fall in.
    private var title: Date { ViewDates.focus(of: firstDay, in: shownMode.span) }

    /// How many days the mini month shades as the current view.
    private var highlightDays: Int {
        switch shownMode {
        case .day, .list: 1
        case .week: 7
        case .month, .year: 0
        }
    }

    /// Keeps the same stretch of time in view when switching.
    private func switchTo(_ new: CalendarMode) {
        let old = shownMode
        guard new != old else { return }
        yearReturnMode = nil
        yearReturnDay = nil
        if new.span != old.span {
            firstDay = ViewDates.switching(from: old.span, to: new.span, firstDay: firstDay,
                                           today: Calendar.current.startOfDay(for: .now))
        }
        withAnimation(Motion.standard) { mode = new }
    }

    private func open(_ day: Date) {
        firstDay = day
        withAnimation(Motion.standard) { mode = .day }
    }

    /// A day picked in the mini month, in whatever way the current view wants it.
    private func select(_ day: Date) {
        firstDay = Self.firstDay(showing: day, in: shownMode)
    }

    private static func firstDay(showing day: Date, in mode: CalendarMode) -> Date {
        switch mode {
        case .week: MonthView.weekStart(of: day)
        case .month: MonthView.top(forMonthOf: day)
        case .day, .list, .year: Calendar.current.startOfDay(for: day)
        }
    }

    /// The title: opens the year, or from the year goes back to the view it was opened from.
    /// Coming back without picking a month, in the same year, shows exactly what was there before.
    private func toggleYear() {
        if shownMode == .year {
            let target = yearReturnMode ?? .month
            if let day = yearReturnDay,
               Calendar.current.isDate(ViewDates.focus(of: day, in: target.span), equalTo: firstDay, toGranularity: .year) {
                yearReturnMode = nil
                yearReturnDay = nil
                firstDay = day
                withAnimation(Motion.standard) { mode = target }
            } else {
                switchTo(target)
            }
        } else {
            let from = shownMode, day = firstDay
            switchTo(.year)
            yearReturnMode = from
            yearReturnDay = day
        }
    }

    /// A month picked in the year: shown in the view the year was opened from, else in Month.
    /// It lands on today when it's this month, otherwise on the month's first day.
    private func openMonth(_ month: Date) {
        let target = yearReturnMode ?? .month
        let today = Calendar.current.startOfDay(for: .now)
        let day = Calendar.current.isDate(today, equalTo: month, toGranularity: .month) ? today : month
        yearReturnMode = nil
        yearReturnDay = nil
        firstDay = Self.firstDay(showing: day, in: target)
        withAnimation(Motion.standard) { mode = target }
    }

    private func step(_ direction: Int) {
        let calendar = Calendar.current
        switch shownMode {
        case .year:
            // Any year: the year view reads the one it shows from the calendar.
            guard let year = calendar.date(byAdding: .year, value: direction, to: firstDay) else { return }
            firstDay = year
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

    private func goToToday() {
        let today = Calendar.current.startOfDay(for: .now)
        switch shownMode {
        case .month: firstDay = MonthView.top(forMonthOf: today)
        case .week: firstDay = MonthView.weekStart(of: today)
        case .day, .list, .year: firstDay = today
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
                if model.isSample { SampleChip() }
                if let status = statusText(model) {
                    Text(status).font(.caption2).foregroundStyle(ThemeColor.dim).lineLimit(1)
                }
                RefreshButton(model: model)
            }
            ModePicker(mode: $mode, modes: modes).frame(width: 300)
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
    /// Off in the year view, where the title is the year alone.
    let showsMonth: Bool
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
                    if !model.isSample { status }
                    Navigation(onStep: onStep, onToday: onToday)
                    RefreshButton(model: model)
                    settingsButton
                }
                // In portrait the chip gets its own line so its words show, not just the flask.
                if model.isSample { SampleChip().frame(maxWidth: .infinity, alignment: .leading) }
                ModePicker(mode: $mode, modes: modes)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(ThemeColor.accent)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
    }

    /// Opens the year, or closes it again; the month shortens ("Sep") when the full name would crowd the buttons.
    private var titleButton: some View {
        Button(action: onTitle) {
            ViewThatFits(in: .horizontal) {
                titleText(month: .wide)
                titleText(month: .abbreviated)
            }
            .contentShape(Rectangle())
        }
        .layoutPriority(1)
        .accessibilityLabel(showsMonth ? title.formatted(.dateTime.month(.wide).year()) : title.formatted(.dateTime.year()))
        .accessibilityHint(showsMonth ? "Shows the year" : "Goes back")
    }

    private func titleText(month: Date.FormatStyle.Symbol.Month) -> some View {
        HStack(spacing: Space.xs) {
            (Text(showsMonth ? title.formatted(.dateTime.month(month)) + " " : "").foregroundStyle(ThemeColor.text)
             + Text(title.formatted(.dateTime.year())).foregroundStyle(ThemeColor.accent))
                .titleFace(size: 24, relativeTo: .title2, bold: true)
                .lineLimit(1)
            Image(systemName: showsMonth ? "chevron.down" : "chevron.up")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColor.dim)
        }
        .fixedSize()
    }

    @ViewBuilder private var status: some View {
        if model.isSample {
            SampleChip()
        } else if let status = statusText(model) {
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

/// Marks a `-sample` launch, so made-up events are never mistaken for the real calendar.
private struct SampleChip: View {
    var body: some View {
        Chip("Sample data", systemImage: "flask", tone: .warning)
            .help("Launched with -sample: made-up events, nothing is read from or saved to your calendars.")
    }
}

private struct AccessPrompt: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: Space.l) {
            Spacer()
            Text("Almanac").titleFace(size: 34, relativeTo: .largeTitle, bold: true).foregroundStyle(ThemeColor.accent)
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
