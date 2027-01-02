import Foundation

/// What a recording is written as: how much the device processes it, and the codec that holds it
/// (issue #22; docs/plans/1.3.0.md, decisions V1, V12 and V13).
///
/// Stability: stable since 1.3.
///
/// The cases are in order from the least processed to the most, and within one picture from the
/// codec that keeps the most to the one that keeps the least, which is the order an interface lists
/// them in. A device offers only some of them, by lens (``VideoFormatOption``).
///
/// Every Apple ProRes codec an iPhone's camera can be a source for is here: ProRes RAW HQ, ProRes
/// RAW and the four ProRes 422 codecs. ProRes 4444 and 4444 XQ are not: they need a 4:4:4 source or
/// more than 10 bits a channel, and no capture format has either (Apple, TN3104, "Selecting a
/// capture format"). Apple Log is recorded in ProRes only (the maintainer's decision of 2026-12-28):
/// on an iPhone 18 Pro the movie output refused it in HEVC every time.
///
/// The raw values are stored in settings and presets, so they never change. A stored value that is
/// no longer a case, such as the Log formats in HEVC of 1.3's test builds, reads as no choice.
public enum VideoFormat: String, Codable, CaseIterable, Sendable {
    /// ProRes RAW HQ: demosaicing, white balance and tone are left to the editor.
    case proResRAWHQ
    /// ProRes RAW: as ``proResRAWHQ``, compressed more.
    case proResRAW
    /// Apple Log 2 in ProRes 422 HQ: no tone mapping; noise reduction and demosaicing are the
    /// device's.
    case appleLog2ProRes
    /// Apple Log 2 in ProRes 422.
    case appleLog2ProRes422
    /// Apple Log 2 in ProRes 422 LT.
    case appleLog2ProResLT
    /// Apple Log 2 in ProRes 422 Proxy.
    case appleLog2ProResProxy
    /// Apple Log in ProRes 422 HQ.
    case appleLogProRes
    /// Apple Log in ProRes 422.
    case appleLogProRes422
    /// Apple Log in ProRes 422 LT.
    case appleLogProResLT
    /// Apple Log in ProRes 422 Proxy.
    case appleLogProResProxy
    /// Standard video in ProRes 422 HQ: HDR off, and the device still denoises, sharpens and tone
    /// maps it. An interface labels it as processed, as ``standard``.
    case standardProRes
    /// Standard video in ProRes 422.
    case standardProRes422
    /// Standard video in ProRes 422 LT.
    case standardProResLT
    /// Standard video in ProRes 422 Proxy.
    case standardProResProxy
    /// Standard video: HEVC with HDR off, which the device still denoises, sharpens and tone maps.
    /// It has 10 bits a channel where the camera has such a format, else 8. An interface labels it
    /// "HEVC · Processed" (V39). Every lens that records has it.
    case standard

    /// What the picture is before it is compressed, from the least processed to the most.
    public enum Picture: Equatable, Sendable, CaseIterable {
        /// The sensor's data.
        case raw
        /// The Apple Log 2 curve, in Apple Gamut.
        case appleLog2
        /// The Apple Log curve, in BT.2020 primaries.
        case appleLog
        /// Standard video, which the device processes.
        case standard
    }

    /// The log curves Apple defines for capture (`AVCaptureColorSpace.appleLog` and
    /// `.appleLog2`).
    public enum LogCurve: Equatable, Sendable, CaseIterable {
        /// Apple Log, in BT.2020 primaries.
        case appleLog
        /// Apple Log 2, in Apple Gamut.
        case appleLog2

        /// The curve's name in a movie, which the system writes into the picture's `logs` box so that an
        /// editor knows how to show it (`kCVImageBufferLogTransferFunction_AppleLog` and `..._AppleLog2`,
        /// CVImageBuffer.h).
        var movieName: String {
            switch self {
            case .appleLog: "com.apple.rec2020.apple-log"
            case .appleLog2: "com.apple.apple-wide-gamut.apple-log"
            }
        }
    }

