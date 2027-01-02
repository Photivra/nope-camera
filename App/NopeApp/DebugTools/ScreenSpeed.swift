#if DEBUG
// Debug-only, for one device check: how the camera screen keeps up while it records, with Camera Body Look on
// and off. It keeps times alone. This file belongs to a test build and isn't merged.

import Foundation
@_spi(NopeInternals) import NopeCore
import QuartzCore
import UIKit

/// How the screen kept up during one recording. Each triple is the median, the 95th percentile and the longest.
struct ScreenSpeed: Codable {
    /// How long it was measured, in seconds.
    var seconds = 0.0
    /// The frames a second the viewfinder drew through the LUT, and those the screen says it showed (none in
    /// the Simulator).
    var previewDrawn = 0.0
    var previewShown: Double?
    /// The time between two of the viewfinder's frames, in milliseconds.
    var previewGap: [Double] = []
    /// How long the video queue and the GPU were busy with one frame, in milliseconds.
    var previewDrawing: [Double] = []
    var previewGraphics: [Double] = []
    /// Frames the viewfinder had no room to draw.
    var previewWithoutDrawable = 0
    /// The screen's refreshes a second as the app's main thread saw them, the time between two, in
    /// milliseconds, and how many came more than half a refresh late.
    var refreshes = 0.0
    var refreshGap: [Double] = []
    var lateRefreshes = 0
    /// The main thread's work from waking to sleeping, in milliseconds, and its share of the time.
    var mainWork: [Double] = []
    var mainShare = 0.0
}

/// Measures ``ScreenSpeed`` from its creation to ``end()``. The display link asks for no more refreshes than the
/// camera screen's own, so it adds little work of its own, the same with the look on and off.
@MainActor
final class ScreenSpeedMeter: NSObject {
    private var link: CADisplayLink?
    private var observers: [CFRunLoopObserver] = []
    private var ticks: [Double] = []
    private var late = 0
    private var work: [Double] = []
    private var woke = 0.0
    private let began = ProcessInfo.processInfo.systemUptime

    override init() {
        super.init()
        PreviewMeter.start()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
        // The first to see the run loop wake and the last to see it sleep, after Core Animation has drawn.
        let first = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.afterWaiting.rawValue, true, CFIndex.min) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.woke = ProcessInfo.processInfo.systemUptime }
        }
        let last = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, CFIndex.max) { [weak self] _, _ in
            MainActor.assumeIsolated {
                guard let self, self.woke > 0 else { return }
                self.work.append((ProcessInfo.processInfo.systemUptime - self.woke) * 1000)
                self.woke = 0
            }
        }
        observers = [first, last].compactMap(\.self)
        for observer in observers { CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes) }
    }

    @objc private func tick(_ link: CADisplayLink) {
        if let last = ticks.last, link.timestamp - last > (link.targetTimestamp - link.timestamp) * 1.5 { late += 1 }
        ticks.append(link.timestamp)
    }

    /// Ends the measurement.
    ///
    /// - Returns: The numbers.
    func end() -> ScreenSpeed {
        link?.invalidate()
        for observer in observers { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes) }
        let counts = PreviewMeter.take()
        var speed = ScreenSpeed()
        speed.seconds = Self.rounded(ProcessInfo.processInfo.systemUptime - began)
        speed.previewDrawn = Self.rounded(Double(counts.times.count) / speed.seconds)
        speed.previewShown = counts.shown.isEmpty ? nil : Self.rounded(Double(counts.shown.count) / speed.seconds)
        speed.previewGap = Self.spread(Self.gaps(counts.shown.isEmpty ? counts.times : counts.shown))
        speed.previewDrawing = Self.spread(counts.drawing)
        speed.previewGraphics = Self.spread(counts.graphics)
        speed.previewWithoutDrawable = counts.withoutDrawable
        speed.refreshes = Self.rounded(Double(ticks.count) / speed.seconds)
        speed.refreshGap = Self.spread(Self.gaps(ticks))
        speed.lateRefreshes = late
        speed.mainWork = Self.spread(work)
        speed.mainShare = Self.rounded(work.reduce(0, +) / 1000 / speed.seconds)
        return speed
    }

    private static func gaps(_ times: [Double]) -> [Double] { zip(times, times.dropFirst()).map { ($1 - $0) * 1000 } }

    private static func rounded(_ value: Double) -> Double { (value * 1000).rounded() / 1000 }

    private static func spread(_ values: [Double]) -> [Double] {
        let sorted = values.sorted()
        guard let longest = sorted.last else { return [] }
        return [sorted[sorted.count / 2], sorted[min(sorted.count - 1, sorted.count * 95 / 100)], longest].map(rounded)
    }
}
#endif
