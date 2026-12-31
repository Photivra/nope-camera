import Foundation

/// The video choices an app makes for everyone (principle 211): which formats it offers, and which
/// it records in before the person chooses.
///
/// Stability: stable since 1.3.
///
/// There is no default (decision 209): an app passes its options to ``VideoModel``. What stays
/// fixed whatever an app passes: video HDR, Cinematic video, Center Stage and spatial video are
/// never turned on, and a format is offered only where the camera has it.
///
/// ```swift
/// let options = VideoOptions(
///     offeredFormats: Set(VideoFormat.allCases), preferredFormats: [.appleLog2ProRes, .appleLogProRes, .standardProRes, .standard],
///     hevcDataRate: .high, clipNames: ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G"))
/// ```
public struct VideoOptions: Equatable, Sendable {
    /// The formats the app offers.
    public let offeredFormats: Set<VideoFormat>

    /// The formats a lens records in while the person has chosen none, best first. A lens with
    /// none of them records in its least processed one.
    public let preferredFormats: [VideoFormat]

    /// How much data HEVC video may use.
    public let hevcDataRate: HEVCDataRate

    /// Whether Photo and Video each keep their own ISO, shutter speed and aperture set by hand, so a
    /// shutter for a video doesn't reach a photo, nor the other way around. Focus, white balance,
    /// exposure compensation and metering are shared either way. `false` shares all of them.
    public let keepsExposurePerMode: Bool

    /// How clips on a drive are named while the person has them named (``VideoSettings/namesClips``).
    public let clipNames: ClipNamePattern

    /// Whether every recording has the largest size the lens has in the format, at the frame rate
    /// and with the stabilization in use, on the storage it is written to, so that the person
    /// chooses no size: ``VideoSettings/resolution`` is then left unread,
    /// ``VideoChoices/resolutions`` is empty, and ``VideoChoices/frameRates`` and
    /// ``VideoChoices/stabilizationLevels`` list what the format has in any size. `false` leaves
    /// the size to the person.
    public let recordsLargestSize: Bool

    /// Whether the app lets the person take a photo during a recording. `false` leaves
    /// ``VideoSettings/photoWhileRecording`` unread, so the camera isn't set up for a photo in Video
    /// whatever is stored, and ``CameraModel/canTakePhotoWhileRecording`` stays `false`.
    public let offersPhotoWhileRecording: Bool

    /// Creates options. Every argument but the last three is required: the package chooses none.
    ///
    /// - Parameters:
    ///   - offeredFormats: The formats the app offers.
    ///   - preferredFormats: The formats to start with, best first.
    ///   - hevcDataRate: How much data HEVC video may use.
    ///   - clipNames: How clips on a drive are named.
    ///   - keepsExposurePerMode: Whether Photo and Video each keep their own ISO, shutter speed and
    ///     aperture. `true` by default.
    ///   - recordsLargestSize: Whether the size is always the largest, with no choice. `false` by
    ///     default: the person chooses the size.
    ///   - offersPhotoWhileRecording: Whether a photo can be taken during a recording. `true` by
    ///     default: the person's setting decides.
    public init(
        offeredFormats: Set<VideoFormat>, preferredFormats: [VideoFormat], hevcDataRate: HEVCDataRate,
        clipNames: ClipNamePattern, keepsExposurePerMode: Bool = true, recordsLargestSize: Bool = false,
        offersPhotoWhileRecording: Bool = true
    ) {
        self.offersPhotoWhileRecording = offersPhotoWhileRecording
        self.recordsLargestSize = recordsLargestSize
        self.offeredFormats = offeredFormats
        self.preferredFormats = preferredFormats
        self.hevcDataRate = hevcDataRate
        self.keepsExposurePerMode = keepsExposurePerMode
        self.clipNames = clipNames
    }
}

/// How much data HEVC video may use: more data is less compression, and a larger file.
///
/// Stability: stable since 1.3.
public enum HEVCDataRate: Equatable, Sendable, CaseIterable {
    /// What iOS chooses for the camera's format.
    case system
    /// What a dedicated camera uses at its highest quality, or what iOS chooses where that is more.
    ///
    /// The rates are the highest Sony's ILCE-7RM5 offers for 10-bit 4:2:0 HEVC at 3840 × 2160: 100
    /// megabits a second at 24p and 150 at 60p, and above 60p the camera's highest HEVC rate, 200
    /// (<https://helpguide.sony.net/ilc/2310/v1/en/contents/0412B_movie_setting.html>). Other sizes
    /// get as much for each pixel. **Assumption:** that an iPhone's encoder accepts and holds these
    /// rates; device check VS1 measures it.
    case high

    /// The rate to ask the encoder for.
    ///
    /// - Parameters:
    ///   - pixelCount: The pixels of a frame.
    ///   - frameRate: The rate the file plays at, in frames per second.
    /// - Returns: The bits a second, or `nil` to leave it to iOS.
    func bitsPerSecond(pixelCount: Int, frameRate: VideoFrameRate) -> Int? {
        guard self == .high else { return nil }
        let megabits =
            switch frameRate {
            case ...30: 100
            case ...60: 150
            default: 200
            }
        return Int(Double(megabits) * 1_000_000 * Double(pixelCount) / (3840 * 2160))
    }
}

/// What the next recording will be, worked out from the person's settings, the lens and the
/// storage: the one place those are combined.
///
/// Stability: stable since 1.3.
///
/// The camera is configured with it, the format line shows it, and the file is made with it, so
/// the three always agree.
public struct VideoPlan: Equatable, Sendable {
    /// The camera's option: format, size and ranges.
    public let option: VideoFormatOption