    /// The codecs a recording is written with, from the one that keeps the most to the one that
    /// keeps the least.
    public enum Codec: Equatable, Sendable, CaseIterable {
        /// ProRes RAW HQ.
        case proResRAWHQ
        /// ProRes RAW.
        case proResRAW
        /// ProRes 422 HQ.
        case proRes422HQ
        /// ProRes 422.
        case proRes422
        /// ProRes 422 LT.
        case proRes422LT
        /// ProRes 422 Proxy.
        case proRes422Proxy
        /// HEVC.
        case hevc

        /// Whether it holds the sensor's data: ProRes RAW HQ and ProRes RAW.
        public var isRAW: Bool {
            self == .proResRAWHQ || self == .proResRAW
        }

        /// Whether it is one of the four ProRes 422 codecs.
        public var isProRes422: Bool {
            !isRAW && self != .hevc
        }
    }

    /// What the picture is.
    public var picture: Picture {
        switch self {
        case .proResRAWHQ, .proResRAW: .raw
        case .appleLog2ProRes, .appleLog2ProRes422, .appleLog2ProResLT, .appleLog2ProResProxy: .appleLog2
        case .appleLogProRes, .appleLogProRes422, .appleLogProResLT, .appleLogProResProxy: .appleLog
        case .standardProRes, .standardProRes422, .standardProResLT, .standardProResProxy, .standard: .standard
        }
    }

    /// The log curve the picture is recorded through, or `nil` for RAW and standard video.
    public var logCurve: LogCurve? {
        switch picture {
        case .appleLog2: .appleLog2
        case .appleLog: .appleLog
        case .raw, .standard: nil
        }
    }

    /// The codec.
    public var codec: Codec {
        switch self {
        case .proResRAWHQ: .proResRAWHQ
        case .proResRAW: .proResRAW
        case .appleLog2ProRes, .appleLogProRes, .standardProRes: .proRes422HQ
        case .appleLog2ProRes422, .appleLogProRes422, .standardProRes422: .proRes422
        case .appleLog2ProResLT, .appleLogProResLT, .standardProResLT: .proRes422LT
        case .appleLog2ProResProxy, .appleLogProResProxy, .standardProResProxy: .proRes422Proxy
        case .standard: .hevc
        }
    }

    /// Whether the file holds the sensor's data: ProRes RAW HQ and ProRes RAW.
    public var isRAW: Bool {
        picture == .raw
    }

    /// The formats with one picture, in the order of the cases.
    ///
    /// - Parameter picture: The picture.
    /// - Returns: The formats.
    public static func formats(with picture: Picture) -> [VideoFormat] {
        allCases.filter { $0.picture == picture }
    }

    /// The formats to record instead of this one where it can't be recorded, the nearest first: the
    /// same picture in the next codec that keeps less, then in the next that keeps more, then every
    /// more processed format in the order of the cases.
    ///
    /// So a lens without ProRes 422 LT records ProRes 422 Proxy before it records another picture, and
    /// never a less processed picture than the person chose.
    public var substitutes: [VideoFormat] {
        let same = Self.formats(with: picture)
        let later = same.drop { $0 != self }.dropFirst()
        let earlier = same.prefix { $0 != self }.reversed()
        return Array(later) + Array(earlier) + Self.allCases.drop { $0.picture != picture }.filter { $0.picture != picture }
    }

    /// Whether a picture style may be recorded into the file: standard video, in HEVC and in ProRes
    /// 422 (the maintainer's decision of 2026-12-28). Log and RAW video never take one (decisions V9
    /// and V10).
    public var takesPictureStyles: Bool {
        picture == .standard
    }
}

/// A size video is recorded in, by the name an interface gives it.
///
/// Stability: stable since 1.3.
///
/// The exact pixels are the camera's (``VideoFormatOption/dimensions``). The raw values are stored
/// in settings and presets, so they never change.
public enum VideoResolution: String, Codable, CaseIterable, Sendable {
    /// The sensor's whole 4:3 readout (4224 × 3024 on iPhone 17 Pro).
    case openGate
    /// 3840 × 2160.
    case uhd4K
    /// 1920 × 1080.
    case hd1080

