import NopeCore

// Which Video settings the camera's status line shows as pills (issue #22; docs/design/release-1.3.md,
// section 4b). The pills themselves are drawn by `VideoStatePills`. App logic under the coverage gate
// (App/NopeUI/Logic/).

/// One Video setting that isn't at its default and changes the next recording or the picture on the screen.
///
/// The format has the status line's first place, so it has no pill. A setting that the camera
/// already shows has none either: Sound off is the meter's "No sound", and False Color has its
/// legend. Normal Contrast LUT has no sign on the camera (the maintainer's decision of 2026-12-28).
///
/// To add a setting: add its case here, say in ``canChangeWhileRecording`` whether a recording fixes
/// it, and draw it in `VideoStatePills`.
enum VideoPill: Equatable {
    /// Another size than the format's largest.
    case resolution(VideoResolution)
    /// Another frame rate, in frames per second.
    case frameRate(VideoFrameRate)
    /// Stabilization is on, at a level.
    case stabilization(VideoStabilization)
    /// Smooth Autofocus was turned on or off, whichever isn't the default.
    case smoothFocus(Bool)
    /// Exposure and white balance are locked when a recording starts.
    case lock
    /// The timecode counts from something else.
    case timecode(VideoSettings.TimecodeSource)
    /// Keep Shutter Angle is off, so a shutter speed set by hand stays when the frame rate changes.
    case keepsShutterSpeed
    /// A frame guide is drawn on the picture.
    case frameGuide(VideoSettings.FrameGuide)
    /// The safe area is drawn on the picture.
    case safeArea
    /// The sound is recorded in other channels.
    case soundChannels(VideoSettings.SoundChannels)
    /// A microphone was chosen, by its identifier.
    case microphone(id: String)
    /// The microphone's gain was set, from 0 to 1.
    case inputGain(Double)
    /// The sound plays in the headphones.
    case monitoring

    /// Whether the setting can change while the camera records. The others are fixed in the file.
    var canChangeWhileRecording: Bool {
        switch self {
        case .frameGuide, .safeArea, .inputGain, .monitoring: true
        case .resolution, .frameRate, .stabilization, .smoothFocus, .lock, .timecode, .keepsShutterSpeed, .soundChannels, .microphone: false
        }
    }

    /// The settings a pill is compared with: the app's defaults, in the person's format, so another
    /// format's own size or frame rate doesn't count as a change.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - defaults: The app's defaults.
    /// - Returns: The settings to work out the default recording from.
    static func reference(for settings: VideoSettings, defaults: VideoSettings) -> VideoSettings {
        var reference = defaults
        reference.format = settings.format
        return reference
    }

    /// The settings to show, in display order.
    ///
    /// Size, frame rate and stabilization are read from the recording's plan, so a choice that the
    /// lens can't record shows no pill that would be untrue.
    ///
    /// - Parameters:
    ///   - plan: What the camera is configured to record, or `nil` for nothing.
    ///   - referencePlan: What it would record with ``reference(for:defaults:)``.
    ///   - settings: The person's settings.
    ///   - defaults: The app's defaults.
    ///   - canSmoothFocus: Whether the lens is autofocusing and can do so more slowly. Without it the
    ///     choice changes nothing, so it has no pill.
    /// - Returns: The settings that aren't at their defaults.
    static func current(
        plan: VideoPlan?, referencePlan: VideoPlan?, settings: VideoSettings, defaults: VideoSettings,
        canSmoothFocus: Bool = false
    ) -> [VideoPill] {
        guard let plan, let referencePlan else { return [] }
        var pills: [VideoPill] = []
        if plan.option.resolution != referencePlan.option.resolution { pills.append(.resolution(plan.option.resolution)) }
        if plan.frameRate != referencePlan.frameRate { pills.append(.frameRate(plan.frameRate)) }
        if plan.stabilizes, plan.stabilization != referencePlan.stabilization { pills.append(.stabilization(plan.stabilization)) }
        if canSmoothFocus, settings.smoothsFocus != defaults.smoothsFocus { pills.append(.smoothFocus(settings.smoothsFocus)) }
        if settings.locksExposureAndWhiteBalance, !defaults.locksExposureAndWhiteBalance { pills.append(.lock) }
        if settings.timecode != defaults.timecode { pills.append(.timecode(settings.timecode)) }
        if defaults.keepsShutterAngle, !settings.keepsShutterAngle { pills.append(.keepsShutterSpeed) }
        if settings.frameGuide != defaults.frameGuide { pills.append(.frameGuide(settings.frameGuide)) }
        if settings.showsSafeArea, !defaults.showsSafeArea { pills.append(.safeArea) }
        // The sound's choices change nothing while no sound is recorded.
        guard plan.recordsSound else { return pills }
        if plan.soundChannels != defaults.soundChannels { pills.append(.soundChannels(plan.soundChannels)) }
        if let id = settings.microphoneID { pills.append(.microphone(id: id)) }
        if let gain = settings.inputGain { pills.append(.inputGain(gain)) }
        if settings.monitorsSound { pills.append(.monitoring) }
        return pills
    }
}
