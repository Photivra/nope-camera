import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Where the level's gravity readings come from, or `nil` to hide the level. The app target
    /// sets it to a Core Motion source; `NopeUI` doesn't import Core Motion.
    @Entry public var cameraGravitySource: (any GravitySource)?

    /// The side of the gray card box as a part of each side of the picture, 0 to 1, or `nil` to
    /// draw no box (issue #418). The app target sets it from its configuration
    /// (`ViewfinderConfig.whiteBalanceBoxSide`); `NopeUI` holds no value of its own.
    @Entry public var whiteBalanceBoxSide: Double?

    /// The safe area's part of the picture's width and height, above 0 and up to 1, or `nil` to draw
    /// none. The app target sets it from its configuration (`ViewfinderConfig.safeAreaShare`);
    /// `NopeUI` holds no value of its own.
    @Entry public var safeAreaShare: Double?

    /// Whether a sheet, popover or full-screen cover is over the camera (Settings, Format,
    /// What's in This Photo, Compare, Presets and the others), so the level's tap is held back.
    /// The camera screen sets it; `false` by default.
    @Entry var cameraIsCovered = false
}

/// The guides drawn over the viewfinder, the grid, the level, a video's frame guide and the gray card box, and the live analysis that
/// the aids show. The histogram, the live camera readout, the zebra line (``LiveAidsPanel``) and
/// the false-color legend (``FalseColorLegend``) are laid out with everything else over the
/// picture by ``PictureOverlay``, so they never lie on another part (docs/design/BUILD-SPEC.md,
/// 3.1); the guides lie under everything.
///
/// Everything here is on screen only and never written to the photo (issues #40, #47, #51 and
/// #52). Nothing takes touches, so the viewfinder's own gestures still work. In clean view each stays
/// only where the person keeps it (``NopeSettings/cleanViewTools``; issue #447); the gray card box shows
/// whenever its card is measured.
///
/// It tells the model what the live analysis must measure and whether the readout is on, as
/// the options and the screen change; both are turned off when the last copy of the overlays
/// goes away (a layout change can replace them with a new copy; AGENTS.md, "Battery").
struct ViewfinderOverlays: View {
    /// The camera model.
    let model: CameraModel

    /// The person's settings.
    let settings: NopeSettings

    /// Which way a recording lies, which the frame guide follows.
    let recordedOrientation: RecordedOrientation

    /// Where the level's readings come from, or `nil` without motion sensors.
    @Environment(\.cameraGravitySource) private var gravitySource

    /// The gray card box's side, or `nil` for no box.
    @Environment(\.whiteBalanceBoxSide) private var whiteBalanceBoxSide

    /// The safe area's part of the picture, or `nil` for none.
    @Environment(\.safeAreaShare) private var safeAreaShare

    /// Whether a sheet is over the camera, which holds the level's tap back.
    @Environment(\.cameraIsCovered) private var isCovered

    /// Whether the app is active, which the level's tap needs
    /// (``SwiftUICore/EnvironmentValues/sceneActivity``; the Lock Screen camera counts as active).
    @Environment(\.sceneActivity) private var sceneActivity

    /// The level.
    @State private var level = LevelModel()

    /// Creates the overlays.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    ///   - recordedOrientation: Which way a recording lies. The camera screen keeps it, so a layout
    ///     change, which replaces these overlays, doesn't lose it while recording.
    init(model: CameraModel, settings: NopeSettings, recordedOrientation: RecordedOrientation) {
        self.model = model
        self.settings = settings
        self.recordedOrientation = recordedOrientation
    }

    /// The overlay options.
    private var options: OverlayOptions { settings.overlays }

    /// The groups of tools that show now: both, or in clean view what the person keeps in this mode.
    private var shown: CleanViewTools.Groups { model.shownTools(keeping: settings.cleanViewTools) }

    /// What the live analysis must measure now.
    private var needs: LiveAnalysisNeeds {
        guard model.live.isSupported, model.sessionStatus == .running else { return [] }
        var needs = LiveAnalysisNeeds.needed(for: options, showing: shown)
        // Focus peaking shows while an end of a focus bracket's range is set, whatever its
        // switch says (docs/design/BRACKETING.md, section 5).
        if model.bracketing.rangeEditing != nil { needs.insert(.focusPeaking) }
        return needs
    }

