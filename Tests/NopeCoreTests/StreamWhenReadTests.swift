import Foundation
import Testing

@testable @_spi(NopeInternals) import NopeCore

/// A stream that starts its source only when it is read.
@Suite(.timeLimit(.minutes(1)))
struct StreamWhenReadTests {
    /// Counts how often the source was made and ended.
    private final class Source: Sendable {
        let made = Counter(), ended = Counter()

        /// The numbers from 1 to 4, left open unless `finishes`.
        func stream(finishes: Bool) -> AsyncStream<Int> {
            made.add()
            return AsyncStream { continuation in
                continuation.onTermination = { _ in self.ended.add() }
                for number in 1...4 { continuation.yield(number) }
                if finishes { continuation.finish() }
            }
        }
    }

    /// A count changed on any thread.
    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        var value: Int { lock.withLock { count } }
        func add() { lock.withLock { count += 1 } }
    }

    @Test func theSourceIsMadeOnceAtTheFirstRead() async {
        let source = Source()
        let stream = AsyncStream<String>.whenRead({ source.stream(finishes: true) }) { $0.isMultiple(of: 2) ? "\($0)" : nil }
        // Time enough for a task to start it.
        for _ in 0..<1000 { await Task.yield() }
        #expect(source.made.value == 0)
        var read: [String] = []
        for await element in stream { read.append(element) }
        #expect(read == ["2", "4"] && source.made.value == 1)
    }

    @Test func cancellingTheReaderEndsTheSource() async {
        let source = Source()
        let stream = AsyncStream<Int>.whenRead({ source.stream(finishes: false) }) { $0 }
        let reader = Task {
            var count = 0
            for await _ in stream { count += 1 }
            return count
        }
        await waitUntil { source.made.value == 1 }
        reader.cancel()
        #expect(await reader.value <= 4)
        await waitUntil { source.ended.value == 1 }
        #expect(source.ended.value == 1)
    }

    @Test func leavingTheLoopEndsTheSource() async {
        let source = Source()
        func readOne() async {
            for await _ in AsyncStream<Int>.whenRead({ source.stream(finishes: false) }, { $0 }) { break }
        }
        await readOne()
        await waitUntil { source.ended.value == 1 }
        #expect(source.made.value == 1 && source.ended.value == 1)
    }

    /// The default of a provider that only has `locations()` starts nothing either.
    @Test func aProvidersDefaultUpdatesStartWhenRead() async {
        struct Provider: LocationProviding {
            let source: Source
            func currentAccess() async -> LocationAccess { .allowed }
            func requestAccess() async -> LocationAccess { .allowed }
            func locations() -> AsyncStream<PhotoLocation> {
                .whenRead({ source.stream(finishes: true) }) { PhotoLocation(latitude: Double($0), longitude: 0, altitude: nil) }
            }
        }
        let source = Source()
        let updates = Provider(source: source).locationUpdates()
        for _ in 0..<1000 { await Task.yield() }
        #expect(source.made.value == 0)
        var latitudes: [Double?] = []
        for await location in updates { latitudes.append(location?.latitude) }
        #expect(latitudes == [1, 2, 3, 4])
    }
}
