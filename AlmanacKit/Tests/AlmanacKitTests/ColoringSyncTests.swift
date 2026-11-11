import Foundation
import Testing
@testable import AlmanacKit

@Test func mergeWithoutRemoteKeepsLocal() {
    var local = AlmanacCache()
    local.overrides = ["e1": "social"]
    let merged = ColoringSync.merge(local: local, remote: nil)
    #expect(merged.overrides == ["e1": "social"])
}

@Test func mergeTakesRemoteCategoriesAndPrefersRemoteEntries() {
    var local = AlmanacCache()
    local.overrides = ["e1": "social", "e2": "work"]
    local.classifications = ["e3": ClassificationEntry(key: "k3", categoryId: "health")]
    let remoteCategories = [EventCategory(id: "fun", name: "Fun", colorId: "5", details: "Hanging out")]
    let remote = SharedColoring(
        categories: remoteCategories,
        overrides: ["e1": "professional"],
        classifications: ["e4": ClassificationEntry(key: "k4", categoryId: "fun")]
    )
    let merged = ColoringSync.merge(local: local, remote: remote)
    #expect(merged.categories == remoteCategories)
    #expect(merged.overrides == ["e1": "professional", "e2": "work"])
    #expect(merged.classifications.keys.sorted() == ["e3", "e4"])
}

@Test func emptyRemoteCategoriesDoNotWipeLocal() {
    let remote = SharedColoring(categories: [], overrides: [:], classifications: [:])
    #expect(ColoringSync.merge(local: AlmanacCache(), remote: remote).categories == EventCategory.defaults)
}
