import NopeCore
import SwiftUI

/// The shutter: a large round button, drawn because no system control exists for it.
///
/// It is 76 points across (``NopeSize/shutter``), larger than the 44-point minimum (AGENTS.md,
/// "Touch targets"), and supports VoiceOver, Voice Control ("Take Photo") and the Large Content
/// Viewer. A haptic confirms each press. The volume buttons and Camera Control are wired by the
/// app target, and the Space bar by ``CameraCommands``. On iPad it shows a round pointer
/// highlight. It stays in the middle of the shutter row in portrait and of the controls column
/// in landscape, in reach of the thumb in both orientations.
///
/// The disc says what a press does (docs/design/BUILD-SPEC.md, 3.5): with the self-timer chosen
/// and idle it shows the delay ("3" or "10") in black; while a series or countdown runs, the disc
/// gives way to a stop square, because a press stops it. Its name stays "Take Photo"; the
/// VoiceOver value says the mode (`shutterDriveValue(_:)`). In Video it is the record button, with
/// a name of its own (``name(for:)``).
///
/// In burst mode it also reports when it goes down and comes up (`onPhase`), so holding it
/// takes a burst (docs/design/BURST.md, 3.1). The disc shrinks while it is held, without
/// animation. The action still runs for assistive activation and for a touch whose press went
/// unreported, but not for a touch that already reported its press, so a tap takes one photo,
/// not two.
struct ShutterButton: View {
    /// What the disc shows.
    enum Face: Equatable {
        /// The plain white disc.
        case photo

        /// The self-timer's delay on the disc, in seconds.
        case timer(seconds: Int)

        /// A stop square: a series or countdown runs, and a press stops it.
        case stop

        /// A red disc: in Video, a press starts a recording (docs/design/release-1.3.md,
        /// section 2). In Night Mode it says "REC", since everything is red there. For a
        /// time-lapse it carries a small clock (decision V22), also in Night Mode.
        case record(isTimeLapse: Bool)

        /// A red rounded square: a recording runs, and a press stops it.
        case stopRecording

        /// A spinner in the ring: a recording was stopped and is still being finished and saved, and
        /// a press does nothing. That can take longer than the recording did: 78 seconds for a 7
        /// second video on a slow drive (docs/TESTING.md, "Every ProRes codec on a device").
        ///
        /// Nothing else on the camera shows the save (the maintainer's decision of 2026-12-30), so the
        /// button's name says in words whether the video is being signed.
        case savingRecording(isSigning: Bool)

        /// What the record button shows.
        ///
        /// - Parameters:
        ///   - state: The recording.
        ///   - saveStep: What a save is doing (`VideoModel.saveStep`).
        ///   - waitsToStart: Whether a pressed recording waits for the camera (`VideoModel.waitsToStart`).
        ///   - isTimeLapse: Whether a press records a time-lapse.
        /// - Returns: The stop square from the press that starts a recording, the spinner while it waits
        ///   for the camera and from the press that stops it until the video is saved, otherwise the red disc.
        static func recording(
            _ state: RecordingState, saveStep: RecordingSaveStep = .saving, waitsToStart: Bool = false, isTimeLapse: Bool
        ) -> Face {
            switch state {
            case .idle where waitsToStart, .saved where waitsToStart, .failed where waitsToStart: .waitingToRecord(isTimeLapse: isTimeLapse)
            case .starting, .recording, .paused: .stopRecording
            case .stopping: .savingRecording(isSigning: false)
            case .saving: .savingRecording(isSigning: saveStep != .saving)
            case .idle, .saved, .failed: .record(isTimeLapse: isTimeLapse)
            }
        }

        /// The same spinner: record was pressed while the camera was still being set up for a changed
        /// setting (`VideoModel.waitsToStart`). The recording starts by itself, and a press does nothing.
        case waitingToRecord(isTimeLapse: Bool)

