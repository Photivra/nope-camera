// The Live Activity (issue #64) is shown by the NopeControls widget extension and started by the
// app, so its attributes, its Stop intent and its views are in both (App/Shared). The Lock Screen
// capture extension also builds App/Shared, but has no Live Activity.
#if !NOPE_CAPTURE_EXTENSION
import ActivityKit
import AppIntents
import NopeCore
import SwiftUI

/// The Live Activity that shows a series and its saving on the Lock Screen and in the Dynamic
/// Island. It has no fixed attributes; everything it shows is in its content state,
/// `LiveActivityContent`: counts and status only, never image data, location or metadata.
///
/// It is updated from the device only: the app never asks for a push token
/// (`Activity.request(attributes:content:pushType:)` with no push type), and nothing is sent
/// anywhere (AGENTS.md, "No network").
struct SeriesActivityAttributes: ActivityAttributes {
    /// What the activity shows.
    typealias ContentState = LiveActivityContent
}

/// Stops the interval series, astro run or focus bracket from the Live Activity's Stop button.
///
/// A `LiveActivityIntent` runs in the app's process, not the widget extension's (App Intents,
/// `LiveActivityIntent`), so the app's ``SeriesActivityActions/stop`` does the work; it holds no
/// rules of its own. It isn't offered in the Shortcuts app: it only acts on a Live Activity.
struct StopSeriesIntent: LiveActivityIntent {
    /// The action's name.
    static let title = LocalizedStringResource(
        "Stop Series",
        comment: "The name of the action behind the Stop button on nope.'s Live Activity: stops interval shooting, the night sky helper's frames or a focus bracket.")

    /// What the action does.
    static let description = IntentDescription(
        LocalizedStringResource(
            "Stops nope.'s interval shooting, astro frames or focus bracket. Every photo already taken is saved.",
            comment: "Describes the action behind the Stop button on nope.'s Live Activity. Photivra Nope Camera is the app's full name; use it in full and don't shorten it. Approved by the maintainer, 2026-12-31."))

    /// Not listed in the Shortcuts app.
    static let isDiscoverable = false

    /// Creates the action.
    init() {}

    /// Stops the series in the app.
    ///
    /// - Returns: An empty result.
    @MainActor
    func perform() async throws -> some IntentResult {
        await SeriesActivityActions.stop?()
        return .result()
    }
}

/// What the Live Activity's buttons do, set by the app when its camera screen starts. In the
/// widget extension it stays `nil`: the intents run in the app.
@MainActor
enum SeriesActivityActions {
    /// Stops the interval series and ends the activity.
    static var stop: (@MainActor () async -> Void)?
}

/// The Live Activity's colors: the system's, or red on black in night mode (issue #61), the same
/// red as the app's night mode. The values are the design tokens (`DesignTokens.swift`, which
/// the app, the widget extension and the watch app compile with their own sources).
enum SeriesActivityStyle {
    /// Night mode's red (``NopeColor/night``).
    static var nightRed: Color { NopeColor.night }

    /// The outline of the activity and of Stop in night mode (``NopeColor/nightOutline``), as on
    /// the app's controls that are off.
    static var nightOutline: Color { NopeColor.nightOutline }

    /// The color of the signing line: secondary, or the red in night mode.
    ///
    /// - Parameter content: What the activity shows.
    /// - Returns: The color.
    static func secondary(_ content: LiveActivityContent) -> Color {
        content.isNightMode ? nightRed : .secondary
    }

    /// The color of the text and symbols.
    ///
    /// - Parameter content: What the activity shows.
    /// - Returns: The red in night mode, otherwise the system's primary color.
    static func foreground(_ content: LiveActivityContent) -> Color {
        content.isNightMode ? nightRed : .primary
    }

    /// The color of the out-of-date warning (issue #150): the warning color (``NopeColor/warning``),
    /// or the red in night mode, which has no amber. The triangle and the words carry the
    /// warning, never the color alone.
    ///
    /// - Parameter content: What the activity shows.
    /// - Returns: The color.
    static func warning(_ content: LiveActivityContent) -> Color {
        content.isNightMode ? nightRed : NopeColor.warning
    }
}

