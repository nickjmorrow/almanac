import Foundation
import Testing
@testable import AlmanacKit

private func links(in text: AttributedString) -> [String] {
    text.runs.compactMap { $0.link?.absoluteString }
}

@Test func htmlBecomesTextWithBreaksAndBullets() {
    let text = NoteText.attributed("<p>Agenda</p><ul><li>Roadmap</li><li>Hiring &amp; budget</li></ul>Thanks<br>Alex")
    #expect(String(text.characters) == "Agenda\n• Roadmap\n• Hiring & budget\nThanks\nAlex")
}

@Test func anchorTagsBecomeLinksKeepingTheirLabel() {
    let text = NoteText.attributed("Doc: <a href=\"https://example.com/doc?a=1&amp;b=2\">the plan</a>.")
    #expect(String(text.characters) == "Doc: the plan.")
    #expect(links(in: text) == ["https://example.com/doc?a=1&b=2"])
}

@Test func boldAndItalicAreKept() throws {
    let text = NoteText.attributed("<b>Bring</b> <i>ID</i>")
    let intents = text.runs.compactMap(\.inlinePresentationIntent)
    #expect(intents == [.stronglyEmphasized, .emphasized])
}

@Test func plainTextKeepsItsNewlinesAndLinksBareURLs() {
    let text = NoteText.attributed("Line one\nJoin: https://meet.google.com/abc-defg-hij")
    #expect(String(text.characters) == "Line one\nJoin: https://meet.google.com/abc-defg-hij")
    #expect(links(in: text) == ["https://meet.google.com/abc-defg-hij"])
}

@Test func angleBracketedEmailIsNotTreatedAsHTML() {
    let text = NoteText.attributed("Ask Sam <sam@example.com> if 1 < 2")
    #expect(String(text.characters) == "Ask Sam <sam@example.com> if 1 < 2")
}

@Test func bareURLInsideHTMLIsLinkedToo() {
    let text = NoteText.attributed("<div>See https://example.com/x</div>")
    #expect(links(in: text) == ["https://example.com/x"])
}

@Test func numericEntitiesDecode() {
    #expect(String(NoteText.attributed("<p>Caf&#233; &#x2603;</p>").characters) == "Café ☃")
}
