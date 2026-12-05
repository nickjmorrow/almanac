import SwiftUI
import Testing
@testable import AlmanacKit

@Test func cacheDefaultsToStarterCategories() {
    #expect(AlmanacCache().categories.map(\.id) == ["social", "professional", "work", "health"])
}

@Test func weekendColumnsAreSaturdayAndSundayInAGregorianWeek() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = Locale(identifier: "en_US")
    let weekend = (0..<7).filter { Weekend.contains(weekdayIndex: $0, calendar: calendar) }
    #expect(weekend == [0, 6])
}
