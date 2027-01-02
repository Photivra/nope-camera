import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Keeps the screen awake and dimmed during an interval series (issue #48) and for Keep
    /// Screen On (issue #97), or `nil` when the app gives none, as in the Lock Screen camera and
    /// previews: then the screen is left alone.
    @Entry public var seriesScreenKeeper: SeriesScreenKeeper?

    /// Whether Settings offers Keep Screen On (issue #97): `true` where the app gives a
    /// `SeriesScreenKeeper`. `false` by default, as in the Lock Screen camera, which leaves the
    /// screen to iOS, and in previews.
    @Entry public var offersKeepScreenOn = false
}

/// Whether a sheet, popover or full-screen cover opened by the ready camera is over it, passed up
/// to ``SeriesScreen``: Keep Screen On is used only while the camera screen is in front.
struct CameraCoveredPreference: PreferenceKey {
    /// No cover.
    static let defaultValue = false

    /// Creates the key. It holds no state.
    init() {}

    /// Any cover.
    ///
    /// - Parameters:
    ///   - value: The value so far.
    ///   - nextValue: The next view's value.
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// The camera screen's ties to its own lifetime: the screen stays awake and dimmed while an
/// interval series runs, and while Keep Screen On is used (`SeriesScreenKeeper`), and a
/// countdown or burst stops when the camera screen goes away (AGENTS.md, "Battery").
///
/// While the screen is dimmed, a "Brighten Screen" button covers it: any tap brightens the
/// screen and does nothing else, and VoiceOver hears the change. The modifier tells the keeper
/// the conditions of Keep Screen On (`docs/design/keep-screen-on.md`, section 3) and each change
/// the person makes or photo taken (`CameraModel.activityCount`); the app reports touches and
/// VoiceOver focus changes itself.
struct SeriesScreen: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// The person's settings: night mode, so the Brighten Screen button is red on black too,
    /// and Keep Screen On.
    let settings: NopeSettings

    /// Whether the camera screen opened Settings over the camera.
    let showsSettings: Bool

    /// The keeper the app gives, or `nil`.
    @Environment(\.seriesScreenKeeper) private var keeper

    /// Whether the app is in the foreground, and active
    /// (``SwiftUICore/EnvironmentValues/sceneActivity``; the Lock Screen camera counts as active).
    @Environment(\.sceneActivity) private var sceneActivity

    /// Whether the ready camera has a sheet of its own open.
    @State private var isCoveredByCamera = false

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - showsSettings: Whether Settings is open over the camera.
    init(model: CameraModel, settings: NopeSettings, showsSettings: Bool) {
        self.model = model
        self.settings = settings
        self.showsSettings = showsSettings
    }

    /// Whether an interval series, the astro helper's frames (issue #60) or a focus bracket run
    /// (`CameraModel.keepsScreenForSeries`): a run of long or many frames outlasts the auto-lock.
    private var isSeriesRunning: Bool {
        model.keepsScreenForSeries
    }

    /// Keep Screen On's conditions now.
    private var keepScreenOn: KeepScreenOnConditions {
        KeepScreenOnConditions(
            isSwitchOn: settings.keepsScreenOn, isActive: sceneActivity == .active,
            isCameraInFront: !showsSettings && !isCoveredByCamera, isCameraRunning: model.sessionStatus == .running,
            isCameraPausedWhileIdle: model.sessionStatus == .pausedWhileIdle,
            isBatteryLow: model.deviceStatus.batteryWarning != nil,
            isLowPowerMode: model.deviceStatus.battery?.isLowPowerMode == true, dimAfter: settings.dimAfter,
            heatLevel: model.heatLevel)
    }

    /// The content with the dimming button over it.
    ///
    /// - Parameter content: The camera screen.
    func body(content: Content) -> some View {
        content
            .onPreferenceChange(CameraCoveredPreference.self) { isCoveredByCamera = $0 }
            .overlayPreferenceValue(ModeCardBounds.self) { card in
                ZStack {
                    if let keeper, keeper.isDimmed {
                        BrightenScreenButton(card: card) { keeper.brighten() }
                            .nightModeStyle(settings.isNightModeOn)
                            .transition(.opacity)
                    }
                }
                // The cover fades out once the screen is brightened, but no longer takes touches:
                // a tap during the fade reaches the camera, such as the card's Stop.
                .allowsHitTesting(keeper?.isDimmed == true)
            }
            .animation(NopeMotion.fade, value: keeper?.isDimmed)
            .onChange(of: isSeriesRunning, initial: true) { update() }
            .onChange(of: model.keepsScreenForRecording, initial: true) { update() }
            .onChange(of: sceneActivity) { update() }
            .onChange(of: keepScreenOn) { update() }
            .onChange(of: model.activityCount) { keeper?.noteActivity() }
            // Keep Screen On holds the camera live until the screen dims, then pauses it (#260).
            .onChange(of: keeper?.idleHold ?? .none, initial: true) { _, hold in
                Task { await model.send(.setKeepScreenOnHold(hold)) }
            }
            .onChange(of: keeper?.isDimmed) { _, isDimmed in
                guard let isDimmed else { return }
                Self.announce(
                    isDimmed
                        ? String(localized: "Screen dimmed to save battery. Tap to brighten it.", bundle: .module, comment: "Shown over the dimmed screen, and announced to VoiceOver, when interval shooting starts, or after a while without a touch with Keep Screen On, and the app dims the screen to save battery.")
                        : String(localized: "Screen brightness restored.", bundle: .module, comment: "Announced to VoiceOver when the app puts the screen's brightness back, after interval shooting, Keep Screen On's dimming or a tap."))
            }
            .onDisappear {
                keeper?.update(isSeriesRunning: false, isInForeground: false)
                Task {
                    await model.send(.drive(.cancelTimer))
                    await model.send(.drive(.stopBurst))
                    await model.send(.astro(.stop))
                }
            }
    }

