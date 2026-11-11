import AlmanacKit
import SwiftUI

/// The Fantastical-style field: type a sentence, watch the preview, press Return.
struct AddEventSheet: View {
    let model: AppModel
    @State private var text = ""
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let parsed = EventParser.parse(text, now: .now)
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "plus").foregroundStyle(Theme.gold)
                TextField("", text: $text, prompt: Text("Dinner with Ines fri 7pm at Bistro").foregroundStyle(Theme.muted))
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.text)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .autocorrectionDisabled()
                    .onSubmit { save(parsed) }
                    #if os(iOS)
                    .textInputAutocapitalization(.sentences)
                    #endif
                if !text.isEmpty {
                    Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).foregroundStyle(Theme.muted)
                        .accessibilityLabel("Clear")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(isFocused ? Theme.gold.opacity(0.7) : Theme.line))
            if !text.trimmingCharacters(in: .whitespaces).isEmpty {
                PreviewCard(model: model, parsed: parsed)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.ink)
        .preferredColorScheme(.dark)
        .onAppear { isFocused = true }
        #if os(iOS)
        .presentationDetents([.medium])
        #else
        .frame(width: 440, height: 300)
        .onExitCommand { dismiss() }
        #endif
    }

    private func save(_ parsed: ParsedEvent) {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        text = ""
        dismiss()
        Task { await model.add(parsed) }
    }
}

private struct PreviewCard: View {
    let model: AppModel
    let parsed: ParsedEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(parsed.title.isEmpty ? "New event" : parsed.title)
                .font(Theme.serif(19, bold: true))
                .foregroundStyle(Theme.gold)
                .lineLimit(2)
            row("calendar", whenText)
            if let location = parsed.location { row("mappin.and.ellipse", location) }
            if let recurrence = parsed.recurrence { row("repeat", Self.describe(recurrence)) }
            if let minutes = parsed.alertMinutes { row("bell", "\(Self.describe(minutes: minutes)) before") }
            row("square.stack", model.calendarFor(hint: parsed.calendarHint)?.name ?? "No calendar")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).frame(width: 16).foregroundStyle(Theme.muted)
            Text(text).foregroundStyle(Theme.text)
        }
        .font(.system(size: 13))
    }

    private var whenText: String {
        guard let start = parsed.start else { return "Pick a time · next hour if you save now" }
        if parsed.isAllDay {
            return start.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()) + " · all day"
        }
        let day = start.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        let from = start.formatted(date: .omitted, time: .shortened)
        let end = parsed.end ?? start + 3_600
        return "\(day) · \(from) – \(end.formatted(date: .omitted, time: .shortened))"
    }

    static func describe(_ recurrence: Recurrence) -> String {
        switch recurrence {
        case .daily: "Every day"
        case .weekdays: "Every weekday"
        case .weekly(let days):
            "Every " + days.map { Calendar.current.weekdaySymbols[$0 - 1] }.joined(separator: ", ")
        case .monthly: "Every month"
        case .yearly: "Every year"
        }
    }

    static func describe(minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.days, .hours, .minutes], width: .wide))
    }
}