        /// Whether the button records: its haptic is then the recording's own
        /// (``RecordingFeedback``), not the press's.
        var records: Bool {
            switch self {
            case .record, .stopRecording, .savingRecording, .waitingToRecord: true
            case .photo, .timer, .stop: false
            }
        }
    }

    /// Whether a photo can be taken now.
    let isEnabled: Bool

    /// What the disc shows.
    let face: Face

    /// Called when the shutter is pressed.
    let action: () -> Void

    /// Whether the shutter reports its touches (``onPhase``): in burst mode.
    let reportsPhases: Bool

    /// Called with `ShutterPhase.pressed` when a touch goes down on the shutter, and
    /// `ShutterPhase.released` when it comes up or slides off, with the touch's number,
    /// which the release repeats (issue #100). Called with `ShutterPhase.cancelled`
    /// when the shutter goes away, or stops reporting, while a reported touch is down
    /// (issue #101). Only while ``reportsPhases`` is `true`, apart from that last end.
    let onPhase: (ShutterPhase, Int) -> Void

    /// Counts presses, to trigger the haptic.
    @State private var presses = 0

    /// Whether the current touch reported its press, so its action is skipped.
    @State private var pressWasReported = false

    /// The reported touch that is down, if any.
    @State private var touches = ShutterTouches()

    /// The touches that reported a press since launch, so each press has a number no earlier
    /// shutter used, also after the view is rebuilt (`CameraModel.shutter(_:from:press:)`).
    @MainActor private static var pressCount = 0

    /// The shutter's diameter, in points.
    static var diameter: CGFloat { NopeSize.shutter }

    /// The side of the stop square: half the disc, so the ring still reads as the shutter.
    static var stopSide: CGFloat { NopeSize.shutterDisc / 2 }

    /// Creates the shutter.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether a photo can be taken now.
    ///   - face: What the disc shows; the plain disc by default.
    ///   - reportsPhases: Whether it reports its touches, in burst mode.
    ///   - onPhase: Receives each reported touch's phases with its number.
    ///   - action: Called when the shutter is pressed.
    init(
        isEnabled: Bool, face: Face = .photo, reportsPhases: Bool = false,
        onPhase: @escaping (ShutterPhase, Int) -> Void = { _, _ in }, action: @escaping () -> Void
    ) {
        self.isEnabled = isEnabled
        self.face = face
        self.reportsPhases = reportsPhases
        self.onPhase = onPhase
        self.action = action
    }

    /// The button.
    var body: some View {
        Button {
            // The touch already reported its press, which took the photo or the burst.
            guard !pressWasReported else { return }
            if !face.records { presses += 1 }
            action()
        } label: {
            // The style draws the ring and disc, since only it knows whether the shutter is held.
            Color.clear
                .frame(width: Self.diameter, height: Self.diameter)
                .contentShape(Circle())
        }
        .buttonStyle(ShutterStyle(face: face, isEnabled: isEnabled, showsHeld: reportsPhases, onPressChange: pressChanged))
        // A round highlight under the iPad pointer, matching the drawn shape.
        .contentShape(.hoverEffect, Circle())
        .hoverEffect(.highlight)
        // Enabled while its reported touch is down, so a burst that ends by itself under the
        // finger doesn't end the press and turn the lift into a tap (issue 29b of the 1.1 device
        // findings). The drawing still takes `isEnabled`.
        .disabled(Self.isDisabled(isEnabled: isEnabled, touchIsDown: touches.reported != nil))
        .sensoryFeedback(NopeHaptic.shutter, trigger: presses)
        // The camera left burst-shutter mode with the finger down: the burst ends now, since
        // the release would no longer be reported (issue #101). The touch then acts as a tap if
        // it comes up on the shutter, as any touch outside burst mode does.
        .onChange(of: reportsPhases) { _, reports in
            guard !reports else { return }
            pressWasReported = false
            endTouch(.cancelled)
        }
        // The shutter goes away with the finger down (a fold or unfold, a layout that rebuilds
        // it): its touch ends with it (issue #101).
        .onDisappear { endTouch(.cancelled) }
        .accessibilityLabel(Self.name(for: face))
        .accessibilityShowsLargeContentViewer {
            Label {
                Self.name(for: face)
            } icon: {
                Image(systemName: face.records ? "record.circle" : "camera.circle")
            }
        }
    }

