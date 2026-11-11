import SwiftUI

/// The Tarot deck's palette: black card stock, gold foil, warm white ink.
public enum Theme {
    public static let ink = Color(hex: "#0B0A08")
    public static let panel = Color(hex: "#15130F")
    public static let line = Color(hex: "#2A261D")
    public static let gold = Color(hex: "#C2A453")
    public static let text = Color(hex: "#F2EDE3")
    public static let muted = text.opacity(0.62)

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