    /// The camera's frame rate, in frames per second: one of the option's. In a time-lapse it is
    /// the nearest to the playback rate, and only some of its frames are recorded.
    public let frameRate: VideoFrameRate

    /// The time-lapse, or `nil` for a recording of every frame.
    public let timeLapse: TimeLapse?

    /// The stabilization in use: the person's level where the format has it at this frame rate, else
    /// the strongest weaker one it has, else none.
    public private(set) var stabilization: VideoStabilization

    /// Whether the picture is steadied, at any level.
    public var stabilizes: Bool { stabilization != .off }

    /// Whether sound is recorded: the setting is on, the microphone is allowed, and the recording
    /// isn't a time-lapse (decision V36).
    public let recordsSound: Bool

    /// The channels sound is recorded in.
    public let soundChannels: VideoSettings.SoundChannels

    /// Whether the sound is asked for without compression
    /// (``VideoSettings/recordsUncompressedSound``); `false` for a recording without sound.
    public let recordsUncompressedSound: Bool

    /// Whether the system processes the sound as it does for a video recording
    /// (``VideoSettings/usesSystemSoundProcessing``); `false` for a recording without sound, and
    /// while the least processed sound is asked for.
    public let usesSystemSoundProcessing: Bool

    /// Whether the camera may reduce the noise of the recording in low light
    /// (``VideoSettings/reducesLowLightNoise``). A backend turns it on only where the camera has
    /// it, and turns it off everywhere else.
    public let reducesLowLightNoise: Bool

    /// Whether the person chose another format, which this lens or storage doesn't have. The
    /// format line then says which one is recorded instead.
    public let replacesChosenFormat: Bool

    /// The data rate the encoder is asked for, in bits per second, or `nil` to leave it to iOS: the
    /// app's ``VideoOptions/hevcDataRate`` for HEVC, always `nil` for ProRes, whose rate its codec
    /// sets.
    public let bitsPerSecond: Int?

    /// The format.
    public var format: VideoFormat { option.format }

    /// Whether a photo can be taken while this is recorded. Not in Apple Log 2: the photo output is
    /// inactive while a camera records it (Apple, `AVCaptureColorSpace.appleLog2`).
    public var allowsPhotos: Bool { format.logCurve != .appleLog2 }

    /// Whether the camera records with one white balance held for the whole recording: ProRes RAW, which
    /// leaves the white balance to the editor.
    public var holdsWhiteBalance: Bool { format.isRAW }

    /// The rate the file plays at, in frames per second: the rate recorded, also for slow motion
    /// (decision V16), and a time-lapse's playback rate. The timecode counts at it.
    public var fileFrameRate: VideoFrameRate { timeLapse.map { VideoFrameRate($0.playbackRate) } ?? frameRate }

    /// The fastest rate every player shows at the speed it was recorded, in frames per second. Apple
    /// says only that some apps play "120fps or higher" in slow motion
    /// (`AVMetadataKey.quickTimeMetadataKeyFullFrameRatePlaybackIntent`), so every rate above the
    /// usual ones counts as high.
    public static let fastestUsualFrameRate: VideoFrameRate = 60

    /// Whether players may slow the recording down, so that the file has to say how it is meant to be
    /// played (``VideoSettings/slowMotionPlayback``).
    public var isHighFrameRate: Bool { fileFrameRate > Self.fastestUsualFrameRate }

    /// How long the recording was paused in all, counting only pauses it went on after; zero for one
    /// unbroken take, and before a recording is finished. Set for the finished file
    /// (``SavedRecording/plan``), whichever way the file was made.
    public var timePaused = Duration.zero

    /// Whether the recording was paused and resumed, so that its file joins what was recorded at
    /// different times.
    public var wasPausedAndResumed: Bool { timePaused > .zero }

    /// The fastest rate two files of a 4K video are recorded at together, in frames per second: one with a
    /// picture style and the unmodified one (``VideoSettings/alsoSavesUnmodified``).
    ///
    /// Measured on an iPhone 16 Pro Max, iOS 27.2, in HEVC: its encoder keeps up with about 86 4K frames a
    /// second while the camera runs, and two files at 60 fps need 120, so about three frames in ten were
    /// lost. With one file at 60 fps, and with two at 30, none was. No app can raise it. A size larger than
    /// 4K has its own limit (``fastestRateOfTwoOpenGateFiles``).
    public static let fastestRateOfTwoFiles: VideoFrameRate = 30

    /// The fastest rate two files of a video larger than 4K, which is open gate, are recorded at together, in
    /// frames per second (``fastestRateOfTwoFiles`` is 4K's).
    ///
    /// At 30 fps an iPhone 16 Pro Max, iOS 27.2, lost about 8% of the frames of both files in six takes of
    /// six (4032 × 3024, HEVC, 2026-12-31).
    ///
    /// **Assumption:** 25 fps loses none. By the pixels, 86 frames of 4K a second are about 58 of open gate,
    /// and two files at 25 fps need 50; not measured yet.
    public static let fastestRateOfTwoOpenGateFiles: VideoFrameRate = 25

    /// Whether the encoder keeps up with two files at once in this size, at this rate. A size smaller than
    /// 4K isn't limited.
    ///
    /// - Parameters:
    ///   - size: The size.
    ///   - rate: The frame rate.
    /// - Returns: `false` for a rate above the size's limit.
    private static func keepsUpWithTwoFiles(_ size: VideoFormatOption, at rate: VideoFrameRate) -> Bool {
        let pixels = size.dimensions.pixelCount
        guard pixels >= mostPixelsCompared else { return true }
        return rate <= (pixels > mostPixelsCompared ? fastestRateOfTwoOpenGateFiles : fastestRateOfTwoFiles)
    }