    /// The name of a size the camera reports, or `nil` for a size the package doesn't offer.
    ///
    /// Open gate is any 4:3 size at least as wide as 4K: no other 4:3 video size that large is
    /// known, and a smaller 4:3 size (such as 1440 × 1080) is a crop or a scaled readout.
    ///
    /// - Parameter dimensions: The size, in the sensor's landscape orientation.
    public init?(dimensions: PhotoDimensions) {
        switch (dimensions.width, dimensions.height) {
        case (3840, 2160): self = .uhd4K
        case (1920, 1080): self = .hd1080
        case (let width, let height) where width >= 3840 && width * 3 == height * 4: self = .openGate
        // 4224 × 3024 is 1.397:1, not exactly 4:3 (docs/plans/1.3.0.md, 5.1).
        case (4224, 3024): self = .openGate
        default: return nil
        }
    }
}

/// The apertures a camera takes in one format, and which exposure values it can keep setting itself
/// while the person sets the others.
///
/// Stability: stable since 1.3.
///
/// iOS answers both for each format, not for the lens (`AVCaptureDevice.Format.minLensAperture`,
/// `maxLensAperture` and `supportsExposureModeCustom(lensAperture:duration:iso:)`), so a video format
/// can differ from the photo format (``Lens/aperture``, ``Lens/manualControls``).
public struct FormatExposureSupport: Equatable, Sendable {
    /// The apertures, or `nil` when unknown.
    public let aperture: ApertureRange?

    /// Whether the shutter can be set while the camera keeps setting ISO.
    public let supportsShutterPriority: Bool

    /// Whether ISO can be set while the camera keeps setting the shutter.
    public let supportsISOPriority: Bool

    /// Whether the aperture can be set while the camera keeps setting ISO and the shutter.
    public let supportsAperturePriority: Bool

    /// Creates a description.
    ///
    /// - Parameters:
    ///   - aperture: The apertures, or `nil` when unknown.
    ///   - supportsShutterPriority: Whether shutter priority is supported.
    ///   - supportsISOPriority: Whether ISO priority is supported.
    ///   - supportsAperturePriority: Whether aperture priority is supported.
    public init(
        aperture: ApertureRange?, supportsShutterPriority: Bool, supportsISOPriority: Bool, supportsAperturePriority: Bool
    ) {
        self.aperture = aperture
        self.supportsShutterPriority = supportsShutterPriority
        self.supportsISOPriority = supportsISOPriority
        self.supportsAperturePriority = supportsAperturePriority
    }
}

/// One way a lens can record: a format at a size, with the frame rates it takes.
///
/// Stability: stable since 1.3.
///
/// A ``VideoCaptureBackend`` builds these at run time from what the camera reports; an interface
/// and ``VideoPlan`` read them as plain data (AGENTS.md, "Capabilities are data").
public struct VideoFormatOption: Equatable, Sendable {
    /// Where the recording must be written.
    public enum StorageNeed: Equatable, Sendable, CaseIterable {
        /// Anywhere: the device's own storage is enough.
        case any
        /// An external drive (or storage as fast) only.
        case externalDrive
    }

    /// The format.
    public let format: VideoFormat

    /// The size's name.
    public let resolution: VideoResolution

    /// The size in pixels, in the sensor's landscape orientation.
    public let dimensions: PhotoDimensions

    /// The frame rates offered, in frames per second, rising.
    public let frameRates: [VideoFrameRate]

    /// The stabilization levels the camera has (`AVCaptureDevice.Format.isVideoStabilizationModeSupported(_:)`),
    /// each with the frame rates it has it at, rising. ``VideoStabilization/off`` is never listed.
    public let stabilization: [VideoStabilization: [VideoFrameRate]]

    /// Where the recording must be written.
    public let storageNeed: StorageNeed

