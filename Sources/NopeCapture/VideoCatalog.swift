import NopeCore

/// One video format of a camera, as plain values (`AVCaptureDevice.Format`), so
/// ``VideoCatalog`` can be tested without a camera.
struct CameraVideoFormat: Equatable, Sendable {
    /// The format's place in `AVCaptureDevice.formats`, by which the hardware finds it again.
    let index: Int
    /// The recorded size in pixels, in the sensor's landscape orientation.
    let dimensions: PhotoDimensions
    /// The pixel format's four characters, such as `x422`.
    let pixelFormat: String
    /// The frame rates the format supports, in frames per second
    /// (`videoSupportedFrameRateRanges`).
    let frameRateRanges: [ClosedRange<Double>]
    /// The log curves the format can record through (`supportedColorSpaces`).
    let logCurves: Set<VideoFormat.LogCurve>
    /// Whether the format can record in a standard dynamic range color space (sRGB, which the
    /// camera records as Rec. 709, or Display P3).
    let supportsStandardRange: Bool
    /// The stabilization levels the format has (`isVideoStabilizationModeSupported(_:)`), without
    /// `VideoStabilization.off`.
    let stabilization: Set<VideoStabilization>
    /// Whether the sensor joins pixels in this format (`isVideoBinned`).
    let isBinned: Bool
    /// The horizontal field of view in degrees (`videoFieldOfView`).
    let fieldOfViewDegrees: Double
    /// The ISO values.
    let isoRange: ClosedRange<Double>
    /// The exposure times, in seconds.
    let exposureDurationRange: ClosedRange<Double>
    /// The apertures and priority modes (`minLensAperture`, `maxLensAperture`,
    /// `supportsExposureModeCustom(lensAperture:duration:iso:)`).
    let exposureSupport: FormatExposureSupport

    /// Creates a format's values.
    ///
    /// - Parameters:
    ///   - index: See ``index``.
    ///   - dimensions: See ``dimensions``.
    ///   - pixelFormat: See ``pixelFormat``.
    ///   - frameRateRanges: See ``frameRateRanges``.
    ///   - logCurves: See ``logCurves``.
    ///   - supportsStandardRange: See ``supportsStandardRange``.
    ///   - stabilization: See ``stabilization``.
    ///   - isBinned: See ``isBinned``.
    ///   - fieldOfViewDegrees: See ``fieldOfViewDegrees``.
    ///   - isoRange: See ``isoRange``.
    ///   - exposureDurationRange: See ``exposureDurationRange``.
    ///   - exposureSupport: See ``exposureSupport``.
    init(
        index: Int, dimensions: PhotoDimensions, pixelFormat: String, frameRateRanges: [ClosedRange<Double>],
        logCurves: Set<VideoFormat.LogCurve>, supportsStandardRange: Bool, stabilization: Set<VideoStabilization>,
        isBinned: Bool, fieldOfViewDegrees: Double, isoRange: ClosedRange<Double>,
        exposureDurationRange: ClosedRange<Double>, exposureSupport: FormatExposureSupport
    ) {
        self.index = index
        self.dimensions = dimensions
        self.pixelFormat = pixelFormat
        self.frameRateRanges = frameRateRanges
        self.logCurves = logCurves
        self.supportsStandardRange = supportsStandardRange
        self.stabilization = stabilization
        self.isBinned = isBinned
        self.fieldOfViewDegrees = fieldOfViewDegrees
        self.isoRange = isoRange
        self.exposureDurationRange = exposureDurationRange
        self.exposureSupport = exposureSupport
    }
}

/// Turns a camera's formats into what an interface offers, and a recording's plan back into the
/// one format to use.
///
/// Which formats a device has is measured by device check VD1. Until it has run, the pixel
/// formats below rest on Apple's documentation, and what is marked as an assumption is one.
enum VideoCatalog {
    /// ProRes RAW's pixel format, `kCVPixelFormatType_96VersatileBayerPacked12` (Apple Developer
    /// Technical Support, forum thread 814335).
    static let rawPixelFormat = "btp2"
    /// 10-bit 4:2:2, `kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange`: the picture ProRes 422
    /// holds.
    static let tenBit422 = "x422"
    /// 10-bit 4:2:0, `kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange`: the picture 10-bit HEVC
    /// holds.
    static let tenBit420 = "x420"
    /// 8-bit 4:2:0, `kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange`: the only picture of a camera
    /// older than iPhone 12's, and of every camera beside its 10-bit formats
    /// (<https://developer.apple.com/wwdc21/10047>).
    static let eightBit420 = "420v"

