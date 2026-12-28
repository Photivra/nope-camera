import NopeCore
import SwiftUI

/// One tile of the quick menu, Q (docs/design/BUILD-SPEC.md, 3.6), such as Grid or Night Mode.
///
/// An item is a button, a switch, or a native menu of values. Its tile shows the name on top,
/// then the symbol and the current value ("Grid", "Thirds"); a tile that is on is filled white.
/// VoiceOver reads the name, then the value.
struct QuickControlItem: Identifiable {
    /// One value of a menu item, such as "Thirds" for the grid.
    struct Option: Identifiable {
        /// A stable identifier within the item.
        let id: String

        /// The value's name.
        let title: Text

        /// Whether it is the value in use.
        let isSelected: Bool

        /// Chooses it.
        let select: @MainActor () -> Void

        /// Creates an option.
        ///
        /// - Parameters:
        ///   - id: A stable identifier within the item.
        ///   - title: The value's name.
        ///   - isSelected: Whether it is the value in use.
        ///   - select: Chooses it.
        init(id: String, title: Text, isSelected: Bool, select: @escaping @MainActor () -> Void) {
            self.id = id
            self.title = title
            self.isSelected = isSelected
            self.select = select
        }
    }

    /// What the item does when pressed.
    enum Kind {
        /// Does one thing, then the panel closes.
        case button(@MainActor () -> Void)

        /// Turns something on or off: `isOn` is the current state, `set` changes it. The panel
        /// stays open.
        case toggle(isOn: Bool, set: @MainActor (Bool) -> Void)

        /// Chooses one value from a native menu. The panel stays open.
        case menu([Option])
    }

    /// A stable identifier, such as "grid". The UI tests find a tile by it.
    let id: String

    /// The item's name, shown on top of its tile and read by VoiceOver.
    let title: Text

    /// The SF Symbol shown before the value.
    let systemImage: String

    /// What it does.
    let kind: Kind

    /// The value shown on the tile when it isn't the one the kind gives (``value``), such as a
    /// percentage for Light or "2 Saved" for Presets; `nil` for the kind's own value.
    var customValue: Text?

    /// Whether the tile is drawn as on when that isn't what the kind gives (``isOn``), such as
    /// Exposure while its compensation isn't 0; `nil` for the kind's own state.
    var customIsOn: Bool?

    /// What VoiceOver reads as the value when it says more than the tile shows, such as "None
    /// saved" for the Presets tile's "None" (issue #167); `nil` reads ``value``.
    var spokenValue: Text?

    /// Whether the tile in the grid shows its value. `false` for Appearance, whose theme name
    /// would make Q's last row taller (decision 69): VoiceOver still reads it, and Q's list at
    /// the accessibility text sizes shows it.
    var showsValueInTile = true

    /// VoiceOver's hint, such as "Opens Appearance.", or `nil` for none.
    var hint: Text?

    /// Creates an item.
    ///
    /// - Parameters:
    ///   - id: A stable identifier.
    ///   - title: The item's name.
    ///   - systemImage: The SF Symbol.
    ///   - kind: What it does.
    ///   - value: The value to show instead of the kind's own, or `nil`.
    ///   - isOn: Whether the tile is on, instead of what the kind gives, or `nil`.
    init(id: String, title: Text, systemImage: String, kind: Kind, value: Text? = nil, isOn: Bool? = nil) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.kind = kind
        self.customValue = value
        self.customIsOn = isOn
    }

    /// Whether the item is on: a switch that is on, or a menu whose value isn't its first
    /// (default) option, unless the item says otherwise.
    var isOn: Bool {
        if let customIsOn { return customIsOn }
        return switch kind {
        case .button: false
        case .toggle(let isOn, _): isOn
        case .menu(let options): options.first.map { !$0.isSelected } ?? false
        }
    }

    /// The value on the tile: the item's own value if it has one; otherwise On or Off for a
    /// switch, the chosen option's name for a menu, and nothing for a button.
    var value: Text? {
        if let customValue { return customValue }
        return switch kind {
        case .button: nil
        case .toggle(let isOn, _): isOn ? QuickControlsText.on : QuickControlsText.off
        case .menu(let options): options.first(where: \.isSelected)?.title
        }
    }

    /// The value the tile in the grid shows: ``value``, or nothing when ``showsValueInTile`` is
    /// off.
    var tileValue: Text? {
        showsValueInTile ? value : nil
    }

    /// The value VoiceOver reads: ``spokenValue``, or ``value``.
    var accessibilityValue: Text? {
        spokenValue ?? value
    }

    /// Whether pressing the tile closes the panel: a button does; a switch or a menu doesn't,
    /// so several can be changed in a row.
    var closesPanel: Bool {
        if case .button = kind { true } else { false }
    }
}