    /// The rates too fast for two files at once: those some size of 4K or larger has, and none of these
    /// keeps up with. A rate that only a smaller size has isn't limited.
    ///
    /// - Parameter sizes: The sizes the recording can have.
    /// - Returns: The rates, rising. Empty when the sizes have no other rate, which a recording then keeps.
    static func ratesTooFastForTwoFiles(of sizes: [VideoFormatOption]) -> [VideoFrameRate] {
        let large = sizes.filter { $0.dimensions.pixelCount >= mostPixelsCompared }
        let tooFast = frameRates(of: large).filter { rate in
            !large.contains { $0.frameRates.contains(rate) && keepsUpWithTwoFiles($0, at: rate) }
        }
        return tooFast == frameRates(of: sizes) ? [] : tooFast
    }

    /// The sizes two files at once are recorded in at a rate, for an app that always records the largest
    /// size: open gate gives way to 4K at a rate only 4K keeps up with, so the person's rate stays.
    ///
    /// - Parameters:
    ///   - sizes: The sizes the recording can have.
    ///   - rate: The frame rate, or `nil` when there is none.
    /// - Returns: The sizes that keep up, or all of them when none of 4K or larger does.
    static func sizesOfTwoFiles(_ sizes: [VideoFormatOption], at rate: VideoFrameRate?) -> [VideoFormatOption] {
        guard let rate, !ratesTooFastForTwoFiles(of: sizes).contains(rate) else { return sizes }
        let keepingUp = sizes.filter { $0.frameRates.contains(rate) && keepsUpWithTwoFiles($0, at: rate) }
        return keepingUp.isEmpty ? sizes : keepingUp
    }

    /// Whether a recording makes two files at once: one with a picture style and the unmodified one.
    ///
    /// A time-lapse isn't counted: its frames come slower than any video's.
    ///
    /// - Parameters:
    ///   - settings: The person's choices.
    ///   - format: The format recorded.
    ///   - usesPictureStyle: Whether a picture style is chosen that a video takes.
    /// - Returns: `true` when it makes two.
    static func makesTwoFiles(_ settings: VideoSettings, format: VideoFormat, usesPictureStyle: Bool) -> Bool {
        usesPictureStyle && settings.alsoSavesUnmodified && format.takesPictureStyles && !settings.isTimeLapse
    }

    /// Works out the next recording.
    ///
    /// The format is the person's where the lens has it and the storage can take it. Otherwise it
    /// is the nearest that can be recorded (``VideoFormat/substitutes``): the same picture in another
    /// codec, then the next more processed one, and failing that the least processed.
    /// Without a choice it is the first of the app's
    /// ``VideoOptions/preferredFormats`` that can be recorded, else the least processed. The size
    /// is the person's, else the format's largest; the frame rate the person's, else the format's
    /// nearest, the lower of two as near. A time-lapse asks for its playback rate instead.
    ///
    /// An app that always records the largest size (``VideoOptions/recordsLargestSize``) turns the
    /// last two around: the frame rate is the person's, else the nearest the format has in any
    /// size, and the size is the largest that has that rate and the person's stabilization, or the
    /// strongest weaker level any size has.
    ///
    /// While the recording makes two files, one with a picture style and the unmodified one, a 4K video is
    /// recorded at up to ``fastestRateOfTwoFiles`` and open gate at up to ``fastestRateOfTwoOpenGateFiles``.
    /// An app that always records the largest size takes 4K at the rates between them. The person's own rate
    /// and the largest size come back with one file.
    ///
    /// - Parameters:
    ///   - settings: The person's choices.
    ///   - options: What the lens can record.
    ///   - app: The app's own choices.
    ///   - hasDrive: Whether the recording will be written to a connected external drive.
    ///   - microphoneIsAllowed: Whether the app may use the microphone.
    ///   - recordsProResInside: Whether the device's own storage takes ProRes now: `false` where that needs
    ///     space that isn't set aside (``ReservedVideoStorage/isRequired``). Defaults to `true`.
    ///   - usesPictureStyle: Whether a picture style is chosen that a video takes, in a format that has one.
    ///     Defaults to `false`.
    /// - Returns: `nil` when the lens can record nothing the app offers on this storage.
    public init?(
        settings: VideoSettings, options: [VideoFormatOption], app: VideoOptions, hasDrive: Bool, microphoneIsAllowed: Bool,
        recordsProResInside: Bool = true, usesPictureStyle: Bool = false
    ) {
        let usable = options.filter {
            app.offeredFormats.contains($0.format) && !$0.frameRates.isEmpty
                && $0.fits(hasDrive: hasDrive, recordsProResInside: recordsProResInside)
        }
        let formats = VideoFormat.allCases.filter { format in usable.contains { $0.format == format } }
        let timeLapse = TimeLapse(settings), playbackRate = timeLapse.map { VideoFrameRate($0.playbackRate) }
        let wanted = playbackRate ?? settings.frameRate
        let largest = Self.formatsOfTheLargestSize(in: usable, at: wanted, stabilized: settings.stabilization)
        let format = Self.format(
            chosen: settings.format, from: app.recordsLargestSize ? formats.filter(largest.contains) : formats,
            orChosenFrom: formats, preferred: app.preferredFormats)
        let sizes = usable.filter { $0.format == format }
        let makesTwoFiles = format.map { Self.makesTwoFiles(settings, format: $0, usesPictureStyle: usesPictureStyle) } ?? false
        // The rate the recording gets of those some sizes have.
        func rate(in sizes: [VideoFormatOption]) -> VideoFrameRate? {
            let tooFast = makesTwoFiles ? Self.ratesTooFastForTwoFiles(of: sizes) : []
            return Self.nearest(to: wanted, in: Self.frameRates(of: sizes).filter { !tooFast.contains($0) })
        }
        let largestRate = rate(in: sizes)
        guard
            let option = app.recordsLargestSize
                ? Self.largest(
                    of: makesTwoFiles ? Self.sizesOfTwoFiles(sizes, at: largestRate) : sizes, at: largestRate,
                    stabilized: settings.stabilization)
                : sizes.first(where: { $0.resolution == settings.resolution }) ?? Self.largest(of: sizes, at: nil),
            let rate = app.recordsLargestSize ? largestRate : rate(in: [option])
        else { return nil }
        self.option = option
        self.timeLapse = timeLapse
        frameRate = rate
        stabilization = settings.stabilization.nearest(in: option.stabilizationLevels(at: rate))
        recordsSound = settings.recordsSound && microphoneIsAllowed && timeLapse == nil
        soundChannels = settings.soundChannels
        recordsUncompressedSound = recordsSound && settings.recordsUncompressedSound
        usesSystemSoundProcessing = recordsSound && settings.usesSystemSoundProcessing
        reducesLowLightNoise = settings.reducesLowLightNoise
        replacesChosenFormat = settings.format != nil && settings.format != format
        bitsPerSecond =
            option.format.codec == .hevc
            ? app.hevcDataRate.bitsPerSecond(
                pixelCount: option.dimensions.pixelCount, frameRate: playbackRate ?? rate) : nil
    }

