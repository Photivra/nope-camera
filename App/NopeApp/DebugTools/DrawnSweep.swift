#if DEBUG && targetEnvironment(simulator)
// Debug-only: the part of the entry sweep that needs no camera (`FileEntrySweep`), for the Simulator.

import AVFoundation
import CoreImage
import ImageIO
@testable @_spi(NopeInternals) import NopeCapture
@testable @_spi(NopeInternals) import NopeCore
@testable import NopeDevelop
import NopeUI
import UniformTypeIdentifiers
import VideoToolbox

/// Gives the app's own writers drawn pictures and sound, and lists what they write: the recording
/// through a LUT, the time-lapse, the copy step, and the HEIF and JPEG encoder.
enum DrawnSweep {
    /// The size of the drawn pictures.
    private static let (width, height) = (1920, 1080)

    /// Runs every part.
    ///
    /// - Parameter results: Where to list the files.
    static func run(_ results: SweepResults) async {
        await photos(results)
        let codecs: [(String, VideoFormat.Codec, AVVideoCodecType)] = [
            ("HEVC", .hevc, .hevc), ("ProRes 422 HQ", .proRes422HQ, .proRes422HQ), ("ProRes 422", .proRes422, .proRes422),
            ("ProRes 422 LT", .proRes422LT, .proRes422LT), ("ProRes 422 Proxy", .proRes422Proxy, .proRes422Proxy),
        ]
        for (name, codec, type) in codecs {
            await results.log("\(name): encoder \(encodes(type) ? "answers" : "DOESN'T ANSWER")")
            let settings: [String: Any] = [AVVideoCodecKey: type, AVVideoWidthKey: width, AVVideoHeightKey: height]
            for sound in Sound.allCases { await look(name, codec, settings, sound, results) }
            await timeLapse(name, settings, results)
            for (choice, isOn) in [("details off", false), ("details on", true)] { await copy(name, codec, settings, choice, isOn, results) }
        }
    }

    /// The sound of a drawn recording.
    private enum Sound: String, CaseIterable {
        case none = "no sound", aac = "AAC", pcm = "Linear PCM"

        /// The writer's settings.
        var settings: [[String: Any]] {
            switch self {
            case .none: []
            case .aac: [[AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 1]]
            case .pcm:
                [
                    [
                        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 24,
                        AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
                    ]
                ]
            }
        }
    }

    /// Whether the Simulator makes an encoder for a codec.
    private static func encodes(_ type: AVVideoCodecType) -> Bool {
        let code = type.rawValue.utf8.reduce(CMVideoCodecType(0)) { $0 << 8 | CMVideoCodecType($1) }
        var session: VTCompressionSession?
        let status = VTCompressionSessionCreate(
            allocator: nil, width: Int32(width), height: Int32(height), codecType: code, encoderSpecification: nil,
            imageBufferAttributes: nil, compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
        return status == noErr && session != nil
    }

    // MARK: - Movies

    /// A recording through a look, as `LookMovieWriter` writes it.
    private static func look(
        _ name: String, _ codec: VideoFormat.Codec, _ settings: [String: Any], _ sound: Sound, _ results: SweepResults
    ) async {
        let label = "drawn LUT recording \(name), \(sound.rawValue)"
        guard await results.begins(label) else { return }
        await results.names(label)
        let url = newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let video = codec == .hevc ? MovieFrameDrawer.videoSettings(settings, codec: codec, bitsPerSecond: nil) : settings
        guard
            let writer = LookMovieWriter(
                url, render: { source, target in CVBufferPropagateAttachments(source, target) }, settings: video,
                soundSettings: sound.settings, frameRate: 30, rotation: 90, metadata: [], freeBytes: { nil })
        else { return await results.log("\(label): the writer was refused") }
        await write(label, writer, hasSound: sound != .none, url, results)
    }

    /// A time-lapse, as `TimeLapseWriter` writes it.
    private static func timeLapse(_ name: String, _ settings: [String: Any], _ results: SweepResults) async {
        let label = "drawn time-lapse \(name)"
        guard await results.begins(label) else { return }
        await results.names(label)
        let url = newFile()
        defer { try? FileManager.default.removeItem(at: url) }
        guard
            let writer = TimeLapseWriter(
                url, timeLapse: TimeLapse(interval: 0.1, playbackRate: 30), cameraFrameRate: 30, settings: settings, rotation: 90,
                metadata: [], freeBytes: { nil })
        else { return await results.log("\(label): the writer was refused") }
        await write(label, writer, hasSound: false, url, results)
    }

    /// The copy the app makes of a recording that holds more than it may, as `SystemMovieRewriter` writes it.
    private static func copy(
        _ name: String, _ codec: VideoFormat.Codec, _ settings: [String: Any], _ choice: String, _ isOn: Bool, _ results: SweepResults
    ) async {
        let label = "drawn copy \(name), \(choice)"
        guard await results.begins(label) else { return }
        await results.names(label)
        let source = newFile(), target = newFile()
        defer { for url in [source, target] { try? FileManager.default.removeItem(at: url) } }
        guard let writer = AVPlainWriter(source, settings: settings) else { return await results.log("\(label): the writer was refused") }
        await write(label, writer, hasSound: true, source, results, stage: "before")
        var details = MetadataSettings()
        for item in MetadataItem.allCases { details.set(item, isOn: isOn) }
        var plan = MovieMetadataPlan(
            settings: details, options: VideoConfig.metadata(appVersion: "1"), codec: codec, startedAt: .now, timeZone: .current,
            location: PhotoLocation(latitude: 1, longitude: 1))
        plan.timecode = MovieTimecode(frameNumber: 0, frameRate: 30)
        do {
            try await SystemMovieRewriter(brand: .app).rewrite(source, to: target, as: MovieRewrite(plan))
            await results.add(target, "after")
        } catch {
            await results.log("\(label): FAILED \(error)")
        }
    }

    /// Writes a second of pictures and sound, then lists the file.
    private static func write(
        _ label: String, _ writer: any FrameWriting, hasSound: Bool, _ url: URL, _ results: SweepResults, stage: String = "after"
    ) async {
        for index in 0..<30 {
            guard let frame = frame(index), let sound = sound(Double(index) / 30) else { return await results.log("\(label): nothing drawn") }
            if hasSound { writer.append(sound: sound) }
            for _ in 0..<500 {
                let step = writer.append(frame)
                if step != .skipped || writer is TimeLapseWriter { break }
                try? await Task.sleep(for: .milliseconds(2))
            }
        }
        let result = await withCheckedContinuation { continuation in writer.finish(end: nil) { continuation.resume(returning: $0) } }
        switch result {
        case .success: await results.add(url, stage)
        case .failure(let error): await results.log("\(label): FAILED \(error)")
        }
    }

    /// A place for a new movie.
    private static func newFile() -> URL { FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mov") }

    /// A gray frame that gets brighter, 10 bits, in Rec. 709.
    private static func frame(_ index: Int) -> CMSampleBuffer? {
        var buffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange, attributes, &buffer)
        guard let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        for plane in 0..<2 {
            let count = CVPixelBufferGetBytesPerRowOfPlane(buffer, plane) * CVPixelBufferGetHeightOfPlane(buffer, plane)
            memset(CVPixelBufferGetBaseAddressOfPlane(buffer, plane), Int32(plane == 0 ? 64 + index * 4 : 128), count)
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        CVBufferSetAttachments(
            buffer,
            [
                kCVImageBufferColorPrimariesKey: kCVImageBufferColorPrimaries_ITU_R_709_2,
                kCVImageBufferTransferFunctionKey: kCVImageBufferTransferFunction_ITU_R_709_2,
                kCVImageBufferYCbCrMatrixKey: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
            ] as CFDictionary, .shouldPropagate)
        guard let format = try? CMVideoFormatDescription(imageBuffer: buffer) else { return nil }
        let timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30), presentationTimeStamp: CMTime(value: CMTimeValue(index), timescale: 30),
            decodeTimeStamp: .invalid)
        return try? CMSampleBuffer(imageBuffer: buffer, formatDescription: format, sampleTiming: timing)
    }

    /// A thirtieth of a second of a 440 Hz tone, 16 bits, one channel.
    private static func sound(_ start: Double) -> CMSampleBuffer? {
        let count = 1600
        let samples = (0..<count).map { Int16(8000 * sin(2 * .pi * 440 * (start + Double($0) / 48_000))) }
        let bytes = samples.flatMap { value in withUnsafeBytes(of: value.littleEndian, Array.init) }
        guard
            let format = try? CMAudioFormatDescription(
                audioStreamBasicDescription: AudioStreamBasicDescription(
                    mSampleRate: 48_000, mFormatID: kAudioFormatLinearPCM,
                    mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked, mBytesPerPacket: 2, mFramesPerPacket: 1,
                    mBytesPerFrame: 2, mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0)),
            let data = try? CMBlockBuffer(length: bytes.count), (try? bytes.withUnsafeBytes { try data.replaceDataBytes(with: $0) }) != nil
        else { return nil }
        return try? CMSampleBuffer(
            dataBuffer: data, formatDescription: format, numSamples: count,
            presentationTimeStamp: CMTime(value: CMTimeValue(start * 48_000), timescale: 48_000), packetDescriptions: [])
    }

    // MARK: - Photos

    /// The app's HEIF and JPEG encoder in every size and color space it offers, with and without details.
    private static func photos(_ results: SweepResults) async {
        var details = MetadataSettings()
        for item in MetadataItem.allCases { details.set(item, isOn: true) }
        func plan(_ settings: MetadataSettings) -> MetadataPlan {
            var plan = MetadataPlan(
                settings: settings, appVersion: "1", softwareName: NopeBrand.app.softwareName, policy: NopeConfiguration.app.metadataPolicy,
                metadataText: NopeConfiguration.app.metadataText, dngPreview: NopeConfiguration.app.dngPreview)
            plan.location = PhotoLocation(latitude: 1, longitude: 1)
            return plan
        }
        await results.lists(photos: plan(details))
        let gradient = CIFilter(
            name: "CILinearGradient",
            parameters: [
                "inputPoint0": CIVector(x: 0, y: 0), "inputPoint1": CIVector(x: 1600, y: 1200), "inputColor0": CIColor.blue,
                "inputColor1": CIColor.yellow,
            ])?.outputImage
        guard let space = CGColorSpace(name: CGColorSpace.displayP3),
            let picture = gradient.flatMap({
                CIContext().createCGImage($0, from: CGRect(x: 0, y: 0, width: 1600, height: 1200), format: .RGBA16, colorSpace: space)
            })
        else { return await results.log("photos: nothing drawn") }
        // The system's metadata as a camera gives it, for the details the app copies from it.
        let source: [String: Any] = [
            "{TIFF}": ["Make": "Apple", "Model": "iPhone", "Software": "27.2", "Orientation": 1, "DateTime": "2026:01:01 00:00:00"],
            "{Exif}": [
                "ExposureTime": 0.01, "FNumber": 1.8, "ISOSpeedRatings": [100], "DateTimeOriginal": "2026:01:01 00:00:00",
                "DateTimeDigitized": "2026:01:01 00:00:00", "SubsecTimeOriginal": "123", "OffsetTimeOriginal": "+00:00", "LensModel": "back camera",
                "LensMake": "Apple", "FocalLength": 6.9, "PixelXDimension": 1600, "PixelYDimension": 1200, "ColorSpace": 65535,
            ],
        ]
        for format in [PhotoFormat.heif, .jpeg] {
            for (choice, settings) in [("details off", MetadataSettings()), ("details on", details)] {
                for color in OutputColorSpace.allCases {
                    let label = "drawn copy \(format) \(color), \(choice)"
                    guard await results.begins(label) else { continue }
                    await results.names(label)
                    var options = DevelopedFileOptions()
                    options.colorSpace = color
                    let encoding = EncodingSettings(format: format, options: options)
                    let properties = plan(settings).properties(for: format, from: source, orientation: 1)
                    if let encoding, let data = try? PhotoEncoder.encode(picture, settings: encoding, properties: properties) {
                        await results.add(data, format, "after")
                    } else {
                        await results.log("\(label): FAILED")
                    }
                }
            }
        }
    }
}

/// An ordinary movie writer, for the source of a copy.
private final class AVPlainWriter: FrameWriting, @unchecked Sendable {
    private let writer: AVAssetWriter
    private let picture: AVAssetWriterInput
    private let sound: AVAssetWriterInput
    private let url: URL

