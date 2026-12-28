import NopeCore
import SwiftUI

/// The words and symbols of Lock Controls (issue #22): the setting, Q's tile and the pill.
enum ControlsLockText {
    /// The SF Symbol of the tile and the pill: a closed lock. The exposure and focus lock's pill has
    /// the same symbol with "AE/AF", "AE-L" or "AF-L" beside it.
    static let systemImage = "lock.fill"

    /// How long a finger holds the pill to unlock, in seconds: twice the system's usual long press
    /// (0.5 s), so that a hand that only rests on the screen for a moment doesn't unlock. A design
    /// choice, not a measured value.
    static let holdSeconds: Double = 1

    /// How long the pill says "Hold to Unlock" after a tap. A design choice. Nothing is lost when it
    /// ends: another tap says it again, and VoiceOver reads the pill as "Unlock Controls".
    static let hintDuration: Duration = .seconds(2)

    /// "Lock Controls": the tile in Q.
    static var tile: Text { Text(SettingsText.lockControls) }

    /// "Controls Locked": the pill, and what VoiceOver announces when the controls lock.
    static let locked = LocalizedStringResource("Controls Locked", bundle: SettingsText.bundle, comment: "Short text of the pill on the camera while touches on the controls do nothing, and VoiceOver's announcement when that begins. Approved by the maintainer, 2026-12-28.")

    /// "Hold to Unlock": what the pill says for a moment after a tap.
    static let hold = LocalizedStringResource("Hold to Unlock", bundle: SettingsText.bundle, comment: "Shown for two seconds in the Controls Locked pill on the camera after a tap: press and hold the pill to unlock the controls. About as long as Controls Locked. Approved by the maintainer, 2026-12-28.")

    /// "Unlock Controls": the pill's name for VoiceOver and Voice Control.
    static let unlock = LocalizedStringResource("Unlock Controls", bundle: SettingsText.bundle, comment: "VoiceOver and Voice Control name of the Controls Locked pill on the camera. Activating it with VoiceOver, Voice Control or Switch Control unlocks at once, without holding. Approved by the maintainer, 2026-12-28.")

    /// "Controls Unlocked": VoiceOver's announcement when the controls unlock.
    static let unlocked = LocalizedStringResource("Controls Unlocked", bundle: SettingsText.bundle, comment: "VoiceOver's announcement when touches on the camera's controls work again. Approved by the maintainer, 2026-12-28.")

    /// What VoiceOver announces when the lock changes.
    ///
    /// - Parameter isLocked: Whether the controls are locked now.
    /// - Returns: "Controls Locked" or "Controls Unlocked".
    static func announcement(isLocked: Bool) -> LocalizedStringResource {
        isLocked ? locked : unlocked
    }
}

extension QuickControls {
    /// Lock Controls: a button tile after Night Mode, only while the setting of the same name is on
    /// (`NopeSettings.offersControlsLock`, off by default). A tap locks the controls and closes Q. In
    /// Photo and Video, before and during a recording. Q can't be opened while the controls are
    /// locked, so the tile only locks.
    ///
    /// - Parameter context: The model and settings.
    static func lockControls(_ context: CameraControlContext) -> QuickControlItem? {
        guard context.settings.offersControlsLock else { return nil }
        var item = QuickControlItem(
            id: "lockControls", title: ControlsLockText.tile, systemImage: ControlsLockText.systemImage,
            kind: .button { context.send(.setControlsLocked(true)) })
        item.showsValueInTile = false
        return item
    }
}

extension StatePills {
    /// The identifier of ``controlsLock(_:)``.
    static let controlsLockID = "controlsLock"

    /// "Controls Locked" while the person locked the controls: the only control besides the shutter
    /// that takes a touch then, so it comes first, stays in clean view and never folds into "+n"
    /// (``StatePillRow``). A touch holds it to unlock (``HoldToUnlockPillStyle``).
    ///
    /// - Parameter context: The model and settings.
    static func controlsLock(_ context: CameraControlContext) -> StatePill? {
        guard context.model.areControlsLocked else { return nil }
        return StatePill(
            id: controlsLockID, systemImage: ControlsLockText.systemImage, text: Text(ControlsLockText.locked),
            label: Text(ControlsLockText.unlock),
            actions: [
                StatePill.Action(id: "unlock", title: Text(ControlsLockText.unlock)) {
                    context.send(.setControlsLocked(false))
                }
            ])
    }
}