/// The registry of quick-menu tiles, in display order. Each feature adds one function here; the
/// panel shows whatever the functions return for the current lens and settings (`nil` hides a
/// tile the device can't do or that doesn't apply, such as Far Focus in full auto).
///
/// The order is Flash, Light, Exposure, Close-Up, Far Focus, Fast Shutter, Magnify, Focus
/// Peaking, Grid, Level, Readout, Night Mode, Light Meter, Compare, Presets, Appearance
/// (docs/design/BUILD-SPEC.md, 3.6; Appearance is always last: docs/design/release-1.1.md,
/// 13.5; Light Meter, added by the final 1.1.0 build, comes before Compare with the tiles that
/// open their own screens: docs/design/release-1.1-final.md, section 22, decision 134): fifteen
/// tiles in full auto on a device with every feature and fourteen with Manual Controls on, still
/// at most five rows of three. Video adds Sound after Light (decision V5), then Vertical Video. Drive and Astro are on
/// the drive strip, and Hide Controls is a
/// button in the panel's foot.
@MainActor
enum QuickControls {
    /// Every item builder, in display order.
    static let builders: [@MainActor (CameraControlContext) -> QuickControlItem?] = [
        flash,
        light,
        sound,
        verticalVideo,
        videoTimer,
        exposure,
        closeUp,
        farFocus,
        fastShutter,
        magnifier,
        focusPeaking,
        grid,
        level,
        liveReadout,
        night,
        lightMeter,
        compare,
        presetsWithValue,
        appearance,
    ]

    /// The tiles for the current state, in display order.
    ///
    /// - Parameter context: The model and settings.
    static func current(_ context: CameraControlContext) -> [QuickControlItem] {
        builders.compactMap { $0(context) }
    }

    /// The Presets tile with its value, "None" or "2 Saved", and VoiceOver's value in full,
    /// "None saved" or "2 saved" (issue #167; docs/design/release-1.1.md, section 33).
    ///
    /// - Parameter context: The model and settings.
    static func presetsWithValue(_ context: CameraControlContext) -> QuickControlItem? {
        guard var item = presets(context) else { return nil }
        let count = context.presets?.saved.count ?? 0
        item.customValue = QuickControlsText.saved(count)
        item.spokenValue = QuickControlsText.spokenSaved(count)
        return item
    }

    /// Exposure: opens the exposure compensation dial in full auto (issue #41) and closes the
    /// panel. Shown when the lens can compensate and manual controls are off; with them on, the
    /// readout row has it. Its value is the compensation, such as "+0.7", and it is on while
    /// that isn't 0.
    ///
    /// - Parameter context: The model and settings.
    static func exposure(_ context: CameraControlContext) -> QuickControlItem? {
        let manual = context.model.manual
        guard !manual.isEnabled, manual.canAdjustExposureCompensation else { return nil }
        let isOpen = context.showsExposureDial
        let compensation = manual.settings.exposureCompensation
        return QuickControlItem(
            id: "exposure",
            title: Text("Exposure", bundle: .module, comment: "Name of the exposure compensation control in full auto, in the quick-controls tray and on its dial."),
            systemImage: "plusminus.circle",
            kind: .button { isOpen.wrappedValue = true },
            value: Text(verbatim: ControlText.value(compensation, of: .exposureCompensation)),
            isOn: compensation != 0)
    }

