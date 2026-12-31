import NopeCore
import SwiftUI

// The design tokens of release 1.0.0 (direction B, "Reach"): every spacing, radius, size, type
// style, color, material, animation and haptic the interface uses. Each name maps one to one to
// a row of docs/design/tokens.md, which docs/design/design-system.html draws; the unit tests read
// tokens.md and fail when a name or value differs. Views use these constants instead of literals
// (docs/design/BUILD-SPEC.md, section 1, "Tokens only").
//
// This file imports SwiftUI and NopeCore and uses nothing else from NopeUI but the themes
// (`NopeTheme`, Logic/NopeTheme.swift), so a target that doesn't link NopeUI (the widget
// extension, the Apple Watch app) can compile it too, with Logic/NopeTheme.swift beside it; each
// of them links NopeCore. Color values are written only here and in Logic/NopeTheme.swift
// (scripts/check-architecture.sh, "Color literals").

/// The spacing scale, in points: one scale on a 4-point grid (docs/design/tokens.md, "Spacing").
///
/// Use it for padding and stack spacing. The 0.3.0 values map to it as 2 → 4, 6 → 8, 9 → 8,
/// 10 → 12 and 20 → 24.
///
/// ```swift
/// HStack(spacing: NopeSpace.xs) { … }
///     .padding(.horizontal, NopeSpace.m)
/// ```
enum NopeSpace {
    /// 4 points: the gap between a symbol and its text in a pill, inside the lens group, and
    /// between the parts of a manual control's line.
    static let xxs: CGFloat = 4

    /// 8 points: the gap between controls and between tiles, the inset of items from the
    /// picture's edge, and the gap between pills and capsules.
    static let xs: CGFloat = 8

    /// 12 points: the inner padding of pills and small capsules, and of dials.
    static let s: CGFloat = 12

    /// 16 points: the screen margin, panel padding and capsule padding.
    static let m: CGFloat = 16

    /// 24 points: the spacing between sections, and the gaps of the column layout.
    static let l: CGFloat = 24

    /// 32 points: the side margin of the shutter row.
    static let xl: CGFloat = 32

    /// 48 points: large separations on the first-run and message screens.
    static let xxl: CGFloat = 48

    /// Every spacing token with its name in docs/design/tokens.md, smallest first, for the tests
    /// and the button gallery.
    static var all: [(name: String, value: CGFloat)] {
        [("xxs", xxs), ("xs", xs), ("s", s), ("m", m), ("l", l), ("xl", xl), ("xxl", xxl)]
    }

    /// 4 points: between a Settings row's title line, its value when stacked, its explanation
    /// and its notes (issue #220; docs/design/release-1.1-final.md, section 4).
    static let rowLines: CGFloat = 4

    /// 16 points: the least space between a Settings row's title and its value on one line
    /// (issue #220; release-1.1-final.md, section 4).
    static let rowTitleToValue: CGFloat = 16

    /// 64 points: the space the iPad Settings panel leaves on each side of the window at the
    /// accessibility text sizes (issue #220; release-1.1-final.md, section 4).
    static let panelMargin: CGFloat = 64

    /// 2 points: between the two lines of a lens item that reads "1×" over "No RAW", and of the
    /// pinch label (issue #219; release-1.1-final.md, section 2). Off the 4-point grid on
    /// purpose: a 36-point item holds a 15-point and a 13-point line with 3 points above and
    /// below.
    static let lensLines: CGFloat = 2

    /// 4 points: the least space between the "No RAW" text's frame, or the struck "RAW" that
    /// stands for it, and the lens item's outline on each side (issue #266; docs/design/release-1.2.md,
    /// section 2.1). Upright the two-line item grows from 36 to about 39 points to keep it, inside
    /// the 44-point row.
    static let noRAWInset: CGFloat = 4

    /// The spacings named for one use, each equal to or derived from the scale, that aren't rows
    /// of the scale's table in docs/design/tokens.md: they are listed under the table there.
    static var additional: [(name: String, value: CGFloat)] {
        [
            ("rowLines", rowLines), ("rowTitleToValue", rowTitleToValue), ("panelMargin", panelMargin), ("lensLines", lensLines),
            ("noRAWInset", noRAWInset),
        ]
    }
}

/// The corner radii, in points: two radii and the capsule (docs/design/tokens.md, "Radii").
///
/// Buttons, pills, chips, the lens group and drive words use `Capsule()` and need no value.
/// System sheets, forms, menus and alerts keep the system's radii. The 0.3.0 radii map as
/// 8, 10 and 12 → 12, and 20 → 24.
enum NopeRadius {
    /// 12 points: tiles, readouts, the thumbnail, hints and the magnifier.
    static let small: CGFloat = 12

    /// 24 points: the Q panel, mode cards, dials, the failure banner and pause messages.
    static let large: CGFloat = 24

    /// Every radius token with its name in docs/design/tokens.md, for the tests and the gallery.
    static var all: [(name: String, value: CGFloat)] {
        [("small", small), ("large", large)]
    }

    /// 10 points, continuous: the corners of a lens item with two lines, "1×" over "No RAW", so
    /// the second line isn't inside a capsule's curve (issue #219; release-1.1-final.md, section 2).
    static let lensItemTwoLine: CGFloat = 10

    /// The radii named for one use that aren't rows of the table in docs/design/tokens.md: they
    /// are listed under the table there.
    static var additional: [(name: String, value: CGFloat)] {
        [("lensItemTwoLine", lensItemTwoLine)]
    }
}

/// Sizes and hit targets, in points (docs/design/tokens.md, "Sizes").
///
/// Every control's hit target is at least ``minTarget`` (44 × 44 points, AGENTS.md "Touch
/// targets"), with ``targetGap`` between targets. A control drawn smaller (a 28-point pill, a
/// 36-point capsule, a 32-point drive word) extends its target with `nopeHitTarget()`.
enum NopeSize {
    /// 44 points: the smallest hit target of any control (Apple Human Interface Guidelines,
    /// "Accessibility"; WCAG 2.2, 2.5.8).
    static let minTarget: CGFloat = 44

    /// 8 points: the smallest gap between two targets; 4 points (``NopeSpace/xxs``) inside the
    /// lens group.
    static let targetGap: CGFloat = 8

    /// 76 points: the diameter of Take Photo.
    static let shutter: CGFloat = 76

    /// 4 points: the width of the shutter's ring.
    static let shutterRing: CGFloat = 4

    /// 60 points: the diameter of the shutter's disc, inside the ring.
    static let shutterDisc: CGFloat = 60

    /// 50 points: the disc while the shutter is held in burst mode (docs/design/BURST.md, 5.3).
    static let shutterDiscHeld: CGFloat = 50

    /// 52 points: the Q button.
    static let quick: CGFloat = 52

    /// 52 points: Last Photo, and Close in the Last Photo viewer, in its place.
    static let thumbnail: CGFloat = 52

    /// 160 points: the largest side of the thumbnail in the Last Photo viewer when the preview is
    /// released (docs/design/BUILD-SPEC.md, 3.14).
    static let viewerFallback: CGFloat = 160

    /// 48 points: the photo button while recording (docs/design/release-1.3-ux.md, F7).
    static let photoWhileRecording: CGFloat = 48

    /// 2.5 points: the ring of the photo button while recording: ``shutterRing`` at its size.
    static let smallShutterRing: CGFloat = 2.5

    /// 38 points: the disc of the photo button while recording: ``shutterDisc`` at its size.
    static let smallShutterDisc: CGFloat = 38

    /// 44 points: round symbol buttons (``NopeIconButtonStyle``).
    static let iconButton: CGFloat = 44

    /// 36 points: the visible height of capsule buttons (``NopeCapsuleStyle``); their target is
    /// still 44.
    static let capsule: CGFloat = 36

    /// 44 points: the large capsule buttons in the Q panel's foot.
    static let capsuleLarge: CGFloat = 44

    /// 36 points: the height of one lens inside the 44-point lens group.
    static let lensItem: CGFloat = 36

    /// 40 points: the smallest width of one lens inside the lens group.
    static let lensItemMinWidth: CGFloat = 40

    /// 32 points: the visible height of a drive word; its target is 44.
    static let driveWord: CGFloat = 32

    /// 28 points: the visible height of pills and warning chips; their target is 44.
    static let pill: CGFloat = 28

    /// 56 points: the smallest height of a tile; it grows when the name wraps.
    static let tileMin: CGFloat = 56

    /// 44 points: the height of a manual control in the row (issue #442).
    static let readout: CGFloat = 44

    /// 44 points: the status line of the stacked layout.
    static let statusRow: CGFloat = 44

    /// 56 points: the lens row of the stacked layout.
    static let lensRow: CGFloat = 56

    /// 44 points: the drive strip of the stacked layout.
    static let driveRow: CGFloat = 44

    /// 88 points: the smallest height of the shutter row; it takes the half of the spare height that
    /// the space above the lens row and the gap under it leave (`CameraLayout.lensRowTopGap(spareHeight:)`,
    /// `rowGap(spareHeight:)`, issue #116).
    static let shutterRowMin: CGFloat = 88

    /// 104 points: the width of the trailing column in the column layout.
    static let column: CGFloat = 104

    /// 280 points: the picture's height in the scrolling layout (unchanged from 0.3.0).
    static let scrollingPicture: CGFloat = 280

    /// 372 points: the Q panel's width in the column layout and on a sideways iPhone.
    static let panelMaxWidth: CGFloat = 372

    /// 60 points: the focus square (unchanged from 0.3.0).
    static let focusSquare: CGFloat = 60

    /// 96 points: the side of the launch screen's mark and of the same mark in the app's first
    /// frames (``StartIndicator``), on every device (docs/design/LAUNCH-SCREEN.md, 5).
    static let startMark: CGFloat = 96

    /// 64 points: Q and Last Photo in the scrolling layout's pinned shutter row
    /// (docs/design/BUILD-SPEC.md, 3.12). Not in tokens.md; named here so the layout needs no
    /// literal.
    static let scrollingRowButton: CGFloat = 64

    /// 480 points: the widest the bottom stack on the picture gets in the column layout
    /// (docs/design/BUILD-SPEC.md, 3.11). Not in tokens.md.
    static let pictureStackMaxWidth: CGFloat = 480

