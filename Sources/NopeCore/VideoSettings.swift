import Foundation

/// Every choice the person has for video (docs/design/release-1.3.md, section 5), as one value.
///
/// Stability: stable since 1.3.
///
/// ``NopeSettings/video`` stores it; presets and the Lock Screen camera's snapshot carry it, and
/// Factory Defaults returns to the app's own value (``FactorySettings/video``). The package has no
/// default of its own: ``neutral`` is only what a store that holds nothing, under an app whose
/// factory settings hold nothing, reads as.
///
/// Choices that mean the same for a photo and a recording aren't here: Location and the other
/// details, signing, Mirror Front Camera, Distortion Correction, the picture style and the
/// viewfinder's aids are the photo settings, shared (docs/plans/1.3.0.md, 3.5).
///
/// The encoding is forward compatible, value by value: one that is missing (stored by an earlier
/// version) or not understood (stored by a later one) is read from a base value, the app's factory
/// settings, without losing the others (``decoded(from:base:)``).
public struct VideoSettings: Equatable, Sendable {
    /// The channels sound is recorded in.
    public enum SoundChannels: String, Codable, CaseIterable, Sendable {
        /// Stereo, where the device or microphone has it; mono elsewhere.
        case stereo
        /// Mono.
        case mono
    }

    /// What a recording's timecode counts from (decision V15).
    public enum TimecodeSource: String, Codable, CaseIterable, Sendable {
        /// The time of day, so clips and separate sound line up.
        case timeOfDay
        /// 00:00:00:00 at the start of each recording.
        case fromZero
        /// Where the last saved recording ended (``RecordRun``), so no two recordings share a number until
        /// the counter is reset.
        case recordRun
        /// Timecode from a MIDI source, where the device offers one.
        case midi
    }

    /// How a high frame rate recording plays (decision V16).
    public enum SlowMotionPlayback: String, Codable, CaseIterable, Sendable {
        /// At the rate recorded, with no slowing written into the file.
        case atRateRecorded
        /// Marked so that players slow it down, where an app can mark it.
        case markedAsSlowMotion
    }

    /// What a photo taken during a recording is saved as (decision V18).
    public enum PhotoWhileRecording: String, Codable, CaseIterable, Sendable {
        /// The least processed photo the camera gives while it records.
        case leastProcessed
        /// HEIF.
        case heif
        /// No photo can be taken while recording.
        case off
    }

    /// The frame guide drawn over the viewfinder, the widest first; never recorded. The names are
    /// stored, so they never change.
    public enum FrameGuide: String, Codable, CaseIterable, Sendable {
        /// None.
        case off
        /// 2.39:1.
        case scope
        /// 2.35:1.
        case scope235
        /// 2:1.
        case twoToOne
        /// 1.85:1.
        case flat
        /// 16:9.
        case widescreen
        /// 4:3.
        case fourByThree
        /// 1:1.
        case square
        /// 4:5.
        case portrait
        /// 9:16.
        case vertical

        /// The guide's width divided by its height, or `nil` for ``off``.
        public var aspectRatio: Double? {
            switch self {
            case .off: nil
            case .scope: 2.39
            case .scope235: 2.35
            case .twoToOne: 2
            case .flat: 1.85
            case .widescreen: 16.0 / 9.0
            case .fourByThree: 4.0 / 3.0
            case .square: 1
            case .portrait: 4.0 / 5.0
            case .vertical: 9.0 / 16.0
            }
        }
    }

    /// How the viewfinder shows Log and RAW video; never recorded (decisions V6 and V25).
    public enum ViewfinderLook: String, Codable, CaseIterable, Sendable {
        /// As the file holds it.
        case asRecorded
        /// Through a table that makes Log look like normal contrast.
        case normalContrast
        /// Through a table the person imported, ``VideoSettings/viewfinderTable``: a preview only
        /// (decision V33).
        case ownTable
    }

