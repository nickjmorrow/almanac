import AlmanacKit
import SharedUI
import SwiftUI

struct EventDetailSheet: View {
    let model: AppModel
    let event: CalEvent
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var location: String
    @State private var notes: String
    @State private var start: Date
    @State private var end: Date
    @State private var isAllDay: Bool
    @State private var askingSeriesFor: SeriesAction?
    /// Notes are read as rendered text; editing shows the raw text, so saving never rewrites HTML you didn't touch.
    @State private var isEditingNotes = false

    private enum SeriesAction { case save, delete }

    init(model: AppModel, event: CalEvent) {
        self.model = model
        self.event = event
        _title = State(initialValue: event.title)
        _location = State(initialValue: event.location ?? "")
        _notes = State(initialValue: event.notes ?? "")
        _start = State(initialValue: event.start)
        // The cache's all-day end is the next midnight; the picker shows the last day.
        _end = State(initialValue: event.isAllDay ? event.end.addingTimeInterval(-1) : event.end)
        _isAllDay = State(initialValue: event.isAllDay)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title).titleFace(size: 20, relativeTo: .title3, bold: true).foregroundStyle(ThemeColor.accent)
                    TextField("Location", text: $location)
                }
                .listRowBackground(ThemeColor.card.view)
                if let link = event.conference {
                    Section {
                        JoinButton(link: link)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }
                Section {
                    ToggleRow("All day", isOn: $isAllDay)
                    DateRow("Starts", date: $start, components: dateComponents)
                    DateRow("Ends", date: $end, components: dateComponents)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(ThemeColor.card.view)
                // DateRow takes no range, so an end moved before the start is pulled back to it.
                .onChange(of: start) { _, newStart in if end < newStart { end = newStart } }
                .onChange(of: end) { _, newEnd in if newEnd < start { end = start } }
                Section {
                    LabeledContent("Calendar", value: model.calendarName(event.calendarId))
                    HStack {
                        Text("Category")
                        Spacer()
                        // Menus tint item icons with the accent, so the true color sits outside the picker.
                        Circle()
                            .fill(model.category(for: event).map { AnyShapeStyle(categoryColor($0)) } ?? AnyShapeStyle(ThemeColor.dim))
                            .frame(width: 10, height: 10)
                            .accessibilityHidden(true)
                        Picker("Category", selection: categoryBinding) {
                            Text("None").tag(String?.none)
                            ForEach(model.cache.categories) { Text($0.name).tag(Optional($0.id)) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                    LabeledContent("Color from", value: colorSourceText)
                    if let reminders = remindersText {
                        LabeledContent("Alerts", value: reminders)
                    }
                }
                .listRowBackground(ThemeColor.card.view)
                Section {
                    if isEditingNotes || notes.isEmpty {
                        TextField("Notes", text: $notes, axis: .vertical).lineLimit(3...8)
                    } else {
                        Text(NoteText.attributed(notes))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } header: {
                    if !notes.isEmpty {
                        HStack {
                            Text("Notes")
                            Spacer()
                            Button(isEditingNotes ? "Done" : "Edit") { isEditingNotes.toggle() }
                                .buttonStyle(.plain)
                                .foregroundStyle(ThemeColor.accent)
                        }
                    }
                }
                .listRowBackground(ThemeColor.card.view)
                Section {
                    Button("Delete Event", role: .destructive) { requestDelete() }
                }
                .listRowBackground(ThemeColor.card.view)
            }
            .formStyle(.grouped)
            .listSurface()
            .navigationTitle("")
            .sheetActions(doneTitle: "Save", onCancel: { dismiss() }, onDone: requestSave)
            .confirmationDialog("This is a repeating event.", isPresented: seriesDialogShown, titleVisibility: .visible) {
                Button("This Event") { perform(futureEvents: false) }
                Button("This and Future Events") { perform(futureEvents: true) }
                Button("Cancel", role: .cancel) { askingSeriesFor = nil }
            }
        }
        .sharedTheme(.almanac)
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 520)
        #endif
    }

    private var seriesDialogShown: Binding<Bool> {
        Binding(get: { askingSeriesFor != nil }, set: { if !$0 { askingSeriesFor = nil } })
    }

    private var colorSourceText: String {
        switch ColorEngine.decide(event, cache: model.cache).source {
        case .google: "Google event color"
        case .override: "Set by you"
        case .claude: "Claude"
        case .calendar: model.cache.pinnedCalendars[event.calendarId].map { $0.isEmpty ? "Calendar color" : "Calendar rule" } ?? "Calendar color"
        }
    }

    private var categoryBinding: Binding<String?> {
        Binding(
            get: { model.category(for: event)?.id },
            set: { newValue in
                guard let newValue else { return }
                model.setCategory(newValue, for: event)
            }
        )
    }

    private func categoryColor(_ category: EventCategory) -> Color {
        Color.stored(model.categoryHex(category))
    }

    private var remindersText: String? {
        let minutes = event.reminders ?? []
        guard !minutes.isEmpty else { return nil }
        return minutes.sorted().map {
            Duration.seconds($0 * 60).formatted(.units(allowed: [.days, .hours, .minutes], width: .abbreviated))
        }.joined(separator: ", ")
    }

    private var dateComponents: DatePickerComponents { isAllDay ? .date : [.date, .hourAndMinute] }

    private func requestSave() {
        if event.recurringEventId != nil { askingSeriesFor = .save } else { perform(futureEvents: false) }
    }

    private func requestDelete() {
        if event.recurringEventId != nil { askingSeriesFor = .delete } else { perform(futureEvents: false, action: .delete) }
    }

    private func perform(futureEvents: Bool, action: SeriesAction? = nil) {
        let action = action ?? askingSeriesFor ?? .save
        askingSeriesFor = nil
        dismiss()
        let edit = EventEdit(title: title, location: location, notes: notes,
                             start: isAllDay ? Calendar.current.startOfDay(for: start) : start,
                             end: isAllDay ? Calendar.current.startOfDay(for: end) : end,
                             isAllDay: isAllDay)
        Task {
            switch action {
            case .delete: await model.delete(event, futureEvents: futureEvents)
            case .save: await model.update(event, with: edit, futureEvents: futureEvents)
            }
        }
    }
}
