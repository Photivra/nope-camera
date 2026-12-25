import NopeCore
import SwiftUI

/// One button per rear lens, such as 0.5×, 1× and 5×. The selected lens is filled white and
/// bold, and marked selected for VoiceOver; a lens without Bayer RAW says "No RAW", with the
/// reason as its hint (issue #1, "Lenses"). It stays selectable, because its labeled fallback is
/// still a photo. The front camera has its own button (``CameraFlipButton``); on a device with
/// two front cameras, the group shows the front lenses (0.5×, 1×) in place of the rear ones while
/// a front lens is in use (``shown(_:selected:)``).
///
/// The buttons sit in one capsule group with ``NopeColor/controlFill``, the selected lens filled
/// white (docs/design/BUILD-SPEC.md, 3.1): side by side in the lens row, one above the other in
/// the column layout. Each lens's 36-point capsule (or two-line item, for a lens without RAW)
/// sits in its 44-point target, so neighbors' items are at least ``NopeSpace/xxs`` apart inside
/// the group.
///
/// With more than one lens, a slide along the row selects a lens (issue #239;
/// docs/design/release-1.1-final.md, section 17; ``SelectionSlide``): an outline follows the
/// finger from lens to lens, and the lens changes once, on lift, with the haptic and the
/// announcement a tap gives. Only the lens items take part; while the lens can't be changed
/// (``LensBusyState``) no slide runs. A tap works as before.
///
/// A group of one lens that is in use, a device's only rear lens, is shown as the lens label
/// (``LensInfoLabel``) in the group's place instead of a button: there is nothing to choose
/// (issue #302; docs/design/release-1.2.md, section 3.3). While the front camera is in use, that
/// one rear lens stays a button, not selected, so a tap returns to it.
struct LensButtons: View {
    /// The lenses, in display order.
    let lenses: [Lens]

    /// The selected lens's identifier.
    let selectedID: Lens.ID?

    /// Whether the buttons are stacked in a column.
    let isVertical: Bool

    /// Called with a lens's identifier when it is pressed.
    let select: (Lens.ID) -> Void

    /// Creates the lens buttons.
    ///
    /// - Parameters:
    ///   - lenses: The lenses, in display order.
    ///   - selectedID: The selected lens's identifier.
    ///   - isVertical: Whether the buttons are stacked in a column.
    ///   - select: Called with a lens's identifier when it is pressed.
    init(lenses: [Lens], selectedID: Lens.ID?, isVertical: Bool = false, select: @escaping (Lens.ID) -> Void) {
        self.lenses = lenses
        self.selectedID = selectedID
        self.isVertical = isVertical
        self.select = select
    }

    /// The buttons, or the lens label for a one-lens group in use (``LensGroupContent``).
    var body: some View {
        switch LensGroupContent.resolve(lenses, selectedID: selectedID) {
        case .label(let lens):
            LensInfoLabel(lens: lens)
        case .buttons:
            group
        }
    }

    /// The buttons in their capsule group.
    private var group: some View {
        Group {
            if isVertical {
                VStack(spacing: 0) { buttons }
                    .padding(.horizontal, NopeSpace.xxs)
            } else {
                HStack(spacing: NopeSpace.xxs) { buttons }
                    .padding(.horizontal, NopeSpace.xxs)
            }
        }
        // Each lens is 36 points high in its 44-point target, so the group is 44 points across
        // with the selected lens inset 4 points (docs/design/tokens.md, "lensItem").
        .background(groupFill, in: Capsule())
        .overlay {
            if isNightMode || contrast == .increased {
                Capsule().strokeBorder(isNightMode ? NopeColor.nightOutlineUnderMultiply : NopeColor.labelSecondary, lineWidth: NopeSize.outline)
            }
        }
        .sensoryFeedback(NopeHaptic.lensChanged, trigger: selectedID)
        .selectionSlideRow(
            axis: isVertical ? .vertical : .horizontal, isEnabled: slides, selectedID: selectedID, space: "lensButtonsSlide"
        ) { id in
            // The busy state is checked again on lift: a slide under way when the lens became
            // busy has been dropped already, so this only guards the moment between.
            guard !busy.isDisabled else { return }
            select(id)
        }
    }

    /// The lens controls' busy state: no slide while the lens can't be changed.
    @Environment(\.lensBusy) private var busy