    /// The format, or `nil` for the app's own first choice on each lens
    /// (``VideoOptions/preferredFormats``).
    public var format: VideoFormat? = nil
    /// The size, or `nil` for the largest the format has.
    public var resolution: VideoResolution? = nil
    /// The frame rate, in frames per second. A format without it records at its nearest rate.
    public var frameRate: VideoFrameRate = 30
    /// Whether a shutter speed set by hand changes with the frame rate, so that its angle stays the
    /// same (``ShutterAngle``): 1/60 s at 30 frames a second becomes 1/120 s at 60. While `false`, the
    /// shutter speed stays, up to the length of a frame.
    public var keepsShutterAngle = false
    /// How strongly the camera steadies the picture. Every level but ``VideoStabilization/off`` crops
    /// and warps each frame, so it is processing (decision V4). Where the format doesn't have the level,
    /// a weaker one is used (``VideoPlan/stabilization``).
    public var stabilization = VideoStabilization.off
    /// Whether the camera may reduce the noise of a recording in low light
    /// (`AVCaptureConnection.isLowLightVideoNoiseReductionEnabled`, iOS 27), where the format, the
    /// frame rate and the stabilization level have it. It is processing: the camera changes the
    /// picture, and Apple doesn't say how. While `false`, the package turns it off, and also
    /// keeps the system from turning it on by itself
    /// (`automaticallyEnablesLowLightVideoNoiseReduction`, which "defaults to true for movie file
    /// output connections"). Read when the camera is configured for video.
    public var reducesLowLightNoise = false
    /// Whether autofocus moves the lens more slowly, so that a change of focus stands out less in the
    /// recording (`AVCaptureDevice.isSmoothAutoFocusEnabled`), where the lens can
    /// (``ManualCapabilities/supportsSmoothFocus``). It changes how the lens moves, not the picture.
    public var smoothsFocus = false
    /// Whether the exposure and the white balance the camera sets by itself are held from the start of
    /// a recording to its end, so neither changes while it records. What the person set or locked is
    /// left alone, and focus isn't held. Read when a recording starts.
    public var locksExposureAndWhiteBalance = false
    /// Whether sound is recorded.
    public var recordsSound = true
    /// The channels sound is recorded in.
    public var soundChannels = SoundChannels.stereo
    /// Whether the camera is asked to record sound without compression, as Linear PCM, with the
    /// microphone's own samples. Where the system refuses
    /// (``SoundModel/formatsWithoutUncompressedSound``), and while `false`, the best compressed sound it
    /// takes is recorded: Apple Lossless, else AAC at its encoder's highest bit rate, else the system's own
    /// choice. ``VideoDetails/Sound/codec`` says what a file holds.
    public var recordsUncompressedSound = false
    /// Whether the system processes the sound as it does for a video recording
    /// (`AVAudioSession.Mode.videoRecording`: "Use this mode to ensure that the system provides
    /// appropriate audio-signal processing"). While `false`, the package asks for the least
    /// processing the system has (`AVAudioSession.Mode.measurement`: "minimize the amount of
    /// system-supplied signal processing to input and output signals"). Apple's documentation of
    /// that mode says the session then "uses the primary microphone" on a device with more than
    /// one, and that the level is lower; what a device gives for stereo and for a direction is
    /// read back and reported (``SoundStatus``). Read when the camera is configured for video.
    public var usesSystemSoundProcessing = false
    /// The chosen microphone's identifier (`AVAudioSessionPortDescription.uid`), or `nil` for the
    /// one the system picks. It stays on the device and is never written into a file.
    public var microphoneID: String? = nil
    /// The side of the device the built-in microphones record from, or `nil` for the system's choice.
    /// Another microphone ignores it. It is never written into a file.
    public var microphoneDirection: MicrophoneDirection? = nil
    /// The microphone's input gain from 0 to 1, or `nil` to leave it as the microphone has it.
    public var inputGain: Double? = nil
    /// Whether the sound is played to connected headphones.
    public var monitorsSound = false
    /// The headphones' volume from 0 to 1, or `nil` for the system's.
    public var monitorVolume: Double? = nil
    /// The external drive recordings are written to, by the identifier the app gave it, or `nil`
    /// for this device. It is never written into a file.
    public var driveID: String? = nil
    /// Whether a recording with a picture style also saves the unmodified one, as a second file
    /// (decision V11).
    public var alsoSavesUnmodified = false
    /// Whether a recording's temporary file on the device stays readable to the app once the device
    /// locks, so that its save can go on then. While `false`, a recording still being saved when the
    /// device locks may be lost. ``neutral`` is `false`, the more private choice.
    public var finishesSavingWhileLocked = false
    /// What the timecode counts from.
    public var timecode = TimecodeSource.timeOfDay
    /// Whether the camera shows the timecode in place of the elapsed time.
    public var showsTimecode = false
    /// Whether an interface shows the shutter's angle beside its speed in Video, as in "1/60 · 180°"
    /// (``CameraModel/shutterAngle``). Only what the screen shows: ``keepsShutterAngle`` works with it
    /// on or off.
    public var showsShutterAngle = false
    /// Whether a monitor connected to the device shows only the camera's picture in Video, without
    /// the interface, in place of the device's mirrored screen. Only what a screen shows: nothing
    /// that is recorded changes. An interface shows the picture, for example with `NopeViewfinder`'s
    /// `View.cleanMonitorPicture(_:)`.
    public var showsCleanMonitorPicture = false
    /// How a high frame rate recording plays.
    public var slowMotionPlayback = SlowMotionPlayback.atRateRecorded
    /// Whether a recording is a time-lapse.
    public var isTimeLapse = false
    /// The time between a time-lapse's frames, in seconds, or `nil` for one the app spaces by the
    /// recording's length.
    public var timeLapseInterval: Double? = 2
    /// The frame rate a time-lapse plays at, in frames per second.
    public var timeLapsePlaybackRate = 30
    /// What a photo taken during a recording is saved as.
    public var photoWhileRecording = PhotoWhileRecording.leastProcessed
    /// The frame guide.
    public var frameGuide = FrameGuide.off
    /// Whether the viewfinder shows the safe area: a box in the middle of the frame guide, or of the
    /// picture without one (``FrameGuideGeometry/safeArea(share:of:)``). It is never recorded.
    public var showsSafeArea = false
    /// How the viewfinder shows Log and RAW video.
    public var viewfinderLook = ViewfinderLook.asRecorded
    /// The imported table ``ViewfinderLook/ownTable`` shows Log video through, or `nil` for none.
    /// It stays on the device and is never written into a file.
    public var viewfinderTable: ViewfinderTableID? = nil
    /// Whether the picture has a red frame while recording.
    public var showsRedFrame = true
    /// Whether the record button, the dot beside "REC" and the frame around the picture have the
    /// interface's theme color instead of red.
    public var recordsInThemeColor = false
    /// Whether the camera may say that the lights may flicker in the video
    /// (``CameraModel/showsFlickerHint``).
    public var showsFlickerHint = true
    /// Whether the camera may say that the video is too bright for the shutter set by hand
    /// (``CameraModel/showsTooBrightHint``).
    public var showsTooBrightHint = true
    /// Whether recordings on a drive are named by camera, reel, scene and take.
    public var namesClips = false
    /// The camera in a clip's name, one of ``clipCameraLetters``, or empty for none: the name then has
    /// no reel either.
    public var clipCamera = ""
    /// The reel in a clip's name, from 1. Only the person changes it.
    public var clipReel = 1
    /// The scene in a clip's name.
    public var clipScene = ""
    /// The next clip's take, from 1.
    public var clipTake = 1
    /// What the Apple Watch plays when the recording changes.
    public var watchHaptics = WatchRecordingHaptics()