    /// The button's name for VoiceOver, Voice Control and the Large Content Viewer.
    ///
    /// - Parameter face: What the disc shows.
    /// - Returns: "Take Photo", or in Video "Record", "Record time-lapse", "Stop Recording",
    ///   "Saving video…" or "Signing video…"; its name doesn't change while a recording waits to start.
    static func name(for face: Face) -> Text {
        switch face {
        case .photo, .timer, .stop:
            Text("Take Photo", bundle: .module, comment: "VoiceOver and Voice Control name of the shutter button.")
        case .record(let isTimeLapse), .waitingToRecord(let isTimeLapse):
            Text(verbatim: VideoText.recordButtonName(.idle, isTimeLapse: isTimeLapse))
        case .stopRecording:
            Text(verbatim: VideoText.recordButtonName(.starting))
        case .savingRecording(let isSigning):
            Text(verbatim: isSigning ? VideoText.signing : VideoText.saving)
        }
    }

    /// Whether the button is disabled: only while a photo can't be taken and no reported touch
    /// is down. Disabling it under the finger would make SwiftUI end the press, and lifting the
    /// finger would then run the tap action, an extra photo (issue 29b of the 1.1 device
    /// findings, reproduced on an iPad Air 5).
    ///
    /// - Parameters:
    ///   - isEnabled: Whether a photo can be taken now.
    ///   - touchIsDown: Whether a reported touch of the shutter is down (``ShutterTouches``).
    /// - Returns: The value for `disabled(_:)`.
    static func isDisabled(isEnabled: Bool, touchIsDown: Bool) -> Bool {
        !isEnabled && !touchIsDown
    }

    /// Passes a press or release on, in burst mode, and plays the shutter haptic on the press.
    ///
    /// - Parameter isPressed: Whether the touch is down.
    private func pressChanged(_ isPressed: Bool) {
        guard isPressed else {
            // The action of the same touch may run just after this, in the same turn of the run
            // loop; it must still see the press as reported.
            if touches.reported != nil { DispatchQueue.main.async { pressWasReported = false } }
            endTouch(.released)
            return
        }
        guard reportsPhases else { return }
        Self.pressCount += 1
        pressWasReported = true
        presses += 1
        let (phase, number) = touches.press(number: Self.pressCount)
        onPhase(phase, number)
    }

    /// Reports the end of the reported touch that is down, once; nothing when none is.
    ///
    /// - Parameter phase: How it ended.
    private func endTouch(_ phase: ShutterPhase) {
        guard let (phase, number) = touches.end(phase) else { return }
        onPhase(phase, number)
    }
}

/// The reported touch of the shutter that is down, so its end is reported exactly once: when it
/// comes up, or when the shutter goes away or stops reporting first (issues #100, #101).
struct ShutterTouches: Equatable {
    /// The number of the reported touch that is down, or `nil`.
    private(set) var reported: Int?

    /// Creates the record with no touch down.
    init() {}

    /// A touch went down and is reported.
    ///
    /// - Parameter number: Its number.
    /// - Returns: The press to report.
    mutating func press(number: Int) -> (ShutterPhase, Int) {
        reported = number
        return (.pressed, number)
    }

    /// The reported touch ended.
    ///
    /// - Parameter phase: How: `ShutterPhase.released` or
    ///   `ShutterPhase.cancelled`.
    /// - Returns: The end to report with the touch's number, or `nil` when no reported touch is
    ///   down.
    mutating func end(_ phase: ShutterPhase) -> (ShutterPhase, Int)? {
        guard let number = reported else { return nil }
        reported = nil
        return (phase, number)
    }
}

/// Draws the shutter's ring and disc, and reports whether it is held (docs/design/BURST.md, 5.3).
struct ShutterStyle: ButtonStyle {
    /// What the disc shows.
    let face: ShutterButton.Face