    /// Whether a slide may run: more than one lens, and the lens can be changed.
    private var slides: Bool {
        lenses.count > 1 && !busy.isDisabled
    }

    /// Whether night mode is on: the group is outlined instead of filled.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on: the group gets an outline.
    @Environment(\.colorSchemeContrast) private var contrast

    /// The group's fill: the control fill, or near black in night mode.
    private var groupFill: Color {
        isNightMode ? NopeColor.controlFillNight : NopeColor.controlFill
    }

    /// One button per lens.
    private var buttons: some View {
        ForEach(lenses) { lens in
            LensButton(lens: lens, isSelected: lens.id == selectedID) { select(lens.id) }
                .uprightUnit()
                .selectionSlideItem(lens.id)
        }
    }

    /// The rear lenses, in display order: every lens except the front camera.
    ///
    /// - Parameter lenses: All lenses.
    static func rear(_ lenses: [Lens]) -> [Lens] {
        lenses.filter { $0.kind != .front }
    }

    /// The lenses the group shows: the rear lenses, or the front lenses in their place while one
    /// is in use on a device with a choice of front lens (`CameraSwitch.lensGroup(lenses:selected:)`).
    ///
    /// - Parameters:
    ///   - lenses: All lenses.
    ///   - selected: The lens in use, or `nil`.
    static func shown(_ lenses: [Lens], selected: Lens?) -> [Lens] {
        CameraSwitch.lensGroup(lenses: lenses, selected: selected)
    }
}

/// One lens button: its magnification (or name), and "No RAW" when it has no Bayer RAW. While the
/// lens can't be changed (``LensBusyState``), it is disabled unless it is the lens in use.
///
/// A lens with Bayer RAW is a one-line capsule. A lens without it is the two-line lens item
/// (``LensTwoLineStyle``; docs/design/release-1.1-final.md, section 2; issue #219): "1×" over
/// "No RAW" with ``NopeSpace/lensLines`` between them, in a rounded rectangle, so the second line
/// is not in a capsule's curve.
struct LensButton: View {
    /// The lens.
    let lens: Lens

    /// Whether the lens is in use.
    let isSelected: Bool

    /// Called when the button is pressed.
    let action: () -> Void

    /// Which way up the person holds the device: sideways, the two-line item is narrowed so that,
    /// turned upright, it keeps the lens group 44 points thick.
    @Environment(\.cameraUprightRotation) private var rotation

    /// Whether Show No RAW on Lens Buttons is on (issue #267): with it off, a lens without RAW is
    /// the one-line capsule too.
    @Environment(\.showsNoRAWOnLensButtons) private var showsNoRAW

    /// Creates a lens button.
    ///
    /// - Parameters:
    ///   - lens: The lens.
    ///   - isSelected: Whether the lens is in use.
    ///   - action: Called when the button is pressed.
    init(lens: Lens, isSelected: Bool, action: @escaping () -> Void) {
        self.lens = lens
        self.isSelected = isSelected
        self.action = action
    }

    /// The button.
    var body: some View {
        styledButton
            .accessibilityLabel(Text(verbatim: LensName.string(for: lens)))
            .accessibilityValue(title)
            // Disabled while the lens can't be changed, unless it is the lens in use (issue #96).
            .lensBusyControl(isSelected: isSelected, hint: lens.supportsBayerRAW ? nil : Self.noRAWHint)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityInputLabels([title, Text(verbatim: LensName.string(for: lens))])
            .accessibilityShowsLargeContentViewer()
    }