    /// 1 point: the outline of an unselected control with Increase Contrast, of an off control in
    /// night mode, and of cards and dials (docs/design/design-system.html). Not in tokens.md.
    static let outline: CGFloat = 1

    /// 2 points: the outline of the Night Mode search field while it has focus
    /// (docs/design/night-search-field.md, section 2), drawn inward so nothing moves. Not in
    /// tokens.md.
    static let focusOutline: CGFloat = 2

    /// 1.5 points: the amber outline of a warning chip and the failure banner
    /// (docs/design/design-system.html), and the severity outline of every notice that has one
    /// (``NoticeSeverity``; docs/design/NOTICES.md). Not in tokens.md.
    static let warningOutline: CGFloat = 1.5

    /// 1.5 points: the outline of a guide drawn on the picture by a sheet, such as the Light
    /// Meter's metered area (`LightMeterSheet`). It was named `quietOutline` while the quiet icon
    /// button also used it (docs/design/release-1.1-final.md, the 2026-12-08 corrections to 2C).
    static let guideOutline: CGFloat = 1.5

    /// 480 points: the widest a notice's note line gets where it sits on the picture or a dark
    /// screen, on its backing (``NoticeLine``; docs/design/release-1.1-final.md, 3.3, form 6).
    /// The same width as ``pictureStackMaxWidth``. Not in tokens.md's table.
    static let noticeLineMaxWidth: CGFloat = 480

    /// 16 points: how far a scrolling row's edge fade reaches into the row (``EdgeFadeRule``;
    /// release-1.1.md, 25.2).
    static let edgeFade: CGFloat = 16

    /// 4 points: the thickness of a running mode card's progress bar (``ModeCard``;
    /// docs/design/release-1.1-final.md, section 7, "Progress").
    static let modeCardBar: CGFloat = 4

    /// Every size token whose name is a row of docs/design/tokens.md, with its value, in the order
    /// of the table, for the tests and the gallery. The values named only in the table's notes
    /// (``shutterRing``, ``shutterDisc``, ``capsuleLarge``, ``lensItemMinWidth``) and those not in
    /// tokens.md are listed in ``additional``.
    static var all: [(name: String, value: CGFloat)] {
        [
            ("minTarget", minTarget), ("targetGap", targetGap), ("shutter", shutter), ("quick", quick),
            ("thumbnail", thumbnail), ("viewerFallback", viewerFallback), ("photoWhileRecording", photoWhileRecording), ("iconButton", iconButton), ("capsule", capsule), ("lensItem", lensItem),
            ("driveWord", driveWord), ("pill", pill), ("tileMin", tileMin), ("readout", readout),
            ("statusRow", statusRow), ("lensRow", lensRow), ("driveRow", driveRow),
            ("shutterRowMin", shutterRowMin), ("column", column), ("scrollingPicture", scrollingPicture),
            ("panelMaxWidth", panelMaxWidth), ("focusSquare", focusSquare), ("startMark", startMark),
            ("guideOutline", guideOutline), ("edgeFade", edgeFade), ("modeCardBar", modeCardBar),
        ]
    }

    /// The size tokens that aren't a row of their own in docs/design/tokens.md: those named in a
    /// row's notes, and those this file adds for values the build specification names.
    static var additional: [(name: String, value: CGFloat)] {
        [
            ("shutterRing", shutterRing), ("shutterDisc", shutterDisc), ("shutterDiscHeld", shutterDiscHeld),
            ("smallShutterRing", smallShutterRing), ("smallShutterDisc", smallShutterDisc),
            ("capsuleLarge", capsuleLarge), ("lensItemMinWidth", lensItemMinWidth),
            ("scrollingRowButton", scrollingRowButton), ("pictureStackMaxWidth", pictureStackMaxWidth),
            ("outline", outline), ("warningOutline", warningOutline), ("focusOutline", focusOutline),
            ("noticeLineMaxWidth", noticeLineMaxWidth),
        ]
    }
}

/// The type ramp: the system font through Dynamic Type text styles, so every token scales with
/// the person's text size, up to the largest accessibility sizes (docs/design/tokens.md, "Type").
///
/// Forms, sheets, menus and alerts use the system styles unchanged. A font set on a button's own
/// label wins over the one a button style sets, so a lens label can use ``lens`` inside a
/// ``NopeCapsuleStyle``.
enum NopeFont {
    /// Subheadline, semibold (15 points at the default size): format status, drive words,
    /// capsule labels and card titles.
    static var status: Font { .subheadline.weight(.semibold) }

    /// Footnote, semibold (13 points): pills, chips, small capsules and card details.
    static var pill: Font { .footnote.weight(.semibold) }

    /// Caption, medium (12 points): tile names.
    static var tileName: Font { .caption.weight(.medium) }

    /// Subheadline, semibold (15 points): tile values.
    static var tileValue: Font { .subheadline.weight(.semibold) }

    /// Caption 2, bold (11 points): the small text beside a manual control's value: its name, its
    /// lock and the shutter's angle.
    static var readoutMode: Font { .caption2.weight(.bold) }

    /// Body, monospaced digits (17 points): the values of the manual controls, so "1/111" and
    /// "1/888" are the same width and a control can be measured with its widest value (issues #229
    /// and #442).
    static var readoutValue: Font { .body.monospacedDigit() }

    /// Body, bold, monospaced digits (17 points): the value of a manual control set by hand.
    static var readoutValueSet: Font { .body.weight(.bold).monospacedDigit() }

    /// Title, semibold, monospaced digits (28 points): the value over the knob of a manual control's
    /// slider while it is held.
    static var dialBubble: Font { .title.weight(.semibold).monospacedDigit() }

    /// Body, semibold, monospaced digits (17 points): dial values.
    static var dialValue: Font { .body.weight(.semibold).monospacedDigit() }

    /// Footnote, semibold, monospaced digits (13 points): lens labels.
    static var lens: Font { .footnote.weight(.semibold).monospacedDigit() }

    /// Title 3, bold (20 points): the letter Q.
    static var q: Font { .title3.weight(.bold) }

    /// The countdown number at its default size, 96 points, bold, without scaling. Use
    /// `nopeCountdownFont()`, which scales it with Dynamic Type; this value is the
    /// font at the default text size, for comparison and previews.
    static var countdown: Font { countdown(size: countdownSize) }

    /// 96 points: the countdown number's size at the default text size.
    static let countdownSize: CGFloat = 96

    /// The text style the countdown scales with: Large Title, the largest system style.
    static let countdownTextStyle: Font.TextStyle = .largeTitle

    /// The countdown font at a size, bold.
    ///
    /// - Parameter size: The size in points, usually scaled with `@ScaledMetric`.
    /// - Returns: The system font at that size, bold.
    static func countdown(size: CGFloat) -> Font {
        .system(size: size, weight: .bold)
    }

    /// Every type token with its name in docs/design/tokens.md, for the tests and the gallery.
    static var all: [(name: String, font: Font)] {
        [
            ("status", status), ("pill", pill), ("tileName", tileName), ("tileValue", tileValue),
            ("readoutMode", readoutMode), ("readoutValue", readoutValue),
            ("readoutValueSet", readoutValueSet), ("dialBubble", dialBubble), ("dialValue", dialValue), ("lens", lens), ("q", q),
            ("countdown", countdown),
        ]
    }
}

/// Scales the countdown font with Dynamic Type (docs/design/tokens.md, "Type", `countdown`).
struct NopeCountdownFont: ViewModifier {
    /// The countdown's size, scaled with the person's text size from 96 points.
    @ScaledMetric(relativeTo: NopeFont.countdownTextStyle) private var size = NopeFont.countdownSize

    /// Creates the modifier. It holds no state of its own.
    init() {}

    /// The content, in the scaled countdown font.
    ///
    /// - Parameter content: The countdown text.
    func body(content: Content) -> some View {
        content.font(NopeFont.countdown(size: size))
    }
}

extension View {
    /// Sets the countdown font, 96 points bold at the default text size, scaled with Dynamic Type.
    func nopeCountdownFont() -> some View {
        modifier(NopeCountdownFont())
    }
}

/// The colors of the interface, one meaning each (docs/design/tokens.md, "Color").
///
/// Teal is for verified facts only, amber for warnings only, and a filled control in the text
/// color for the selected item; yellow is never a status color, and no state is shown by color
/// alone (AGENTS.md, "Vision settings"). Brand color reaches system controls only through `tint`.
///
/// **Themes (issue #138).** The tokens marked "themed" read the theme drawn now
/// (`NopeThemeState`, in Logic/NopeTheme.swift). With Standard, the default and 1.0.0's look, each returns
/// exactly its 1.0.0 value, the system colors included; with another theme, its color from the
/// theme's palette (`NopeThemePalette`). The fixed tokens are the same in every theme: warnings
/// and Stop, Night Mode's colors, focus peaking, the guides drawn on the picture, the privacy
/// covers' black, and the launch image's own colors. The call sites don't change.
///
/// Night mode keeps `NightModeStyle`, which multiplies everything by pure red: a view under it
/// draws ``nightInk`` for the night red and uses ``nightOutlineUnderMultiply`` for an outline.
/// ``night`` and ``nightOutline`` are the final colors, for parts drawn outside that multiply.
/// While Night Mode is on the theme drawn is Standard, whatever is chosen.
enum NopeColor {
    // MARK: Themed

    /// The theme drawn now and its palette.
    private static var drawn: (theme: NopeTheme, palette: NopeThemePalette) { NopeThemeState.drawn }

    /// A themed token: `standard` with Standard, otherwise the palette's color.
    ///
    /// - Parameters:
    ///   - standard: The 1.0.0 value, drawn with Standard.
    ///   - color: The palette's color for another theme.
    /// - Returns: The color to draw.
    private static func themed(_ standard: Color, _ color: KeyPath<NopeThemePalette, NopeRGB>) -> Color {
        themed(standard, color, drawing: Self.drawn)
    }

    /// A themed token for a given drawn theme: `standard` with Standard, otherwise the palette's
    /// color. The tokens pass the theme drawn now; a test passes a store of its own.
    ///
    /// - Parameters:
    ///   - standard: The 1.0.0 value, drawn with Standard.
    ///   - color: The palette's color for another theme.
    ///   - drawn: The theme drawn and its palette.
    /// - Returns: The color to draw.
    private static func themed(
        _ standard: Color, _ color: KeyPath<NopeThemePalette, NopeRGB>,
        drawing drawn: (theme: NopeTheme, palette: NopeThemePalette)
    ) -> Color {
        drawn.theme.isStandard ? standard : Color(drawn.palette[keyPath: color])
    }

