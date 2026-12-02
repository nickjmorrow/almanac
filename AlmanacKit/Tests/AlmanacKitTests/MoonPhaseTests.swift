import Foundation
import Testing
@testable import AlmanacKit

private let local: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}()

private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
    local.date(from: DateComponents(year: year, month: month, day: day))!
}

// Principal phases from USNO, aa.usno.navy.mil/api/moon/phases/year?year=2026 (times UT).

@Test func newMoonJan18() {  // 2026-01-18 19:52 UT
    let phase = MoonPhase.on(day(2026, 1, 18), calendar: local)
    #expect(phase.name == "New Moon")
    #expect(phase.symbol == "moonphase.new.moon")
    #expect(phase.illumination < 0.03)
}

@Test func firstQuarterOct18() {  // 2026-10-18 16:12 UT
    let phase = MoonPhase.on(day(2026, 10, 18), calendar: local)
    #expect(phase.name == "First Quarter")
    #expect(phase.symbol == "moonphase.first.quarter")
}

@Test func fullMoonMay1() {  // 2026-05-01 17:23 UT
    let phase = MoonPhase.on(day(2026, 5, 1), calendar: local)
    #expect(phase.name == "Full Moon")
    #expect(phase.symbol == "moonphase.full.moon")
    #expect(phase.illumination > 0.97)
}

@Test func lastQuarterJan10() {  // 2026-01-10 15:48 UT
    let phase = MoonPhase.on(day(2026, 1, 10), calendar: local)
    #expect(phase.name == "Last Quarter")
    #expect(phase.symbol == "moonphase.last.quarter")
}
