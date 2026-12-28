import Foundation

/// Sound without a microphone, for tests, previews and UI tests.
extension SimulatedCaptureBackend: SoundCaptureBackend {
    /// The status sent each time the camera starts with sound: the built-in microphone, whose gain
    /// can't be set and whose bottom has no stereo, and no headphones.
    public static let placeholderSoundStatus = SoundStatus(
        microphones: [Microphone(id: "builtIn", name: "iPhone Microphone", kind: .builtIn)],
        currentMicrophoneID: "builtIn", inputGain: nil, headphones: .none, supportsStereo: true,
        directions: [
            MicrophoneDirectionOption(direction: .front, supportsStereo: true),
            MicrophoneDirectionOption(direction: .back, supportsStereo: true),
            MicrophoneDirectionOption(direction: .bottom, supportsStereo: false),
        ])

    /// The stereo levels sent each time the camera starts with sound.
    public static let placeholderSoundLevels = SoundLevels(peaks: [-24, -30], isClipping: false)

    /// Sends a sound event to ``soundEvents``, as if the camera reported it.
    ///
    /// - Parameter event: The event to send.
    public func emitSound(_ event: SoundEvent) {
        soundContinuation.yield(event)
    }

    /// Does nothing: there is no sound to change.
    ///
    /// - Parameter controls: Ignored.
    public func applySound(_ controls: SoundControls) async {}

    /// Sends ``placeholderSoundStatus`` again.
    public func findMicrophones() async {
        emitSound(.status(Self.placeholderSoundStatus))
    }
}