    /// The frame rates offered, in frames per second, where a format has them
    /// (docs/design/release-1.3.md, section 5).
    static let frameRates: [VideoFrameRate] = [
        .fps23_98, 24, 25, .fps29_97, 30, 48, 50, .fps59_94, 60, 100, 120, 240,
    ]

    /// The fastest 4K ProRes 422 this device's own storage is offered for, in frames per second.
    ///
    /// **Assumption** until device check VD2: Apple's own Camera records ProRes 422 in 4K inside
    /// the device up to this rate, and faster only to a drive. iOS refuses a faster one with "Capturing
    /// 4k60 with ProRes codec on this device is supported only on external storage device" (Apple
    /// Developer Forums, thread 769888), which names ProRes and no one type, so the rule is the same
    /// for ProRes 422 HQ, 422, 422 LT and 422 Proxy.
    static let fastestInternal4KProRes: VideoFrameRate = 30

    /// The fastest ProRes 422 a device with little storage records inside, in frames per second, and
    /// then in 1080p only: "the 128GB model ... supports Apple ProRes video recording up to 1080p at 30
    /// fps" (Apple, TN3104; Apple Support, "About Apple ProRes on iPhone", 109041).
    static let fastestInternalProResOnSmallStorage: VideoFrameRate = 30

    /// The storage below which a device counts as a 128 GB model, in bytes: between 128 GB and the
    /// next size iPhones are sold with, 256 GB.
    static let smallStorageBytes: Int64 = 200_000_000_000

    /// The fastest ProRes 422 an iPad is offered for its own storage, in frames per second, at every
    /// size. Apple's iPad Pro technical specifications name nothing faster: "ProRes video recording up
    /// to 4K at 30 fps (1080p at 30 fps for 256GB storage)" (read 2026-12-29).
    ///
    /// **Assumption** until an iPad Pro is tried (issue #438): that 1080p ProRes above it is refused
    /// inside an iPad. It is offered to a drive.
    static let fastestInternalProResOnIPad: VideoFrameRate = 30

    /// The storage below which an iPad counts as a small model, in bytes: between 256 GB and the next
    /// size iPad Pro is sold with, 512 GB. "ProRes video recording up to 4K at 30 fps (1080p at 30 fps
    /// for 256GB storage)" (Apple, iPad Pro technical specifications, read 2026-12-29).
    ///
    /// **Assumption** until an iPad Pro is tried: that iOS refuses 4K ProRes inside a 256 GB iPad as
    /// it does inside a 128 GB iPhone.
    static let smallStorageBytesOnIPad: Int64 = 400_000_000_000

    /// The storage below which a device records ProRes inside in 1080p only.
    ///
    /// - Parameter model: The hardware model, such as `iPad17,3`.
    /// - Returns: ``smallStorageBytesOnIPad`` for an iPad and ``smallStorageBytes`` for every other
    ///   model, in bytes.
    static func smallStorageBytes(for model: String) -> Int64 {
        model.hasPrefix("iPad") ? smallStorageBytesOnIPad : smallStorageBytes
    }

    /// The pixel formats a video format can be recorded from, best first.
    ///
    /// Which ProRes codecs the camera writes from a format can't be read here: the movie output
    /// lists them only once the camera runs in that format (Apple, TN3104, "Configuring the output").
    /// So every ProRes 422 codec is offered where the lens has a 4:2:2 format, and both ProRes RAW
    /// codecs where it has the RAW one; the hardware asks the output before recording and reports
    /// what it doesn't list (``unwrittenFormats(with:from:listed:)``).
    ///
    /// HEVC is standard video only, and also takes 8-bit pixels, last: a camera without 10-bit
    /// formats, or whose 10-bit formats don't have standard colors, still records it. It is never taken
    /// from a 4:2:2 format: there the movie output lists only the ProRes 422 codecs, and the camera
    /// refused HEVC in 4K at every rate above 30 frames a second (iPhone 16 Pro Max, iOS 27.3.1, 2026-12-29).
    ///
    /// - Parameter format: The format.
    /// - Returns: The pixel formats.
    static func pixelFormats(for format: VideoFormat) -> [String] {
        switch format.codec {
        case .proResRAWHQ, .proResRAW: [rawPixelFormat]
        // Every ProRes 422 codec needs a 10-bit source, and the camera's is 4:2:2 (Apple, TN3104).
        case .proRes422HQ, .proRes422, .proRes422LT, .proRes422Proxy: [tenBit422]
        case .hevc: [tenBit420, eightBit420]
        }
    }

