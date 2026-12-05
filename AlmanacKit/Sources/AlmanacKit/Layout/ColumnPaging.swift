import Foundation

/// Decides where a sideways swipe across day columns comes to rest: one page at a time, never part-way.
public enum ColumnPaging {
    /// The share of a page a swipe must be headed past before it turns the page.
    public static let turnFraction = 0.15

    /// - Parameters:
    ///   - start: the content offset when the finger went down.
    ///   - predicted: where the scroll would coast to if left alone.
    ///   - firstPageColumn: the column a page starts on, when pages don't begin at column zero
    ///     (a week grid whose first column isn't the week's first day).
    public static func restingOffset(start: Double, predicted: Double, columnWidth: Double,
                                     columnsPerPage: Int, firstPageColumn: Int = 0, columnCount: Int) -> Double {
        let page = columnWidth * Double(columnsPerPage)
        guard page > 0 else { return predicted }
        let base = columnWidth * Double(firstPageColumn)
        let startPage = ((start - base) / page).rounded()
        // Measured from the finger, not the page edge: catching a page mid-turn and letting go finishes the turn.
        let travel = predicted - start
        let turn = abs(travel) > page * turnFraction ? (travel > 0 ? 1.0 : -1.0) : 0
        let lastOffset = max(columnWidth * Double(columnCount) - page, 0)
        return min(max(base + (startPage + turn) * page, 0), lastOffset)
    }

    /// Where the grid is scrolled to, in columns from the first, from one column's frame: that column's index plus how
    /// far past the leading edge it has moved. Nil unless the column straddles the leading edge and was laid out at
    /// the current `columnWidth`. When Week turns into Day, columns still report frames from the seven-column layout
    /// after the width has changed; taking those put Tuesday's header over Sunday's grid.
    public static func position(columnIndex: Int, minX: Double, frameWidth: Double, columnWidth: Double) -> Double? {
        let widthTolerance = 0.5
        guard columnWidth > 0, abs(frameWidth - columnWidth) < widthTolerance, minX <= 0, minX > -columnWidth else { return nil }
        return Double(columnIndex) - minX / columnWidth
    }

    /// The columns a header strip draws at `position`: the one at the leading edge through one past the last visible.
    public static func visibleRange(position: Double, visibleCount: Int, total: Int) -> Range<Int> {
        guard total > 0 else { return 0..<0 }
        let first = min(max(Int(position.rounded(.down)), 0), total - 1)
        return first..<min(first + visibleCount + 1, total)
    }
}
