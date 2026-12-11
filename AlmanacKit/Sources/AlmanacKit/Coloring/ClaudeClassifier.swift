import Foundation

/// Sorts uncolored events into the user's categories with Claude. `ask` sends one prompt and returns Claude's text;
/// on the Mac that's the `claude` CLI (see `ClaudeClassifier.cli()`), so no API key is needed.
public struct ClaudeClassifier: Sendable {
    public enum Failure: Error, Equatable {
        case cli(String)
        case unreadableReply
    }

    static let batchSize = 40
    static let exampleLimit = 30

    let ask: @Sendable (String) async throws -> String

    public init(ask: @escaping @Sendable (String) async throws -> String) {
        self.ask = ask
    }

    public static func prompt(events: [CalEvent], categories: [EventCategory],
                              examples: [(title: String, categoryId: String)],
                              calendarNames: [String: String]) -> String {
        let categoryLines = categories.map { "- \($0.id): \($0.name). \($0.details)" }.joined(separator: "\n")
        let exampleLines = examples.map { "- \(json($0.title)) → \($0.categoryId)" }.joined(separator: "\n")
        let eventLines = events.map { e in
            json(["id": e.id, "title": e.title, "location": e.location ?? "", "calendar": calendarNames[e.calendarId] ?? ""])
        }.joined(separator: "\n")
        return """
        Sort these calendar events into categories.

        Categories (id: name. what belongs in it):
        \(categoryLines)

        Events already sorted, newest first (title → category id):
        \(exampleLines.isEmpty ? "(none yet)" : exampleLines)

        Events to sort, one JSON object per line:
        \(eventLines)

        Answer with only a JSON object mapping each event id to a category id, or "none" if no category fits. \
        Example: {"abc123": "social", "def456": "none"}
        """
    }

    /// Reads Claude's answer. Keeps only `validIds` events; "none" or an unknown category → nil.
    public static func parseAnswer(_ text: String, validIds: Set<String>, categoryIds: Set<String>) throws -> [String: String?] {
        // Tolerates ```json fences or a stray sentence around the object.
        guard let open = text.firstIndex(of: "{"), let close = text.lastIndex(of: "}"), open < close,
              let object = try? JSONSerialization.jsonObject(with: Data(text[open...close].utf8)) as? [String: Any]
        else { throw Failure.unreadableReply }
        var answers: [String: String?] = [:]
        for (id, value) in object where validIds.contains(id) {
            let categoryId = value as? String
            answers[id] = .some(categoryId.flatMap { categoryIds.contains($0) ? $0 : nil })
        }
        return answers
    }

    /// Classifies `events` in batches of 40, one prompt line per series; answers fan out to every instance.
    /// Events Claude skipped are left out, so they're retried next sync.
    public func classify(_ events: [CalEvent], cache: AlmanacCache) async throws -> [String: String?] {
        // Work events are never sent, whatever the caller passes.
        let events = events.filter { !cache.isWork($0) }
        // One representative per series and key, so 57 weekly instances cost one line.
        var groups: [String: [CalEvent]] = [:]
        var representatives: [CalEvent] = []
        for e in events {
            let group = ColorEngine.seriesId(e) + "|" + ColorEngine.classificationKey(e)
            if groups[group] == nil { representatives.append(e) }
            groups[group, default: []].append(e)
        }
        let categoryIds = Set(cache.categories.map(\.id))
        let calendarNames = Dictionary(cache.calendars.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        let examples = Self.examples(cache)

        var answers: [String: String?] = [:]
        for start in stride(from: 0, to: representatives.count, by: Self.batchSize) {
            let batch = Array(representatives[start..<min(start + Self.batchSize, representatives.count)])
            let text = try await ask(Self.prompt(events: batch, categories: cache.categories,
                                                 examples: examples, calendarNames: calendarNames))
            let reply = try Self.parseAnswer(text, validIds: Set(batch.map(\.id)), categoryIds: categoryIds)
            for e in batch {
                guard let answer = reply[e.id] else { continue }
                for member in groups[ColorEngine.seriesId(e) + "|" + ColorEngine.classificationKey(e)] ?? [] {
                    answers[member.id] = .some(answer)
                }
            }
        }
        return answers
    }

    /// Up to 30 events colored by hand (a Google color or an override in Almanac), newest first, one per title.
    static func examples(_ cache: AlmanacCache) -> [(title: String, categoryId: String)] {
        var titles: Set<String> = []
        var examples: [(title: String, categoryId: String)] = []
        // Work events never leave the device, not even as examples.
        for e in cache.events.sorted(by: { $0.start > $1.start }) where examples.count < exampleLimit && !cache.isWork(e) {
            let decision = ColorEngine.decide(e, cache: cache)
            guard decision.source == .google || decision.source == .override, let categoryId = decision.categoryId,
                  titles.insert(e.title).inserted else { continue }
            examples.append((title: e.title, categoryId: categoryId))
        }
        return examples
    }

    /// The text of a `claude -p --output-format json` run.
    static func cliResult(_ output: Data) throws -> String {
        struct Envelope: Decodable { var is_error: Bool; var result: String? }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: output) else {
            throw Failure.cli(String(decoding: output.prefix(300), as: UTF8.self))
        }
        guard !envelope.is_error, let result = envelope.result else { throw Failure.cli(envelope.result ?? "unknown error") }
        return result
    }

    private static func json(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        // Strings and string dictionaries always encode; the empty fallback is never reached.
        guard let data = try? encoder.encode(value) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

#if os(macOS)
extension ClaudeClassifier {
    /// Where Homebrew and the native installer put the CLI; a Mac app doesn't get the shell's PATH.
    static let cliCandidates = ["/opt/homebrew/bin/claude", "/usr/local/bin/claude",
                                NSHomeDirectory() + "/.local/bin/claude", NSHomeDirectory() + "/.claude/local/claude"]

    /// Classifies with the `claude` CLI on this Mac, using the signed-in Claude login. Nil when the CLI isn't installed.
    public static func cli() -> ClaudeClassifier? {
        guard let path = cliCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else { return nil }
        return ClaudeClassifier { prompt in try await runCLI(path: path, prompt: prompt) }
    }

    private static func runCLI(path: String, prompt: String) async throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        // No tools, MCP servers, settings or saved session: just a one-shot answer from Haiku.
        process.arguments = ["-p", "--model", "haiku", "--output-format", "json", "--tools", "",
                             "--no-session-persistence", "--strict-mcp-config", "--setting-sources", ""]
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        let input = Pipe()
        let output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        input.fileHandleForWriting.write(Data(prompt.utf8))
        try input.fileHandleForWriting.close()
        let data = await Task.detached { output.fileHandleForReading.readDataToEndOfFile() }.value
        process.waitUntilExit()
        return try cliResult(data)
    }
}
#endif
