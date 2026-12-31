import NopeCore
import SwiftUI

// Q, the quick menu (docs/design/BUILD-SPEC.md, 3.6; docs/design/ACCESSIBILITY.md, "Q").
//
// The camera layout owns the Q button and where the panel sits; this file draws what Q opens.
// The layout keeps one `Bool` for whether Q is open and passes it here as a binding:
//
// ```swift
// @State private var showsQuickMenu = false
// …
// if showsQuickMenu {
//     QuickPanel(context: context, isPresented: $showsQuickMenu, openSettings: openSettings)
// }
// ```
//
// In the scrolling layout (accessibility text sizes) the layout shows `QuickMenuList` instead,
// with the same arguments. The layout also closes Q on the shutter, a lens and a tap on the
// picture, by setting the binding to `false`.

/// Q's panel: every tile the camera offers now, in rows of up to three, then the foot with Hide
/// Controls and Settings.
///
/// It is drawn on the dark backing with large corners. It has no fixed height: when it would be
/// taller than the space it is given, it scrolls. Switches and menus leave it open; a button
/// tile (Exposure, Presets), Hide Controls and Settings close it. Escape, or the VoiceOver
/// escape gesture, closes it, and VoiceOver focus moves to the first tile when it opens.
struct QuickPanel: View {
    /// The tiles, in display order.
    let items: [QuickControlItem]

    /// Closes the panel.
    let close: () -> Void

    /// Turns on clean view.
    let hideControls: () -> Void

    /// Opens Settings.
    let openSettings: () -> Void

    /// Where the foot sits: under the tiles, or beside them on an iPhone held sideways.
    let footForm: QuickPanelFootForm

    /// The tile VoiceOver focuses, by identifier.
    @AccessibilityFocusState private var focusedTile: String?

    /// Creates the panel from its parts.
    ///
    /// - Parameters:
    ///   - items: The tiles, in display order.
    ///   - close: Closes the panel.
    ///   - hideControls: Turns on clean view.
    ///   - openSettings: Opens Settings.
    ///   - footForm: Where the foot sits; under the tiles by default.
    init(
        items: [QuickControlItem], close: @escaping () -> Void, hideControls: @escaping () -> Void,
        openSettings: @escaping () -> Void, footForm: QuickPanelFootForm = .under
    ) {
        self.items = items
        self.close = close
        self.hideControls = hideControls
        self.openSettings = openSettings
        self.footForm = footForm
    }

    /// Creates the panel for the camera: the tiles of ``QuickControls`` for the context, with
    /// Hide Controls sending clean view to its model.
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - isPresented: Whether Q is open; the panel sets it to `false` to close.
    ///   - openSettings: Opens Settings.
    ///   - footForm: Where the foot sits; under the tiles by default.
    init(
        context: CameraControlContext, isPresented: Binding<Bool>, openSettings: @escaping () -> Void,
        footForm: QuickPanelFootForm = .under
    ) {
        let hide = QuickControls.hideControls(context)
        self.init(
            items: QuickControls.current(context),
            close: { isPresented.wrappedValue = false },
            hideControls: {
                if case .button(let action) = hide.kind { action() }
            },
            openSettings: openSettings,
            footForm: footForm)
    }

    /// The panel, scrolling when it doesn't fit.
    var body: some View {
        panel
        // Solid, not the shared backing over the picture: the panel covers both the controls
        // and the picture, so a see-through panel would show two different things through it
        // (issue #264; docs/design/release-1.1-final.md, section 36).
        .nopeBackground(.solid, in: RoundedRectangle(cornerRadius: NopeRadius.large))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(QuickControlsText.title)
        .accessibilityIdentifier("quickMenu")
        .accessibilityAction(.escape) { close() }
        .onKeyPress(.escape) {
            close()
            return .handled
        }
        .onAppear { focusedTile = items.first?.id }
    }