    /// Whether a camera format can record a video format.
    ///
    /// - Parameters:
    ///   - camera: The camera's format.
    ///   - format: The video format.
    /// - Returns: `true` when its pixels and color fit.
    static func canRecord(_ camera: CameraVideoFormat, as format: VideoFormat) -> Bool {
        guard pixelFormats(for: format).contains(camera.pixelFormat) else { return false }
        if let curve = format.logCurve { return camera.logCurves.contains(curve) }
        return format.isRAW || camera.supportsStandardRange
    }

    /// The rates of ``frameRates`` a camera format supports.
    ///
    /// - Parameter camera: The camera's format.
    /// - Returns: The rates, rising.
    static func rates(of camera: CameraVideoFormat) -> [VideoFrameRate] {
        frameRates.filter { rate in camera.frameRateRanges.contains { $0.contains(rate.framesPerSecond) } }
    }

    /// Everything a camera can record.
    ///
    /// One option for each format and size, with the rates of every camera format that records it.
    /// Fast 4K ProRes is a second option for the same size, on a drive only; it comes first, so
    /// that with a drive the whole range is offered (`VideoPlan` takes the first that fits).
    ///
    /// - Parameters:
    ///   - formats: The camera's formats.
    ///   - storageBytes: The size of the device's own storage, in bytes, or `nil` when unknown, which
    ///     counts as large.
    ///   - model: The hardware model, which decides what counts as little storage
    ///     (``smallStorageBytes(for:)``). Defaults to this device's.
    /// - Returns: The options, the least processed format first.
    static func options(
        from formats: [CameraVideoFormat], storageBytes: Int64? = nil, model: String = ReservedStorageRequirement.deviceModel
    ) -> [VideoFormatOption] {
        let hasSmallStorage = storageBytes.map { $0 < smallStorageBytes(for: model) } ?? false
        let isIPad = model.hasPrefix("iPad")
        return VideoFormat.allCases.flatMap { format in
            VideoResolution.allCases.flatMap { resolution in
                options(
                    for: format, at: resolution, from: formats.filter { canRecord($0, as: format) },
                    hasSmallStorage: hasSmallStorage, isIPad: isIPad)
            }
        }
    }

    /// The formats of one picture a camera was found not to write, from the codecs its output lists
    /// while the camera runs in a format for that picture.
    ///
    /// The list says something only of what is recorded from the pixels the camera runs in: in 8-bit
    /// 4:2:0, for standard video in HEVC, the output lists no ProRes, which the same camera writes from
    /// 4:2:2 (iPhone 16 Pro Max, iOS 27.3.1, 2026-12-29). HEVC is never among the formats returned:
    /// standard video has nothing else to fall back to.
    ///
    /// - Parameters:
    ///   - picture: The picture the camera is configured for.
    ///   - pixelFormat: The pixel format the camera runs in (``CameraVideoFormat/pixelFormat``).
    ///   - listed: The codecs the output lists.
    /// - Returns: The formats to offer no longer.
    static func unwrittenFormats(
        with picture: VideoFormat.Picture, from pixelFormat: String, listed: Set<VideoFormat.Codec>
    ) -> Set<VideoFormat> {
        formatsJudged(with: picture, from: pixelFormat).filter { !listed.contains($0.codec) }
    }

    /// The formats of a picture an output's list says something of: those recorded from the pixels the
    /// camera runs in, without HEVC.
    ///
    /// - Parameters:
    ///   - picture: The picture.
    ///   - pixelFormat: The pixel format the camera runs in.
    /// - Returns: The formats.
    private static func formatsJudged(with picture: VideoFormat.Picture, from pixelFormat: String) -> Set<VideoFormat> {
        Set(VideoFormat.formats(with: picture).filter { $0.codec != .hevc && pixelFormats(for: $0).contains(pixelFormat) })
    }

