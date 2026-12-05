import SwiftUI

/// What the menus and keyboard shortcuts can do to the calendar window in front.
struct CalendarActions {
    let modes: [CalendarMode]
    let mode: CalendarMode
    let show: (CalendarMode) -> Void
    let step: (Int) -> Void
    let today: () -> Void
    let settings: () -> Void
}

extension FocusedValues {
    /// Absent while a sheet is up, so the shortcuts fall through to the text being edited.
    @Entry var calendarActions: CalendarActions?
}

extension CalendarMode {
    /// ⌘1–4 as in Apple's Calendar; List (portrait iPhone only) takes ⌘0.
    var shortcut: KeyEquivalent {
        switch self {
        case .list: "0"
        case .day: "1"
        case .week: "2"
        case .month: "3"
        case .year: "4"
        }
    }
}

/// Menu commands for the Mac menu bar and a hardware keyboard on iOS.
struct CalendarCommands: Commands {
    let model: AppModel
    @FocusedValue(\.calendarActions) private var actions

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Event") { NotificationCenter.default.post(name: .newEvent, object: nil) }
                .keyboardShortcut("n")
                .disabled(actions == nil)
        }
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { actions?.settings() }
                .keyboardShortcut(",")
                .disabled(actions == nil)
        }
        CommandGroup(before: .toolbar) {
            ForEach(actions?.modes ?? [.day, .week, .month, .year]) { mode in
                Toggle(mode.label, isOn: Binding(get: { actions?.mode == mode }, set: { _ in actions?.show(mode) }))
                    .keyboardShortcut(mode.shortcut)
            }
            .disabled(actions == nil)
            Divider()
        }
        CommandMenu("Calendar") {
            Group {
                Button("Go to Today") { actions?.today() }.keyboardShortcut("t")
                Button("Previous") { actions?.step(-1) }.keyboardShortcut(.leftArrow)
                Button("Next") { actions?.step(1) }.keyboardShortcut(.rightArrow)
            }
            .disabled(actions == nil)
            Divider()
            Button("Refresh") { model.startRefresh() }.keyboardShortcut("r")
        }
    }
}
