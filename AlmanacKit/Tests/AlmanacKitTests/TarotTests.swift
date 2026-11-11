import Testing
import Foundation
@testable import AlmanacKit

private let local: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}()

@Test func deckHas78Cards() {
    #expect(TarotDeck.cards.count == 78)
    #expect(TarotDeck.card("the-fool")?.name == "The Fool")
    #expect(TarotDeck.card("no-such-card") == nil)
}

// The card art is copyrighted and gitignored (see Resources/Cards/README.md), so a fresh clone has none.
// When the images are present locally, every card must have one.
@Test func everyCardHasArtWhenArtIsInstalled() {
    guard TarotDeck.cards.contains(where: { TarotDeck.imageURL($0.id) != nil }) else { return }
    #expect(TarotDeck.cards.allSatisfy { TarotDeck.imageURL($0.id) != nil })
}

@Test func drawOnDayMatchesLocalDay() {
    // 11:30 PM Nov 3 in New York is already Nov 4 in UTC.
    let lateNov3 = local.date(from: DateComponents(year: 2026, month: 11, day: 3, hour: 23, minute: 30))!
    let nov4 = local.date(from: DateComponents(year: 2026, month: 11, day: 4, hour: 8))!
    let draws = [TarotDraw(cardID: "the-fool", date: lateNov3), TarotDraw(cardID: "the-magician", date: nov4)]
    let nov3Noon = local.date(from: DateComponents(year: 2026, month: 11, day: 3, hour: 12))!

    #expect(TarotSource.draw(on: nov3Noon, in: draws, calendar: local)?.cardID == "the-fool")
    #expect(TarotSource.draw(on: nov4, in: draws, calendar: local)?.cardID == "the-magician")
    #expect(TarotSource.draw(on: nov4.addingTimeInterval(86_400), in: draws, calendar: local) == nil)
}
