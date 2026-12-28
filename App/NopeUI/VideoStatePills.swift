import NopeCore
import SwiftUI

/// The status line's pills for Video settings that aren't at their defaults (issue #22;
/// docs/design/release-1.3.md, section 4b). Which ones show is decided by ``VideoPill``; this draws
/// them and says what a tap does. ``StatePills`` adds them after the pills Photo and Video share.
///
/// While recording, a pill whose setting is fixed in the file is dimmed and says why (string VT63).
@MainActor
enum VideoStatePills {
    /// The pills, in display order.
    ///
    /// - Parameter context: The model and settings.
    static func current(_ context: CameraControlContext) -> [StatePill] {
        let video = context.model.video
        let settings = context.settings.video
        let defaults = context.settings.factoryVideo
        let reference = context.model.selectedLens.flatMap {
            video.choices(for: $0, settings: VideoPill.reference(for: settings, defaults: defaults))?.plan
        }
        return VideoPill.current(plan: video.plan, referencePlan: reference, settings: settings, defaults: defaults,
            canSmoothFocus: StatePills.canSmoothFocus(context))
            .map { pill($0, context) }
    }

    /// One pill.
    ///
    /// - Parameters:
    ///   - item: The setting.
    ///   - context: The model and settings.
    private static func pill(_ item: VideoPill, _ context: CameraControlContext) -> StatePill {
        let settings = context.settings
        let defaults = settings.factoryVideo
        let isBlocked = context.model.video.state.isActive && !item.canChangeWhileRecording
        /// Creates the pill, dimmed while the setting can't change.
        func make(
            _ id: String, _ systemImage: String, text: Text, label: Text, actions: [StatePill.Action]
        ) -> StatePill {
            StatePill(
                id: id, systemImage: systemImage, text: text, label: label, actions: actions, value: text,
                blockedHint: isBlocked ? SoundText.stopRecording : nil)
        }
        /// Creates an action that changes the video settings.
        func action(_ id: String, _ title: Text, _ change: @escaping (inout VideoSettings) -> Void) -> StatePill.Action {
            StatePill.Action(id: id, title: title) { settings.changeVideo(change) }
        }
        let choices = context.model.videoChoices(settings.video)
        switch item {
        case .vertical:
            return make(
                "videoShape", "rectangle.portrait",
                text: Text("Vertical", bundle: .module, comment: "Short text of the pill on the camera in Video while Vertical Video is on: every video is recorded higher than wide (string VT122). Awaiting the maintainer's approval."),
                label: Text(SettingsText.videoVertical),
                actions: [
                    action("wide", Text("Turn Off Vertical Video", bundle: .module, comment: "Action of the Vertical pill on the camera in Video: videos are recorded wide again (string VT123). Vertical Video is the name of the switch in Settings. Awaiting the maintainer's approval.")) {
                        $0.shape = defaults.shape
                    }
                ])
        case .resolution(let size):
            return make(
                "videoResolution", "aspectratio", text: Text(verbatim: VideoText.name(of: size)),
                label: Text(SettingsText.videoResolution),
                actions: (choices?.resolutions ?? []).filter { $0 != size }.map { other in
                    action(other.rawValue, Text(verbatim: VideoText.name(of: other))) { $0.resolution = other }
                })
        case .frameRate(let rate):
            return make(
                "videoFrameRate", "speedometer", text: Text(verbatim: VideoText.frameRate(rate)),
                label: Text(SettingsText.videoFrameRate),
                actions: (choices?.frameRates ?? []).filter { $0 != rate }.map { other in
                    action("\(other)", Text(verbatim: VideoText.frameRate(other))) { $0.frameRate = other }
                })
        case .stabilization:
            return make(
                "videoStabilization", "gyroscope", text: Text(verbatim: VideoText.stabilized),
                label: Text(SettingsText.videoStabilization),
                actions: [
                    action("off", Text("Turn Off Stabilization", bundle: .module, comment: "Action of the Stabilization pill on the camera in Video: the picture is no longer steadied (issue #22).")) {
                        $0.stabilizes = false
                    }
                ])
        case .smoothFocus(let isOn):
            return make(
                "videoSmoothFocus", StatePills.smoothFocusSymbol, text: isOn ? SmoothFocusText.on : SmoothFocusText.off,
                label: Text(SettingsText.videoSmoothFocus),
                actions: [
                    action(isOn ? "off" : "on", isOn ? SmoothFocusText.turnOff : SmoothFocusText.turnOn) {
                        $0.smoothsFocus = !isOn
                    }
                ])
        case .lock:
            return make(
                "videoLock", "lock",
                text: Text("Lock When Recording", bundle: .module, comment: "Short text of the pill on the camera in Video while Lock Exposure and White Balance is on: both stay as they are from the start of a recording to its end (issue #22, string VT110)."),
                label: Text(SettingsText.videoLockExposureAndWhiteBalance),
                actions: [
                    action("off", Text("Turn Off Lock When Recording", bundle: .module, comment: "Action of the Lock When Recording pill on the camera in Video: exposure and white balance follow the light during recordings again (issue #22).")) {
                        $0.locksExposureAndWhiteBalance = false
                    }
                ])
        case .timecode(let source):
            return make(
                "videoTimecode", "clock", text: Text(verbatim: VideoTimecodeText.name(of: source)),
                label: Text(VideoTimecodeText.timecode),
                actions: [
                    action("reset", Text("Reset Timecode", bundle: .module, comment: "Action of the Timecode pill on the camera in Video: returns the Timecode setting to its default, Time of Day (issue #22).")) {
                        $0.timecode = defaults.timecode
                    }
                ])
        case .keepsShutterSpeed:
            return make(
                "videoKeepShutterAngle", "camera.aperture",
                text: Text("Keeps Shutter Speed", bundle: .module, comment: "Short text of the pill on the camera in Video while Keep Shutter Angle is off: a shutter speed set by hand stays the same when the frame rate changes (issue #22, string VT107)."),
                label: Text(SettingsText.videoKeepShutterAngle),
                actions: [
                    action("on", Text("Turn On Keep Shutter Angle", bundle: .module, comment: "Action of the Keeps Shutter Speed pill on the camera in Video: a shutter speed set by hand changes with the frame rate again (issue #22). Keep Shutter Angle is the name of the switch in Settings.")) {
                        $0.keepsShutterAngle = true
                    }
                ])
        case .frameGuide(let guide):
            return make(
                "videoFrameGuide", "rectangle.center.inset.filled",
                text: Text(verbatim: FrameGuideText.lineValue(guide) ?? FrameGuideText.name(of: guide)),
                label: Text(SettingsText.videoFrameGuides),
                actions: [
                    action("reset", Text("Turn Off Frame Guides", bundle: .module, comment: "Action of the frame guide's pill on the camera in Video: the lines of the guide are no longer drawn on the picture (issue #22).")) {
                        $0.frameGuide = defaults.frameGuide
                    }
                ])
        case .soundChannels(let channels):
            return make(
                "videoChannels", "speaker.wave.1", text: SoundText.name(of: channels), label: SoundText.channels,
                actions: [
                    action("reset", Text("Reset Channels", bundle: .module, comment: "Action of the Channels pill on the camera in Video: returns the sound's channels to their default, Stereo (issue #22). Sound channels, not television channels.")) {
                        $0.soundChannels = defaults.soundChannels
                    }
                ])
        case .microphone(let id):
            let name = context.model.video.sound.status?.microphones.first { $0.id == id }?.name
            return make(
                "videoMicrophone", "microphone",
                text: name.map { Text(verbatim: $0) } ?? Text(SettingsText.videoMicrophone),
                label: Text(SettingsText.videoMicrophone),
                actions: [
                    action("automatic", Text("Let iOS Choose the Microphone", bundle: .module, comment: "Action of the Microphone pill on the camera in Video: returns the Microphone setting to Automatic (issue #22).")) {
                        $0.microphoneID = nil
                    }
                ])
        case .inputGain(let gain):
            return make(
                "videoInputGain", "slider.horizontal.3", text: Text(gain, format: .percent.precision(.fractionLength(0))),
                label: SoundText.inputGain, actions: [action("reset", SoundText.resetGain) { $0.inputGain = nil }])
        case .monitoring:
            return make(
                "videoMonitoring", "headphones",
                text: Text("Monitoring", bundle: .module, comment: "Short text of the pill on the camera in Video while Headphone Monitoring is on: the sound being recorded plays in the headphones (issue #22)."),
                label: Text(SettingsText.videoMonitoring),
                actions: [
                    action("off", Text("Turn Off Headphone Monitoring", bundle: .module, comment: "Action of the Monitoring pill on the camera in Video: the sound no longer plays in the headphones (issue #22).")) {
                        $0.monitorsSound = false
                    }
                ])
        }
    }
}
