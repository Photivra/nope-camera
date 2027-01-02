import NopeCore
import SwiftUI

/// What the camera screen's registries read: the camera model and the person's settings.
///
/// The quick menu (``QuickControls``), the state pills (``StatePills``) and the warning
/// chips (``CameraWarnings``) build their items from it, so a new feature adds its item in one
/// place without touching the layout.
@MainActor
struct CameraControlContext {
    /// The camera model.
    let model: CameraModel

    /// The person's settings.
    let settings: NopeSettings

    /// Whether the full-auto exposure dial is open, for the Exposure tray item. The camera
    /// screen sets it; a constant `false` elsewhere.
    var showsExposureDial: Binding<Bool> = .constant(false)

    /// The saved settings presets, for the Presets tray item (issue #72), or `nil` where there
    /// are none (the Lock Screen camera).
    var presets: SettingsPresets?

    /// Whether the presets sheet is open, for the Presets tray item. The camera screen sets it.
    var showsPresets: Binding<Bool> = .constant(false)

    /// Whether the Appearance sheet is open, for the Appearance tile (issue #138), or `nil` where
    /// the look can't be changed (the Lock Screen camera, where the theme of its settings copy
    /// applies and the tile is left out: docs/design/release-1.1.md, 13.5). The camera screen
    /// sets it.
    var showsAppearance: Binding<Bool>?

    /// Whether the Light Meter opened from Q's tile is shown as a sheet of its own (issue #245;
    /// docs/design/release-1.1-final.md, section 22), or `nil` where no sheet can be presented
    /// for it, which leaves the tile out. The camera screen sets it, in the app and in the Lock
    /// Screen camera, where Manual Tools already presents the same page.
    var showsLightMeter: Binding<Bool>?

    /// Whether the Interval sheet is open, for the Drive menu and the Interval pill. The camera
    /// screen sets it; a constant `false` elsewhere.
    var showsIntervalSettings: Binding<Bool> = .constant(false)

    /// Whether the app offers Keep Screen On (not the Lock Screen camera), so the Battery Low
    /// warning can say that the setting isn't used. The camera screen sets it.
    var offersKeepScreenOn = false

    /// Opens the app's page in the Settings app, or `nil` where that isn't possible.
    var openAppSettings: CameraAction?

    /// Creates a context.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    /// Sends an intent to the camera model.
    ///
    /// - Parameter intent: The intent.
    func send(_ intent: CameraIntent) {
        let model = model
        Task { await model.send(intent) }
    }
}

/// One small pill on the status line for a setting that isn't at its default, such as the light's
/// brightness or a lock (issue #68, "Non-default state"). Defaults are invisible.
///
/// A pill has a symbol and short text, so it never relies on color, and one or more actions
/// to change or reset it: one action makes the pill a button, more make it a menu.
struct StatePill: Identifiable {
    /// One thing a pill can do, such as "Unlock".
    struct Action: Identifiable {
        /// A stable identifier within the pill.
        let id: String

        /// The action's name.
        let title: Text

        /// Whether the action is destructive.
        let role: ButtonRole?

        /// Does it.
        let perform: @MainActor () -> Void

        /// Creates an action.
        ///
        /// - Parameters:
        ///   - id: A stable identifier within the pill.
        ///   - title: The action's name.
        ///   - role: Whether the action is destructive.
        ///   - perform: Does it.
        init(id: String, title: Text, role: ButtonRole? = nil, perform: @escaping @MainActor () -> Void) {
            self.id = id
            self.title = title
            self.role = role
            self.perform = perform
        }
    }

    /// A stable identifier, such as "light".
    let id: String

    /// The SF Symbol.
    let systemImage: String

    /// The short visible text, such as "25%" or "AE/AF".
    let text: Text

    /// The full name for VoiceOver and Voice Control, such as "Light".
    let label: Text

    /// What the pill can do. The first is the pill's own action when there is only one.
    let actions: [Action]

    /// The state VoiceOver reads after the name, such as "25%" for the light, or `nil`.
    let value: Text?