/// The symbol for what runs: SF Symbols, labeled with its name for VoiceOver.
struct SeriesActivityIcon: View {
    /// What runs.
    let kind: LiveActivityContent.Kind

    /// The symbol.
    var body: some View {
        Image(systemName: symbolName)
            .accessibilityLabel(SeriesActivityText.title(kind))
    }

    /// The symbol's name.
    private var symbolName: String {
        switch kind {
        case .interval: "timer"
        case .astro: "moon.stars"
        case .burst: "square.stack.3d.down.right"
        case .timer: "clock"
        case .focusBracket: "square.3.layers.3d"
        }
    }
}

/// The Live Activity's localized text. Each function returns a `Text`, so it can be shown and
/// used as a VoiceOver label.
enum SeriesActivityText {
    /// The name of what runs.
    ///
    /// - Parameter kind: What runs.
    /// - Returns: The name.
    static func title(_ kind: LiveActivityContent.Kind) -> Text {
        switch kind {
        case .interval:
            Text("Interval Shooting", comment: "Title on nope.'s Live Activity: a series of photos taken at a fixed interval.")
        case .astro:
            Text("Astro", comment: "Title on the app's Live Activity: the night sky helper, which takes a series of single frames.")
        case .burst:
            Text("Burst", comment: "Title on nope.'s Live Activity: a rapid run of single photos.")
        case .timer:
            Text("Self-Timer", comment: "Title on nope.'s Live Activity: the countdown before a photo.")
        case .focusBracket:
            Text("Focus Bracket", comment: "Title on nope.'s Live Activity: a series of single photos, each at the next focus position.")
        }
    }

