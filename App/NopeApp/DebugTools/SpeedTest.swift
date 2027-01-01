#if DEBUG
// Debug-only, for one device check: how many frames a second a device draws through a LUT and encodes.
// It uses no camera and no microphone, and puts nothing in Photos: the frames are made here. This file
// belongs to a test build and isn't merged.

import AVFoundation
import Metal
import NopeCore
import NopeDevelop
import SwiftUI
import UIKit
import os

/// Shows the speed test in place of the camera, and runs it once.
///
/// Launch with `-NopeSpeedTest`. `-NopeSpeedTestShort` makes every case last a second, to try it in the
/// Simulator. The numbers go to `Documents/SpeedTest/report.json`; `finished` in it is `true` at the end.
/// `-NopeSpeedTestRun <word>` is copied into the report, so that a report from before isn't taken for this
/// run's.
///
/// `-NopeSpeedTestSecond` runs other cases: what the first test missed, then two files in 4K, where drawing
/// failed on an iPad (9th generation). Every case has a renderer of its own, as every recording in the app
/// has, and frames come at the camera's rate, one drawn at a time, as in the app. After a failure it tries
/// the same renderer, then a new one, then a whole new recording.
///
/// `-NopeSpeedTestThird` asks why two files failed. In both earlier tests every one of the five failures was
/// on a made frame that the unmodified file's encoder had been given only two frames before, so it may still
/// have been reading it. The cases differ only in that (``SpeedTest/Source``).
struct SpeedTestScreen: View {
    /// Whether this launch asks for the test.
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-NopeSpeedTest") }

    /// What runs now.
    @State private var line = "Starting"

    var body: some View {
        VStack(spacing: 12) {
            Text(verbatim: "Speed test").font(.title)
            Text(verbatim: line).monospacedDigit().accessibilityIdentifier("speedTest.line")
        }
        .multilineTextAlignment(.center)
        .padding()
        .task {
            UIApplication.shared.isIdleTimerDisabled = true
            let (lines, continuation) = AsyncStream<String>.makeStream()
            let test = SpeedTest { continuation.yield($0) }
            DispatchQueue(label: "speed-test", qos: .userInitiated).async {
                test.run()
                continuation.finish()
            }
            for await next in lines { line = next }
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }
}

/// The speed test. One queue runs it from start to end.
nonisolated final class SpeedTest: @unchecked Sendable {
    /// A frame size.
    struct Size {
        let width: Int
        let height: Int
        var name: String { "\(width)x\(height)" }
        var pixels: Int { width * height }
    }

    /// What is done with each frame.
    enum Work: String, CaseIterable {
        case drawing = "drawing only"
        case oneEncoder = "one encoder"
        case twoEncoders = "two encoders"
        case drawingAndOne = "drawing with one encoder"
        case drawingAndTwo = "drawing with two encoders"

        var draws: Bool { self != .oneEncoder && self != .twoEncoders }
        var files: Int {
            switch self {
            case .drawing: 0
            case .oneEncoder, .drawingAndOne: 1
            case .twoEncoders, .drawingAndTwo: 2
            }
        }
    }

    /// Which made frame comes next, and who gets it first.
    enum Source: String {
        /// There and back through eight frames, as in the earlier tests: some come again after two frames.
        case soonAgain = "a frame comes again after 2 frames"
        /// Around sixteen frames: each has rested for sixteen before it comes again.
        case rested = "a frame rests for 16 frames"
        /// As `rested`, and the unmodified file's encoder gets a frame right before it is drawn, as a camera
        /// gives the same frame to both of its outputs.
        case encoderFirst = "a frame rests for 16 frames, the encoder gets it before the drawing"

        var count: Int { self == .soonAgain ? 8 : 16 }
    }

    /// One case's numbers.
    struct Result: Codable {
        var size: String
        var work: String
        var source = Source.soonAgain.rawValue
        /// The frame rate asked for, or 0 where frames came as fast as they were taken.
        var pacedAt: Int
        var seconds = 0.0
        var framesDone = 0
        var framesPerSecond = 0.0
        /// Frames a camera would have lost: the work was behind, or an encoder wasn't ready.
        var lostBehind = 0
        var lostEncoder = 0
        var drawMedianMs: Double?
        var draw95thMs: Double?
        var drawWorstMs: Double?
        var megabitsPerSecond: [Double] = []
        var peakMemoryMB = 0.0
        /// 0 nominal, 1 fair, 2 serious, 3 critical.
        var heatBefore = 0
        var heatAfter = 0
        var isLastMinute = false
        var plainSettings = false
        var failure: String?
        /// The number of the frame that failed, how long that one took, and the memory then.
        var failedAtFrame: Int?
        var failedAfterMs: Double?
        var memoryLeftMB = 0.0
        var graphicsMemoryMB = 0.0
        /// What drew again after a failure.
        var afterwards: [String] = []
    }

    /// The report.
    struct Report: Codable {
        /// The word this launch gave the run.
        var run = UserDefaults.standard.string(forKey: "NopeSpeedTestRun") ?? ""
        /// Free storage and the battery's charge (0 to 1, -1 when unknown) at the start.
        var freeGB = 0.0
        var battery = -1.0
        var hardware = ""
        var system = ""
        var memoryGB = 0.0
        var isShort = false
        var results: [Result] = []
        var seconds = 0.0
        var finished = false
    }

    /// An encoder and its file.
    private final class File {
        let url: URL
        let writer: AVAssetWriter
        let input: AVAssetWriterInput
        let adaptor: AVAssetWriterInputPixelBufferAdaptor

        init?(url: URL, settings: [String: Any]) {
            guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov),
                writer.canApply(outputSettings: settings, forMediaType: .video)
            else { return nil }
            input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
            input.expectsMediaDataInRealTime = true
            input.mediaTimeScale = 6000
            adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
            guard writer.canAdd(input) else { return nil }
            writer.add(input)
            guard writer.startWriting() else { return nil }
            writer.startSession(atSourceTime: .zero)
            self.url = url
            self.writer = writer
        }

        /// Ends the file, reads its size and deletes it.
        func end() -> (bytes: Int, isComplete: Bool) {
            input.markAsFinished()
            let done = DispatchSemaphore(value: 0)
            writer.finishWriting { done.signal() }
            done.wait()
            let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            try? FileManager.default.removeItem(at: url)
            return (bytes, writer.status == .completed)
        }
    }

