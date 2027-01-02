import Foundation
import Observation

/// Why the next recording has no sound.
///
/// Stability: stable since 1.3.
public enum NoSoundReason: Equatable, Sendable, CaseIterable {
    /// The person turned Sound off.
    case turnedOff
    /// A time-lapse has no sound (decision V36).
    case timeLapse
    /// The person declined the microphone, or a restriction doesn't allow it. Only iOS Settings can
    /// change it; the app never asks again.
    case microphoneDenied
}

/// The sound of Video: the level meter, the microphones and the headphones.
///
/// Stability: stable since 1.3.
///
/// ``VideoModel/sound`` owns one. An interface reads it and runs ``CameraModel/observeSound()`` for
/// as long as the camera screen is visible; only the camera model changes it.
@MainActor
@Observable
public final class SoundModel {
    /// The level meter. Empty while the camera runs without sound.
    public private(set) var meter = SoundMeter()

    /// The microphones and headphones, or `nil` while the camera runs without sound.
    public private(set) var status: SoundStatus?

    /// The video formats this device was found to record only compressed sound in
    /// (``SoundStatus/uncompressedSound``). Kept while the camera runs without sound. An interface doesn't
    /// offer ``VideoSettings/recordsUncompressedSound`` with them; one that isn't listed can record it, or
    /// isn't known yet.
    public private(set) var formatsWithoutUncompressedSound: Set<VideoFormat> = []

    /// The controls the running camera has, or `nil` before they were sent.
    @ObservationIgnored var appliedControls: SoundControls?

    /// Whether the camera runs with sound, so an event that was on its way when it stopped is
    /// ignored.
    @ObservationIgnored private var isRunning = false

    /// Creates the model without sound.
    init() {}

    /// Records that the camera is being started, or was stopped.
    ///
    /// - Parameter recordsSound: Whether it runs with sound now; `false` empties the meter.
    func cameraChanges(recordsSound: Bool) {
        appliedControls = nil
        isRunning = recordsSound
        guard !recordsSound else { return }
        meter = SoundMeter()
        status = nil
    }

    /// Applies one of the camera's events.
    ///
    /// - Parameters:
    ///   - event: The event.
    ///   - instant: Now, on the monotonic clock.
    func handle(_ event: SoundEvent, at instant: ContinuousClock.Instant) {
        guard isRunning else { return }
        switch event {
        case .levels(let levels): meter.show(levels, at: instant)
        case .status(let status):
            self.status = status
            for (format, isOffered) in status.uncompressedSound {
                if isOffered {
                    formatsWithoutUncompressedSound.remove(format)
                } else {
                    formatsWithoutUncompressedSound.insert(format)
                }
            }
        }
    }

    /// Removes the meter's clip mark.
    func clearClipping() {
        meter.clearClipping()
    }

    /// Whether the person's microphone isn't connected, so another one records.
    ///
    /// - Parameter settings: The person's settings.
    /// - Returns: `false` while the microphones aren't known.
    public func chosenMicrophoneIsMissing(_ settings: VideoSettings) -> Bool {
        guard let chosen = settings.microphoneID, let status else { return false }
        return !status.microphones.contains { $0.id == chosen }
    }
}

extension VideoModel {
    /// Why the next recording has no sound, or `nil` when it has, or when the microphone wasn't
    /// asked for yet.
    public var noSoundReason: NoSoundReason? {
        if settings.isTimeLapse { return .timeLapse }
        if !settings.recordsSound { return .turnedOff }
        return microphoneAccess == .denied ? .microphoneDenied : nil
    }
}

extension CameraModel {
    /// The camera's sound calls, or `nil` when it has none.
    private var soundBackend: (any SoundCaptureBackend)? {
        video.backend as? any SoundCaptureBackend
    }

    /// Applies the camera's sound events until their stream ends. Run it for as long as the camera
    /// screen is visible, beside ``observeEvents()``.
    public func observeSound() async {
        guard let soundBackend else { return }
        for await event in soundBackend.soundEvents {
            video.sound.handle(event, at: now())
        }
    }

    /// Gives the running camera the person's gain and headphone monitoring, when they changed. They
    /// apply during a recording too.
    func applySoundControls() async {
        let controls = SoundControls(video.settings)
        guard runningVideoRequest?.plan.recordsSound == true, controls != video.sound.appliedControls, let soundBackend
        else { return }
        video.sound.appliedControls = controls
        await soundBackend.applySound(controls)
    }

    /// Looks for microphones, unless the camera records or runs without sound.
    func findMicrophones() async {
        guard runningVideoRequest?.plan.recordsSound == true, !video.state.isActive else { return }
        await soundBackend?.findMicrophones()
    }
}
