import Foundation
import NopeCore
import Testing

@_spi(NopeInternals) @testable import NopeCapture

/// A fake device motion: available or not, records the interval and the stop, and sends the
/// readings a test gives it.
final class FakeDeviceMotion: DeviceMotionProviding, @unchecked Sendable {
    let isAvailable: Bool
    private let lock = NSLock()
    private var handler: (@Sendable (GravityVector) -> Void)?
    private var interval: Double?
    private var stops = 0

    init(isAvailable: Bool) {
        self.isAvailable = isAvailable
    }

    var startedInterval: Double? {
        lock.withLock { interval }
    }

    var stopCount: Int {
        lock.withLock { stops }
    }

    func start(interval: Double, handler: @escaping @Sendable (GravityVector) -> Void) {
        lock.withLock {
            self.interval = interval
            self.handler = handler
        }
    }

    func stop() {
        lock.withLock { stops += 1 }
    }

    func send(_ reading: GravityVector) {
        lock.withLock { handler }?(reading)
    }
}

/// The level's motion source (issue #40), with a fake device motion.
struct MotionGravitySourceTests {
    @Test func readingsArriveAtTheAppsIntervalAndStopWithTheStream() async {
        let motion = FakeDeviceMotion(isAvailable: true)
        let source = MotionGravitySource(updateInterval: 1.0 / 20.0, makeMotion: { motion })
        var iterator: AsyncStream<GravityVector>.Iterator? = source.gravityUpdates().makeAsyncIterator()
        #expect(motion.startedInterval == 1.0 / 20.0)
        #expect(source.updateInterval == 0.05)
        motion.send(GravityVector(x: 0, y: -1, z: 0))
        #expect(await iterator?.next() == GravityVector(x: 0, y: -1, z: 0))
        #expect(motion.stopCount == 0)
        iterator = nil
        #expect(motion.stopCount == 1)
    }

    @Test func theStreamEndsAtOnceWithoutDeviceMotion() async {
        let motion = FakeDeviceMotion(isAvailable: false)
        var readings = 0
        for await _ in MotionGravitySource(updateInterval: 0.05, makeMotion: { motion }).gravityUpdates() { readings += 1 }
        #expect(readings == 0)
        #expect(motion.startedInterval == nil)
        #expect(motion.stopCount == 0)
    }

    @Test func anotherIntervalReachesTheDeviceMotion() async {
        let motion = FakeDeviceMotion(isAvailable: true)
        let source = MotionGravitySource(updateInterval: 0.5, makeMotion: { motion })
        var iterator: AsyncStream<GravityVector>.Iterator? = source.gravityUpdates().makeAsyncIterator()
        #expect(motion.startedInterval == 0.5)
        iterator = nil
        #expect(motion.stopCount == 1)
        _ = iterator
    }

    @Test func theSystemSourceCanBeMade() {
        #expect(MotionGravitySource(updateInterval: 0.25).updateInterval == 0.25)
    }
}
