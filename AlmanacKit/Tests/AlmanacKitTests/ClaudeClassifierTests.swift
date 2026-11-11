import Foundation
import Testing
@testable import AlmanacKit

private let day = Date(timeIntervalSince1970: 1_793_000_000)

private func event(_ id: String, _ title: String, colorId: String? = nil, series: String? = nil) -> CalEvent {
    CalEvent(id: id, calendarId: "me", title: title, location: "Corner Pub", start: day,
             end: day.addingTimeInterval(3600), colorId: colorId, recurringEventId: series)
}

@Test func promptListsCategoriesExamplesAndEvents() {
    let prompt = ClaudeClassifier.prompt(
        events: [event("e1", "Trivia night")], categories: EventCategory.defaults,
        examples: [(title: "First date", categoryId: "social")], calendarNames: ["me": "Personal"])
    for category in EventCategory.defaults {
        #expect(prompt.contains(category.id))
        #expect(prompt.contains(category.name))
        #expect(prompt.contains(category.details))
    }
    #expect(prompt.contains("First date"))
    #expect(prompt.contains("e1"))
    #expect(prompt.contains("Trivia night"))
    #expect(prompt.contains("Corner Pub"))
    #expect(prompt.contains("Personal"))
}

@Test func parsesAnswerIgnoringUnknownIds() throws {
    let text = """
    ```json
    {"e1": "social", "e2": "none", "e3": "gardening", "stranger": "work"}
    ```
    """
    let answers = try ClaudeClassifier.parseAnswer(text, validIds: ["e1", "e2", "e3", "e4"], categoryIds: ["social", "work"])
    #expect(answers.count == 3)
    #expect(answers["e1"] == .some("social"))
    #expect(answers["e2"] == .some(nil))
    #expect(answers["e3"] == .some(nil))
    #expect(answers["stranger"] == nil)
    #expect(answers["e4"] == nil)
}

@Test func parseAnswerThrowsWithoutJSON() {
    #expect(throws: ClaudeClassifier.Failure.self) {
        try ClaudeClassifier.parseAnswer("Sorry, I can't help.", validIds: ["e1"], categoryIds: ["social"])
    }
}

@Test func classifyAsksOncePerSeriesAndFansOut() async throws {
    let prompts = Prompts()
    let classifier = ClaudeClassifier { prompt in
        prompts.add(prompt)
        return #"{"w_1": "social", "solo": "none"}"#
    }

    let weekly = ["w_1", "w_2"].map { event($0, "Trivia", series: "w") }
    let solo = event("solo", "Pick up package")
    var cache = AlmanacCache()
    cache.calendars = [CalendarInfo(id: "me", name: "Personal", colorHex: "#9fe1e7")]
    cache.events = weekly + [solo]
    cache.overrides = ["old": "social"]
    cache.events.append(event("old", "First date"))

    let answers = try await classifier.classify(weekly + [solo], cache: cache)
    let expected: [String: String?] = ["w_1": "social", "w_2": "social", "solo": String?.none]
    #expect(answers == expected)

    #expect(prompts.all.count == 1)
    let prompt = try #require(prompts.all.first)
    #expect(prompt.contains("First date"))
    #expect(!prompt.contains("w_2"))
}

/// The CLI's `--output-format json` envelope.
@Test func cliResultIsReadFromTheEnvelope() throws {
    let envelope = Data(#"{"type":"result","is_error":false,"result":"{\"e1\": \"social\"}"}"#.utf8)
    #expect(try ClaudeClassifier.cliResult(envelope) == #"{"e1": "social"}"#)
}

@Test func cliErrorThrows() {
    let envelope = Data(#"{"type":"result","is_error":true,"result":"Not logged in"}"#.utf8)
    #expect(throws: ClaudeClassifier.Failure.self) { try ClaudeClassifier.cliResult(envelope) }
}

private final class Prompts: @unchecked Sendable {
    private let lock = NSLock()
    private var prompts: [String] = []
    var all: [String] { lock.withLock { prompts } }
    func add(_ prompt: String) { lock.withLock { prompts.append(prompt) } }
}