    /// The tiles and the foot, ``QuickPanelMetrics/footGap`` under the last row of tiles or,
    /// on an iPhone held sideways, beside it (docs/design/release-1.1-final.md, section 23).
    ///
    /// Each form is one scroll view as tall as its content up to the space it is given, rather
    /// than a choice between the content and a scroll view. Beside the tiles only the tiles
    /// scroll, so the foot stays in view.
    @ViewBuilder private var panel: some View {
        let tiles = QuickTiles(items: items, close: close, focusedTile: $focusedTile, maxColumns: footForm.columns)
        let padding = QuickPanelMetrics.padding(footForm)
        switch footForm {
        case .under:
            HuggingHeight {
                ScrollView {
                    VStack(spacing: QuickPanelMetrics.footGap) {
                        tiles
                        foot(.row)
                    }
                    .padding(padding)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        case .beside(let columns, let tileWidth):
            // Beside the tiles, level with the last row while all of them show. The tiles come
            // first in the view tree, so VoiceOver and Full Keyboard Access still reach them
            // before the foot.
            HStack(alignment: .bottom, spacing: 0) {
                HuggingHeight {
                    ScrollView {
                        tiles
                            .frame(width: QuickPanelMetrics.tilesWidth(columns: columns, tileWidth: tileWidth))
                            .padding([.top, .bottom, .leading], padding)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                foot(.symbols)
                    .padding(.leading, QuickPanelMetrics.footGap)
                    .padding([.bottom, .trailing], padding)
            }
        }
    }

    /// The foot in a form, each button closing the panel first.
    ///
    /// - Parameter form: How the foot lays out its buttons.
    private func foot(_ form: QuickPanelFoot.Form) -> some View {
        QuickPanelFoot(
            form: form,
            hideControls: {
                close()
                hideControls()
            },
            openSettings: {
                close()
                openSettings()
            })
    }
}

/// Where Q's foot (Hide Controls and Settings) sits in its panel.
enum QuickPanelFootForm: Equatable {
    /// Under the tiles: upright, in the column layout and on iPad.
    case under

    /// Beside the tiles, its two buttons one above the other showing their symbols only: an
    /// iPhone held sideways, where the panel's height runs across the window (owner decisions
    /// of 2026-12-12; docs/design/release-1.1-final.md, section 23). The tiles keep the width
    /// they have with the foot under them, in rows of `columns`: three, or fewer where the
    /// picture is too short for three and the status beside the panel (the iPhone SE size),
    /// and then the tiles scroll.
    ///
    /// - Parameters:
    ///   - columns: The tiles in each row, 1 to 3.
    ///   - tileWidth: Each tile's width, in points.
    case beside(columns: Int, tileWidth: CGFloat)

    /// The most tiles in a row: three under the tiles, the form's own beside them.
    var columns: Int {
        switch self {
        case .under: QuickTileMetrics.maxColumns
        case .beside(let columns, _): columns
        }
    }
}

/// The tiles in rows of up to three (``QuickTileGrid``), each tile with its two hidden
/// measuring copies.
struct QuickTiles: View {
    /// The tiles, in display order.
    let items: [QuickControlItem]

    /// Closes the panel, after a button tile.
    let close: () -> Void

    /// The tile VoiceOver focuses, if the panel tracks it.
    let focusedTile: AccessibilityFocusState<String?>.Binding?

    /// The most tiles in a row.
    let maxColumns: Int

    /// The language, for whether a name may break between any two characters.
    @Environment(\.locale) private var locale

    /// Creates the tiles.
    ///
    /// - Parameters:
    ///   - items: The tiles, in display order.
    ///   - close: Closes the panel, after a button tile.
    ///   - focusedTile: The tile VoiceOver focuses, if the panel tracks it.
    ///   - maxColumns: The most tiles in a row; three by default.
    init(
        items: [QuickControlItem], close: @escaping () -> Void, focusedTile: AccessibilityFocusState<String?>.Binding? = nil,
        maxColumns: Int = QuickTileMetrics.maxColumns
    ) {
        self.items = items
        self.close = close
        self.focusedTile = focusedTile
        self.maxColumns = maxColumns
    }

    /// The tiles.
    var body: some View {
        QuickTileGrid(
            spacing: QuickPanelMetrics.tileGap, breaksAnywhere: QuickTileMetrics.breaksAnywhere(languageCode: locale.language.languageCode?.identifier),
            maxColumns: maxColumns
        ) {
            ForEach(items) { item in
                tile(item)
                // Measured by the grid, never shown: the name on one line and the value, at
                // the tile's fonts, so the grid can choose a column count at which no word breaks.
                item.title
                    .font(NopeFont.tileName)
                    .hidden()
                    .accessibilityHidden(true)
                (item.tileValue ?? Text(verbatim: ""))
                    .font(NopeFont.tileValue)
                    .hidden()
                    .accessibilityHidden(true)
            }
        }
    }

    /// One tile, with VoiceOver focus tracked when the panel asks for it.
    ///
    /// - Parameter item: The tile's item.
    @ViewBuilder private func tile(_ item: QuickControlItem) -> some View {
        if let focusedTile {
            QuickTile(item: item, close: close)
                .accessibilityFocused(focusedTile, equals: item.id)
        } else {
            QuickTile(item: item, close: close)
        }
    }
}

/// One tile: a button, a switch or a menu, drawn with ``NopeTileStyle``.
///
/// VoiceOver reads the name, then the value ("Grid, Thirds"); a switch has the selected trait
/// while it is on. Voice Control uses the name.
struct QuickTile: View {
    /// The item.
    let item: QuickControlItem

    /// Closes the panel after a button's action.
    let close: () -> Void

    /// Creates a tile.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - close: Closes the panel after a button's action.
    init(item: QuickControlItem, close: @escaping () -> Void) {
        self.item = item
        self.close = close
    }

    /// The control.
    var body: some View {
        control
            .accessibilityLabel(item.title)
            .accessibilityValue(item.accessibilityValue ?? Text(verbatim: ""))
            .accessibilityHint(item.hint ?? Text(verbatim: ""))
            .accessibilityIdentifier("quick.\(item.id)")
    }

    /// The tile's control for its kind.
    @ViewBuilder private var control: some View {
        switch item.kind {
        case .button(let action):
            Button {
                close()
                action()
            } label: {
                QuickTileLabel(item: item)
            }
            .buttonStyle(NopeTileStyle(isOn: item.isOn))
        case .toggle(let isOn, let set):
            Button {
                set(!isOn)
            } label: {
                QuickTileLabel(item: item)
            }
            .buttonStyle(NopeTileStyle(isOn: item.isOn))
            .accessibilityAddTraits(isOn ? .isSelected : [])
        case .menu(let options):
            UprightMenu {
                QuickMenuPicker(item: item, options: options)
            } label: {
                QuickTileLabel(item: item)
            }
            .buttonStyle(NopeTileStyle(isOn: item.isOn))
        }
    }
}

/// A menu item's values as a native picker, with a checkmark on the one in use; in a menu the app
/// draws (``UprightMenu``), where a picker would be a wheel, as rows with the same checkmark.
struct QuickMenuPicker: View {
    /// The item, for the picker's name.
    let item: QuickControlItem

    /// The values.
    let options: [QuickControlItem.Option]

    /// Creates the picker.
    ///
    /// - Parameters:
    ///   - item: The item, for the picker's name.
    ///   - options: The values.
    init(item: QuickControlItem, options: [QuickControlItem.Option]) {
        self.item = item
        self.options = options
    }

    /// Whether the app draws the menu.
    @Environment(\.isInTurnedMenu) private var isInTurnedMenu

    /// The picker, or its rows.
    var body: some View {
        if isInTurnedMenu {
            ForEach(options) { option in row(option) }
        } else {
            picker
        }
    }

    /// One value as a row, with room for the checkmark in every row.
    ///
    /// - Parameter option: The value.
    private func row(_ option: QuickControlItem.Option) -> some View {
        Button {
            option.select()
        } label: {
            HStack(spacing: NopeSpace.xs) {
                Image(systemName: "checkmark")
                    .opacity(option.isSelected ? 1 : 0)
                    .accessibilityHidden(true)
                option.title
            }
        }
        .accessibilityAddTraits(option.isSelected ? .isSelected : [])
    }

    /// The native picker.
    private var picker: some View {
        Picker(
            selection: Binding(
                get: { options.first(where: \.isSelected)?.id ?? "" },
                set: { id in options.first(where: { $0.id == id })?.select() })
        ) {
            ForEach(options) { option in option.title.tag(option.id) }
        } label: {
            item.title
        }
    }
}

/// A tile's content: the name on top, in the secondary color, wrapping onto more lines rather
/// than being cut; then the symbol and the value, on one line.
///
/// ``QuickTileGrid`` chooses a column count at which every word of every name and value fits, so
/// a word such as "Thirds" is never broken mid-word; names and values wrap between words.
struct QuickTileLabel: View {
    /// The item.
    let item: QuickControlItem

    /// Creates the view for an item.
    ///
    /// - Parameter item: The item.
    init(item: QuickControlItem) {
        self.item = item
    }

    /// The color of the name, set by the tile style for its state.
    @Environment(\.nopeSecondaryLabel) private var secondaryLabel

    /// The name over the value row.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            item.title
                .font(NopeFont.tileName)
                .foregroundStyle(secondaryLabel)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            QuickTileValueRow(item: item)
        }
        // Fills the height the grid gives it, so every tile in a row is as tall as the tallest.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// A tile's symbol and value: side by side when both fit on one line; otherwise the symbol
/// above the value, which then has the tile's whole width and wraps between its words ("None /
/// Saved"). ``QuickTileGrid`` keeps every word of the value within the tile, so a value is never
/// broken mid-word ("Stand / ard") or cut.
///
/// A `ViewThatFits` of the two arrangements made the accessibility audit report "Text clipped"
/// for the arrangement it didn't show; ``SymbolAndValueLayout`` measures instead.
struct QuickTileValueRow: View {
    /// The item.
    let item: QuickControlItem

    /// Creates the view for an item.
    ///
    /// - Parameter item: The item.
    init(item: QuickControlItem) {
        self.item = item
    }

    /// The symbol and the value.
    var body: some View {
        Group {
            if let value = item.tileValue {
                SymbolAndValueLayout(spacing: NopeSpace.xxs) {
                    symbol
                    value
                        .multilineTextAlignment(.leading)
                }
            } else {
                symbol
            }
        }
        .font(NopeFont.tileValue)
    }

    /// The item's symbol, hidden from VoiceOver: the name says the same.
    private var symbol: some View {
        Image(systemName: item.systemImage)
            .accessibilityHidden(true)
    }
}

/// A symbol and a text: in a row, centered on each other, when both fit the width at their
/// natural sizes; otherwise the symbol above the text, which wraps at the full width.
struct SymbolAndValueLayout: Layout {
    /// The space between the symbol and the text.
    let spacing: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter spacing: The space between the views, in points.
    init(spacing: CGFloat) {
        self.spacing = spacing
    }

    /// Whether the two fit side by side.
    ///
    /// - Parameters:
    ///   - subviews: The symbol and the text.
    ///   - width: The width offered, or `nil` for any.
    /// - Returns: `true` when they fit in a row.
    private func fitsInARow(_ subviews: Subviews, width: CGFloat?) -> Bool {
        guard let width else { return true }
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        return widths.reduce(0, +) + spacing * CGFloat(max(widths.count - 1, 0)) <= width
    }

    /// The size of the row, or of the symbol above the wrapped text.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The symbol and the text.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        if fitsInARow(subviews, width: proposal.width) {
            let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
            return CGSize(
                width: sizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(sizes.count - 1, 0)),
                height: sizes.map(\.height).max() ?? 0)
        }
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) }
        return CGSize(
            width: min(sizes.map(\.width).max() ?? 0, proposal.width ?? .infinity),
            height: sizes.map(\.height).reduce(0, +) + spacing * CGFloat(max(sizes.count - 1, 0)))
    }

    /// Places the symbol and the text in a row from the leading edge, or one above the other.
    ///
    /// - Parameters:
    ///   - bounds: Where to place them.
    ///   - proposal: The proposed size.
    ///   - subviews: The symbol and the text.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if fitsInARow(subviews, width: bounds.width) {
            var x = bounds.minX
            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            return
        }
        var y = bounds.minY
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: size.height))
            y += size.height + spacing
        }
    }
}