    /// The capsule for a lens with Bayer RAW, or the two-line lens item for one without while
    /// Show No RAW on Lens Buttons is on (issue #267).
    @ViewBuilder private var styledButton: some View {
        if !LensNoRAWLabel.isShown(for: lens, isOn: showsNoRAW) {
            Button(action: action) {
                title
                    .font(NopeFont.lens)
                    .selectionSlideLabel(isSelected: isSelected)
                    // At least 40 points wide with 4 points each side (docs/design/tokens.md,
                    // "lensItem"; the design's lenses). With the compact capsule's 12 points each
                    // side "0.5×" was 53 points wide; turned upright while the iPhone is sideways,
                    // that width became the lens group's height, past the 44-point row, and the
                    // group touched the picture's lower edge.
                    .frame(minWidth: NopeSize.lensItemMinWidth - 2 * NopeSpace.xxs)
                    // Sideways the capsule's width becomes the lens group's thickness. At the
                    // extra extra extra large text size "0.5×" made the group 49.7 points thick
                    // (LensNoRAWUITests, testLensWithoutRAWAtTheLargestButtonTextSize), so
                    // sideways the title is drawn at most at the extra large size: about 41
                    // points wide with the side padding. The Large Content Viewer shows it at
                    // full size.
                    .dynamicTypeSize(rotation.isSideways ? ...DynamicTypeSize.xLarge : ...DynamicTypeSize.accessibility5)
                    // The capsule's padding and height are set here rather than by the style, so
                    // the slide's outline (issue #239) is drawn on the visible capsule and not on
                    // the 44-point target. The capsule is the same size as with the style's padding.
                    .padding(.horizontal, NopeSpace.xxs)
                    .frame(minHeight: NopeSize.lensItem)
                    .selectionSlideOutline(in: Capsule())
            }
            .buttonStyle(
                NopeCapsuleStyle(isSelected: isSelected, size: NopeSize.lensItem, isCompact: true, idleFill: .group, labelPadding: 0))
        } else {
            Button(action: action) {
                LensTwoLineLabel(title: title, isSideways: rotation.isSideways)
                    .selectionSlideLabel(isSelected: isSelected)
            }
            .buttonStyle(LensTwoLineStyle(isSelected: isSelected, isSideways: rotation.isSideways))
        }
    }

    /// The visible title: "0.5×", "1×", "5×", or the lens's name.
    ///
    /// The number uses the person's locale (`FormatStyle`); the multiplication sign is a symbol
    /// used the same way in every launch language, so it isn't in the string catalog.
    private var title: Text {
        if let magnification = lens.magnification {
            Text(verbatim: magnification.formatted(.number.precision(.fractionLength(0...1))) + "×")
        } else {
            Text(verbatim: LensName.string(for: lens))
        }
    }

    /// Why a lens says "No RAW".
    static var noRAWHint: Text {
        Text(
            "This lens can't save unprocessed RAW. Its photos have some device processing.",
            tableName: "Honesty", bundle: .module,
            comment: "Explains the no-RAW fallback. Must not claim more than the English: the photo IS processed by the device.")
    }
}

/// A device's only rear lens while it is in use (issue #302; docs/design/release-1.2.md, section
/// 3.3, decision 172): the lens's magnification, or its name, and "No RAW" under it where the
/// lens can't save RAW, as text in the secondary label color (the full night red in night mode,
/// ``CameraColor``) on the backing used over the picture, with no capsule, in the frame the lens
/// group takes. It is information, not a control: nothing to press, no selected state, no haptic
/// and no slide, and the busy rule doesn't apply.
///
/// VoiceOver reads it as one static text, the lens's name with its magnification and "No RAW",
/// and the reason as its hint; Voice Control has nothing to tap. The Large Content Viewer shows
/// it.
struct LensInfoLabel: View {
    /// The lens.
    let lens: Lens

    /// Which way up the person holds the device: sideways the label is turned upright, as the
    /// lens items are.
    @Environment(\.cameraUprightRotation) private var rotation

    /// Whether Show No RAW on Lens Buttons is on (issue #267).
    @Environment(\.showsNoRAWOnLensButtons) private var showsNoRAW

    /// Creates the label.
    ///
    /// - Parameter lens: The lens in use.
    init(lens: Lens) {
        self.lens = lens
    }

