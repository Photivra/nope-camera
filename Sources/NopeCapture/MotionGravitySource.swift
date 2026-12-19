import NopeCore

/// The level's gravity readings from Core Motion's device motion, for the level (issue #40).
///
/// Device motion needs no permission prompt. Updates run only while a stream from
/// ``gravityUpdates()`` is read, that is while the level is shown, at ``updateInterval``, and stop
/// when the stream ends (AGENTS.md, "Battery"). The Core Motion calls are in
/// `SystemDeviceMotion.swift`, verified on a device.
///
/// Privacy rule: the readings are used on screen only; never written to a photo, stored or logged.
public struct MotionGravitySource: GravitySource {
    /// The time between two readings, in seconds: 20 a second, smooth enough for a level that
    /// follows the hand without drawing more often than the screen needs.
    public static let updateInterval = 1.0 / 20.0

    /// Makes the device motion of one stream.
    private let makeMotion: @Sendable () -> any DeviceMotionProviding

    /// Creates the source over Core Motion.
    public init() {
        self.init(makeMotion: SystemDeviceMotion.init)
    }

    /// Creates the source over a device motion; tests pass a fake.
    ///
    /// - Parameter makeMotion: Makes the device motion of one stream.
    init(makeMotion: @escaping @Sendable () -> any DeviceMotionProviding) {
        self.makeMotion = makeMotion
    }

    /// Starts device motion updates and returns their gravity vectors.
    ///
    /// - Returns: The readings; the stream ends at once on a device without device motion.
    public func gravityUpdates() -> AsyncStream<GravityVector> {
        AsyncStream { continuation in
            let motion = makeMotion()
            guard motion.isAvailable else {
                continuation.finish()
                return
            }
            motion.start(interval: Self.updateInterval) { continuation.yield($0) }
            continuation.onTermination = { _ in motion.stop() }
        }
    }
}

/// Device motion's gravity readings for one stream, behind which Core Motion sits
/// (`SystemDeviceMotion`); tests pass a fake.
protocol DeviceMotionProviding: Sendable {
    /// Whether the device has device motion.
    var isAvailable: Bool { get }

    /// Starts updates.
    ///
    /// - Parameters:
    ///   - interval: The time between two readings, in seconds.
    ///   - handler: Gets each gravity reading, on any thread.
    func start(interval: Double, handler: @escaping @Sendable (GravityVector) -> Void)

    /// Stops the updates.
    func stop()
}