    /// Themed. System teal (`#40C8E0` in the dark appearance, 10.6:1 on black): verified facts
    /// only, such as the RAW seal and the signed seal. Standard's accent; in another theme the
    /// text color.
    static var fact: Color { themed(.teal, \.accent) }

    /// Themed. A 20% gray (`#333333`): the fill of buttons on the camera's rows.
    static var controlFill: Color { themed(Color(white: 0.2), \.controlFill) }

    /// Themed. White: the fill of a selected or on control. Its label is ``selectedLabel``.
    static var selectedFill: Color { themed(.white, \.selectedFill) }

    /// A 58% gray (`#959595`) with Standard: the fill of the Controls button in clean view
    /// (``NopeControlProminence/filled``). It is the darkest gray that keeps 7:1 with its black
    /// label (7.01:1; `#949494` is 6.92:1), and it is 7.01:1 on the black row. In another theme
    /// it is ``selectedFill``, the theme's own filled pair. Not in tokens.md's color table: it is
    /// given under "Filled button".
    static var prominentFill: Color { prominentFill(drawing: Self.drawn) }

    /// ``prominentFill`` for a given drawn theme: `#959595` with Standard, otherwise the
    /// palette's selected fill. The token passes the theme drawn now; a test passes a store of
    /// its own.
    ///
    /// - Parameter drawn: The theme drawn and its palette.
    /// - Returns: The fill.
    static func prominentFill(drawing drawn: (theme: NopeTheme, palette: NopeThemePalette)) -> Color {
        themed(Color(white: 0x95 / 255), \.selectedFill, drawing: drawn)
    }

    /// Themed. White (21:1 on black): text and symbols on the camera.
    static var label: Color { themed(.white, \.label) }

    /// Themed. A 69% gray (`#B0B0B0`, 9.7:1 on black, 5.8:1 on ``controlFill``): secondary text
    /// on the camera. The mockups draw it as `#AEAEB2`.
    static var labelSecondary: Color { themed(Color(white: 0.69), \.labelSecondary) }

    /// Themed. An 83% gray (`#D4D4D4`, 14.1:1 on black): unselected drive words and tile names.
    /// The mockups draw it as `#D1D1D6`.
    static var stripIdle: Color { themed(Color(white: 0.83), \.stripIdle) }

    /// Themed. Black: the label on ``selectedFill``.
    static var selectedLabel: Color { themed(.black, \.selectedLabel) }

    /// Themed. A dark gray (`#3A3A3C`, 11.4:1 on white): a tile's name on a selected tile. Not
    /// in tokens.md (design-system.html, `.tile.sel small`).
    static var selectedLabelSecondary: Color {
        themed(Color(.sRGB, red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255), \.selectedLabelSecondary)
    }

    /// Themed. Black (`#000000`): the background of the camera's rows, the viewer, Compare and
    /// the panels drawn on black, such as the guide's figures, the Q list and a badge's backing.
    static var background: Color { themed(.black, \.background) }

    /// Themed. The camera screen's background: ``launchBackground`` (black) with Standard, so
    /// the app's first frame is the launch screen's black; the theme's background otherwise. In
    /// Night Mode the drawn theme is Standard, so it stays black.
    static var cameraBackground: Color { themed(launchBackground, \.background) }

    /// Themed. The page behind a screen or sheet that isn't the camera: the system's
    /// `.background` with Standard, in the dark appearance every screen has
    /// (``ScreenAppearance``); the theme's ``background`` otherwise.
    static var pageStyle: AnyShapeStyle {
        drawn.theme.isStandard ? AnyShapeStyle(.background) : AnyShapeStyle(background)
    }

    /// Themed. Black: the solid panels over the picture (``NopeMaterial/solid``, and
    /// ``NopeMaterial/backing`` when it is solid) and the dimming over the backing's material.
    static var panel: Color { themed(.black, \.panel) }

    /// Themed. Black: the thin edge around the shutter's ring, so it shows on a bright scene.
    static var hairline: Color { themed(.black, \.background) }

    /// Themed. The rows of settings pages and lists outside night mode (``NopeForm``,
    /// ``NopeList``): `nil` with Standard, where the rows are the system's grouped row color
    /// (``systemGroupedRow``, `#1C1C1E` in the dark appearance); the palette's row color in
    /// another theme.
    static var row: Color? {
        let drawn = Self.drawn
        return drawn.theme.isStandard ? nil : Color(drawn.palette.row)
    }

    /// Themed. The page behind settings rows outside night mode: `nil` with Standard, which keeps
    /// the system's page; the theme's background in another theme.
    static var page: Color? {
        let drawn = Self.drawn
        return drawn.theme.isStandard ? nil : Color(drawn.palette.background)
    }

    /// The system's grouped page color (`systemGroupedBackground`: `#F2F2F7` in the light
    /// appearance; black, or `#1C1C1E` in a sheet or popover, in the dark one). Drawn under
    /// Settings over the camera, whose iPad popover is otherwise translucent (issue #142). Used
    /// with Standard only: a theme and night mode draw their own page (``page``). Not in
    /// tokens.md's tables; described there under "Disabled controls". Black on watchOS, which has
    /// no grouped colors and no settings pages.
    static var systemGroupedPage: Color {
        #if os(watchOS)
        .black
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }

    /// The system's grouped row color (`secondarySystemGroupedBackground`: white in the light
    /// appearance; `#1C1C1E`, or `#2C2C2E` in a sheet or popover, in the dark one): the rows of
    /// ``NopeForm`` and ``NopeList`` with Standard outside night mode (``NightModeRowBackground``).
    /// One of the grounds a disabled row's name is worked out on
    /// (`NopeThemePalette.systemRowGrounds(isDark:increaseContrast:)`). Not in tokens.md's
    /// tables; described there under "Disabled controls". A dark gray on watchOS, which has no
    /// grouped colors and no settings pages.
    static var systemGroupedRow: Color {
        #if os(watchOS)
        Color(.sRGB, white: 0x1C / 255)
        #else
        Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }

    /// Themed. The system's label color, white in the dark appearance: the fill of the prominent
    /// button on first run, the guide and camera access declined.
    /// Its words are ``primaryActionLabel``.
    static var primaryActionFill: Color {
        #if os(watchOS)
        themed(.white, \.selectedFill)
        #else
        themed(Color(uiColor: .label), \.selectedFill)
        #endif
    }

    /// Themed. The system's background color: the words on ``primaryActionFill``.
    static var primaryActionLabel: Color {
        #if os(watchOS)
        themed(.black, \.selectedLabel)
        #else
        themed(Color(uiColor: .systemBackground), \.selectedLabel)
        #endif
    }

    /// Themed. A dark gray (`#66666B`, 5.7:1 on white, 5.1:1 on `#F2F2F7` and 5.0:1 on the iPad
    /// Settings popover's `#F0F0F0`): secondary text in the light appearance (``SecondaryText``);
    /// in another theme, the theme's secondary text.
    static var labelSecondaryLight: Color {
        themed(Color(red: 0x66 / 255, green: 0x66 / 255, blue: 0x6B / 255), \.labelSecondary)
    }

    /// Themed. The system's secondary label color (`#EBEBF5` at 60% in the dark appearance: 6.4:1
    /// on black, 5.9:1 on a `#1C1C1E` row and 5.3:1 on the `#2C2C2E` of a dark iPad popover):
    /// secondary text in the dark appearance (``SecondaryText``); in another theme, the theme's
    /// secondary text. The hierarchical style `.secondary` isn't the same in a popover: iPadOS drew
    /// it there as `#79797B`, 3.2:1. The secondary gray of the camera on watchOS, which has no
    /// such color.
    static var labelSecondaryDark: Color {
        #if os(watchOS)
        labelSecondary
        #else
        themed(Color(uiColor: .secondaryLabel), \.labelSecondary)
        #endif
    }

    /// Themed. The tint of system controls outside night mode: `nil` with Standard, which keeps
    /// the system's tint; the accent in another theme.
    static var tint: Color? {
        let drawn = Self.drawn
        return drawn.theme.isStandard ? nil : Color(drawn.palette.accent)
    }

    /// Themed. The primary text style outside night mode: the system's `.primary` with Standard,
    /// the theme's text color in another theme.
    static var primaryStyle: AnyShapeStyle {
        drawn.theme.isStandard ? AnyShapeStyle(.primary) : AnyShapeStyle(label)
    }

    /// Themed. The tertiary text style outside night mode: the system's `.tertiary` with
    /// Standard, the theme's secondary text in another theme.
    static var tertiaryStyle: AnyShapeStyle {
        drawn.theme.isStandard ? AnyShapeStyle(.tertiary) : AnyShapeStyle(labelSecondary)
    }

    /// Themed. A 42% gray (`#6B6B6B`): the text and symbols of a disabled control, and the fill
    /// of one that is selected or on (issue #142; release-1.1.md, 18.1). 3.94:1 on black, 3.20:1
    /// on a row (`#1C1C1C`) and 3.46:1 on ``disabledFill``: the decided 3:1 floor with a margin
    /// for anti-aliasing (decision 51). In another theme, the palette's disabled color, worked
    /// out to the same floor. In night mode, ``nightDisabledLabelUnderMultiply``; with Increase
    /// Contrast, ``disabledLabelHighContrast``. Pick one with ``disabledLabel(isNightMode:increaseContrast:)``.
    static var disabledLabel: Color { themed(Color(.sRGB, white: 0x6B / 255), \.disabledLabel) }

    /// Themed. A 53% gray (`#878787`): ``disabledLabel`` with Increase Contrast, outside night
    /// mode. 5.85:1 on black, 4.74:1 on a row and 5.13:1 on ``disabledFill``: the 4.5:1 floor
    /// with a margin. In another theme, the palette's Increase Contrast disabled color.
    static var disabledLabelHighContrast: Color { themed(Color(.sRGB, white: 0x87 / 255), \.disabledLabelHighContrast) }

    /// Themed. An 8% gray (`#141414`): the fill of a disabled control, ``controlFill`` mixed 0.40
    /// of the way from the background (``NopeMotion/disabledFillShare``). In another theme, the
    /// palette's disabled fill. In night mode, ``nightDisabledFillUnderMultiply``.
    static var disabledFill: Color { themed(Color(.sRGB, white: 0x14 / 255), \.disabledFill) }

