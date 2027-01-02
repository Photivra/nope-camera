#if DEBUG
// Debug-only, for one device check: how long the main thread is busy when the camera screen changes, with Camera
// Body Look on and off. It takes no photo and records nothing, keeps times alone, and puts the settings back.
// This file belongs to a test build and isn't merged.

import Darwin
import Foundation
@_spi(NopeInternals) import NopeCore
import NopeUI
import QuartzCore
import SwiftUI
import UIKit

/// The speed test's launch arguments, and what has to happen before the camera screen is made.
///
/// `-NopeLookSpeedTest` runs the whole test. `-NopeLookSpeedTestStart` measures this start alone, and with
/// `-NopeLookSpeedTestFlat` with the look off. `-NopeLookSpeedTestRun <word>` is copied into the report, so that
/// a report from before isn't taken for this run's. Everything is in `Documents/LookSpeedTest`: `report.json`,
/// and `start.json` or `start-flat.json` for a start alone.
@MainActor
enum LookSpeedLaunch {
    private static let arguments = ProcessInfo.processInfo.arguments
    static let isStartAlone = arguments.contains("-NopeLookSpeedTestStart")
    static let isFlat = arguments.contains("-NopeLookSpeedTestFlat")
    static let isRequested = arguments.contains("-NopeLookSpeedTest") || isStartAlone
    static let run = UserDefaults.standard.string(forKey: "NopeLookSpeedTestRun") ?? ""

    static let folder = URL.documentsDirectory.appending(path: "LookSpeedTest", directoryHint: .isDirectory)
    static let report = folder.appending(path: isStartAlone ? (isFlat ? "start-flat.json" : "start.json") : "report.json")
    /// The person's settings while the test runs, so that the next start puts them back should the test be cut off.
    private static let kept = folder.appending(path: "settings-before.json")
    /// Where the app was installed at its last start: every install gives it another place.
    private static let place = folder.appending(path: "installed-at.txt")

    private(set) static var isFirstStartAfterInstalling = false
    private(set) static var meter: LookSpeedMeter?
    private(set) static var before: NopeSettingsSnapshot?

    /// Puts back settings a test cut off left changed, notes this start, and for a test chooses its look.
    static func prepare(_ settings: NopeSettings) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: kept), let snapshot = try? JSONDecoder().decode(NopeSettingsSnapshot.self, from: data) {
            settings.apply(snapshot)
            try? FileManager.default.removeItem(at: kept)
        }
        let path = Bundle.main.bundlePath
        isFirstStartAfterInstalling = (try? String(contentsOf: place, encoding: .utf8)) != path
        try? Data(path.utf8).write(to: place, options: .atomic)
        guard isRequested, let snapshot = try? settings.makeSnapshot(), let data = try? JSONEncoder().encode(snapshot),
            (try? data.write(to: kept, options: .atomic)) != nil
        else { return }
        before = snapshot
        meter = LookSpeedMeter()
        settings.setUsesCameraBodyLook(!isFlat)
    }

    /// Puts the settings back.
    ///
    /// - Returns: Whether the stored settings are those from before.
    static func restore(_ settings: NopeSettings) -> Bool {
        guard let before, settings.apply(before) else { return false }
        try? FileManager.default.removeItem(at: kept)
        return isRestored(settings)
    }

    /// Whether the stored settings are those from before.
    static func isRestored(_ settings: NopeSettings) -> Bool {
        guard let old = before?.storedValues(), let now = try? settings.makeSnapshot().storedValues() else { return false }
        return NSDictionary(dictionary: old).isEqual(to: now)
    }

    /// When this process was started, in seconds since the device started.
    static let processStart: Double = {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0 else { return 0 }
        let began = info.kp_proc.p_starttime
        let age = Date.now.timeIntervalSince1970 - Double(began.tv_sec) - Double(began.tv_usec) / 1_000_000
        return ProcessInfo.processInfo.systemUptime - age
    }()
}