    /// Whether a photo can be taken now.
    let isEnabled: Bool

    /// Whether the disc shrinks while held: in burst mode.
    let showsHeld: Bool

    /// Called when the press state changes.
    let onPressChange: (Bool) -> Void

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the person chose the theme's color for recording.
    @Environment(\.choosesThemeColorForRecording) private var choosesThemeColor

    /// Whether the record button has the theme's color now.
    private var recordsInThemeColor: Bool { NopeColor.recordsInThemeColor(choosesThemeColor) }

    /// The skin of this part of the screen.
    @ControlSkin private var bodySkin

    /// The skin the shutter is drawn with: none while a photo can't be taken, which the flat disabled
    /// color shows.
    private var skin: NopeSkinPalette? { isEnabled ? bodySkin : nil }

    /// The color of a word or symbol on the disc.
    ///
    /// - Parameter isOnMetal: Whether the disc is a skin's metal.
    private func ink(isOnMetal: Bool) -> Color {
        if isOnMetal, let skin { return NopeColor.swatch(skin.engraving) }
        return isNightMode ? NopeColor.nightInkDark : NopeColor.selectedLabel
    }

    /// The pixels in a point.
    @Environment(\.displayScale) private var displayScale

    /// How far the spinner is moved right and down to be in the middle of the ring, in points: iOS draws
    /// it 0.7 to 1 point up and left of the middle of its own frame (iOS 27.2 Simulator, 2026-12-30:
    /// 0.67 at three pixels a point, 0.75 at two on an iPhone and 1 on an iPad). Whole pixels, so that it
    /// stays sharp: two of either size.
    private var spinnerShift: CGFloat { (0.75 * displayScale).rounded() / displayScale }

    /// The dark hairline outside the ring, so the shutter's edge shows over a white scene
    /// (issue #68, "Contrast").
    static var hairlineOpacity: Double { 0.6 }

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - face: What the disc shows.
    ///   - isEnabled: Whether a photo can be taken now.
    ///   - showsHeld: Whether the disc shrinks while held.
    ///   - onPressChange: Called when the press state changes.
    init(face: ShutterButton.Face, isEnabled: Bool, showsHeld: Bool, onPressChange: @escaping (Bool) -> Void) {
        self.face = face
        self.isEnabled = isEnabled
        self.showsHeld = showsHeld
        self.onPressChange = onPressChange
    }

    /// The ring and disc over the button's label.
    ///
    /// - Parameter configuration: The label and press state.
    func makeBody(configuration: Configuration) -> some View {
        let color = Self.ringColor(
            isEnabled: isEnabled, isNightMode: isNightMode, increaseContrast: contrast == .increased)
        configuration.label
            .overlay {
                ZStack {
                    if let skin {
                        SkinShutterRing(palette: skin)
                    } else {
                        Circle().strokeBorder(color, lineWidth: NopeSize.shutterRing)
                        Circle().strokeBorder(NopeColor.hairline.opacity(Self.hairlineOpacity), lineWidth: NopeSize.outline)
                    }
                    disc(isHeld: showsHeld && configuration.isPressed, color: isEnabled ? NopeColor.selectedFill : color)
                }
            }
            // The button's own circle, for touches and for assistive technologies: a skin's ring is drawn
            // 4 points past it, and without this the element was that much larger on every side (iPad
            // Air 11-inch Simulator, iOS 27.2; `testCameraColumnGivesTheShutterRoom`).
            .contentShape([.interaction, .accessibility], Circle())
            .onChange(of: configuration.isPressed) { _, isPressed in onPressChange(isPressed) }
    }

    /// The color of the ring: the text color, or while a photo can't be taken the disabled
    /// color, which is also the disc's (issue #142; release-1.1.md, 18.1). Nothing else of the
    /// shutter changes, and it is never drawn at an opacity.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether a photo can be taken now.
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The ring's color.
    static func ringColor(isEnabled: Bool, isNightMode: Bool, increaseContrast: Bool) -> Color {
        isEnabled ? NopeColor.label : NopeColor.disabledLabel(isNightMode: isNightMode, increaseContrast: increaseContrast)
    }