    /// The color of a disabled control's text and symbols for the mode and setting: in night mode
    /// ``nightDisabledLabelUnderMultiply`` (with or without Increase Contrast: in red on black
    /// there is no room for both a higher floor and a visible difference from enabled); with
    /// Increase Contrast ``disabledLabelHighContrast``; otherwise ``disabledLabel``.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The color to draw.
    static func disabledLabel(isNightMode: Bool, increaseContrast: Bool) -> Color {
        if isNightMode { return nightDisabledLabelUnderMultiply }
        return increaseContrast ? disabledLabelHighContrast : disabledLabel
    }

    /// The color of a disabled settings row's name: in night mode and in a theme other than
    /// Standard, ``disabledLabel(isNightMode:increaseContrast:)``; with Standard outside night
    /// mode, where the app keeps the system's rows, the light and dark pair worked out on those
    /// rows (`NopeThemePalette.systemRowDisabledLabel(isDark:increaseContrast:)`): `#878787`
    /// light and `#787878` dark, `#666666` and `#A1A1A1` with Increase Contrast.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    ///   - isDark: Whether the dark appearance is drawn.
    ///   - drawn: The theme drawn and its palette; the theme drawn now by default.
    /// - Returns: The color.
    static func rowDisabledLabel(
        isNightMode: Bool, increaseContrast: Bool, isDark: Bool,
        drawing drawn: (theme: NopeTheme, palette: NopeThemePalette) = NopeThemeState.drawn
    ) -> Color {
        if isNightMode { return nightDisabledLabelUnderMultiply }
        guard drawn.theme.isStandard else {
            return swatch(increaseContrast ? drawn.palette.disabledLabelHighContrast : drawn.palette.disabledLabel)
        }
        return swatch(NopeThemePalette.systemRowDisabledLabel(isDark: isDark, increaseContrast: increaseContrast))
    }

    /// The fill of a disabled control for the mode: ``nightDisabledFillUnderMultiply`` in night
    /// mode, otherwise ``disabledFill``.
    ///
    /// - Parameter isNightMode: Whether night mode is on.
    /// - Returns: The color to draw.
    static func disabledFill(isNightMode: Bool) -> Color {
        isNightMode ? nightDisabledFillUnderMultiply : disabledFill
    }

    /// Whether the theme drawn now is Standard, which draws the system's own rows and pages.
    static var isStandardTheme: Bool { drawn.theme.isStandard }

    // MARK: Fixed in every theme

    /// The fill of a filled warning mark, `#FF9F0A` (`NopeMarkColors.warningFill`), drawn on
    /// every theme but Standard with ``markInk`` words and an outline in ``label``
    /// (release-1.1.md, 13.11). A fixed sRGB value, unlike ``warning``, which is the system's
    /// orange. Not in tokens.md.
    static var warningFill: Color { Color(NopeMarkColors.warningFill) }

    /// The fill of a filled Stop or destructive mark, `#FF7169` (`NopeMarkColors.stopFill`),
    /// the same color as ``destructive``. Not in tokens.md.
    static var stopFill: Color { Color(NopeMarkColors.stopFill) }

    /// Black (`NopeMarkColors.ink`): the words and symbol on `warningFill` (10.22:1) and on
    /// ``stopFill`` (7.82:1). Not in tokens.md.
    static var markInk: Color { Color(NopeMarkColors.ink) }

    /// System orange (`#FF9F0A`, 10.2:1 on black): warnings only, always with a triangle and words.
    static var warning: Color { .orange }

    /// A light red (`#FF7169`, 4.7:1 on ``controlFill``): the labels of Stop buttons.
    ///
    /// tokens.md defines it as `Color.red` with the mockup value `#FF6961`. The system red in the
    /// dark appearance is `#FF453A`, 3.7:1 on ``controlFill``, and `#FF6961` is 4.48:1; both fall
    /// below the 4.5:1 WCAG 2.2 asks for text (1.4.3) at 15 points semibold, so this is the
    /// nearest red that passes.
    static var destructive: Color { Color(.sRGB, red: 1, green: 0x71 / 255, blue: 0x69 / 255) }

    /// System red (`#FF453A` in the dark appearance, 6.2:1 on black): the record button's disc, the
    /// dot beside "REC" and the red frame, always with a shape or word that says the same
    /// (docs/design/release-1.3.md, section 2). With Theme Color for Recording on, a theme other than
    /// Standard has its own text color here instead (docs/design/release-1.3-ux.md, F5), which
    /// the app's own themes keep at 7:1; Night Mode draws Standard.
    ///
    /// - Parameter inThemeColor: Whether the person chose the theme's color
    ///   (``recordsInThemeColor(_:theme:)``).
    /// - Returns: The color.
    static func recording(inThemeColor: Bool) -> Color { inThemeColor ? label : .red }

    /// Whether recording has the theme's color now: the person chose it and the theme drawn isn't
    /// Standard.
    ///
    /// - Parameters:
    ///   - isChosen: Whether Theme Color for Recording is on.
    ///   - theme: The theme drawn.
    /// - Returns: Whether the theme's color replaces red.
    static func recordsInThemeColor(_ isChosen: Bool, theme: NopeTheme = NopeThemeState.drawn.theme) -> Bool {
        isChosen && !theme.isStandard
    }

    /// A dark red (`#C1121F`): the watch's screen while the phone records, under white words (6.2:1),
    /// which the system's red doesn't carry (3.4:1). The same in every theme
    /// (docs/design/release-1.3-ux.md, section 9).
    static var recordingScreen: Color { Color(.sRGB, red: 0xC1 / 255, green: 0x12 / 255, blue: 0x1F / 255) }

    /// Pure sRGB red (`#FF0000`, 5.25:1 on black): night mode's one color.
    static var night: Color { Color(.sRGB, red: 1, green: 0, blue: 0) }

    /// A dark red (`#B3201A`, 3.1:1 on black): the outline of an off control in night mode, for
    /// parts drawn outside `NightModeStyle`'s multiply. tokens.md writes it as red 0.70, green
    /// 0.125, blue 0.10; this is the same color as the exact bytes of its mockup value.
    static var nightOutline: Color { Color(.sRGB, red: 0xB3 / 255, green: 0x20 / 255, blue: 0x1A / 255) }

    /// An 80% gray that becomes the night-mode outline under `NightModeStyle`'s multiply by pure
    /// red: `#CC0000`, 3.6:1 on black and 3.5:1 on ``controlFillNight`` (WCAG 2.2, 1.4.11, asks
    /// 3:1). ``nightOutline`` would lose its green and blue there and fall to 2.9:1. Not in
    /// tokens.md.
    static var nightOutlineUnderMultiply: Color { Color(white: 0.8) }

    /// An 11% gray (`#1C1C1C`), shown as `#1C0000` under the night multiply: the background of
    /// form and list rows in night mode (``NightModeRowBackground``). The night red is 5.0:1 on
    /// it. The system's row gray in a sheet, `#2C2C2E`, became `#2C0000`, on which the night red is
    /// 4.74:1, too close to WCAG 2.2's 4.5:1 for text (1.4.3). In tokens.md under "Night mode
    /// rows".
    static var nightRowUnderMultiply: Color { Color(.sRGB, white: 0x1C / 255) }

    /// An 8% gray, shown as `#140000` under the night multiply: the fill of an off control in
    /// night mode. The night red is 5.1:1 on it; on ``controlFill`` it would be 4.6:1, which the
    /// 0.3.0 audit reported for small text. Not in tokens.md (design-system.html, `--fill`).
    static var controlFillNight: Color { Color(white: 0.08) }

    /// A 20% gray, shown as `#330000` under the night multiply: the fill of the buttons a swipe on
    /// a row uncovers (``NopeSwipeButton``), which lie on the black page, where
    /// ``controlFillNight`` is hardly seen. The night red is 4.6:1 on it. Not in tokens.md.
    static var swipeFillNight: Color { Color(white: 0.2) }

    /// The system red: the fill of a Delete under a swiped row that asks first
    /// (``NopeSwipeButton``), the same color as the system gives a destructive one. Not in tokens.md.
    static var swipeFillDelete: Color { Color.red }

    /// A gray (`#6C6C70`): the fill of Rename under a swiped row in the light appearance
    /// (``NopeSwipeButton``). White is 5.2:1 on it; on the system's own light gray it was 1.68:1.
    /// Not in tokens.md.
    static var swipeFillLight: Color { Color(.sRGB, red: 0x6C / 255, green: 0x6C / 255, blue: 0x70 / 255) }

    /// The gray of a grouped list's row while its swipe buttons are uncovered, with Standard
    /// outside night mode (``SwipedRowBackground``): `systemGray5`, `#E5E5EA` in the light
    /// appearance and `#2C2C2E` in the dark one, as measured in Reminders and Safari (iOS 27.2).
    /// In a sheet the dark rows at rest are `#2C2C2E` too (``systemGroupedRow``), so an open row
    /// was lost among them; there it is `systemGray4`, `#3A3A3C`, as far from the rows as the
    /// system's is on a page (1.2:1). Not in tokens.md. The rows' own gray on watchOS, which has
    /// no such color and no settings pages.
    static var systemSwipedRow: Color {
        #if os(watchOS)
        systemGroupedRow
        #else
        Color(uiColor: swipedRowGray)
        #endif
    }

    #if !os(watchOS)
    /// ``systemSwipedRow``'s color, made once: two dynamic colors made separately never compare
    /// equal.
    private static let swipedRowGray = UIColor { traits in
        let isDarkSheet = traits.userInterfaceStyle == .dark && traits.userInterfaceLevel == .elevated
        return (isDarkSheet ? UIColor.systemGray4 : .systemGray5).resolvedColor(with: traits)
    }
    #endif

    /// Black (`#000000`): night mode's background, behind and inside the Night Mode search field
    /// (docs/design/night-search-field.md), which stays black under the red multiply. Not in
    /// tokens.md.
    static var nightBackground: Color { Color(.sRGB, red: 0, green: 0, blue: 0) }

    /// White, drawn under night mode's multiply by pure red, where it shows as the full night
    /// red: night text and symbols, the tint of system controls, and the knob and on track of
    /// the night switch. Not in tokens.md.
    static var nightInk: Color { .white }