    /// The value a store and factory settings that hold nothing read as: nothing added, nothing
    /// processed that the format doesn't process, and the camera's own choices elsewhere.
    public static let neutral = VideoSettings()

    /// The frame rates a time-lapse can play at.
    public static let timeLapsePlaybackRates = [24, 25, 30]
    /// The time between a time-lapse's frames, in seconds: 0.5 to 60.
    public static let timeLapseIntervalRange = 0.5...60.0
    /// The letters a camera can have in a clip's name, A to Z.
    public static let clipCameraLetters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(String.init)
    /// The reels a clip's name can hold.
    public static let clipReelRange = 1...999
    /// The takes a clip's name can hold.
    public static let clipTakeRange = 1...9999
    /// The longest scene a clip's name can hold, in characters.
    public static let maximumSceneLength = 40

    /// Creates the ``neutral`` value, for an app to change into its own.
    public init() {}

    /// The value with every number inside its range, as it is stored and used.
    var clamped: VideoSettings {
        var result = self
        result.inputGain = inputGain.map { DevelopmentOptions.clamped($0, to: 0...1) }
        result.monitorVolume = monitorVolume.map { DevelopmentOptions.clamped($0, to: 0...1) }
        result.timeLapseInterval = timeLapseInterval.map {
            DevelopmentOptions.clamped($0, to: Self.timeLapseIntervalRange)
        }
        if !Self.timeLapsePlaybackRates.contains(timeLapsePlaybackRate) { result.timeLapsePlaybackRate = 30 }
        if !Self.clipCameraLetters.contains(clipCamera) { result.clipCamera = "" }
        result.clipReel = min(max(clipReel, Self.clipReelRange.lowerBound), Self.clipReelRange.upperBound)
        result.clipTake = min(max(clipTake, Self.clipTakeRange.lowerBound), Self.clipTakeRange.upperBound)
        result.clipScene = String(clipScene.prefix(Self.maximumSceneLength))
        return result
    }
}

