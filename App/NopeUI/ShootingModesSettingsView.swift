import NopeCore
import SwiftUI

/// The words of Shooting Modes (issue #172; docs/design/release-1.1.md, section 27, strings 169
/// to 171). The modes' own names are the drive strip's (`DriveWord`).
enum ShootingModesText {
    /// The row's explanation in Settings › Camera.
    static let rowExplanation = Text(
        "Choose the modes in the camera's row.", bundle: .module,
        comment: "Explanation under the Shooting Modes row in Settings › Camera: the page chooses which modes (Single, Timer, Burst and the others) the row above the shutter shows (issue #172).")

    /// The row's value: "All" when no offered mode is hidden, otherwise "4 of 5". A hidden mode
    /// the device doesn't offer isn't counted.
    ///
    /// - Parameters:
    ///   - offered: The modes this device offers.
    ///   - hidden: The modes the person hid.
    /// - Returns: The value.
    static func summary(offered: [ShootingMode], hidden: Set<ShootingMode>) -> Text {
        let shown = DriveModeVisibility.shownCount(offered: offered, hidden: hidden)
        guard shown < offered.count else {
            return Text(
                LocalizedStringResource(
                    "Shooting Modes: All", defaultValue: "All", bundle: SettingsText.bundle,
                    comment: "Value of the Shooting Modes row in Settings › Camera when the camera's row shows every mode this device offers (issue #172)."))
        }
        // Its own key, as "4 of 5" shares its words with other counts that have other comments.
        let format = String(
            localized: "Shooting Modes: %lld of %lld", defaultValue: "%1$lld of %2$lld", bundle: .module,
            comment: "Value of the Shooting Modes row in Settings › Camera when some modes are hidden: the modes the camera's row shows (the first number), of the modes this device offers (the second), such as 4 of 5 (issue #172).")
        return Text(verbatim: String.localizedStringWithFormat(format, shown, offered.count))
    }

    /// A mode's one-line description on the page (string 170). Interval's says it includes Astro
    /// where the device offers Astro (string 326, decision 87): Astro is a switch in Interval
    /// Shooting (issue #214), so hiding Interval hides it too.
    ///
    /// - Parameters:
    ///   - mode: The mode.
    ///   - includesAstro: Whether the device offers Astro (`CameraModel.deviceOffersAstro`).
    /// - Returns: The description.
    static func description(of mode: ShootingMode, includesAstro: Bool = false) -> Text {
        switch mode {
        case .single:
            Text("One photo for each press.", bundle: .module, comment: "Shooting Modes page in Settings: what the Single mode does (issue #172).")
        case .timer:
            Text("Counts down, then takes the photo.", bundle: .module, comment: "Shooting Modes page in Settings: what the Timer mode does, a self-timer of 3 or 10 seconds (issue #172).")
        case .burst:
            Text("Takes photos while you hold the shutter.", bundle: .module, comment: "Shooting Modes page in Settings: what the Burst mode does, separate photos one after another (issue #172).")
        case .bracket:
            Text("Takes a set that differs in exposure or focus.", bundle: .module, comment: "Shooting Modes page in Settings: what the Bracket mode does, a set of photos at different exposures or focus distances (issue #172).")
        case .interval where includesAstro:
            Text("Takes photos at a set interval, as a series. Includes Astro.", bundle: .module, comment: "Shooting Modes page in Settings: what the Interval mode does, on a device that offers Astro, the night sky helper, which is a switch in Interval Shooting: hiding Interval hides Astro too (issues #172, #214). Astro is the helper's name on the camera.")
        case .interval:
            Text("Takes photos at a set interval, as a series.", bundle: .module, comment: "Shooting Modes page in Settings: what the Interval mode does (issue #172).")
        }
    }

    /// Single's value in place of a switch (string 171): it can't be hidden.
    static let alwaysShown = Text(
        "Always Shown", bundle: .module,
        comment: "Value beside Single on the Shooting Modes page in Settings, in place of a switch: Single can't be hidden, so the camera always has a mode (issue #172).")

    /// The page's first footer sentence (string 171).
    static let singleFooter = Text(
        "Single is always shown, so the camera always has a mode.", bundle: .module,
        comment: "Footer of the Shooting Modes page in Settings: why Single has no switch (issue #172). Single is the mode's name; use its translation.")

    /// The page's second footer sentence (string 171): what hiding does and doesn't change. In
    /// the Honesty table: it says what still works.
    static let hidingFooter = Text(
        "A hidden mode leaves the camera's row only. Its settings are kept. Siri, Shortcuts and the watch work as before.",
        tableName: "Honesty", bundle: .module,
        comment: "Footer of the Shooting Modes page in Settings (issue #172): hiding a mode only removes it from the row above the shutter; its settings stay, and Siri, Shortcuts and the Apple Watch can still use it. Siri and Shortcuts are Apple's names. Must not claim more than the English.")
}