    /// Whether the live readout is shown: on, supported, and not hidden with the controls.
    private var showsStats: Bool {
        options.showsLiveReadout && shown.contains(.scopes) && model.live.isSupported && model.sessionStatus == .running
    }

    /// Whether the level's tap is held back: by the camera (`CameraModel.holdsBackLevelTap`),
    /// a sheet over the camera, or the app not being active (docs/design/level-haptic.md,
    /// section 4).
    private var holdsBackLevelTap: Bool {
        model.holdsBackLevelTap || isCovered || sceneActivity != .active
    }

    /// The overlays.
    var body: some View {
        ZStack {
            // Drawn shapes only, so nothing here is an accessibility element. (Marking them
            // hidden made SwiftUI expose an unlabeled element instead.) The clear layer keeps the
            // overlays the picture's size when no guide is on.
            Color.clear
            let showsGuides = shown.contains(.guides)
            if showsGuides, let dimensions = model.videoDimensions, settings.video.frameGuide != .off || settings.video.showsSafeArea {
                FrameGuideLayer(
                    guide: settings.video.frameGuide, dimensions: dimensions, orientation: recordedOrientation,
                    safeAreaShare: settings.video.showsSafeArea ? safeAreaShare : nil)
            }
            if showsGuides, options.showsGrid {
                GridOverlay(style: options.gridStyle)
                    .modifier(VideoPictureArea(dimensions: model.videoDimensions))
                    .allowsHitTesting(false)
            }
            if model.manual.whiteBalanceMeasurement == .aiming, let whiteBalanceBoxSide {
                // The box to fill with a gray card (issue #418). The White Balance dial says what to
                // do with it, so the box itself is a shape only.
                FrameGuideOverlay(place: WhiteBalanceMeasureText.box(side: whiteBalanceBoxSide))
                    .modifier(VideoPictureArea(dimensions: model.videoDimensions))
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
            if showsGuides, options.showsLevel, let gravitySource {
                LevelOverlay(state: level.state, holdsBackTap: holdsBackLevelTap)
                    .allowsHitTesting(false)
                    .task { await level.run(gravitySource) }
            }
        }
        .onAppear { model.live.interfaceDidAppear() }
        .onChange(of: options.zebraLevel, initial: true) { _, level in model.live.setZebraLevel(level) }
        .onChange(of: options.focusPeakingColor, initial: true) { _, color in
            model.live.setFocusPeaking(color: color, strength: options.focusPeakingStrength)
        }
        .onChange(of: options.focusPeakingStrength) { _, strength in
            model.live.setFocusPeaking(color: options.focusPeakingColor, strength: strength)
        }
        .task(id: needs) { await model.live.setNeeds(needs) }
        .task(id: showsStats) { await model.live.setShowsStats(showsStats) }
        // Stops the aids only when no copy of the overlays is left: a layout change replaces
        // them with a new copy, which has already asked for what it shows.
        .onDisappear { Task { await model.live.interfaceDidDisappear() } }
    }
}

/// Focus peaking over the live picture, while the live analysis measures it, above zebras or
/// false color (``ExposureAidsLayer``; docs/design/release-1.1-final.md, 12.2). The camera puts
/// it on the picture itself, under the focus magnifier's enlargement, so the highlight stays on
/// the edges it marks.
struct FocusPeakingLayer: View {
    /// The camera model.
    let model: CameraModel

    /// Creates the layer.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// Zebras or false color, and the highlight over them, or nothing.
    var body: some View {
        ZStack {
            ExposureAidsLayer(model: model)
            if model.live.needs.contains(.focusPeaking), let map = model.live.analysis?.focusPeaking {
                FocusPeakingOverlay(map: map, color: model.live.focusPeakingColor, strength: model.live.focusPeakingStrength)
                    .allowsHitTesting(false)
            }
        }
        .modifier(VideoPictureArea(dimensions: model.videoDimensions))
    }
}

/// The grid: thin white lines with a dark outline, so they show over any scene (issue #40).
struct GridOverlay: View {
    /// The style.
    let style: GridStyle

    /// The width of the white line, in points.
    static let lineWidth: CGFloat = 1

    /// The width of the dark outline under it, in points.
    static let outlineWidth: CGFloat = 2.5

    /// Creates the grid.
    ///
    /// - Parameter style: The style.
    init(style: GridStyle) {
        self.style = style
    }

    /// The strength of the marks on the picture.
    @MarkStrength(.grid) private var strength