/// The Controls Locked pill. A finger holds it for ``ControlsLockText/holdSeconds`` to unlock; a tap
/// says "Hold to Unlock" in its place for ``ControlsLockText/hintDuration``. VoiceOver, Voice Control,
/// Switch Control and Full Keyboard Access activate it as the button "Unlock Controls".
struct ControlsLockPill: View {
    /// The pill.
    let pill: StatePill

    /// Whether the text may take more than one line, where the row has no room for it in one.
    let wraps: Bool

    /// How many taps asked how to unlock; each starts the hint's time again.
    @State private var taps = 0

    /// Whether the pill says "Hold to Unlock" now.
    @State private var showsHint = false

    /// Whether the pill is drawn over the picture.
    @Environment(\.isStatusOnPicture) private var isOnPicture

    /// Creates the pill.
    ///
    /// - Parameters:
    ///   - pill: The pill (``StatePills/controlsLock(_:)``).
    ///   - wraps: Whether the text may take more than one line.
    init(pill: StatePill, wraps: Bool = false) {
        self.pill = pill
        self.wraps = wraps
    }

    /// The pill, usable while everything else is locked.
    var body: some View {
        Button(action: unlock) {
            Label {
                // Both texts keep their room, so the pill doesn't change its width under the finger.
                ZStack {
                    pill.text.opacity(showsHint ? 0 : 1)
                    Text(ControlsLockText.hold).opacity(showsHint ? 1 : 0)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: !wraps, vertical: true)
            } icon: {
                Image(systemName: pill.systemImage)
            }
        }
        .buttonStyle(HoldToUnlockPillStyle(isOnPicture: isOnPicture) { taps += 1 })
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(pill.label)
        .accessibilityInputLabels([pill.label, pill.text])
        // Said outright rather than left to the style: an activation unlocks, it never shows the hint.
        .accessibilityAction { unlock() }
        // No Large Content Viewer, unlike the other pills: at the accessibility text sizes iOS shows it for
        // a touch held on the control, the same touch that unlocks. The pill doesn't need it: its text
        // and symbol grow with the text size and its text wraps (AGENTS.md asks it of controls that can't grow).
        // https://developer.apple.com/documentation/swiftui/view/accessibilityshowslargecontentviewer()
        .accessibilityIdentifier("statePill.\(pill.id)")
        .worksWhileControlsAreLocked(true)
        .task(id: taps) {
            guard taps > 0 else { return }
            showsHint = true
            try? await Task.sleep(for: ControlsLockText.hintDuration)
            guard !Task.isCancelled else { return }
            showsHint = false
        }
    }

    /// Unlocks the controls.
    private func unlock() {
        pill.actions.first?.perform()
    }
}

/// A pill that a finger must hold: the button's action runs after ``ControlsLockText/holdSeconds``, and
/// a tap runs `tapped` instead. The look is ``NopePillStyle``'s.
struct HoldToUnlockPillStyle: PrimitiveButtonStyle {
    /// Whether the pill is drawn over the picture.
    let isOnPicture: Bool

    /// Called for a tap.
    let tapped: @MainActor () -> Void

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - isOnPicture: Whether the pill is drawn over the picture.
    ///   - tapped: Called for a tap.
    init(isOnPicture: Bool, tapped: @escaping @MainActor () -> Void) {
        self.isOnPicture = isOnPicture
        self.tapped = tapped
    }

    /// The pill with its two gestures.
    ///
    /// - Parameter configuration: The pill's label and action.
    func makeBody(configuration: Configuration) -> some View {
        HoldToUnlockPill(configuration: configuration, isOnPicture: isOnPicture, tapped: tapped)
    }

    /// The styled pill, which keeps whether a finger is on it.
    private struct HoldToUnlockPill: View {
        /// The pill's label and action.
        let configuration: PrimitiveButtonStyleConfiguration

        /// Whether the pill is drawn over the picture.
        let isOnPicture: Bool

        /// Called for a tap.
        let tapped: @MainActor () -> Void

        /// Whether a finger is on the pill.
        @State private var isPressed = false

        /// The pill's look, pressed while a finger holds it.
        var body: some View {
            NopePillLook(label: configuration.label, isPressed: isPressed, isSelected: true, isOnPicture: isOnPicture)
                .onTapGesture(perform: tapped)
                .onLongPressGesture(minimumDuration: ControlsLockText.holdSeconds) {
                    configuration.trigger()
                } onPressingChanged: {
                    isPressed = $0
                }
        }
    }
}

