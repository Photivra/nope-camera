import NopeCore
import SwiftUI

/// The Self-Timer sheet (issue #225; docs/design/release-1.1-final.md, section 8, string 444),
/// opened from the Timer card or a second tap on the selected Timer word: one choice group headed
/// "Delay" with 3 and 10 seconds, and a footer that says the delay goes back to 3 seconds when the
/// app is opened again. Choosing a delay keeps the sheet open; Done closes it.
///
/// The delay is sent to `NopeCore` as the drive mode (`DriveMode.timer(_:)`), and kept by the
/// camera for the session only (BUILD-SPEC.md, section 6, item 8): nothing is stored.
struct SelfTimerSheet: View {
    /// The camera model.
    let model: CameraModel

    /// The delay Timer chooses, kept by the camera for the session.
    @Binding var delay: SelfTimerDelay

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Creates the sheet.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - delay: The delay Timer chooses.
    init(model: CameraModel, delay: Binding<SelfTimerDelay>) {
        self.model = model
        self._delay = delay
    }

    /// The form.
    var body: some View {
        NavigationStack {
            NopeForm {
                Section {
                    SettingsChoiceGroup(
                        title: ModeOptionsText.delay, selection: Binding(get: { delay }, set: choose),
                        choices: SelfTimerDelay.allCases
                    ) { delay in
                        Text(verbatim: DriveText.spokenSeconds(delay.seconds))
                    }
                    .accessibilityIdentifier("selfTimer.delay")
                } header: {
                    ModeOptionsText.delay
                } footer: {
                    ModeOptionsText.delayFooter
                }
            }
            .navigationTitle(ModeOptionsText.selfTimerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    DoneButton { dismiss() }
                }
            }
            .sheetHelpButton("sheet.selfTimer")
        }
    }

    /// Chooses a delay: Timer keeps it for the session, and the camera's mode takes it.
    ///
    /// - Parameter newDelay: The delay.
    private func choose(_ newDelay: SelfTimerDelay) {
        // The camera keeps its mode while a countdown or a photo is going, so the delay shown
        // must not change then either.
        guard !model.drive.isBusy else { return }
        delay = newDelay
        let model = model
        Task { await model.send(.drive(.setMode(.timer(newDelay)))) }
    }
}

/// The Burst sheet (issue #225; design 8, string 447), opened from the Burst card or a second tap
/// on the selected Burst word where the lens offers more than one speed: one choice group headed
/// "Speed" with each speed and its explanation. Choosing keeps the sheet open; Done closes it. The
/// speed is the session's (`DriveIntent.setBurstSpeed(_:)`).
struct BurstSheet: View {
    /// The camera model.
    let model: CameraModel

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Creates the sheet.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The form.
    var body: some View {
        NavigationStack {
            NopeForm {
                Section {
                    SettingsChoiceGroup(
                        title: ModeOptionsText.speed, selection: Binding(get: { model.burstSpeed }, set: choose),
                        choices: model.burstSpeeds
                    ) { speed in
                        // One text of two lines, the name over its explanation: as two texts in a
                        // stack, the iPad audit found the explanation drawn outside any element
                        // ("Potentially inaccessible text", iPad Air 11-inch (M4) Simulator, iOS
                        // 27.2). The lines are two whole strings, not parts of a sentence.
                        Text(
                            "\(BurstSpeedText.name(speed))\n\(BurstSpeedText.detail(speed).font(.footnote).foregroundStyle(CameraStyle.secondaryText))",
                            bundle: .module,
                            comment: "A choice in the Burst sheet: the speed's name, such as Fast, over its explanation, such as \"As fast as the camera is ready\", on the next line. Keep the line break.")
                    }
                    .accessibilityIdentifier("burst.speed")
                } header: {
                    ModeOptionsText.speed
                }
            }
            .navigationTitle(ModeOptionsText.burstTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    DoneButton { dismiss() }
                }
            }
            .sheetHelpButton("sheet.burst")
        }
    }

    /// Chooses the speed for this session.
    ///
    /// - Parameter speed: The speed.
    private func choose(_ speed: BurstSpeed) {
        guard !model.drive.isBusy else { return }
        let model = model
        Task { await model.send(.drive(.setBurstSpeed(speed))) }
    }
}