    /// Why the setting can't change now, which VoiceOver reads as the hint of the then dimmed pill,
    /// or `nil` while it can.
    let blockedHint: Text?

    /// Creates a pill.
    ///
    /// - Parameters:
    ///   - id: A stable identifier.
    ///   - systemImage: The SF Symbol.
    ///   - text: The short visible text.
    ///   - label: The full name for VoiceOver and Voice Control.
    ///   - actions: What the pill can do; at least one.
    ///   - value: The state VoiceOver reads after the name, or `nil`.
    ///   - blockedHint: Why the setting can't change now, or `nil`.
    init(
        id: String, systemImage: String, text: Text, label: Text, actions: [Action], value: Text? = nil,
        blockedHint: Text? = nil
    ) {
        self.id = id
        self.systemImage = systemImage
        self.text = text
        self.label = label
        self.actions = actions
        self.value = value
        self.blockedHint = blockedHint
    }
}

/// The registry of state pills: each feature with a non-default state adds one function here
/// that returns its pill, or `nil` at the default.
///
/// No pill repeats what a control on the camera already shows (docs/design/BUILD-SPEC.md, 3.3):
/// manual controls have the Manual Controls button, and the drive modes and Astro have the drive
/// strip, which also turn them off.
///
/// The order of ``builders`` is the order on screen; ``StatePillRow`` shows the first
/// ``StatePillRow/maximumVisible`` and folds the rest into "+n".
@MainActor
enum StatePills {
    /// Every pill builder, in display order. Add a feature's builder here.
    static let builders: [@MainActor (CameraControlContext) -> StatePill?] = [
        controlsLock,
        light,
        flash,
        locks,
        exposure,
        fastShutter,
        closeUp,
        farFocus,
        magnifier,
        compare,
    ]

    /// The builders of pills that apply in Video too: not Flash, Fast Shutter and
    /// Compare, which are for photos.
    /// ``VideoStatePills`` adds the pills of Video's own settings.
    static let videoBuilders: [@MainActor (CameraControlContext) -> StatePill?] = [
        controlsLock,
        light,
        videoTimer,
        locks,
        exposure,
        closeUp,
        farFocus,
        magnifier,
    ]

    /// The builders whose pills stay in clean view: the light, so it can always be turned off
    /// in one tap (issue #38), and the lock of the controls, which nothing else ends.
    static let cleanViewBuilders: [@MainActor (CameraControlContext) -> StatePill?] = [
        controlsLock,
        light,
    ]

    /// The pills for settings not at their defaults, in display order.
    ///
    /// - Parameter context: The model and settings.
    static func current(_ context: CameraControlContext) -> [StatePill] {
        guard context.model.video.isOn else { return builders.compactMap { $0(context) } }
        return videoBuilders.compactMap { $0(context) } + VideoStatePills.current(context)
    }

    /// The pills shown in clean view, in display order.
    ///
    /// - Parameter context: The model and settings.
    static func cleanView(_ context: CameraControlContext) -> [StatePill] {
        cleanViewBuilders.compactMap { $0(context) }
    }

    /// The light's brightness while the torch is on, such as "25%"; its menu turns the light
    /// off or picks another brightness, which is remembered.
    ///
    /// - Parameter context: The model and settings.
    static func light(_ context: CameraControlContext) -> StatePill? {
        let light = context.model.light
        guard case .on(let level) = light.torch else { return nil }
        let settings = context.settings
        let percent = Text(level, format: .percent.precision(.fractionLength(0)))
        let levels = context.model.driveOptions.torchLevels.map { choice in
            StatePill.Action(
                id: "level-\(choice)",
                title: Text(
                    "Brightness \(Text(choice, format: .percent.precision(.fractionLength(0))))", bundle: .module,
                    comment: "Action of the Light pill on the camera: sets the light's brightness. The value is a percentage such as 25%.")
            ) {
                settings.setTorchLevel(choice)
            }
        }
        return StatePill(
            id: "light", systemImage: "flashlight.on.fill", text: percent,
            label: Text("Light", bundle: .module, comment: "Camera switch and its Voice Control name: turns on the phone's light (torch) and keeps it on while taking photos."),
            actions: [
                StatePill.Action(
                    id: "off", title: Text("Turn Off Light", bundle: .module, comment: "Action of the Light pill on the camera: turns the light (torch) off.")
                ) {
                    context.send(.light(.setTorch(false)))
                }
            ] + levels,
            value: percent)
    }

