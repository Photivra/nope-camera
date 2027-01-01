#if DEBUG
// Debug-only, for one device check: which frame rate each camera really gives at 23.98, 29.97 and 59.94
// fps, and with which settings it holds it. It records nothing, uses no microphone and puts nothing in
// Photos: only the frames' times are kept. This file belongs to a test build and isn't merged.

import AVFoundation
import SwiftUI
import UIKit

/// Shows the frame rate test in place of the camera, and runs it once.
///
/// Launch with `-NopeFrameRateTest`. `-NopeFrameRateTestRun <word>` is copied into the report, so that a
/// report from before isn't taken for this run's. The numbers go to
/// `Documents/FrameRateTest/report.json`; `finished` in it is `true` at the end.
struct FrameRateTestScreen: View {
    /// Whether this launch asks for the test.
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-NopeFrameRateTest") }

    /// What runs now.
    @State private var line = "Starting"

    var body: some View {
        VStack(spacing: 12) {
            Text(verbatim: "Frame rate test").font(.title)
            Text(verbatim: line).monospacedDigit().accessibilityIdentifier("frameRateTest.line")
        }
        .multilineTextAlignment(.center)
        .padding()
        .task {
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                line = "No access to the camera"
                return
            }
            UIApplication.shared.isIdleTimerDisabled = true
            let (lines, continuation) = AsyncStream<String>.makeStream()
            let test = FrameRateTest { continuation.yield($0) }
            DispatchQueue(label: "frame-rate-test", qos: .userInitiated).async {
                test.run()
                continuation.finish()
            }
            for await next in lines { line = next }
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }
}

