import SwiftUI

/// One row of the watch remote's column (issue #226; docs/design/release-1.1-final.md, 9): the
/// structure every row below the main button shares, so the rows and the main button read as
/// parts of one screen.
///
/// The grid: the icon in a fixed column; the title beside it in `headline`; the forward mark at
/// the trailing edge of the title's first line, where the row opens something; and each
/// secondary line (`footnote`, secondary) under the title's text, not under the icon,
/// left-aligned when it wraps. The row is the main button's full width, with 12 points of side
/// padding and 8 above and below, and at least 44 points high. Use it as the label of a `Button`
/// styled with ``WatchRowStyle``, which draws the rounded rectangle.
///
/// ```swift
/// Button { isChoosingDelay = true } label: {
///     WatchRow(symbol: "timer", title: WatchText.delay, lines: ["Off"], opensSomething: true,
///              proofName: "WatchDelay")
/// }
/// .buttonStyle(WatchRowStyle())
/// ```
struct WatchRow: View {
    /// The SF Symbol in the icon column.
    let symbol: String

    /// The color of the icon: the result's tone, or `nil` for the row's foreground, which the
    /// style dims when the row is disabled.
    var symbolColor: Color?

    /// The title, localized.
    let title: String

    /// The secondary lines under the title, localized: a value, an age, a result.
    let lines: [String]

    /// Whether the row opens something (a list or a sheet): it then shows the forward mark.
    let opensSomething: Bool

    /// The name the row's measured layout is reported under in Debug builds, for the UI tests:
    /// the row's accessibility identifier.
    let proofName: String

    /// The icon column's width: 22 points at the default size, the figure's column
    /// (docs/design/release-1.1-final/watch-rows.html), scaled with the title's text size so a
    /// larger symbol still fits its column.
    @ScaledMetric(relativeTo: .headline) private var iconColumnWidth: CGFloat = 22

    /// The side padding: 12 points (design 9).
    static let sidePadding = NopeSpace.s

    /// The padding above and below: 8 points (design 9).
    static let verticalPadding = NopeSpace.xs

    /// The smallest height: 44 points, the smallest target.
    static let minHeight = NopeSize.minTarget

    /// The gap between the icon column and the title's text, and between the title and the
    /// forward mark: 4 points.
    static let columnGap = NopeSpace.xxs

    /// The icon, the title with the forward mark, and the lines under the title's text.
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.columnGap) {
            Image(systemName: symbol)
                .font(.headline)
                .foregroundStyle(symbolColor.map(AnyShapeStyle.init) ?? AnyShapeStyle(.foreground))
                .frame(width: iconColumnWidth)
                .proofPart("icon")
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: Self.columnGap) {
                    rowText(title)
                        .font(.headline)
                        .proofPart("title")
                    // The title takes the row's width whether or not the mark follows it.
                    Spacer(minLength: 0)
                    if opensSomething {
                        Image(systemName: "chevron.forward")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(NopeColor.labelSecondary)
                            .accessibilityHidden(true)
                            .proofPart("mark")
                    }
                }
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    rowText(line)
                        .font(.footnote)
                        .foregroundStyle(NopeColor.labelSecondary)
                        .proofPart("line\(index + 1)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Self.sidePadding)
        .padding(.vertical, Self.verticalPadding)
        .frame(maxWidth: .infinity, minHeight: Self.minHeight, alignment: .leading)
        #if DEBUG
        .modifier(WatchRowProof(name: proofName))
        #endif
    }

    /// Text of the row: leading-aligned and whole when it wraps, never centered or cut, at every
    /// text size (issue #226: "Saved and signed" wrapped with "signed" centered and cut).
    ///
    /// - Parameter text: The words.
    /// - Returns: The text view.
    private func rowText(_ text: String) -> some View {
        Text(verbatim: text)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The look of a ``WatchRow`` button: a rounded rectangle with 16-point corners and the control
/// fill (design 9; decision 106 (a)). A capsule is kept for the main button only: it holds one
/// line, and a row holds two or three. A disabled row keeps its layout and takes the disabled
/// colors; while the wrist is down (Always On) the row is drawn as its outline, as the main
/// button is, so no large filled area stays lit. Custom, because the system's watch button style
/// is a capsule inset from the column's edges.
struct WatchRowStyle: ButtonStyle {
    /// The corner radius, in points: 16 (design 9; the figure's `border-radius: 16px`).
    static let cornerRadius: CGFloat = 16

    /// Whether the row can be used.
    @Environment(\.isEnabled) private var isEnabled

    /// Whether the wrist is down (Always On).
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    /// The row on its fill, or in its outline.
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        return configuration.label
            .foregroundStyle(isEnabled ? NopeColor.label : NopeColor.labelSecondary)
            .background {
                if isLuminanceReduced {
                    shape.strokeBorder(NopeColor.labelSecondary, lineWidth: MainButtonStyle.outlineWidth)
                } else {
                    shape.fill(isEnabled ? NopeColor.controlFill : NopeColor.disabledFill)
                }
            }
            .contentShape(shape)
            .opacity(configuration.isPressed ? NopeMotion.pressedOpacity : 1)
    }
}

