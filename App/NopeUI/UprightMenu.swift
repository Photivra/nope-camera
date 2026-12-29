import NopeCore
import SwiftUI

// Menus and explanations that read upright on an iPhone held sideways.
//
// The iPhone's camera screen stays in portrait and turns its own content (``UprightUnit``,
// ``PictureOverlay``). A system menu or popover is presented by the window, so it opened in portrait
// and its words lay on their side. No system element turns by itself, so there, and only there, the
// app draws the menu; everywhere else ``UprightMenu`` is the system's `Menu`.

/// One popup to draw over a turned part of the camera: what it shows, where its button is and how
/// it closes. The button reports it while it is open, so it goes away with its button.
struct TurnedPopup {
    /// The button's frame.
    let anchor: Anchor<CGRect>

    /// What the popup shows.
    let content: AnyView

    /// Closes it.
    let close: @MainActor () -> Void

    /// Creates a popup.
    ///
    /// - Parameters:
    ///   - anchor: The button's frame.
    ///   - content: What the popup shows.
    ///   - close: Closes it.
    init(anchor: Anchor<CGRect>, content: AnyView, close: @escaping @MainActor () -> Void) {
        self.anchor = anchor
        self.content = content
        self.close = close
    }
}

/// The open popups of a turned part of the camera, for its host (``TurnedPopupHost``).
struct TurnedPopups: PreferenceKey {
    /// Creates the key. It holds no state.
    init() {}

    /// None.
    static var defaultValue: [TurnedPopup] { [] }

    /// Joins the popups of two views.
    ///
    /// - Parameters:
    ///   - value: The popups so far.
    ///   - nextValue: The next view's.
    static func reduce(value: inout [TurnedPopup], nextValue: () -> [TurnedPopup]) {
        value += nextValue()
    }
}

extension EnvironmentValues {
    /// Whether the view is in a part of the camera that the app turned upright, whose menus and
    /// explanations the app draws too (``TurnedPopupHost``). `false` everywhere else.
    @Entry var isInTurnedPopupHost = false

    /// Whether the view is inside a menu the app draws, rather than a system menu.
    @Entry var isInTurnedMenu = false
}

/// Draws the menus and explanations of a part of the camera that is turned upright as one unit.
/// Apply it inside the turn, to the block being turned.
struct TurnedPopupHost: ViewModifier {
    /// Whether the block is turned now.
    let isTurned: Bool

    /// Creates the host.
    ///
    /// - Parameter isTurned: Whether the block is turned now.
    init(isTurned: Bool) {
        self.isTurned = isTurned
    }

    /// The block, with its open popup over it.
    ///
    /// - Parameter content: The block.
    func body(content: Content) -> some View {
        content
            .environment(\.isInTurnedPopupHost, isTurned)
            .overlayPreferenceValue(TurnedPopups.self) { popups in
                ZStack {
                    if isTurned, let popup = popups.last {
                        TurnedPopupLayer(popup: popup)
                            .transition(.opacity)
                    }
                }
                // A fade doesn't move, so it is the same with Reduce Motion.
                .animation(NopeMotion.fade, value: popups.isEmpty)
            }
    }
}

/// A popup beside its button, over a clear layer that closes it when tapped.
struct TurnedPopupLayer: View {
    /// The popup.
    let popup: TurnedPopup

    /// The layout direction, which the popup's content keeps.
    @Environment(\.layoutDirection) private var layoutDirection

    /// Whether night mode is on, for the outline.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the layer.
    ///
    /// - Parameter popup: The popup.
    init(popup: TurnedPopup) {
        self.popup = popup
    }

