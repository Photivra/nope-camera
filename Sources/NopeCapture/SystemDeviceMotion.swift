import CoreMotion
import NopeCore

/// One stream's Core Motion manager (`CMMotionManager` device motion) and the queue its updates
/// arrive on, for ``MotionGravitySource``.
///
/// Excluded from the coverage gate (scripts/coverage-exclusions.txt): the Simulator has no motion
/// sensors. Verified on a device.
///
/// `@unchecked Sendable`: the manager is started once when the stream is made and stopped once,
/// on its own serial update queue, when the stream ends.
final class SystemDeviceMotion: DeviceMotionProviding, @unchecked Sendable {
    /// The motion manager.
    private let manager = CMMotionManager()

    /// The serial queue updates arrive on.
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        return queue
    }()

    /// Creates the provider. Motion updates start only when a stream asks for them.
    init() {}

    /// Whether the device has device motion.
    var isAvailable: Bool {
        manager.isDeviceMotionAvailable
    }

    /// Starts device motion updates; an update without a reading is skipped.
    ///
    /// - Parameters:
    ///   - interval: The time between two readings, in seconds.
    ///   - handler: Gets each gravity reading, on the update queue.
    func start(interval: Double, handler: @escaping @Sendable (GravityVector) -> Void) {
        manager.deviceMotionUpdateInterval = interval
        manager.startDeviceMotionUpdates(to: queue) { motion, _ in
            guard let gravity = motion?.gravity else { return }
            handler(GravityVector(x: gravity.x, y: gravity.y, z: gravity.z))
        }
    }

    /// Stops the updates, on the update queue.
    func stop() {
        queue.addOperation { self.manager.stopDeviceMotionUpdates() }
    }
}

extension MotionGravitySource {
    /// Creates the source over Core Motion.
    ///
    /// Here, with the Core Motion calls it wires in, rather than in `MotionGravitySource.swift`: it
    /// needs motion sensors, so it is verified on a device and is outside the coverage gate with
    /// this file (scripts/coverage-exclusions.txt).
    ///
    /// - Parameter updateInterval: The time between two readings, in seconds (decision 211, item
    ///   A19). Required: the package has no default. Core Motion takes it as
    ///   `CMMotionManager.deviceMotionUpdateInterval`.
    public init(updateInterval: Double) {
        self.init(updateInterval: updateInterval, makeMotion: SystemDeviceMotion.init)
    }
}