    /// Fast Shutter: how fast a shutter full auto prefers (issue #56), the same choice as in
    /// Settings. Shown while manual controls are off, where it applies. Its value is short:
    /// Standard, 1/500 or 1/1000.
    ///
    /// - Parameter context: The model and settings.
    static func fastShutter(_ context: CameraControlContext) -> QuickControlItem? {
        guard !context.model.manual.isEnabled else { return nil }
        let settings = context.settings
        return QuickControlItem(
            id: "fastShutter", title: FastShutterText.title, systemImage: "hare",
            kind: .menu(
                FastShutter.allCases.map { choice in
                    QuickControlItem.Option(
                        id: choice.rawValue, title: FastShutterText.name(choice), isSelected: settings.fastShutter == choice
                    ) {
                        settings.setFastShutter(choice)
                    }
                }),
            value: QuickControlsText.shortName(of: settings.fastShutter))
    }

    /// Close-Up: limits autofocus to near subjects, so it doesn't jump to the background
    /// (issue #51). Shown where the lens supports it, or while it is on, and only while the lens
    /// autofocuses: with focus set by hand or locked it does nothing, so it is left out and
    /// comes back with its value when focus returns to Auto (issue #91).
    ///
    /// - Parameter context: The model and settings.
    static func closeUp(_ context: CameraControlContext) -> QuickControlItem? {
        let manual = context.model.manual
        guard manual.autoFocusIsInUse, manual.capabilities.supportsNearFocusLimit || manual.nearFocusLimit
        else { return nil }
        return QuickControlItem(
            id: "closeUp", title: CloseUpText.title, systemImage: "camera.macro",
            kind: .toggle(isOn: manual.nearFocusLimit) { context.send(.auto(.setNearFocusLimit($0))) })
    }

    /// Far Focus: limits autofocus to far subjects, so it doesn't catch a near branch or a window
    /// (issue #57). An advanced option: shown with manual controls on where the lens supports
    /// it, or while it is on, and only while the lens autofocuses, as Close-Up (issue #91).
    ///
    /// - Parameter context: The model and settings.
    static func farFocus(_ context: CameraControlContext) -> QuickControlItem? {
        let manual = context.model.manual
        guard manual.autoFocusIsInUse,
            (manual.isEnabled && manual.capabilities.supportsFarFocusLimit) || manual.farFocusLimit
        else { return nil }
        return QuickControlItem(
            id: "farFocus", title: FarFocusText.title, systemImage: "mountain.2",
            kind: .toggle(isOn: manual.farFocusLimit) { context.send(.auto(.setFarFocusLimit($0))) })
    }

    /// Magnify: shows the viewfinder enlarged around the focus point, for checking focus
    /// (issue #51). Preview only.
    ///
    /// - Parameter context: The model and settings.
    static func magnifier(_ context: CameraControlContext) -> QuickControlItem? {
        QuickControlItem(
            id: "magnifier", title: MagnifierText.title, systemImage: "plus.magnifyingglass",
            kind: .toggle(isOn: context.model.isMagnifying) { context.send(.auto(.setMagnifier($0))) })
    }

    /// Light: the torch, a steady light for close subjects in the dark (issue #38). Shown only
    /// on a lens with a torch. Its value is Off or the brightness, such as "25%"; the Light pill
    /// that appears while it is on changes the brightness.
    ///
    /// - Parameter context: The model and settings.
    static func light(_ context: CameraControlContext) -> QuickControlItem? {
        let light = context.model.light
        // The light stays off while the astro helper is on (issue #60).
        guard light.supportsTorch, !context.model.astro.isOn else { return nil }
        return QuickControlItem(
            id: "light",
            title: Text("Light", bundle: .module, comment: "Camera switch and its Voice Control name: turns on the phone's light (torch) and keeps it on while taking photos."),
            systemImage: light.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill",
            // On while the light is on, waiting for the camera to start (issue #75), or refused,
            // so a refused light (with its warning) is cleared by turning the switch off, and
            // tried again by turning it on.
            kind: .toggle(isOn: light.torch != .off) { context.send(.light(.setTorch($0))) },
            value: QuickControlsText.lightValue(light.torch, requestedLevel: context.settings.torchLevel))
    }