/// The words of the Self-Timer and Burst sheets (design 8, strings 444 to 448). The choices'
/// names are the existing ones (``DriveText/spokenSeconds(_:)``, ``BurstSpeedText``).
@MainActor
enum ModeOptionsText {
    /// "Self-Timer" (string 444), the sheet's title.
    static var selfTimerTitle: Text {
        // Keyed: "Self-Timer" alone is the self-timer pill's VoiceOver name.
        Text(String(localized: "Self-Timer sheet: title", defaultValue: "Self-Timer", bundle: .module, comment: "Title of the sheet with the self-timer's delay, opened from the Timer card."))
    }

    /// "Delay" (string 445), the header of the delay choices.
    static var delay: Text {
        Text(String(localized: "Self-Timer sheet: Delay", defaultValue: "Delay", bundle: .module, comment: "Header of the delay choices in the Self-Timer sheet: 3 or 10 seconds."))
    }

    /// "The delay goes back to 3 seconds when the app is opened again." (string 446).
    static var delayFooter: Text {
        Text("The delay goes back to 3 seconds when the app is opened again.", bundle: .module, comment: "Footer in the Self-Timer sheet: the chosen delay is kept only until the app closes.")
    }

    /// "Burst" (string 447), the sheet's title.
    static var burstTitle: Text {
        // Keyed: "Burst" alone is the drive strip's word.
        Text(String(localized: "Burst sheet: title", defaultValue: "Burst", bundle: .module, comment: "Title of the sheet with the burst speed, opened from the Burst card."))
    }

    /// "Speed" (string 448), the header of the speed choices.
    static var speed: Text {
        Text(String(localized: "Burst sheet: Speed", defaultValue: "Speed", bundle: .module, comment: "Header of the burst speed choices in the Burst sheet: Fast or Slow."))
    }
}

extension View {
    /// Presents a mode's options as design 8 draws them (``ModeOptionsPresentation``).
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - isRegularSize: Whether the camera screen that presents the sheet is a full-size iPad
    ///     window (``CameraLayout/isRegularSize(horizontal:vertical:)``), read by the presenter.
    func modeOptionsPresentation(isNightMode: Bool, isRegularSize: Bool) -> some View {
        modifier(ModeOptionsPresentation(isNightMode: isNightMode, isRegularSize: isRegularSize))
    }
}

/// How the Self-Timer and Burst sheets are presented (design 8): half height on iPhone, a form
/// sheet on iPad, full height at accessibility text sizes; red in night mode, on the page's own
/// background so the picture doesn't show through behind the choices.
///
/// Whether the screen is an iPad window comes from the presenter: the size class read inside the
/// sheet's content was not regular on iPad, so a check made there left a half-height detent,
/// which drew a floating panel about 370 points high over the lower picture (y 550 to 920 in the
/// 1180-point window of the iPad Air 11-inch (M4) Simulator, iOS 27.2) instead of the form sheet.
/// With `[.large]` and form sizing the sheet is the centered form sheet (`ModeOptionsUITests`
/// measures it). The text size is read inside the sheet, so a change of size while it is open
/// (the accessibility audit's Dynamic Type check makes one) moves it to full height too, where
/// its text has room.
struct ModeOptionsPresentation: ViewModifier {
    /// Whether night mode is on.
    let isNightMode: Bool

    /// Whether the presenting camera screen is a full-size iPad window, where the sheet is a
    /// form sheet.
    let isRegularSize: Bool

    /// The text size inside the sheet.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Whether the sheet takes its full height: at accessibility text sizes, and on iPad, where
    /// full height with form sizing is the form sheet.
    private var isFullHeight: Bool {
        dynamicTypeSize.isAccessibilitySize || isRegularSize
    }

    /// Creates the presentation.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - isRegularSize: Whether the presenting screen is a full-size iPad window.
    init(isNightMode: Bool, isRegularSize: Bool) {
        self.isNightMode = isNightMode
        self.isRegularSize = isRegularSize
    }

    /// The sheet's content, presented.
    ///
    /// - Parameter content: The sheet.
    func body(content: Content) -> some View {
        content
            .nightModeStyle(isNightMode)
            .presentationBackground(NopeColor.pageStyle)
            .presentationDetents(isFullHeight ? [.large] : [.medium])
            .presentationSizing(.form)
    }
}
