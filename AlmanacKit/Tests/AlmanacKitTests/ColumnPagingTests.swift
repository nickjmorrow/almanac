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
}
