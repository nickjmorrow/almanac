import Foundation
import os

/// A local record of what was typed into the input bar and how it was read, kept so misreadings can be
/// turned into parser tests later. One JSON object per line in `parse-log.jsonl`, beside the cache.
/// It never leaves the device.
public enum ParseLog {
    public enum Outcome: String, Codable, Sendable {
        /// Return was pressed and the event was added as parsed.
        case saved
        /// The sheet was closed with text still in the field: often a sign the preview looked wrong.
        case abandoned
    }

    struct Entry: Codable, Equatable {
        var loggedAt: Date
        var timeZone: String
        var outcome: Outcome
        var text: String
        /// True when the time came from dragging on the grid, so the typed time (if any) was ignored.
        var usedDraggedSlot: Bool
        var title: String
        var start: Date?
        var end: Date?
        var isAllDay: Bool
        var location: String?
        var calendarHint: String?
        var recurrence: String?
        var alertMinutes: Int?
    }

    /// Past this size the older half is dropped.
    static let maxBytes = 512 * 1024

    public static func record(_ text: String, parsed: ParsedEvent, outcome: Outcome, usedDraggedSlot: Bool,
                              now: Date = .now) {
        let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: CacheStore.appGroup)
        record(text, parsed: parsed, outcome: outcome, usedDraggedSlot: usedDraggedSlot, now: now,
               to: fileURL(groupContainer: container))
    }

    static func record(_ text: String, parsed: ParsedEvent, outcome: Outcome, usedDraggedSlot: Bool, now: Date,
                       timeZone: TimeZone = .current, to url: URL) {
        let entry = Entry(loggedAt: now, timeZone: timeZone.identifier, outcome: outcome, text: text,
                          usedDraggedSlot: usedDraggedSlot, title: parsed.title, start: parsed.start, end: parsed.end,
                          isAllDay: parsed.isAllDay, location: parsed.location, calendarHint: parsed.calendarHint,
                          recurrence: parsed.recurrence.map { $0.rrule }, alertMinutes: parsed.alertMinutes)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            var lines = (try? Data(contentsOf: url)) ?? Data()
            if lines.count > maxBytes {
                lines = newerHalf(of: lines)
            }
            lines.append(try encoder.encode(entry))
            lines.append(newline)
            try lines.write(to: url, options: .atomic)
        } catch {
            Logger(subsystem: "com.nicholai.almanac", category: "parse-log").error("Couldn't write parse log: \(error)")
        }
    }

    static func entries(at url: URL) -> [Entry] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return data.split(separator: newline).compactMap { try? decoder.decode(Entry.self, from: $0) }
    }

    static func fileURL(groupContainer: URL?) -> URL {
        let folder = groupContainer ?? URL.applicationSupportDirectory.appending(path: "Almanac")
        return folder.appending(path: "parse-log.jsonl")
    }

    private static let newline = UInt8(ascii: "\n")

    private static func newerHalf(of lines: Data) -> Data {
        let middle = lines.startIndex + lines.count / 2
        guard let lineEnd = lines[middle...].firstIndex(of: newline) else { return Data() }
        return Data(lines[(lineEnd + 1)...])
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
