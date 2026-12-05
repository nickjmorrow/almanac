import SharedUI
import SwiftUI

/// The Tarot deck's palette (black card stock, gold foil, warm white ink), passed through from SharedUI's Almanac theme.
public enum Theme {
    private static let shared = SharedTheme.almanac

    public static let ink = shared.color(.background)
    public static let panel = shared.color(.card)
    public static let line = shared.color(.line)
    public static let gold = shared.color(.accent)
    public static let text = shared.color(.text)
    public static let muted = shared.color(.dim)

    public static func serif(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "Baskerville-SemiBold" : "Baskerville", size: size)
    }
}

public extension Color {
    /// "#RRGGBB" or "RRGGBB"; anything else is gray.
    init(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else {
            self = .gray
            return
        }
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}
