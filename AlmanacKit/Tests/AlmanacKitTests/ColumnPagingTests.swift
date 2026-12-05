import Testing
@testable import AlmanacKit

struct ColumnPagingTests {
    /// Seven 50-point columns to a page, 70 columns in all.
    private func week(start: Double, predicted: Double, firstPageColumn: Int = 0) -> Double {
        ColumnPaging.restingOffset(start: start, predicted: predicted, columnWidth: 50,
                                   columnsPerPage: 7, firstPageColumn: firstPageColumn, columnCount: 70)
    }

    @Test func aHardFlickStillTurnsOnlyOnePage() {
        #expect(week(start: 700, predicted: 2400) == 1050)
        #expect(week(start: 700, predicted: -900) == 350)
    }

    @Test func aSmallNudgeSettlesBackOnThePage() {
        #expect(week(start: 700, predicted: 740) == 700)
        #expect(week(start: 700, predicted: 660) == 700)
    }

    @Test func aSwipePastTheThresholdTurnsThePage() {
        #expect(week(start: 700, predicted: 760) == 1050)
        #expect(week(start: 700, predicted: 640) == 350)
    }

    @Test func aPageCaughtMidTurnSettlesOnTheNearestPage() {
        #expect(week(start: 960, predicted: 960) == 1050)
        #expect(week(start: 800, predicted: 800) == 700)
    }

    @Test func pagesStartOnTheGivenColumn() {
        // Pages begin at column 3 (offset 150), so they sit at 150, 500, 850…
        #expect(week(start: 500, predicted: 900, firstPageColumn: 3) == 850)
        #expect(week(start: 500, predicted: 100, firstPageColumn: 3) == 150)
    }

    @Test func staysInsideTheColumns() {
        #expect(week(start: 0, predicted: -300) == 0)
        #expect(week(start: 3150, predicted: 3600) == 3150)
        #expect(week(start: 150, predicted: -200, firstPageColumn: 3) == 0)
    }

    @Test func oneColumnPagesMoveADayAtATime() {
        let rest = ColumnPaging.restingOffset(start: 300, predicted: 2000, columnWidth: 300, columnsPerPage: 1, columnCount: 30)
        #expect(rest == 600)
    }

    /// Week to Day on iPhone, as logged: after the switch to 362-point columns, Tuesday's column still reported its
    /// seven-column frame (52 points wide, 52 points past the edge), which read as "Tuesday leads". Only Sunday's
    /// frame at the new width may move the header.
    @Test func framesLeftFromTheOldWidthDoNotMoveTheHeader() {
        let dayWidth = 362.0, weekWidth = 51.7
        let tuesday = 56, sunday = 54
        #expect(ColumnPaging.position(columnIndex: tuesday, minX: -51.6, frameWidth: weekWidth, columnWidth: dayWidth) == nil)
        let position = ColumnPaging.position(columnIndex: sunday, minX: 0, frameWidth: dayWidth, columnWidth: dayWidth)
        #expect(position == 54)
        #expect(ColumnPaging.visibleRange(position: position ?? 0, visibleCount: 1, total: 70) == 54..<56)
    }

    @Test func aColumnPartlyScrolledOffStillLeadsTheStrip() {
        let position = ColumnPaging.position(columnIndex: 10, minX: -20, frameWidth: 50, columnWidth: 50)
        #expect(position == 10.4)
        #expect(ColumnPaging.visibleRange(position: position ?? 0, visibleCount: 7, total: 70) == 10..<18)
    }

    @Test func onlyTheColumnAtTheLeadingEdgeCounts() {
        #expect(ColumnPaging.position(columnIndex: 11, minX: 30, frameWidth: 50, columnWidth: 50) == nil)
        #expect(ColumnPaging.position(columnIndex: 9, minX: -50, frameWidth: 50, columnWidth: 50) == nil)
    }

    @Test func theStripStaysInsideTheDays() {
        #expect(ColumnPaging.visibleRange(position: -3, visibleCount: 7, total: 70) == 0..<8)
        #expect(ColumnPaging.visibleRange(position: 69.5, visibleCount: 7, total: 70) == 69..<70)
        #expect(ColumnPaging.visibleRange(position: 5, visibleCount: 7, total: 0).isEmpty)
    }
}

struct HeaderPositionTests {
    /// Month, Week, then Day on iPhone, as logged: once the columns were 362 points wide, Wednesday's column (57)
    /// reported a frame of the new width at the leading edge while Sunday (54) was on screen.
    @Test func framesFromARelayoutDoNotMoveAPinnedHeader() {
        var header = HeaderPosition()
        header.pin(to: 54)
        header.report(columnIndex: 54, minX: -0.095, frameWidth: 362, columnWidth: 362)
        header.report(columnIndex: 56, minX: -51.8, frameWidth: 362, columnWidth: 362)
        header.report(columnIndex: 57, minX: -0.095, frameWidth: 362, columnWidth: 362)
        #expect(header.column == 54)
    }

    @Test func aSwipeIsFollowedOnceTheUserScrolls() {
        var header = HeaderPosition()
        header.pin(to: 54)
        header.userScrolled()
        header.report(columnIndex: 55, minX: -181, frameWidth: 362, columnWidth: 362)
        #expect(header.column == 55.5)
    }

    @Test func aMoveSlidesWithTheGridUnlessPinned() {
        var header = HeaderPosition()
        header.pin(to: 54)
        header.move(to: 61)
        #expect(header.column == 61)
        header.userScrolled()
        header.move(to: 68)
        #expect(header.column == 61)
        header.report(columnIndex: 64, minX: -10, frameWidth: 50, columnWidth: 50)
        #expect(header.column == 64.2)
    }
}
