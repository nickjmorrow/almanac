import Foundation
import os

/// The coloring state both devices share: categories, manual picks and Claude's answers.
public struct SharedColoring: Codable, Sendable {
    public var categories: [EventCategory]
    public var overrides: [String: String]
    public var classifications: [String: ClassificationEntry]

    public init(categories: [EventCategory], overrides: [String: String], classifications: [String: ClassificationEntry]) {
        self.categories = categories
        self.overrides = overrides
        self.classifications = classifications
    }
}

/// Keeps coloring in step between the Mac and the iPhone through iCloud key-value storage,
/// so only the Mac has to run Claude. Every change is pushed right away, so the iCloud copy is the freshest.
public enum ColoringSync {
    private static let key = "coloring"
    private static let log = Logger(subsystem: "com.nicholai.almanac", category: "coloring-sync")

    public static func merge(local: AlmanacCache, remote: SharedColoring?) -> AlmanacCache {
        guard let remote else { return local }
        var merged = local
        if !remote.categories.isEmpty { merged.categories = remote.categories }
        merged.overrides = local.overrides.merging(remote.overrides) { _, fromRemote in fromRemote }
        merged.classifications = local.classifications.merging(remote.classifications) { _, fromRemote in fromRemote }
        return merged
    }

    public static func pull(into cache: inout AlmanacCache) {
        let store = NSUbiquitousKeyValueStore.default
        store.synchronize()
        let remote = store.data(forKey: key).flatMap { try? JSONDecoder().decode(SharedColoring.self, from: $0) }
        log.info("Pulled \(remote?.classifications.count ?? -1, privacy: .public) answers, \(remote?.overrides.count ?? -1, privacy: .public) overrides")
        cache = merge(local: cache, remote: remote)
    }

    public static func push(_ cache: AlmanacCache) {
        let shared = SharedColoring(categories: cache.categories, overrides: cache.overrides,
                                    classifications: cache.classifications)
        guard let data = try? JSONEncoder().encode(shared) else { return }
        NSUbiquitousKeyValueStore.default.set(data, forKey: key)
        let synced = NSUbiquitousKeyValueStore.default.synchronize()
        log.info("Pushed \(shared.classifications.count, privacy: .public) answers (\(data.count, privacy: .public) bytes), synchronize: \(synced, privacy: .public)")
    }
}