    /// Black, drawn under night mode's multiply, where it stays black: the knob of an on switch
    /// in night mode. Not in tokens.md.
    static var nightInkDark: Color { .black }

    /// A 78% gray (`#C8C8C8`), shown as `#C80000` under the night multiply: the text and symbols
    /// of a disabled control in night mode (issue #142; release-1.1.md, 18.1). 3.46:1 on black,
    /// 3.29:1 on a night row (``nightRowUnderMultiply``) and 3.42:1 on
    /// ``nightDisabledFillUnderMultiply``, against 5.25:1 for the full night red. The same with
    /// Increase Contrast. In tokens.md under "Disabled controls".
    static var nightDisabledLabelUnderMultiply: Color { Color(.sRGB, white: 0xC8 / 255) }

    /// A 3% gray (`#080808`), shown as `#080000` under the night multiply: the fill of a disabled
    /// control in night mode, ``controlFillNight`` (`#140000`) mixed 0.40 of the way from black,
    /// as ``disabledFill`` is. In tokens.md under "Disabled controls".
    static var nightDisabledFillUnderMultiply: Color { Color(.sRGB, white: 0x08 / 255) }

    /// A 30% gray, shown as a dark red under the night multiply: the track of a switch and the
    /// filled track of a slider in night mode, so the knob or thumb stands out from it by at
    /// least 3:1 (WCAG 2.2, 1.4.11). Not in tokens.md.
    static var nightTrackUnderMultiply: Color { Color(white: 0.3) }

    /// White: the multiply that leaves colors as they are, for `colorMultiply` outside night
    /// mode. Not a color that is drawn. Not in tokens.md.
    static var unmultiplied: Color { .white }

    /// A bright magenta (`#FF33D9`, 6.7:1 on black): focus peaking only.
    static var peaking: Color { Color(.sRGB, red: 1, green: 0.2, blue: 0.85) }

    /// A bright red (`#FF3333`): focus peaking only, when the person chooses it. Not in the table
    /// of tokens.md, as the next three.
    static var peakingRed: Color { Color(.sRGB, red: 1, green: 0.2, blue: 0.2) }

    /// A bright green (`#33FF33`): focus peaking only, when the person chooses it.
    static var peakingGreen: Color { Color(.sRGB, red: 0.2, green: 1, blue: 0.2) }

    /// A bright blue (`#3385FF`), lighter than pure blue, which is hard to see on a dark scene:
    /// focus peaking only, when the person chooses it.
    static var peakingBlue: Color { Color(.sRGB, red: 0.2, green: 133 / 255, blue: 1) }

    /// White: focus peaking only, when the person chooses it.
    static var peakingWhite: Color { .white }

    /// The color of a focus peaking choice, the same in every theme.
    ///
    /// - Parameter color: The choice.
    static func peaking(_ color: FocusPeakingColor) -> Color {
        switch color {
        case .magenta: peaking
        case .red: peakingRed
        case .green: peakingGreen
        case .blue: peakingBlue
        case .white: peakingWhite
        }
    }

    /// White: the guides drawn on the picture itself (the grid, the level, the focus square, the
    /// histogram, the Compare divider), which no theme changes (release-1.1.md, 13.3). Not in
    /// tokens.md.
    static var pictureGuide: Color { .white }

    /// A medium gray (`#808080`, 5.3:1 on black, 3.9:1 on white): the frame guide's line (the maintainer's
    /// decision of 2026-12-28). On a picture as gray as the line, its dark edge (``pictureGuideEdge``)
    /// shows it. Not in tokens.md.
    static var frameGuide: Color { Color(.sRGB, red: 128 / 255, green: 128 / 255, blue: 128 / 255) }

    /// Black: the dark edge of the guides drawn on the picture (``pictureGuide``), so they show
    /// on a bright scene. Not in tokens.md.
    static var pictureGuideEdge: Color { .black }

    /// Near white (`#F2F2F2`): the light picture of Overlay Opacity's sample, which stands for a
    /// bright scene behind a control. Not in tokens.md.
    static var sampleLightPicture: Color { Color(white: 0.95) }

    /// Near black (`#141414`): the sample's dark picture. Not in tokens.md.
    static var sampleDarkPicture: Color { Color(white: 0.08) }

    /// A 15% gray: the place of a picture in Compare when there is none to show. Not in
    /// tokens.md.
    static var pictureEmpty: Color { Color(white: 0.15) }

    /// Black: the plain viewfinder of tests and previews, standing in for the picture. Not in
    /// tokens.md.
    static var viewfinderPlaceholder: Color { .black }

    /// Black: the covers that hide photos while the app isn't in front (the viewer and Compare),
    /// the same in every theme, like the launch screen, so the app switcher shows what a start
    /// shows. Not in tokens.md.
    static var privacyCover: Color { .black }

    /// Black at 1% opacity: a nearly clear area that still takes taps, such as the series screen's
    /// tap area. Not a color that is seen. Not in tokens.md.
    static var hitArea: Color { Color.black.opacity(0.01) }

    /// Black (`#000000`): the launch screen's color, `LaunchBackground` in the app's asset
    /// catalog, and the camera screen's background, so the app's first frame is the launch
    /// screen in the light and the dark appearance (docs/design/LAUNCH-SCREEN.md, 6.1).
    static var launchBackground: Color { Color(.sRGB, red: 0, green: 0, blue: 0) }

    /// The app icon's `#EDEDEE`: the frame and the "n" of the launch mark (``StartMark``) with
    /// Standard, and on the privacy cover in every theme. Fixed, like the launch image, which
    /// can't follow Increase Contrast. During the first start in another theme:
    /// ``startMark(drawing:)``.
    static var mark: Color { Color(.sRGB, red: 0xED / 255, green: 0xED / 255, blue: 0xEE / 255) }

    /// The app icon's `#40C8E0`: the period of the launch mark with Standard. Fixed: the system
    /// teal of ``fact`` changes with Increase Contrast, and the launch image can't. The icon's
    /// color, not a verified fact. In another theme: ``startMarkPeriod(drawing:)`` and
    /// ``coverMarkPeriod(drawing:)``.
    static var markPeriod: Color { Color(.sRGB, red: 0x40 / 255, green: 0xC8 / 255, blue: 0xE0 / 255) }

    /// The frame and the "n" of the mark during the camera's first start, on the theme's own
    /// colors: ``mark`` with Standard, the theme's text color in another theme.
    ///
    /// - Parameter drawn: The theme drawn and its palette; the theme drawn now by default.
    /// - Returns: The color.
    static func startMark(
        drawing drawn: (theme: NopeTheme, palette: NopeThemePalette) = NopeThemeState.drawn
    ) -> Color {
        themed(mark, \.label, drawing: drawn)
    }

    /// The mark's period during the camera's first start: ``markPeriod`` with Standard, the
    /// theme's accent (its text color) in another theme, as ``fact`` is.
    ///
    /// - Parameter drawn: The theme drawn and its palette; the theme drawn now by default.
    /// - Returns: The color.
    static func startMarkPeriod(
        drawing drawn: (theme: NopeTheme, palette: NopeThemePalette) = NopeThemeState.drawn
    ) -> Color {
        themed(markPeriod, \.accent, drawing: drawn)
    }

    /// The mark's period on the privacy cover, which is black in every theme: ``markPeriod``
    /// with Standard, the lighter of the theme's two colors in another theme
    /// (`NopeTheme.lighterColor`), such as Pink's pink or Purple's yellow.
    ///
    /// - Parameter drawn: The theme drawn and its palette; the theme drawn now by default.
    /// - Returns: The color.
    static func coverMarkPeriod(
        drawing drawn: (theme: NopeTheme, palette: NopeThemePalette) = NopeThemeState.drawn
    ) -> Color {
        drawn.theme.isStandard ? markPeriod : Color(drawn.theme.lighterColor)
    }

    /// Every color token whose name is a row of docs/design/tokens.md, for the tests and the
    /// gallery. The colors this file adds are in ``additional``.
    static var all: [(name: String, color: Color)] {
        [
            ("fact", fact), ("warning", warning), ("controlFill", controlFill), ("selectedFill", selectedFill),
            ("label", label), ("labelSecondary", labelSecondary), ("stripIdle", stripIdle),
            ("destructive", destructive), ("night", night), ("nightOutline", nightOutline), ("peaking", peaking),
            ("launchBackground", launchBackground), ("mark", mark), ("markPeriod", markPeriod),
            ("background", background), ("panel", panel), ("primaryActionFill", primaryActionFill),
            ("primaryActionLabel", primaryActionLabel), ("labelSecondaryLight", labelSecondaryLight),
            ("labelSecondaryDark", labelSecondaryDark),
            ("disabledLabel", disabledLabel),
            ("disabledLabelHighContrast", disabledLabelHighContrast), ("disabledFill", disabledFill),
            ("zebraLight", zebraLight), ("zebraDark", zebraDark), ("bandHighlightsClipped", bandHighlightsClipped),
            ("bandNearClipping", bandNearClipping), ("bandBright", bandBright), ("bandMiddleGray", bandMiddleGray),
            ("bandDeepShadows", bandDeepShadows), ("bandShadowsClipped", bandShadowsClipped),
        ]
    }

    /// The color tokens that aren't in docs/design/tokens.md.
    static var additional: [(name: String, color: Color)] {
        [
            ("nightOutlineUnderMultiply", nightOutlineUnderMultiply), ("controlFillNight", controlFillNight),
            ("swipeFillNight", swipeFillNight), ("swipeFillDelete", swipeFillDelete), ("swipeFillLight", swipeFillLight),
            ("selectedLabel", selectedLabel), ("selectedLabelSecondary", selectedLabelSecondary),
            ("nightBackground", nightBackground), ("hairline", hairline), ("nightInk", nightInk),
            ("nightInkDark", nightInkDark), ("nightTrackUnderMultiply", nightTrackUnderMultiply),
            ("unmultiplied", unmultiplied), ("pictureGuide", pictureGuide), ("pictureGuideEdge", pictureGuideEdge),
            ("frameGuide", frameGuide), ("peakingRed", peakingRed), ("peakingGreen", peakingGreen),
            ("peakingBlue", peakingBlue), ("peakingWhite", peakingWhite),
            ("pictureEmpty", pictureEmpty), ("viewfinderPlaceholder", viewfinderPlaceholder),
            ("privacyCover", privacyCover), ("hitArea", hitArea),
            ("warningFill", warningFill), ("stopFill", stopFill), ("markInk", markInk),
            ("nightDisabledLabelUnderMultiply", nightDisabledLabelUnderMultiply),
            ("nightDisabledFillUnderMultiply", nightDisabledFillUnderMultiply),
            ("prominentFill", prominentFill),
        ]
    }
}