    /// The popup. It is solid, as Q's panel: it covers controls and the picture (issue #264).
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: NopeRadius.large)
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { popup.close() }
                    .accessibilityHidden(true)
                // Anchors resolve from the left, also right to left, so the popup is placed from
                // the left and its content gets its own direction back.
                TurnedPopupLayout(anchor: proxy[popup.anchor]) {
                    ScrollView {
                        popup.content
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .foregroundStyle(NopeColor.label)
                    .nopeBackground(.solid, in: shape)
                    .clipShape(shape)
                    // Tells the popup from a dark dial or picture behind it.
                    .overlay { shape.strokeBorder(isNightMode ? NopeColor.nightOutlineUnderMultiply : NopeColor.stripIdle, lineWidth: 1) }
                    .contentShape(shape)
                    .environment(\.layoutDirection, layoutDirection)
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal)
                    .accessibilityAction(.escape) { popup.close() }
                    .accessibilityIdentifier("turnedPopup")
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .onKeyPress(.escape) {
            popup.close()
            return .handled
        }
        // VoiceOver moves into the popup, as into a system menu.
        .onAppear { AccessibilityNotification.ScreenChanged().post() }
    }
}

/// Gives one view its natural size, up to the bounds, beside an anchor (``TurnedPopupPlacement``).
struct TurnedPopupLayout: Layout {
    /// The button's frame, in the layout's own space.
    let anchor: CGRect

    /// Creates the layout.
    ///
    /// - Parameter anchor: The button's frame, in the layout's own space.
    init(anchor: CGRect) {
        self.anchor = anchor
    }

    /// The whole space offered.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The one view.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    /// Places the view beside the anchor.
    ///
    /// - Parameters:
    ///   - bounds: The space.
    ///   - proposal: The proposed size.
    ///   - subviews: The one view.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let view = subviews.first else { return }
        let room = bounds.insetBy(dx: NopeSpace.xs, dy: NopeSpace.xs)
        let width = min(view.sizeThatFits(.unspecified).width, room.width)
        let height = view.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        let frame = TurnedPopupPlacement.frame(
            size: CGSize(width: width, height: height), anchor: anchor.offsetBy(dx: bounds.minX, dy: bounds.minY), in: room,
            gap: NopeSpace.xs)
        view.place(at: frame.origin, proposal: ProposedViewSize(frame.size))
    }
}

/// The button of a popup the app draws: reports the popup to the turned block's host while it is open,
/// and takes VoiceOver back when the popup closes.
///
/// A system menu or popover returns VoiceOver to the button that opened it. A popup the app draws
/// has to do that itself, however it closes: by a choice, a tap outside, the escape gesture or the
/// Escape key. Otherwise VoiceOver is left wherever the system puts it once the popup is gone.
struct TurnedPopupAnchor<Popup: View>: ViewModifier {
    /// Whether the popup is open.
    @Binding var isPresented: Bool

    /// What the popup shows.
    let popup: () -> Popup

    /// Whether the app draws the popup here.
    @Environment(\.isInTurnedPopupHost) private var isInTurnedPopupHost

    /// Whether VoiceOver is on the button.
    @AccessibilityFocusState private var isFocused: Bool

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the popup is open.
    ///   - popup: What the popup shows.
    init(isPresented: Binding<Bool>, popup: @escaping () -> Popup) {
        _isPresented = isPresented
        self.popup = popup
    }

    /// The button.
    ///
    /// - Parameter content: The button.
    func body(content: Content) -> some View {
        content
            .accessibilityFocused($isFocused)
            .anchorPreference(key: TurnedPopups.self, value: .bounds) { anchor in
                guard isPresented else { return [] }
                return [TurnedPopup(anchor: anchor, content: AnyView(popup())) { isPresented = false }]
            }
            .onChange(of: isPresented) { _, isOpen in
                if TurnedPopupPlacement.returnsFocusToButton(isOpen: isOpen, isDrawnByApp: isInTurnedPopupHost) {
                    isFocused = true
                }
            }
    }
}

/// A menu that reads upright however the iPhone is held: the system's `Menu`, or, in a part of the
/// camera the app turned (``TurnedPopupHost``), the same choices drawn by the app.
///
/// Its content is a menu's: buttons, which close it, and ``QuickMenuPicker``. The button style set
/// outside draws its label in both forms.
struct UprightMenu<Items: View, MenuLabel: View>: View {
    /// The choices.
    let items: Items

    /// The button's label.
    let label: MenuLabel

