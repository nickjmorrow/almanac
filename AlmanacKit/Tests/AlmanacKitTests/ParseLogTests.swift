import Foundation
import Testing
@testable import AlmanacKit

@Suite struct ParseLogTests {
    private let url = FileManager.default.temporaryDirectory
        .appending(path: "parse-log-\(UUID().uuidString)").appending(path: "parse-log.jsonl")
    private let now = Date(timeIntervalSince1970: 1_793_500_000)

    private func record(_ text: String, _ parsed: ParsedEvent, _ outcome: ParseLog.Outcome = .saved) {
        ParseLog.record(text, parsed: parsed, outcome: outcome, usedDraggedSlot: false, now: now,
                        timeZone: TimeZone(identifier: "America/New_York")!, to: url)
    }

    @Test func appendsOneEntryPerRecord() {
        let start = Date(timeIntervalSince1970: 1_793_600_000)
        record("gym every tue 7am", ParsedEvent(title: "gym", start: start, recurrence: .weekly([3]), alertMinutes: 10))
        record("lunhc tmrw", ParsedEvent(title: "lunhc tmrw"), .abandoned)

        let entries = ParseLog.entries(at: url)
        #expect(entries.count == 2)
        #expect(entries[0].text == "gym every tue 7am")
        #expect(entries[0].title == "gym")
        #expect(entries[0].start == start)
        #expect(entries[0].recurrence == "RRULE:FREQ=WEEKLY;BYDAY=TU")
        #expect(entries[0].alertMinutes == 10)
        #expect(entries[0].outcome == .saved)
        #expect(entries[0].loggedAt == now)
        #expect(entries[0].timeZone == "America/New_York")
        #expect(entries[1].outcome == .abandoned)
        #expect(entries[1].start == nil)
    }

    @Test func dropsTheOlderHalfWhenTheFileGrowsTooLarge() throws {
        let filler = String(repeating: "x", count: 1_000)
        let entryCount = ParseLog.maxBytes / 1_000 + 50
        for index in 0..<entryCount {
            record("\(index) \(filler)", ParsedEvent(title: "t"))
        }
        let entries = ParseLog.entries(at: url)
        #expect(entries.count < entryCount)
        #expect(entries.last?.text.hasPrefix("\(entryCount - 1) ") == true)
        let size = try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int)
        #expect(size <= ParseLog.maxBytes + 2_000)
    }
}