    /// Sound: whether videos are recorded with sound, the same switch as in Settings › Video
    /// (decision V5). Shown in Video, except in a time-lapse, which has none, and while recording,
    /// when it can't change. With microphone access off a tap opens the Settings app, and nothing
    /// is shown where that isn't possible.
    ///
    /// - Parameter context: The model and settings.
    static func sound(_ context: CameraControlContext) -> QuickControlItem? {
        let video = context.model.video
        guard video.isOn, !video.state.isActive, !context.settings.video.isTimeLapse else { return nil }
        let isOn = context.settings.video.recordsSound
        let settings = context.settings
        guard video.microphoneAccess != .denied else {
            guard let open = context.openAppSettings else { return nil }
            var item = QuickControlItem(
                id: "sound", title: Text(SettingsText.videoSound), systemImage: "microphone.slash", kind: .button { open() },
                value: QuickControlsText.off, isOn: false)
            item.spokenValue = SoundText.explanation(of: .microphoneDenied)
            return item
        }
        return QuickControlItem(
            id: "sound", title: Text(SettingsText.videoSound), systemImage: isOn ? "microphone" : "microphone.slash",
            kind: .toggle(isOn: isOn) { value in settings.changeVideo { $0.recordsSound = value } })
    }

    /// Vertical Video: whether videos are recorded vertical or wide, the same switch as in Settings ›
    /// Video (the maintainer's decision of 2026-12-27). Shown in Video while nothing is recorded: a
    /// recording keeps the shape it started with.
    ///
    /// - Parameter context: The model and settings.
    static func verticalVideo(_ context: CameraControlContext) -> QuickControlItem? {
        let video = context.model.video
        guard video.isOn, !video.state.isActive else { return nil }
        let isOn = context.settings.video.isVertical
        let settings = context.settings
        return QuickControlItem(
            id: "verticalVideo", title: Text(SettingsText.videoVertical),
            systemImage: isOn ? "rectangle.portrait" : "rectangle",
            kind: .toggle(isOn: isOn) { value in settings.changeVideo { $0.isVertical = value } })
    }

    /// Timer: the record button's self-timer, Off, 3 or 10 seconds. Shown in Video while nothing is
    /// recorded; Photo has its timer in the drive strip.
    ///
    /// - Parameter context: The model and settings.
    static func videoTimer(_ context: CameraControlContext) -> QuickControlItem? {
        let video = context.model.video
        guard video.isOn, !video.state.isActive else { return nil }
        let off = QuickControlItem.Option(
            id: "off", title: Text("Off", bundle: .module, comment: "Live readout value: a feature is off."),
            isSelected: video.startDelay == nil
        ) {
            context.send(.video(.setStartDelay(nil)))
        }
        let delays = SelfTimerDelay.allCases.map { delay in
            QuickControlItem.Option(
                id: "\(delay.seconds)", title: Text(verbatim: DriveText.spokenSeconds(delay.seconds)),
                isSelected: video.startDelay == delay
            ) {
                context.send(.video(.setStartDelay(delay)))
            }
        }
        var item = QuickControlItem(
            id: "videoTimer",
            title: DriveText.timerName,
            systemImage: "timer", kind: .menu([off] + delays),
            value: video.startDelay.map { Text(verbatim: DriveText.shortSeconds($0.seconds)) } ?? QuickControlsText.off)
        item.spokenValue = video.startDelay.map { Text(verbatim: DriveText.spokenSeconds($0.seconds)) }
        return item
    }

