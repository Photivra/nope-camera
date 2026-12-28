import Foundation

/// A microphone the device can record with.
///
/// Stability: stable since 1.3.
///
/// Privacy: ``name`` and ``id`` can identify a device ("Sam's AirPods"). They are shown or stored on
/// this device only, and never written into a file or a log (docs/PRIVACY.md).
public struct Microphone: Identifiable, Equatable, Sendable {
    /// How a microphone is connected.
    public enum Kind: Equatable, Sendable, CaseIterable {
        /// The device's own microphones.
        case builtIn
        /// Connected by a cable, USB-C included.
        case wired
        /// Connected by Bluetooth, which records in lower quality.
        case bluetooth
    }

    /// The system's identifier (`AVAudioSessionPortDescription.uid`), kept in
    /// ``VideoSettings/microphoneID``.
    public let id: String

    /// The name the system gives it.
    public let name: String

    /// How it is connected.
    public let kind: Kind

    /// Describes a microphone.
    ///
    /// - Parameters:
    ///   - id: The system's identifier.
    ///   - name: Its name.
    ///   - kind: How it is connected.
    public init(id: String, name: String, kind: Kind) {
        self.id = id
        self.name = name
        self.kind = kind
    }
}

/// The side of the device its built-in microphones record from.
///
/// Stability: stable since 1.3.
public enum MicrophoneDirection: String, Codable, CaseIterable, Sendable {
    /// The side of the front camera and the screen.
    case front
    /// The side of the rear cameras.
    case back
    /// The bottom edge.
    case bottom
}

/// A direction the built-in microphones can record from on this device.
///
/// Stability: stable since 1.3.
public struct MicrophoneDirectionOption: Equatable, Sendable {
    /// The direction.
    public let direction: MicrophoneDirection

    /// Whether the system can record stereo in it; mono is always possible.
    public let supportsStereo: Bool

    /// Describes a direction.
    ///
    /// - Parameters:
    ///   - direction: The direction.
    ///   - supportsStereo: Whether the system can record stereo in it.
    public init(direction: MicrophoneDirection, supportsStereo: Bool) {
        self.direction = direction
        self.supportsStereo = supportsStereo
    }
}

/// The headphones the sound can be played to.
///
/// Stability: stable since 1.3.
public enum Headphones: Equatable, Sendable, CaseIterable {
    /// None: sound is never played to a speaker, which the microphones would record.
    case none
    /// Connected by a cable, USB-C included.
    case wired
    /// Connected by Bluetooth, which plays the sound late.
    case wireless
}

/// What the camera records sound with now.
///
/// Stability: stable since 1.3.
public struct SoundStatus: Equatable, Sendable {
    /// The microphones that can be chosen. Bluetooth ones are listed once they were looked for
    /// (``VideoIntent/findMicrophones``) or while one is in use.
    public let microphones: [Microphone]

    /// The identifier of the microphone in use, or `nil` when the system reports none.
    public let currentMicrophoneID: String?

    /// The input gain from 0 to 1, or `nil` when this microphone sets its own level.
    public let inputGain: Double?

    /// The headphones connected.
    public let headphones: Headphones

    /// Whether the microphone in use can record in stereo or mono, as
    /// ``VideoSettings/soundChannels`` asks. Another one records the channels it has.
    public let supportsStereo: Bool

    /// The directions the built-in microphones can record from, each once. Empty while another
    /// microphone is in use, and where the device reports none.
    public let directions: [MicrophoneDirectionOption]

    /// Whether uncompressed sound (``VideoSettings/recordsUncompressedSound``) can be recorded, by the video
    /// formats the camera was set up for so far. The system says it only then, so a format that isn't
    /// listed isn't known yet.
    public let uncompressedSound: [VideoFormat: Bool]

