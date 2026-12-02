import AlmanacKit
import Foundation

/// Hover text for the moon and card in day headers (shown on the Mac; the day sheet has the same on iPhone).
enum Tooltip {
    static func moon(_ day: Date) -> String {
        let phase = MoonPhase.on(day)
        return "\(phase.name) · \(Int((phase.illumination * 100).rounded()))% lit"
    }

    static func card(_ card: TarotCard) -> String {
        "\(card.name) · \(card.keywords)\n\n\(card.meaning)"
    }
}