/// The panel's foot: Hide Controls and Settings. Under the tiles they are side by side when both
/// fit at their natural widths, otherwise one above the other (``SideBySideOrStacked``); beside
/// the tiles they are a column of symbols (``Form``).
struct QuickPanelFoot: View {
    /// How the foot lays out its two buttons.
    enum Form: Equatable {
        /// Side by side, or one above the other where they don't fit: under the tiles.
        case row

        /// One above the other, ``NopeSpace/xs`` apart, each a 44-point round button with its
        /// symbol only, keeping its name for VoiceOver, Voice Control and the Large Content
        /// Viewer: beside the tiles on an iPhone held sideways.
        case symbols
    }

    /// How the buttons are laid out.
    let form: Form

    /// Turns on clean view.
    let hideControls: () -> Void

    /// Opens Settings.
    let openSettings: () -> Void

    /// Creates the foot.
    ///
    /// - Parameters:
    ///   - form: How the buttons are laid out; side by side or stacked by default.
    ///   - hideControls: Turns on clean view.
    ///   - openSettings: Opens Settings.
    init(form: Form = .row, hideControls: @escaping () -> Void, openSettings: @escaping () -> Void) {
        self.form = form
        self.hideControls = hideControls
        self.openSettings = openSettings
    }

    /// The two buttons.
    @ViewBuilder var body: some View {
        switch form {
        case .row:
            SideBySideOrStacked(spacing: NopeSpace.xs) { buttons }
                .buttonStyle(NopeCapsuleStyle(size: NopeSize.capsuleLarge, idleFill: .tile))
        case .symbols:
            VStack(spacing: NopeSpace.xs) { buttons }
                .labelStyle(.iconOnly)
                .buttonStyle(NopeIconButtonStyle(size: NopeSize.iconButton, idleFill: .tile))
        }
    }

    /// Hide Controls, then Settings.
    @ViewBuilder private var buttons: some View {
        largeContentWhenSymbolsOnly(
            Button(action: hideControls) { Self.hideControlsLabel.frame(maxWidth: form == .symbols ? nil : .infinity) },
            content: Self.hideControlsLabel)
            .accessibilityIdentifier("quick.hideControls")
        largeContentWhenSymbolsOnly(
            Button(action: openSettings) { Self.settingsLabel.frame(maxWidth: form == .symbols ? nil : .infinity) },
            content: Self.settingsLabel)
            .accessibilityIdentifier("quick.settings")
    }

    /// Hide Controls' name and symbol.
    private static var hideControlsLabel: some View {
        Label { QuickControlsText.hideControls } icon: { Image(systemName: "eye.slash") }
            .multilineTextAlignment(.center)
    }

    /// Settings' name and symbol.
    private static var settingsLabel: some View {
        Label { QuickControlsText.settings } icon: { Image(systemName: "gearshape") }
            .multilineTextAlignment(.center)
    }

    /// A button that shows its symbol only, with the Large Content Viewer showing its symbol
    /// and name to someone using a large text size (AGENTS.md, "Larger Text"); a worded button
    /// grows with the text instead, so it is left as it is.
    ///
    /// - Parameters:
    ///   - button: The button.
    ///   - content: The button's name and symbol, for the Large Content Viewer.
    @ViewBuilder private func largeContentWhenSymbolsOnly(_ button: some View, content: some View) -> some View {
        if form == .symbols {
            button.accessibilityShowsLargeContentViewer { content.labelStyle(.titleAndIcon) }
        } else {
            button
        }
    }
}