    /// The main line: what is happening, with the counts.
    ///
    /// - Parameter content: What the activity shows.
    /// - Returns: The line.
    static func status(_ content: LiveActivityContent) -> Text {
        let countdown = countdown(to: content.countdownEnd)
        return switch content.statusLine {
        case .photoIn:
            Text("Photo in \(countdown)", comment: "Live Activity: the self-timer's countdown. The placeholder is the time left, such as 0:07, counted down by the system.")
        case .astroStartsIn:
            Text("First frame in \(countdown)", comment: "Live Activity: the countdown before the night sky helper's first frame. The placeholder is the time left, such as 0:07, counted down by the system.")
        case .burstIn:
            Text("Burst in \(countdown)", comment: "Live Activity: the countdown before a burst started from the Apple Watch with a delay. The burst starts when it ends and takes photos until it is stopped. The placeholder is the time left, such as 0:07, counted down by the system.")
        case .takingPhoto:
            Text("Taking the photo…", comment: "Live Activity: the self-timer's photo is being taken.")
        case .photosTaken(let taken, let total):
            Text("\(taken) of \(total) photos taken", comment: "Live Activity: interval shooting progress. Both numbers are counts of photos; the second is at least 2.")
        case .photosTakenTimeLeft(let taken):
            Text("\(taken) photos taken · \(timeLeft(content)) left", comment: "Live Activity: interval shooting that stops after a time. The number is a count of photos; the placeholder is the time left, such as 1:12:00, counted down by the system.")
        case .pausedTimeLeft(let taken):
            Text("Paused: \(taken) photos taken · \(timeLeft(content)) left. Open nope. to continue.", comment: "Live Activity after the person left nope. during interval shooting that stops after a time: the series continues when nope. is opened again, and its time keeps running meanwhile. The number is a count of photos; the placeholder is the time left, such as 1:12:00, counted down by the system. \"the app\" is Photivra Nope Camera.")
        case .seriesDoneAfterTime(let taken):
            Text("Done: \(taken) photos taken", comment: "Live Activity: interval shooting that stops after a time reached its time. The number is a count of photos.")
        case .seriesStoppedBeforeTime(let taken):
            Text("Stopped: \(taken) photos taken", comment: "Live Activity: interval shooting that stops after a time was stopped before its time was up. The number is a count of photos.")
        case .photosTakenMissed(let taken, let total, let missed):
            Text("\(taken) of \(total) photos taken, \(missed) missed", tableName: "Honesty", comment: "Live Activity: interval shooting progress when photos were missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The first two numbers are the photos taken of the series' photos; the third is the photos missed. The same text as the camera's interval card. Must not claim more than the English.")
        case .photosTakenMissedTimeLeft(let taken, let missed):
            Text("\(taken) photos taken, \(missed) missed · \(timeLeft(content)) left", tableName: "Honesty", comment: "Live Activity: interval shooting that stops after a time, when photos were missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The numbers are the photos taken and the photos missed; the placeholder is the time left, such as 1:12:00, counted down by the system. The same text as the camera's interval card. Must not claim more than the English.")
        case .pausedMissed(let taken, let total, let missed):
            Text("Paused: \(taken) of \(total) photos taken, \(missed) missed. Open nope. to continue.", tableName: "Honesty", comment: "Live Activity after the person left nope. during interval shooting, when photos were missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The series continues when nope. is opened again. The first two numbers are the photos taken of the series' photos; the third is the photos missed. \"the app\" is Photivra Nope Camera. Must not claim more than the English.")
        case .pausedMissedTimeLeft(let taken, let missed):
            Text("Paused: \(taken) photos taken, \(missed) missed · \(timeLeft(content)) left. Open nope. to continue.", tableName: "Honesty", comment: "Live Activity after the person left nope. during interval shooting that stops after a time, when photos were missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The series continues when nope. is opened again, and its time keeps running meanwhile. The numbers are the photos taken and the photos missed; the placeholder is the time left, such as 1:12:00, counted down by the system. \"the app\" is Photivra Nope Camera. Must not claim more than the English.")
        case .seriesFinishedMissed(let saved, let missed):
            Text("Interval series finished. Photos saved: \(saved). Missed: \(missed).", tableName: "Honesty", comment: "Live Activity when interval shooting ended with photos missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The first number is the photos saved, the second the photos missed. The same text as the camera's interval card. Must not claim more than the English.")
        case .seriesStoppedBatteryLow(let saved):
            Text("Interval series stopped: the battery is low. Photos saved: \(saved)", tableName: "Honesty", comment: "Live Activity when interval shooting stopped before a photo because the battery is nearly empty and not charging (Stop When Battery Is Low). The number is how many photos were saved. The same text as the camera's interval card. Must not claim more than the English.")
        case .seriesStoppedStorageFull(let saved):
            Text("Interval series stopped: storage is full. Photos saved: \(saved)", tableName: "Honesty", comment: "Live Activity when interval shooting stopped before a photo that might not fit in the free storage (Check Storage Before Each Photo). The number is how many photos were saved. The same text as the camera's interval card. Must not claim more than the English.")
        case .frame(let number, let total):
            Text("Frame \(number) of \(total)", comment: "Live Activity: which frame of the night sky helper's series is being taken, of how many.")
        case .burstPhotosTaken(let taken):
            Text("Photos taken: \(taken)", comment: "Live Activity: how many photos a running burst has taken.")
        case .paused(let taken, let total):
            Text("Paused: \(taken) of \(total) photos taken. Open nope. to continue.", comment: "Live Activity after the person left nope. during interval shooting: the series continues when nope. is opened again. Both numbers are counts of photos. \"the app\" is Photivra Nope Camera.")
        case .framesPaused(let taken, let total):
            Text("Paused: \(taken) of \(total) frames. Open nope. to continue.", comment: "Live Activity after the person left nope. during the night sky helper's frames, or the camera paused them: the run continues when nope. is open again, after its start delay. Both numbers are counts of frames. \"the app\" is Photivra Nope Camera.")
        case .saving(let saved, let taken):
            Text("Saving: \(saved) of \(taken) photos saved", comment: "Live Activity after the person left nope. during a burst or the night sky helper: the photos already taken are being saved. Both numbers are counts of photos.")
        case .savingPhoto:
            Text("Saving the photo…", comment: "Live Activity: the self-timer's photo is being saved.")
        case .savingPaused:
            Text("Saving paused. Open nope. to finish.", comment: "Live Activity: iOS gave nope. no more time in the background before every photo was saved; opening nope. lets it finish. \"the app\" is Photivra Nope Camera.")
        case .seriesDone(let taken, let total):
            Text("Done: \(taken) of \(total) photos taken", comment: "Live Activity: interval shooting finished. Both numbers are counts of photos.")
        case .seriesStopped(let taken, let total):
            Text("Stopped: \(taken) of \(total) photos taken", comment: "Live Activity: interval shooting was stopped early. Both numbers are counts of photos.")
        case .photosSaved(let saved):
            Text("Photos saved: \(saved)", comment: "Live Activity: a burst, the night sky helper or the self-timer finished. The number is how many photos were saved.")
        case .bracketStopped(let saved, let total):
            Text("Bracket stopped: \(saved) of \(total) photos saved", comment: "Live Activity: a focus bracket was stopped before its last frame, as the camera's card says it. Both numbers are counts of photos; the second is how many the bracket was to take.")
        case .stoppedPhotosSaved(let saved):
            Text("Stopped. Photos saved: \(saved)", comment: "Live Activity: a burst or the night sky helper stopped early, for example because the camera stopped. The number is how many photos were saved.")
        case .noPhotoTaken:
            Text("Stopped. No photo taken.", comment: "Live Activity: the self-timer or the night sky helper's countdown was cancelled before any photo was taken.")
        case .failed:
            Text("A photo wasn't saved. Open nope. for details.", comment: "Live Activity: a photo couldn't be taken or saved; nope. says why. \"the app\" is Photivra Nope Camera.")
        }
    }

