import SharedUI
import SwiftUI

// What Almanac's look adds to SharedUI's Almanac theme. Colors, text roles, spacing and the standard radii come
// from SharedUI (read its AGENTS.md); only what it doesn't have yet lives here.

public extension Font {
    /// Almanac's title face. It grows with Dynamic Type like the text style it stands in for.
    static func baskerville(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle) -> Font {
        .custom(bold ? "Baskerville-SemiBold" : "Baskerville", size: size, relativeTo: style)
    }
}

public extension Color {
    /// A color stored as data: a calendar's or a category's "#RRGGBB". Anything unreadable draws as the theme's dim.
    static func stored(_ hex: String) -> Color {
        RGB(hex: hex)?.color ?? SharedTheme.almanac.color(.dim)
    }
}

public extension DynamicTypeSize {
    /// The largest text size the calendar grids follow: their columns and hour rows have fixed sizes, so past this
    /// the text would be cut off. Lists and sheets follow every size.
    static let gridLimit = DynamicTypeSize.xLarge
    /// The largest text size the top bar follows, as system bars do: its title and buttons share one row.
    static let barLimit = DynamicTypeSize.xLarge
}