    /// Whether the app draws the menu here.
    @Environment(\.isInTurnedPopupHost) private var isInTurnedPopupHost

    /// Whether the drawn menu is open.
    @State private var isOpen = false

    /// Creates a menu.
    ///
    /// - Parameters:
    ///   - items: The choices.
    ///   - label: The button's label.
    init(@ViewBuilder items: () -> Items, @ViewBuilder label: () -> MenuLabel) {
        self.items = items()
        self.label = label()
    }

    /// The menu's button.
    var body: some View {
        if isInTurnedPopupHost {
            Button {
                isOpen.toggle()
            } label: {
                label
            }
            // VoiceOver returns to the button however the menu closes (``TurnedPopupAnchor``).
            .turnedPopup(isPresented: $isOpen) {
                TurnedMenuItems(close: { isOpen = false }) { items }
            }
            // Turned back, the system's menu takes over, closed.
            .onDisappear { isOpen = false }
        } else {
            Menu {
                items
            } label: {
                label
            }
        }
    }
}

/// The rows of a menu the app draws, one above the other at the menu's width.
struct TurnedMenuItems<Items: View>: View {
    /// Closes the menu, after a row's action.
    let close: @MainActor () -> Void

    /// The rows.
    let items: Items

    /// Creates the rows.
    ///
    /// - Parameters:
    ///   - close: Closes the menu, after a row's action.
    ///   - items: The rows.
    init(close: @escaping @MainActor () -> Void, @ViewBuilder items: () -> Items) {
        self.close = close
        self.items = items()
    }

    /// The rows.
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            items
        }
        .padding(.vertical, NopeSpace.xs)
        .font(.body)
        .buttonStyle(TurnedMenuRowStyle(close: close))
        .environment(\.isInTurnedMenu, true)
    }
}

/// A row of a menu the app draws: does its action, then closes the menu.
struct TurnedMenuRowStyle: PrimitiveButtonStyle {
    /// Closes the menu.
    let close: @MainActor () -> Void

    /// Creates the style.
    ///
    /// - Parameter close: Closes the menu.
    init(close: @escaping @MainActor () -> Void) {
        self.close = close
    }

    /// The row.
    ///
    /// - Parameter configuration: The row's label and action.
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role) {
            configuration.trigger()
            close()
        } label: {
            configuration.label
                .multilineTextAlignment(.leading)
                .padding(.horizontal, NopeSpace.m)
                .padding(.vertical, NopeSpace.xs)
                .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(NopeRowButtonStyle())
    }
}

/// The name over a menu's section, which a menu the app draws sets apart from the choices.
struct UprightMenuHeader: View {
    /// The name.
    let title: Text

    /// Whether the app draws the menu.
    @Environment(\.isInTurnedMenu) private var isInTurnedMenu

    /// Creates a header.
    ///
    /// - Parameter title: The name.
    init(_ title: Text) {
        self.title = title
    }

    /// The name.
    var body: some View {
        if isInTurnedMenu {
            title
                .font(.footnote)
                .foregroundStyle(NopeColor.labelSecondary)
                .padding(.horizontal, NopeSpace.m)
                .padding(.top, NopeSpace.xs)
                .accessibilityAddTraits(.isHeader)
        } else {
            title
        }
    }
}

extension View {
    /// Draws the menus and explanations opened from this block, while it is turned upright
    /// (``TurnedPopupHost``).
    ///
    /// - Parameter isTurned: Whether the block is turned now.
    func hostsTurnedPopups(_ isTurned: Bool) -> some View {
        modifier(TurnedPopupHost(isTurned: isTurned))
    }

    /// Reports a popup to the turned block's host while it is open. It shows nothing outside one.
    /// When it closes there, VoiceOver returns to this view, its button (``TurnedPopupAnchor``).
    ///
    /// - Parameters:
    ///   - isPresented: Whether it is open.
    ///   - content: What it shows.
    func turnedPopup(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> some View) -> some View {
        modifier(TurnedPopupAnchor(isPresented: isPresented, popup: content))
    }
}
