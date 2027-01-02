import CoreLocation
import NopeCore

/// Core Location's authorization for ``CoreLocationProvider``: the manager and its delegate.
///
/// Excluded from the coverage gate (scripts/coverage-exclusions.txt): the manager's prompt needs a
/// person to answer it. Verified on a device (docs/TESTING.md, "File options, pairing, mirroring and location").
///
/// Privacy rule: only "while using the app" access is asked for
/// (`requestWhenInUseAuthorization()`).
@MainActor
final class SystemLocationAuthorization: NSObject, LocationAuthorizing, CLLocationManagerDelegate {
    /// The manager, used for access only. Created on the main thread, so its delegate is called
    /// there (`CLLocationManager` documentation, "Receiving data from location services").
    private let manager = CLLocationManager()

    /// Called with each status the manager reports.
    var onChange: (@MainActor (CLAuthorizationStatus) -> Void)?

    /// Creates the authorization and becomes the manager's delegate.
    override init() {
        super.init()
        manager.delegate = self
    }

    /// The manager's current status.
    var status: CLAuthorizationStatus {
        manager.authorizationStatus
    }

    /// Asks for "while using the app" access.
    func requestWhenInUse() {
        manager.requestWhenInUseAuthorization()
    }

    /// Passes each status to ``onChange``. The manager was created on the main thread, so this is
    /// called there.
    ///
    /// - Parameter manager: The manager.
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated { onChange?(status) }
    }
}

/// The device's location fixes from Core Location.
///
/// Excluded from the coverage gate with ``SystemLocationAuthorization``: it needs a device's
/// location services.
enum SystemLocation {
    /// The fixes from `CLLocationUpdate.liveUpdates()`, which delivers updates only while its loop
    /// runs and stops when the iterating task is cancelled (`CLLocationUpdate` documentation).
    /// An update without a location means that none is available ("Discover streamlined location
    /// updates", WWDC23; a device that stands still gets an update with a location, then none until
    /// it moves), and is passed on as `nil`.
    ///
    /// - Returns: The fixes; the stream ends when the updates end.
    static func liveFixes() -> AsyncStream<LocationFix?> {
        AsyncStream { continuation in
            let task = Task {
                do {
                    for try await update in CLLocationUpdate.liveUpdates() {
                        guard let location = update.location else {
                            continuation.yield(nil)
                            continue
                        }
                        continuation.yield(
                            LocationFix(
                                latitude: location.coordinate.latitude, longitude: location.coordinate.longitude,
                                altitude: location.altitude, horizontalAccuracy: location.horizontalAccuracy,
                                verticalAccuracy: location.verticalAccuracy,
                                age: Date().timeIntervalSince(location.timestamp)))
                    }
                } catch {
                    // The updates ended; the photo is saved without a location.
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

extension CoreLocationProvider {
    /// Creates the provider over Core Location. Create it on the main thread, so Core Location
    /// calls its delegate there.
    ///
    /// Here, with the Core Location calls it wires in, rather than in `CoreLocationProvider.swift`:
    /// it needs a device's location services, so it is verified on a device and is outside the
    /// coverage gate with this file (scripts/coverage-exclusions.txt).
    public convenience init() {
        self.init(authorization: SystemLocationAuthorization(), updates: SystemLocation.liveFixes)
    }
}