/// Q as a full-height list, for the scrolling layout at accessibility text sizes: the title and
/// Done, then one row per tile, then Hide Controls and Settings. In this layout it is the only
/// way to Settings (docs/design/BUILD-SPEC.md, 3.12).
struct QuickMenuList: View {
    /// The tiles, in display order.
    let items: [QuickControlItem]

    /// Closes the list.
    let close: () -> Void

    /// Turns on clean view.
    let hideControls: () -> Void

    /// Opens Settings.
    let openSettings: () -> Void

    /// The row VoiceOver focuses, by identifier.
    @AccessibilityFocusState private var focusedRow: String?

    /// Creates the list from its parts.
    ///
    /// - Parameters:
    ///   - items: The tiles, in display order.
    ///   - close: Closes the list.
    ///   - hideControls: Turns on clean view.
    ///   - openSettings: Opens Settings.
    init(
        items: [QuickControlItem], close: @escaping () -> Void, hideControls: @escaping () -> Void,
        openSettings: @escaping () -> Void
    ) {
        self.items = items
        self.close = close
        self.hideControls = hideControls
        self.openSettings = openSettings
    }

    /// Creates the list for the camera, as ``QuickPanel/init(context:isPresented:openSettings:footForm:)``.
    ///
    /// - Parameters:
    ///   - context: The model and settings.
    ///   - isPresented: Whether Q is open; the list sets it to `false` to close.
    ///   - openSettings: Opens Settings.
    init(context: CameraControlContext, isPresented: Binding<Bool>, openSettings: @escaping () -> Void) {
        let hide = QuickControls.hideControls(context)
        self.init(
            items: QuickControls.current(context),
            close: { isPresented.wrappedValue = false },
            hideControls: {
                if case .button(let action) = hide.kind { action() }
            },
            openSettings: openSettings)
    }

    /// The title bar over the rows.
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: NopeSpace.xs) {
                QuickControlsText.title
                    .font(.title2.weight(.bold))
                    .foregroundStyle(NopeColor.label)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button(action: close) {
                    Label { QuickControlsText.done } icon: { Image(systemName: "checkmark") }
                        .labelStyle(.iconOnly)
                        // The 44-point button can't grow; its name is in the Large Content Viewer.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
                .buttonStyle(NopeIconButtonStyle())
                .keyboardShortcut(.cancelAction)
                .accessibilityShowsLargeContentViewer()
                .accessibilityIdentifier("quick.done")
            }
            .padding(.horizontal, NopeSpace.m)
            .padding(.vertical, NopeSpace.xs)
            List {
                ForEach(items) { item in
                    row(QuickListRow(item: item, close: close), id: item.id)
                }
                // A group of its own under the tiles' group, with the panel's gap between the two
                // (docs/design/release-1.1-final.md, section 23).
                row(
                    footRow(title: QuickControlsText.hideControls, systemImage: "eye.slash", id: "quick.hideControls") {
                        close()
                        hideControls()
                    }, id: "hideControls", topInset: QuickPanelMetrics.listFootTopInset)
                row(
                    footRow(title: QuickControlsText.settings, systemImage: "gearshape", id: "quick.settings") {
                        close()
                        openSettings()
                    }, id: "settings")
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .background(NopeColor.background)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(QuickControlsText.title)
        .accessibilityIdentifier("quickMenu")
        .accessibilityAction(.escape) { close() }
        .onAppear { focusedRow = items.first?.id }
    }

    /// A row of the list, without the list's own background and separators.
    ///
    /// - Parameters:
    ///   - content: The row's control.
    ///   - id: The row's identifier, for VoiceOver focus.
    ///   - topInset: The space above the row, in points: ``QuickPanelMetrics/listRowInset``, or
    ///     more for the first row of the foot's group.
    private func row(_ content: some View, id: String, topInset: CGFloat = QuickPanelMetrics.listRowInset) -> some View {
        content
            .accessibilityFocused($focusedRow, equals: id)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(
                EdgeInsets(top: topInset, leading: NopeSpace.m, bottom: QuickPanelMetrics.listRowInset, trailing: NopeSpace.m))
    }

    /// Hide Controls or Settings as a full-width row.
    ///
    /// - Parameters:
    ///   - title: The button's name.
    ///   - systemImage: Its symbol.
    ///   - id: Its accessibility identifier.
    ///   - action: What it does.
    private func footRow(title: Text, systemImage: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { title } icon: { Image(systemName: systemImage) }
                .font(.body.weight(.semibold))
        }
        .buttonStyle(NopeTileStyle(isOn: false))
        .accessibilityIdentifier(id)
    }
}

/// One row of ``QuickMenuList``: the tile's name over its value, full width, as a button, a
/// switch or a menu.
struct QuickListRow: View {
    /// The item.
    let item: QuickControlItem

    /// Closes the list after a button's action.
    let close: () -> Void

    /// Creates a row.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - close: Closes the list after a button's action.
    init(item: QuickControlItem, close: @escaping () -> Void) {
        self.item = item
        self.close = close
    }

    /// The row's control.
    var body: some View {
        control
            .accessibilityLabel(item.title)
            .accessibilityValue(item.accessibilityValue ?? Text(verbatim: ""))
            .accessibilityHint(item.hint ?? Text(verbatim: ""))
            .accessibilityIdentifier("quick.\(item.id)")
    }

    /// The control for the item's kind.
    @ViewBuilder private var control: some View {
        switch item.kind {
        case .button(let action):
            Button {
                close()
                action()
            } label: {
                QuickListRowLabel(item: item)
            }
            .buttonStyle(NopeTileStyle(isOn: item.isOn))
        case .toggle(let isOn, let set):
            Button {
                set(!isOn)
            } label: {
                QuickListRowLabel(item: item)
            }
            .buttonStyle(NopeTileStyle(isOn: item.isOn))
            .accessibilityAddTraits(isOn ? .isSelected : [])
        case .menu(let options):
            UprightMenu {
                QuickMenuPicker(item: item, options: options)
            } label: {
                QuickListRowLabel(item: item)
            }
            .buttonStyle(NopeTileStyle(isOn: item.isOn))
        }
    }
}

/// A list row's content: the name in the body style, the value under it in the secondary color.
struct QuickListRowLabel: View {
    /// The item.
    let item: QuickControlItem

    /// Creates the view for an item.
    ///
    /// - Parameter item: The item.
    init(item: QuickControlItem) {
        self.item = item
    }

    /// The color of the value, set by the tile style for its state.
    @Environment(\.nopeSecondaryLabel) private var secondaryLabel

