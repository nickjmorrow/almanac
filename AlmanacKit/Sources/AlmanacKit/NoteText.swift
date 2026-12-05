import Foundation

/// Turns an event's notes into text for reading: HTML (what Google and Outlook often store) becomes plain
/// text with line breaks, bullets, bold and italic, and links, including bare URLs, become tappable.
public enum NoteText {
    public static func attributed(_ notes: String) -> AttributedString {
        var result = looksLikeHTML(notes) ? fromHTML(notes) : AttributedString(notes)
        linkifyBareURLs(in: &result)
        return result
    }

    /// The patterns here are constants, so a failure is a typo that every NoteText test catches; it then matches nothing.
    private static func regex(_ pattern: String, options: NSRegularExpression.Options = []) -> NSRegularExpression {
        (try? NSRegularExpression(pattern: pattern, options: options)) ?? NSRegularExpression()
    }

    private static let htmlTag = regex(
        "<\\s*/?\\s*(a|br|p|div|span|b|i|u|strong|em|ul|ol|li|h[1-6]|table|tr|td)\\b[^>]*>",
        options: .caseInsensitive)
    private static let anyTag = regex("<(/?)([a-zA-Z][a-zA-Z0-9]*)([^>]*)>")
    private static let href = regex("href\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')", options: .caseInsensitive)
    private static let entity = regex("&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);")
    private static let linkDetector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    static func looksLikeHTML(_ text: String) -> Bool {
        htmlTag.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    private static let blockTags: Set<String> = ["p", "div", "ul", "ol", "tr", "h1", "h2", "h3", "h4", "h5", "h6"]
    private static let namedEntities = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00A0}"]

    private static func fromHTML(_ html: String) -> AttributedString {
        var out = AttributedString()
        var link: URL?
        var style: InlinePresentationIntent = []

        func endsWithNewline() -> Bool { out.characters.last == "\n" }
        func append(_ text: String) {
            var run = AttributedString(text)
            run.link = link
            if !style.isEmpty { run.inlinePresentationIntent = style }
            out.append(run)
        }
        func breakLine() { if !out.characters.isEmpty && !endsWithNewline() { append("\n") } }

        let source = html as NSString
        var cursor = 0
        func appendText(upTo end: Int) {
            guard end > cursor else { return }
            var text = source.substring(with: NSRange(location: cursor, length: end - cursor))
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            if out.characters.isEmpty || endsWithNewline() { text = String(text.drop(while: { $0 == " " })) }
            if !text.isEmpty { append(decodeEntities(text)) }
        }

        for match in anyTag.matches(in: html, range: NSRange(location: 0, length: source.length)) {
            appendText(upTo: match.range.location)
            cursor = match.range.location + match.range.length
            let isClosing = source.substring(with: match.range(at: 1)) == "/"
            let name = source.substring(with: match.range(at: 2)).lowercased()
            let attributes = source.substring(with: match.range(at: 3))

            switch name {
            case "br": append("\n")
            case "li": if !isClosing { breakLine(); append("• ") }
            case "a":
                link = isClosing ? nil : hrefURL(in: attributes)
            case "b", "strong": if isClosing { style.remove(.stronglyEmphasized) } else { style.insert(.stronglyEmphasized) }
            case "i", "em": if isClosing { style.remove(.emphasized) } else { style.insert(.emphasized) }
            case _ where blockTags.contains(name): breakLine()
            default: break
            }
        }
        appendText(upTo: source.length)

        while let last = out.characters.last, last.isWhitespace { out.characters.removeLast() }
        return out
    }

    private static func hrefURL(in attributes: String) -> URL? {
        let range = NSRange(attributes.startIndex..., in: attributes)
        guard let match = href.firstMatch(in: attributes, range: range) else { return nil }
        let value = (1...2).lazy.compactMap { Range(match.range(at: $0), in: attributes) }.first.map { String(attributes[$0]) }
        return value.flatMap { URL(string: decodeEntities($0)) }
    }

    private static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var cursor = text.startIndex
        for match in entity.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let whole = Range(match.range, in: text), let body = Range(match.range(at: 1), in: text) else { continue }
            result += text[cursor..<whole.lowerBound]
            let name = String(text[body])
            let decoded: String? =
                if name.hasPrefix("#x") { UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map(String.init) }
                else if name.hasPrefix("#") { UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map(String.init) }
                else { namedEntities[name] }
            result += decoded ?? String(text[whole])
            cursor = whole.upperBound
        }
        return result + text[cursor...]
    }

    private static func linkifyBareURLs(in text: inout AttributedString) {
        guard let linkDetector else { return }
        let plain = String(text.characters)
        for match in linkDetector.matches(in: plain, range: NSRange(plain.startIndex..., in: plain)) {
            guard let url = match.url, let stringRange = Range(match.range, in: plain),
                  let range = Range(stringRange, in: text), text[range].link == nil else { continue }
            text[range].link = url
        }
    }
}