extension NopeColor {
    /// An 8-bit sRGB color from NopeCore, drawn: a theme's own color, for a view that shows a
    /// theme as it looks whatever theme is drawn now, such as a theme's tile in the Appearance
    /// sheet. Views use this instead of `Color(red:green:blue:)`.
    ///
    /// - Parameter rgb: The color.
    /// - Returns: The color in sRGB.
    static func swatch(_ rgb: NopeRGB) -> Color {
        Color(rgb)
    }
}

extension Color {
    /// A theme color, drawn in sRGB. Used through the tokens only (``NopeColor/swatch(_:)``).
    ///
    /// - Parameter rgb: The 8-bit sRGB color.
    fileprivate init(_ rgb: NopeRGB) {
        let components = rgb.components
        self.init(.sRGB, red: components.red, green: components.green, blue: components.blue)
    }
}

/// The backgrounds of things drawn over the picture (docs/design/tokens.md, "Materials").
///
/// Apply one with `nopeBackground(_:in:)`:
///
/// ```swift
/// card.nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.large))
/// ```
///
/// Every background over the live picture has one opacity, the person's Overlay Opacity: ``backing``,
/// the backing under ``tile`` and ``rowOverlay`` (issues #250, #446). Q's panel is ``solid`` (issue
/// #264), and the viewer and Compare keep ``photoBacking``.
enum NopeMaterial: CaseIterable, Sendable {
    /// The shared token over the live picture: the system's ultra-thin material under
    /// ``NopeColor/panel`` (black with Standard) at the person's Overlay Opacity (issue #446;
    /// ``SwiftUICore/EnvironmentValues/overlayOpacity``); solid with Reduce
    /// Transparency, Increase Contrast or in Night Mode. Everything on the picture: cards, the
    /// readout row's meter scale, dials, hints, notices in the note and line forms, the live aids,
    /// the false color legend and the status over the picture.
    case backing

    /// Solid ``NopeColor/panel`` (black with Standard): Q's panel, which sits over both the
    /// controls and the picture (issue #264), and the notice banner and pause messages, which
    /// must be readable over any scene.
    case solid

    /// A 30% system gray over ``backing``, fainter with an Overlay Opacity under the default
    /// (``tileFillOpacity(at:)``): tiles and buttons in dials, the readout tiles, and the
    /// tiles inside Q. In a theme other than Standard the gray is the theme's
    /// ``NopeColor/controlFill``, at the same 30% over the backing, and solid with Reduce
    /// Transparency or Increase Contrast (``tileOverlay(isSolid:opacity:)``). Inside a ``solid``
    /// background (Q) its backing is the solid panel, so nothing behind Q shows through it.
    case tile

    /// ``NopeColor/background`` (black with Standard) at the person's Overlay Opacity: the lens row and
    /// drive strip where they overlay the picture on the smallest iPhones. Solid in the same
    /// cases as ``backing``.
    case rowOverlay

    /// ``backing`` as it was before issue #250, at ``photoBackingDimming`` and translucent in
    /// Night Mode: the capsules over a photo in the Last Photo viewer and Compare. They cover a
    /// saved photo, not the live picture, so issue #250 leaves them as they were
    /// (docs/design/release-1.1-final.md, section 25, "Sheets, the viewer, Compare").
    case photoBacking

    /// The first value of Overlay Opacity, 90% in every theme and with Custom colors (issue #446;
    /// the maintainer's decision of 2026-12-30): the lowest one value at which the text of every
    /// built-in theme passes (``passingDimming(for:)``). `FactorySettingsConfig` sets the same
    /// value, which a unit test compares: this file is also built without it.
    static let defaultOverlayOpacity: Double = 0.9

    /// Themed. ``passingDimming(for:)`` for the theme drawn now.
    static var passingDimming: Double { passingDimming(for: NopeThemeState.drawn.theme.identifier) }

    /// The lowest opacity of the panel over the live picture at which a theme's text passes
    /// (issue #250; decision 138). Before Overlay Opacity (issue #446) the panels were drawn at it;
    /// now it is where the text's thin edge starts (``showsEdge(opacity:isSolid:for:)``):
    /// 80% with Standard, 88% with Blue and White, 90% with the other provided themes and Custom.
    /// The dark themes of 1.2.0 (issue #257) follow the same rule: 84% with Dark Pink, Dark Red
    /// and Dark Blue, 86% with Dark Green, Dark Orange and Dark Gray, 90% with Dark Purple.
    ///
    /// Chosen from the secondary text color of each theme, drawn on the panel at this opacity over
    /// a white and over a black scene: the lowest value in steps of 2 at which it keeps 4.5:1
    /// (WCAG 2.2, 1.4.3) with a margin of 0.15 by calculation (`OverlayContrastTests`), then measured through the
    /// transparency on the simulated camera's white and black scenes (`OverlayContrastUITests`).
    /// Standard's secondary gray keeps 5.8:1 at 80%; the themes' secondary text is worked out
    /// against 90% (`NopeThemePalette.panelBackingOpacity`) and has little room below it. Custom
    /// colors keep 90%: their secondary text is worked out to 4.5:1 at that value, and a pair at
    /// that limit would fall below it at a lower one.
    ///
    /// - Parameter theme: The theme's identifier.
    /// - Returns: The opacity, 0 to 1.
    static func passingDimming(for theme: NopeTheme.Identifier) -> Double {
        switch theme {
        case .standard: 0.8
        case .darkHotPink, .darkRed, .darkBlue: 0.84
        case .darkGreen, .darkOrange, .darkGray: 0.86
        case .blue, .white: 0.88
        case .hotPink, .green, .red, .orange, .purpleAndYellow, .darkPurpleAndYellow, .gray, .custom: 0.9
        }
    }

    /// The opacity of the black over the material in ``photoBacking``: 90%, the backing's value
    /// before issue #250. The 0.3.0 iPad accessibility audit reported text on a 75% backing as low
    /// contrast; 90% passed.
    static let photoBackingDimming: Double = 0.9

    #if DEBUG
    /// Debug builds only: `-NopeSimulatedReduceTransparency YES` draws every material as with
    /// Reduce Transparency, for the UI tests, which can't turn the system setting on (it has no
    /// launch argument). It simulates the setting; it turns no feature on or off. The edge fades
    /// follow it too (`EdgeFadeRule`).
    static var simulatesReduceTransparency: Bool {
        UserDefaults.standard.bool(forKey: "NopeSimulatedReduceTransparency")
    }
    #else
    /// Release builds: always the system's Reduce Transparency.
    static let simulatesReduceTransparency = false
    #endif

    /// The opacity of the system gray in ``tile``: 30%, at the default Overlay Opacity and above.
    static let tileFillOpacity: Double = 0.3

    /// The share of its usual strength that what lies under or over the panel keeps at an Overlay
    /// Opacity (issue #446): the system material and the tiles' gray. All of it at the default and
    /// above; below, as much less as the panel, so that at 10% a background is almost gone and not
    /// a clear panel over a blurred picture.
    ///
    /// - Parameter opacity: The Overlay Opacity, 0.1 to 1.
    /// - Returns: The share, 0 to 1.
    static func strength(at opacity: Double) -> Double { min(opacity / defaultOverlayOpacity, 1) }

    /// The opacity of the gray of ``tile`` at an Overlay Opacity: ``tileFillOpacity`` at its
    /// ``strength(at:)``.
    ///
    /// - Parameter opacity: The Overlay Opacity, 0.1 to 1.
    /// - Returns: The gray's opacity, 0 to 0.3.
    static func tileFillOpacity(at opacity: Double) -> Double { tileFillOpacity * strength(at: opacity) }

    /// Whether the text and symbols on a background over the picture get a thin edge in the panel's
    /// color: at an Overlay Opacity under the theme's passing one, where a bright scene (with light
    /// text) or a dark one (with dark text) could hide them (the maintainer's decision of
    /// 2026-12-30). Never on a solid background.
    ///
    /// - Parameters:
    ///   - opacity: The Overlay Opacity, 0.1 to 1.
    ///   - isSolid: Whether the background is solid (``isSolid(reduceTransparency:increaseContrast:isNightMode:)``).
    ///   - theme: The theme's identifier.
    /// - Returns: `true` when the edge shows.
    static func showsEdge(opacity: Double, isSolid: Bool, for theme: NopeTheme.Identifier) -> Bool {
        !isSolid && opacity < passingDimming(for: theme)
    }

    /// How strongly a mark on the picture (a line of the grid, the level, a frame guide, the focus
    /// square) is drawn at an Overlay Opacity, as a share of its full strength (issue #446; the
    /// maintainer's decision of 2026-12-30). Each mark has a scale of its own: its lowest passing
    /// strength at the default, full strength at 100%, and below the default fainter with the
    /// backgrounds. Full strength where backgrounds are solid.
    ///
    /// - Parameters:
    ///   - passing: The mark's lowest passing strength, 0 to 1 (`PictureMark.passingStrength`).
    ///   - opacity: The Overlay Opacity, 0.1 to 1.
    ///   - isSolid: Whether backgrounds over the picture are solid.
    /// - Returns: The share, 0 to 1.
    static func markStrength(passing: Double, opacity: Double, isSolid: Bool) -> Double {
        if isSolid { return 1 }
        guard opacity > defaultOverlayOpacity else { return passing * strength(at: opacity) }
        return passing + (1 - passing) * (opacity - defaultOverlayOpacity) / (1 - defaultOverlayOpacity)
    }

    /// The material's name in docs/design/tokens.md.
    var name: String {
        switch self {
        case .backing: "backing"
        case .solid: "solid"
        case .tile: "tile"
        case .rowOverlay: "rowOverlay"
        case .photoBacking: "photoBacking"
        }
    }

