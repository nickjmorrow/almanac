import Testing
import SwiftUI
@testable import AlmanacKit

@Test func cacheDefaultsToStarterCategories() {
    #expect(AlmanacCache().categories.map(\.id) == ["social", "professional", "work", "health"])
}