extension View {
    /// Marks a part of a ``WatchRow`` for the Debug builds' layout report; nothing in Release.
    ///
    /// - Parameter name: The part's name: "icon", "title", "mark", "line1"….
    /// - Returns: The view.
    @ViewBuilder
    fileprivate func proofPart(_ name: String) -> some View {
        #if DEBUG
        anchorPreference(key: WatchRowPartsKey.self, value: .bounds) { [name: $0] }
        #else
        self
        #endif
    }
}

#if DEBUG
/// Debug builds only: the measured layout of one row, in the row's own coordinates, where the
/// row's frame is `(0, 0, width, height)`.
struct WatchRowLayout: Equatable {
    /// The row's size, in points.
    let size: CGSize

    /// The frames of the row's parts by name ("icon", "title", "mark", "line1"…), in points.
    let parts: [String: CGRect]

    /// The layout as text for the screen's Debug value, with no ", " inside, because the UI tests
    /// split that value at ", ": `WatchDelay{size 150.0x52.0 icon 12.0 10.0 22.0 18.0 …}`.
    ///
    /// - Parameter name: The row's name.
    /// - Returns: The text.
    func description(named name: String) -> String {
        func number(_ value: CGFloat) -> String { String(format: "%.1f", Double(value)) }
        let partList = parts.keys.sorted().map { key in
            let frame = parts[key] ?? .zero
            return "\(key) \(number(frame.minX)) \(number(frame.minY)) \(number(frame.width)) \(number(frame.height))"
        }
        return "\(name){size \(number(size.width))x\(number(size.height)) \(partList.joined(separator: " "))}"
    }
}

/// Debug builds only: the parts of a row, as anchors, collected up to the row.
struct WatchRowPartsKey: PreferenceKey {
    /// No parts.
    static let defaultValue: [String: Anchor<CGRect>] = [:]

    /// Every part of the row.
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Debug builds only: the measured layout of every row drawn, by the row's name, for the
/// screen's Debug value (`TextSizeProof`).
///
/// Each row records its own layout here rather than in a preference read by the column: at the
/// default text size, with the bottom bar shown, a preference read by the column carried only a
/// layout of the Try Again row 54 points wide while the row was drawn 204 points wide on 46 mm
/// (measured on the watchOS 27.2 Simulator). Of two layouts of one row, the wider is kept, the
/// drawn one; the UI tests check that the kept width is the drawn row's width, so a layout that
/// isn't the drawn one fails there. A row's entry stays after the row goes, which the tests,
/// one text size per launch, don't meet.
@MainActor
@Observable
final class WatchRowReport {
    /// The one report of the app.
    static let shared = WatchRowReport()

    /// The layouts by the row's name.
    private(set) var layouts: [String: WatchRowLayout] = [:]

    /// Records a row's layout, unless a wider layout of the row is already kept.
    ///
    /// - Parameters:
    ///   - layout: The measured layout.
    ///   - name: The row's name.
    func record(_ layout: WatchRowLayout, named name: String) {
        if let kept = layouts[name], kept.size.width > layout.size.width + 0.5 { return }
        if layouts[name] != layout { layouts[name] = layout }
    }
}

/// Debug builds only: resolves a row's part anchors in the row's own coordinates and records
/// the row's layout (``WatchRowReport``).
struct WatchRowProof: ViewModifier {
    /// The row's name.
    let name: String

    /// The row, with its layout recorded.
    func body(content: Content) -> some View {
        content.overlayPreferenceValue(WatchRowPartsKey.self) { anchors in
            GeometryReader { proxy in
                let layout = WatchRowLayout(size: proxy.size, parts: anchors.mapValues { proxy[$0] })
                Color.clear
                    .onChange(of: layout, initial: true) { _, new in WatchRowReport.shared.record(new, named: name) }
            }
            .accessibilityHidden(true)
        }
    }
}
#endif