    /// What a camera was found not to write, after it was configured once more.
    ///
    /// The newest finding replaces the earlier one for the same picture and pixels, because the output's
    /// list depends on the camera's format: a codec missing at one size may be there at another. A camera
    /// configured with other pixels changes nothing.
    ///
    /// - Parameters:
    ///   - known: The formats found so far.
    ///   - picture: The picture the camera is configured for.
    ///   - pixelFormat: The pixel format the camera runs in.
    ///   - listed: The codecs the output lists now.
    /// - Returns: The formats to offer no longer.
    static func unwrittenFormats(
        _ known: Set<VideoFormat>, afterConfiguring picture: VideoFormat.Picture, from pixelFormat: String,
        listed: Set<VideoFormat.Codec>
    ) -> Set<VideoFormat> {
        known.subtracting(formatsJudged(with: picture, from: pixelFormat))
            .union(unwrittenFormats(with: picture, from: pixelFormat, listed: listed))
    }

    /// The options of one format at one size.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - resolution: The size.
    ///   - formats: The camera's formats that can record it.
    ///   - hasSmallStorage: Whether the device is a small model: a 128 GB iPhone or a 256 GB iPad.
    ///   - isIPad: Whether the device is an iPad.
    /// - Returns: None, one, or two when some rates need a drive.
    private static func options(
        for format: VideoFormat, at resolution: VideoResolution, from formats: [CameraVideoFormat], hasSmallStorage: Bool,
        isIPad: Bool
    ) -> [VideoFormatOption] {
        guard let first = formats.first(where: { VideoResolution(dimensions: $0.dimensions) == resolution }) else { return [] }
        // Only the formats of the size the option names: open gate covers several sizes, and
        // ``format(for:from:)`` records with a format of exactly this one, so a rate or a limit of
        // another size's format would be offered and then not found.
        let sized = formats.filter { $0.dimensions == first.dimensions }
        let rates = Set(sized.flatMap(rates(of:))).sorted()
        // The levels of the formats each rate is recorded with, so that turning stabilization on never
        // changes the pixels to fewer bits or joined ones (``candidates(for:rate:from:)``).
        let levelsByRate = rates.map { rate in
            (rate: rate, levels: Set(candidates(for: format, rate: rate, from: sized).flatMap(\.stabilization)))
        }
        let stabilization = Dictionary(
            uniqueKeysWithValues: VideoStabilization.allCases.map { level in
                (level, levelsByRate.filter { $0.levels.contains(level) }.map(\.rate))
            })
        let option = { (rates: [VideoFrameRate], need: VideoFormatOption.StorageNeed) in
            // The limits every one of the formats has, so a value offered is accepted whichever
            // is used.
            VideoFormatOption(
                format: format, resolution: resolution, dimensions: first.dimensions, frameRates: rates,
                stabilization: stabilization, storageNeed: need,
                isoRange: common(sized.map(\.isoRange)), exposureDurationRange: common(sized.map(\.exposureDurationRange)),
                exposureSupport: common(sized.map(\.exposureSupport)))
        }
        let inside = rates.filter {
            canRecordInside(format, at: resolution, rate: $0, hasSmallStorage: hasSmallStorage, isIPad: isIPad)
        }
        var options: [VideoFormatOption] = []
        if inside.count < rates.count { options.append(option(rates, .externalDrive)) }
        if !inside.isEmpty { options.append(option(inside, .any)) }
        return options
    }

    /// Whether the device's own storage is offered for a recording. **Assumption** until device
    /// check VD2: ProRes RAW and open gate ProRes need a drive, and 4K ProRes above
    /// ``fastestInternal4KProRes``. From Apple's documentation: a 128 GB model records ProRes inside in
    /// 1080p only, up to ``fastestInternalProResOnSmallStorage``. The four ProRes 422 codecs follow
    /// one rule, and the two ProRes RAW codecs another.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - resolution: The size.
    ///   - rate: The frame rate.
    ///   - hasSmallStorage: Whether the device is a 128 GB model. Defaults to `false`.
    ///   - isIPad: Whether the device is an iPad, which records ProRes inside up to
    ///     ``fastestInternalProResOnIPad`` at every size. Defaults to `false`.
    /// - Returns: `false` when only a drive is offered.
    static func canRecordInside(
        _ format: VideoFormat, at resolution: VideoResolution, rate: VideoFrameRate, hasSmallStorage: Bool = false,
        isIPad: Bool = false
    ) -> Bool {
        if format.codec == .hevc { return true }
        if format.isRAW { return false }
        if isIPad, rate > fastestInternalProResOnIPad { return false }
        switch resolution {
        case .openGate: return false
        case .uhd4K: return !hasSmallStorage && rate <= fastestInternal4KProRes
        case .hd1080: return !hasSmallStorage || rate <= fastestInternalProResOnSmallStorage
        }
    }

