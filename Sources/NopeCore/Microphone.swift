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

    /// Describes the sound.
    ///
    /// - Parameters:
    ///   - microphones: The microphones that can be chosen.
    ///   - currentMicrophoneID: The one in use, or `nil`.
    ///   - inputGain: The input gain, or `nil` when it can't be set.
    ///   - headphones: The headphones connected.
    ///   - supportsStereo: Whether the microphone in use offers stereo and mono.
    public init(
        microphones: [Microphone], currentMicrophoneID: String?, inputGain: Double?, headphones: Headphones,
        supportsStereo: Bool
    ) {
        self.microphones = microphones
        self.currentMicrophoneID = currentMicrophoneID
        self.inputGain = inputGain
        self.headphones = headphones
        self.supportsStereo = supportsStereo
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