    /// The label.
    var body: some View {
        content
            .foregroundStyle(CameraColor(NopeColor.labelSecondary))
            .padding(.horizontal, NopeSpace.xs)
            .frame(minHeight: NopeSize.lensItem)
            .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.lensItemTwoLine, style: .continuous))
            .frame(minHeight: NopeSize.minTarget)
            .uprightUnit()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: LensName.string(for: lens)))
            .accessibilityValue(spokenValue)
            .accessibilityHint(lens.supportsBayerRAW ? Text(verbatim: "") : LensButton.noRAWHint)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityShowsLargeContentViewer()
            .accessibilityIdentifier("lensLabel")
    }

    /// The magnification, or the name, over "No RAW" for a lens without RAW while Show No RAW on
    /// Lens Buttons is on (issue #267).
    @ViewBuilder private var content: some View {
        if !LensNoRAWLabel.isShown(for: lens, isOn: showsNoRAW) {
            title.font(NopeFont.lens)
        } else {
            LensTwoLineLabel(title: title, isSideways: rotation.isSideways)
        }
    }

    /// "1×", or the lens's name when it has no magnification.
    private var title: Text {
        Text(verbatim: LensName.magnificationLabel(for: lens) ?? LensName.string(for: lens))
    }

    /// What VoiceOver reads after the name: the magnification, and "No RAW" for a lens without
    /// RAW.
    private var spokenValue: Text {
        let magnification = LensName.magnificationLabel(for: lens).map { Text(verbatim: $0) }
        guard !lens.supportsBayerRAW else { return magnification ?? Text(verbatim: "") }
        let noRAW = Text("No RAW", tableName: "Honesty", bundle: .module, comment: "Under a lens button: this lens can't save RAW. RAW is a file format name.")
        guard let magnification else { return noRAW }
        return Text("\(magnification), \(noRAW)", bundle: .module, comment: "VoiceOver value of a lens without RAW: its magnification, then No RAW, such as 2×, No RAW.")
    }
}

/// The label of the two-line lens item: the magnification (or name) over "No RAW", with
/// ``NopeSpace/lensLines`` (2 points) between the lines (docs/design/release-1.1-final.md,
/// section 2; issue #219), and at least ``NopeSpace/noRAWInset`` (4 points) between the text and
/// the item's outline on each side (issue #266; docs/design/release-1.2.md, section 2.1).
///
/// Upright, the item is at least 40 points wide with ``NopeSpace/xs`` each side, set by
/// ``LensTwoLineStyle``, and the label keeps 4 points above and below, so the item grows from 36
/// to about 39 points, inside the 44-point row. Sideways, the button is turned upright, so its
/// width becomes the lens group's thickness: the label is 36 points wide (``NopeSize/lensItem``)
/// with 4 points each side, where "No RAW" would wrap to "No" over "RAW", so it says "RAW" struck
/// through instead (``NoRAWForm``, ``NoRAWStruckText``). The item grows along the row instead.
///
/// The label is drawn at most at the extra large text size. Its lines are a footnote and a
/// caption 2 line: 15 and 13 points at that size, 17 and 15 at the next (Apple Human Interface
/// Guidelines, "Typography", the Dynamic Type sizes for iOS). With the space between them and
/// 4 points above and below, the item is about 43 points high at the extra large size and about
/// 48 at the next, past the 44-point row (an estimate from SF's line height of about 1.19 times
/// the size; LensNoRAWUITests measures it). Before 1.2.0 it was drawn up to the extra extra large
/// size, with no space above and below. At the accessibility text sizes the scrolling layout's
/// lens rows (``LensRows``) are used, at full size, and the Large Content Viewer shows both lines
/// at every size.
struct LensTwoLineLabel: View {
    /// The magnification, or the lens's name.
    let title: Text

    /// Whether the iPhone is on its side.
    let isSideways: Bool

    /// The label's width while sideways: 36 points at the default text size, larger with the
    /// text, so "RAW" never breaks inside the word, and never past the 44-point row.
    @ScaledMetric(relativeTo: .caption2) private var sidewaysWidth: CGFloat = NopeSize.lensItem

    /// Creates the label.
    ///
    /// - Parameters:
    ///   - title: The magnification, or the lens's name.
    ///   - isSideways: Whether the iPhone is on its side.
    init(title: Text, isSideways: Bool) {
        self.title = title
        self.isSideways = isSideways
    }

