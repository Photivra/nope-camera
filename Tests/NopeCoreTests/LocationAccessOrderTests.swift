import Testing

@testable import NopeCore

/// ``LocationTagging/access`` when reads of it finish in another order than they started
/// (issue #339).
@MainActor
struct LocationAccessOrderTests {
    /// An access read that started first and finishes last doesn't replace the answer of the
    /// request made after it: the declined request's answer stays.
    @Test func anOlderReadFinishingLastDoesntReplaceANewerAnswer() async {
        let provider = OrderedLocationProvider()
        let tagging = LocationTagging(provider: provider)
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let refresh = Task { await tagging.refreshAccess() }
        await provider.waitForReads(1)
        #expect(await tagging.turnOn(in: settings) == false)
        #expect(tagging.access == .denied)
        await provider.answerReads(with: .notDetermined)
        await refresh.value
        #expect(tagging.access == .denied)
    }

    /// A read that started after the request still replaces its answer, as when the app comes
    /// back from Settings.
    @Test func aNewerReadReplacesAnOlderAnswer() async {
        let provider = OrderedLocationProvider()
        let tagging = LocationTagging(provider: provider)
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(await tagging.turnOn(in: settings) == false)
        #expect(tagging.access == .denied)
        let refresh = Task { await tagging.refreshAccess() }
        await provider.waitForReads(1)
        await provider.answerReads(with: .allowed)
        await refresh.value
        #expect(tagging.access == .allowed)
    }
}

/// A location service whose reads of the current access wait until the test answers them, and
/// whose request declines at once.
actor OrderedLocationProvider: LocationProviding {
    /// The reads waiting for an answer.
    private var reads: [CheckedContinuation<LocationAccess, Never>] = []

    /// Waits for reads to arrive.
    private var readWaiters: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []

    /// Waits until `count` reads are waiting.
    func waitForReads(_ count: Int) async {
        if reads.count >= count { return }
        await withCheckedContinuation { readWaiters.append((count, $0)) }
    }

    /// Answers every waiting read.
    func answerReads(with access: LocationAccess) {
        for read in reads { read.resume(returning: access) }
        reads = []
    }

    func currentAccess() async -> LocationAccess {
        await withCheckedContinuation { continuation in
            reads.append(continuation)
            let ready = readWaiters.filter { $0.count <= reads.count }
            readWaiters.removeAll { $0.count <= reads.count }
            for waiter in ready { waiter.continuation.resume() }
        }
    }

    func requestAccess() async -> LocationAccess {
        .denied
    }

    nonisolated func locations() -> AsyncStream<PhotoLocation> {
        AsyncStream { $0.finish() }
    }
}