    /// The name over the value.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            item.title
                .font(.body.weight(.semibold))
            if let value = item.value {
                value
                    .font(.body)
                    .foregroundStyle(secondaryLabel)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Layout

/// The vertical gaps of Q (docs/design/release-1.1-final.md, section 23; decision 135): the tiles
/// keep 8 points between them, and Hide Controls and Settings sit 16 points under the tiles, twice
/// that, so they read as a group of their own rather than as more tiles.
enum QuickPanelMetrics {
    /// The space between tiles, across and down: ``NopeSpace/xs``, 8 points.
    static let tileGap = NopeSpace.xs

    /// The space between the last row of tiles and the foot, in the panel and in the list:
    /// ``NopeSpace/m``, 16 points.
    static let footGap = NopeSpace.m

    /// The space above and below each row of the list at the accessibility text sizes:
    /// ``NopeSpace/xxs``, 4 points, so two rows are 8 points apart, as tiles are.
    static let listRowInset = NopeSpace.xxs

    /// The space above Hide Controls in the list: with the last tile row's own inset below it,
    /// the two groups are ``footGap`` apart.
    static let listFootTopInset = footGap - listRowInset

    /// The space between the panel's edge and its tiles and foot: ``NopeSpace/m``, 16 points,
    /// with the foot under the tiles; ``NopeSpace/s``, 12 points, with the foot beside them, so
    /// the five rows of the fullest set fit across a 375-point-wide iPhone held sideways
    /// (owner decision of 2026-12-12; docs/design/release-1.1-final.md, section 23).
    ///
    /// - Parameter form: Where the foot sits.
    /// - Returns: The padding, in points.
    static func padding(_ form: QuickPanelFootForm) -> CGFloat {
        form == .under ? NopeSpace.m : NopeSpace.s
    }

    /// The room the turned status keeps beside Q's panel along the picture while the iPhone is
    /// sideways, in points: enough for the format status, a warning chip and the pills on one
    /// line or two (owner decision of 2026-12-12, "about 120 points"; with less, on the iPhone SE
    /// (3rd generation) Simulator, iOS 27.2, "Processed" wrapped a letter or two to a line).
    static let sidewaysStatusRoom: CGFloat = 120

    /// The width of the tiles in rows of a column count, each tile `tileWidth` wide and
    /// ``tileGap`` apart.
    ///
    /// - Parameters:
    ///   - columns: The tiles in each row.
    ///   - tileWidth: Each tile's width, in points.
    /// - Returns: The width, in points.
    static func tilesWidth(columns: Int, tileWidth: CGFloat) -> CGFloat {
        let count = CGFloat(max(columns, 1))
        return count * tileWidth + (count - 1) * tileGap
    }

    /// The foot beside the tiles on an iPhone held sideways, and the panel's width before
    /// turning (owner decisions of 2026-12-12; docs/design/release-1.1-final.md, section 23).
    ///
    /// The tiles keep the width they have with the foot under them, three to a row, and the
    /// foot's 44-point symbol buttons are ``footGap`` from them, all inside ``padding(_:)``.
    /// Where that is longer than `maxLength` (the iPhone SE size), the rows hold fewer tiles of
    /// the same width, and the tiles scroll.
    ///
    /// - Parameters:
    ///   - underWidth: The panel's width with the foot under the tiles, in points.
    ///   - maxLength: The longest the panel may be along the picture, in points.
    /// - Returns: The form and the panel's width, in points.
    static func beside(underWidth: CGFloat, maxLength: CGFloat) -> (form: QuickPanelFootForm, width: CGFloat) {
        let tileWidth = QuickTileMetrics.columnWidth(
            columns: QuickTileMetrics.maxColumns, width: underWidth - 2 * padding(.under), spacing: tileGap)
        let around = 2 * NopeSpace.s + footGap + NopeSize.iconButton
        var columns = QuickTileMetrics.maxColumns
        while columns > 1, around + tilesWidth(columns: columns, tileWidth: tileWidth) > maxLength {
            columns -= 1
        }
        return (.beside(columns: columns, tileWidth: tileWidth), around + tilesWidth(columns: columns, tileWidth: tileWidth))
    }

    /// The space the panel keeps from the picture area's edges in the column layout:
    /// ``NopeSpace/xs``, 8 points, at the top, the trailing side and the lower edge.
    static let columnInset = NopeSpace.xs

    /// The height at the top of the column layout's picture area that the status takes, in points,
    /// for ``columnTopInset(statusHeight:areaHeight:panelHeight:holdsNotices:)``: above the picture, the space
    /// down to the picture's top; on the picture, down to the status's lower edge with
    /// ``NopeSpace/xs`` under it, so the panel doesn't cover the status (on the open iPhone Duo,
    /// turned, it covered the last 14 points of the sound meter in 16:9; iOS 27.2 Simulator).
    ///
    /// - Parameters:
    ///   - pictureTop: How far the picture's top lies under the area's top, in points.
    ///   - statusHeight: The status's measured height on the picture, in points; zero when it
    ///     isn't known or the panel keeps the whole area.
    ///   - isOnPicture: Whether the status is on the picture, not above it.
    /// - Returns: The height, never negative; zero for a status on the picture without a height.
    static func columnStatusReach(pictureTop: CGFloat, statusHeight: CGFloat, isOnPicture: Bool) -> CGFloat {
        guard isOnPicture else { return max(pictureTop - columnInset, 0) }
        guard statusHeight > 0 else { return 0 }
        // The status starts ``NopeSpace/xs`` under the picture's top; the panel keeps
        // ``columnInset`` under what this returns, which is the gap between the two.
        return max(pictureTop + NopeSpace.xs + statusHeight, 0)
    }

    /// How far under the area's top the panel's own space starts in the column layout, in
    /// points: under the status that lies above the picture, while the whole panel fits there
    /// without scrolling. A panel too tall for that keeps the whole area, as before, and covers
    /// the status (on the open iPhone Duo, turned, it cut through the format's text; iOS 27.2
    /// Simulator).
    ///
    /// - Parameters:
    ///   - statusHeight: The height at the area's top that the status above the picture takes,
    ///     in points; zero where it is on the picture.
    ///   - areaHeight: The picture area's height, in points.
    ///   - panelHeight: The panel's height with all its content, in points.
    ///   - holdsNotices: Whether the height is down to a warning's or a banner's lower edge. Those
    ///     are never covered while half the area is left for the panel, which then scrolls.
    /// - Returns: The status's height, or zero.
    static func columnTopInset(
        statusHeight: CGFloat, areaHeight: CGFloat, panelHeight: CGFloat, holdsNotices: Bool = false
    ) -> CGFloat {
        guard statusHeight > 0 else { return 0 }
        let fits = panelHeight <= areaHeight - statusHeight - 2 * columnInset
        return fits || (holdsNotices && statusHeight <= areaHeight / 2) ? statusHeight : 0
    }

    /// Where the panel sits in the column layout, measured down from the top of the picture area
    /// beside the control column (docs/design/release-1.1-final.md, section 23).
    ///
    /// The panel lies between two limits, ``columnInset`` under the area's top and
    /// ``columnInset`` above its lower edge. While it fits between the top limit and Q's line,
    /// its bottom is level with Q's bottom. When it is taller, its top sits at the top limit and
    /// it reaches down as far as its content needs. Only when it is taller than both limits allow
    /// does it fill them, and then it scrolls.
    ///
    /// - Parameters:
    ///   - areaHeight: The picture area's height, in points.
    ///   - quickLine: Q's bottom edge, in points down from the area's top.
    ///   - panelHeight: The panel's height with all its content, in points.
    /// - Returns: The panel's top, in points down from the area's top, and its height.
    static func columnPlacement(areaHeight: CGFloat, quickLine: CGFloat, panelHeight: CGFloat) -> QuickPanelColumnPlacement {
        let top = columnInset
        let bottom = max(areaHeight - columnInset, top)
        let line = min(max(quickLine, top), bottom)
        if panelHeight <= line - top {
            return QuickPanelColumnPlacement(top: line - panelHeight, height: panelHeight)
        }
        return QuickPanelColumnPlacement(top: top, height: min(panelHeight, bottom - top))
    }
}

/// The panel's place in the column layout (``QuickPanelMetrics/columnPlacement(areaHeight:quickLine:panelHeight:)``).
struct QuickPanelColumnPlacement: Equatable {
    /// The panel's top, in points down from the picture area's top.
    let top: CGFloat

    /// The panel's height, in points; less than its content's when it scrolls.
    let height: CGFloat

    /// Creates a placement.
    ///
    /// - Parameters:
    ///   - top: The panel's top, in points down from the picture area's top.
    ///   - height: The panel's height, in points.
    init(top: CGFloat, height: CGFloat) {
        self.top = top
        self.height = height
    }
}

/// Places Q's panel over the picture area beside the control column, at its trailing edge, by
/// ``QuickPanelMetrics/columnPlacement(areaHeight:quickLine:panelHeight:)``. It takes the whole
/// area and draws nothing of its own, so it is there whether or not Q is open and the panel
/// keeps its own transition.
struct QuickPanelColumnLayout: Layout {
    /// The distance from the area's lower edge up to Q's bottom edge, in points.
    let quickLineInset: CGFloat

    /// The height at the area's top that the status above the picture takes, in points, which
    /// the panel leaves free while it fits under it; zero where the status is on the picture.
    let statusHeight: CGFloat

    /// Whether ``statusHeight`` is down to a warning's or a banner's lower edge, which the panel
    /// leaves free also where it then scrolls.
    let holdsNotices: Bool

    /// Creates the layout.
    ///
    /// - Parameters:
    ///   - quickLineInset: The distance from the area's lower edge up to Q's bottom edge, in
    ///     points.
    ///   - statusHeight: The height at the area's top that the status above the picture takes,
    ///     in points.
    ///   - holdsNotices: Whether that height is down to a warning's or a banner's lower edge.
    init(quickLineInset: CGFloat, statusHeight: CGFloat = 0, holdsNotices: Bool = false) {
        self.quickLineInset = quickLineInset
        self.statusHeight = statusHeight
        self.holdsNotices = holdsNotices
    }

    /// The whole space offered.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The panel, or nothing while Q is closed.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    /// Places the panel at the trailing edge, at the height its content and the limits give.
    ///
    /// - Parameters:
    ///   - bounds: The picture area.
    ///   - proposal: The proposed size.
    ///   - subviews: The panel, or nothing while Q is closed.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            let content = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            let top = QuickPanelMetrics.columnTopInset(
                statusHeight: statusHeight, areaHeight: bounds.height, panelHeight: content.height, holdsNotices: holdsNotices)
            let placement = QuickPanelMetrics.columnPlacement(
                areaHeight: bounds.height - top, quickLine: bounds.height - top - quickLineInset, panelHeight: content.height)
            subview.place(
                at: CGPoint(x: bounds.maxX, y: bounds.minY + top + placement.top), anchor: .topTrailing,
                proposal: ProposedViewSize(width: bounds.width, height: placement.height))
        }
    }
}