/// What the Apple Watch app plays as a recording starts, is saved or fails
/// (docs/design/release-1.3.md, section 2). The patterns are the system's own.
///
/// Stability: stable since 1.3.
public struct WatchRecordingHaptics: Codable, Equatable, Sendable {
    /// A system haptic pattern.
    public enum Pattern: String, Codable, CaseIterable, Sendable {
        /// Start.
        case start
        /// Stop.
        case stop
        /// Success.
        case success
        /// Warning.
        case warning
        /// Error.
        case error
        /// Increase.
        case increase
        /// Decrease.
        case decrease
    }

    /// One change's haptic.
    public struct Event: Codable, Equatable, Sendable {
        /// Whether it plays.
        public var isOn: Bool
        /// The pattern.
        public var pattern: Pattern

        /// Creates a haptic.
        ///
        /// - Parameters:
        ///   - isOn: Whether it plays.
        ///   - pattern: The pattern.
        public init(isOn: Bool, pattern: Pattern) {
            self.isOn = isOn
            self.pattern = pattern
        }
    }

    /// Whether any haptic plays.
    public var isOn: Bool
    /// The recording started.
    public var started: Event
    /// The recording stopped and was saved.
    public var saved: Event
    /// The recording failed, or its drive was disconnected.
    public var failed: Event

    /// Creates the haptics.
    ///
    /// - Parameters:
    ///   - isOn: Whether any plays. Defaults to `true`.
    ///   - started: Defaults to Start.
    ///   - saved: Defaults to Stop.
    ///   - failed: Defaults to Error.
    public init(
        isOn: Bool = true, started: Event = Event(isOn: true, pattern: .start),
        saved: Event = Event(isOn: true, pattern: .stop), failed: Event = Event(isOn: true, pattern: .error)
    ) {
        self.isOn = isOn
        self.started = started
        self.saved = saved
        self.failed = failed
    }
}

extension VideoSettings {
    /// Whether the picture is steadied, at any level. Turning it on where it is off gives
    /// ``VideoStabilization/standard``, the weakest level; a level already chosen stays.
    public var stabilizes: Bool {
        get { stabilization != .off }
        set { if newValue != stabilizes { stabilization = newValue ? .standard : .off } }
    }
}

