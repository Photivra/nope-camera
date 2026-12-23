import Foundation
import Observation

/// Whether the app may use the device's location.
///
/// Stability: stable since 1.2.
public enum LocationAccess: Equatable, Sendable {
    /// The person hasn't been asked yet.
    case notDetermined
    /// The person declined, or turned location off for the app or for the whole device.
    case denied
    /// A restriction, such as Screen Time or a device profile, doesn't allow it.
    case restricted
    /// Allowed while the app is in use.
    case allowed

    /// Whether a location can be read.
    public var isAllowed: Bool {
        self == .allowed
    }
}

/// The device's location service, behind a protocol so ``LocationTagging`` is tested with a
/// fake. The app implements it with Core Location.
///
/// Stability: stable since 1.2.
///
/// Privacy rule (issue #43; AGENTS.md, "No network"): the location is read on the device and
/// written only into the person's own photos. Nothing is sent anywhere, and only "while using
/// the app" access is ever asked for.
public protocol LocationProviding: Sendable {
    /// The current access, without asking.
    func currentAccess() async -> LocationAccess

    /// Asks for "while using the app" access if the person hasn't been asked yet, and returns
    /// the access afterwards.
    ///
    /// Side effects: may show the system location prompt (the localized
    /// `NSLocationWhenInUseUsageDescription`).
    func requestAccess() async -> LocationAccess

    /// The device's locations, as they arrive. Updates run only while the sequence is iterated
    /// and stop as soon as the iterating task is cancelled (AGENTS.md, "Battery").
    func locations() -> AsyncStream<PhotoLocation>

    /// The device's locations as ``locations()`` gives them, and `nil` when the service says that
    /// it has no location now, so ``LocationTagging`` forgets the one before (issue #403). A
    /// service that has nothing to say because the device stands still sends nothing.
    ///
    /// Defaults to ``locations()``, which never says so.
    func locationUpdates() -> AsyncStream<PhotoLocation?>
}