/// The measurements behind the tile grid's column count, as plain functions, so they are tested
/// without drawing.
enum QuickTileMetrics {
    /// The most columns: three (docs/design/BUILD-SPEC.md, 3.6).
    static let maxColumns = 3

    /// The widest character as a share of a line's height: about 0.95 em for "W" in the system
    /// font, whose lines are about 1.2 em high. A word broken between characters fills its line
    /// to within one character; German and other languages also hyphenate, and a hyphenated
    /// line usually ends further from the edge, so the bound is kept as tight as it safely can
    /// be (a looser one stopped at a hyphenated "Kurze Verschluss-" and dropped to one column).
    /// Measured on the iOS 27.2 Simulator: "Kurze Verschlusszeit" at the largest standard size
    /// is 171 points on one line with lines 21.7 points high.
    static let widestCharacterPerLineHeight: CGFloat = 0.8

    /// The space a tile adds on each side of its content: ``NopeTileStyle`` pads the content by
    /// ``NopeSpace/s`` on the leading side and ``NopeSpace/xs`` on the trailing side.
    static let tileHorizontalPadding = NopeSpace.s + NopeSpace.xs

    /// Whether names in a language may break between any two characters, as Japanese and
    /// Chinese are written without spaces between words; Korean, like the other launch
    /// languages, breaks between words.
    ///
    /// - Parameter languageCode: The language's code, such as "ja", or `nil`.
    /// - Returns: `true` for Japanese and Chinese.
    static func breaksAnywhere(languageCode: String?) -> Bool {
        languageCode == "ja" || languageCode == "zh"
    }

    /// The narrowest width at which a text wraps only between words, found without knowing its
    /// words.
    ///
    /// Text that must wrap breaks between words while each word fits on a line, and in the
    /// middle of a word only when the word is wider than the line; a word broken that way fills
    /// its line to within a character of the width. So, from the one-line width, this asks for
    /// one point less each time and takes the width the text then lays out at; it stops at the
    /// last width before a layout filled its line to within `characterWidth`. A text whose
    /// lines happen to end that close to the edge stops early, which only asks for more room.
    ///
    /// - Parameters:
    ///   - singleLineWidth: The text's width on one line, in points.
    ///   - characterWidth: The widest a character can be, in points
    ///     (``widestCharacterPerLineHeight`` of the line height).
    ///   - laidOutWidth: The width the text takes when it is offered a width, in points.
    /// - Returns: The narrowest width without a word broken, in points.
    static func wordSafeWidth(
        singleLineWidth: CGFloat, characterWidth: CGFloat, laidOutWidth: (CGFloat) -> CGFloat
    ) -> CGFloat {
        var width = singleLineWidth.rounded(.up)
        // Each step makes the width at least a point narrower, so this ends; the bound only
        // guards against a measurement that doesn't follow the rule.
        for _ in 0..<64 {
            let offered = width - 1
            guard offered > characterWidth else { return width }
            let laidOut = laidOutWidth(offered)
            guard laidOut <= offered - characterWidth else { return width }
            width = laidOut.rounded(.up)
        }
        return width
    }