    /// The label.
    var body: some View {
        let form = NoRAWForm.resolve(isSideways: isSideways)
        // The struck line runs a point past the word's frame, so the lines are a point further
        // apart there and keep 2 points between the title and the line's end.
        VStack(spacing: form == .struck ? NopeSpace.lensLines + NoRAWStrike.overshoot : NopeSpace.lensLines) {
            title
                .font(NopeFont.lens)
            switch form {
            case .words:
                Text("No RAW", tableName: "Honesty", bundle: .module, comment: "Under a lens button: this lens can't save RAW. RAW is a file format name.")
                    .font(NopeFont.readoutMode)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            case .struck:
                NoRAWStruckText()
                    .font(NopeFont.readoutMode)
            }
        }
        .padding(.vertical, NopeSpace.noRAWInset)
        .padding(.horizontal, isSideways ? NopeSpace.noRAWInset : 0)
        .frame(width: isSideways ? min(sidewaysWidth, NopeSize.minTarget) : nil)
        .frame(minWidth: isSideways ? nil : NopeSize.lensItemMinWidth - 2 * NopeSpace.xs)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// "RAW" struck through, the short form of "No RAW" (issue #266; docs/design/release-1.2.md,
/// section 2.2): the word in the label's font and color with one line from the text frame's lower
/// leading corner to its upper trailing corner, a point past each end (``NoRAWStrike``), 1.5
/// points thick or 2 with Bold Text. Drawn by the app, not a symbol or a glyph of the font. The
/// line mirrors in a right-to-left layout.
///
/// Its name is unchanged: VoiceOver and Voice Control say "No RAW", and the Large Content Viewer
/// shows the words.
struct NoRAWStruckText: View {
    /// Whether Bold Text is on: the line is thicker.
    @Environment(\.legibilityWeight) private var legibilityWeight

    /// Creates the struck "RAW".
    init() {}

    /// "No RAW", the name read and shown in place of the struck word.
    static var name: Text {
        Text("No RAW", tableName: "Honesty", bundle: .module, comment: "Under a lens button: this lens can't save RAW. RAW is a file format name.")
    }

    /// The struck word.
    var body: some View {
        // "RAW" is the file format's name, the same in every language the app ships
        // (Honesty.xcstrings: "RAW is a file format name").
        Text(verbatim: "RAW")
            .lineLimit(1)
            .fixedSize()
            .overlay {
                NoRAWStrikeShape()
                    .stroke(.foreground, style: StrokeStyle(lineWidth: NoRAWStrike.lineWidth(isBoldText: legibilityWeight == .bold), lineCap: .butt))
                    .flipsForRightToLeftLayoutDirection(true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.name)
            .accessibilityShowsLargeContentViewer { Self.name }
    }
}

/// The line of ``NoRAWStruckText``, in the text's frame (``NoRAWStrike/ends(in:)``).
struct NoRAWStrikeShape: Shape {
    /// Creates the shape. It holds nothing: the line follows the frame it is drawn in.
    init() {}

    /// The line.
    ///
    /// - Parameter rect: The text's frame.
    func path(in rect: CGRect) -> Path {
        let ends = NoRAWStrike.ends(in: rect)
        var path = Path()
        path.move(to: ends.start)
        path.addLine(to: ends.end)
        return path
    }
}

/// The two-line lens item's look (docs/design/release-1.1-final.md, section 2; issue #219): the
/// lens capsule's fills, label colors, outline, hit target and press effect
/// (``NopeCapsuleStyle``), in a rounded rectangle with ``NopeRadius/lensItemTwoLine`` (10-point)
/// continuous corners instead of a capsule. It is ``NopeSize/lensItem`` (36 points) high, as the
/// capsule is, with ``NopeSpace/xs`` (8 points) each side upright and none sideways, where the
/// label sets the width.
struct LensTwoLineStyle: ButtonStyle {
    /// Whether the lens is in use.
    let isSelected: Bool

    /// Whether the iPhone is on its side.
    let isSideways: Bool

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Whether the button is drawn with the enabled look (``NopeDrawnEnabled``).
    @NopeDrawnEnabled private var isDrawnEnabled

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - isSelected: Whether the lens is in use.
    ///   - isSideways: Whether the iPhone is on its side.
    init(isSelected: Bool, isSideways: Bool) {
        self.isSelected = isSelected
        self.isSideways = isSideways
    }

    /// The item's shape: a rounded rectangle with 10-point continuous corners.
    static var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: NopeRadius.lensItemTwoLine, style: .continuous)
    }

    /// The space on each side of the label: 8 points upright, none sideways.
    var horizontalPadding: CGFloat {
        isSideways ? 0 : NopeSpace.xs
    }

    /// The styled button.
    ///
    /// - Parameter configuration: The button's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        let appearance = NopeControlAppearance.resolve(
            isSelected: isSelected, idleFill: .group, isEnabled: isDrawnEnabled, isNightMode: isNightMode,
            increaseContrast: contrast == .increased)
        configuration.label
            .foregroundStyle(appearance.label)
            .environment(\.nopeSecondaryLabel, appearance.secondaryLabel)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: NopeSize.lensItem)
            .modifier(NopeControlBackground(appearance: appearance, shape: Self.shape))
            .selectionSlideOutline(in: Self.shape)
            .nopeHitTarget()
            .contentShape(.hoverEffect, Self.shape)
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