extension VideoSettings: Codable {
    /// The stored names. They never change.
    enum CodingKeys: String, CodingKey, CaseIterable {
        /// ``VideoSettings/format``.
        case format
        /// ``VideoSettings/resolution``.
        case resolution
        /// ``VideoSettings/frameRate``.
        case frameRate
        /// ``VideoSettings/keepsShutterAngle``.
        case keepsShutterAngle
        /// ``VideoSettings/stabilization``. Named for the switch it was in 1.3's test builds, which stored
        /// a Boolean: `true` reads as ``VideoStabilization/standard``.
        case stabilization = "stabilizes"
        /// ``VideoSettings/reducesLowLightNoise``, stored short for the Lock Screen camera's copy.
        case reducesLowLightNoise = "lowLightNR"
        /// ``VideoSettings/smoothsFocus``.
        case smoothsFocus
        /// ``VideoSettings/locksExposureAndWhiteBalance``. Short, for the Lock Screen camera's copy.
        case locksExposureAndWhiteBalance = "locksAEWB"
        /// ``VideoSettings/recordsSound``.
        case recordsSound
        /// ``VideoSettings/soundChannels``.
        case soundChannels
        /// ``VideoSettings/recordsUncompressedSound``, stored short for the Lock Screen camera's copy.
        case recordsUncompressedSound = "pcmSound"
        /// ``VideoSettings/usesSystemSoundProcessing``, stored short for the Lock Screen camera's copy.
        case usesSystemSoundProcessing = "soundProc"
        /// ``VideoSettings/microphoneID``.
        case microphoneID
        /// ``VideoSettings/microphoneDirection``, stored short for the Lock Screen camera's copy.
        case microphoneDirection = "micSide"
        /// ``VideoSettings/inputGain``.
        case inputGain
        /// ``VideoSettings/monitorsSound``.
        case monitorsSound
        /// ``VideoSettings/monitorVolume``.
        case monitorVolume
        /// ``VideoSettings/driveID``.
        case driveID
        /// ``VideoSettings/alsoSavesUnmodified``.
        case alsoSavesUnmodified
        /// ``VideoSettings/finishesSavingWhileLocked``.
        case finishesSavingWhileLocked
        /// ``VideoSettings/timecode``.
        case timecode
        /// ``VideoSettings/showsTimecode``.
        case showsTimecode
        /// ``VideoSettings/showsShutterAngle``, stored short for the Lock Screen camera's copy.
        case showsShutterAngle = "showsAngle"
        /// ``VideoSettings/showsCleanMonitorPicture``, stored short for the Lock Screen camera's copy.
        case showsCleanMonitorPicture = "cleanMonitor"
        /// ``VideoSettings/slowMotionPlayback``.
        case slowMotionPlayback
        /// ``VideoSettings/isTimeLapse``.
        case isTimeLapse
        /// ``VideoSettings/timeLapseInterval``.
        case timeLapseInterval
        /// ``VideoSettings/timeLapsePlaybackRate``.
        case timeLapsePlaybackRate
        /// ``VideoSettings/photoWhileRecording``.
        case photoWhileRecording
        /// ``VideoSettings/frameGuide``.
        case frameGuide
        /// ``VideoSettings/showsSafeArea``, stored short for the Lock Screen camera's copy.
        case showsSafeArea = "safeArea"
        /// ``VideoSettings/viewfinderLook``.
        case viewfinderLook
        /// ``VideoSettings/viewfinderTable``.
        case viewfinderTable
        /// ``VideoSettings/showsRedFrame``.
        case showsRedFrame
        /// ``VideoSettings/recordsInThemeColor``.
        case recordsInThemeColor
        /// ``VideoSettings/showsFlickerHint``.
        case showsFlickerHint
        /// ``VideoSettings/showsTooBrightHint``. Short, for the Lock Screen camera's copy.
        case showsTooBrightHint = "tooBright"
        /// ``VideoSettings/namesClips``.
        case namesClips
        /// ``VideoSettings/clipCamera``.
        case clipCamera
        /// ``VideoSettings/clipReel``.
        case clipReel
        /// ``VideoSettings/clipScene``.
        case clipScene
        /// ``VideoSettings/clipTake``.
        case clipTake
        /// ``VideoSettings/watchHaptics``.
        case watchHaptics
    }

    /// The stored names the Lock Screen camera has no use for: it has no drive, no imported tables and
    /// no LUT, its recordings can always be finished while the device is locked, and no Apple Watch
    /// follows it.
    private static let leftOutOnTheLockScreen: Set<CodingKeys> = [
        .driveID, .namesClips, .clipCamera, .clipReel, .clipScene, .clipTake, .viewfinderTable, .alsoSavesUnmodified,
        .finishesSavingWhileLocked, .watchHaptics,
    ]

    /// What the Lock Screen camera's copy holds of the video settings, as JSON: the ones it uses that
    /// differ from the app's factory settings, which that camera has too
    /// (``NopeSettings/makeLockScreenSnapshot()``). The copy must stay under Apple's 4 KB. The keys are
    /// sorted, so equal settings give equal copies.
    ///
    /// Privacy: names a person types and the drive's identifier never leave the app's own store.
    ///
    /// - Parameter factory: The app's factory settings.
    /// - Returns: The JSON, or `nil` when nothing differs.
    /// - Throws: An encoding error, which these values never give.
    func lockScreenCopy(factory: VideoSettings) throws -> Data? {
        var settings = self
        // One of the person's tables isn't there, so Log video shows as recorded.
        if settings.viewfinderLook == .ownTable { settings.viewfinderLook = .asRecorded }
        let own = try Self.jsonValues(of: settings), base = try Self.jsonValues(of: factory)
        let values = try own.filter { key, value in
            guard let name = CodingKeys(rawValue: key), !Self.leftOutOnTheLockScreen.contains(name) else { return false }
            return try Self.json([value]) != Self.json(base.filter { $0.key == key }.map(\.value))
        }
        return values.isEmpty ? nil : try Self.json(values)
    }