    /// The lines: a dark outline under a white line, drawn as shapes (not a canvas), so they
    /// add nothing to the accessibility tree.
    var body: some View {
        let shape = GridShape(style: style)
        // The line and its edge fade each on its own: a view's opacity would put them in a group.
        shape.stroke(NopeColor.pictureGuide.opacity(0.9 * strength), lineWidth: Self.lineWidth)
            .background(shape.stroke(NopeColor.pictureGuideEdge.opacity(0.6 * strength), lineWidth: Self.outlineWidth))
    }

    /// The grid's lines at a size.
    ///
    /// - Parameters:
    ///   - style: The style.
    ///   - size: The picture's size.
    nonisolated static func path(style: GridStyle, in size: CGSize) -> Path {
        let point = { (guide: GuidePoint) in CGPoint(x: guide.x * size.width, y: guide.y * size.height) }
        var path = Path()
        let aspectRatio = size.height > 0 ? size.width / size.height : 1
        for line in GridGeometry.lines(for: style, aspectRatio: aspectRatio) {
            path.move(to: point(line.start))
            path.addLine(to: point(line.end))
        }
        return path
    }
}

/// The grid's lines as a shape.
struct GridShape: Shape {
    /// The style.
    let style: GridStyle

    /// Creates the shape.
    ///
    /// - Parameter style: The style.
    init(style: GridStyle) {
        self.style = style
    }

    /// The lines in a rectangle.
    ///
    /// - Parameter rect: The picture's rectangle.
    func path(in rect: CGRect) -> Path {
        GridOverlay.path(style: style, in: rect.size)
            .offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// Focus peaking: the in-focus cells of the live preview filled in the person's color. Magenta, the
/// default, stands out over most scenes and isn't one of the camera's teal, amber or white meanings.
struct FocusPeakingOverlay: View {
    /// The map of in-focus cells.
    let map: FocusPeakingMap

    /// The person's color.
    let color: FocusPeakingColor

    /// How readily an edge is marked.
    let strength: FocusPeakingStrength

    /// Whether Night Mode is on: the marks are red then, whatever the color.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the overlay.
    ///
    /// - Parameters:
    ///   - map: The map of in-focus cells.
    ///   - color: The person's color.
    ///   - strength: How readily an edge is marked.
    init(map: FocusPeakingMap, color: FocusPeakingColor, strength: FocusPeakingStrength) {
        self.map = map
        self.color = color
        self.strength = strength
    }

    /// The strength of the marks on the picture.
    @MarkStrength(.focusPeaking) private var markStrength

    /// The highlighted cells, drawn as a shape so they add nothing to the accessibility tree.
    var body: some View {
        PeakingShape(map: map, strength: strength)
            .fill(NopeColor.peaking(FocusPeakingText.drawn(color, isNightMode: isNightMode)).opacity(0.75 * markStrength))
    }
}

/// The in-focus cells of a focus peaking map as a shape.
struct PeakingShape: Shape {
    /// The map.
    let map: FocusPeakingMap

    /// How readily an edge is marked.
    let strength: FocusPeakingStrength

    /// Creates the shape.
    ///
    /// - Parameters:
    ///   - map: The map.
    ///   - strength: How readily an edge is marked.
    init(map: FocusPeakingMap, strength: FocusPeakingStrength) {
        self.map = map
        self.strength = strength
    }

    /// One rectangle per in-focus cell.
    ///
    /// - Parameter rect: The picture's rectangle.
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard map.width > 0, map.height > 0 else { return path }
        let cell = CGSize(width: rect.width / CGFloat(map.width), height: rect.height / CGFloat(map.height))
        for (index, inFocus) in map.cells(at: strength).enumerated() where inFocus {
            let origin = CGPoint(
                x: rect.minX + CGFloat(index % map.width) * cell.width, y: rect.minY + CGFloat(index / map.width) * cell.height)
            path.addRect(CGRect(origin: origin, size: cell))
        }
        return path
    }
}

/// The level (issues #40 and #152): a horizon bar that stays on the real horizon and turns solid
/// and thicker when the device is level, or, when the device points straight down or straight
/// up, a two-axis level whose inner circle fills when level. The up level is the top-down
/// level's figure; its angles are measured so the circle moves the way the tilt looks on the
/// screen from below (`LevelState.pointingUp`).
///
/// A tap (``NopeHaptic/levelReached``) marks the moment it becomes level, and VoiceOver says
/// "Level" (or "Pointing straight down, level", or "Pointing straight up, level") at the same
/// moment, at low priority. When they
/// play is decided by `LevelTapRule` in `NopeCore`; this view only plays them. VoiceOver also
/// reads the state on request, as the element's value; the tilt isn't announced as it changes,
/// and nothing is announced on leaving level.
struct LevelOverlay: View {
    /// What the level shows, or `nil` before the first reading.
    let state: LevelState?