    /// Describes the sound.
    ///
    /// - Parameters:
    ///   - microphones: The microphones that can be chosen.
    ///   - currentMicrophoneID: The one in use, or `nil`.
    ///   - inputGain: The input gain, or `nil` when it can't be set.
    ///   - headphones: The headphones connected.
    ///   - supportsStereo: Whether the microphone in use offers stereo and mono.
    ///   - directions: The directions the built-in microphones can record from. Defaults to none.
    ///   - uncompressedSound: Whether uncompressed sound can be recorded, by video format. Defaults to
    ///     nothing known.
    public init(
        microphones: [Microphone], currentMicrophoneID: String?, inputGain: Double?, headphones: Headphones,
        supportsStereo: Bool, directions: [MicrophoneDirectionOption] = [], uncompressedSound: [VideoFormat: Bool] = [:]
    ) {
        self.microphones = microphones
        self.currentMicrophoneID = currentMicrophoneID
        self.inputGain = inputGain
        self.headphones = headphones
        self.supportsStereo = supportsStereo
        self.directions = directions
        self.uncompressedSound = uncompressedSound
    }

    /// The directions to choose from: none while the person chose another microphone than the
    /// built-in one, whose direction then changes nothing.
    ///
    /// - Parameter settings: The person's settings.
    /// - Returns: ``directions``, or none.
    public func offeredDirections(_ settings: VideoSettings) -> [MicrophoneDirectionOption] {
        settings.microphoneID == nil || settings.microphoneID == currentMicrophoneID ? directions : []
    }

    /// Whether the chosen direction has no stereo, so one channel is recorded although
    /// ``VideoSettings/soundChannels`` may ask for two. An interface says so.
    ///
    /// - Parameter settings: The person's settings.
    /// - Returns: `false` while the direction is the system's choice or isn't offered.
    public func directionRecordsOnlyMono(_ settings: VideoSettings) -> Bool {
        offeredDirections(settings).contains { $0.direction == settings.microphoneDirection && !$0.supportsStereo }
    }

    /// The microphone in use, or `nil` when the system reports none.
    public var currentMicrophone: Microphone? {
        microphones.first { $0.id == currentMicrophoneID }
    }
}

/// The person's choices that change the sound while the camera runs, without starting it again.
///
/// Stability: stable since 1.3.
public struct SoundControls: Equatable, Sendable {
    /// The input gain from 0 to 1, or `nil` for the microphone's own. Ignored by a microphone that
    /// sets its own level.
    public let inputGain: Double?

    /// Whether the sound is played to connected headphones.
    public let monitors: Bool

    /// The headphones' volume from 0 to 1, or `nil` for the system's. It never changes the file.
    public let monitorVolume: Double?

    /// Takes the choices from the person's video settings.
    ///
    /// - Parameter settings: The settings.
    public init(_ settings: VideoSettings) {
        inputGain = settings.inputGain
        monitors = settings.monitorsSound
        monitorVolume = settings.monitorVolume
    }
}

/// What a camera that records sound reports.
///
/// Stability: stable since 1.3.
public enum SoundEvent: Equatable, Sendable {
    /// The levels of the sound since the last event, a few times a second.
    case levels(SoundLevels)
    /// The microphone, its gain or the headphones changed, or the camera started with sound.
    case status(SoundStatus)
}

/// A camera that measures the sound it records, and can choose its microphone and play the sound to
/// headphones.
///
/// Stability: stable since 1.3.
///
/// A ``VideoCaptureBackend`` that doesn't conform still records sound; an interface then has no
/// meter and no microphone list. Everything here happens only while the camera runs in Video with
/// sound (``VideoPlan/recordsSound``): nothing listens otherwise.
public protocol SoundCaptureBackend: VideoCaptureBackend {
    /// The levels and the changes of the microphone and headphones.
    /// ``CameraModel/observeSound()`` is its only consumer. The stream ends when the backend is
    /// released.
    var soundEvents: AsyncStream<SoundEvent> { get }

    /// Applies the gain and the headphone monitoring to the running camera. Ignored while it runs
    /// without sound.
    ///
    /// - Parameter controls: The person's choices.
    func applySound(_ controls: SoundControls) async

    /// Looks for every microphone, Bluetooth ones included, and reports them as a
    /// ``SoundEvent/status(_:)``. Call it only while nothing is recording: looking can interrupt
    /// the sound for a moment.
    func findMicrophones() async
}