    /// The plan as the camera carried it out, for what is said about the finished file.
    ///
    /// Honesty: a file is never said to be steadied less, or more, than the camera reports, and one with
    /// a pause in it is never said to be one unbroken take.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - timePaused: See ``timePaused``.
    /// - Returns: The plan with the recording's own stabilization, where the camera reported one, and its
    ///   pauses.
    func carriedOut(by movie: RecordedMovie, timePaused: Duration) -> VideoPlan {
        var plan = self
        plan.timePaused = timePaused
        plan.stabilization = movie.stabilization ?? stabilization
        return plan
    }

    /// Chooses the format.
    ///
    /// - Parameters:
    ///   - chosen: The person's choice, or `nil`.
    ///   - starting: The formats the app may start in without a choice, least processed first.
    ///   - formats: The formats that can be recorded, least processed first.
    ///   - preferred: The app's own choices, best first.
    /// - Returns: The format, or `nil` when there is none.
    static func format(
        chosen: VideoFormat?, from starting: [VideoFormat], orChosenFrom formats: [VideoFormat], preferred: [VideoFormat]
    ) -> VideoFormat? {
        guard let chosen else { return preferred.first(where: starting.contains) ?? starting.first }
        return ([chosen] + chosen.substitutes).first(where: formats.contains) ?? formats.first
    }

    /// The formats that give up nothing in size: those whose frame rate is as near to the one asked
    /// for as any format's, that steady the picture as nearly as asked as any of those, and whose
    /// largest size at that rate has as many pixels as any of them. A stabilization level comes
    /// before the size here as it does within one format (``largest(of:at:stabilized:)``).
    ///
    /// Open gate counts as no more than 4K here (``mostPixelsCompared``). Its extra pixels are the
    /// picture above and below 16:9, not a finer picture, and without a drive only HEVC has it, so
    /// counted whole it would start every such lens in HEVC (the maintainer's decision of 2026-12-29).
    /// The recording still has open gate where the format has it.
    ///
    /// An app that always records the largest size starts only in one of these, so that its
    /// preferred format never costs the person a size another format would have given.
    ///
    /// - Parameters:
    ///   - sizes: Every size that can be recorded, of every format.
    ///   - rate: The frame rate asked for.
    ///   - level: The stabilization asked for.
    /// - Returns: The formats; empty when nothing can be recorded.
    static func formatsOfTheLargestSize(
        in sizes: [VideoFormatOption], at rate: VideoFrameRate, stabilized level: VideoStabilization
    ) -> Set<VideoFormat> {
        typealias Pick = (format: VideoFormat, distance: Double, steadied: VideoStabilization, pixels: Int)
        let picks = Dictionary(grouping: sizes, by: \.format).compactMap { format, sizes -> Pick? in
            guard
                let nearestRate = Self.nearest(to: rate, in: Self.frameRates(of: sizes)),
                let size = Self.largest(of: sizes, at: nearestRate, stabilized: level)
            else { return nil }
            return (
                format, abs(nearestRate.framesPerSecond - rate.framesPerSecond),
                level.nearest(in: size.stabilizationLevels(at: nearestRate)),
                min(size.dimensions.pixelCount, Self.mostPixelsCompared)
            )
        }
        let atTheRate = picks.filter { pick in picks.allSatisfy { pick.distance <= $0.distance } }
        let steadiest = atTheRate.filter { pick in atTheRate.allSatisfy { pick.steadied >= $0.steadied } }
        return Set(steadiest.filter { pick in steadiest.allSatisfy { pick.pixels >= $0.pixels } }.map(\.format))
    }

    /// The number of pixels past which a size is no reason to start in another format: 4K's,
    /// 3840 × 2160 (``VideoResolution/uhd4K``).
    static let mostPixelsCompared = 3840 * 2160