/// The frames of what still takes touches while the controls are locked: the shutter and the pill.
struct ControlsLockOpenings: PreferenceKey {
    /// Nothing.
    static let defaultValue: [Anchor<CGRect>] = []

    /// Creates the key; SwiftUI reads it by type.
    init() {}

    /// The frames of both.
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
        value += nextValue()
    }
}

/// A rectangle with rectangles cut out, filled with the even-odd rule: where the locked camera takes a
/// touch and does nothing with it.
struct ControlsLockShield: Shape {
    /// The frames left open, in the shape's coordinates.
    let openings: [CGRect]

    /// Creates the shape.
    ///
    /// - Parameter openings: The frames left open.
    init(openings: [CGRect]) {
        self.openings = openings
    }

    /// The rectangle, then each opening that reaches into it.
    ///
    /// - Parameter rect: The area covered.
    /// - Returns: The path, for the even-odd rule.
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        for opening in openings {
            let inside = opening.intersection(rect)
            // A null or empty overlap opens nothing.
            guard inside.width > 0, inside.height > 0 else { continue }
            path.addRect(inside)
        }
        return path
    }
}

/// Makes the camera's controls do nothing while they are locked (`CameraModel.areControlsLocked`),
/// in two layers.
///
/// Every control but the shutter and the pill is disabled, which also stops VoiceOver, Voice Control,
/// Switch Control and a keyboard; it is drawn as before, so that the values stay readable. A clear
/// shield with openings over the shutter and the pill takes the other touches, so no gesture under it
/// starts. The scrolling layout has no shield, so that its pill can be scrolled to; the picture has no
/// gesture there but a tap, which the camera screen ignores while locked.
struct ControlsLockGate: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// Whether the setting offers the lock; turned off while locked, the controls unlock.
    let isOffered: Bool

    /// Whether the shield covers the screen: not in the scrolling layout.
    let hasShield: Bool

    /// Closes Q and the open dial, which couldn't be closed while locked.
    let closeOpenControls: @MainActor () -> Void

    /// Creates the gate.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - isOffered: Whether the setting offers the lock.
    ///   - hasShield: Whether the shield covers the screen.
    ///   - closeOpenControls: Closes Q and the open dial.
    init(model: CameraModel, isOffered: Bool, hasShield: Bool, closeOpenControls: @escaping @MainActor () -> Void) {
        self.model = model
        self.isOffered = isOffered
        self.hasShield = hasShield
        self.closeOpenControls = closeOpenControls
    }

    /// The controls, locked or not.
    ///
    /// - Parameter content: The camera's controls.
    func body(content: Content) -> some View {
        let isLocked = model.areControlsLocked
        content
            .disabled(isLocked)
            .transformEnvironment(\.drawsDisabledDimmed) { if isLocked { $0 = false } }
            .overlayPreferenceValue(ControlsLockOpenings.self) { anchors in
                if isLocked, hasShield {
                    GeometryReader { proxy in
                        Color.clear
                            .contentShape(ControlsLockShield(openings: anchors.map { proxy[$0] }), eoFill: true)
                            // Takes the touch; a shape without a gesture lets it through.
                            .onTapGesture {}
                            // Hidden here, not on the reader around it: hiding the reader left an element
                            // without a name over the whole camera (the audit's "Element has no
                            // description", iOS 27.2 Simulators, 2026-12-28).
                            .accessibilityHidden(true)
                    }
                }
            }
            .sensoryFeedback(NopeHaptic.controlsLockChanged, trigger: isLocked)
            .onChange(of: isLocked) { _, isLocked in
                if isLocked { closeOpenControls() }
                AccessibilityNotification.Announcement(String(localized: ControlsLockText.announcement(isLocked: isLocked))).post()
            }
            .onChange(of: isOffered) { _, isOffered in
                guard !isOffered, model.areControlsLocked else { return }
                Task { await model.send(.setControlsLocked(false)) }
            }
    }
}

extension View {
    /// Keeps a control usable, with its usual look, while the camera's controls are locked
    /// (``ControlsLockGate``): the shutter, Pause Recording and the Controls Locked pill.
    ///
    /// - Parameter isLocked: Whether the controls are locked.
    func worksWhileControlsAreLocked(_ isLocked: Bool) -> some View {
        self
            .transformEnvironment(\.isEnabled) { if isLocked { $0 = true } }
            .transformEnvironment(\.drawsDisabledDimmed) { if isLocked { $0 = true } }
            .anchorPreference(key: ControlsLockOpenings.self, value: .bounds) { [$0] }
    }
}