/// Notes each stretch the main thread is busy, from waking to sleeping after Core Animation has drawn, and the
/// screen's refreshes the main thread missed.
@MainActor
final class LookSpeedMeter: NSObject {
    /// A stretch: when it began, in seconds since the device started, and how long it was, in milliseconds.
    private(set) var stretches: [(start: Double, length: Double)] = []
    /// Refreshes that came late: when, and how many were missed.
    private(set) var missed: [(time: Double, count: Int)] = []
    /// The next time the main thread sleeps, this is called once with the time.
    var atNextSleep: ((Double) -> Void)?
    private var woke = ProcessInfo.processInfo.systemUptime
    private var lastTick = 0.0
    private var link: CADisplayLink?

    override init() {
        super.init()
        let first = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.afterWaiting.rawValue, true, CFIndex.min) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.woke = ProcessInfo.processInfo.systemUptime }
        }
        let last = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, CFIndex.max) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.sleeps() }
        }
        for observer in [first, last].compactMap(\.self) { CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes) }
    }

    private func sleeps() {
        guard woke > 0 else { return }
        let now = ProcessInfo.processInfo.systemUptime
        stretches.append((woke, (now - woke) * 1000))
        woke = 0
        let call = atNextSleep
        atNextSleep = nil
        call?(now)
    }

    /// Starts watching the refreshes, at no more than the camera screen's own rate.
    func watchRefreshes() {
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// Stops watching the refreshes.
    func stop() { link?.invalidate() }

    @objc private func tick(_ link: CADisplayLink) {
        let gap = link.timestamp - lastTick, usual = link.targetTimestamp - link.timestamp
        if lastTick > 0, usual > 0, gap > usual * 1.5 { missed.append((link.timestamp, Int((gap / usual).rounded()) - 1)) }
        lastTick = link.timestamp
    }

    /// The stretches that began in a time.
    func lengths(from start: Double, to end: Double) -> [Double] {
        stretches.filter { $0.start >= start && $0.start < end }.map(\.length)
    }
}

/// The numbers of one start, in seconds since the process started, and the first draw's stretch in milliseconds.
struct LookSpeedStart: Codable {
    var hasLook = false
    var isFirstStartAfterInstalling = false
    /// iOS asked for the camera in this start, so the times hold the answer's time too.
    var askedForTheCamera = false
    var appBegan = 0.0
    var firstCameraFrame: Double?
    var pictureArrived: Double?
    var lookFirstDrawn: Double?
    var stretchOfFirstDraw: Double?
    /// The longest stretches until three seconds after the first camera frame, longest first.
    var longestStretches: [Double] = []
}

/// One action, once.
struct LookSpeedRow: Codable {
    let action: String
    let hasLook: Bool
    /// Whether the viewfinder was drawn through a LUT, which lets its frames be counted.
    let hasLUT: Bool
    let round: Int
    var longest = 0.0
    var total = 0.0
    /// The screen's refreshes the main thread missed.
    var missedRefreshes = 0
    /// The viewfinder's frames and the ones missing between them, with a LUT only.
    var previewFrames: Int?
    var previewMissing: Int?
    var heat = ProcessInfo.processInfo.thermalState.rawValue
}

/// The median of one action over its rounds.
struct LookSpeedSummary: Codable {
    let action: String
    let hasLook: Bool
    let hasLUT: Bool
    let times: Int
    let longest: Double
    let total: Double
    let missedRefreshes: Int
    let previewMissing: Int?
}

/// The report, written again after every round.
struct LookSpeedReport: Codable {
    let model: String
    let system: String
    let run: String
    var hadLook = false
    var start = LookSpeedStart()
    var summary: [LookSpeedSummary] = []
    var rows: [LookSpeedRow] = []
    /// What couldn't be done on this device.
    var notDone: [String] = []
    var settingsRestored = false
    var seconds = 0.0
    var isFinished = false
}

/// Runs the test over the camera screen.
@MainActor
@Observable
final class LookSpeedTest {
    /// The words on the screen, or `nil` for none.
    private(set) var words: String?
    /// The largest text size, while the list is scrolled.
    private(set) var textSize: DynamicTypeSize?
    /// The test has ended.
    private(set) var isOver = false