    private static let folder = FileManager.default.temporaryDirectory.appending(path: "SpeedTest", directoryHint: .isDirectory)
    private static let reportFolder = URL.documentsDirectory.appending(path: "SpeedTest", directoryHint: .isDirectory)
    /// How many frames late the work may be before a camera would leave frames out.
    private static let backlog = 4
    /// Free storage the test never goes below.
    private static let reserve: Int64 = 3_000_000_000

    private let sizes = [Size(width: 1920, height: 1080), Size(width: 3840, height: 2160), Size(width: 4032, height: 3024)]
    private let isShort = ProcessInfo.processInfo.arguments.contains("-NopeSpeedTestShort")
    private let say: @Sendable (String) -> Void
    private let clock = ContinuousClock()
    private var report = Report()
    private var renderer = MovieLookRenderer(look: SpeedTest.look())
    private let isSecond = ProcessInfo.processInfo.arguments.contains("-NopeSpeedTestSecond")
    private let isThird = ProcessInfo.processInfo.arguments.contains("-NopeSpeedTestThird")
    private let graphics = MTLCreateSystemDefaultDevice()

    init(say: @escaping @Sendable (String) -> Void) { self.say = say }

    // MARK: - The run

    func run() {
        // What an earlier run that was ended left.
        try? FileManager.default.removeItem(at: Self.folder)
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: Self.reportFolder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: Self.folder) }
        report.hardware = Self.hardware()
        report.system = ProcessInfo.processInfo.operatingSystemVersionString
        report.memoryGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        report.isShort = isShort
        report.freeGB = Double(Self.freeBytes()) / 1e9
        report.battery = DispatchQueue.main.sync {
            MainActor.assumeIsolated {
                UIDevice.current.isBatteryMonitoringEnabled = true
                return Double(UIDevice.current.batteryLevel)
            }
        }
        save()
        let start = clock.now
        if isSecond { second() }
        if isThird { third() }
        for size in isSecond || isThird ? [] : sizes {
            autoreleasepool {
                say("\(size.name): making frames")
                let frames = Self.frames(size)
                guard frames.count > 1 else { return }
                for work in Work.allCases { measure(size, work, frames, rate: nil, seconds: isShort ? 1 : 7) }
                for rate in [30, 60] {
                    for work in [Work.drawingAndOne, .drawingAndTwo] {
                        measure(size, work, frames, rate: rate, seconds: isShort ? 1 : 11)
                    }
                }
            }
        }
        if !isSecond, !isThird { lastMinute() }
        report.seconds = Self.seconds(clock.now - start)
        report.finished = true
        save()
        say("Finished. You can close the app.")
    }

    /// The second test: the safe cases first, two files last.
    private func second() {
        let uhd = sizes[1], openGate = sizes[2]
        let cases: [(size: Size, work: Work, rate: Int?, seconds: Double)] = [
            (uhd, .drawingAndOne, 30, 8), (uhd, .drawingAndOne, 60, 8), (openGate, .drawing, nil, 5),
            (openGate, .drawingAndOne, 24, 8), (openGate, .drawingAndOne, 30, 8),
            (uhd, .drawingAndTwo, 24, 15), (uhd, .drawingAndTwo, 30, 15), (openGate, .drawingAndTwo, 24, 15),
        ]
        for next in cases {
            autoreleasepool {
                say("\(next.size.name): making frames")
                renderer = MovieLookRenderer(look: Self.look())
                measure(next.size, next.work, Self.frames(next.size), rate: next.rate, seconds: isShort ? 1 : next.seconds)
            }
            guard report.results.last?.failure != nil else { continue }
            autoreleasepool { recover(next.size) }
        }
    }

    /// The third test: two files with a LUT, which differ only in how the made frames are shared. The way
    /// that failed before comes last, because the GPU may need more than a minute to give up.
    private func third() {
        let uhd = sizes[1], openGate = sizes[2]
        let cases: [(size: Size, rate: Int, source: Source)] = [
            (uhd, 30, .rested), (uhd, 30, .encoderFirst), (openGate, 24, .rested), (openGate, 24, .encoderFirst),
            (uhd, 30, .soonAgain),
        ]
        for next in cases {
            autoreleasepool {
                say("\(next.size.name): making frames")
                renderer = MovieLookRenderer(look: Self.look())
                measure(
                    next.size, .drawingAndTwo, Self.frames(next.size, count: next.source.count), rate: next.rate,
                    seconds: isShort ? 1 : 15, source: next.source)
            }
            guard report.results.last?.failure != nil else { continue }
            autoreleasepool { recover(next.size) }
        }
    }

    /// After a failure: draws a frame with the same renderer, with a new one, with a new one after 5 seconds,
    /// and then makes a short new recording.
    private func recover(_ size: Size) {
        var steps: [String] = []
        let frames = Self.frames(size)
        func tries(_ name: String) {
            var target: CVPixelBuffer?
            if let pool = Self.pool(size) { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target) }
            guard let target, let frame = frames.first else { steps.append("\(name): no buffer"); return }
            CVBufferPropagateAttachments(frame, target)
            do {
                try renderer.render(frame, into: target)
                steps.append("\(name): draws")
            } catch { steps.append("\(name): \(Self.code(error))") }
        }
        say("After a failure")
        tries("same renderer")
        renderer = MovieLookRenderer(look: Self.look())
        tries("new renderer")
        Thread.sleep(forTimeInterval: 5)
        renderer = MovieLookRenderer(look: Self.look())
        tries("new renderer after 5 s")
        report.results[report.results.count - 1].afterwards = steps
        renderer = MovieLookRenderer(look: Self.look())
        measure(sizes[0], .drawingAndTwo, Self.frames(sizes[0]), rate: 30, seconds: isShort ? 1 : 4)
        report.results[report.results.count - 1].afterwards = ["this is the new recording after the failure"]
        save()
    }

    /// Runs the heaviest case that lost no more than one frame in a hundred for a minute.
    private func lastMinute() {
        func load(_ result: Result) -> Int {
            let size = sizes.first { $0.name == result.size }?.pixels ?? 0
            return size * result.pacedAt * (result.work == Work.drawingAndTwo.rawValue ? 3 : 2)
        }
        let kept = report.results.filter { $0.pacedAt > 0 && $0.failure == nil && ($0.lostBehind + $0.lostEncoder) * 100 <= $0.framesDone }
        guard let heaviest = kept.max(by: { load($0) < load($1) }), let size = sizes.first(where: { $0.name == heaviest.size }),
            let work = Work(rawValue: heaviest.work)
        else { return }
        autoreleasepool {
            measure(size, work, Self.frames(size), rate: heaviest.pacedAt, seconds: isShort ? 2 : 60, isLast: true)
        }
    }

    /// Runs one case and adds its numbers to the report.
    private func measure(
        _ size: Size, _ work: Work, _ frames: [CVPixelBuffer], rate: Int?, seconds: Double, isLast: Bool = false,
        source: Source = .soonAgain
    ) {
        var result = Result(size: size.name, work: work.rawValue, pacedAt: rate ?? 0)
        result.source = source.rawValue
        result.isLastMinute = isLast
        result.heatBefore = ProcessInfo.processInfo.thermalState.rawValue
        say("\(size.name), \(work.rawValue), \(rate.map { "\($0) fps" } ?? "as fast as it goes")\(isLast ? ", last minute" : "")")
        defer {
            result.heatAfter = ProcessInfo.processInfo.thermalState.rawValue
            report.results.append(result)
            save()
        }
        guard Self.freeBytes() > Self.reserve else { result.failure = "storage"; return }
        // The drawn file has 10 bits a channel, the unmodified one 8, as in the app.
        var files: [File] = []
        for index in 0..<work.files {
            let isDrawn = work.draws && index == 0
            let url = Self.folder.appending(path: "\(UUID().uuidString).mov")
            let settings = Self.settings(size, rate: rate ?? 60, isTenBit: isDrawn)
            if let file = File(url: url, settings: settings) {
                files.append(file)
            } else if let file = File(url: url, settings: Self.plainSettings(size, rate: rate ?? 60)) {
                result.plainSettings = true
                files.append(file)
            } else {
                result.failure = "no encoder"
                files.forEach { _ = $0.end() }
                return
            }
        }
        guard let pool = Self.pool(size) else { result.failure = "no buffers"; return }
        var drawTimes: [Double] = []
        var index = 0
        let start = clock.now
        while Self.seconds(clock.now - start) < seconds, result.failure == nil {
            autoreleasepool {
                let time = Double(index) / Double(rate ?? 60)
                if let rate {
                    let late = Self.seconds(clock.now - start) - time
                    if late > Double(Self.backlog) / Double(rate) {
                        result.lostBehind += 1
                        index += 1
                        return
                    }
                    if late < 0 { Thread.sleep(forTimeInterval: -late) }
                    guard files.allSatisfy(\.input.isReadyForMoreMediaData) else {
                        result.lostEncoder += 1
                        index += 1
                        return
                    }
                } else {
                    while let busy = files.first(where: { !$0.input.isReadyForMoreMediaData }) {
                        guard busy.writer.status == .writing else { result.failure = Self.code(busy.writer.error); return }
                        Thread.sleep(forTimeInterval: 0.0003)
                    }
                }
                let frame = frames[source == .soonAgain ? Self.place(index, frames.count) : index % frames.count]
                let stamp = CMTime(value: Int64(index), timescale: CMTimeScale(rate ?? 60))
                let isEarly = source == .encoderFirst && files.count == 2
                if isEarly, !files[1].adaptor.append(frame, withPresentationTime: stamp) {
                    result.failure = Self.code(files[1].writer.error)
                    return
                }
                var written: [CVPixelBuffer] = Array(repeating: frame, count: files.count)
                if work.draws {
                    var target: CVPixelBuffer?
                    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
                    guard let target else { result.failure = "no buffer"; return }
                    CVBufferPropagateAttachments(frame, target)
                    let begun = clock.now
                    do { try renderer.render(frame, into: target) } catch {
                        result.failure = "not drawn: \(Self.code(error))"
                        result.failedAtFrame = index
                        result.failedAfterMs = Self.seconds(clock.now - begun) * 1000
                        return
                    }
                    drawTimes.append(Self.seconds(clock.now - begun) * 1000)
                    if !written.isEmpty { written[0] = target }
                }
                for (file, buffer) in zip(isEarly ? Array(files.prefix(1)) : files, written) where !file.adaptor.append(buffer, withPresentationTime: stamp) {
                    result.failure = Self.code(file.writer.error)
                }
                result.framesDone += 1
                index += 1
                if index.isMultiple(of: 15) { result.peakMemoryMB = max(result.peakMemoryMB, Self.memoryMB()) }
            }
        }
        result.memoryLeftMB = Double(os_proc_available_memory()) / 1_048_576
        result.graphicsMemoryMB = Double(graphics?.currentAllocatedSize ?? 0) / 1_048_576
        // Frames still in the encoders belong to the time.
        let ended = files.map { $0.end() }
        result.seconds = Self.seconds(clock.now - start)
        result.framesPerSecond = Double(result.framesDone) / result.seconds
        if ended.contains(where: { !$0.isComplete }), result.failure == nil { result.failure = "not finished" }
        let length = Double(index) / Double(rate ?? 60)
        result.megabitsPerSecond = ended.map { Double($0.bytes) * 8 / 1e6 / max(length, 0.001) }
        drawTimes.sort()
        if let worst = drawTimes.last {
            result.drawMedianMs = drawTimes[drawTimes.count / 2]
            result.draw95thMs = drawTimes[min(drawTimes.count - 1, drawTimes.count * 95 / 100)]
            result.drawWorstMs = worst
        }
    }

    // MARK: - Settings

    /// The settings the app's writer gets from the system on a device, with the app's data rate
    /// (`HEVCDataRate.high`) for the size.
    private static func settings(_ size: Size, rate: Int, isTenBit: Bool) -> [String: Any] {
        let megabits = Double(rate <= 30 ? 100 : 150) * Double(size.pixels) / Double(3840 * 2160)
        var compression: [String: Any] = [
            AVVideoAverageBitRateKey: Int(megabits * 1_000_000), AVVideoExpectedSourceFrameRateKey: rate,
            AVVideoAllowFrameReorderingKey: true, AVVideoMaxKeyFrameIntervalDurationKey: 1,
            AVVideoProfileLevelKey: isTenBit ? "HEVC_Main10_AutoLevel" : "HEVC_Main_AutoLevel",
            "AllowOpenGOP": true, "MaxAllowedFrameQP": 41, "MinAllowedFrameQP": 15, "MaximumRealTimeFrameRate": rate,
            "MinimizeMemoryUsage": true, "Priority": 80, "RealTime": true, "RelaxAverageBitRateTarget": true,
        ]
        if rate > 30 { compression["BaseLayerFrameRate"] = 30 }
        return [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
            AVVideoCompressionPropertiesKey: compression,
        ]
    }

    /// The settings where the system refuses the device's, as in the Simulator.
    private static func plainSettings(_ size: Size, rate: Int) -> [String: Any] {
        [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
            AVVideoCompressionPropertiesKey: [AVVideoExpectedSourceFrameRateKey: rate],
        ]
    }

    /// A LUT of 33 steps that changes contrast and color, as a film look does.
    private static func look() -> CopyLook {
        var lines = ["LUT_3D_SIZE 33"]
        func curve(_ value: Double) -> Double { value * value * (3 - 2 * value) }
        for blue in 0..<33 {
            for green in 0..<33 {
                for red in 0..<33 {
                    let (r, g, b) = (Double(red) / 32, Double(green) / 32, Double(blue) / 32)
                    let gray = 0.2 * r + 0.7 * g + 0.1 * b
                    lines.append("\(curve(0.9 * r + 0.1 * gray)) \(curve(0.8 * g + 0.2 * gray)) \(0.05 + 0.9 * curve(b))")
                }
            }
        }
        let table = try? ColorLookupTable(cubeFile: Data(lines.joined(separator: "\n").utf8))
        return CopyLook(toneCurve: nil, colorTable: table, colorTableSpace: .displayP3)
    }

    // MARK: - Frames

    /// Frames that follow each other, in the camera's format (8 bits, 4:2:0): slow gradients,
    /// fine detail that moves, and new noise in each.
    private static func frames(_ size: Size, count: Int = 8) -> [CVPixelBuffer] {
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        let noise = [UInt8](unsafeUninitializedCapacity: 1 << 20) { bytes, count in
            for index in 0..<(1 << 20) {
                state ^= state << 13
                state ^= state >> 7
                state ^= state << 17
                bytes[index] = UInt8(truncatingIfNeeded: (state & 7) + ((state >> 3) & 7))
            }
            count = 1 << 20
        }
        return (0..<count).compactMap { frame(size, step: $0, noise: noise) }
    }

    private static func frame(_ size: Size, step: Int, noise: [UInt8]) -> CVPixelBuffer? {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(
            nil, size.width, size.height, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary, &made)
        guard let buffer = made else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let luma = CVPixelBufferGetBaseAddressOfPlane(buffer, 0), let chroma = CVPixelBufferGetBaseAddressOfPlane(buffer, 1)
        else { return nil }
        let mask = noise.count - 1, move = step * 6
        noise.withUnsafeBufferPointer { noise in
            for y in 0..<size.height {
                let row = (luma + y * CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)).assumingMemoryBound(to: UInt8.self)
                // Another place in the noise for every row and frame.
                let place = (y &* 7919 &+ step &* 104_729) & mask
                let slope = y * 70 / size.height
                for x in 0..<size.width {
                    let moved = x + move
                    let detail = ((moved >> 4) ^ ((y + move / 2) >> 4)) & 15
                    row[x] = UInt8(40 + slope + (moved & 511) / 10 + detail * 2 + Int(noise[(place + x) & mask]))
                }
            }
            for y in 0..<(size.height / 2) {
                let row = (chroma + y * CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)).assumingMemoryBound(to: UInt8.self)
                let place = (y &* 6007 &+ step &* 15_485) & mask
                for x in 0..<(size.width / 2) {
                    row[2 * x] = UInt8(100 + ((x + move / 2) & 255) / 6 + Int(noise[(place + x) & mask]) / 3)
                    row[2 * x + 1] = UInt8(110 + (y & 255) / 6 + Int(noise[(place + x + 977) & mask]) / 3)
                }
            }
        }
        let color: [CFString: CFString] = [
            kCVImageBufferColorPrimariesKey: kCVImageBufferColorPrimaries_ITU_R_709_2,
            kCVImageBufferTransferFunctionKey: kCVImageBufferTransferFunction_ITU_R_709_2,
            kCVImageBufferYCbCrMatrixKey: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
        ]
        for (key, value) in color { CVBufferSetAttachment(buffer, key, value, .shouldPropagate) }
        return buffer
    }

    /// There and back through the frames, so that each follows its neighbor.
    private static func place(_ index: Int, _ count: Int) -> Int {
        let turn = index % (2 * count - 2)
        return turn < count ? turn : 2 * count - 2 - turn
    }

    /// The buffers frames are drawn into, as `MovieFrameDrawer` makes them.
    private static func pool(_ size: Size) -> CVPixelBufferPool? {
        let attributes: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
            kCVPixelBufferWidthKey: size.width, kCVPixelBufferHeightKey: size.height,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as [CFString: Any],
        ]
        var pool: CVPixelBufferPool?
        CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool)
        return pool
    }

    // MARK: - The device

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(report).write(to: Self.reportFolder.appending(path: "report.json"), options: .atomic)
    }

    private static func seconds(_ time: Duration) -> Double {
        Double(time.components.seconds) + Double(time.components.attoseconds) / 1e18
    }

    /// Domain and code of an error, never its text.
    private static func code(_ error: (any Error)?) -> String {
        var parts: [String] = [], next = error as NSError?
        while let error = next, parts.count < 5 {
            parts.append("\(error.domain) \(error.code)")
            next = error.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return parts.isEmpty ? "failed" : parts.joined(separator: " < ")
    }

    private static func freeBytes() -> Int64 {
        let values = try? URL.homeDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage ?? 0
    }

    private static func hardware() -> String {
        var size = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        var name = [UInt8](repeating: 0, count: size)
        sysctlbyname("hw.machine", &name, &size, nil, 0)
        return String(decoding: name.prefix { $0 != 0 }, as: UTF8.self)
    }

    private static func memoryMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return status == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }
}
#endif