    /// The ISO values the camera takes in this format, or `nil` when unknown. It can be narrower
    /// than the photo format's (``Lens/isoRange``).
    public let isoRange: ClosedRange<Double>?

    /// The exposure times the camera takes in this format, in seconds, or `nil` when unknown.
    public let exposureDurationRange: ClosedRange<Double>?

    /// The apertures and priority modes the camera takes in this format, or `nil` when unknown: the
    /// manual controls then offer the photo format's.
    public let exposureSupport: FormatExposureSupport?

    /// Creates an option.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - resolution: The size's name.
    ///   - dimensions: The size in pixels.
    ///   - frameRates: The frame rates offered, in frames per second. Kept rising, once each.
    ///   - stabilization: The stabilization levels, each with its frame rates. Defaults to none. A rate
    ///     the option doesn't have is left out.
    ///   - storageNeed: Where the recording must be written. Defaults to anywhere.
    ///   - isoRange: The ISO values, or `nil` when unknown.
    ///   - exposureDurationRange: The exposure times in seconds, or `nil` when unknown.
    ///   - exposureSupport: The apertures and priority modes, or `nil` when unknown.
    public init(
        format: VideoFormat, resolution: VideoResolution, dimensions: PhotoDimensions, frameRates: [VideoFrameRate],
        stabilization: [VideoStabilization: [VideoFrameRate]] = [:], storageNeed: StorageNeed = .any, isoRange: ClosedRange<Double>? = nil,
        exposureDurationRange: ClosedRange<Double>? = nil, exposureSupport: FormatExposureSupport? = nil
    ) {
        self.format = format
        self.resolution = resolution
        self.dimensions = dimensions
        self.frameRates = Set(frameRates).sorted()
        self.stabilization = stabilization.filter { $0.key != .off }
            .mapValues { Set($0).intersection(frameRates).sorted() }.filter { !$0.value.isEmpty }
        self.storageNeed = storageNeed
        self.isoRange = isoRange
        self.exposureDurationRange = exposureDurationRange
        self.exposureSupport = exposureSupport
    }

    /// The stabilization levels offered at a frame rate.
    ///
    /// - Parameter frameRate: The frame rate.
    /// - Returns: The levels, the weakest first, without ``VideoStabilization/off``; empty for none.
    public func stabilizationLevels(at frameRate: VideoFrameRate) -> [VideoStabilization] {
        stabilization.filter { $0.value.contains(frameRate) }.keys.sorted()
    }
}

/// What each lens of the device can record.
///
/// Stability: stable since 1.3.
public struct VideoCapabilities: Equatable, Sendable {
    /// The options of each lens that can record, by ``Lens/id``.
    public let options: [Lens.ID: [VideoFormatOption]]

    /// A device that can't record.
    public static let none = VideoCapabilities(options: [:])

    /// Creates a description. An option with no frame rate can't record and is left out, and so is
    /// a lens left with no option.
    ///
    /// - Parameter options: The options of each lens, by ``Lens/id``.
    public init(options: [Lens.ID: [VideoFormatOption]]) {
        self.options = options.mapValues { $0.filter { !$0.frameRates.isEmpty } }.filter { !$0.value.isEmpty }
    }

    /// Whether any lens can record. An interface shows nothing of Video while it is `false`.
    public var canRecord: Bool {
        !options.isEmpty
    }

    /// The options of one lens.
    ///
    /// - Parameter lens: The lens's identifier.
    /// - Returns: Its options, or an empty list when it can't record.
    public func options(for lens: Lens.ID) -> [VideoFormatOption] {
        options[lens] ?? []
    }

    /// The formats one lens offers, least processed first, once each.
    ///
    /// - Parameter lens: The lens's identifier.
    /// - Returns: The formats.
    public func formats(for lens: Lens.ID) -> [VideoFormat] {
        let offered = Set(options(for: lens).map(\.format))
        return VideoFormat.allCases.filter(offered.contains)
    }
}