    private let model: CameraModel
    private let settings: NopeSettings
    private let pictureStyles: PictureStyles
    private var report: LookSpeedReport
    private var hasLUT = false
    private var round = 0
    private var hasBegun = false

    /// How long an action is watched after its tap, as in the Simulator's numbers.
    private static let window = Duration.milliseconds(1500)
    private static let longestWait = Duration.seconds(20)

    init(model: CameraModel, settings: NopeSettings, pictureStyles: PictureStyles) {
        self.model = model
        self.settings = settings
        self.pictureStyles = pictureStyles
        let device = TagCheckReport.deviceInfo()
        report = LookSpeedReport(
            model: device["deviceModelIdentifier"] as? String ?? "", system: device["osVersion"] as? String ?? "", run: LookSpeedLaunch.run)
    }

    /// The camera screen is about to be drawn for the first time.
    func cameraScreenAppears() {
        LookSpeedLaunch.meter?.atNextSleep = { [weak self] time in
            self?.report.start.firstCameraFrame = time - LookSpeedLaunch.processStart
        }
    }

    /// Runs the test once.
    func run() async {
        guard !hasBegun, let meter = LookSpeedLaunch.meter else { return }
        hasBegun = true
        let began = ContinuousClock.now
        UIApplication.shared.isIdleTimerDisabled = true
        let tellsOrientation = UIDevice.current.isGeneratingDeviceOrientationNotifications
        if !tellsOrientation { UIDevice.current.beginGeneratingDeviceOrientationNotifications() }
        report.start.hasLook = settings.usesCameraBodyLook
        report.start.isFirstStartAfterInstalling = LookSpeedLaunch.isFirstStartAfterInstalling
        if model.state == .needsPermission {
            report.start.askedForTheCamera = true
            await model.send(.requestPermission)
        }
        if await waits(until: { !self.model.isFirstStart && self.model.capabilities != nil }) {
            report.start.pictureArrived = ProcessInfo.processInfo.systemUptime - LookSpeedLaunch.processStart
            try? await Task.sleep(for: .seconds(3))
            noteStart(meter)
            write()
            if !LookSpeedLaunch.isStartAlone { await measure(meter) }
        } else {
            noteStart(meter)
            report.notDone.append("the camera didn't start")
        }
        meter.stop()
        let didRestore = LookSpeedLaunch.restore(settings)
        // What follows the settings may store something of its own.
        try? await Task.sleep(for: .seconds(1))
        report.settingsRestored = didRestore && LookSpeedLaunch.isRestored(settings)
        if !tellsOrientation { UIDevice.current.endGeneratingDeviceOrientationNotifications() }
        UIApplication.shared.isIdleTimerDisabled = false
        report.seconds = (ContinuousClock.now - began) / .seconds(1)
        report.isFinished = true
        write()
        isOver = true
        words = "Finished. Nothing was photographed or recorded, and the settings are \(report.settingsRestored ? "as before" : "NOT as before")."
    }

    private func noteStart(_ meter: LookSpeedMeter) {
        let zero = LookSpeedLaunch.processStart
        report.start.appBegan = (meter.stretches.first?.start ?? zero) - zero
        if let drawn = LookFirstDraw.time {
            report.start.lookFirstDrawn = drawn - zero
            report.start.stretchOfFirstDraw = meter.stretches.last { $0.start <= drawn }?.length
        }
        let end = zero + (report.start.firstCameraFrame ?? 0) + 3
        report.start.longestStretches = Array(meter.lengths(from: zero, to: end).sorted(by: >).prefix(5))
    }

