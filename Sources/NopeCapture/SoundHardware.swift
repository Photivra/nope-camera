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

/// A data source of the built-in input, a microphone or several used together, as plain values.
struct SoundSource: Equatable, Sendable {
    /// The way it points, or `nil` when iOS doesn't say.
    let orientation: AVAudioSession.Orientation?
    /// Whether it can record stereo: `stereo` is among its polar patterns.
    let supportsStereo: Bool

    /// Creates a data source.
    ///
    /// - Parameters:
    ///   - orientation: The way it points, or `nil` when iOS doesn't say.
    ///   - supportsStereo: Whether it can record stereo.
    init(orientation: AVAudioSession.Orientation?, supportsStereo: Bool) {
        self.orientation = orientation
        self.supportsStereo = supportsStereo
    }

    /// The direction a person can choose it by, or `nil` for one the app has no name for.
    var direction: MicrophoneDirection? {
        switch orientation {
        case .front: .front
        case .back: .back
        case .bottom: .bottom
        default: nil
        }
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

    /// The audio session's mode for a recording.
    ///
    /// Honesty: the least processed sound is what the package asks for unless the app's settings
    /// ask for the system's processing (`VideoSettings.usesSystemSoundProcessing`). Apple's
    /// documentation: `measurement` is for apps "that need to minimize the amount of
    /// system-supplied signal processing to input and output signals"; `videoRecording` is used
    /// "to ensure that the system provides appropriate audio-signal processing".
    ///
    /// - Parameter systemProcessing: Whether the system's processing for video is asked for.
    /// - Returns: `videoRecording` when it is, else `measurement`.
    static func mode(systemProcessing: Bool) -> AVAudioSession.Mode {
        systemProcessing ? .videoRecording : .measurement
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

    /// Whether a microphone's direction can be chosen: only the device's own have one, and only while
    /// the person hasn't chosen another.
    ///
    /// - Parameters:
    ///   - chosenID: The chosen microphone, or `nil` for iOS's choice.
    ///   - builtInID: The built-in input's identifier, or `nil` when there is none.
    /// - Returns: Whether to use the direction.
    static func usesDirection(chosenID: String?, builtInID: String?) -> Bool {
        builtInID != nil && (chosenID == nil || chosenID == builtInID)
    }

    /// The directions to offer, in the order of `MicrophoneDirection`. Where several sources point the
    /// same way, the first counts, which ``source(for:in:)`` also takes.
    ///
    /// - Parameter sources: The built-in input's data sources.
    /// - Returns: The directions, each once.
    static func directions(_ sources: [SoundSource]) -> [MicrophoneDirectionOption] {
        MicrophoneDirection.allCases.compactMap { direction in
            source(for: direction, in: sources).map {
                MicrophoneDirectionOption(direction: direction, supportsStereo: sources[$0].supportsStereo)
            }
        }
    }

    /// The data source that records from a direction.
    ///
    /// - Parameters:
    ///   - direction: The direction, or `nil` for iOS's choice.
    ///   - sources: The built-in input's data sources.
    /// - Returns: Its place in the list, or `nil` to leave the choice to iOS.
    static func source(for direction: MicrophoneDirection?, in sources: [SoundSource]) -> Int? {
        guard let direction else { return nil }
        return sources.firstIndex { $0.direction == direction }
    }

    /// Whether to ask for stereo.
    ///
    /// - Parameters:
    ///   - channels: The person's choice.
    ///   - source: The data source of the chosen direction, or `nil` for iOS's choice, which the
    ///     capture input answers for.
    /// - Returns: `false` for a direction without stereo: one channel is recorded, and the app says so.
    static func asksForStereo(_ channels: VideoSettings.SoundChannels, source: SoundSource?) -> Bool {
        channels == .stereo && source?.supportsStereo ?? true
    }

    /// The data source that records stereo, which the app asks for by its polar pattern: the capture
    /// input's stereo mode alone gives one channel (measured on an iPhone 16 Pro Max, iOS 27.3.1).
    /// iOS lists the pattern only with its sound processing on
    /// (``mode(systemProcessing:)``), so without it a recording stays mono.
    ///
    /// - Parameters:
    ///   - channels: The person's choice.
    ///   - direction: The chosen direction, or `nil` for the side of the camera in use.
    ///   - usesFrontCamera: Whether the camera in use faces the person holding the device.
    ///   - sources: The built-in input's data sources.
    /// - Returns: Its place in the list, or `nil` for mono and for a direction without stereo.
    static func stereoSource(
        _ channels: VideoSettings.SoundChannels, direction: MicrophoneDirection?, usesFrontCamera: Bool, in sources: [SoundSource]
    ) -> Int? {
        guard channels == .stereo, let place = source(for: direction ?? (usesFrontCamera ? .front : .back), in: sources),
            sources[place].supportsStereo
        else { return nil }
        return place
    }

    /// Which way the device is held, for left and right in stereo (`AVAudioSession.StereoOrientation`,
    /// named after the side the connector is on).
    ///
    /// - Parameter rearAngle: The angle, in degrees, that makes a rear camera's video upright, or
    ///   `nil` when it isn't known: 0 with the connector on the right, 90 with it at the bottom
    ///   (`AVCaptureDevice.RotationCoordinator`).
    /// - Returns: The orientation; portrait for an unknown angle.
    static func stereoOrientation(rearAngle: Double?) -> AVAudioSession.StereoOrientation {
        switch rearAngle {
        case 0: .landscapeRight
        case 180: .landscapeLeft
        case 270: .portraitUpsideDown
        default: .portrait
        }
    }
}
