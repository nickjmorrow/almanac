import Foundation

/// Where the day header strip sits over a sideways grid of day columns, in columns from the first.
///
/// Normally it follows the column straddling the leading edge, so it slides with a swipe. While the grid relays out
/// at a new column width (Week to Day, a resize, the first appearance) the columns report frames that mix the old
/// layout with the new one, and any of them can claim to lead. So after such a change the header is pinned to the
/// day the grid was told to show, and frames are ignored until the user scrolls the grid.
public struct HeaderPosition: Equatable, Sendable {
    public private(set) var column: Double
    public private(set) var isPinned: Bool

    public init(column: Double = 0) {
        self.column = column
        isPinned = true
    }

    /// The grid was told to show `column` at its leading edge while its layout is changing.
    public mutating func pin(to column: Int) {
        self.column = Double(column)
        isPinned = true
    }

    /// The grid was told to move to `column` with nothing else changing: frames are trusted, so the header slides
    /// with the move, unless it is pinned, in which case it moves straight there.
    public mutating func move(to column: Int) {
        if isPinned { self.column = Double(column) }
    }

    /// The user has started scrolling the grid: its frames are settled and say where it is.
    public mutating func userScrolled() {
        isPinned = false
    }

    /// One column's frame, in the grid's coordinates. Ignored while pinned.
    public mutating func report(columnIndex: Int, minX: Double, frameWidth: Double, columnWidth: Double) {
        guard !isPinned,
              let position = ColumnPaging.position(columnIndex: columnIndex, minX: minX, frameWidth: frameWidth,
                                                   columnWidth: columnWidth) else { return }
        column = position
    }
}
