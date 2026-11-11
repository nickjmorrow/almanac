import AlmanacKit
import CoreLocation

/// One location fix for the weather, falling back to the last saved one.
@MainActor
enum LocationFix {
    private static let defaults = UserDefaults(suiteName: CacheStore.appGroup) ?? .standard
    private static let latitudeKey = "lastLatitude"
    private static let longitudeKey = "lastLongitude"
    private static let timeout: Duration = .seconds(10)

    static func current() async -> CLLocationCoordinate2D? {
        #if os(iOS)
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        #endif

        let fresh = await withTaskGroup(of: CLLocationCoordinate2D?.self) { group in
            group.addTask {
                do {
                    for try await update in CLLocationUpdate.liveUpdates() {
                        if let location = update.location { return location.coordinate }
                        if update.authorizationDenied || update.authorizationRestricted { return nil }
                    }
                } catch {}
                return nil
            }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }

        if let fresh {
            defaults.set(fresh.latitude, forKey: latitudeKey)
            defaults.set(fresh.longitude, forKey: longitudeKey)
            return fresh
        }
        guard defaults.object(forKey: latitudeKey) != nil else { return nil }
        return CLLocationCoordinate2D(latitude: defaults.double(forKey: latitudeKey),
                                      longitude: defaults.double(forKey: longitudeKey))
    }
}