    /// The record button's self-timer while one is set and nothing is recorded; its menu picks the
    /// other delay or turns it off.
    ///
    /// - Parameter context: The model and settings.
    static func videoTimer(_ context: CameraControlContext) -> StatePill? {
        let video = context.model.video
        guard let delay = video.startDelay, !video.state.isActive else { return nil }
        let others = SelfTimerDelay.allCases.filter { $0 != delay }.map { other in
            StatePill.Action(id: "\(other.seconds)", title: Text(verbatim: DriveText.spokenSeconds(other.seconds))) {
                context.send(.video(.setStartDelay(other)))
            }
        }
        return StatePill(
            id: "videoTimer", systemImage: "timer", text: Text(verbatim: DriveText.shortSeconds(delay.seconds)),
            label: DriveText.timerName,
            actions: [
                StatePill.Action(
                    id: "off", title: Text("Turn Off Timer", bundle: .module, comment: "Action of the Timer pill on the camera in Video: the record button starts a recording at once again (issue #22).")
                ) {
                    context.send(.video(.setStartDelay(nil)))
                }
            ] + others,
            value: Text(verbatim: DriveText.spokenSeconds(delay.seconds)))
    }

    /// The flash mode while it is Auto or On and applies to the next photo; not in Burst, with
    /// a bracket or with Astro, which never fire it (`CameraModel.flashModeForShutter`, issue
    /// #92). Its action turns the flash off.
    ///
    /// - Parameter context: The model and settings.
    static func flash(_ context: CameraControlContext) -> StatePill? {
        let mode = context.model.flashModeForShutter
        guard mode != .off else { return nil }
        let settings = context.settings
        return StatePill(
            id: "flash", systemImage: FlashText.systemImage(for: mode),
            // Their own keys: "Auto" alone is the manual controls' Auto.
            text: mode == .auto
                ? Text(String(localized: "Flash pill: Auto", defaultValue: "Auto", bundle: .module, comment: "Short text of the flash pill on the camera: the camera decides whether the flash fires."))
                : Text(String(localized: "Flash pill: On", defaultValue: "On", bundle: .module, comment: "Short text of the flash pill on the camera: the flash fires for every photo.")),
            label: FlashText.name(of: mode),
            actions: [
                StatePill.Action(
                    id: "off", title: Text("Turn Off Flash", bundle: .module, comment: "Action of the flash pill on the camera: the flash no longer fires.")
                ) {
                    settings.setFlashMode(.off)
                }
            ])
    }

    /// A lock while auto exposure or autofocus is locked (AE-L, AF-L), or both are locked at a
    /// tapped point (issue #35); its action unlocks everything.
    ///
    /// - Parameter context: The model and settings.
    static func locks(_ context: CameraControlContext) -> StatePill? {
        let manual = context.model.manual
        let locksAtPoint = manual.focusTarget?.isLocked == true
        guard locksAtPoint || (manual.isEnabled && (manual.settings.exposureLocked || manual.settings.focusLocked))
        else { return nil }
        let text: String =
            switch (manual.settings.exposureLocked || locksAtPoint, manual.settings.focusLocked || locksAtPoint) {
            case (true, true): "AE/AF"
            case (true, false): "AE-L"
            default: "AF-L"
            }
        return StatePill(
            id: "locks", systemImage: "lock.fill", text: Text(verbatim: text),
            label: Text("Exposure and Focus Lock", bundle: .module, comment: "VoiceOver and Voice Control name of the lock pill on the camera, shown while exposure or focus is locked."),
            actions: [
                StatePill.Action(
                    id: "unlock", title: Text("Unlock", bundle: .module, comment: "Action of the lock pill on the camera: unlocks exposure and focus.")
                ) {
                    context.send(.manual(.setExposureLock(false)))
                    context.send(.manual(.setFocusLock(false)))
                    context.send(.auto(.unlockFocusAndExposure))
                }
            ])
    }