    /// Every frame rate some size has.
    ///
    /// - Parameter sizes: One format's sizes.
    /// - Returns: The rates, rising, each once.
    static func frameRates(of sizes: [VideoFormatOption]) -> [VideoFrameRate] {
        sizes.flatMap(\.frameRates).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
            .sorted { $0.framesPerSecond < $1.framesPerSecond }
    }

    /// The largest size, by its number of pixels, among those that steady the picture as nearly as
    /// asked: a level a smaller size has is not given up for a larger size without it.
    ///
    /// - Parameters:
    ///   - sizes: One format's sizes.
    ///   - rate: The frame rate the size must have, or `nil` for any.
    ///   - level: The stabilization asked for at that rate. ``VideoStabilization/off`` asks for none.
    /// - Returns: The size, or `nil` when no size has the rate.
    static func largest(
        of sizes: [VideoFormatOption], at rate: VideoFrameRate?, stabilized level: VideoStabilization = .off
    ) -> VideoFormatOption? {
        let steadied = { (size: VideoFormatOption) in
            rate.map { level.nearest(in: size.stabilizationLevels(at: $0)) } ?? .off
        }
        let sizes = sizes.filter { size in rate.map(size.frameRates.contains) ?? true }
        let strongest = sizes.map(steadied).max()
        return sizes.filter { steadied($0) == strongest }.max { $0.dimensions.pixelCount < $1.dimensions.pixelCount }
    }

    /// The nearest rate, the lower of two as near.
    ///
    /// - Parameters:
    ///   - rate: The rate asked for.
    ///   - rates: The rates offered, rising.
    /// - Returns: The rate, or `nil` when none is offered.
    static func nearest(to rate: VideoFrameRate, in rates: [VideoFrameRate]) -> VideoFrameRate? {
        let distance = { (other: VideoFrameRate) in abs(other.framesPerSecond - rate.framesPerSecond) }
        return rates.min { distance($0) < distance($1) }
    }

    /// The lens as the camera sees it while it records with this plan: the same lens, with the
    /// video format's ISO, exposure times, apertures and priority modes, so the manual controls offer what the camera takes.
    ///
    /// An exposure can't be longer than a frame lasts, so the longest is cut to the frame's
    /// duration (an assumption until device check VS1 measures the real range).
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The lens with the video ranges.
    func lens(_ lens: Lens) -> Lens {
        lens.withExposureRanges(
            iso: option.isoRange ?? lens.isoRange,
            duration: Self.duration(option.exposureDurationRange ?? lens.exposureDurationRange, frameRate: frameRate),
            support: option.exposureSupport)
    }

    /// An exposure range cut to one frame's duration.
    ///
    /// - Parameters:
    ///   - range: The camera's range in seconds, or `nil` when unknown.
    ///   - frameRate: The frame rate.
    /// - Returns: The range, or `nil` when unknown.
    static func duration(_ range: ClosedRange<Double>?, frameRate: VideoFrameRate) -> ClosedRange<Double>? {
        guard let range else { return nil }
        return range.lowerBound...max(range.lowerBound, min(range.upperBound, 1 / frameRate.framesPerSecond))
    }
}

extension VideoFormatOption {
    /// Whether the storage in use takes a recording of this option.
    ///
    /// - Parameters:
    ///   - hasDrive: Whether it will be written to a connected external drive.
    ///   - recordsProResInside: Whether the device's own storage takes ProRes now.
    /// - Returns: `false` when it needs a drive, or space on the device that isn't set aside.
    func fits(hasDrive: Bool, recordsProResInside: Bool) -> Bool {
        hasDrive || (storageNeed == .any && (format.codec == .hevc || recordsProResInside))
    }
}

extension Lens {
    /// A copy of the lens with other exposure limits.
    ///
    /// - Parameters:
    ///   - iso: The ISO values, or `nil` when unknown.
    ///   - duration: The exposure times in seconds, or `nil` when unknown.
    ///   - support: The apertures and priority modes, or `nil` to keep the lens's.
    /// - Returns: The copy.
    func withExposureRanges(
        iso: ClosedRange<Double>?, duration: ClosedRange<Double>?, support: FormatExposureSupport?
    ) -> Lens {
        Lens(
            id: id, kind: kind, bayerRAWFormat: bayerRAWFormat, processedFallback: processedFallback,
            magnification: magnification, isoRange: iso, exposureDurationRange: duration,
            aperture: support?.aperture ?? aperture,
            maxBracketedPhotoCount: maxBracketedPhotoCount, photoDimensions: photoDimensions,
            manualControls: support.map(manualControls.withPriorities(of:)) ?? manualControls,
            equivalentFocalLength: equivalentFocalLength, flashModes: flashModes,
            hasTorch: hasTorch, distortionCorrection: distortionCorrection, minimumFocusDistance: minimumFocusDistance,
            reportsStabilization: reportsStabilization, reportsFlicker: reportsFlicker, display: display)
    }
}

extension ManualCapabilities {
    /// A copy with a format's priority modes.
    ///
    /// - Parameter support: What the format supports.
    /// - Returns: The copy.
    func withPriorities(of support: FormatExposureSupport) -> ManualCapabilities {
        ManualCapabilities(
            supportsManualExposure: supportsManualExposure, supportsShutterPriority: support.supportsShutterPriority,
            supportsISOPriority: support.supportsISOPriority, supportsAperturePriority: support.supportsAperturePriority,
            exposureCompensationRange: exposureCompensationRange, supportsExposureLock: supportsExposureLock,
            supportsAutoFocus: supportsAutoFocus, supportsFocusLock: supportsFocusLock,
            supportsManualFocus: supportsManualFocus, supportsManualWhiteBalance: supportsManualWhiteBalance,
            meteringModes: meteringModes, supportsFocusPoint: supportsFocusPoint,
            supportsExposurePoint: supportsExposurePoint, supportsNearFocusLimit: supportsNearFocusLimit,
            supportsSmoothFocus: supportsSmoothFocus)
    }
}