    /// Flash: Off, Auto or On (issue #38). Shown only on a lens with a flash, with the modes the
    /// lens supports, and only where the shutter fires it: not in Burst, with a bracket or with
    /// Astro (`CameraModel.shutterUsesFlash`, issue #92). The menu names each mode in full
    /// ("Flash Auto"); the tile's value is the short word.
    ///
    /// - Parameter context: The model and settings.
    static func flash(_ context: CameraControlContext) -> QuickControlItem? {
        let light = context.model.light
        guard light.supportsFlash, context.model.shutterUsesFlash else { return nil }
        let settings = context.settings
        return QuickControlItem(
            id: "flash",
            title: Text("Flash", bundle: .module, comment: "Camera menu and its Voice Control name: when the flash fires (Off, Auto, On)."),
            systemImage: FlashText.systemImage(for: settings.flashMode),
            kind: .menu(light.supportedFlashModes.map { mode in
                QuickControlItem.Option(id: mode.rawValue, title: FlashText.name(of: mode), isSelected: settings.flashMode == mode) {
                    settings.setFlashMode(mode)
                }
            }),
            value: QuickControlsText.shortName(of: settings.flashMode))
    }

    /// Night: red and black screens for working in the dark (issue #61). Remembered between
    /// launches; the app never changes the screen's brightness.
    ///
    /// - Parameter context: The model and settings.
    static func night(_ context: CameraControlContext) -> QuickControlItem? {
        let settings = context.settings
        return QuickControlItem(
            id: "night",
            title: Text("Night Mode", bundle: .module, comment: "Switch and its Voice Control name: shows the app's screens in red on black for working in the dark."),
            systemImage: "moon.fill",
            kind: .toggle(isOn: settings.isNightModeOn) { isOn in
                // A tile is a button, and the system animates what a button's release changes. The
                // red goes on and off at once, but the tiles' own colors took about 0.2 seconds, so
                // without the red their outlines showed white (iPhone 18 Pro Simulator, iOS 27.2).
                withTransaction(NopeMotion.instant) { settings.setNightMode(isOn) }
            })
    }

    /// Hide Controls: clean view, which leaves only the shutter, a Show Controls button and any
    /// warnings. It is the first button of the panel's foot, not a tile.
    ///
    /// - Parameter context: The model and settings.
    static func hideControls(_ context: CameraControlContext) -> QuickControlItem {
        QuickControlItem(
            id: "hideControls", title: QuickControlsText.hideControls, systemImage: "eye.slash",
            kind: .button { context.send(.setCleanView(true)) })
    }
}

/// The quick menu's own words: tile values and the foot's buttons.
enum QuickControlsText {
    /// "Quick Menu": the name of the Q button, of the panel for VoiceOver, and the title of the
    /// list at accessibility text sizes.
    static var title: Text {
        Text("Quick Menu", bundle: .module, comment: "VoiceOver and Voice Control name of the Q button beside the shutter, which opens a panel of camera tiles; also the title of that panel when it is a list at the largest text sizes. Replaces Quick Controls.")
    }

    /// "On", the value of a switch tile that is on.
    static var on: Text {
        Text("On", bundle: .module, comment: "Live readout value: a feature is on.")
    }

    /// "Off", the value of a switch tile that is off.
    static var off: Text {
        Text("Off", bundle: .module, comment: "Live readout value: a feature is off.")
    }

    /// "Hide Controls", the first button of the panel's foot.
    static var hideControls: Text {
        Text("Hide Controls", bundle: .module, comment: "Button that turns on clean view: hides every control except the shutter.")
    }

    /// "Settings", the second button of the panel's foot.
    static var settings: Text {
        Text("Settings", bundle: .module, comment: "Title of the settings screen, and the camera button that opens it.")
    }

    /// "Done", which closes the list at accessibility text sizes.
    static var done: Text {
        Text("Done", bundle: .module, comment: "Button that closes a sheet, such as Settings or Manual Tools.")
    }