    /// The out-of-date label (issue #150; string 151, its first part).
    static var staleLabel: Text {
        Text("May be out of date", tableName: "Honesty", comment: "Live Activity, when its content is out of date because nope. may no longer be running: the label beside the warning triangle, above the last count it knew. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: it says only that the activity may be out of date.")
    }

    /// The last sentence of the out-of-date activity (issue #150; string 151, its last part,
    /// approved by the owner on 2026-11-29: docs/plans/1.1.0.md, decision 67).
    static var staleClosing: Text {
        Text("Open nope. to check. Photos already saved are in Photos.", tableName: "Honesty", comment: "Live Activity, the last sentence when its content is out of date: opening nope. shows what happened, and the photos saved before are already in the Photos app. \"the app\" is Photivra Nope Camera. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: it doesn't say any photo was saved.")
    }

    /// The VoiceOver name of the warning triangle.
    static var warningSymbol: Text {
        Text("Warning", comment: "VoiceOver name of the warning triangle on nope.'s Live Activity when its content may be out of date.")
    }

    /// The last count the out-of-date activity knew (issue #150; strings 195 to 199).
    ///
    /// - Parameter line: The count to show.
    /// - Returns: The line.
    static func staleCount(_ line: LiveActivityStaleCountLine) -> Text {
        switch line {
        case .photosTakenOf(let taken, let total):
            Text("\(taken) of \(total) photos taken when last updated", tableName: "Honesty", comment: "Live Activity, out of date: the last count of interval shooting with a set number of photos. Both numbers are counts of photos. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: it is the count when the activity was last updated.")
        case .photosTaken(let taken):
            Text("\(taken) photos taken when last updated", tableName: "Honesty", comment: "Live Activity, out of date: the last count of interval shooting that stops after a time, or of a burst. The number is a count of photos. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: it is the count when the activity was last updated.")
        case .framesTaken(let taken, let total):
            Text("\(taken) of \(total) frames taken when last updated", tableName: "Honesty", comment: "Live Activity, out of date: the last count of the night sky helper's frames or a focus bracket. Both numbers are counts of frames. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: it is the count when the activity was last updated.")
        case .photosSaved(let saved, let taken):
            Text("\(saved) of \(taken) photos saved when last updated", tableName: "Honesty", comment: "Live Activity, out of date: the last count while photos were being saved. The first number is the photos saved, the second the photos taken. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English: it is the count when the activity was last updated.")
        case .noPhotoSaved:
            Text("No photo saved when last updated", tableName: "Honesty", comment: "Live Activity, out of date: a self-timer, or the countdown before the night sky helper or a focus bracket, had saved no photo when the activity was last updated. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Must not claim more than the English.")
        }
    }