    /// The exposure compensation in full auto, such as "−0.7", while it isn't 0 (issue #41);
    /// its action resets it. With manual controls on, the readout row shows it instead.
    ///
    /// - Parameter context: The model and settings.
    static func exposure(_ context: CameraControlContext) -> StatePill? {
        let manual = context.model.manual
        let compensation = manual.settings.exposureCompensation
        guard !manual.isEnabled, compensation != 0 else { return nil }
        return StatePill(
            id: "exposure", systemImage: "plusminus.circle",
            text: Text(verbatim: ControlText.value(compensation, of: .exposureCompensation)),
            label: Text("Exposure", bundle: .module, comment: "Name of the exposure compensation control in full auto, in the quick-controls tray and on its dial."),
            actions: [
                StatePill.Action(
                    id: "reset", title: Text("Reset Exposure", bundle: .module, comment: "Action of the exposure pill on the camera: returns exposure compensation to 0.")
                ) {
                    context.send(.auto(.setExposureCompensation(0)))
                }
            ])
    }

    /// The fast shutter choice in full auto while it isn't Standard (issue #56); its action
    /// returns it to Standard.
    ///
    /// - Parameter context: The model and settings.
    static func fastShutter(_ context: CameraControlContext) -> StatePill? {
        let choice = context.settings.fastShutter
        guard !context.model.manual.isEnabled, let shutter = choice.slowestShutter else { return nil }
        let settings = context.settings
        return StatePill(
            id: "fastShutter", systemImage: "hare", text: Text(verbatim: ControlText.shutter(shutter)),
            label: FastShutterText.title,
            actions: [
                StatePill.Action(
                    id: "standard", title: Text("Use Standard Shutter", bundle: .module, comment: "Action of the fast shutter pill on the camera: returns the fast shutter choice to Standard.")
                ) {
                    settings.setFastShutter(.handheld)
                }
            ])
    }

    /// "Close-Up" while autofocus is limited to near subjects (issue #51); not while focus is
    /// set by hand or locked, where the limit does nothing (issue #91). Its action turns the
    /// limit off.
    ///
    /// - Parameter context: The model and settings.
    static func closeUp(_ context: CameraControlContext) -> StatePill? {
        let manual = context.model.manual
        guard manual.nearFocusLimit, manual.autoFocusIsInUse else { return nil }
        return StatePill(
            id: "closeUp", systemImage: "camera.macro", text: CloseUpText.title, label: CloseUpText.title,
            actions: [
                StatePill.Action(
                    id: "off", title: Text("Turn Off Close-Up", bundle: .module, comment: "Action of the Close-Up pill on the camera: lets autofocus focus at any distance again.")
                ) {
                    context.send(.auto(.setNearFocusLimit(false)))
                }
            ])
    }

    /// "Far Focus" while autofocus is limited to far subjects (issue #57); not while focus is
    /// set by hand or locked (issue #91). Its action turns the limit off.
    ///
    /// - Parameter context: The model and settings.
    static func farFocus(_ context: CameraControlContext) -> StatePill? {
        let manual = context.model.manual
        guard manual.farFocusLimit, manual.autoFocusIsInUse else { return nil }
        return StatePill(
            id: "farFocus", systemImage: "mountain.2", text: FarFocusText.title, label: FarFocusText.title,
            actions: [
                StatePill.Action(
                    id: "off", title: Text("Turn Off Far Focus", bundle: .module, comment: "Action of the Far Focus pill on the camera: lets autofocus focus at any distance again.")
                ) {
                    context.send(.auto(.setFarFocusLimit(false)))
                }
            ])
    }

    /// The symbol of the smooth autofocus pill.
    static let smoothFocusSymbol = "scope"

