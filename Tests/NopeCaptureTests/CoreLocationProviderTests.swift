import CoreLocation
import NopeCore
import Testing

@testable import NopeCapture

/// A fake of Core Location's authorization: a status the test sets, and the prompts asked for.
@MainActor
final class FakeLocationAuthorization: LocationAuthorizing {
    var status: CLAuthorizationStatus
    var onChange: (@MainActor (CLAuthorizationStatus) -> Void)?
    private(set) var prompts = 0

    init(_ status: CLAuthorizationStatus) {
        self.status = status
    }

    func requestWhenInUse() {
        prompts += 1
    }

    /// The person answers the prompt, or the status is reported again.
    func report(_ newStatus: CLAuthorizationStatus) {
        status = newStatus
        onChange?(newStatus)
    }
}

/// The location adapter's decisions (issue #43), with a fake authorization and fixes.
@MainActor
struct CoreLocationProviderTests {
    nonisolated static func fix(horizontal: Double = 5, vertical: Double = 3) -> LocationFix {
        LocationFix(latitude: 47.5, longitude: 8.25, altitude: 410, horizontalAccuracy: horizontal, verticalAccuracy: vertical)
    }

    static func provider(_ authorization: FakeLocationAuthorization, fixes: [LocationFix?] = []) -> CoreLocationProvider {
        CoreLocationProvider(authorization: authorization) {
            AsyncStream { continuation in
                for fix in fixes { continuation.yield(fix) }
                continuation.finish()
            }
        }
    }

    @Test(arguments: [
        (CLAuthorizationStatus.authorizedWhenInUse, LocationAccess.allowed),
        (.authorizedAlways, .allowed),
        (.denied, .denied),
        (.restricted, .restricted),
        (.notDetermined, .notDetermined),
    ])
    func eachStatusMapsToItsAccess(status: CLAuthorizationStatus, access: LocationAccess) async {
        #expect(CoreLocationProvider.access(status) == access)
        #expect(await Self.provider(FakeLocationAuthorization(status)).currentAccess() == access)
    }

    @Test func aPersonAskedBeforeIsNotAskedAgain() async {
        let authorization = FakeLocationAuthorization(.denied)
        #expect(await Self.provider(authorization).requestAccess() == .denied)
        #expect(authorization.prompts == 0)
    }

    @Test func everyCallerWaitingForThePromptGetsTheAnswer() async {
        let authorization = FakeLocationAuthorization(.notDetermined)
        let provider = Self.provider(authorization)
        async let first = provider.requestAccess()
        async let second = provider.requestAccess()
        while authorization.prompts < 2 { await Task.yield() }
        // A report that is still undecided answers nobody.
        authorization.report(.notDetermined)
        authorization.report(.authorizedWhenInUse)
        #expect(await first == .allowed)
        #expect(await second == .allowed)
    }

    @Test func aChangeAfterTheProviderIsGoneIsIgnored() {
        let authorization = FakeLocationAuthorization(.notDetermined)
        _ = Self.provider(authorization)
        authorization.report(.denied)
        #expect(authorization.status == .denied)
    }

    @Test func fixesBecomeLocationsAndInvalidOnesAreLeftOut() async {
        let provider = Self.provider(
            FakeLocationAuthorization(.authorizedWhenInUse),
            fixes: [Self.fix(), Self.fix(horizontal: -1), Self.fix(vertical: -1)])
        var locations: [PhotoLocation] = []
        for await location in provider.locations() { locations.append(location) }
        #expect(locations == [
            PhotoLocation(latitude: 47.5, longitude: 8.25, altitude: 410),
            PhotoLocation(latitude: 47.5, longitude: 8.25, altitude: nil),
        ])
    }

    /// Core Location saying that it has no location is passed on, so the one before is forgotten;
    /// the plain list of locations leaves it out.
    @Test func noLocationIsPassedOn() async {
        let provider = Self.provider(FakeLocationAuthorization(.authorizedWhenInUse), fixes: [Self.fix(), nil, Self.fix()])
        let place = PhotoLocation(latitude: 47.5, longitude: 8.25, altitude: 410)
        var updates: [PhotoLocation?] = []
        for await update in provider.locationUpdates() { updates.append(update) }
        #expect(updates == [place, nil, place])
        var locations: [PhotoLocation] = []
        for await location in provider.locations() { locations.append(location) }
        #expect(locations == [place, place])
    }

    /// A reading Core Location made earlier doesn't tag a photo: the limit itself still does.
    @Test func aFixOlderThanTheLimitIsSkipped() {
        func fix(age: Double) -> LocationFix {
            LocationFix(
                latitude: 47.5, longitude: 8.25, altitude: 410, horizontalAccuracy: 5, verticalAccuracy: 3, age: age)
        }
        let location = PhotoLocation(latitude: 47.5, longitude: 8.25, altitude: 410)
        #expect(Self.fix().age == 0)
        #expect(CoreLocationProvider.photoLocation(fix(age: 0)) == location)
        #expect(CoreLocationProvider.photoLocation(fix(age: CoreLocationProvider.maximumFixAge)) == location)
        #expect(CoreLocationProvider.photoLocation(fix(age: CoreLocationProvider.maximumFixAge + 1)) == nil)
        #expect(CoreLocationProvider.photoLocation(fix(age: 86_400)) == nil)
        // A timestamp slightly ahead of the clock is a reading made now.
        #expect(CoreLocationProvider.photoLocation(fix(age: -0.5)) == location)
    }

    @Test func fixesStartOnlyWhenReadAndStopWhenTheReaderIsCancelled() async {
        let started = CallCounter()
        let stopped = CallCounter()
        let provider = CoreLocationProvider(authorization: FakeLocationAuthorization(.authorizedWhenInUse)) {
            started.add()
            return AsyncStream { continuation in
                continuation.yield(Self.fix())
                continuation.onTermination = { _ in stopped.add() }
            }
        }
        let stream = provider.locations()
        #expect(started.value == 0)
        let reader = Task {
            for await _ in stream {}
        }
        while started.value == 0 { await Task.yield() }
        reader.cancel()
        await reader.value
        while stopped.value == 0 { await Task.yield() }
        #expect(stopped.value == 1)
    }
}

/// A thread-safe count, for callbacks on any thread.
final class CallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.withLock { count }
    }

    func add() {
        lock.withLock { count += 1 }
    }
}

/// The provider over Core Location can be made; its calls are verified on a device.
@MainActor
struct SystemLocationProviderTests {
    @Test func theSystemProviderCanBeMade() {
        _ = CoreLocationProvider()
    }
}