/// The frame rate test. One queue runs it from start to end.
nonisolated final class FrameRateTest: @unchecked Sendable {
    /// How a case sets the camera.
    nonisolated enum Setup: String {
        /// As the app does: the shortest and the longest frame are the same.
        case app = "as the app"
        /// As the app does, with the movie output in the session too, as for two files.
        case appTwoOutputs = "as the app, two outputs"
        /// Auto exposure may use no more than half a frame.
        case shortAutoExposure = "auto exposure up to half a frame"
        /// Exposure set by hand to half a frame.
        case manualExposure = "manual exposure of half a frame"
        /// `AVCaptureDeviceInput.activeLockedVideoFrameDuration`, Apple's call for a precise rate.
        case locked = "locked frame duration"
    }

    /// One case's numbers.
    nonisolated struct Result: Codable {
        var camera: String
        var setup: String
        var asked: Double
        var formatIndex = -1
        var format = ""
        /// Each range the format supports, as slowest and fastest rate and longest and shortest frame.
        var ranges: [String] = []
        /// The shortest and longest frame, read back while it runs.
        var activeMin = ""
        var activeMax = ""
        var lockSupported = false
        var lockShortest = ""
        /// The exposure times in use, in milliseconds, every half second, and the last ISO.
        var exposuresMs: [Double] = []
        var iso = 0.0
        var measured = 0.0
        /// Frames iOS says it dropped.
        var dropped = 0
        /// Every gap between two frames, in microseconds, in order.
        var gaps: [Int] = []
        var failure: String?
    }

    /// The report.
    nonisolated struct Report: Codable {
        /// The word this launch gave the run.
        var run = UserDefaults.standard.string(forKey: "NopeFrameRateTestRun") ?? ""
        var hardware = ""
        var system = ProcessInfo.processInfo.operatingSystemVersionString
        var results: [Result] = []
        var finished = false
    }

    /// Notes the time of each frame. Its queue alone changes the times; they are read on it too.
    private nonisolated final class Times: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
        let queue = DispatchQueue(label: "frame-rate-test.frames", qos: .userInitiated)
        private var times: [CMTime] = []
        private var dropped = 0

        func captureOutput(
            _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection
        ) {
            times.append(sampleBuffer.presentationTimeStamp)
        }

        func captureOutput(
            _ output: AVCaptureOutput, didDrop sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection
        ) {
            dropped += 1
        }

        /// What was noted since the last call, and starts again.
        func take() -> (times: [CMTime], dropped: Int) {
            queue.sync {
                defer { (times, dropped) = ([], 0) }
                return (times, dropped)
            }
        }
    }

    /// How long the camera settles before frames count, and how long they count, in seconds.
    private static let settling = 2.0
    private static let halfSeconds = 20

    private let say: @Sendable (String) -> Void
    private var report = Report()

    init(say: @escaping @Sendable (String) -> Void) {
        self.say = say
    }

    /// Runs every case. Takes about six minutes with two cameras.
    func run() {
        var info = utsname()
        uname(&info)
        report.hardware = withUnsafeBytes(of: info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        // The cases that decide the cause come first: a run that is cut short still says something.
        let rates: [CMTime] = [30_000, 60_000, 24_000].map { CMTime(value: 1001, timescale: $0) }
        let whole: [CMTime] = [30, 60].map { CMTime(value: 1, timescale: $0) }
        var cases: [(Setup, CMTime)] = []
        for rate in rates {
            for setup in [Setup.app, .locked, .shortAutoExposure, .manualExposure] { cases.append((setup, rate)) }
        }
        cases += rates.prefix(2).map { (.appTwoOutputs, $0) }
        cases += whole.map { (.app, $0) }
        let cameras = [AVCaptureDevice.Position.front, .back].compactMap {
            AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: $0)
        }
        let total = cameras.count * cases.count
        for camera in cameras {
            for (setup, frame) in cases {
                say("\(report.results.count + 1) of \(total)")
                report.results.append(measure(camera, setup, frame))
                write()
            }
        }
        report.finished = true
        write()
        say("Finished")
    }

    /// Runs one case in a session of its own.
    private func measure(_ camera: AVCaptureDevice, _ setup: Setup, _ frame: CMTime) -> Result {
        let rate = 1 / frame.seconds
        var result = Result(camera: camera.position == .front ? "front" : "rear", setup: setup.rawValue, asked: rate)
        // The slowest 1080p format that has the rate, so a faster one isn't used at a low rate.
        let formats = camera.formats.enumerated().filter { _, format in
            let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            let pixels = CMFormatDescriptionGetMediaSubType(format.formatDescription)
            return size.width == 1920 && size.height == 1080 && pixels == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
                && format.videoSupportedFrameRateRanges.contains { $0.minFrameRate <= rate && rate <= $0.maxFrameRate }
        }
        func fastest(_ format: AVCaptureDevice.Format) -> Double {
            format.videoSupportedFrameRateRanges.map(\.maxFrameRate).max() ?? 0
        }
        guard let (index, format) = formats.min(by: { fastest($0.element) < fastest($1.element) }).map({ ($0.offset, $0.element) })
        else {
            result.failure = "no 1080p format with this rate"
            return result
        }
        result.formatIndex = index
        result.format = "1920x1080 420v, binned \(format.isVideoBinned)"
        result.ranges = format.videoSupportedFrameRateRanges.map {
            "\($0.minFrameRate) to \($0.maxFrameRate) fps, \(Self.text($0.maxFrameDuration)) to \(Self.text($0.minFrameDuration)) s"
        }

        let session = AVCaptureSession()
        let output = AVCaptureVideoDataOutput()
        let times = Times()
        output.setSampleBufferDelegate(times, queue: times.queue)
        session.beginConfiguration()
        session.automaticallyConfiguresCaptureDeviceForWideColor = false
        guard let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input), session.canAddOutput(output)
        else {
            session.commitConfiguration()
            result.failure = "the camera can't be used"
            return result
        }
        session.addInput(input)
        session.addOutput(output)
        if setup == .appTwoOutputs {
            let movie = AVCaptureMovieFileOutput()
            if session.canAddOutput(movie) { session.addOutput(movie) } else { result.failure = "no second output" }
        }
        guard (try? camera.lockForConfiguration()) != nil else {
            session.commitConfiguration()
            result.failure = "the camera can't be locked"
            return result
        }
        defer { camera.unlockForConfiguration() }
        camera.activeFormat = format
        camera.automaticallyAdjustsVideoHDREnabled = false
        if format.isVideoHDRSupported { camera.isVideoHDREnabled = false }
        if format.isAutoVideoFrameRateSupported { camera.isAutoVideoFrameRateEnabled = false }
        camera.activeVideoMinFrameDuration = frame
        camera.activeVideoMaxFrameDuration = frame
        let half = CMTimeClampToRange(
            CMTimeMultiplyByRatio(frame, multiplier: 1, divisor: 2),
            range: CMTimeRange(start: format.minExposureDuration, end: format.maxExposureDuration))
        camera.activeMaxExposureDuration = setup == .shortAutoExposure ? half : .invalid
        if camera.isExposureModeSupported(.continuousAutoExposure) { camera.exposureMode = .continuousAutoExposure }
        session.commitConfiguration()
        session.startRunning()
        defer { session.stopRunning() }

        // Asked with the session running in this format: support may change with the configuration.
        result.lockSupported = input.isLockedVideoFrameDurationSupported
        let shortest = camera.minSupportedLockedVideoFrameDuration
        result.lockShortest = Self.text(shortest)
        if setup == .locked {
            guard result.lockSupported, shortest.isValid, frame >= shortest else {
                result.failure = "not supported"
                return result
            }
            input.activeLockedVideoFrameDuration = frame
        }
        if setup == .manualExposure {
            guard camera.isExposureModeSupported(.custom) else {
                result.failure = "not supported"
                return result
            }
            camera.setExposureModeCustom(duration: half, iso: AVCaptureDevice.currentISO, completionHandler: nil)
        }
        Thread.sleep(forTimeInterval: Self.settling)
        _ = times.take()
        for _ in 0..<Self.halfSeconds {
            Thread.sleep(forTimeInterval: 0.5)
            result.exposuresMs.append((camera.exposureDuration.seconds * 100_000).rounded() / 100)
        }
        let taken = times.take()
        result.iso = Double(camera.iso)
        result.activeMin = Self.text(camera.activeVideoMinFrameDuration)
        result.activeMax = Self.text(camera.activeVideoMaxFrameDuration)
        result.dropped = taken.dropped
        result.gaps = zip(taken.times, taken.times.dropFirst()).map { Int((($1 - $0).seconds * 1_000_000).rounded()) }
        if let first = taken.times.first, let last = taken.times.last, last > first {
            result.measured = Double(taken.times.count - 1) / (last - first).seconds
        } else {
            result.failure = "no frames"
        }
        return result
    }

    /// A time as its exact fraction.
    private static func text(_ time: CMTime) -> String {
        time.isNumeric ? "\(time.value)/\(time.timescale)" : "none"
    }

    /// Writes the report again, so a run that is cut short keeps what it found.
    private func write() {
        let folder = URL.documentsDirectory.appending(path: "FrameRateTest", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(report).write(to: folder.appending(path: "report.json"), options: .atomic)
    }
}
#endif
