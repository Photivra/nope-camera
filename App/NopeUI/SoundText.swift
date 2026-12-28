import NopeCore
import SwiftUI

/// The words of sound in Video, on the camera and in Settings (docs/design/release-1.3.md, sections
/// 4 and 4a). What is and isn't recorded is a claim, so those words live in `Honesty.xcstrings`.
enum SoundText {
    // MARK: - The level meter

    /// The meter's spoken name.
    static var meterName: Text {
        Text("Sound level", bundle: .module, comment: "VoiceOver name of the level meter on the camera in Video: two small bars that show how loud the sound is. Its value is normal, loud or clipping.")
    }

    /// The meter's spoken value.
    ///
    /// - Parameter loudness: The meter in words.
    /// - Returns: "Normal", "Loud" or "Clipping".
    static func value(_ loudness: SoundLoudness) -> String {
        switch loudness {
        case .normal:
            String(localized: "Sound level: normal", defaultValue: "Normal", bundle: .module, comment: "VoiceOver value of the camera's sound level meter: the sound is not too loud.")
        case .loud:
            String(localized: "Sound level: loud", defaultValue: "Loud", bundle: .module, comment: "VoiceOver value of the camera's sound level meter: the sound is close to the loudest that can be recorded.")
        case .clipping:
            String(localized: "Sound level: clipping", defaultValue: "Clipping", bundle: .module, comment: "VoiceOver value of the camera's sound level meter: the sound was louder than can be recorded, so its loudest parts are cut off. The usual term in sound recording.")
        }
    }

    /// "Clipped" (string VT51).
    static var clipped: Text {
        Text("Clipped", bundle: .module, comment: "Beside the camera's sound level meter after the sound was too loud to record, so its loudest parts were cut off; it stays until the recording stops or the meter is tapped (string VT51). Keep it short.")
    }

    /// "The sound clipped.": what VoiceOver says once, when the meter first shows "Clipped".
    static var clippedAnnouncement: String {
        String(localized: "The sound clipped.", bundle: .module, comment: "VoiceOver announcement on the camera in Video, once, when the sound was too loud to record and the sound level meter starts to show Clipped. Clipped is the usual term in sound recording.")
    }

    /// What a tap on a clipped meter does.
    static var clearClipped: Text {
        Text("Clear Clipped Mark", bundle: .module, comment: "VoiceOver action of the camera's sound level meter while it says Clipped: removes that word.")
    }

    /// "No sound", in the meter's place.
    static var noSound: Text {
        Text("No sound", tableName: "Honesty", bundle: .module, comment: "On the camera in Video, in place of the sound level meter, with a struck-through microphone: videos are recorded without sound. Honesty wording: must be shown whenever no sound is recorded. Approved by the maintainer, 2026-12-23.")
    }

    // MARK: - The Sound setting