    /// Creates a writer, or `nil` when the settings are refused.
    init?(_ url: URL, settings: [String: Any]) {
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov), writer.canApply(outputSettings: settings, forMediaType: .video)
        else { return nil }
        (self.url, self.writer) = (url, writer)
        picture = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        sound = AVAssetWriterInput(
            mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 1])
        writer.add(picture)
        writer.add(sound)
        guard writer.startWriting() else { return nil }
        writer.startSession(atSourceTime: .zero)
    }

    func append(_ frame: CMSampleBuffer) -> FrameStep {
        guard writer.status == .writing else { return .full(nil) }
        guard picture.isReadyForMoreMediaData else { return .skipped }
        return picture.append(frame) ? .written : .full(nil)
    }

    func append(sound frame: CMSampleBuffer) {
        if sound.isReadyForMoreMediaData { sound.append(frame) }
    }

    func finish(end: RecordingEnd?, _ finished: @escaping @Sendable (Result<RecordedMovie, RecordingError>) -> Void) {
        picture.markAsFinished()
        sound.markAsFinished()
        writer.finishWriting { [self] in
            finished(
                writer.status == .completed ? .success(RecordedMovie(url: url, duration: 1, byteCount: 0, systemEnd: nil)) : .failure(.startFailed))
        }
    }
}
#endif