    /// The settings' stored values, by stored name. ``encode(to:)`` writes named values, so the JSON is
    /// always an object.
    ///
    /// - Parameter settings: The settings.
    /// - Returns: The values.
    /// - Throws: An encoding error.
    private static func jsonValues(of settings: VideoSettings) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as! [String: Any]
    }

    /// JSON with sorted keys.
    ///
    /// - Parameter value: The object or array.
    /// - Returns: The JSON.
    /// - Throws: An encoding error.
    private static func json(_ value: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: value, options: .sortedKeys)
    }

    /// The base value's place in a decoder's user info.
    private static let baseKey = CodingUserInfoKey(rawValue: "NopeCore.VideoSettings.base")!

    /// Reads stored settings, taking each value that is missing or not understood from a base.
    ///
    /// - Parameters:
    ///   - data: The stored data.
    ///   - base: The value to fill in from, usually the app's factory settings.
    /// - Returns: The settings, or the base when the data isn't a settings value at all.
    static func decoded(from data: Data, base: VideoSettings) -> VideoSettings {
        let decoder = JSONDecoder()
        decoder.userInfo[baseKey] = base
        return (try? decoder.decode(VideoSettings.self, from: data)) ?? base
    }

    /// Decodes settings value by value; see ``decoded(from:base:)``.
    ///
    /// - Parameter decoder: The decoder. Without a base in its user info, ``neutral`` is the base.
    /// - Throws: A decoding error when the data has no keyed values.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let base = decoder.userInfo[Self.baseKey] as? VideoSettings ?? .neutral
        /// One value, or the base's when it is missing or not understood. A stored `null` is a
        /// choice of its own (the camera's or the app's pick), so it isn't read as missing.
        func value<Value: Decodable>(_ key: CodingKeys, _ base: Value) -> Value {
            guard values.contains(key) else { return base }
            return (try? values.decode(Value.self, forKey: key)) ?? base
        }
        self.init()
        format = value(.format, base.format)
        resolution = value(.resolution, base.resolution)
        frameRate = value(.frameRate, base.frameRate)
        keepsShutterAngle = value(.keepsShutterAngle, base.keepsShutterAngle)
        // A Boolean is what 1.3's test builds stored.
        let wasStabilized = try? values.decode(Bool.self, forKey: .stabilization)
        stabilization = wasStabilized.map { $0 ? .standard : .off } ?? value(.stabilization, base.stabilization)
        reducesLowLightNoise = value(.reducesLowLightNoise, base.reducesLowLightNoise)
        smoothsFocus = value(.smoothsFocus, base.smoothsFocus)
        locksExposureAndWhiteBalance = value(.locksExposureAndWhiteBalance, base.locksExposureAndWhiteBalance)
        recordsSound = value(.recordsSound, base.recordsSound)
        soundChannels = value(.soundChannels, base.soundChannels)
        recordsUncompressedSound = value(.recordsUncompressedSound, base.recordsUncompressedSound)
        usesSystemSoundProcessing = value(.usesSystemSoundProcessing, base.usesSystemSoundProcessing)
        microphoneID = value(.microphoneID, base.microphoneID)
        microphoneDirection = value(.microphoneDirection, base.microphoneDirection)
        inputGain = value(.inputGain, base.inputGain)
        monitorsSound = value(.monitorsSound, base.monitorsSound)
        monitorVolume = value(.monitorVolume, base.monitorVolume)
        driveID = value(.driveID, base.driveID)
        alsoSavesUnmodified = value(.alsoSavesUnmodified, base.alsoSavesUnmodified)
        finishesSavingWhileLocked = value(.finishesSavingWhileLocked, base.finishesSavingWhileLocked)
        timecode = value(.timecode, base.timecode)
        showsTimecode = value(.showsTimecode, base.showsTimecode)
        showsShutterAngle = value(.showsShutterAngle, base.showsShutterAngle)
        showsCleanMonitorPicture = value(.showsCleanMonitorPicture, base.showsCleanMonitorPicture)
        slowMotionPlayback = value(.slowMotionPlayback, base.slowMotionPlayback)
        isTimeLapse = value(.isTimeLapse, base.isTimeLapse)
        timeLapseInterval = value(.timeLapseInterval, base.timeLapseInterval)
        timeLapsePlaybackRate = value(.timeLapsePlaybackRate, base.timeLapsePlaybackRate)
        photoWhileRecording = value(.photoWhileRecording, base.photoWhileRecording)
        frameGuide = value(.frameGuide, base.frameGuide)
        showsSafeArea = value(.showsSafeArea, base.showsSafeArea)
        viewfinderLook = value(.viewfinderLook, base.viewfinderLook)
        viewfinderTable = value(.viewfinderTable, base.viewfinderTable)
        showsRedFrame = value(.showsRedFrame, base.showsRedFrame)
        recordsInThemeColor = value(.recordsInThemeColor, base.recordsInThemeColor)
        showsFlickerHint = value(.showsFlickerHint, base.showsFlickerHint)
        showsTooBrightHint = value(.showsTooBrightHint, base.showsTooBrightHint)
        namesClips = value(.namesClips, base.namesClips)
        clipCamera = value(.clipCamera, base.clipCamera)
        clipReel = value(.clipReel, base.clipReel)
        clipScene = value(.clipScene, base.clipScene)
        clipTake = value(.clipTake, base.clipTake)
        watchHaptics = value(.watchHaptics, base.watchHaptics)
        self = clamped
    }

    /// Encodes every value, `nil` as `null`, so that a choice of the camera's own pick is told
    /// apart from a value an earlier version didn't store.
    ///
    /// - Parameter encoder: The encoder.
    /// - Throws: The encoder's error.
    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(format, forKey: .format)
        try values.encode(resolution, forKey: .resolution)
        try values.encode(frameRate, forKey: .frameRate)
        try values.encode(keepsShutterAngle, forKey: .keepsShutterAngle)
        try values.encode(stabilization, forKey: .stabilization)
        try values.encode(reducesLowLightNoise, forKey: .reducesLowLightNoise)
        try values.encode(smoothsFocus, forKey: .smoothsFocus)
        try values.encode(locksExposureAndWhiteBalance, forKey: .locksExposureAndWhiteBalance)
        try values.encode(recordsSound, forKey: .recordsSound)
        try values.encode(soundChannels, forKey: .soundChannels)
        try values.encode(recordsUncompressedSound, forKey: .recordsUncompressedSound)
        try values.encode(usesSystemSoundProcessing, forKey: .usesSystemSoundProcessing)
        try values.encode(microphoneID, forKey: .microphoneID)
        try values.encode(microphoneDirection, forKey: .microphoneDirection)
        try values.encode(inputGain, forKey: .inputGain)
        try values.encode(monitorsSound, forKey: .monitorsSound)
        try values.encode(monitorVolume, forKey: .monitorVolume)
        try values.encode(driveID, forKey: .driveID)
        try values.encode(alsoSavesUnmodified, forKey: .alsoSavesUnmodified)
        try values.encode(finishesSavingWhileLocked, forKey: .finishesSavingWhileLocked)
        try values.encode(timecode, forKey: .timecode)
        try values.encode(showsTimecode, forKey: .showsTimecode)
        try values.encode(showsShutterAngle, forKey: .showsShutterAngle)
        try values.encode(showsCleanMonitorPicture, forKey: .showsCleanMonitorPicture)
        try values.encode(slowMotionPlayback, forKey: .slowMotionPlayback)
        try values.encode(isTimeLapse, forKey: .isTimeLapse)
        try values.encode(timeLapseInterval, forKey: .timeLapseInterval)
        try values.encode(timeLapsePlaybackRate, forKey: .timeLapsePlaybackRate)
        try values.encode(photoWhileRecording, forKey: .photoWhileRecording)
        try values.encode(frameGuide, forKey: .frameGuide)
        try values.encode(showsSafeArea, forKey: .showsSafeArea)
        try values.encode(viewfinderLook, forKey: .viewfinderLook)
        try values.encode(viewfinderTable, forKey: .viewfinderTable)
        try values.encode(showsRedFrame, forKey: .showsRedFrame)
        try values.encode(recordsInThemeColor, forKey: .recordsInThemeColor)
        try values.encode(showsFlickerHint, forKey: .showsFlickerHint)
        try values.encode(showsTooBrightHint, forKey: .showsTooBrightHint)
        try values.encode(namesClips, forKey: .namesClips)
        try values.encode(clipCamera, forKey: .clipCamera)
        try values.encode(clipReel, forKey: .clipReel)
        try values.encode(clipScene, forKey: .clipScene)
        try values.encode(clipTake, forKey: .clipTake)
        try values.encode(watchHaptics, forKey: .watchHaptics)
    }
}