/// The Shooting Modes page of Settings (issue #172; docs/design/release-1.1.md, section 27;
/// figure `release-1.1/shooting-modes.html`): the modes this device offers, in the camera row's
/// order, each with its description and a switch. All are on by default.
///
/// - Single has no switch: it shows "Always Shown", with a sentence under the list that says why. A value in
///   place of a switch is the pattern for a setting that can't be changed; a disabled switch
///   that is on reads as a fault.
/// - Turning a switch off hides that mode from the camera's row and nothing else
///   (`NopeSettings.setShootingMode(_:isShown:)`). Hiding the mode the camera is in switches
///   the camera to Single, silently, unless a series is running
///   (`CameraModel.leaveHiddenShootingMode(hidden:settings:)`).
/// - Each mode's description wraps under its name, and the switch stays on the name's line, at
///   every text size and right to left.
///
/// Where the camera can record video, the page starts with Camera: Photo and Video, Photo Only or
/// Video Only (decision V29). The app passes the choice to the camera, which changes its mode once
/// nothing is being taken or recorded.
///
/// VoiceOver reads each switch with the mode's name, its description as the hint, and its state;
/// Single reads "Single, Always Shown".
struct ShootingModesSettingsView: View {
    /// The settings.
    let settings: NopeSettings

    /// The modes this device offers, in the row's order.
    let offered: [ShootingMode]

    /// The camera, which leaves a mode just hidden, or `nil`.
    let camera: CameraModel?

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - offered: The modes this device offers (`CameraModel.offeredShootingModes`).
    ///   - camera: The camera, or `nil`.
    init(settings: NopeSettings, offered: [ShootingMode], camera: CameraModel?) {
        self.settings = settings
        self.offered = offered
        self.camera = camera
    }

    /// What the camera offers, the list of modes, then the two sentences that explain it.
    var body: some View {
        NopeForm {
            if let camera, camera.video.isAvailable {
                Section {
                    SettingsChoiceGroup(
                        title: VideoText.offerTitle,
                        selection: Binding(get: { settings.cameraModeOffer }, set: { settings.setCameraModeOffer($0) }),
                        choices: CameraModeOffer.allCases
                    ) { offer in
                        VideoText.name(of: offer)
                    }
                } header: {
                    VideoText.offerTitle
                }
            }
            Section {
                ForEach(offered) { mode in
                    row(for: mode)
                }
            }
            // Rows rather than a section footer, as on Assistant Access and Fast Shutter, so they
            // follow Dynamic Type at the largest sizes.
            Section {
                ShootingModesText.singleFooter
                ShootingModesText.hidingFooter
            }
            .font(.footnote)
            .foregroundStyle(CameraStyle.secondaryText)
        }
        .navigationTitle(Text(SettingsText.shootingModes))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A mode's description on this device.
    ///
    /// - Parameter mode: The mode.
    private func description(of mode: ShootingMode) -> Text {
        ShootingModesText.description(of: mode, includesAstro: camera?.deviceOffersAstro ?? false)
    }

    /// One mode's row: Single's value, or the switch of any other mode.
    ///
    /// - Parameter mode: The mode.
    @ViewBuilder private func row(for mode: ShootingMode) -> some View {
        let word = DriveWord(mode)
        if mode == .single {
            SettingsValueRow(
                title: word.title, value: ShootingModesText.alwaysShown, mark: .none,
                details: [description(of: mode)]
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(word.title)
            .accessibilityValue(ShootingModesText.alwaysShown)
            .accessibilityHint(description(of: mode))
            .accessibilityIdentifier(Self.identifier(of: mode))
        } else {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                Toggle(isOn: Binding(get: { !settings.hiddenDriveModes.contains(mode) }, set: { show(mode, $0) })) {
                    word.title
                }
                .accessibilityHint(description(of: mode))
                .accessibilityIdentifier(Self.identifier(of: mode))
                description(of: mode)
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    // The switch's hint already says it.
                    .accessibilityHidden(true)
            }
        }
    }

    /// Shows or hides a mode, and moves the camera to Single when the mode it is in was hidden.
    ///
    /// - Parameters:
    ///   - mode: The mode.
    ///   - isShown: Whether the row shows it.
    private func show(_ mode: ShootingMode, _ isShown: Bool) {
        settings.setShootingMode(mode, isShown: isShown)
        guard !isShown, let camera else { return }
        let settings = settings
        Task { await camera.leaveHiddenShootingMode(hidden: settings.hiddenDriveModes, settings: settings) }
    }

    /// The accessibility identifier of a mode's row, "settings.shootingModes.timer", so UI tests
    /// find it whatever the language.
    ///
    /// - Parameter mode: The mode.
    /// - Returns: The identifier.
    static func identifier(of mode: ShootingMode) -> String {
        "\(SettingsID.shootingModes.rawValue).\(mode.rawValue)"
    }
}