    /// What Sound records (string VT16).
    static var explanation: Text {
        Text("Records sound with no effects added by the app and, where iOS allows it, without wind noise removal.", tableName: "Honesty", bundle: .module, comment: "Explanation of the Sound switch in Settings › Video (string VT16). Honesty wording: says only what the app leaves off, never that the sound is unprocessed. Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
    }

    /// Why no sound is recorded, where Sound isn't simply off.
    ///
    /// - Parameter reason: The reason.
    /// - Returns: `nil` when the person turned Sound off: the switch says so.
    static func explanation(of reason: NoSoundReason?) -> Text? {
        switch reason {
        case .timeLapse:
            Text("Time-lapse records no sound.", tableName: "Honesty", bundle: .module, comment: "In Settings › Video, under Sound while Time-lapse is on (string VT90). Approved by the maintainer, 2026-12-23.")
        case .microphoneDenied:
            Text("Off: microphone access is off", tableName: "Honesty", bundle: .module, comment: "In Settings › Video, under Sound: the person hasn't allowed the app to use the microphone, so videos have no sound (string VT67). A button that opens the Settings app follows. Approved by the maintainer, 2026-12-23.")
        case .turnedOff, nil: nil
        }
    }

    /// Why the sound's choices are dimmed (string VT63).
    static var stopRecording: Text {
        Text("Stop recording to change this.", bundle: .module, comment: "In Settings › Video, under choices that can't change while a video is being recorded (string VT63).")
    }

    /// "Channels".
    static var channels: Text {
        Text("Channels", bundle: .module, comment: "Name of the choice in Settings › Video between Stereo and Mono sound. Sound channels, not television channels.")
    }

    /// A choice of channels.
    ///
    /// - Parameter channels: The choice.
    /// - Returns: "Stereo" or "Mono".
    static func name(of channels: VideoSettings.SoundChannels) -> Text {
        switch channels {
        case .stereo:
            Text("Stereo", bundle: .module, comment: "Choice of Channels in Settings › Video: sound with a left and a right channel.")
        case .mono:
            Text("Mono", bundle: .module, comment: "Choice of Channels in Settings › Video: sound with one channel.")
        }
    }

    // MARK: - The microphone

    /// "Automatic".
    static var automatic: Text {
        Text(LocalizedStringResource("Microphone: Automatic", defaultValue: "Automatic", bundle: SettingsText.bundle, comment: "First choice of Microphone in Settings › Video: iOS chooses the microphone."))
    }

    /// "Direction".
    static var direction: Text {
        Text(LocalizedStringResource("Microphone direction", defaultValue: "Direction", bundle: SettingsText.bundle, comment: "Name of the choice in Settings › Video › Microphone of the side of the device its built-in microphones record from (issue #22). Its choices are Automatic, Front, Back and Bottom."))
    }

    /// A choice of direction.
    ///
    /// - Parameter direction: The choice, or `nil` for iOS's.
    /// - Returns: "Automatic", "Front", "Back" or "Bottom".
    static func name(of direction: MicrophoneDirection?) -> Text {
        switch direction {
        case nil:
            Text(LocalizedStringResource("Microphone direction: Automatic", defaultValue: "Automatic", bundle: SettingsText.bundle, comment: "First choice of Direction in Settings › Video › Microphone: iOS chooses the side the built-in microphones record from (issue #22)."))
        case .front:
            Text(LocalizedStringResource("Microphone direction: Front", defaultValue: "Front", bundle: SettingsText.bundle, comment: "Choice of Direction in Settings › Video › Microphone: the built-in microphones record from the side of the screen and front camera (issue #22)."))
        case .back:
            Text(LocalizedStringResource("Microphone direction: Back", defaultValue: "Back", bundle: SettingsText.bundle, comment: "Choice of Direction in Settings › Video › Microphone: the built-in microphones record from the side of the rear cameras (issue #22)."))
        case .bottom:
            Text(LocalizedStringResource("Microphone direction: Bottom", defaultValue: "Bottom", bundle: SettingsText.bundle, comment: "Choice of Direction in Settings › Video › Microphone: the built-in microphones record from the bottom edge of the device (issue #22)."))
        }
    }

    /// Why Channels shows Mono and is dimmed.
    static var directionIsMono: Text {
        Text("iOS records only mono in this direction.", tableName: "Honesty", bundle: .module, comment: "In Settings › Video › Microphone, under Channels, which then shows Mono and is dimmed: the chosen Direction of the built-in microphones has no stereo (issue #22). Approved by the maintainer, 2026-12-28.")
    }

    /// A Bluetooth microphone's note.
    static var bluetoothQuality: Text {
        Text("Bluetooth: lower sound quality", tableName: "Honesty", bundle: .module, comment: "Under the name of a Bluetooth microphone in Settings › Video › Microphone: it records in lower quality than the device's own microphones. Approved by the maintainer, 2026-12-23.")
    }

    /// Said while the chosen microphone is gone.
    static var missing: Text {
        Text("The microphone you chose isn't connected. Until it is, iOS chooses one.", tableName: "Honesty", bundle: .module, comment: "In Settings › Video › Microphone, while the chosen microphone isn't connected: another one records. Approved by the maintainer, 2026-12-23.")
    }

    /// Said while the microphones aren't known.
    static var unknown: Text {
        Text("Microphones are listed here while the camera is in Video with Sound on.", bundle: .module, comment: "In Settings › Video › Microphone while the camera isn't using a microphone: the app doesn't look for microphones then. Video is the camera's mode and Sound the switch; use their translations.")
    }

    /// "Input Gain".
    static var inputGain: Text {
        Text("Input Gain", bundle: .module, comment: "Slider in Settings › Video › Microphone: how strongly the microphone's sound is recorded. The usual term in sound recording.")
    }

    /// What the gain does to the file.
    static var inputGainNote: Text {
        Text("Input gain makes the recorded sound louder or quieter. It changes the file.", tableName: "Honesty", bundle: .module, comment: "Explanation of Input Gain in Settings › Video › Microphone. Honesty wording: it must say that the file changes. Approved by the maintainer, 2026-12-23.")
    }

    /// Gives the gain back to the microphone.
    static var resetGain: Text {
        Text("Use the Microphone's Own Gain", bundle: .module, comment: "Button under Input Gain in Settings › Video › Microphone: removes the person's gain, so the microphone's own applies.")
    }

    /// A microphone without a gain (string VT59).
    static var ownLevel: Text {
        Text("This microphone sets its own level.", tableName: "Honesty", bundle: .module, comment: "In Settings › Video › Microphone, in place of the Input Gain slider: the app can't change this microphone's gain (string VT59). Approved by the maintainer, 2026-12-23.")
    }

    // MARK: - The headphones

    /// Said while no headphones are connected (string VT53).
    static var connectHeadphones: Text {
        Text("Connect headphones to listen.", bundle: .module, comment: "In Settings › Video › Headphone Monitoring, while it is on and no headphones are connected (string VT53).")
    }

    /// "Monitor Volume" (string VT54).
    static var monitorVolume: Text {
        Text("Monitor Volume", bundle: .module, comment: "Slider in Settings › Video › Headphone Monitoring: how loud the sound is in the headphones. It never changes the recording (string VT54).")
    }

    /// What monitoring does (string VT55).
    static var monitoringExplanation: Text {
        Text("Plays the sound being recorded to your headphones. Wired or USB-C headphones play it right away; wireless headphones play it late.", tableName: "Honesty", bundle: .module, comment: "Explanation of Headphone Monitoring in Settings › Video (string VT55). No delay is stated in numbers. Approved by the maintainer, 2026-12-23.")
    }

    /// Said while wireless headphones are connected (string VT56).
    static var wireless: Text {
        Text("Wireless headphones play the sound late.", tableName: "Honesty", bundle: .module, comment: "In Settings › Video › Headphone Monitoring, while Bluetooth headphones are connected (string VT56). Approved by the maintainer, 2026-12-23.")
    }

    /// What is said about the headphones connected.
    ///
    /// - Parameters:
    ///   - headphones: The headphones, or `nil` while the camera runs without sound.
    ///   - monitors: Whether monitoring is on.
    /// - Returns: `nil` when nothing needs saying.
    static func note(for headphones: Headphones?, monitors: Bool) -> Text? {
        switch headphones {
        case .some(.none) where monitors: connectHeadphones
        case .wireless: wireless
        case .some(.none), .wired, nil: nil
        }
    }
}