    /// Whether the material is drawn solid instead of translucent: always for ``solid``; for
    /// ``backing``, the backing under ``tile`` and ``rowOverlay`` with Reduce Transparency,
    /// Increase Contrast or in Night Mode (issue #250; decision 140: Night Mode is red on solid
    /// black); for ``photoBacking`` with Reduce Transparency or Increase Contrast, as before 1.1.0.
    ///
    /// - Parameters:
    ///   - reduceTransparency: Whether Reduce Transparency is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    ///   - isNightMode: Whether Night Mode is on.
    /// - Returns: `true` when the material is solid.
    func isSolid(reduceTransparency: Bool, increaseContrast: Bool, isNightMode: Bool) -> Bool {
        switch self {
        case .solid: true
        case .photoBacking: reduceTransparency || increaseContrast
        case .backing, .tile, .rowOverlay: reduceTransparency || increaseContrast || isNightMode
        }
    }

    /// The surface a material puts under its content (``NopeSurface``): ``NopeSurface/solid``
    /// for ``solid``, ``NopeSurface/picture`` for the materials over the live picture, and
    /// `nil` for ``tile`` and ``photoBacking``, which leave the surface they are drawn on.
    var surface: NopeSurface? {
        switch self {
        case .solid: .solid
        case .backing, .rowOverlay: .picture
        case .tile, .photoBacking: nil
        }
    }

    /// Themed. The gray of ``tile``: the system gray with Standard (on watchOS, which has no
    /// `UIColor.systemGray`, SwiftUI's gray); the theme's ``NopeColor/controlFill`` otherwise.
    static var tileGray: Color {
        guard NopeColor.isStandardTheme else { return NopeColor.controlFill }
        #if os(watchOS)
        return Color.gray
        #else
        return Color(uiColor: .systemGray)
        #endif
    }

    /// What ``tile`` draws over its backing: ``tileGray`` at ``tileFillOpacity``. In a theme
    /// other than Standard a solid backing (Reduce Transparency, Increase Contrast) gets the solid
    /// control fill instead, so the tile is the theme's button fill exactly (release-1.1.md,
    /// 13.12, item 3); Standard keeps 1.0.0's 30% gray over the solid black.
    ///
    /// - Parameters:
    ///   - isSolid: Whether the backing is solid.
    ///   - opacity: The Overlay Opacity, 0.1 to 1. The default by default, and what a tile on a
    ///     solid surface takes.
    /// - Returns: The overlay's color.
    static func tileOverlay(isSolid: Bool, opacity: Double = defaultOverlayOpacity) -> Color {
        if isSolid { return NopeColor.isStandardTheme ? tileGray.opacity(tileFillOpacity) : tileGray }
        return tileGray.opacity(tileFillOpacity(at: opacity))
    }
}

/// What a view is drawn on, as far as the materials know: set by ``NopeMaterialBackground`` on
/// its content. A control reads it to draw a color meant for the live picture only where the
/// picture can show through behind it (issue #250).
enum NopeSurface: Sendable {
    /// A page, a sheet or the camera's own rows: not a material.
    case page

    /// A material over the live picture: ``NopeMaterial/backing`` or ``NopeMaterial/rowOverlay``.
    case picture

    /// A solid material, such as Q's panel (``NopeMaterial/solid``).
    case solid
}

extension EnvironmentValues {
    /// The surface the view is drawn on (``NopeSurface``); ``NopeSurface/page`` outside any
    /// material.
    @Entry var nopeSurface: NopeSurface = .page

    /// Whether night mode is on, for views that need a different color in it
    /// (``CameraColor``) and for the materials, which are solid in it. Set by
    /// ``NightModeStyle``. Declared here, beside the materials that read it, because this file is
    /// also built on its own into targets without the rest of NopeUI.
    @Entry var isNightMode = false

    /// How solid the backgrounds over the live picture are (Overlay Opacity, issue #446), 0.1 to
    /// 1: the camera screen sets the person's choice, and the setting's page shows its sample with
    /// it. The default elsewhere. Here for the same reason as ``isNightMode``.
    @Entry var overlayOpacity = NopeMaterial.defaultOverlayOpacity

    /// Whether buttons lie on the live picture itself, with no row behind them, as a wide video's
    /// lens row does: their fill then follows Overlay Opacity (``NopeOnPictureFill``).
    @Entry var controlsLieOnPicture = false
}

/// Draws a ``NopeMaterial`` behind content, in a shape, following Reduce Transparency,
/// Increase Contrast and Night Mode.
struct NopeMaterialBackground<S: Shape>: ViewModifier {
    /// The material.
    let material: NopeMaterial

    /// The background's shape.
    let shape: S

    /// Whether Reduce Transparency is on.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether Night Mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// The surface this background is drawn on.
    @Environment(\.nopeSurface) private var surface

    /// The person's Overlay Opacity.
    @Environment(\.overlayOpacity) private var opacity

    /// Creates the background.
    ///
    /// - Parameters:
    ///   - material: The material.
    ///   - shape: The background's shape.
    init(material: NopeMaterial, shape: S) {
        self.material = material
        self.shape = shape
    }

    /// Whether the material is solid in this environment. Debug builds also follow
    /// `-NopeSimulatedReduceTransparency YES` (``NopeMaterial/simulatesReduceTransparency``),
    /// for the UI tests, which can't turn the system setting on.
    private var isSolid: Bool {
        material.isSolid(
            reduceTransparency: reduceTransparency || NopeMaterial.simulatesReduceTransparency,
            increaseContrast: contrast == .increased, isNightMode: isNightMode)
    }

    /// Whether the content gets the thin edge: only on what follows Overlay Opacity, so not on
    /// Q's panel, its tiles or a saved photo's labels.
    private var showsEdge: Bool {
        guard material != .solid, material != .photoBacking, surface != .solid else { return false }
        return NopeMaterial.showsEdge(opacity: opacity, isSolid: isSolid, for: NopeThemeState.drawn.theme.identifier)
    }

    /// Puts the material behind the content, and tells the content what it is drawn on.
    ///
    /// - Parameter content: The content.
    func body(content: Content) -> some View {
        content
            .environment(\.nopeSurface, material.surface ?? surface)
            .modifier(NopeThinEdge(isShown: showsEdge))
            .background {
                switch material {
                case .backing:
                    backing(dimming: opacity, strength: NopeMaterial.strength(at: opacity))
                case .solid:
                    shape.fill(NopeColor.panel)
                case .tile:
                    tile
                case .rowOverlay:
                    shape.fill(NopeColor.background.opacity(isSolid ? 1 : opacity))
                case .photoBacking:
                    backing(dimming: NopeMaterial.photoBackingDimming, strength: 1)
                }
            }
    }

    /// A tile: its gray over the backing. On a solid surface (Q's panel) the backing is the solid
    /// panel, so nothing behind the panel shows through the tile (issue #264); the gray stays as
    /// the accessibility settings and Night Mode have it.
    @ViewBuilder private var tile: some View {
        if surface == .solid {
            shape.fill(NopeColor.panel).overlay(shape.fill(NopeMaterial.tileOverlay(isSolid: isSolid)))
        } else {
            backing(dimming: opacity, strength: NopeMaterial.strength(at: opacity))
                .overlay(shape.fill(NopeMaterial.tileOverlay(isSolid: isSolid, opacity: opacity)))
        }
    }

    /// The backing: the dimmed material, or the solid panel.
    ///
    /// - Parameters:
    ///   - dimming: The opacity of the panel over the material.
    ///   - strength: The opacity of the material itself (``NopeMaterial/strength(at:)``).
    @ViewBuilder private func backing(dimming: Double, strength: Double) -> some View {
        if isSolid {
            shape.fill(NopeColor.panel)
        } else {
            shape.fill(.ultraThinMaterial.opacity(strength)).overlay(shape.fill(NopeColor.panel.opacity(dimming)))
        }
    }
}

/// A thin edge in the panel's color around text and symbols, for a background over the picture
/// that is more transparent than the theme's text allows (issue #446;
/// ``NopeMaterial/showsEdge(opacity:isSolid:for:)``): black around Standard's white text.
///
/// Two shadows without an offset: one is too soft at the letters' sides to read as an edge.
struct NopeThinEdge: ViewModifier {
    /// Whether the edge shows. Without it the content is drawn as it is, with no shadow at all.
    let isShown: Bool

    /// The shadows' radius, in points. This app's choice.
    static let radius: CGFloat = 0.6

    /// Creates the edge.
    ///
    /// - Parameter isShown: Whether the edge shows.
    init(isShown: Bool) {
        self.isShown = isShown
    }

    /// The content, with its edge.
    ///
    /// - Parameter content: The text and symbols.
    @ViewBuilder func body(content: Content) -> some View {
        if isShown {
            content
                .shadow(color: NopeColor.panel, radius: Self.radius)
                .shadow(color: NopeColor.panel, radius: Self.radius)
        } else {
            content
        }
    }
}

/// The fill of a button or of the lens group: solid on the camera's own rows, and at the person's
/// Overlay Opacity where it lies on the picture itself
/// (``SwiftUICore/EnvironmentValues/controlsLieOnPicture``; issue #446), solid there too with
/// Reduce Transparency, Increase Contrast or in Night Mode.
struct NopeOnPictureFill<S: Shape>: ViewModifier {
    /// The fill.
    let color: Color

    /// The button's shape.
    let shape: S

    /// Whether Reduce Transparency is on.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether Night Mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// The person's Overlay Opacity.
    @Environment(\.overlayOpacity) private var opacity

    /// Whether the button lies on the picture itself.
    @Environment(\.controlsLieOnPicture) private var liesOnPicture

    /// Creates the fill.
    ///
    /// - Parameters:
    ///   - color: The fill.
    ///   - shape: The button's shape.
    init(color: Color, shape: S) {
        self.color = color
        self.shape = shape
    }

    /// Whether the fill is solid here.
    private var isSolid: Bool {
        !liesOnPicture
            || NopeMaterial.backing.isSolid(
                reduceTransparency: reduceTransparency || NopeMaterial.simulatesReduceTransparency,
                increaseContrast: contrast == .increased, isNightMode: isNightMode)
    }