    /// The shutter's own disc: the skin's metal brushed in circles, or the color.
    ///
    /// - Parameter color: The flat disc's color.
    @ViewBuilder private func plainDisc(color: Color) -> some View {
        if let skin { SkinShutterDisc(palette: skin) } else { Circle().fill(color) }
    }

    /// A shape inside the ring: a face of the skin's metal, or the color.
    ///
    /// - Parameters:
    ///   - shape: The shape.
    ///   - color: The flat color.
    ///   - isMetal: Whether a skin draws it in metal.
    @ViewBuilder private func mark<S: InsettableShape>(_ shape: S, color: Color, isMetal: Bool) -> some View {
        if isMetal, let skin { SkinFace(palette: skin, shape: shape, isSelected: true) } else { shape.fill(color) }
    }

    /// The disc inside the ring, for the face.
    ///
    /// - Parameters:
    ///   - isHeld: Whether the shutter is held in burst mode: the disc is smaller.
    ///   - color: The disc's color: the selected fill, or the disabled color.
    @ViewBuilder private func disc(isHeld: Bool, color: Color) -> some View {
        switch face {
        case .photo:
            let side = isHeld ? NopeSize.shutterDiscHeld : NopeSize.shutterDisc
            plainDisc(color: color)
                .frame(width: side, height: side)
        case .timer(let seconds):
            plainDisc(color: color)
                .frame(width: NopeSize.shutterDisc, height: NopeSize.shutterDisc)
                .overlay {
                    // The number is the delay in the person's numbering system.
                    Text(seconds, format: .number)
                        .font(NopeFont.q.monospacedDigit())
                        .foregroundStyle(skin.map { NopeColor.swatch($0.engraving) } ?? NopeColor.selectedLabel)
                        .minimumScaleFactor(0.5)
                        .accessibilityHidden(true)
                }
        case .stop:
            mark(RoundedRectangle(cornerRadius: NopeRadius.small / 2), color: color, isMetal: true)
                .frame(width: ShutterButton.stopSide, height: ShutterButton.stopSide)
        case .record(let isTimeLapse):
            // Red stays flat; the theme's color is the metal's (issue #449).
            mark(
                Circle(), color: isEnabled ? NopeColor.recording(inThemeColor: recordsInThemeColor) : color,
                isMetal: recordsInThemeColor)
                .frame(width: NopeSize.shutterDisc, height: NopeSize.shutterDisc)
                .overlay {
                    if isTimeLapse {
                        Image(systemName: "timelapse")
                            .font(NopeFont.q)
                            .foregroundStyle(ink(isOnMetal: recordsInThemeColor))
                            .accessibilityHidden(true)
                    } else if isNightMode || recordsInThemeColor {
                        // Without red of its own, a word tells the disc from the shutter's.
                        Text(verbatim: VideoText.rec)
                            .font(NopeFont.status)
                            .foregroundStyle(ink(isOnMetal: recordsInThemeColor))
                            .minimumScaleFactor(0.5)
                            .accessibilityHidden(true)
                    }
                }
        case .stopRecording:
            mark(
                RoundedRectangle(cornerRadius: NopeRadius.small / 2),
                color: isEnabled ? NopeColor.recording(inThemeColor: recordsInThemeColor) : color, isMetal: recordsInThemeColor)
                .frame(width: ShutterButton.stopSide, height: ShutterButton.stopSide)
        case .savingRecording, .waitingToRecord:
            // In the text color, not the dimmed one: it is the sign that the app is still at work.
            ProgressView()
                .controlSize(.large)
                .tint(NopeColor.label)
                // The shutter has one size, so the spinner has too: at the largest text it reached the ring.
                .dynamicTypeSize(.large)
                .offset(x: spinnerShift, y: spinnerShift)
                .accessibilityHidden(true)
        }
    }
}