    /// The width of each column for a column count.
    ///
    /// - Parameters:
    ///   - columns: The number of columns, at least 1.
    ///   - width: The grid's width, in points.
    ///   - spacing: The space between columns, in points.
    /// - Returns: The column width, in points.
    static func columnWidth(columns: Int, width: CGFloat, spacing: CGFloat) -> CGFloat {
        let count = CGFloat(max(columns, 1))
        return max((width - spacing * (count - 1)) / count, 0)
    }

    /// The most columns, up to `limit` (``maxColumns`` by default), at which every tile fits;
    /// one when even one column is too narrow.
    ///
    /// - Parameters:
    ///   - requiredWidths: Each tile's narrowest width, in points.
    ///   - width: The grid's width, in points.
    ///   - spacing: The space between columns, in points.
    ///   - limit: The most columns allowed.
    /// - Returns: The column count.
    static func columnCount(requiredWidths: [CGFloat], width: CGFloat, spacing: CGFloat, maxColumns limit: Int = maxColumns) -> Int {
        let widest = requiredWidths.max() ?? 0
        for columns in stride(from: min(limit, maxColumns), to: 1, by: -1)
        where columnWidth(columns: columns, width: width, spacing: spacing) >= widest {
            return columns
        }
        return 1
    }

    /// The rows of a grid: the indexes of the tiles in each row, in reading order.
    ///
    /// - Parameters:
    ///   - count: The number of tiles.
    ///   - columns: The column count, at least 1.
    /// - Returns: The rows.
    static func rows(count: Int, columns: Int) -> [Range<Int>] {
        let columns = max(columns, 1)
        return stride(from: 0, to: count, by: columns).map { $0..<min($0 + columns, count) }
    }
}

/// The tiles in rows of equal columns, three when every tile fits, otherwise two or one.
///
/// Its subviews come in threes: each tile, then its name and its value, both hidden. A tile fits
/// a column when its name and its value each wrap there only between words (``QuickTileMetrics/wordSafeWidth(singleLineWidth:characterWidth:laidOutWidth:)``).
/// A `LazyVGrid` of flexible columns can't make that choice: its tiles fill whatever width they
/// get, so a long word was broken across lines instead ("Third / s"). Tiles in a row share the
/// tallest one's height. Right to left, SwiftUI mirrors the placement.
struct QuickTileGrid: Layout {
    /// The space between tiles, across and down.
    let spacing: CGFloat

    /// Whether names may break between any two characters (Japanese and Chinese).
    let breaksAnywhere: Bool

    /// The most tiles in a row.
    let maxColumns: Int

    /// Creates the grid.
    ///
    /// - Parameters:
    ///   - spacing: The space between tiles, across and down, in points.
    ///   - breaksAnywhere: Whether names may break between any two characters.
    ///   - maxColumns: The most tiles in a row; three by default (``QuickTileMetrics/maxColumns``).
    init(spacing: CGFloat, breaksAnywhere: Bool, maxColumns: Int = QuickTileMetrics.maxColumns) {
        self.spacing = spacing
        self.breaksAnywhere = breaksAnywhere
        self.maxColumns = maxColumns
    }

    /// Each tile's narrowest width, worked out once per set of subviews.
    struct Cache {
        /// The narrowest width of each tile, in points, in order.
        var requiredWidths: [CGFloat]

        /// Creates the cache.
        ///
        /// - Parameter requiredWidths: The narrowest width of each tile, in points, in order.
        init(requiredWidths: [CGFloat]) {
            self.requiredWidths = requiredWidths
        }
    }

    /// Measures every tile's narrowest width.
    ///
    /// - Parameter subviews: The tiles and their measuring copies.
    /// - Returns: The cache.
    func makeCache(subviews: Subviews) -> Cache {
        Cache(requiredWidths: requiredWidths(subviews))
    }