/// What an interface offers for one lens, and what the lens records with the person's choices: the
/// formats, sizes and frame rates of Settings, worked out in one place with ``VideoPlan``.
///
/// Stability: stable since 1.3.
///
/// Read it from ``VideoModel/choices(for:settings:)``.
public struct VideoChoices: Equatable, Sendable {
    /// One format the lens has and the app offers.
    public struct FormatChoice: Equatable, Sendable {
        /// The format.
        public let format: VideoFormat

        /// Whether it can be recorded only to an external drive, and none is connected. An
        /// interface shows it dimmed, with the reason (decision V35).
        public let needsDrive: Bool

        /// Whether, instead of a drive, space set aside on the device would do
        /// (``ReservedVideoStorage/isRequired``). Only while ``needsDrive`` is `true`. An interface then
        /// names both.
        public let needsReservedStorage: Bool

        /// About how many bytes a second a recording in this format uses, with the person's other
        /// choices (``VideoPlan/estimatedBytesPerSecond``), so an interface can say how the formats'
        /// files differ in size. `nil` where it can't be recorded now and where nothing says.
        public let estimatedBytesPerSecond: Double?

        /// Creates a choice.
        ///
        /// - Parameters:
        ///   - format: The format.
        ///   - needsDrive: Whether it needs an external drive and none is connected.
        ///   - needsReservedStorage: Whether space set aside on the device would do too. Defaults to `false`.
        ///   - estimatedBytesPerSecond: About how many bytes a second it uses. Defaults to unknown.
        init(
            format: VideoFormat, needsDrive: Bool, needsReservedStorage: Bool = false, estimatedBytesPerSecond: Double? = nil
        ) {
            self.format = format
            self.needsDrive = needsDrive
            self.needsReservedStorage = needsReservedStorage
            self.estimatedBytesPerSecond = estimatedBytesPerSecond
        }
    }

    /// The formats, the least processed first.
    public let formats: [FormatChoice]

    /// The sizes the format in use can be recorded in now, the largest first. Empty in an app that
    /// always records the largest size (``VideoOptions/recordsLargestSize``): there is none to choose.
    public let resolutions: [VideoResolution]

    /// The frame rates of the format and size in use, in frames per second, rising. In an app that
    /// always records the largest size, every rate the format has in any size (``resolution(at:)``
    /// says which size a rate is recorded in).
    public let frameRates: [VideoFrameRate]

    /// The ``frameRates`` that can't be recorded now, rising: a 4K video with a picture style and the
    /// unmodified video beside it is recorded at up to ``VideoPlan/fastestRateOfTwoFiles``, and open gate at
    /// up to ``VideoPlan/fastestRateOfTwoOpenGateFiles`` where no 4K has the rate. An interface
    /// dims them and says why. Empty with one file.
    public let frameRatesTooFastForTwoFiles: [VideoFrameRate]

    /// The sizes of the format in use that can be recorded now, where the app always records the
    /// largest; empty where the person chooses the size.
    let largestSizes: [VideoFormatOption]

    /// The stabilization the person asked for, which the largest size keeps.
    let stabilization: VideoStabilization

    /// Whether the recording makes two files at once, so that a fast rate can have a smaller size
    /// (``VideoPlan/sizesOfTwoFiles(_:at:)``).
    let makesTwoFiles: Bool

    /// The size a frame rate is recorded in, in an app that always records the largest size
    /// (``VideoOptions/recordsLargestSize``): the largest the format in use has at that rate, with
    /// the person's stabilization, on the storage in use. A fast rate often has a smaller size
    /// than the usual ones.
    ///
    /// - Parameter frameRate: One of ``frameRates``.
    /// - Returns: The size, or `nil` for a rate that isn't offered, and in an app whose size is the
    ///   person's choice.
    public func resolution(at frameRate: VideoFrameRate) -> VideoResolution? {
        VideoPlan.largest(
            of: makesTwoFiles ? VideoPlan.sizesOfTwoFiles(largestSizes, at: frameRate) : largestSizes, at: frameRate,
            stabilized: stabilization)?.resolution
    }

    /// The stabilization levels of the format, size and frame rate in use, the weakest first, without
    /// ``VideoStabilization/off``. Empty where there is none to choose. In an app that always
    /// records the largest size, the levels any size has at the frame rate in use.
    public let stabilizationLevels: [VideoStabilization]

    /// Where frame rates for slow motion, above ``VideoPlan/fastestUsualFrameRate``, are found. An
    /// interface says it beside the frame rates, so that a person who misses them knows what to change.
    public enum SlowMotion: Equatable, Sendable {
        /// In ``VideoChoices/frameRates``. In an app that always records the largest size, a fast rate may
        /// be recorded in a smaller one than the usual rates (``VideoChoices/resolution(at:)``).
        case offered(inSmallerSize: Bool)
        /// In another size of the format in use, the largest that has one, where the person chooses the size.
        case inResolution(VideoResolution)
        /// In another format, the least processed that has one.
        case inFormat(VideoFormat)
        /// Nowhere on this lens.
        case notOnThisLens
    }

    /// Where the lens has frame rates for slow motion, or `nil` while it can record nothing and where only
    /// a drive that isn't connected would give one.
    public let slowMotion: SlowMotion?

