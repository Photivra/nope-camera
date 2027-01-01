import NopeCore
import SwiftUI

/// One button per rear lens, such as 0.5×, 1× and 5×. The selected lens is filled white and
/// bold, and marked selected for VoiceOver; for a lens without Bayer RAW VoiceOver reads the reason
/// as its hint (issue #1, "Lenses"). It stays selectable, because its labeled fallback is
/// still a photo. The front camera has its own button (``CameraFlipButton``); on a device with
/// two front cameras, the group shows the front lenses (0.5×, 1×) in place of the rear ones while
/// a front lens is in use (``shown(_:selected:)``).
///
/// The buttons sit in one capsule group with ``NopeColor/controlFill``, the selected lens filled
/// white (docs/design/BUILD-SPEC.md, 3.1): side by side in the lens row, one above the other in
/// the column layout. Each lens's 36-point capsule
/// sits in its 44-point target, so neighbors' items are at least ``NopeSpace/xxs`` apart inside
/// the group.
///
/// With more than one lens, a slide along the row selects a lens (issue #239;
/// docs/design/release-1.1-final.md, section 17; ``SelectionSlide``): an outline follows the
/// finger from lens to lens, and the lens changes once, on lift, with the haptic and the
/// announcement a tap gives. Only the lens items take part; while the lens can't be changed
/// (``LensBusyState``) no slide runs. A tap works as before.
///
/// On a device with one rear lens the group shows nothing (``LensGroupContent``): there is
/// nothing to choose, and Switch Camera is the way to the front camera and back
/// (docs/design/one-rear-lens.md).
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

    /// The buttons, or nothing on a device with one rear lens (``LensGroupContent``).
    @ViewBuilder var body: some View {
        if Self.isShown(lenses) {
            group
        }
    }

    /// Whether the group has anything to show: `false` on a device with one rear lens
    /// (``LensGroupContent``), where a layout gives the group no place.
    ///
    /// - Parameter lenses: The lenses the group shows (``shown(_:selected:)``).
    static func isShown(_ lenses: [Lens]) -> Bool {
        LensGroupContent.resolve(lenses) == .buttons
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
        // with the selected lens inset 4 points on every side (docs/design/tokens.md, "lensItem").
        .modifier(NopeOnPictureFill(color: skin == nil ? groupFill : .clear, shape: Capsule()))
        // On the camera's body the lenses lie in a well of it (issue #449).
        .background {
            if let skin { SkinWell(palette: skin, shape: Capsule()) }
        }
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

    /// The skin the group is drawn with, on the camera's body.
    @ControlSkin private var skin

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

/// One lens button: its magnification, or its name, in a capsule of the same size for every lens. While
/// the lens can't be changed (``LensBusyState``), it is disabled unless it is the lens in use.
///
/// Nothing on the button says that a lens can't save RAW (the maintainer's decision of 2026-12-31; until
/// then such a lens said "No RAW"). The format status at the top of the camera says "Processed" while the
/// lens is in use, and VoiceOver reads the reason as the button's hint (``LensNoRAWHint``).
struct LensButton: View {
    /// The lens.
    let lens: Lens

    /// Whether the lens is in use.
    let isSelected: Bool

    /// Called when the button is pressed.
    let action: () -> Void

    /// Which way up the person holds the device: sideways, the button is turned upright, so its width is
    /// across the lens group, which stays 44 points thick.
    @Environment(\.cameraUprightRotation) private var rotation

    /// Whether the camera is in Video, where VoiceOver reads nothing about RAW.
    @Environment(\.lensesAreInVideo) private var inVideo

    /// Whether Lens Buttons in mm is on: the button shows the lens's 35 mm equivalent focal
    /// length, such as "24", in place of its magnification (``LensFocalLength``).
    @Environment(\.showsLensFocalLengths) private var showsFocalLengths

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

    /// The smallest size of a lens's shape, in points, as the person sees it: 44 along the lens group and
    /// 36 across it, so that in the 44-point group, with 4 points at its ends, a selected lens has the same
    /// border on every side (the maintainer's decision of 2026-12-31; it was 40 wide, 6 points from the
    /// group's sides and 4 from its top and bottom). Sideways the button is turned upright, so its width
    /// is across the group.
    ///
    /// - Parameter isSideways: Whether the iPhone is on its side.
    static func leastShape(isSideways: Bool) -> CGSize {
        isSideways
            ? CGSize(width: NopeSize.lensItem, height: NopeSize.lensItemMinWidth)
            : CGSize(width: NopeSize.lensItemMinWidth, height: NopeSize.lensItem)
    }

    /// The smallest size of this lens's shape (``leastShape(isSideways:)``).
    private var shape: CGSize { Self.leastShape(isSideways: rotation.isSideways) }

    /// The button.
    var body: some View {
        styledButton
            .accessibilityLabel(Text(verbatim: LensName.string(for: lens)))
            // In millimeters VoiceOver reads the unit, which the button has no room for.
            .accessibilityValue(LensFocalLength.spoken(for: lens, isOn: showsFocalLengths).map { Text(verbatim: $0) } ?? title)
            // Disabled while the lens can't be changed, unless it is the lens in use (issue #96).
            .lensBusyControl(isSelected: isSelected, hint: LensNoRAWHint.applies(to: lens, inVideo: inVideo) ? Self.noRAWHint : nil)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityInputLabels([title, Text(verbatim: LensName.string(for: lens))])
            .accessibilityShowsLargeContentViewer()
    }

    /// The capsule, the same for every lens.
    private var styledButton: some View {
        Button(action: action) {
            title
                .font(NopeFont.lens)
                .selectionSlideLabel(isSelected: isSelected)
                // At least 44 points wide with 4 points each side (docs/design/tokens.md,
                // "lensItem"; the design's lenses). With the compact capsule's 12 points each
                // side "0.5×" was 53 points wide; turned upright while the iPhone is sideways,
                // that width became the lens group's height, past the 44-point row, and the
                // group touched the picture's lower edge.
                .frame(minWidth: shape.width - 2 * NopeSpace.xxs)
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
                .frame(minHeight: shape.height)
                .selectionSlideOutline(in: Capsule())
        }
        .buttonStyle(
            NopeCapsuleStyle(isSelected: isSelected, size: shape.height, isCompact: true, idleFill: .group, labelPadding: 0))
    }

    /// The visible title: "0.5×", "1×", "5×", or the lens's name; with Lens Buttons in mm on,
    /// "13", "24", "120" for a lens whose focal length is known.
    ///
    /// The number uses the person's locale (`FormatStyle`); the multiplication sign is a symbol
    /// used the same way in every launch language, so it isn't in the string catalog.
    private var title: Text {
        if let millimeters = LensFocalLength.buttonLabel(for: lens, isOn: showsFocalLengths) {
            Text(verbatim: millimeters)
        } else if let magnification = lens.magnification {
            Text(verbatim: magnification.formatted(.number.precision(.fractionLength(0...1))) + "×")
        } else {
            Text(verbatim: LensName.string(for: lens))
        }
    }

    /// Why the photos of a lens aren't RAW, which VoiceOver reads.
    static var noRAWHint: Text {
        Text(
            "This lens can't save unprocessed RAW. Its photos have some device processing.",
            tableName: "Honesty", bundle: .module,
            comment: "Explains the no-RAW fallback. Must not claim more than the English: the photo IS processed by the device.")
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
            .iconButtonSymbolSize()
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
/// magnification, the selected lens filled white. While the
/// lens can't be changed (``LensBusyState``), every row but the lens in use is disabled.
struct LensRows: View {
    /// The lenses, in display order.
    let lenses: [Lens]

    /// The selected lens's identifier.
    let selectedID: Lens.ID?

    /// Called with a lens's identifier when it is pressed.
    let select: (Lens.ID) -> Void

    /// Whether the camera is in Video, where VoiceOver reads nothing about RAW.
    @Environment(\.lensesAreInVideo) private var inVideo

    /// Whether Lens Buttons in mm is on: a row's value is the lens's focal length, such as
    /// "24 mm" (``LensFocalLength``).
    @Environment(\.showsLensFocalLengths) private var showsFocalLengths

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
                    CameraRowLabel(name: Text(verbatim: LensName.string(for: lens)), value: value(of: lens))
                }
                .buttonStyle(NopeTileStyle(isOn: isSelected, minHeight: NopeSize.scrollingRowButton))
                // Named as the lens buttons are: the lens's name, with the magnification as the
                // value and why its photos aren't RAW as the hint. Disabled while the lens can't be
                // changed, unless it is the lens in use; no row is added or removed (issue #96).
                .accessibilityLabel(Text(verbatim: LensName.string(for: lens)))
                .accessibilityValue(value(of: lens) ?? Text(verbatim: ""))
                .lensBusyControl(isSelected: isSelected, hint: LensNoRAWHint.applies(to: lens, inVideo: inVideo) ? LensButton.noRAWHint : nil)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityInputLabels([Text(verbatim: LensName.string(for: lens))])
            }
        }
        .sensoryFeedback(NopeHaptic.lensChanged, trigger: selectedID)
    }

    /// "1×", or "24 mm" with Lens Buttons in mm on, or nothing for a lens without a magnification.
    ///
    /// - Parameter lens: The lens.
    private func value(of lens: Lens) -> Text? {
        if let millimeters = LensFocalLength.label(for: lens, isOn: showsFocalLengths) { return Text(verbatim: millimeters) }
        return lens.magnification.map { Text(verbatim: $0.formatted(.number.precision(.fractionLength(0...1))) + "×") }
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
    /// Whether the camera the lens views belong to is in Video, where VoiceOver reads nothing
    /// about RAW (``LensNoRAWHint/applies(to:inVideo:)``). `false` where no camera sets it.
    @Entry var lensesAreInVideo = false

    /// Whether Lens Buttons in mm is on (the maintainer's decision of 2026-12-29): the camera
    /// sets it from `NopeSettings.showsFocalLengths`, and the lens buttons, the lens rows and the
    /// pinch label read it (``LensFocalLength``). Off where no camera sets it.
    @Entry var showsLensFocalLengths = false
}