    /// The time left of an interval series that stops after a time, counted down by the system.
    ///
    /// - Parameter content: What the activity shows.
    /// - Returns: The time left, such as 1:12:00.
    static func timeLeft(_ content: LiveActivityContent) -> Text {
        countdown(to: content.seriesTime?.upperBound)
    }

    /// The system's countdown, drawn without updates.
    ///
    /// - Parameter end: When the countdown ends, or `nil`.
    /// - Returns: The time left, such as 0:07.
    static func countdown(to end: Date?) -> Text {
        let end = end ?? .now
        return Text(timerInterval: min(Date.now, end)...end, countsDown: true)
    }

    /// The line about signatures. Honesty wording, in the Honesty table: it never implies a
    /// photo is signed when it isn't.
    ///
    /// - Parameter line: The line to show.
    /// - Returns: The line.
    static func signing(_ line: LiveActivitySigningLine) -> Text {
        switch line {
        case .signed:
            Text("Signed.", tableName: "Honesty", comment: "Live Activity, after photos were saved: every saved photo has a Content Credentials signature. Honesty wording: says only that they are signed.")
        case .notSigned:
            Text("Not signed. Open nope. for details.", tableName: "Honesty", comment: "Live Activity, after one photo was saved without a Content Credentials signature; nope. says why. Honesty wording: never imply the photo is signed. \"the app\" is Photivra Nope Camera.")
        case .signingOff:
            Text("Not signed: signing is off in Settings.", tableName: "Honesty", comment: "Live Activity, after photos were saved without a Content Credentials signature because the person turned signing off in the app's settings. Honesty wording: never imply a photo is signed.")
        case .notAllSigned:
            Text("Not every photo is signed. Open nope. for details.", tableName: "Honesty", comment: "Live Activity, after photos were saved and at least one has no Content Credentials signature; nope. says why. Honesty wording: never imply they are all signed. \"the app\" is Photivra Nope Camera.")
        }
    }
}

/// The Stop button, shown while an interval series, astro run or focus bracket runs or is
/// paused, and during a focus bracket's start delay: a capsule, filled with the tile gray, or
/// black with the red outline in night mode (docs/design/system.html). The visible word is
/// always "Stop"; for a focus bracket VoiceOver names it "Stop Bracket", as the camera's card
/// does (docs/design/device-feedback-1.0.md, section 6).
struct SeriesStopButton: View {
    /// Whether the activity is in night mode.
    var isNightMode = false

    /// What runs, for the VoiceOver name.
    var kind: LiveActivityContent.Kind = .interval

    /// The button, which runs ``StopSeriesIntent`` in the app.
    var body: some View {
        Button(intent: StopSeriesIntent()) {
            Label {
                Text("Stop", comment: "Button on nope.'s Live Activity that stops interval shooting or the night sky helper's frames. Every photo already taken is saved.")
            } icon: {
                Image(systemName: "stop")
            }
        }
        .buttonStyle(SeriesStopButtonStyle(isNightMode: isNightMode))
        // Its own width: beside the status lines, which take the row's priority, the capsule was
        // squeezed to its symbol and the word was cut.
        .fixedSize()
        .accessibilityLabel(accessibilityName)
        .accessibilityHint(
            Text("Every photo already taken is saved.", comment: "VoiceOver hint of the Stop button on nope.'s Live Activity."))
    }

