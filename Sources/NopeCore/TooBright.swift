import Foundation

extension CameraModel {
    /// Whether to say that the video is too bright for the shutter the person set: the camera runs in
    /// Video, the shutter is set by hand, ISO is as low as the format goes, the aperture can't close
    /// any further, and the meter has read too bright for a moment without a break
    /// (``TooBrightRule``). An ND filter or a faster shutter is then all that helps.
    ///
    /// `false` while the person's setting is off (``VideoSettings/showsTooBrightHint``), and once they
    /// closed the hint (``AutoControlIntent/dismissTooBrightHint``), for at least
    /// ``TimingOptions/tooBrightHintQuietTime``. The hint changes nothing by itself.
    public var showsTooBrightHint: Bool {
        video.isOn && video.plan != nil && video.settings.showsTooBrightHint && manual.settings.shutter != nil
            && manual.findsTooBright && manual.tooBrightHintClosedAt == nil
    }
}

/// When a video counts as too bright for the shutter set by hand: the numbers and the check behind
/// ``CameraModel/showsTooBrightHint``.
///
/// Every number is a choice until it is checked on a device (docs/TESTING.md, "The too bright hint
/// on a device").
enum TooBrightRule {
    /// How far over the meter counts as too bright: 1 EV, twice the light. Log video is often exposed
    /// a little over on purpose, which this leaves alone.
    static let offset = 1.0

    /// How far the reading must fall before the hint leaves, in EV: a third of a stop less, so that it
    /// doesn't come and go at the limit.
    static let returnMargin = ControlScale.thirdStop

    /// How long the picture must be too bright without a break: 2 seconds, so that a pan past a window
    /// shows nothing.
    static let settleTime = Duration.seconds(2)

    /// Whether a reading is too bright and nothing but a filter or a faster shutter can change it.
    ///
    /// The meter measures against the exposure compensation the person set, so a picture they made
    /// brighter on purpose doesn't count.
    ///
    /// - Parameters:
    ///   - reading: What the camera is using now.
    ///   - lens: The lens, with the ranges of the format in use.
    ///   - closesAperture: Whether the camera can still close the aperture by itself: it sets it, and
    ///     the lens can change it.
    ///   - isFound: Whether the last reading was too bright, for the margin.
    /// - Returns: `false` when the lens reports no ISO range.
    static func applies(to reading: ExposureReading, lens: Lens, closesAperture: Bool, isFound: Bool) -> Bool {
        guard let isoRange = lens.isoRange else { return false }
        // The same tolerance as the Light Meter's: a sixth of a stop.
        let margin = pow(2, LightMeter.rangeEndTolerance)
        guard reading.iso <= isoRange.lowerBound * margin, reading.exposureOffset >= (isFound ? offset - returnMargin : offset)
        else { return false }
        guard closesAperture, let aperture = lens.aperture else { return true }
        // A stop is a factor of √2 in the f-number.
        return reading.aperture * margin.squareRoot() >= aperture.maximumFNumber
    }
}

extension ManualControlsModel {
    /// Follows a reading: whether the video is too bright for the shutter set by hand.
    ///
    /// The camera sends a reading only when one of its values changes, so none may follow the first
    /// one that is too bright. One wait of ``TooBrightRule/settleTime`` then finds it; nothing runs
    /// while the picture isn't too bright, nor in Photo.
    ///
    /// - Parameter reading: The reading, or `nil` once the readings start over.
    func updateTooBright(_ reading: ExposureReading?) {
        // Before, for a quiet time that passed since the last reading; after, for a hint that is no
        // longer wanted.
        endTooBrightHintClosingIfDue()
        // The fast shutter rule is off in Video only (``setLimitsAutoShutter(_:)``).
        guard let reading, let lens, !limitsAutoShutter, settings.shutter != nil,
            TooBrightRule.applies(
                to: reading, lens: lens, closesAperture: closesAperture(of: lens), isFound: tooBrightSince != nil)
        else {
            tooBrightWait?.cancel()
            tooBrightWait = nil
            tooBrightSince = nil
            if findsTooBright { findsTooBright = false }
            endTooBrightHintClosingIfDue()
            return
        }
        guard tooBrightSince == nil else { return }
        let since = now()
        tooBrightSince = since
        tooBrightWait = Task { [weak self, clock] in
            guard (try? await clock.sleep(since + TooBrightRule.settleTime)) != nil else { return }
            // A later start replaces this one, so an old wait can't answer for it.
            guard let self, tooBrightSince == since else { return }
            findsTooBright = true
        }
    }

    /// Whether the camera can still close the aperture by itself: the lens can change it, the person
    /// left it on Auto, and the camera isn't holding it (``holdsAutomaticAperture``).
    ///
    /// - Parameter lens: The lens.
    private func closesAperture(of lens: Lens) -> Bool {
        capabilities.supportsAperturePriority && lens.aperture?.isVariable == true && settings.aperture == nil
            && !holdsAutomaticAperture
    }

    /// Hides the too bright hint until `endTooBrightHintClosingIfDue()` ends the closing. Only while it
    /// is wanted: closing it can't hide a hint that hasn't come yet.
    func dismissTooBrightHint() {
        guard findsTooBright else { return }
        tooBrightHintClosedAt = now()
    }

    /// Ends a closing once ``tooBrightHintQuietTime`` has passed, but only while the hint isn't wanted: a
    /// closed hint doesn't come back while the same light and shutter last. Asked at each reading;
    /// nothing waits.
    private func endTooBrightHintClosingIfDue() {
        guard !findsTooBright, let tooBrightHintClosedAt, now() - tooBrightHintClosedAt >= tooBrightHintQuietTime else { return }
        self.tooBrightHintClosedAt = nil
    }
}