    /// Every action in six rounds, look on and off in turn, then two rounds with a LUT, the list and the turns.
    private func measure(_ meter: LookSpeedMeter) async {
        report.hadLook = hadLookBefore
        let (modeBefore, lensBefore, wasManual) = (model.video.mode, model.selectedLensID, model.manual.isEnabled)
        words = "Speed test. Please don't touch the screen."
        // Video once, so that iOS asks for the microphone now and not during a measurement.
        await model.send(.video(.setMode(.video)))
        _ = await waits(until: { self.model.video.isOn && self.model.sessionStatus == .running })
        await model.send(.video(.setMode(.photo)))
        _ = await waits(until: { !self.model.video.isOn && self.model.sessionStatus == .running })
        await model.send(.manual(.setEnabled(true)))
        try? await Task.sleep(for: .seconds(1))
        meter.watchRefreshes()
        for number in 1...3 {
            for look in [true, false] { await playRound(number, hasLook: look, meter: meter) }
        }
        let styleBefore = settings.save.chosenPictureStyle
        if let style = importedStyle() {
            settings.setChosenPictureStyle(style)
            hasLUT = true
            try? await Task.sleep(for: .seconds(1))
            for look in [true, false] { await playRound(1, hasLook: look, meter: meter) }
            hasLUT = false
            settings.setChosenPictureStyle(styleBefore)
            pictureStyles.delete(style)
        } else {
            report.notDone.append("the viewfinder's frames: no LUT")
        }
        for look in [true, false] { await scrollTheList(hasLook: look, meter: meter) }
        for look in [true, false] { await askForATurn(hasLook: look, meter: meter) }
        words = "Speed test. Please don't touch the screen."
        await model.send(.manual(.setEnabled(wasManual)))
        if model.video.mode != modeBefore { await model.send(.video(.setMode(modeBefore))) }
        if let lensBefore { await model.send(.selectLens(lensBefore)) }
    }

    /// Whether the look was on before the test, as the stored settings say.
    private var hadLookBefore: Bool {
        guard let before = LookSpeedLaunch.before else { return false }
        let key = before.storedValues()?.first { $0.key.hasSuffix("app.skin") }?.value as? Data
        return key.map { String(decoding: $0, as: UTF8.self).contains("cameraBody") } ?? true
    }

    private func show(look: Bool) async {
        settings.setUsesCameraBodyLook(look)
        try? await Task.sleep(for: .milliseconds(1200))
    }

    private func playRound(_ number: Int, hasLook: Bool, meter: LookSpeedMeter) async {
        round = number
        await show(look: hasLook)
        let lenses = model.capabilities?.lenses ?? []
        if let here = model.selectedLens,
            let other = lenses.first(where: { $0.id != here.id && $0.kind != .front }) ?? lenses.first(where: { $0.id != here.id })
        {
            await watch("lens", hasLook, meter) { Task { await self.model.send(.selectLens(other.id)) } }
            await watch("lens", hasLook, meter) { Task { await self.model.send(.selectLens(here.id)) } }
        } else if !report.notDone.contains("lens: only one") {
            report.notDone.append("lens: only one")
        }
        await watch("Photo to Video", hasLook, meter) { Task { await self.model.send(.video(.setMode(.video))) } }
        _ = await waits(until: { self.model.video.isOn && self.model.sessionStatus == .running })
        await watch("Video to Photo", hasLook, meter) { Task { await self.model.send(.video(.setMode(.photo))) } }
        _ = await waits(until: { !self.model.video.isOn && self.model.sessionStatus == .running })
        await watch("open a dial", hasLook, meter) { LookSpeedTap.openDial.send() }
        await watch("close the dial", hasLook, meter) { LookSpeedTap.closeDial.send() }
        await watch("open Q", hasLook, meter) { LookSpeedTap.toggleQuickMenu.send() }
        await watch("close Q", hasLook, meter) { LookSpeedTap.toggleQuickMenu.send() }
        LookSpeedTap.toggleQuickMenu.send()
        try? await Task.sleep(for: .seconds(1))
        await watch("open Settings", hasLook, meter) { LookSpeedTap.openSettings.send() }
        if !isSheetOpen, !report.notDone.contains("Settings didn't open") { report.notDone.append("Settings didn't open") }
        await watch("close Settings", hasLook, meter) { LookSpeedTap.closeSettings.send() }
        _ = await waits(until: { !self.isSheetOpen })
        write()
    }

