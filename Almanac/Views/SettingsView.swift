import AlmanacKit
import SharedUI
import SwiftUI
import WeatherKit

struct SettingsView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var attribution: WeatherAttribution?

    /// Google's fixed event colors, by id.
    private static let googleColorNames: [(id: String, name: String)] = [
        ("1", "Lavender"), ("2", "Sage"), ("3", "Grape"), ("4", "Flamingo"), ("5", "Banana"), ("6", "Tangerine"),
        ("7", "Peacock"), ("8", "Graphite"), ("9", "Blueberry"), ("10", "Basil"), ("11", "Tomato"),
    ]
    private static let autoColor = "auto"
    /// The coloring choice that marks a calendar as work; not a category id ("work" is the Work category).
    private static let workCalendar = "work-calendar"
    private static let swatchSize: CGFloat = 18

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    accessSection
                    calendarsSection
                    if !model.cache.workCalendarIds.isEmpty { workSection }
                    repeatingSection
                    categoriesSection
                    claudeSection
                    #if os(iOS)
                    appearanceSection
                    #endif
                    weatherSection
                }
                .listRowBackground(ThemeColor.card.view)
            }
            .formStyle(.grouped)
            .rowsInList()
            .listSurface()
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        model.saveColoring()
                        dismiss()
                        Task { await model.sync() }
                    }
                }
            }
            .task { attribution = try? await WeatherService.shared.attribution }
        }
        .sharedTheme(.almanac)
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 640)
        #endif
    }

    private var accessSection: some View {
        Section {
            if model.hasCalendarAccess {
                LabeledContent("Calendar access", value: "Full access")
                PickerRow("New events go to", selection: defaultCalendarBinding,
                          options: model.writableCalendars.map { Optional($0.id) }) { id in
                    model.writableCalendars.first { $0.id == id }?.name ?? "None"
                }
            } else {
                Button("Allow Calendar Access") { Task { await model.requestAccess() } }
            }
        } header: {
            Text("Calendars")
        } footer: {
            #if os(iOS)
            Text("Almanac shows the accounts in Settings → Calendar → Accounts. Calendars outside your Google account start hidden.")
            #else
            Text("Almanac shows the accounts in System Settings → Internet Accounts. Calendars outside your Google account start hidden.")
            #endif
        }
    }

    private var calendarsSection: some View {
        Section {
            ForEach(model.cache.calendars) { calendar in
                VStack(alignment: .leading, spacing: Space.s) {
                    ToggleRow(calendar.name, subtitle: calendar.account, isOn: visibleBinding(calendar.id)) {
                        OptionMark(image: nil, color: Color.stored(calendar.colorHex))
                    }
                    PickerRow("Coloring", selection: pinBinding(calendar.id),
                              options: [Self.autoColor, "", Self.workCalendar] + model.cache.categories.map(\.id),
                              name: coloringName)
                        .compact()
                }
            }
        } footer: {
            Text("Hidden calendars aren't shown or auto-colored.")
        }
    }

    private var repeatingSection: some View {
        Section {
            NavigationLink {
                RepeatingEventsView(model: model)
            } label: {
                LabeledContent("Repeating Events", value: "\(model.repeatingSeries.count)")
            }
        } footer: {
            Text("Edit, skip dates in, or end one repeating event at a time.")
        }
    }

    private var categoriesSection: some View {
        Section {
            ForEach($model.cache.categories) { $category in
                // The color swatch leads and is itself the color menu, so the row reads left to right as one unit.
                HStack(alignment: .top, spacing: Space.m) {
                    Dropdown("Color", selection: $category.colorId, options: Self.googleColorNames.map(\.id)) { id in
                        Self.googleColorNames.first { $0.id == id }?.name ?? ""
                    }
                    .optionColor { Color.stored(model.colorHex(id: $0)) }
                    .dropdownStyle(.swatch(size: Self.swatchSize))
                    VStack(alignment: .leading, spacing: Space.xs) {
                        TextField("Name", text: $category.name, prompt: Text("Name"))
                            .font(.subheadline.weight(.semibold))
                        TextField(
                            "Description", text: $category.details, prompt: Text("What belongs here, in your words"), axis: .vertical
                        )
                        .textRole(.footnote)
                        .foregroundStyle(ThemeColor.dim)
                        .lineLimit(2...5)
                    }
                    // A Mac form otherwise puts each field's label at the left edge and its text at the right.
                    .labelsHidden()
                    .multilineTextAlignment(.leading)
                }
            }
            .onDelete { model.cache.categories.remove(atOffsets: $0) }
            Button("Add Category") {
                model.cache.categories.append(EventCategory(id: UUID().uuidString, name: "New category", colorId: "1", details: ""))
            }
        } header: {
            Text("Categories")
        } footer: {
            Text("Claude reads these descriptions to color events. Changing one recolors only new events; set a single event's category from its detail sheet.")
        }
    }

    private var claudeSection: some View {
        Section {
            #if os(macOS)
            LabeledContent("Claude", value: ClaudeClassifier.cli() == nil ? "claude CLI not found" : "claude CLI, Haiku")
            #else
            LabeledContent("Claude", value: "Runs on your Mac")
            #endif
            NavigationLink("Coloring Rules") { ColoringRulesView(model: model) }
        } header: {
            Text("Auto-coloring")
        } footer: {
            Text("The Mac sorts new events with the claude CLI and your Claude login. Event titles, places and calendar names go to Claude; the iPhone gets the colors through iCloud.")
        }
    }

    #if os(iOS)
    private var appearanceSection: some View {
        Section("Appearance") {
            SeasonIconsRow(appGroup: CacheStore.appGroup)
        }
    }
    #endif

    private var weatherSection: some View {
        Section("Weather") {
            if let attribution {
                AsyncImage(url: attribution.combinedMarkDarkURL) { image in
                    image.resizable().scaledToFit().frame(height: 14)
                } placeholder: {
                    Text("Apple Weather")
                }
                Link("Weather data sources", destination: attribution.legalPageURL)
            }
        }
    }

    private var defaultCalendarBinding: Binding<String?> {
        Binding(
            get: { model.calendarFor(hint: nil)?.id },
            set: { model.cache.defaultCalendarId = $0 }
        )
    }

    private func visibleBinding(_ id: String) -> Binding<Bool> {
        Binding(
            get: { !model.cache.hiddenCalendarIds.contains(id) },
            set: { visible in
                if visible { model.cache.hiddenCalendarIds.remove(id) } else { model.cache.hiddenCalendarIds.insert(id) }
            }
        )
    }

    private func coloringName(_ pin: String) -> String {
        switch pin {
        case Self.autoColor: "Auto-color with Claude"
        case "": "Keep calendar color"
        case Self.workCalendar: "Work calendar"
        default: model.cache.categories.first { $0.id == pin }.map { "Always \($0.name)" } ?? pin
        }
    }

    private func pinBinding(_ id: String) -> Binding<String> {
        Binding(
            get: { model.cache.isWork(calendarId: id) ? Self.workCalendar : model.cache.pinnedCalendars[id] ?? Self.autoColor },
            set: { pin in
                if pin == Self.workCalendar {
                    model.setWork(true, calendarId: id)
                } else {
                    if model.cache.isWork(calendarId: id) { model.setWork(false, calendarId: id) }
                    model.cache.pinnedCalendars[id] = pin == Self.autoColor ? nil : pin
                }
            }
        )
    }

    /// Where a work calendar's events show: each view and the widgets.
    private var workSection: some View {
        Section {
            ForEach(EventSurface.allCases, id: \.self) { surface in
                ToggleRow(surface.name, isOn: Binding(
                    get: { !model.cache.workHiddenIn.contains(surface) },
                    set: { shown in
                        if shown { model.cache.workHiddenIn.remove(surface) } else { model.cache.workHiddenIn.insert(surface) }
                        model.save()
                    }
                ))
            }
        } header: {
            Text("Work events")
        } footer: {
            Text("A work calendar is colored Work, is never sent to Claude, and only gets a new event when you pick it.")
        }
    }
}
