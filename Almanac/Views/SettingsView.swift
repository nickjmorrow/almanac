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
    private static let swatchSize: CGFloat = 18
    private static let swatchTargetInset = (Target.minimum - swatchSize) / 2

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    accessSection
                    calendarsSection
                    repeatingSection
                    categoriesSection
                    claudeSection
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
                    Toggle(isOn: visibleBinding(calendar.id)) {
                        Label {
                            Text(calendar.name)
                        } icon: {
                            Image(systemName: "circle.fill").foregroundStyle(Color.stored(calendar.colorHex))
                        }
                    }
                    .toggleStyle(.themed)
                    if let account = calendar.account {
                        Text(account).textRole(.caption).foregroundStyle(ThemeColor.dim)
                    }
                    PickerRow("Coloring", selection: pinBinding(calendar.id),
                              options: [Self.autoColor, ""] + model.cache.categories.map(\.id), name: coloringName)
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
                    .dropdownStyle(SwatchDropdownStyle(size: Self.swatchSize, inset: Self.swatchTargetInset))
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

    private var weatherSection: some View {
        Section("Weather") {
            if let attribution {
                AsyncImage(url: attribution.combinedMarkDarkURL) { image in
                    image.resizable().aspectRatio(contentMode: .fit).frame(height: 14)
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
        default: model.cache.categories.first { $0.id == pin }.map { "Always \($0.name)" } ?? pin
        }
    }

    private func pinBinding(_ id: String) -> Binding<String> {
        Binding(
            get: { model.cache.pinnedCalendars[id] ?? Self.autoColor },
            set: { model.cache.pinnedCalendars[id] = $0 == Self.autoColor ? nil : $0 }
        )
    }
}

/// The category color menu's button is the swatch alone, drawn small and tappable at the full target size, so the row
/// reads left to right as one unit. SharedUI's dropdown styles all draw the value's name.
private struct SwatchDropdownStyle: DropdownStyle {
    let size: CGFloat
    let inset: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        Circle()
            .fill(configuration.valueColor.map { AnyShapeStyle($0) } ?? AnyShapeStyle(ThemeColor.dim))
            .frame(width: size, height: size)
            .padding(inset)
            .contentShape(.rect)
            .padding(-inset)
    }
}