    /// The button's label over its fill.
    ///
    /// - Parameter content: The label.
    func body(content: Content) -> some View {
        content
            .modifier(
                NopeThinEdge(
                    isShown: NopeMaterial.showsEdge(
                        opacity: opacity, isSolid: isSolid, for: NopeThemeState.drawn.theme.identifier)))
            .background {
                if isSolid {
                    shape.fill(color)
                } else {
                    shape.fill(.ultraThinMaterial.opacity(NopeMaterial.strength(at: opacity)))
                        .overlay(shape.fill(color.opacity(opacity)))
                }
            }
    }
}

extension View {
    /// Puts a ``NopeMaterial`` behind the view, in a shape.
    ///
    /// - Parameters:
    ///   - material: The material.
    ///   - shape: The background's shape, for example `Capsule()` or a rounded rectangle with
    ///     ``NopeRadius/large``.
    func nopeBackground<S: Shape>(_ material: NopeMaterial, in shape: S) -> some View {
        modifier(NopeMaterialBackground(material: material, shape: shape))
    }

    /// Makes the view's hit target at least ``NopeSize/minTarget`` (44 points) in each direction,
    /// with the whole frame tappable, without changing how large it is drawn.
    func nopeHitTarget() -> some View {
        frame(minWidth: NopeSize.minTarget, minHeight: NopeSize.minTarget)
            .contentShape(.rect)
    }
}

/// Animations and their Reduce Motion forms (docs/design/tokens.md, "Motion").
///
/// Nothing moves by itself, pulses or blinks. Ask for the form that fits the person's setting:
///
/// ```swift
/// @Environment(\.accessibilityReduceMotion) private var reduceMotion
/// …
/// .animation(NopeMotion.panel(reduceMotion: reduceMotion), value: isOpen)
/// .transition(NopeMotion.panelTransition(reduceMotion: reduceMotion))
/// ```
enum NopeMotion {
    /// No animation, also where the system would add its own, as it does for what a button's
    /// release changes: Night Mode's switch in the Quick Menu, which goes straight from the theme
    /// to red and back. Not in tokens.md.
    static var instant: Transaction {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        return transaction
    }

    /// Snappy, 0.3 seconds: the Q panel, cards and dials appearing.
    static var panel: Animation { .snappy(duration: 0.3) }

    /// Snappy, 0.2 seconds: the selection fill moving between lenses or drive words.
    static var select: Animation { .snappy(duration: 0.2) }

    /// Ease in and out, 0.2 seconds: pills, chips, hints and clean view. The same with Reduce
    /// Motion, since a fade doesn't move.
    static var fade: Animation { .easeInOut(duration: 0.2) }

    /// The panel's animation for the person's setting: ``panel``, or with Reduce Motion a 0.2-second
    /// crossfade (``fade``); pair it with ``panelTransition(reduceMotion:)``.
    ///
    /// - Parameter reduceMotion: Whether Reduce Motion is on.
    /// - Returns: The animation.
    static func panel(reduceMotion: Bool) -> Animation {
        reduceMotion ? fade : panel
    }

    /// How a panel, card or dial enters and leaves: rising from the bottom edge with a fade, or with
    /// Reduce Motion only a fade.
    ///
    /// - Parameter reduceMotion: Whether Reduce Motion is on.
    /// - Returns: The transition.
    static func panelTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    /// The selection's animation for the person's setting: ``select``, or with Reduce Motion none,
    /// so the fill switches without sliding.
    ///
    /// - Parameter reduceMotion: Whether Reduce Motion is on.
    /// - Returns: The animation, or `nil` for none.
    static func select(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : select
    }

    /// How long the focus square and Lock stay after a tap before they fade: 3 seconds
    /// (docs/design/device-feedback-1.0.md, section 5). Provisional until device check F1, which
    /// may set it between 2 and 5 seconds. A locked square never fades, and nothing fades while
    /// VoiceOver or Switch Control is on (``FocusAidLinger``).
    static let focusAidLinger: Duration = .seconds(3)

    /// The opacity of a custom button while it is pressed: 70%.
    static let pressedOpacity: Double = 0.7

    /// The scale of a custom button while it is pressed: 97%; none with Reduce Motion.
    static let pressedScale: CGFloat = 0.97

    /// The share of the way from the background to the control fill for the fill of a disabled
    /// control: 0.40, 1.0.0's disabled opacity, kept only as that share (issue #142;
    /// release-1.1.md, 18.1). No control is drawn at an opacity when disabled: its text and
    /// symbols take ``NopeColor/disabledLabel`` and its fill ``NopeColor/disabledFill``. The same
    /// value as `NopeThemePalette.disabledFillShare`, which works out each theme's fill.
    static let disabledFillShare: Double = NopeThemePalette.disabledFillShare

    /// A button's scale for its press state.
    ///
    /// - Parameters:
    ///   - isPressed: Whether the button is pressed.
    ///   - reduceMotion: Whether Reduce Motion is on.
    /// - Returns: ``pressedScale`` while pressed without Reduce Motion, otherwise 1.
    static func scale(isPressed: Bool, reduceMotion: Bool) -> CGFloat {
        isPressed && !reduceMotion ? pressedScale : 1
    }

    /// A button's opacity for its press state. A disabled button isn't dimmed by an opacity: the
    /// button styles draw it in the disabled colors (``NopeControlAppearance``).
    ///
    /// - Parameter isPressed: Whether the button is pressed.
    /// - Returns: ``pressedOpacity`` while pressed, otherwise 1.
    static func opacity(isPressed: Bool) -> Double {
        isPressed ? pressedOpacity : 1
    }

    /// Every animation token with its name in docs/design/tokens.md, for the tests.
    static var all: [(name: String, animation: Animation)] {
        [("panel", panel), ("select", select), ("fade", fade)]
    }
}

/// The haptics, all played through `sensoryFeedback`, each paired with something seen and a
/// VoiceOver announcement (docs/design/tokens.md, "Haptics").
///
/// ```swift
/// .sensoryFeedback(NopeHaptic.driveModeChanged, trigger: driveMode)
/// ```
enum NopeHaptic {
    /// The shutter is pressed.
    static var shutter: SensoryFeedback { .impact }

    /// A photo was saved.
    static var saved: SensoryFeedback { .impact(weight: .light) }

    /// A photo wasn't saved.
    static var notSaved: SensoryFeedback { .error }

    /// A recording started, or stopped.
    static var recordingChanged: SensoryFeedback { .impact }

    /// The camera changed between Photo and Video.
    static var cameraModeChanged: SensoryFeedback { .selection }

    /// The lens changed.
    static var lensChanged: SensoryFeedback { .selection }

    /// A manual control was held and went back to Auto.
    static var controlToAuto: SensoryFeedback { .impact(weight: .light) }

    /// One second of a countdown passed.
    static var countdownSecond: SensoryFeedback { .impact(weight: .light) }

    /// The two feedbacks the level tap can use (docs/design/level-haptic.md, section 3).
    enum LevelTap: Equatable {
        /// `.alignment`: an item coming into alignment. The default.
        case alignment

        /// `.impact(flexibility: .rigid, intensity: 0.6)`: a short, crisp tap unlike the others
        /// in the app, for use only if the device check finds `.alignment` can't be felt on
        /// iPhone (section 10, check 1).
        case rigidFallback

        /// The feedback this choice plays.
        var feedback: SensoryFeedback {
            switch self {
            case .alignment: .alignment
            case .rigidFallback: .impact(flexibility: .rigid, intensity: 0.6)
            }
        }
    }

    /// Which feedback the level tap uses. Switching to the fallback is this one line, after the
    /// device check (docs/design/level-haptic.md, sections 3 and 10).
    static let levelTap: LevelTap = .alignment

    /// The level became level: the horizon level or the top-down level
    /// (docs/design/level-haptic.md).
    static var levelReached: SensoryFeedback { levelTap.feedback }

    /// All Auto returned every manual control to auto.
    static var allAuto: SensoryFeedback { .success }

    /// The drive mode changed (new in 1.0.0, extending the lens rule).
    static var driveModeChanged: SensoryFeedback { .selection }

    /// Manual Controls turned on or off (new in 1.0.0, extending the lens rule).
    static var manualControlsChanged: SensoryFeedback { .selection }

    /// The controls were locked, or unlocked (issue #22): the finger that holds the pill covers it.
    static var controlsLockChanged: SensoryFeedback { .impact }

    /// Each photo of a burst after the first: one light tap, beside the count on the card and
    /// the system's shutter sound (docs/design/BURST.md, 4.3).
    static var burstFrame: SensoryFeedback { .impact(weight: .light, intensity: 0.6) }
}

// MARK: - Exposure aids (issue #207)

extension NopeColor {
    /// The light stripe of the zebras (`#F2F2F2`), 3 points wide beside ``zebraDark``, so the
    /// stripes show on bright and on mid-tone areas (docs/design/release-1.1-final.md, 12.2).
    /// Fixed.
    static var zebraLight: Color { Color(.sRGB, white: 0xF2 / 255) }

    /// The dark stripe of the zebras (`#1A1A1A`). Fixed.
    static var zebraDark: Color { Color(.sRGB, white: 0x1A / 255) }

    /// False color's "Highlights clipped" band: red (`#FF3B30`, 5.9:1 on black). Fixed.
    static var bandHighlightsClipped: Color { Color(.sRGB, red: 1, green: 0x3B / 255, blue: 0x30 / 255) }

    /// False color's "Near clipping" band: orange (`#FF9500`, 9.6:1 on black). Fixed.
    static var bandNearClipping: Color { Color(.sRGB, red: 1, green: 0x95 / 255, blue: 0) }

    /// False color's "Bright" band: yellow (`#FFD60A`, 14.9:1 on black). The band's content, not a
    /// status color. Fixed.
    static var bandBright: Color { Color(.sRGB, red: 1, green: 0xD6 / 255, blue: 0x0A / 255) }

    /// False color's "Middle gray" band: green (`#30D158`, 10.4:1 on black). Fixed.
    static var bandMiddleGray: Color { Color(.sRGB, red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255) }

    /// False color's "Deep shadows" band: blue (`#0A84FF`, 5.8:1 on black). Fixed.
    static var bandDeepShadows: Color { Color(.sRGB, red: 0x0A / 255, green: 0x84 / 255, blue: 1) }

    /// False color's "Shadows clipped" band: violet (`#BF5AF2`, 6.0:1 on black). Fixed.
    static var bandShadowsClipped: Color { Color(.sRGB, red: 0xBF / 255, green: 0x5A / 255, blue: 0xF2 / 255) }
}
