import NopeCore
import Testing

@testable import NopeCapture

/// The photo requests the session queue holds back while another RAW request is in flight without
/// responsive capture (``HeldCaptures``; issue 29 of the 1.1 device findings). A fake session runs
/// the same steps as `SystemCaptureHardware.startCapture`: the camera check first, then the hold,
/// then the request; a request in flight that ends, or a teardown, runs every held request again.
struct HeldCapturesTests {
    /// A session queue with the steps of `SystemCaptureHardware` around ``HeldCaptures``, and no
    /// camera.
    final class FakeSession {
        /// Whether the session runs with the plan's camera attached.
        var isRunning = true
        /// The output's `isResponsiveCaptureEnabled`.
        var responsiveCaptureOn = false
        /// The requests in flight, by name, oldest first.
        var inFlight: [String] = []
        /// Every request started, by name, in order.
        var started: [String] = []
        /// Every request that ended with `CaptureError.notRunning`, by name.
        var notRunning: [String] = []
        /// The held requests.
        var held = HeldCaptures()

        /// Starts a request, or holds it, or ends it with `notRunning`, as `startCapture` does.
        func startCapture(_ name: String, plan: PhotoSettingsPlan) {
            guard isRunning else {
                notRunning.append(name)
                return
            }
            let isHeld = held.hold(
                { self.startCapture(name, plan: plan) }, inFlight: inFlight.count,
                responsiveCaptureOn: responsiveCaptureOn, plan: plan)
            guard !isHeld else { return }
            inFlight.append(name)
            started.append(name)
        }

        /// The oldest request in flight ends: its delegate is removed, then the held requests run.
        func finishOldest() {
            inFlight.removeFirst()
            held.takeAll().forEach { $0() }
        }

        /// The session is torn down: the held requests run and find no camera.
        func tearDown() {
            isRunning = false
            held.takeAll().forEach { $0() }
        }
    }

    static func raw() throws -> PhotoSettingsPlan {
        try #require(CapturePolicy.photoSettings(for: .bayerRAW(pixelFormat: "bgg4"), options: TestConfiguration.capture))
    }

    @Test func aHeldRequestStartsWhenTheOneInFlightEnds() throws {
        let session = FakeSession()
        session.startCapture("first", plan: try Self.raw())
        session.startCapture("second", plan: try Self.raw())
        #expect(session.started == ["first"])
        #expect(session.held.count == 1)
        session.finishOldest()
        #expect(session.started == ["first", "second"])
        #expect(session.held.count == 0)
    }

    @Test func twoHeldRequestsStartOneAfterAnother() throws {
        let session = FakeSession()
        for name in ["first", "second", "third"] { session.startCapture(name, plan: try Self.raw()) }
        #expect(session.started == ["first"])
        #expect(session.held.count == 2)
        session.finishOldest()
        #expect(session.started == ["first", "second"], "the third is held again behind the second")
        #expect(session.held.count == 1)
        session.finishOldest()
        #expect(session.started == ["first", "second", "third"])
        #expect(session.inFlight == ["third"])
        #expect(session.held.count == 0)
    }

    @Test func aTeardownEndsAHeldRequestWithNotRunning() throws {
        let session = FakeSession()
        session.startCapture("first", plan: try Self.raw())
        session.startCapture("second", plan: try Self.raw())
        session.tearDown()
        #expect(session.notRunning == ["second"])
        #expect(session.started == ["first"])
        #expect(session.held.count == 0)
    }

    @Test func nothingIsHeldWithResponsiveCaptureOrForTheProcessedFallback() throws {
        let responsive = FakeSession()
        responsive.responsiveCaptureOn = true
        responsive.startCapture("first", plan: try Self.raw())
        responsive.startCapture("second", plan: try Self.raw())
        #expect(responsive.started == ["first", "second"])
        #expect(responsive.held.count == 0)

        let processed = FakeSession()
        let plan = try #require(CapturePolicy.photoSettings(for: .processedFallback(.jpeg), options: TestConfiguration.capture))
        processed.startCapture("first", plan: plan)
        processed.startCapture("second", plan: plan)
        #expect(processed.started == ["first", "second"])
        #expect(processed.held.count == 0)
    }

    @Test func takingFromAnEmptyListRunsNothing() {
        var held = HeldCaptures()
        #expect(held.takeAll().isEmpty)
    }
}