    /// What the lens records with the person's choices, or `nil` when it can record nothing now.
    public let plan: VideoPlan?

    /// Works out the choices. The arguments are ``VideoPlan``'s.
    ///
    /// - Parameters:
    ///   - settings: The person's choices.
    ///   - options: What the lens can record.
    ///   - app: The app's own choices.
    ///   - hasDrive: Whether the recording will be written to a connected external drive.
    ///   - microphoneIsAllowed: Whether the app may use the microphone.
    ///   - recordsProResInside: Whether the device's own storage takes ProRes now: `false` where that needs
    ///     space that isn't set aside (``ReservedVideoStorage/isRequired``). Defaults to `true`.
    ///   - usesPictureStyle: Whether a picture style is chosen that a video takes, in a format that has one.
    ///     Defaults to `false`.
    public init(
        settings: VideoSettings, options: [VideoFormatOption], app: VideoOptions, hasDrive: Bool, microphoneIsAllowed: Bool,
        recordsProResInside: Bool = true, usesPictureStyle: Bool = false
    ) {
        let offered = options.filter { app.offeredFormats.contains($0.format) && !$0.frameRates.isEmpty }
        let usable = offered.filter { $0.fits(hasDrive: hasDrive, recordsProResInside: recordsProResInside) }
        let plan = VideoPlan(
            settings: settings, options: options, app: app, hasDrive: hasDrive, microphoneIsAllowed: microphoneIsAllowed,
            recordsProResInside: recordsProResInside, usesPictureStyle: usesPictureStyle)
        self.plan = plan
        formats = VideoFormat.allCases.filter { format in offered.contains { $0.format == format } }.map { format in
            // What this format would record with the person's other choices.
            var chosen = settings
            chosen.format = format
            let own = VideoPlan(
                settings: chosen, options: options, app: app, hasDrive: hasDrive, microphoneIsAllowed: microphoneIsAllowed,
                recordsProResInside: recordsProResInside, usesPictureStyle: usesPictureStyle)
            return FormatChoice(
                format: format, needsDrive: !usable.contains { $0.format == format },
                needsReservedStorage: !usable.contains { $0.format == format }
                    && offered.contains { $0.format == format && $0.storageNeed == .any },
                estimatedBytesPerSecond: own?.format == format ? own?.estimatedBytesPerSecond : nil)
        }
        let sizes = usable.filter { $0.format == plan?.format }
            .sorted { $0.dimensions.pixelCount > $1.dimensions.pixelCount }
        largestSizes = app.recordsLargestSize ? sizes : []
        resolutions =
            app.recordsLargestSize ? [] : sizes.map(\.resolution).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        frameRates = app.recordsLargestSize ? VideoPlan.frameRates(of: sizes) : plan?.option.frameRates ?? []
        let makesTwoFiles =
            plan.map { VideoPlan.makesTwoFiles(settings, format: $0.format, usesPictureStyle: usesPictureStyle) } ?? false
        self.makesTwoFiles = makesTwoFiles
        frameRatesTooFastForTwoFiles =
            plan.map { plan in
                makesTwoFiles ? VideoPlan.ratesTooFastForTwoFiles(of: app.recordsLargestSize ? sizes : [plan.option]) : []
            } ?? []
        stabilization = settings.stabilization
        slowMotion = plan.flatMap { plan in
            Self.slowMotion(
                for: plan, sizes: sizes, usable: usable, offered: offered,
                largestFor: app.recordsLargestSize ? settings.stabilization : nil)
        }
        stabilizationLevels =
            plan.map { plan in
                guard app.recordsLargestSize else { return plan.option.stabilizationLevels(at: plan.frameRate) }
                let levels = (makesTwoFiles ? VideoPlan.sizesOfTwoFiles(sizes, at: plan.frameRate) : sizes)
                    .filter { $0.frameRates.contains(plan.frameRate) }
                    .flatMap { $0.stabilizationLevels(at: plan.frameRate) }
                return VideoStabilization.allCases.filter(levels.contains)
            } ?? []
    }

    /// Works out ``slowMotion-swift.property``.
    ///
    /// - Parameters:
    ///   - plan: What the lens records.
    ///   - sizes: The options of the format in use, the largest first.
    ///   - usable: The options that can be recorded now.
    ///   - offered: Those and the ones that need a drive.
    ///   - stabilization: The person's stabilization, which the largest size keeps, or `nil` where the
    ///     person chooses the size.
    /// - Returns: Where the rates are.
    private static func slowMotion(
        for plan: VideoPlan, sizes: [VideoFormatOption], usable: [VideoFormatOption], offered: [VideoFormatOption],
        largestFor stabilization: VideoStabilization?
    ) -> SlowMotion? {
        func isFast(_ option: VideoFormatOption) -> Bool {
            option.frameRates.contains { $0 > VideoPlan.fastestUsualFrameRate }
        }
        if let stabilization, sizes.contains(where: isFast) {
            let rates = VideoPlan.frameRates(of: sizes)
            func pixels(_ isIncluded: (VideoFrameRate) -> Bool) -> [Int] {
                rates.filter(isIncluded).compactMap {
                    VideoPlan.largest(of: sizes, at: $0, stabilized: stabilization)?.dimensions.pixelCount
                }
            }
            let usual = pixels { $0 <= VideoPlan.fastestUsualFrameRate }.max() ?? 0
            return .offered(inSmallerSize: pixels { $0 > VideoPlan.fastestUsualFrameRate }.contains { $0 < usual })
        }
        if isFast(plan.option) { return .offered(inSmallerSize: false) }
        if let size = sizes.first(where: isFast) { return .inResolution(size.resolution) }
        let others = usable.filter(isFast).map(\.format)
        if let format = VideoFormat.allCases.first(where: others.contains) { return .inFormat(format) }
        return offered.contains(where: isFast) ? nil : .notOnThisLens
    }
}

