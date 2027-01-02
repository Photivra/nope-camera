import Foundation
import NopeCore

/// What Siri and Shortcuts say for each ``ShortcutOutcome`` (issue #62): whether the photo was
/// saved and signed, what changed, or why not. Never image data or metadata.
enum ShortcutDialog {
    /// The sentence for an outcome, as each ``ShortcutOutcome`` case documents it.
    ///
    /// - Parameter outcome: How the request ended.
    /// - Returns: A whole, localized sentence.
    static func message(for outcome: ShortcutOutcome) -> LocalizedStringResource {
        switch outcome {
        case .saved(isSigned: true):
            LocalizedStringResource(
                "Photo saved and signed.", comment: "Siri's answer after nope. took and saved a signed photo.")
        case .saved(isSigned: false):
            LocalizedStringResource(
                "Photo saved. It isn't signed.",
                comment: "Siri's answer after nope. saved a photo without a Content Credentials signature.")
        case .savedSeveral(_, allSigned: true):
            LocalizedStringResource(
                "Photos saved and signed.",
                comment: "Siri's answer after nope. saved an exposure bracket, each frame its own signed photo.")
        case .savedSeveral(_, allSigned: false):
            LocalizedStringResource(
                "Photos saved. Not all of them are signed.",
                comment: "Siri's answer after nope. saved an exposure bracket in which some photos aren't signed.")
        case .notSaved:
            LocalizedStringResource(
                "The photo wasn't saved. nope. shows why.",
                comment: "Siri's answer when the photo couldn't be taken or saved. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case .cancelled:
            LocalizedStringResource(
                "The timer was canceled. No photo was taken.",
                comment: "Siri's answer when the self-timer was cancelled on the phone before the photo.")
        case .timerFinishedWithoutPhoto:
            LocalizedStringResource(
                "The timer finished, but the photo couldn't be taken. No photo was taken.", table: "Honesty",
                comment: "Siri's answer when the self-timer reached zero but nope. couldn't take the photo then, for example because a photo was still being saved or the compare view was open. Not a canceled timer. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: no photo was taken.")
        case .photoNotConfirmed:
            LocalizedStringResource(
                "nope. didn't finish taking the photo in time. Open nope. to see whether it was saved.", table: "Honesty",
                comment: "Siri's answer when it stopped waiting for the photo after a time limit, before the photo was taken and saved. The photo may still be saved; nope.'s camera screen shows it. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. \"the app\" is Photivra Nope Camera. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: it doesn't say whether a photo was taken or saved.")
        case .timerStarted(let seconds):
            LocalizedStringResource(
                "Timer started, \(seconds) seconds. nope. shows the result.", table: "Honesty",
                comment: "Siri's answer when a photo was asked for with a delay longer than Siri waits: the self-timer started, and nope. takes the photo when it ends and shows the result on its camera screen. The number is the delay in seconds, more than 10. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: it doesn't say a photo was taken.")
        case .busy:
            LocalizedStringResource(
                "nope. is already taking a photo.",
                comment: "Siri's answer when a photo, countdown or burst is already running. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case .lensBusy:
            LocalizedStringResource(
                "nope. is busy. The lens didn't change.",
                comment: "Siri's answer when Switch Lens is asked for while nope. is taking a photo, a countdown, burst, interval series or astro run is running, or the compare view is open; the lens stays as it was. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case .busyWithEarlierRequest:
            LocalizedStringResource(
                "nope. is still doing an earlier request. Nothing changed.",
                comment: "Siri's answer when the request waited too long behind an earlier Siri, Shortcuts or Apple Watch request that nope. was still doing. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case .lensUnavailable:
            LocalizedStringResource(
                "This device doesn't have that lens.",
                comment: "Siri's answer when the lens asked for doesn't exist on this iPhone or iPad.")
        case .lensSelected(.ultraWide):
            LocalizedStringResource(
                "Now using the ultra wide camera.", comment: "Siri's answer after nope. switched to the ultra wide rear camera.")
        case .lensSelected(.wide):
            LocalizedStringResource(
                "Now using the wide camera.", comment: "Siri's answer after nope. switched to the wide (main) rear camera.")
        case .lensSelected(.telephoto):
            LocalizedStringResource(
                "Now using the telephoto camera.", comment: "Siri's answer after nope. switched to the telephoto rear camera.")
        case .lensSelected(.front):
            LocalizedStringResource(
                "Now using the front camera.", comment: "Siri's answer after nope. switched to the front (selfie) camera.")
        case .lensSelected(.frontUltraWide):
            LocalizedStringResource(
                "Now using the front ultra wide camera.",
                comment: "Siri's answer after nope. switched to the front ultra wide camera. Some devices, such as some iPads, have two front cameras: this one sees wider than the other.")
        case .lightOn:
            LocalizedStringResource(
                "The light is on.", comment: "Siri's answer after nope. turned its steady light (the torch) on.")
        case .lightOff:
            LocalizedStringResource(
                "The light is off.", comment: "Siri's answer after nope.'s steady light (the torch) was turned off, or was already off.")
        case .noLight:
            LocalizedStringResource(
                "This lens has no light.", comment: "Siri's answer when the lens in use has no steady light (torch), for example the front camera.")
        case .lightUnavailable:
            LocalizedStringResource(
                "The light isn't available right now.",
                comment: "Siri's answer when the system didn't allow the steady light (torch), for example because the phone is warm, or the night sky helper keeps it off.")
        case .intervalStarted:
            LocalizedStringResource(
                "Interval shooting started.", comment: "Siri's answer after nope. started a series of photos at a fixed interval.")
        case .intervalBlockedByAstro:
            LocalizedStringResource(
                "Astro is on. Turn it off in Interval Shooting to start a series.",
                comment: "Siri's answer when interval shooting was asked for while nope.'s night sky helper is on. Astro is the helper's name on the camera; it is a switch in Interval Shooting, the settings of the camera's Interval mode.")
        case .intervalNotShorterThanTime:
            LocalizedStringResource(
                "Interval shooting didn't start. The time between photos must be shorter than the duration.",
                comment: "Siri's answer when interval shooting was asked for with a duration that is no longer than the time between photos, so the series would take only one photo.")
        case .intervalStopped:
            LocalizedStringResource(
                "Interval shooting stopped. The photos taken are saved.",
                comment: "Siri's answer after nope.'s interval series was stopped; the photos already taken are kept.")
        case .noIntervalRunning:
            LocalizedStringResource(
                "No interval series is running.", comment: "Siri's answer when asked to stop interval shooting while none runs.")
        case .focusRangeSet(.unlimited):
            LocalizedStringResource(
                "Autofocus has no range limit.", comment: "Siri's answer after nope.'s autofocus range limit (Close-Up or Far Focus) was lifted.")
        case .focusRangeSet(.closeUp):
            LocalizedStringResource(
                "Close-Up is on.", comment: "Siri's answer after nope. limited autofocus to near subjects. Close-Up is the camera control's name.")
        case .focusRangeSet(.far):
            LocalizedStringResource(
                "Far Focus is on.", comment: "Siri's answer after nope. limited autofocus to far subjects. Far Focus is the camera control's name.")
        case .focusRangeUnavailable:
            LocalizedStringResource(
                "This lens can't limit its focus range.", comment: "Siri's answer when the lens in use can't limit autofocus to near or far subjects.")
        case .whiteBalanceMeasured(isAtCameraLimit: false):
            LocalizedStringResource("The white balance is set.", comment: "Siri's answer after nope. measured the white balance from the middle of the picture and set it (issue #418).")
        case .whiteBalanceMeasured(isAtCameraLimit: true):
            LocalizedStringResource(
                "The camera can't fully correct this light. The closest white balance is set.", comment: "Siri's answer after nope. measured the white balance and the value is beyond what the camera can set, so the closest value is set (issue #418).")
        case .whiteBalanceNotMeasured:
            LocalizedStringResource("Couldn't measure the white balance. Nothing changed.", comment: "Siri's answer when nope.'s white balance measurement gave no usable value; the white balance has not changed (issue #418).")
        case .whiteBalanceMeasurementUnavailable:
            LocalizedStringResource(
                "The white balance can't be measured now. Turn on Manual Controls, or wait until a ProRes RAW recording ends.",
                comment: "Siri's answer when nope. can't measure the white balance now: Manual Controls are off, the lens can't set its white balance, or a ProRes RAW recording is running, which keeps one white balance from start to end (issue #418). Manual Controls is the name of the camera's switch.")
        case .photoSizeSet:
            LocalizedStringResource(
                "The photo size is set.", comment: "Siri's answer after nope. changed a lens's photo size; it applies from the next photo.")
        case .noPhotoSizeChoice:
            LocalizedStringResource(
                "This lens has only one photo size.", comment: "Siri's answer when the lens offers no choice of photo size.")
        case .bracketUnavailable:
            LocalizedStringResource(
                "This lens can't take that bracket.",
                comment: "Siri's answer when the lens in use can't take the exposure bracket asked for: it has no manual exposure, or takes fewer photos in one bracket.")
        case .focusBracketUnavailable:
            LocalizedStringResource(
                "This lens's focus can't be set, so it can't take a focus bracket.",
                comment: "Siri's answer when the lens in use can't take a focus bracket: the app can't set its focus.")
        case .focusBracketStopped(let saved, let total):
            LocalizedStringResource(
                "The focus bracket stopped: \(saved) of \(total) photos saved.",
                comment: "Siri's answer when a focus bracket ended before its last frame. The first number is the photos saved, the second the frames asked for.")
        case .focusBracketBlockedByAstro:
            LocalizedStringResource(
                "Astro is on. Turn it off to take a focus bracket.",
                comment: "Siri's answer when a focus bracket was asked for while nope.'s night sky helper is on; nothing was taken. Astro is the helper's name on the camera.")
        case .savedSome(let saved, let total):
            LocalizedStringResource(
                "\(saved) of \(total) photos saved. nope. shows why the others weren't.",
                comment: "Siri's answer when a bracket, burst or focus bracket saved some of its photos and then failed. The first number is the photos saved, the second the photos planned. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case .presetApplied(let result):
            presetMessage(for: result)
        case .presetUnavailable:
            LocalizedStringResource(
                "That preset can't be found. Nothing changed.",
                comment: "Siri's answer when the settings preset asked for was deleted or can't be read.")
        case .recordingStarted, .recordingTimerStarted, .recordingNotStarted, .recordingCancelled, .alreadyRecording, .noRecording,
            .videoSaved, .videoNotSaved, .videoStillSaving, .videoUnavailable, .cameraIsInPhoto, .cameraIsInVideo,
            .cameraIsPhotoOnly, .cameraIsVideoOnly, .cameraModeSet, .cameraModeLockedByRecording, .soundSet:
            VideoShortcutDialog.message(for: outcome)
        case .cameraUnavailable(.needsPermission):
            LocalizedStringResource(
                "Open nope. to allow camera access.",
                comment: "Siri's answer when nope. hasn't asked for camera access yet. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case .cameraUnavailable(.permissionDenied):
            LocalizedStringResource(
                "Camera access is off for nope. You can turn it on in the Settings app.",
                comment: "Siri's answer when camera access was declined. Settings is the iOS app. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case .cameraUnavailable(.noCamera):
            LocalizedStringResource(
                "This device has no camera nope. can use.",
                comment: "Siri's answer on a device without a usable camera. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case .cameraUnavailable(.notRunning):
            LocalizedStringResource(
                "The camera isn't available right now.",
                comment: "Siri's answer when the camera didn't start, is in use by another app or is paused.")
        }
    }

    /// What Siri says after a preset was applied: which one, whether everything applied as saved,
    /// and that the Presets list can undo it.
    ///
    /// - Parameter result: The result of the apply.
    /// - Returns: A whole, localized sentence.
    static func presetMessage(for result: PresetApplyResult) -> LocalizedStringResource {
        switch (result.name, result.notices.isEmpty) {
        case (nil, true):
            LocalizedStringResource(
                "Factory Defaults applied. You can undo it in Presets.",
                comment: "Siri's answer after nope. returned every setting to a fresh install's. Presets is the name of the list in nope.'s Settings.")
        case (nil, false):
            LocalizedStringResource(
                "Factory Defaults applied, but some settings couldn't be applied as saved. Presets in nope. shows which, and can undo it.",
                comment: "Siri's answer after nope. applied Factory Defaults but, for example, the camera wasn't on. Presets is the name of the list in nope.'s Settings. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        case (let name?, true):
            LocalizedStringResource(
                "“\(name)” applied. You can undo it in Presets.",
                comment: "Siri's answer after nope. applied a saved settings preset. The placeholder is the preset's name, in the language's quotation marks. Presets is the name of the list in nope.'s Settings.")
        case (let name?, false):
            LocalizedStringResource(
                "“\(name)” applied, but some settings couldn't be applied as saved. Presets in nope. shows which, and can undo it.",
                comment: "Siri's answer after nope. applied a saved settings preset but, for example, location access is off or the lens doesn't exist on this device. The placeholder is the preset's name, in the language's quotation marks. Photivra Nope Camera is the app's full name; use it in full and don't shorten it.")
        }
    }
}
