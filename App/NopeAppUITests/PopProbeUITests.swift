import XCTest

/// Temporary diagnosis for issue #422; not for merging.
extension NopeAppUITests {
    private final class Load: @unchecked Sendable {
        private let lock = NSLock()
        private var stopped = false
        var isStopped: Bool { lock.withLock { stopped } }
        func stop() { lock.withLock { stopped = true } }
        func start(_ count: Int) {
            for _ in 0..<count {
                let thread = Thread { [self] in
                    var value = 1.0
                    while !isStopped { for step in 1...200_000 { value = (value + Double(step)).squareRoot() } }
                    if value < 0 { print(value) }
                }
                thread.qualityOfService = .userInteractive
                thread.start()
            }
        }
    }

    @MainActor
    private func probeSwipes(_ name: String, threads: Int, count: Int, arguments: [String]) {
        let path = "/tmp/nope-pop-probe.log"
        try? FileManager.default.removeItem(atPath: path)
        let app = launch("allow", extraArguments: ["-NopePopProbe"] + arguments)
        allowCamera(app)
        takeComparisonShot(app)
        _ = waitForPictures(app)
        let compareBar = app.navigationBars["Compare"], detailsBar = app.navigationBars["Details"]
        settle()
        let load = Load()
        load.start(threads)
        defer { load.stop() }
        var misses = 0, swipes = 0, read = 0
        for index in 0..<count {
            compareBar.buttons["Details"].tap()
            guard detailsBar.appears(timeout: 10) else { NSLog("PROBE %@ %d: no Details", name, index); continue }
            if index % 2 == 0 { settle() }
            let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
            edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
            swipes += 1
            let missed = !compareBar.appears(timeout: 3) || detailsBar.exists
            if missed { misses += 1 }
            _ = XCTWaiter().wait(for: [expectation(description: "flush")], timeout: 0.7)
            let text = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
            let lines = text.split(separator: "\n")
            NSLog("PROBE %@ %d: %@", name, index, missed ? "MISS" : "back")
            // All of a miss, and of the first swipes to compare it with; else how it ended.
            for line in lines.dropFirst(read) where missed || index < 4 || line.contains("ended:") || line.contains("gap") {
                NSLog("PROBELOG %@ %d %@", name, index, String(line))
            }
            read = lines.count
            if missed, detailsBar.exists { detailsBar.buttons["BackButton"].tap(); _ = compareBar.appears(timeout: 5) }
        }
        NSLog("PROBETOTAL %@ threads %d: %d misses of %d", name, threads, misses, swipes)
        app.terminate()
    }

    @MainActor func testPopProbeIdle() throws {
        probeSwipes("white", threads: 0, count: 60, arguments: Self.theme("white"))
    }
    @MainActor func testPopProbeLoad4() throws {
        probeSwipes("white", threads: 4, count: 60, arguments: Self.theme("white"))
    }
    @MainActor func testPopProbeLoad12() throws {
        probeSwipes("white", threads: 12, count: 60, arguments: Self.theme("white"))
    }
}