/// Switches between the front lens last used and the rear lens last used
/// (`CameraSwitch.target(lenses:selected:lastRearID:lastFrontID:)`), as its own round button at the
/// trailing end of the lens row (the bottom of the column layout), rather than a lens button
/// (issue #68; docs/design/BUILD-SPEC.md, 3.1). Disabled while the lens can't be changed
/// (``LensBusyState``).
///
/// While a front camera is in use it has the selected look, filled white with the symbol in the
/// selected foreground, as a selected lens button and an open Q have, and the selected trait for
/// VoiceOver, so it shows at a glance that the front camera is on (issue #295, the owner's
/// decision of 2026-12-14). On a rear lens it has its normal look.
struct CameraFlipButton: View {
    /// Whether a front camera is in use.
    let isFrontInUse: Bool

    /// Switches the camera.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - isFrontInUse: Whether a front camera is in use: the button is drawn selected.
    ///   - action: Switches the camera.
    init(isFrontInUse: Bool, action: @escaping () -> Void) {
        self.isFrontInUse = isFrontInUse
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            Label {
                Text("Switch Camera", bundle: .module, comment: "VoiceOver and Voice Control name of the button that switches between the front and rear cameras.")
            } icon: {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
            }
            .labelStyle(.iconOnly)
            .font(.title3)
        }
        .buttonStyle(NopeIconButtonStyle(isSelected: isFrontInUse))
        .accessibilityAddTraits(isFrontInUse ? .isSelected : [])
        // Disabled while the lens can't be changed (issue #96).
        .lensBusyControl()
    }
}

/// Q, beside the shutter: opens and closes the quick menu (docs/design/BUILD-SPEC.md, 3.6). It is
/// filled white while the menu is open. Its name, "Quick Menu", is what VoiceOver reads and what
/// Voice Control users say; the Large Content Viewer shows it.
struct QuickButton: View {
    /// Whether the quick menu is open.
    let isOpen: Bool

    /// The diameter: ``NopeSize/quick``, or ``NopeSize/scrollingRowButton`` in the scrolling
    /// layout.
    let size: CGFloat

    /// Opens or closes the quick menu.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - isOpen: Whether the quick menu is open.
    ///   - size: The diameter, in points.
    ///   - action: Opens or closes the quick menu.
    init(isOpen: Bool, size: CGFloat = NopeSize.quick, action: @escaping () -> Void) {
        self.isOpen = isOpen
        self.size = size
        self.action = action
    }

    /// "Quick Menu".
    static var name: Text {
        QuickControlsText.title
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            // "Q" is the button's mark, the same in every launch language, as the shutter's ring
            // is; its name is localized.
            Text(verbatim: "Q")
                .font(NopeFont.q)
        }
        .buttonStyle(NopeIconButtonStyle(size: size, isSelected: isOpen))
        .accessibilityLabel(Self.name)
        // Voice Control: the name, then the letter the button shows (docs/design/ACCESSIBILITY.md).
        .accessibilityInputLabels([Self.name, Text(verbatim: "Q")])
        .accessibilityIdentifier("quickMenuButton")
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .accessibilityShowsLargeContentViewer {
            Label { Self.name } icon: { Image(systemName: "square.grid.3x3") }
        }
        .uprightUnit()
    }
}

/// One full-width row per lens, the front camera included, for the scrolling layout at
/// accessibility text sizes (docs/design/BUILD-SPEC.md, 3.12): the lens's name over its
/// magnification, the selected lens filled white. A lens without RAW says "No RAW". While the
/// lens can't be changed (``LensBusyState``), every row but the lens in use is disabled.
struct LensRows: View {
    /// The lenses, in display order.
    let lenses: [Lens]

    /// The selected lens's identifier.
    let selectedID: Lens.ID?

    /// Called with a lens's identifier when it is pressed.
    let select: (Lens.ID) -> Void

    /// Whether Show No RAW on Lens Buttons is on (issue #267).
    @Environment(\.showsNoRAWOnLensButtons) private var showsNoRAW