    /// Measures again when the subviews change.
    ///
    /// - Parameters:
    ///   - cache: The cache.
    ///   - subviews: The tiles and their measuring copies.
    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache.requiredWidths = requiredWidths(subviews)
    }

    /// The grid's size: as wide as offered (or three of the widest tile), as tall as its rows.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The tiles and their measuring copies.
    ///   - cache: The tiles' narrowest widths.
    /// - Returns: The grid's size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let tiles = tileViews(subviews)
        guard !tiles.isEmpty else { return .zero }
        let width = proposal.width ?? idealWidth(cache)
        let columns = QuickTileMetrics.columnCount(requiredWidths: cache.requiredWidths, width: width, spacing: spacing, maxColumns: maxColumns)
        let heights = rowHeights(tiles, columns: columns, width: width)
        return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(heights.count - 1, 0)))
    }

    /// Places the tiles row by row from the leading edge, and the measuring copies out of sight.
    ///
    /// - Parameters:
    ///   - bounds: Where to place the tiles.
    ///   - proposal: The proposed size.
    ///   - subviews: The tiles and their measuring copies.
    ///   - cache: The tiles' narrowest widths.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        // At their natural size, so nothing reads them as clipped text; they are hidden.
        for index in subviews.indices where index % 3 != 0 {
            subviews[index].place(at: bounds.origin, proposal: .unspecified)
        }
        let tiles = tileViews(subviews)
        let columns = QuickTileMetrics.columnCount(requiredWidths: cache.requiredWidths, width: bounds.width, spacing: spacing, maxColumns: maxColumns)
        let columnWidth = QuickTileMetrics.columnWidth(columns: columns, width: bounds.width, spacing: spacing)
        let rows = QuickTileMetrics.rows(count: tiles.count, columns: columns)
        let heights = rowHeights(tiles, columns: columns, width: bounds.width)
        var y = bounds.minY
        for (row, height) in zip(rows, heights) {
            for (column, index) in row.enumerated() {
                let x = bounds.minX + CGFloat(column) * (columnWidth + spacing)
                tiles[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: columnWidth, height: height))
            }
            y += height + spacing
        }
    }

    /// The tiles, without their measuring copies.
    ///
    /// - Parameter subviews: The tiles and their measuring copies.
    /// - Returns: Every third subview, from the first.
    private func tileViews(_ subviews: Subviews) -> [LayoutSubview] {
        stride(from: 0, to: subviews.count, by: 3).map { subviews[$0] }
    }

    /// The width that gives every tile its narrowest width in three columns.
    ///
    /// - Parameter cache: The tiles' narrowest widths.
    /// - Returns: The width, in points.
    private func idealWidth(_ cache: Cache) -> CGFloat {
        let columns = CGFloat(min(maxColumns, QuickTileMetrics.maxColumns))
        return (cache.requiredWidths.max() ?? 0) * columns + spacing * (columns - 1)
    }

    /// The height of each row: its tallest tile at the column width.
    ///
    /// - Parameters:
    ///   - tiles: The tiles.
    ///   - columns: The column count.
    ///   - width: The grid's width.
    /// - Returns: The rows' heights.
    private func rowHeights(_ tiles: [LayoutSubview], columns: Int, width: CGFloat) -> [CGFloat] {
        let columnWidth = QuickTileMetrics.columnWidth(columns: columns, width: width, spacing: spacing)
        return QuickTileMetrics.rows(count: tiles.count, columns: columns).map { row in
            row.map { tiles[$0].sizeThatFits(ProposedViewSize(width: columnWidth, height: nil)).height }.max() ?? 0
        }
    }

    /// The narrowest width at which a text wraps only between words or at the system's
    /// hyphenation points; in Japanese and Chinese, which may break anywhere, about one character.
    ///
    /// - Parameter text: The measuring copy of a name or value.
    /// - Returns: The width, in points.
    private func wordSafeWidth(_ text: LayoutSubview) -> CGFloat {
        let line = text.sizeThatFits(.unspecified)
        guard !breaksAnywhere else { return line.height }
        let characterWidth = line.height * QuickTileMetrics.widestCharacterPerLineHeight
        return QuickTileMetrics.wordSafeWidth(singleLineWidth: line.width, characterWidth: characterWidth) { offered in
            text.sizeThatFits(ProposedViewSize(width: offered, height: nil)).width
        }
    }

    /// Each tile's narrowest width: the word-safe width of its name or of its value, whichever is
    /// wider, plus the tile's padding, and never under the 44-point target. The symbol before
    /// the value isn't counted: the tile leaves it out where it doesn't fit.
    ///
    /// - Parameter subviews: The tiles and their measuring copies.
    /// - Returns: The widths, in tile order.
    private func requiredWidths(_ subviews: Subviews) -> [CGFloat] {
        stride(from: 0, to: subviews.count - 2, by: 3).map { index in
            let nameWidth = wordSafeWidth(subviews[index + 1])
            let valueWidth = wordSafeWidth(subviews[index + 2])
            return max(max(nameWidth, valueWidth) + QuickTileMetrics.tileHorizontalPadding, NopeSize.minTarget)
        }
    }
}

/// One view as tall as it would like to be, up to the height offered and up to a fixed limit,
/// such as a scroll view that hugs short content and scrolls long content.
struct HuggingHeight: Layout {
    /// The most the view may be, in points, even when no height is offered.
    let maxHeight: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter maxHeight: The most the view may be, in points, even when no height is
    ///   offered (as inside `fixedSize`); by default no limit.
    init(maxHeight: CGFloat = .infinity) {
        self.maxHeight = maxHeight
    }

    /// The height to take: the view's ideal height, capped at the offered height and at the limit.
    ///
    /// - Parameters:
    ///   - ideal: The view's ideal height at the offered width, in points.
    ///   - offered: The offered height, or `nil` when none is offered.
    ///   - maxHeight: The limit, in points.
    /// - Returns: The height, in points.
    static func height(ideal: CGFloat, offered: CGFloat?, maxHeight: CGFloat) -> CGFloat {
        min(ideal, offered ?? ideal, maxHeight)
    }

    /// The view's ideal height at the offered width, capped at the offered height and the limit.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The one view.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let ideal = view.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? ideal.width, height: Self.height(ideal: ideal.height, offered: proposal.height, maxHeight: maxHeight))
    }

    /// Gives the view the whole bounds.
    ///
    /// - Parameters:
    ///   - bounds: Where to place the view.
    ///   - proposal: The proposed size.
    ///   - subviews: The one view.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Two views side by side in equal halves when both fit there at their natural widths;
/// otherwise one above the other, each the full width. Unlike `ViewThatFits`, it measures the
/// views' content, so buttons that stretch to fill their space don't always count as fitting.
struct SideBySideOrStacked: Layout {
    /// The space between the two views.
    let spacing: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter spacing: The space between the views, in points.
    init(spacing: CGFloat) {
        self.spacing = spacing
    }

    /// Whether the views go side by side at a width.
    ///
    /// - Parameters:
    ///   - subviews: The views.
    ///   - width: The width offered.
    /// - Returns: `true` when each view's natural width fits half the width.
    private func isSideBySide(_ subviews: Subviews, width: CGFloat) -> Bool {
        let half = (width - spacing * CGFloat(max(subviews.count - 1, 0))) / CGFloat(max(subviews.count, 1))
        return subviews.allSatisfy { $0.sizeThatFits(.unspecified).width <= half }
    }

    /// The size: the width offered, or the natural widths side by side; the height of the
    /// taller view, or of both stacked.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The views.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let gaps = spacing * CGFloat(subviews.count - 1)
        let width = proposal.width ?? (subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0) * CGFloat(subviews.count) + gaps
        if isSideBySide(subviews, width: width) {
            let half = (width - gaps) / CGFloat(subviews.count)
            let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: half, height: nil)).height }.max() ?? 0
            return CGSize(width: width, height: height)
        }
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(width: width, height: heights.reduce(0, +) + gaps)
    }

    /// Places the views side by side from the leading edge, or one above the other.
    ///
    /// - Parameters:
    ///   - bounds: Where to place the views.
    ///   - proposal: The proposed size.
    ///   - subviews: The views.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let gaps = spacing * CGFloat(subviews.count - 1)
        if isSideBySide(subviews, width: bounds.width) {
            let half = (bounds.width - gaps) / CGFloat(subviews.count)
            let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: half, height: nil)).height }.max() ?? 0
            for (index, subview) in subviews.enumerated() {
                subview.place(
                    at: CGPoint(x: bounds.minX + CGFloat(index) * (half + spacing), y: bounds.minY),
                    proposal: ProposedViewSize(width: half, height: height))
            }
            return
        }
        var y = bounds.minY
        for subview in subviews {
            let height = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
            subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: height))
            y += height + spacing
        }
    }
}
