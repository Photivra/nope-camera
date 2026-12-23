import CoreLocation
import NopeCore

/// The device's location for photo tagging (issue #43), from Core Location.
///
/// Stability: stable since 1.2.
///
/// It implements `LocationProviding`; the rules (ask only when the person turns Location on,
/// follow the location only while the camera runs) are in `LocationTagging`. The decisions made
/// here are tested with fakes: how a Core Location status maps to `LocationAccess`,
/// answering the callers that wait for the prompt, skipping a fix without a valid position, and
/// leaving out an altitude without a valid vertical accuracy. The Core Location calls themselves
/// are in `SystemLocation.swift`, verified on a device (docs/TESTING.md, "File options, pairing, mirroring and location").
///
/// Privacy rule (AGENTS.md, "No network"; docs/PRIVACY.md, "Location"): only "while using the
/// app" access is asked for; there is no background location mode. The location stays on the
/// device and is written only into the person's own photos, and only when their Location switch
/// allows it (`LocationTagging`).
@MainActor
public final class CoreLocationProvider: LocationProviding {
    /// The authorization status and its prompt.
    private let authorization: any LocationAuthorizing

    /// Makes the stream of the device's fixes; updates run only while that stream is read.
    private let updates: @Sendable () -> AsyncStream<LocationFix?>

    /// Callers waiting for the person to answer the location prompt.
    private var waiting: [CheckedContinuation<LocationAccess, Never>] = []

    /// Creates the provider over an authorization and a source of fixes; tests pass fakes.
    ///
    /// - Parameters:
    ///   - authorization: The authorization status and its prompt.
    ///   - updates: Makes the stream of the device's fixes, with `nil` for no location now.
    init(authorization: any LocationAuthorizing, updates: @escaping @Sendable () -> AsyncStream<LocationFix?>) {
        self.authorization = authorization
        self.updates = updates
        authorization.onChange = { [weak self] status in self?.authorizationChanged(status) }
    }

    /// The current access, without asking.
    public func currentAccess() async -> LocationAccess {
        Self.access(authorization.status)
    }

    /// Asks for "while using the app" access if the person hasn't been asked yet.
    ///
    /// Side effects: may show the system location prompt.
    ///
    /// - Returns: The access once the person has answered, or the current access when they were
    ///   asked before.
    public func requestAccess() async -> LocationAccess {
        guard authorization.status == .notDetermined else { return Self.access(authorization.status) }
        return await withCheckedContinuation { continuation in
            waiting.append(continuation)
            authorization.requestWhenInUse()
        }
    }

    /// The device's locations while the stream is iterated. The fixes start only when the stream
    /// is first read and stop when the iterating task is cancelled (AGENTS.md, "Battery").
    ///
    /// - Returns: The locations; a fix without a valid position is skipped.
    public nonisolated func locations() -> AsyncStream<PhotoLocation> {
        let updates = locationUpdates()
        return AsyncStream { continuation in
            let task = Task {
                for await location in updates {
                    if let location { continuation.yield(location) }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// The device's locations as ``locations()`` gives them, and `nil` when Core Location says
    /// that it has no location now, so the one before is forgotten (issue #403).
    ///
    /// - Returns: The locations; a fix without a valid position is skipped.
    public nonisolated func locationUpdates() -> AsyncStream<PhotoLocation?> {
        let updates = updates
        return AsyncStream { continuation in
            let task = Task {
                for await fix in updates() {
                    guard let fix else {
                        continuation.yield(nil)
                        continue
                    }
                    if let location = Self.photoLocation(fix) { continuation.yield(location) }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Answers the callers waiting for the prompt once the person has decided.
    ///
    /// - Parameter status: The new status.
    private func authorizationChanged(_ status: CLAuthorizationStatus) {
        guard status != .notDetermined else { return }
        let callers = waiting
        waiting = []
        for caller in callers { caller.resume(returning: Self.access(status)) }
    }

    /// The access for a Core Location authorization status.
    ///
    /// - Parameter status: The status.
    /// - Returns: The matching access; "always" counts as allowed, though the app never asks for it.
    static func access(_ status: CLAuthorizationStatus) -> LocationAccess {
        switch status {
        case .authorizedWhenInUse, .authorizedAlways: .allowed
        case .denied: .denied
        case .restricted: .restricted
        default: .notDetermined
        }
    }

    /// The oldest reading that may tag a photo, in seconds. Core Location can deliver a reading
    /// it made earlier, and `CLLocation`'s `timestamp` is how an app tells ("the time at which
    /// this location was determined"). Apple names no limit; 60 seconds is this project's choice.
    nonisolated static let maximumFixAge: Double = 60

    /// The photo's location for a fix (`CLLocation` documentation: a negative accuracy means the
    /// value is invalid).
    ///
    /// Privacy and honesty: a reading older than ``maximumFixAge`` is skipped, so a photo is not
    /// tagged with a place the device was at earlier.
    ///
    /// - Parameter fix: The fix.
    /// - Returns: The location, without an altitude when the vertical accuracy is invalid, or
    ///   `nil` when the position itself is invalid or the reading is too old.
    nonisolated static func photoLocation(_ fix: LocationFix) -> PhotoLocation? {
        guard fix.horizontalAccuracy >= 0, fix.age <= maximumFixAge else { return nil }
        return PhotoLocation(
            latitude: fix.latitude, longitude: fix.longitude,
            altitude: fix.verticalAccuracy >= 0 ? fix.altitude : nil)
    }
}

/// The location authorization status and its prompt, behind which Core Location's manager sits
/// (`SystemLocationAuthorization`); tests pass a fake.
@MainActor
protocol LocationAuthorizing: AnyObject {
    /// The current status.
    var status: CLAuthorizationStatus { get }

    /// Called on the main actor each time the status is reported, also when it hasn't changed.
    var onChange: (@MainActor (CLAuthorizationStatus) -> Void)? { get set }

    /// Asks for "while using the app" access. Side effects: may show the system prompt.
    func requestWhenInUse()
}

/// One location reading, as Core Location reports it.
struct LocationFix: Equatable, Sendable {
    /// The latitude in degrees.
    let latitude: Double
    /// The longitude in degrees.
    let longitude: Double
    /// The altitude in meters above sea level.
    let altitude: Double
    /// The horizontal accuracy in meters; negative when the position is invalid.
    let horizontalAccuracy: Double
    /// The vertical accuracy in meters; negative when the altitude is invalid.
    let verticalAccuracy: Double
    /// How old the reading was when it arrived, in seconds: the time from its `CLLocation`
    /// timestamp to its delivery.
    let age: Double

    /// Creates a fix from one Core Location reading.
    ///
    /// - Parameters:
    ///   - latitude: The latitude in degrees.
    ///   - longitude: The longitude in degrees.
    ///   - altitude: The altitude in meters above sea level.
    ///   - horizontalAccuracy: The horizontal accuracy in meters; negative when the position is
    ///     invalid.
    ///   - verticalAccuracy: The vertical accuracy in meters; negative when the altitude is
    ///     invalid.
    ///   - age: How old the reading was when it arrived, in seconds. Defaults to 0, a reading
    ///     made now.
    init(
        latitude: Double,
        longitude: Double,
        altitude: Double,
        horizontalAccuracy: Double,
        verticalAccuracy: Double,
        age: Double = 0
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.horizontalAccuracy = horizontalAccuracy
        self.verticalAccuracy = verticalAccuracy
        self.age = age
    }
}