extension LocationProviding {
    /// ``locations()``, for a service that never says that it has no location.
    public func locationUpdates() -> AsyncStream<PhotoLocation?> {
        let locations = locations()
        return AsyncStream { continuation in
            let task = Task {
                for await location in locations { continuation.yield(location) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Location tagging for photos (issue #43): asks for access when the person turns Location on,
/// follows the location only while the camera is running, and gives each photo the latest one.
///
/// Stability: stable since 1.2.
///
/// The rules live here, so any interface only calls these methods:
///
/// - Location is off by default (``MetadataItem/location``). ``turnOn(in:)`` asks for access
///   first and turns the switch on only if access is allowed.
/// - Location updates run only while the switch is on, access is allowed and the camera is
///   running (``update(isOn:cameraIsRunning:)``). They stop otherwise, and the last location is
///   forgotten, so a photo never gets a location from an earlier session.
/// - The last location is forgotten too when the service says that it has none, and when its
///   updates end by themselves. Ended updates are started again after a pause, a limited number
///   of times (issue #403).
/// - The last location doesn't expire while updates run: Core Location sends no updates while the
///   device stands still ("Discover streamlined location updates", WWDC23, automatic pause), and
///   the location is still right then.
/// - A photo taken before the first location arrives is saved without a location.
///
/// ```swift
/// let tagging = LocationTagging(provider: provider)
/// await tagging.turnOn(in: settings)
/// await tagging.update(isOn: settings.metadata.isOn(.location), cameraIsRunning: true)
/// model.location = tagging
/// ```
@MainActor
@Observable
public final class LocationTagging {
    /// Whether the app may use the location, as last read.
    public private(set) var access: LocationAccess = .notDetermined

    /// The latest location while updates run, or `nil`.
    public private(set) var latestLocation: PhotoLocation?

    /// Whether location updates are running.
    public var isUpdating: Bool {
        updates != nil
    }

    /// The location service.
    private let provider: any LocationProviding

    /// The task that reads location updates, while they run.
    private var updates: Task<Void, Never>?

    /// The pause before ended updates are started again, in seconds. This project's choice.
    static let restartPauseSeconds: Double = 5

    /// How many times updates may end in a row without giving a location before they are left
    /// ended, so a service that always ends isn't asked again and again (AGENTS.md, "Battery").
    /// The next ``update(isOn:cameraIsRunning:)`` starts them again. This project's choice.
    static let emptyRunLimit = 3

    /// Waits for the pause before a restart. Tests replace it.
    @ObservationIgnored var clock = NopeClock.system

    /// The reads of ``access`` started so far, each numbered.
    private var accessReadsStarted = 0

    /// The number of the newest read whose answer ``access`` holds.
    private var newestAccessRead = 0

    /// Creates location tagging with no updates running.
    ///
    /// - Parameter provider: The device's location service, or a fake in tests.
    public init(provider: any LocationProviding) {
        self.provider = provider
    }

    /// Reads the current access again, for example when the app comes back from Settings.
    public func refreshAccess() async {
        let read = startAccessRead()
        finish(read, with: await provider.currentAccess())
    }

    /// Turns the Location switch on, after asking for access.
    ///
    /// Side effects: may show the system location prompt. Saves the switch through `settings`.
    ///
    /// - Parameter settings: The settings to change.
    /// - Returns: `true` if Location is now on; `false` if access isn't allowed, in which case
    ///   the switch stays off and an interface explains how to allow it (``access``).
    @discardableResult
    public func turnOn(in settings: NopeSettings) async -> Bool {
        let read = startAccessRead()
        finish(read, with: await provider.requestAccess())
        guard access.isAllowed else { return false }
        settings.setMetadataItem(.location, isIncluded: true)
        return true
    }

    /// Starts or stops location updates to match the camera and the switch.
    ///
    /// Call it whenever either changes. Updates run only when `isOn`, `cameraIsRunning` and
    /// access is allowed; otherwise they stop and ``latestLocation`` is cleared.
    ///
    /// - Parameters:
    ///   - isOn: Whether the Location switch is on.
    ///   - cameraIsRunning: Whether the camera session is running.
    public func update(isOn: Bool, cameraIsRunning: Bool) async {
        guard isOn && cameraIsRunning else {
            stop()
            return
        }
        let read = startAccessRead()
        finish(read, with: await provider.currentAccess())
        // A newer call may have replaced this one while it waited (a cancelled SwiftUI task).
        guard !Task.isCancelled, access.isAllowed else {
            stop()
            return
        }
        guard updates == nil else { return }
        updates = Task { [weak self, provider, clock] in
            var emptyRuns = 0
            while emptyRuns < Self.emptyRunLimit {
                emptyRuns += 1
                for await location in provider.locationUpdates() {
                    // Stopped while this one was on its way: it isn't kept.
                    guard !Task.isCancelled else { return }
                    if location != nil { emptyRuns = 0 }
                    self?.latestLocation = location
                }
                guard !Task.isCancelled else { return }
                // Ended by itself: nothing would replace the last location any more.
                self?.latestLocation = nil
                guard await self?.isStillAllowed() == true,
                    (try? await clock.sleep(seconds: Self.restartPauseSeconds)) != nil
                else { break }
            }
            // A stopped task has been replaced or forgotten already.
            if !Task.isCancelled { self?.updates = nil }
        }
    }

    /// Reads the access again after updates ended by themselves, which they may have because it
    /// was taken away.
    ///
    /// - Returns: Whether a location can still be read.
    private func isStillAllowed() async -> Bool {
        let read = startAccessRead()
        finish(read, with: await provider.currentAccess())
        return access.isAllowed
    }

    /// The location to write into a photo taken now.
    ///
    /// - Parameter isOn: Whether the Location switch is on.
    /// - Returns: The latest location when the switch is on and updates run; otherwise `nil`.
    public func location(isOn: Bool) -> PhotoLocation? {
        isOn ? latestLocation : nil
    }

    /// Numbers a read of the access about to start.
    ///
    /// - Returns: The read's number.
    private func startAccessRead() -> Int {
        accessReadsStarted += 1
        return accessReadsStarted
    }

    /// Keeps a read's answer unless a read started after it has already answered.
    ///
    /// The reads wait on the location service, and they can finish in another order than they
    /// started: in a UI test (issue #339) the access read as Details in Each File opened
    /// finished after the request the Location switch made, and its older "not asked" replaced
    /// the newer "declined", so the note on how to allow location access didn't show.
    ///
    /// - Parameters:
    ///   - read: The read's number, from ``startAccessRead()``.
    ///   - answer: The access it read.
    private func finish(_ read: Int, with answer: LocationAccess) {
        guard read > newestAccessRead else { return }
        newestAccessRead = read
        access = answer
    }

    /// Stops location updates and forgets the last location.
    private func stop() {
        updates?.cancel()
        updates = nil
        latestLocation = nil
    }
}