    /// Whether smooth autofocus changes anything now: the lens can, and is autofocusing.
    ///
    /// - Parameter context: The model and settings.
    static func canSmoothFocus(_ context: CameraControlContext) -> Bool {
        context.model.manual.autoFocusIsInUse && context.model.selectedLens?.manualControls.supportsSmoothFocus == true
    }

    /// "3×" while the focus magnifier is on (issue #51); its action turns it off.
    ///
    /// - Parameter context: The model and settings.
    static func magnifier(_ context: CameraControlContext) -> StatePill? {
        guard context.model.isMagnifying else { return nil }
        return StatePill(
            id: "magnifier", systemImage: "plus.magnifyingglass",
            text: Text(verbatim: FocusMagnifier.scale.formatted(.number.precision(.fractionLength(0))) + "×"),
            label: MagnifierText.title,
            actions: [
                StatePill.Action(
                    id: "off", title: Text("Turn Off Magnifier", bundle: .module, comment: "Action of the magnifier pill on the camera: shows the whole viewfinder again.")
                ) {
                    context.send(.auto(.setMagnifier(false)))
                }
            ])
    }
}

/// The words of the smooth autofocus pill in Video (decision V44, string VT117).
@MainActor
enum SmoothFocusText {
    /// The pill where an app's setting starts off.
    static let on = Text("Smooth AF", bundle: .module, comment: "Short text of the pill on the camera while autofocus moves the lens more slowly (string VT117). AF is short for autofocus. The setting's full name is Smooth Autofocus.")

    /// The pill where the setting starts on, as in this app.
    static let off = Text("Smooth AF Off", bundle: .module, comment: "Short text of the pill on the camera in Video while Smooth Autofocus is off, so autofocus moves at its usual speed (string VT117). AF is short for autofocus.")

    /// The action that turns the setting off.
    static let turnOff = Text("Turn Off Smooth Autofocus", bundle: .module, comment: "Action of the Smooth AF pill on the camera: autofocus moves the lens at its usual speed again.")

    /// The action that turns the setting on.
    static let turnOn = Text("Turn On Smooth Autofocus", bundle: .module, comment: "Action of the Smooth AF Off pill on the camera in Video: autofocus moves the lens more slowly again.")
}

/// The state pills on the status line, trailing (docs/design/BUILD-SPEC.md, 3.3): at most three
/// (fewer when they don't fit on one line), then "+n" for the rest, each with a symbol and short text. Each pill is a button, or a menu
/// when it has more than one action. Over the picture (the column layout, an iPhone held
/// sideways) each pill has the dark backing, so it keeps its contrast over any scene.
struct StatePillRow: View {
    /// The most pills shown before the rest fold into "+n".
    static var maximumVisible: Int { 3 }

    /// The pills, in display order.
    let pills: [StatePill]

    /// Whether every pill is folded into "+n", where the line has no room for more.
    let isFolded: Bool

    /// Whether the pills are drawn over the picture.
    @Environment(\.isStatusOnPicture) private var isOnPicture

    /// The text size: at accessibility sizes the Controls Locked pill may wrap.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - pills: The pills, in display order.
    ///   - isFolded: Whether every pill is folded into "+n". Defaults to `false`: as many show as fit.
    init(pills: [StatePill], isFolded: Bool = false) {
        self.pills = pills
        self.isFolded = isFolded
    }