    /// "Stop Bracket" for a focus bracket, as on the camera's card; otherwise "Stop".
    private var accessibilityName: Text {
        kind == .focusBracket
            ? Text("Stop Bracket", comment: "VoiceOver name of the Stop button on nope.'s Live Activity while a focus bracket runs: stops after the current frame; every photo taken is kept. The same name as the button on the camera's focus bracket card.")
            : Text("Stop", comment: "Button on nope.'s Live Activity that stops interval shooting or the night sky helper's frames. Every photo already taken is saved.")
    }
}

/// The capsule of the Live Activity's Stop button, with the tokens of the app's capsule buttons:
/// at least 44 points high, 16 points of padding, the status font.
///
/// At accessibility text sizes the capsule shows the stop symbol only, at least 44 points wide,
/// and the Large Content Viewer shows "Stop": with the word, the capsule took so much of the
/// row's width that the status lines wrapped into a row 842 points tall instead of 722
/// (`SystemSurfacesUITests`; BUILD-SPEC.md 3.13, "no taller than today"). VoiceOver still reads
/// "Stop".
struct SeriesStopButtonStyle: ButtonStyle {
    /// Whether the activity is in night mode.
    let isNightMode: Bool

    /// The text size, to drop the word at accessibility sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The label in its capsule, dimmed while pressed.
    ///
    /// - Parameter configuration: The button's label and pressed state.
    /// - Returns: The styled button.
    func makeBody(configuration: Configuration) -> some View {
        let isSymbolOnly = dynamicTypeSize.isAccessibilitySize
        return Group {
            if isSymbolOnly {
                configuration.label.labelStyle(.iconOnly)
            } else {
                configuration.label
            }
        }
            .font(NopeFont.status)
            .padding(.horizontal, isSymbolOnly ? NopeSpace.xs : NopeSpace.m)
            .frame(minWidth: NopeSize.minTarget, minHeight: NopeSize.capsuleLarge)
            .background {
                Capsule().fill(
                    isNightMode ? Color.black : NopeMaterial.tileGray.opacity(NopeMaterial.tileFillOpacity))
            }
            .overlay {
                if isNightMode {
                    Capsule().strokeBorder(SeriesActivityStyle.nightOutline, lineWidth: NopeSize.outline)
                }
            }
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? NopeMotion.pressedOpacity : 1)
            .accessibilityShowsLargeContentViewer { configuration.label.labelStyle(.titleAndIcon) }
    }
}

/// The status lines and progress, shared by the Lock Screen and the expanded Dynamic Island.
struct SeriesActivityDetails: View {
    /// What the activity shows.
    let content: LiveActivityContent