    /// Creates the rows.
    ///
    /// - Parameters:
    ///   - lenses: The lenses, in display order.
    ///   - selectedID: The selected lens's identifier.
    ///   - select: Called with a lens's identifier when it is pressed.
    init(lenses: [Lens], selectedID: Lens.ID?, select: @escaping (Lens.ID) -> Void) {
        self.lenses = lenses
        self.selectedID = selectedID
        self.select = select
    }

    /// The rows.
    var body: some View {
        // 12 points apart, as every row of the scrolling layout (docs/design/screens/ax-camera).
        VStack(spacing: NopeSpace.s) {
            ForEach(lenses) { lens in
                let isSelected = lens.id == selectedID
                Button {
                    select(lens.id)
                } label: {
                    CameraRowLabel(name: Text(verbatim: LensName.string(for: lens)), value: value(of: lens), detail: detail(of: lens))
                }
                .buttonStyle(NopeTileStyle(isOn: isSelected, minHeight: NopeSize.scrollingRowButton))
                // Named as the lens buttons are: the lens's name, with the magnification as the
                // value and the reason for "No RAW" as the hint. Disabled while the lens can't be
                // changed, unless it is the lens in use; no row is added or removed (issue #96).
                .accessibilityLabel(Text(verbatim: LensName.string(for: lens)))
                .accessibilityValue(value(of: lens) ?? Text(verbatim: ""))
                .lensBusyControl(isSelected: isSelected, hint: lens.supportsBayerRAW ? nil : LensButton.noRAWHint)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityInputLabels([Text(verbatim: LensName.string(for: lens))])
            }
        }
        .sensoryFeedback(NopeHaptic.lensChanged, trigger: selectedID)
    }

    /// "1×", or nothing for a lens without a magnification.
    ///
    /// - Parameter lens: The lens.
    private func value(of lens: Lens) -> Text? {
        lens.magnification.map { Text(verbatim: $0.formatted(.number.precision(.fractionLength(0...1))) + "×") }
    }

    /// "No RAW" under a lens that can't save RAW while Show No RAW on Lens Buttons is on (issue
    /// #267), or nothing.
    ///
    /// - Parameter lens: The lens.
    private func detail(of lens: Lens) -> Text? {
        !LensNoRAWLabel.isShown(for: lens, isOn: showsNoRAW)
            ? nil
            : Text("No RAW", tableName: "Honesty", bundle: .module, comment: "Under a lens button: this lens can't save RAW. RAW is a file format name.")
    }
}

/// The localized names of the kinds of lens.
enum LensName {
    /// The name of a lens: its kind's name, or "Front Ultra Wide" for a front lens that sees wider
    /// than the default front lens (`Lens.isFrontUltraWide`).
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The localized name.
    static func string(for lens: Lens) -> String {
        guard lens.isFrontUltraWide else { return string(for: lens.kind) }
        return String(
            localized: "Front Ultra Wide", bundle: .module,
            comment: "Name of the front ultra wide camera. Some devices, such as some iPads, have two front cameras: this one sees wider than the one called Front.")
    }

    /// The name of a kind of lens, such as "Wide".
    ///
    /// - Parameter kind: The kind of lens.
    /// - Returns: The localized name.
    static func string(for kind: Lens.Kind) -> String {
        switch kind {
        case .ultraWide:
            String(localized: "Ultra Wide", bundle: .module, comment: "Name of the rear ultra wide camera lens.")
        case .wide:
            String(localized: "Wide", bundle: .module, comment: "Name of the rear wide (main) camera lens.")
        case .telephoto:
            String(localized: "Telephoto", bundle: .module, comment: "Name of a rear telephoto camera lens.")
        case .front:
            String(localized: "Front", bundle: .module, comment: "Name of the front (selfie) camera.")
        }
    }

    /// The label the lens buttons show for a lens's magnification, such as "0.5×", or `nil` for
    /// a lens without one.
    ///
    /// - Parameter lens: The lens.
    /// - Returns: The label.
    static func magnificationLabel(for lens: Lens) -> String? {
        lens.magnification.map { $0.formatted(.number.precision(.fractionLength(0...1))) + "×" }
    }
}

extension EnvironmentValues {
    /// Whether Show No RAW on Lens Buttons is on (issue #267; docs/design/release-1.2.md, section
    /// 2.3): the camera sets it from `NopeSettings.showsNoRAWOnLensButtons`, and the lens buttons,
    /// the lens label, the lens rows and the pinch label read it. On where no camera sets it.
    @Entry var showsNoRAWOnLensButtons = true
}