    /// Tells the keeper whether a series or a recording runs in the foreground, and Keep Screen On's
    /// conditions.
    private func update() {
        keeper?.update(
            isSeriesRunning: isSeriesRunning, isRecording: model.keepsScreenForRecording,
            isInForeground: sceneActivity != .background, keepScreenOn: keepScreenOn)
    }

    /// Posts a VoiceOver announcement.
    ///
    /// - Parameter message: What to say.
    private static func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}

/// Covers the dimmed screen: a tap anywhere brightens it, and a visible Brighten Screen button in
/// the middle says what happened and does the same, so the dimming never depends on a gesture.
/// Where the middle would put it over the running mode card, as on the closed iPhone Duo, it sits
/// above the card instead (issue #415).
struct BrightenScreenButton: View {
    /// The mode card's place, or `nil` without one.
    let card: Anchor<CGRect>?

    /// Brightens the screen.
    let action: () -> Void

    /// The message's size, in points.
    @State private var messageSize = CGSize.zero

    /// Creates the cover.
    ///
    /// - Parameters:
    ///   - card: The mode card's place, or `nil` without one.
    ///   - action: Brightens the screen.
    init(card: Anchor<CGRect>?, action: @escaping () -> Void) {
        self.card = card
        self.action = action
    }

    /// How far the message moves from the middle of the screen to stay clear of the mode card, in
    /// points: 0 where they don't meet, otherwise up until 8 points (``NopeSpace/xs``) are between
    /// them, but no higher than 16 points (``NopeSpace/m``) from the top.
    ///
    /// - Parameters:
    ///   - message: The message's size, in points.
    ///   - area: The screen's size inside its safe area, in points.
    ///   - card: The card's frame in that area, or `nil` without one.
    /// - Returns: The offset, 0 or negative.
    static func messageOffset(message: CGSize, area: CGSize, card: CGRect?) -> CGFloat {
        let centered = CGRect(
            x: (area.width - message.width) / 2, y: (area.height - message.height) / 2, width: message.width,
            height: message.height)
        guard let card, centered.insetBy(dx: 0, dy: -NopeSpace.xs).intersects(card) else { return 0 }
        let clear = card.minY - NopeSpace.xs - message.height
        return min(max(clear, NopeSpace.m) - centered.minY, 0)
    }

    /// The tap area and the button, in the screen's safe area.
    var body: some View {
        GeometryReader { proxy in
            cover(offset: Self.messageOffset(message: messageSize, area: proxy.size, card: card.map { proxy[$0] }))
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    /// The tap area and the button.
    ///
    /// - Parameter offset: How far the message is from the middle, in points.
    private func cover(offset: CGFloat) -> some View {
        ZStack {
            // Nearly clear, so the series' progress stays visible, but hit-testable. The button
            // below is the accessible way to do the same.
            NopeColor.hitArea
                .contentShape(.rect)
                .onTapGesture(perform: action)
                .accessibilityHidden(true)
                .ignoresSafeArea()
            Button(action: action) {
                // The sentence, as the design shows it (docs/design/drive.html, "Interval, screen
                // dimmed"), and the button's name under it, so the name Voice Control and
                // VoiceOver use is on screen too (WCAG 2.5.3, label in name).
                VStack(spacing: NopeSpace.xxs) {
                    Text("Screen dimmed to save battery. Tap to brighten it.", bundle: .module, comment: "Shown over the dimmed screen, and announced to VoiceOver, when interval shooting starts, or after a while without a touch with Keep Screen On, and the app dims the screen to save battery.")
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Brighten Screen", bundle: .module, comment: "VoiceOver and Voice Control name of the button that covers the dimmed screen during interval shooting or with Keep Screen On; it restores the brightness.")
                        .font(NopeFont.status)
                }
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(NopeColor.label)
                .padding(NopeSpace.m)
                .frame(minHeight: NopeSize.minTarget)
                .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.large))
                .contentShape(.rect)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { messageSize = $0 }
            }
            .buttonStyle(.plain)
            .padding(NopeSpace.m)
            .offset(y: offset)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Brighten Screen", bundle: .module, comment: "VoiceOver and Voice Control name of the button that covers the dimmed screen during interval shooting or with Keep Screen On; it restores the brightness."))
            .accessibilityValue(Text("Screen dimmed to save battery. Tap to brighten it.", bundle: .module, comment: "Shown over the dimmed screen, and announced to VoiceOver, when interval shooting starts, or after a while without a touch with Keep Screen On, and the app dims the screen to save battery."))
            .accessibilityAddTraits(.isButton)
        }
    }
}

extension View {
    /// Keeps the screen awake and dimmed during an interval series and for Keep Screen On, and
    /// stops a countdown or burst when the camera screen goes away (``SeriesScreen``).
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - showsSettings: Whether Settings is open over the camera.
    func seriesScreen(_ model: CameraModel, settings: NopeSettings, showsSettings: Bool) -> some View {
        modifier(SeriesScreen(model: model, settings: settings, showsSettings: showsSettings))
    }
}
