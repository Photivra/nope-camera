import AVFoundation
import NopeCore

/// The sound calls of video, apart from ``VideoHardware`` so a fake without them needs nothing
/// extra. ``SystemCaptureHardware`` implements it and is verified on a device.
protocol SoundHardware: Sendable {
    /// The levels, and the changes of the microphone and headphones.
    var soundEvents: AsyncStream<SoundEvent> { get }

    /// Applies the gain and the monitoring. Does nothing without a microphone in the session.
    ///
    /// - Parameter controls: The person's choices.
    func applySound(_ controls: SoundControls) async

    /// Lists every microphone, Bluetooth ones included, as a status event. Does nothing without a
    /// microphone in the session or while recording.
    func findMicrophones() async
}

extension AVFoundationCaptureBackend: SoundCaptureBackend {
    /// The sound events of the hardware; a stream that ends at once if it has none.
    public nonisolated var soundEvents: AsyncStream<SoundEvent> {
        soundHardware?.soundEvents ?? AsyncStream { $0.finish() }
    }

    /// Applies the gain and the monitoring, while the session runs for video.
    ///
    /// - Parameter controls: The person's choices.
    public func applySound(_ controls: SoundControls) async {
        guard isVideoSession else { return }
        await soundHardware?.applySound(controls)
    }

    /// Lists every microphone as a status event, while the session runs for video.
    public func findMicrophones() async {
        guard isVideoSession else { return }
        await soundHardware?.findMicrophones()
    }
}

/// An input or output of the audio session, as plain values.
struct SoundPort: Equatable, Sendable {
    /// The system's identifier.
    let id: String
    /// The system's name.
    let name: String
    /// What it is.
    let type: AVAudioSession.Port

    /// Creates a port.
    ///
    /// - Parameters:
    ///   - id: The system's identifier.
    ///   - name: The system's name.
    ///   - type: What it is.
    init(id: String, name: String, type: AVAudioSession.Port) {
        self.id = id
        self.name = name
        self.type = type
    }

    /// This port as a microphone.
    var microphone: Microphone {
        let kind: Microphone.Kind =
            switch type {
            case .builtInMic: .builtIn
            case .bluetoothHFP, .bluetoothLE: .bluetooth
            default: .wired
            }
        return Microphone(id: id, name: name, kind: kind)
    }
}

/// The decisions about the audio session, made from plain values.
enum SoundSessionRules {
    /// The audio session's options.
    ///
    /// With `allowBluetoothA2DP` alone, wireless headphones play the sound while another
    /// microphone records. A Bluetooth microphone needs `allowBluetoothHFP`, which also moves the
    /// playing to that headset (Technical Q&A QA1799).
    ///
    /// - Parameter bluetoothMicrophone: Whether a Bluetooth microphone may record.
    /// - Returns: The options. Playing to the speaker is never asked for.
    static func options(bluetoothMicrophone: Bool) -> AVAudioSession.CategoryOptions {
        bluetoothMicrophone ? .allowBluetoothHFP : .allowBluetoothA2DP
    }

    /// The headphones among the outputs in use.
    ///
    /// iOS doesn't tell headphones from a speaker on the same USB or Bluetooth connection.
    ///
    /// - Parameter outputs: The outputs.
    /// - Returns: `Headphones.none` for the device's own speakers and anything unknown.
    static func headphones(_ outputs: [AVAudioSession.Port]) -> Headphones {
        for output in outputs {
            switch output {
            case .headphones, .usbAudio: return .wired
            case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE: return .wireless
            default: continue
            }
        }
        return .none
    }

    /// Whether Stereo and Mono can be chosen: iOS applies the choice to the built-in microphones
    /// only (`AVCaptureDeviceInput.multichannelAudioMode`).
    ///
    /// - Parameters:
    ///   - input: The input in use, or `nil`.
    ///   - modeIsSupported: Whether the capture input supports stereo.
    /// - Returns: Whether the choice has an effect.
    static func supportsStereo(input: AVAudioSession.Port?, modeIsSupported: Bool) -> Bool {
        input == .builtInMic && modeIsSupported
    }

    /// The microphones to list: those available now, and the Bluetooth ones found earlier, which
    /// iOS lists only while one may record.
    ///
    /// - Parameters:
    ///   - available: The inputs available now.
    ///   - found: The inputs found by the last search.
    /// - Returns: The microphones, each once.
    static func microphones(available: [SoundPort], found: [SoundPort]) -> [Microphone] {
        let known = Set(available.map(\.id))
        return (available + found.filter { !known.contains($0.id) }).map(\.microphone)
    }
}