    /// The lines.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            // Lines wrap instead of being cut off at large text sizes or beside Stop.
            SeriesActivityText.status(content)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            if let line = content.signingLine {
                SeriesActivityText.signing(line)
                    .font(.footnote)
                    .foregroundStyle(SeriesActivityStyle.secondary(content))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let progress = content.progress {
                ProgressView(value: progress)
                    .tint(SeriesActivityStyle.foreground(content))
                    .accessibilityHidden(true)
            } else if content.showsTimeLeft, let time = content.seriesTime {
                // Filled by the system as time passes, so the content isn't updated for it.
                ProgressView(timerInterval: time, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(SeriesActivityStyle.foreground(content))
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The out-of-date lines (issue #150; docs/design/release-1.1.md, 21.2), in place of the status
/// lines, the signing line and the progress: the warning triangle with "May be out of date", the
/// last count the activity knew, and where to look. No countdown and no progress bar: the app
/// may no longer be running, so nothing here moves. Read by VoiceOver as one element, in order.
struct SeriesActivityStaleDetails: View {
    /// What the activity showed last.
    let content: LiveActivityContent

    /// The lines.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
                SeriesActivityStaleSymbol()
                SeriesActivityText.staleLabel
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(SeriesActivityStyle.warning(content))
            .font(.subheadline)
            if let line = content.staleCountLine {
                SeriesActivityText.staleCount(line)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SeriesActivityText.staleClosing
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The warning triangle of the out-of-date activity, named "Warning" for VoiceOver. The symbol
/// is the same in right-to-left layouts.
struct SeriesActivityStaleSymbol: View {
    /// The symbol.
    var body: some View {
        Image(systemName: "exclamationmark.triangle")
            .accessibilityLabel(SeriesActivityText.warningSymbol)
    }
}

/// The Lock Screen and banner layout.
struct SeriesActivityLockScreenView: View {
    /// What the activity shows.
    let content: LiveActivityContent

    /// Whether the system says the content is out of date (ActivityKit, `isStale`, issue #150):
    /// the out-of-date lines replace the status, the progress and Stop.
    var isStale = false

    /// The layout: symbol, title and lines, and Stop when it applies.
    var body: some View {
        HStack(alignment: .center, spacing: NopeSpace.s) {
            SeriesActivityIcon(kind: content.kind)
                .font(.title2)
                // Its label is the title, which the combined out-of-date element reads once.
                .accessibilityHidden(isStale)
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                SeriesActivityText.title(content.kind)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if isStale {
                    SeriesActivityStaleDetails(content: content)
                } else {
                    SeriesActivityDetails(content: content)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
            // No Stop out of date: Stop runs in the app, which may no longer be running.
            if content.canStop, !isStale {
                SeriesStopButton(isNightMode: content.isNightMode, kind: content.kind)
            }
        }
        // Out of date, the whole layout is one VoiceOver element: the title, "Warning", "May be
        // out of date", the last count and the last sentence.
        .combinedForVoiceOver(isStale)
        .padding(NopeSpace.m)
        .foregroundStyle(SeriesActivityStyle.foreground(content))
        .overlay {
            // Night mode: the red outline of the design, on the activity's own corner shape.
            if content.isNightMode {
                ContainerRelativeShape()
                    .strokeBorder(SeriesActivityStyle.nightOutline, lineWidth: NopeSize.outline)
                    .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// Makes the view one VoiceOver element that reads its children in order, when `isOn`;
    /// otherwise leaves it as it is.
    ///
    /// - Parameter isOn: Whether to combine.
    /// - Returns: The view.
    @ViewBuilder
    func combinedForVoiceOver(_ isOn: Bool) -> some View {
        if isOn {
            accessibilityElement(children: .combine)
        } else {
            self
        }
    }
}

/// The short count beside the Dynamic Island: the countdown, or the number of photos.
struct SeriesActivityCompactCount: View {
    /// What the activity shows.
    let content: LiveActivityContent

    /// Whether the system says the content is out of date (issue #150): the warning triangle
    /// replaces the countdown or the count, and VoiceOver reads the out-of-date lines.
    var isStale = false

    /// Whether VoiceOver reads the out-of-date triangle: `true` in the compact layout, where it
    /// stands for the activity; `false` in the expanded one, whose out-of-date lines are beside it
    /// and already read.
    var readsWhenStale = true

    /// The count, labeled with the full status line for VoiceOver.
    var body: some View {
        if isStale, readsWhenStale {
            SeriesActivityStaleSymbol()
                .accessibilityRepresentation {
                    SeriesActivityStaleDetails(content: content)
                }
        } else if isStale {
            SeriesActivityStaleSymbol()
                .accessibilityHidden(true)
        } else {
            current
        }
    }

    /// The count while the content is current.
    private var current: some View {
        Group {
            if let end = content.countdownEnd {
                SeriesActivityText.countdown(to: end)
                    .monospacedDigit()
                    .frame(maxWidth: NopeSize.minTarget)
            } else if let count = content.compactCount {
                Text(count, format: .number)
                    .monospacedDigit()
            } else {
                Image(systemName: "exclamationmark.triangle")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SeriesActivityText.status(content))
    }
}
#endif