    /// Whether the tap and its announcement are held back now.
    let holdsBackTap: Bool

    /// Decides when to tap. It starts again whenever the level appears.
    @State private var tapRule = LevelTapRule()

    /// The number of taps played, the haptic's trigger.
    @State private var taps = 0

    /// The horizon bar's length, as a share of the picture's shorter side.
    static let barShare = 0.45

    /// How far the top-down level's inner circle moves per degree of tilt, in points.
    static let pointsPerDegree: CGFloat = 3

    /// The farthest the inner circle moves, in points.
    static let maximumOffset: CGFloat = 60

    /// The strength of the marks on the picture.
    @MarkStrength(.level) private var strength

    /// Creates the level.
    ///
    /// - Parameters:
    ///   - state: What the level shows, or `nil` before the first reading.
    ///   - holdsBackTap: Whether the tap and its announcement are held back now.
    init(state: LevelState?, holdsBackTap: Bool) {
        self.state = state
        self.holdsBackTap = holdsBackTap
    }

    /// The level.
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                switch state {
                case .horizon(let rotation, _, let isLevel):
                    horizon(length: min(proxy.size.width, proxy.size.height) * Self.barShare, rotation: rotation, isLevel: isLevel)
                case .flat(let pitch, let roll, let isLevel), .pointingUp(let pitch, let roll, let isLevel):
                    twoAxis(pitch: pitch, roll: roll, isLevel: isLevel)
                case nil:
                    EmptyView()
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Level", bundle: .module, comment: "Name of the horizon level shown over the viewfinder, and of its switch."))
        .accessibilityValue(LevelText.description(of: state))
        // VoiceOver reads it; touches go to the viewfinder under it.
        .accessibilityRespondsToUserInteraction(false)
        .onChange(of: state) { _, state in
            guard tapRule.update(state, at: .now, isHeldBack: holdsBackTap), let state else { return }
            taps += 1
            LevelText.announceReached(state)
        }
        .sensoryFeedback(NopeHaptic.levelReached, trigger: taps)
    }

    /// The horizon bar, with short fixed marks on either side to show the tilt against.
    ///
    /// - Parameters:
    ///   - length: The bar's length, in points.
    ///   - rotation: How far the device is turned clockwise, in degrees.
    ///   - isLevel: Whether the device is level.
    private func horizon(length: CGFloat, rotation: Double, isLevel: Bool) -> some View {
        ZStack {
            // The fixed marks follow the nearest upright or sideways position.
            HStack(spacing: length) {
                mark
                mark
            }
            .rotationEffect(.degrees(-90 * (rotation / 90).rounded()))
            Capsule()
                .fill(NopeColor.pictureGuide)
                .frame(width: length, height: isLevel ? 4 : 2)
                .overlay(Capsule().stroke(NopeColor.pictureGuideEdge.opacity(0.6), lineWidth: 1))
                .opacity((isLevel ? 1 : 0.8) * strength)
                .rotationEffect(.degrees(-rotation))
        }
    }

    /// A short fixed mark beside the horizon bar.
    private var mark: some View {
        Rectangle()
            .fill(NopeColor.pictureGuide.opacity(strength))
            .frame(width: 16, height: 2)
            .overlay(Rectangle().stroke(NopeColor.pictureGuideEdge.opacity(0.6 * strength), lineWidth: 1))
    }