    /// The row: as many pills as fit, at most three, each on one line; the rest fold into
    /// "+n". With longer words or larger text, fewer pills show before "+n", so no pill's text
    /// wraps or is cut. The Controls Locked pill never folds: where even it and "+n" don't fit, it
    /// shows alone, and wraps at accessibility text sizes.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(Self.visibleCounts(of: pills.map(\.id), isFolded: isFolded), id: \.self) { visible in
                row(visible: visible)
            }
            if let lock = pills.first, lock.id == StatePills.controlsLockID {
                ControlsLockPill(pill: lock)
                // Only at these sizes: elsewhere the status line asks for the least width, which a
                // text that wraps has no useful answer to.
                if dynamicTypeSize.isAccessibilitySize {
                    ControlsLockPill(pill: lock, wraps: true)
                }
            }
        }
        .buttonStyle(NopePillStyle(isOnPicture: isOnPicture))
        // A menu draws its label with the button style above.
        .menuStyle(.button)
    }

    /// How many pills to try to show before "+n", the most first.
    ///
    /// - Parameters:
    ///   - ids: The pills' identifiers, in display order.
    ///   - isFolded: Whether every pill that can fold is folded.
    /// - Returns: The counts, down to 0, or to 1 while the Controls Locked pill is first.
    static func visibleCounts(of ids: [String], isFolded: Bool) -> [Int] {
        let least = ids.first == StatePills.controlsLockID ? 1 : 0
        let most = isFolded ? least : min(ids.count, maximumVisible)
        return Array((least...most).reversed())
    }

    /// The first pills, then "+n" for the rest.
    ///
    /// - Parameter visible: How many pills to show before "+n".
    private func row(visible: Int) -> some View {
        HStack(spacing: NopeSpace.xs) {
            ForEach(pills.prefix(visible)) { pill in
                if pill.id == StatePills.controlsLockID {
                    ControlsLockPill(pill: pill)
                } else {
                    StatePillButton(pill: pill)
                }
            }
            if pills.count > visible {
                overflow(Array(pills.dropFirst(visible)))
            }
        }
        .fixedSize()
    }

    /// "+n": a menu with a section for each pill that doesn't fit.
    ///
    /// - Parameter hidden: The pills that don't fit.
    private func overflow(_ hidden: [StatePill]) -> some View {
        UprightMenu {
            ForEach(hidden) { pill in
                Section {
                    ForEach(pill.actions) { action in
                        Button(role: action.role) { action.perform() } label: { action.title }
                            .disabled(pill.blockedHint != nil)
                    }
                } header: {
                    UprightMenuHeader(pill.label)
                }
            }
        } label: {
            // White, as the style draws every pill's label: a menu's label otherwise takes the
            // tint, which the contrast audit reported on the dark fill.
            Text(verbatim: "+" + hidden.count.formatted())
                .foregroundStyle(NopeColor.label)
        }
        .accessibilityLabel(
            Text("\(hidden.count) More Settings Changed", bundle: .module, comment: "VoiceOver name of the +n pill on the camera: how many more settings are not at their defaults. The number is a count of settings."))
        .accessibilityShowsLargeContentViewer()
    }
}

/// One state pill: a button for one action, a menu for more. The row gives it its style
/// (``NopePillStyle``).
struct StatePillButton: View {
    /// The pill.
    let pill: StatePill

    /// Creates the pill.
    ///
    /// - Parameter pill: The pill.
    init(pill: StatePill) {
        self.pill = pill
    }

    /// The pill.
    var body: some View {
        Group {
            if pill.actions.count == 1, let action = pill.actions.first {
                Button(role: action.role) { action.perform() } label: { label }
                    .accessibilityHint(pill.blockedHint ?? action.title)
            } else {
                UprightMenu {
                    ForEach(pill.actions) { action in
                        Button(role: action.role) { action.perform() } label: { action.title }
                    }
                } label: {
                    label
                }
                .accessibilityHint(pill.blockedHint ?? Text(verbatim: ""))
            }
        }
        .disabled(pill.blockedHint != nil)
        .accessibilityLabel(pill.label)
        .accessibilityValue(pill.value ?? Text(verbatim: ""))
        .accessibilityInputLabels([pill.label, pill.text])
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("statePill.\(pill.id)")
    }

    /// The symbol and short text.
    private var label: some View {
        Label {
            pill.text
        } icon: {
            Image(systemName: pill.systemImage)
        }
    }
}

extension EnvironmentValues {
    /// Whether the status (the format status and the pills) is drawn over the picture: in the
    /// column layout, and while an iPhone is held sideways. There it gets the dark backing
    /// (``NopeMaterial/backing``); in the stacked layout's status line it sits on black. The
    /// camera layout sets it.
    @Entry var isStatusOnPicture = false
}