    /// Scrolls the camera's list at the largest text size, down and up twice, at a finger's pace.
    private func scrollTheList(hasLook: Bool, meter: LookSpeedMeter) async {
        round = 1
        textSize = .accessibility5
        await show(look: hasLook)
        try? await Task.sleep(for: .seconds(1))
        if let list = Self.list(in: Self.window0) {
            let top = -list.adjustedContentInset.top
            let reach = min(900, list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height - top)
            for goesDown in [true, false, true, false] {
                await watch("scroll the list", hasLook, meter) {
                    Task { await ScrollMotion.move(list, from: goesDown ? top : top + reach, to: goesDown ? top + reach : top) }
                }
            }
        } else if !report.notDone.contains("the list at the largest text size") {
            report.notDone.append("the list at the largest text size")
        }
        textSize = nil
        try? await Task.sleep(for: .milliseconds(600))
        write()
    }

    /// Asks for a turn sideways and one back, and goes on by itself after 20 seconds without one.
    private func askForATurn(hasLook: Bool, meter: LookSpeedMeter) async {
        round = 1
        await show(look: hasLook)
        for (name, text, isReached) in [
            ("turn sideways", "Please turn it on its side.", { (UIDevice.current.orientation).isLandscape }),
            ("turn back", "Please turn it upright again.", { (UIDevice.current.orientation).isPortrait }),
        ] as [(String, String, () -> Bool)] {
            words = text
            try? await Task.sleep(for: .milliseconds(300))
            // Left as it was after the last turn: there is no turn to measure.
            guard !isReached() else {
                return report.notDone.append("\(name), look \(hasLook ? "on" : "off"): it was held that way already")
            }
            let deadline = ContinuousClock.now + Self.longestWait
            while !isReached() {
                guard ContinuousClock.now < deadline else {
                    return report.notDone.append("\(name), look \(hasLook ? "on" : "off"): nobody turned it")
                }
                try? await Task.sleep(for: .milliseconds(20))
            }
            // The turn began shortly before it was seen here.
            await watch(name, hasLook, meter, earlier: 0.25) {}
            write()
        }
    }

    /// Does something and notes the main thread's stretches from then on.
    private func watch(_ name: String, _ hasLook: Bool, _ meter: LookSpeedMeter, earlier: Double = 0, _ action: () -> Void) async {
        if hasLUT { PreviewMeter.start() }
        let start = ProcessInfo.processInfo.systemUptime - earlier
        action()
        try? await Task.sleep(for: Self.window)
        let end = ProcessInfo.processInfo.systemUptime
        var row = LookSpeedRow(action: name, hasLook: hasLook, hasLUT: hasLUT, round: round)
        // The stretch that took the tap began just before it.
        let lengths = meter.lengths(from: start - 0.005, to: end)
        row.longest = Self.rounded(lengths.max() ?? 0)
        row.total = Self.rounded(lengths.reduce(0, +))
        row.missedRefreshes = meter.missed.filter { $0.time >= start && $0.time < end }.reduce(0) { $0 + $1.count }
        if hasLUT {
            let counts = PreviewMeter.take()
            let times = (counts.shown.isEmpty ? counts.times : counts.shown).filter { $0 > 0 }.sorted()
            let gaps = zip(times, times.dropFirst()).map { $1 - $0 }
            row.previewFrames = times.count
            let usual = gaps.sorted().dropFirst(gaps.count / 2).first ?? 0
            // The Simulator's camera draws no frames that could be counted.
            row.previewMissing = usual > 0 ? gaps.reduce(0) { $0 + max(0, Int(($1 / usual).rounded()) - 1) } : nil
        }
        report.rows.append(row)
    }