extension VideoPlan {
    /// The pixels a second of the size and rate Apple's table of data rates is read at: 3840 × 2160 at
    /// 29.97 frames a second.
    private static let tablePixelsPerSecond = 29.97 * 3840 * 2160

    /// The megabits a second each ProRes codec aims to use at 3840 × 2160 and 29.97 frames a second
    /// (Apple ProRes White Paper, April 2022, "Target Data Rates"): 884 for ProRes 422 HQ, 589 for
    /// ProRes 422, 410 for ProRes 422 LT, 182 for ProRes 422 Proxy and 1,326 for ProRes 4444. The same
    /// table's other sizes and rates give the same number for each pixel within 1%.
    ///
    /// Apple publishes no figure for ProRes RAW: its data rates "generally" lie between those of
    /// ProRes 422 and ProRes 422 HQ, and ProRes RAW HQ's between ProRes 422 HQ's and ProRes 4444's,
    /// and they follow the picture more than ProRes does (Apple ProRes RAW White Paper, "Data Rate").
    /// The upper end is taken for both, so that the time left is rather too short than too long.
    ///
    /// - Parameter codec: The codec.
    /// - Returns: The megabits a second, or `nil` for HEVC, whose rate the app asks for.
    static func tableMegabitsPerSecond(of codec: VideoFormat.Codec) -> Double? {
        switch codec {
        case .proResRAWHQ: 1_326
        case .proResRAW, .proRes422HQ: 884
        case .proRes422: 589
        case .proRes422LT: 410
        case .proRes422Proxy: 182
        case .hevc: nil
        }
    }

    /// The bits a ProRes codec aims to use for each pixel of a frame.
    ///
    /// - Parameter codec: The codec.
    /// - Returns: The bits, or `nil` for HEVC.
    static func bitsPerPixel(of codec: VideoFormat.Codec) -> Double? {
        tableMegabitsPerSecond(of: codec).map { $0 * 1_000_000 / tablePixelsPerSecond }
    }

    /// The bytes a second of one channel of Linear PCM takes: 48,000 samples of 24 bits.
    static let uncompressedSoundBytesPerSecond = 48_000.0 * 3

    /// About how many bytes a second one file of the recording uses, or `nil` where nothing says.
    ///
    /// An estimate, which device check VS1 compares with real recordings:
    ///
    /// - **ProRes 422 HQ, 422, 422 LT and 422 Proxy:** the rate the encoder aims for
    ///   (``tableMegabitsPerSecond(of:)``). A frame can use up to about 10% more (the same paper).
    /// - **ProRes RAW HQ and ProRes RAW:** the upper end of the range Apple gives for each.
    /// - **HEVC:** the rate the encoder is asked for (``bitsPerSecond``). A plan that leaves the rate
    ///   to iOS has no estimate.
    ///
    /// Uncompressed sound is counted, as 24-bit samples 48,000 times a second, the deeper of the usual
    /// depths, because the microphone's own isn't known here. Compressed sound, a small part of any of
    /// these files, isn't. A time-lapse uses one frame's bytes each
    /// interval; an automatic one has no fixed rate, so nothing is said about it.
    public var estimatedBytesPerSecond: Double? {
        let pixels = Double(option.dimensions.pixelCount)
        let bitsPerFrame: Double? =
            Self.bitsPerPixel(of: format.codec).map { $0 * pixels }
            ?? bitsPerSecond.map { Double($0) / fileFrameRate.framesPerSecond }
        guard let bytesPerFrame = bitsPerFrame.map({ $0 / 8 }) else { return nil }
        guard let timeLapse else {
            let channels: Double = soundChannels == .stereo ? 2 : 1
            let sound = recordsUncompressedSound ? Self.uncompressedSoundBytesPerSecond * channels : 0
            return bytesPerFrame * frameRate.framesPerSecond + sound
        }
        return timeLapse.interval.map { bytesPerFrame / $0 }
    }
}

/// How long a recording can go on, from the free space and the rate it uses.
///
/// Stability: stable since 1.3.
public enum RecordingTimeLeft {
    /// Works out the seconds left.
    ///
    /// With signing on, the signed copy is written beside the recording (docs/plans/1.3.0.md, 3.4),
    /// so room is kept for a copy of what is already recorded and of what is still to come.
    ///
    /// - Parameters:
    ///   - freeBytes: The storage's free space, in bytes.
    ///   - reservedBytes: Space to leave free, in bytes.
    ///   - recordedBytes: The size of the recording so far, in bytes; 0 before it starts.
    ///   - bytesPerSecond: The rate the recording uses.
    ///   - isSigned: Whether the recording will be signed.
    /// - Returns: The seconds, 0 when there is no room, or `nil` when the rate isn't known.
    public static func seconds(
        freeBytes: Int64, reservedBytes: Int64, recordedBytes: Int64, bytesPerSecond: Double, isSigned: Bool
    ) -> Double? {
        guard bytesPerSecond.isFinite, bytesPerSecond > 0 else { return nil }
        let free = Double(freeBytes) - Double(reservedBytes)
        let room = isSigned ? (free - Double(recordedBytes)) / 2 : free
        return max(room, 0) / bytesPerSecond
    }
}