    /// The top-down and the up level: a fixed ring, and an inner circle that moves toward the
    /// side tipped toward the person (the raised side pointing down; the lowered side, toward
    /// the person below, pointing up).
    ///
    /// - Parameters:
    ///   - pitch: How far the top edge is tipped toward the person, in degrees.
    ///   - roll: How far the right edge is tipped toward the person, in degrees.
    ///   - isLevel: Whether the device is level.
    private func twoAxis(pitch: Double, roll: Double, isLevel: Bool) -> some View {
        let offset = CGSize(
            width: max(min(CGFloat(roll) * Self.pointsPerDegree, Self.maximumOffset), -Self.maximumOffset),
            height: max(min(CGFloat(-pitch) * Self.pointsPerDegree, Self.maximumOffset), -Self.maximumOffset))
        return ZStack {
            Circle()
                .stroke(NopeColor.pictureGuide.opacity(strength), lineWidth: 2)
                .background(Circle().stroke(NopeColor.pictureGuideEdge.opacity(0.6 * strength), lineWidth: 4))
                .frame(width: 48, height: 48)
            Circle()
                .fill(isLevel ? NopeColor.pictureGuide.opacity(strength) : Color.clear)
                .overlay(Circle().stroke(NopeColor.pictureGuide.opacity(strength), lineWidth: 2))
                .background(Circle().stroke(NopeColor.pictureGuideEdge.opacity(0.6 * strength), lineWidth: 4))
                .frame(width: 24, height: 24)
                .offset(offset)
        }
    }
}

/// The level's words for VoiceOver.
enum LevelText {
    /// The level's state in words, such as "Tilted 3° clockwise" or "Level".
    ///
    /// - Parameter state: The state, or `nil` before the first reading.
    static func description(of state: LevelState?) -> Text {
        switch state {
        case nil:
            return Text(verbatim: "")
        case .horizon(_, let tilt, let isLevel):
            if isLevel {
                return Text("Level", bundle: .module, comment: "Name of the horizon level shown over the viewfinder, and of its switch.")
            }
            let degrees = degreesText(abs(tilt))
            if tilt > 0 {
                return Text("Tilted \(degrees) clockwise", bundle: .module, comment: "VoiceOver value of the horizon level: how far the device is turned clockwise from level. The value is an angle such as 3°.")
            }
            return Text("Tilted \(degrees) counterclockwise", bundle: .module, comment: "VoiceOver value of the horizon level: how far the device is turned counterclockwise from level. The value is an angle such as 3°.")
        case .flat(_, _, let isLevel):
            if isLevel {
                return Text("Pointing straight down, level", bundle: .module, comment: "VoiceOver value of the top-down level when the device points straight down and is level.")
            }
            return Text("Pointing down, not level", bundle: .module, comment: "VoiceOver value of the top-down level when the device points down but is tilted.")
        case .pointingUp(_, _, let isLevel):
            if isLevel {
                return Text("Pointing straight up, level", bundle: .module, comment: "VoiceOver value of the up level when the device points straight up, at a ceiling or the sky, and is level. Also announced at the moment it becomes level.")
            }
            return Text("Pointing up, not level", bundle: .module, comment: "VoiceOver value of the up level when the device points up, at a ceiling or the sky, but is tilted.")
        }
    }

    /// Says "Level", or "Pointing straight down, level" for the top-down level, or "Pointing
    /// straight up, level" for the up level, to VoiceOver as the level becomes level. Queued at
    /// low priority, so it never interrupts a capture result, a countdown second or a warning.
    ///
    /// - Parameter state: The level state that was just reached.
    static func announceReached(_ state: LevelState) {
        AccessibilityNotification.Announcement(announcement(for: state)).post()
    }

    /// The words said as the level becomes level, the same as the level's value at that moment,
    /// at low priority.
    ///
    /// - Parameter state: The level state that was just reached.
    /// - Returns: The announcement.
    static func announcement(for state: LevelState) -> AttributedString {
        var announcement: AttributedString
        switch state {
        case .flat:
            announcement = AttributedString(localized: "Pointing straight down, level", bundle: .module, comment: "VoiceOver value of the top-down level when the device points straight down and is level.")
        case .pointingUp:
            announcement = AttributedString(localized: "Pointing straight up, level", bundle: .module, comment: "VoiceOver value of the up level when the device points straight up, at a ceiling or the sky, and is level. Also announced at the moment it becomes level.")
        case .horizon:
            announcement = AttributedString(localized: "Level", bundle: .module, comment: "Name of the horizon level shown over the viewfinder, and of its switch.")
        }
        announcement.accessibilitySpeechAnnouncementPriority = .low
        return announcement
    }

    /// An angle in whole degrees, such as "3°".
    ///
    /// - Parameter degrees: The angle.
    static func degreesText(_ degrees: Double) -> String {
        Measurement(value: degrees.rounded(), unit: UnitAngle.degrees)
            .formatted(.measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(0))))
    }
}
