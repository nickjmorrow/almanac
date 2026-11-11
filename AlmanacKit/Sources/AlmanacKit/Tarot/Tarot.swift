import Foundation

/// A card from the Tarot app's deck (its cards.json has more fields; these are the ones Almanac shows).
public struct TarotCard: Codable, Sendable {
    public var id: String
    public var name: String
    public var keywords: String
    public var meaning: String
}

public enum TarotDeck {
    public static let cards: [TarotCard] = {
        guard let url = Bundle.module.url(forResource: "cards", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([TarotCard].self, from: data)) ?? []
    }()

    public static func card(_ id: String) -> TarotCard? {
        cards.first { $0.id == id }
    }

    public static func imageURL(_ id: String) -> URL? {
        Bundle.module.url(forResource: id, withExtension: "jpg", subdirectory: "Cards")
    }
}

/// The Tarot app's draws: read from its App Group on iPhone, carried to the Mac through iCloud.
public enum TarotSource {
    static let tarotAppGroup = "group.com.nicholai.tarot"
    static let iCloudKey = "tarotDraws"

    public static func readTarotApp() -> [TarotDraw] {
        decode(UserDefaults(suiteName: tarotAppGroup)?.data(forKey: "draws"))
    }

    public static func mirrorToICloud(_ draws: [TarotDraw]) {
        guard let data = try? JSONEncoder().encode(draws) else { return }
        NSUbiquitousKeyValueStore.default.set(data, forKey: iCloudKey)
    }

    public static func readICloud() -> [TarotDraw] {
        decode(NSUbiquitousKeyValueStore.default.data(forKey: iCloudKey))
    }

    /// The day's draw; the latest one wins, as in the Tarot app.
    public static func draw(on day: Date, in draws: [TarotDraw], calendar: Calendar = .current) -> TarotDraw? {
        draws.last { calendar.isDate($0.date, inSameDayAs: day) }
    }

    static func decode(_ data: Data?) -> [TarotDraw] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([TarotDraw].self, from: data)) ?? []
    }
}
