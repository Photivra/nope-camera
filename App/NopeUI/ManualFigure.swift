import NopeCore
import SwiftUI

/// A picture of a topic (`docs/design/manual-1.1.md`, 11 and 20.1): the full width of its row,
/// at most its natural size (one point for each two pixels of the 780-pixel file), centered, on
/// black, with small rounded corners, and its caption under it.
///
/// It is one VoiceOver element: the alternative text as its label, the caption as its value, the
/// image trait and the hint "Shows the picture larger."; the caption's own text is hidden, so it
/// isn't read twice. A tap opens it over the page, where it can be
/// zoomed. A picture that can't be shown draws its alternative text in a dashed outline in its
/// place, keeps its caption, and doesn't open. Pictures show the interface as captured, so they
/// are never mirrored, and they are excluded from Smart Invert, as photos are.
struct ManualFigure: View {
    /// The picture.
    let figure: Manual.Figure

    /// How pictures are found.
    @Environment(\.manualImages) private var images

    /// Whether the picture is open over the page.
    @State private var isOpen = false

    /// The widest a picture is drawn, in points: its natural size, 780 pixels at two pixels a
    /// point (11.2).
    static let naturalWidth: CGFloat = 390

    /// Creates the view.
    ///
    /// - Parameter figure: The picture.
    init(figure: Manual.Figure) {
        self.figure = figure
    }

    /// The picture and its caption.
    var body: some View {
        VStack(spacing: NopeSpace.xs) {
            if let image = images.image(figure.image) {
                Button {
                    isOpen = true
                } label: {
                    ManualPicture(image: image)
                        .frame(maxWidth: Self.naturalWidth)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: figure.alt))
                .accessibilityValue(Text(verbatim: figure.caption))
                .accessibilityAddTraits(.isImage)
                .accessibilityHint(Text(ManualText.showsPictureLarger))
                .accessibilityIdentifier("help.figure.\(figure.shot)")
                .fullScreenCover(isPresented: $isOpen) {
                    ManualPictureViewer(figure: figure, image: image)
                }
            } else {
                missing
            }
            Text(verbatim: figure.caption)
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        }
    }

    /// The alternative text in a dashed outline with the `photo` symbol, in the picture's place.
    private var missing: some View {
        ManualSymbolRow(systemImage: "photo") {
            Text(verbatim: figure.alt)
        }
        .foregroundStyle(CameraStyle.secondaryText)
        .padding(NopeSpace.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            RoundedRectangle(cornerRadius: NopeRadius.small)
                .stroke(style: StrokeStyle(lineWidth: NopeSize.outline, dash: [Self.dash, Self.dash]))
                .foregroundStyle(CameraStyle.secondaryText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: figure.caption))
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("help.figure.missing.\(figure.shot)")
    }

    /// The length of the dashes and gaps of the missing picture's outline, in points.
    static let dash: CGFloat = 4
}

/// The picture itself: scaled to fit its width, on black, with small rounded corners.
struct ManualPicture: View {
    /// The picture.
    let image: Image

    /// Creates the view.
    ///
    /// - Parameter image: The picture.
    init(image: Image) {
        self.image = image
    }

    /// The picture.
    var body: some View {
        image
            .resizable()
            .scaledToFit()
            // Pure black, the camera's own background that the pictures were captured on.
            .background(NopeColor.nightBackground)
            .clipShape(.rect(cornerRadius: NopeRadius.small))
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityIgnoresInvertColors()
    }
}

/// A picture opened over the page: black, the picture at the full width, pinch and double tap
/// to zoom from 1× to 4×, the caption under it, and Done. Night Mode's red covers it.
struct ManualPictureViewer: View {
    /// The picture.
    let figure: Manual.Figure

    /// Its image.
    let image: Image

    /// The zoom: 1 is the full width.
    @State private var scale: CGFloat = 1

    /// The zoom when the pinch started.
    @State private var startScale: CGFloat = 1

    /// Whether Night Mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Closes the picture.
    @Environment(\.dismiss) private var dismiss

    /// The range of the zoom.
    static let zoom: ClosedRange<CGFloat> = 1...4

    /// The zoom a double tap goes to from the full width.
    static let doubleTapZoom: CGFloat = 2

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - figure: The picture.
    ///   - image: Its image.
    init(figure: Manual.Figure, image: Image) {
        self.figure = figure
        self.image = image
    }

    /// The picture, its caption and Done.
    var body: some View {
        VStack(spacing: NopeSpace.m) {
            HStack {
                Spacer()
                // The system checkmark of a sheet's Done, with a full-size target: outside a
                // navigation bar the symbol alone is too small to tap.
                Button {
                    dismiss()
                } label: {
                    Label {
                        Text("Done", bundle: .module, comment: "Button that closes a sheet, such as Settings or Manual Tools.")
                    } icon: {
                        Image(systemName: "checkmark")
                    }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: NopeSize.minTarget, minHeight: NopeSize.minTarget)
                    .contentShape(.rect)
                }
                .accessibilityShowsLargeContentViewer()
                .padding(.horizontal, NopeSpace.m)
            }
            // The picture is laid out at the full width times the zoom, so the scroll view's
            // content is the zoomed picture and a zoomed picture pans to its every edge; at 1× it
            // is centered. Its file's own pixel size doesn't matter: it is scaled to fit.
            GeometryReader { proxy in
                ScrollView([.horizontal, .vertical]) {
                    ManualPicture(image: image)
                        .frame(width: proxy.size.width * scale)
                        .accessibilityElement()
                        .accessibilityLabel(Text(verbatim: figure.alt))
                        .accessibilityValue(Text(verbatim: figure.caption))
                        .accessibilityAddTraits(.isImage)
                        // The zoom without a pinch or a double tap (WCAG 2.2, 2.5.1): VoiceOver's
                        // zoom gesture, and the zoom actions of Voice Control and Switch Control.
                        .accessibilityZoomAction { action in
                            scale = Self.stepped(scale, zoomsIn: action.direction == .zoomIn)
                            startScale = scale
                        }
                        .accessibilityIdentifier("help.figure.open")
                        .frame(minWidth: proxy.size.width, minHeight: proxy.size.height)
                }
                .scrollIndicators(.hidden)
            }
            .gesture(
                MagnifyGesture()
                    .onChanged { value in scale = Self.clamped(startScale * value.magnification) }
                    .onEnded { _ in startScale = scale })
            .onTapGesture(count: 2) {
                scale = scale > Self.zoom.lowerBound ? Self.zoom.lowerBound : Self.doubleTapZoom
                startScale = scale
            }
            Text(verbatim: figure.caption)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, NopeSpace.m)
                .padding(.bottom, NopeSpace.m)
                // The picture's value already says it.
                .accessibilityHidden(true)
        }
        .foregroundStyle(NopeColor.label)
        .background(NopeColor.nightBackground)
        .nightModeStyle(isNightMode)
    }

    /// The zoom after one step of the accessibility zoom action: one whole step in or out, kept
    /// inside the range.
    ///
    /// - Parameters:
    ///   - scale: The zoom now.
    ///   - zoomsIn: Whether the step zooms in.
    /// - Returns: The zoom, from 1 to 4.
    static func stepped(_ scale: CGFloat, zoomsIn: Bool) -> CGFloat {
        clamped(scale + (zoomsIn ? 1 : -1))
    }

    /// A zoom kept inside its range.
    ///
    /// - Parameter scale: The zoom asked for.
    /// - Returns: The zoom, from 1 to 4.
    static func clamped(_ scale: CGFloat) -> CGFloat {
        min(max(scale, zoom.lowerBound), zoom.upperBound)
    }
}
