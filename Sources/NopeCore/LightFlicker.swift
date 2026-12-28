import Foundation

/// Which shutter speeds even out the flicker of lights on mains power.
///
/// Stability: stable since 1.3.
///
/// Lights on mains power pulse twice per cycle: 100 times a second at 50 Hz and 120 times at 60 Hz.
/// A shutter open for whole pulses collects the same light in every row and frame; another leaves
/// bands, or a picture that pulses
/// (RED, "Flicker-Free Video", `www.reddigitalcinema.com/red-101/flicker-free-video-tutorial`).
///
/// It is an approximation: it takes the light to pulse as a sine wave at the mains rate. An LED
/// dimmed at a rate of its own can flicker at any shutter speed.
public enum LightFlicker {
    /// The mains frequencies in use, in hertz. No system API says which one the lights are on.
    public static let mainsFrequencies = [50.0, 60.0]

    /// The most ripple taken as not visible: 5% of the light's own. A choice, not a measured value,
    /// until a device check: it lets 1/48 s, film's usual shutter at 24 frames a second, pass under
    /// 50 Hz light, where 4% is left.
    static let visibleRipple = 0.05

    /// How much of a light's pulsing is left in the picture: `|sin(πn) / (πn)|` for a shutter open for
    /// `n` pulses, the average of a sine wave over that time.
    ///
    /// - Parameters:
    ///   - exposureDuration: The exposure time, in seconds.
    ///   - mainsFrequency: The mains frequency, in hertz.
    /// - Returns: The share, from 0 (evened out) to 1; 1 for a time that isn't a number above 0.
    static func ripple(exposureDuration: Double, mainsFrequency: Double) -> Double {
        let phase = Double.pi * 2 * mainsFrequency * exposureDuration
        guard phase.isFinite, phase > 0 else { return 1 }
        return abs(sin(phase) / phase)
    }

    /// Whether a shutter speed shows the flicker of mains light whatever the frequency.
    ///
    /// A speed that evens out either one doesn't count: which one the lights are on isn't known, and
    /// 1/60 s is right for most people at 60 Hz. So flicker at 1/60 s under 50 Hz light, and at
    /// 1/50 s under 60 Hz light, isn't found.
    ///
    /// - Parameter exposureDuration: The exposure time, in seconds.
    /// - Returns: `false` for a time that isn't a number above 0, as before the first reading.
    public static func showsFlicker(exposureDuration: Double) -> Bool {
        guard exposureDuration.isFinite, exposureDuration > 0 else { return false }
        return mainsFrequencies.allSatisfy {
            ripple(exposureDuration: exposureDuration, mainsFrequency: $0) > visibleRipple
        }
    }

    /// The shutter speeds to suggest, longest first: for each mains frequency two pulses (1/50 s and
    /// 1/60 s), or one (1/100 s and 1/120 s) where a frame is too short for two.
    ///
    /// - Parameters:
    ///   - frameRate: The frame rate, in frames per second. No exposure is longer than a frame.
    ///   - range: The exposure times the lens has, in seconds, or `nil` when unknown.
    /// - Returns: The times, in seconds; empty when a frame is shorter than one pulse, as at 240
    ///   frames a second.
    public static func evenShutters(frameRate: VideoFrameRate, in range: ClosedRange<Double>?) -> [Double] {
        mainsFrequencies.compactMap { frequency in
            [1 / frequency, 1 / (2 * frequency)].first { duration in
                duration * frameRate.framesPerSecond <= 1 && range?.contains(duration) ?? true
            }
        }.sorted(by: >)
    }
}

extension CameraModel {
    /// Whether to say that the lights may flicker in the video: the camera runs in Video, finds
    /// flickering light (``ExposureReading/findsFlicker``), and the shutter in use shows it at either
    /// mains frequency (``LightFlicker/showsFlicker(exposureDuration:)``).
    ///
    /// `false` while the person's setting is off (``VideoSettings/showsFlickerHint``), and once they
    /// closed the hint (``AutoControlIntent/dismissFlickerHint``), for at least
    /// ``TimingOptions/flickerHintQuietTime``. Say "may": the camera reports the scene, not the
    /// recording. The hint changes nothing by itself.
    public var showsFlickerHint: Bool {
        video.isOn && video.plan != nil && video.settings.showsFlickerHint && manual.findsFlicker
            && manual.flickerHintClosedAt == nil
    }

    /// The shutter speeds that even out mains light and fit the recording and the lens, for the hint to
    /// name (``LightFlicker/evenShutters(frameRate:in:)``). Empty in Photo, and where none fits.
    public var evenShutters: [Double] {
        guard video.isOn, let plan = video.plan else { return [] }
        return LightFlicker.evenShutters(frameRate: plan.frameRate, in: selectedLens?.exposureDurationRange)
    }
}

extension ManualControlsModel {
    /// Follows a reading: whether the light flickers at the shutter in use.
    ///
    /// - Parameter reading: The reading, or `nil` once the readings start over.
    func updateFlicker(_ reading: ExposureReading?) {
        // Before, for a quiet time that passed since the last reading; after, for a hint that is no
        // longer wanted.
        endFlickerHintClosingIfDue()
        let finds = reading.map {
            $0.findsFlicker && LightFlicker.showsFlicker(exposureDuration: $0.exposureDuration)
        } ?? false
        if finds != findsFlicker { findsFlicker = finds }
        endFlickerHintClosingIfDue()
    }

    /// Hides the flicker hint until `endFlickerHintClosingIfDue()` ends the closing. Only while it is
    /// wanted: closing it can't hide a hint that hasn't come yet.
    func dismissFlickerHint() {
        guard findsFlicker else { return }
        flickerHintClosedAt = now()
    }

    /// Ends a closing once ``flickerHintQuietTime`` has passed, but only while the hint isn't wanted: a
    /// closed hint doesn't come back while the same light and shutter last. Asked at each reading;
    /// nothing waits.
    private func endFlickerHintClosingIfDue() {
        guard !findsFlicker, let flickerHintClosedAt, now() - flickerHintClosedAt >= flickerHintQuietTime else { return }
        self.flickerHintClosedAt = nil
    }
}