    /// The part several ranges share.
    ///
    /// - Parameter ranges: The ranges.
    /// - Returns: `nil` when they share none.
    static func common(_ ranges: [ClosedRange<Double>]) -> ClosedRange<Double>? {
        guard let lower = ranges.map(\.lowerBound).max(), let upper = ranges.map(\.upperBound).min(), lower <= upper else {
            return nil
        }
        return lower...upper
    }

    /// What several formats all support.
    ///
    /// - Parameter supports: What each supports.
    /// - Returns: The apertures and the priority modes they share.
    static func common(_ supports: [FormatExposureSupport]) -> FormatExposureSupport {
        FormatExposureSupport(
            aperture: common(supports.compactMap(\.aperture)),
            supportsShutterPriority: supports.allSatisfy(\.supportsShutterPriority),
            supportsISOPriority: supports.allSatisfy(\.supportsISOPriority),
            supportsAperturePriority: supports.allSatisfy(\.supportsAperturePriority))
    }

    /// The part several apertures share, with the stops every one of them recommends, or its two ends
    /// when they recommend none in common.
    ///
    /// - Parameter apertures: The apertures.
    /// - Returns: `nil` when they share none.
    static func common(_ apertures: [ApertureRange]) -> ApertureRange? {
        guard let range = common(apertures.map { $0.minimumFNumber...$0.maximumFNumber }) else { return nil }
        let stops = apertures[0].recommendedStops.filter { stop in
            range.contains(stop) && apertures.allSatisfy { $0.recommendedStops.contains(stop) }
        }
        let ends = range.lowerBound < range.upperBound ? [range.lowerBound, range.upperBound] : [range.lowerBound]
        return ApertureRange(
            minimumFNumber: range.lowerBound, maximumFNumber: range.upperBound, recommendedStops: stops.isEmpty ? ends : stops)
    }

    /// The camera format to record a plan with: the pixel format that fits the codec best, then
    /// one that doesn't join pixels, then the widest view that has the plan's stabilization level.
    ///
    /// - Parameters:
    ///   - plan: What to record.
    ///   - formats: The camera's formats.
    /// - Returns: The format, or `nil` when none fits.
    static func format(for plan: VideoPlan, from formats: [CameraVideoFormat]) -> CameraVideoFormat? {
        let sized = formats.filter { canRecord($0, as: plan.format) && $0.dimensions == plan.option.dimensions }
        return candidates(for: plan.format, rate: plan.frameRate, from: sized)
            .filter { !plan.stabilizes || $0.stabilization.contains(plan.stabilization) }
            .max { $0.fieldOfViewDegrees < $1.fieldOfViewDegrees }
    }

    /// The camera formats a video can be recorded with, equal in what the pixels are: of the pixel
    /// format that fits the codec best, and not joined where the camera has one that isn't. They differ
    /// in their view and in the stabilization levels they have.
    ///
    /// - Parameters:
    ///   - format: The video format.
    ///   - rate: The frame rate.
    ///   - formats: The camera's formats of one size that can record it.
    /// - Returns: The formats, in the camera's order; empty when none has the rate.
    static func candidates(
        for format: VideoFormat, rate: VideoFrameRate, from formats: [CameraVideoFormat]
    ) -> [CameraVideoFormat] {
        let fitting = formats.filter { rates(of: $0).contains(rate) }
        for pixelFormat in pixelFormats(for: format) {
            let same = fitting.filter { $0.pixelFormat == pixelFormat }
            let unjoined = same.filter { !$0.isBinned }
            if !same.isEmpty { return unjoined.isEmpty ? same : unjoined }
        }
        return []
    }
}