    /// The Presets tile's value: "2 Saved", or "None" for none, short enough to sit beside the
    /// tile's symbol at the default text size (issue #167, string 178). The Settings row keeps
    /// "None Saved" (`PresetText.savedCount`).
    ///
    /// - Parameter count: The number of saved presets.
    static func saved(_ count: Int) -> Text {
        guard count > 0 else {
            return Text(
                LocalizedStringResource(
                    "Presets tile: None", defaultValue: "None", bundle: .module,
                    comment: "Value of the Presets tile in the Quick Menu: the person has saved no presets (Factory Defaults is still there). It sits beside the tile's symbol under the name Presets, so keep it one short word. Not the Presets row in Settings, which says None Saved."))
        }
        return Text("\(count) Saved", bundle: .module, comment: "Value of the Presets tile in the Quick Menu and of the Presets row in Settings: how many presets the person has saved, at least 1. Keep it short: it sits in a small tile under the name Presets, so a counter word alone is enough where that reads naturally.")
    }

    /// What VoiceOver reads as the Presets tile's value, in full: "None saved" or "2 saved"
    /// (string 178).
    ///
    /// - Parameter count: The number of saved presets.
    static func spokenSaved(_ count: Int) -> Text {
        guard count > 0 else {
            return Text(
                LocalizedStringResource(
                    "Presets tile, spoken: None saved", defaultValue: "None saved", bundle: .module,
                    comment: "VoiceOver value of the Presets tile in the Quick Menu: the person has saved no presets. Read in full after the name Presets; the tile itself shows a shorter word."))
        }
        return Text(
            LocalizedStringResource(
                "Presets tile, spoken: %lld saved", defaultValue: "\(count) saved", bundle: .module,
                comment: "VoiceOver value of the Presets tile in the Quick Menu: how many presets the person has saved, at least 1, read after the name Presets. Use plural rules."))
    }

    /// A flash mode's short name on its tile: Off, Auto or On.
    ///
    /// - Parameter mode: The flash mode.
    static func shortName(of mode: FlashMode) -> Text {
        switch mode {
        case .off: off
        case .auto: Text("Auto", bundle: .module, comment: "A control set automatically by the camera.")
        case .on: on
        }
    }

    /// A fast shutter choice's short name on its tile: Standard, 1/500 or 1/1000. The fractions
    /// are shutter speeds, written the same in every language, as on the manual readouts.
    ///
    /// - Parameter choice: The choice.
    static func shortName(of choice: FastShutter) -> Text {
        switch choice {
        case .handheld: FastShutterText.name(.handheld)
        case .freezeMotion: Text(verbatim: "1/500")
        case .freezeFastMotion: Text(verbatim: "1/1000")
        }
    }

    /// The Light tile's value: the brightness while the light is on or waiting for the camera,
    /// Light Unavailable when the system refused it, and Off otherwise.
    ///
    /// - Parameters:
    ///   - torch: The light's state.
    ///   - requestedLevel: The brightness the person chose, from 0 to 1, shown while waiting.
    static func lightValue(_ torch: TorchStatus, requestedLevel: Double) -> Text {
        switch torch {
        case .off: off
        case .on(let level): Text(level, format: .percent.precision(.fractionLength(0)))
        case .pending: Text(requestedLevel, format: .percent.precision(.fractionLength(0)))
        case .unavailable:
            Text("Light Unavailable", bundle: .module, comment: "Warning chip on the camera: the light (torch) the person turned on is off because the system didn't allow it.")
        }
    }
}

/// The words and symbols for flash modes.
enum FlashText {
    /// A flash mode's name, as in the Flash menu.
    ///
    /// - Parameter mode: The flash mode.
    static func name(of mode: FlashMode) -> Text {
        switch mode {
        case .off: Text("Flash Off", bundle: .module, comment: "Flash menu item and pill: the flash never fires.")
        case .auto: Text("Flash Auto", bundle: .module, comment: "Flash menu item and pill: the camera decides whether the flash fires.")
        case .on: Text("Flash On", bundle: .module, comment: "Flash menu item and pill: the flash fires for every photo.")
        }
    }

    /// The SF Symbol for a flash mode.
    ///
    /// - Parameter mode: The flash mode.
    static func systemImage(for mode: FlashMode) -> String {
        switch mode {
        case .off: "bolt.slash.fill"
        case .auto: "bolt.badge.automatic.fill"
        case .on: "bolt.fill"
        }
    }
}
