import AlmanacKit
import SharedUI
import SwiftUI

/// The Fantastical-style field: type a sentence, watch the preview, press Return.
struct AddEventSheet: View {
    let model: AppModel
    /// Set when the time was dragged out on the grid; it replaces any time typed in the sentence.
    var slot: DateInterval?
    @State private var text = ""
    @FocusState private var isFocused: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let parsed = applySlot(to: EventParser.parse(text, now: .now))
        VStack(spacing: Space.m) {
            HStack(spacing: Space.m) {
                Image(systemName: "plus").foregroundStyle(ThemeColor.accent)
                TextField("", text: $text, prompt: Text("Dinner with Ines fri 7pm at Bistro").foregroundStyle(ThemeColor.dim))
                    .textFieldStyle(.plain)
                    .textRole(.secondary)
                    .foregroundStyle(ThemeColor.text)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .autocorrectionDisabled()
                    .onSubmit { save(parsed) }
                    #if os(iOS)
                    .textInputAutocapitalization(.sentences)
                    #endif
                if !text.isEmpty {
                    Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).foregroundStyle(ThemeColor.dim)
                        .accessibilityLabel("Clear")
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m)
            .background(ThemeColor.card, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                .stroke(isFocused ? AnyShapeStyle(ThemeColor.accent.opacity(0.7)) : AnyShapeStyle(ThemeColor.line)))
            if slot != nil || !text.trimmingCharacters(in: .whitespaces).isEmpty {
                PreviewCard(model: model, parsed: parsed)
            }
            Spacer(minLength: 0)
            Button("Save Event") { save(parsed) }
                .buttonStyle(.primary)
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(Space.l)
        .sharedTheme(.almanac)
        .onAppear { isFocused = true }
        .onDisappear { logAbandonedText() }
        #if os(iOS)
        .presentationDetents([.medium])
        #else
        .frame(width: 440, height: 360)
        .onExitCommand { dismiss() }
        #endif
    }

    private func applySlot(to parsed: ParsedEvent) -> ParsedEvent {
        guard let slot else { return parsed }
        var timed = parsed
        timed.start = slot.start
        timed.end = slot.end
        timed.isAllDay = false
        return timed
    }

    private func save(_ parsed: ParsedEvent) {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        if !isForWork(parsed) { ParseLog.record(text, parsed: parsed, outcome: .saved, usedDraggedSlot: slot != nil) }
        text = ""
        dismiss()
        Task { await model.add(parsed) }
    }

    /// Saving empties the field first, so text still here means the sheet was closed without adding it.
    private func logAbandonedText() {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let parsed = applySlot(to: EventParser.parse(text, now: .now))
        if !isForWork(parsed) { ParseLog.record(text, parsed: parsed, outcome: .abandoned, usedDraggedSlot: slot != nil) }
    }

    /// Text aimed at a work calendar is never written to the parse log.
    private func isForWork(_ parsed: ParsedEvent) -> Bool {
        model.calendarFor(hint: parsed.calendarHint).map { model.cache.isWork(calendarId: $0.id) } ?? false
    }
}

private struct PreviewCard: View {
    let model: AppModel
    let parsed: ParsedEvent

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(parsed.title.isEmpty ? "New event" : parsed.title)
                .titleFace(size: 19, relativeTo: .title3, bold: true)
                .foregroundStyle(ThemeColor.accent)
                .lineLimit(2)
            row("calendar", whenText)
            if let location = parsed.location { row("mappin.and.ellipse", location) }
            if let recurrence = parsed.recurrence { row("repeat", Self.describe(recurrence)) }
            if let minutes = parsed.alertMinutes { row("bell", "\(Self.describe(minutes: minutes)) before") }
            row("square.stack", model.calendarFor(hint: parsed.calendarHint)?.name ?? "No calendar")
        }
        .cardSurface()
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: Space.s) {
            Image(systemName: symbol).frame(width: 16).foregroundStyle(ThemeColor.dim)
            Text(text).foregroundStyle(ThemeColor.text)
        }
        .textRole(.footnote)
    }

    private var whenText: String {
        guard let start = parsed.start else { return "Pick a time · next hour if you save now" }
        if parsed.isAllDay {
            // The end is exclusive, so the last day is the one before it.
            let lastDay = parsed.end.flatMap { Calendar.current.date(byAdding: .day, value: -1, to: $0) } ?? start
            guard lastDay > start else {
                return start.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()) + " · all day"
            }
            let style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
            return "\(start.formatted(style)) – \(lastDay.formatted(style)) · all day"
        }
        let day = start.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        let from = start.formatted(date: .omitted, time: .shortened)
        let end = parsed.end ?? start + 3_600
        return "\(day) · \(from) – \(end.formatted(date: .omitted, time: .shortened))"
    }

    static func describe(_ recurrence: Recurrence) -> String {
        let every = switch recurrence.interval {
        case 1: "Every"
        case 2: "Every other"
        default: "Every \(recurrence.interval)"
        }
        let plural = recurrence.interval > 2 ? "s" : ""
        let symbols = Calendar.current.weekdaySymbols
        var text = switch recurrence.pattern {
        case .daily: "\(every) day\(plural)"
        case .weekdays: "Every weekday"
        case .weekly(let days): "\(every) " + (recurrence.interval > 2 ? "weeks on " : "")
            + days.map { symbols[$0 - 1] }.joined(separator: ", ")
        case .monthly: "\(every) month\(plural)"
        case .monthlyOn(let ordinal, let weekday):
            "\(every) month\(plural) on the \(Self.ordinalNames[ordinal] ?? "") \(symbols[weekday - 1])"
        case .yearly: "\(every) year\(plural)"
        }
        if let until = recurrence.until {
            text += " until " + until.formatted(.dateTime.month(.abbreviated).day().year())
        }
        return text
    }

    private static let ordinalNames = [1: "first", 2: "second", 3: "third", 4: "fourth", Recurrence.lastOrdinal: "last"]

    static func describe(minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.days, .hours, .minutes], width: .wide))
    }
}