    private func write() {
        report.summary = []
        var seen: Set<String> = []
        for row in report.rows {
            let key = "\(row.action)|\(row.hasLUT)|\(row.hasLook)"
            guard seen.insert(key).inserted else { continue }
            let same = report.rows.filter { $0.action == row.action && $0.hasLUT == row.hasLUT && $0.hasLook == row.hasLook }
            func median(_ values: [Double]) -> Double { values.sorted()[values.count / 2] }
            report.summary.append(LookSpeedSummary(
                action: row.action, hasLook: row.hasLook, hasLUT: row.hasLUT, times: same.count, longest: median(same.map(\.longest)),
                total: median(same.map(\.total)), missedRefreshes: same.reduce(0) { $0 + $1.missedRefreshes },
                previewMissing: same.compactMap(\.previewMissing).isEmpty ? nil : same.compactMap(\.previewMissing).reduce(0, +)))
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(report).write(to: LookSpeedLaunch.report, options: .atomic)
    }

    private func importedStyle() -> PictureStyleID? {
        let known = Set(pictureStyles.library.styles.map(\.id))
        _ = pictureStyles.importFiles([
            PictureStyleFile(fileName: "Speed.cube", data: Data(SimulatedPictureStyles.unchangedTable.utf8))
        ])
        return pictureStyles.library.styles.map(\.id).first { !known.contains($0) }
    }

    private func waits(until happened: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + Self.longestWait
        while !happened() {
            guard ContinuousClock.now < deadline, !Task.isCancelled else { return false }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return true
    }

    private static func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }

    private static var window0: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    }

    private var isSheetOpen: Bool { Self.window0?.rootViewController?.presentedViewController != nil }

    /// The tallest scroll view that has something to scroll.
    private static func list(in view: UIView?) -> UIScrollView? {
        guard let view else { return nil }
        var found: [UIScrollView] = []
        func look(_ view: UIView) {
            if let scroll = view as? UIScrollView, scroll.contentSize.height > scroll.bounds.height + 40 { found.append(scroll) }
            view.subviews.forEach(look)
        }
        look(view)
        return found.max { $0.bounds.height < $1.bounds.height }
    }
}

/// Moves a list as a finger would, one step for each of the screen's refreshes, in one second.
@MainActor
private final class ScrollMotion: NSObject {
    private let list: UIScrollView
    private let start: Double
    private let end: Double
    private var began = 0.0
    private var whenDone: CheckedContinuation<Void, Never>?

    private init(_ list: UIScrollView, _ start: Double, _ end: Double) {
        (self.list, self.start, self.end) = (list, start, end)
    }

    static func move(_ list: UIScrollView, from start: Double, to end: Double) async {
        let motion = ScrollMotion(list, start, end)
        await withCheckedContinuation { continuation in
            motion.whenDone = continuation
            CADisplayLink(target: motion, selector: #selector(step)).add(to: .main, forMode: .common)
        }
    }

    @objc private func step(_ link: CADisplayLink) {
        if began == 0 { began = link.timestamp }
        let share = min(1, link.timestamp - began)
        list.contentOffset.y = start + (end - start) * share
        if share == 1 {
            link.invalidate()
            whenDone?.resume()
            whenDone = nil
        }
    }
}

/// Runs the speed test over the camera screen, in a launch that asks for it.
struct RunsLookSpeedTest: ViewModifier {
    @State private var test: LookSpeedTest?

    init(model: CameraModel, settings: NopeSettings, pictureStyles: PictureStyles) {
        _test = State(
            initialValue: LookSpeedLaunch.isRequested
                ? LookSpeedTest(model: model, settings: settings, pictureStyles: pictureStyles) : nil)
    }

    /// The camera screen with a few words on it. English only: a debug tool.
    func body(content: Content) -> some View {
        content
            .transformEnvironment(\.dynamicTypeSize) { if let size = test?.textSize { $0 = size } }
            .overlay(alignment: .center) {
                if let words = test?.words {
                    Text(verbatim: words)
                        .multilineTextAlignment(.center)
                        .padding()
                        .background(.black, in: .rect(cornerRadius: 12))
                        .foregroundStyle(.white)
                        .padding()
                        .allowsHitTesting(false)
                        .accessibilityIdentifier("lookSpeedTest.words")
                }
            }
            .onAppear { test?.cameraScreenAppears() }
            .task { await test?.run() }
    }
}
#endif
