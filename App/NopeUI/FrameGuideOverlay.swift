import NopeCore
import SwiftUI

/// Keeps what is drawn on a video's picture on that picture (issue #22): the camera's picture area
/// has a photo's 4:3 shape, and a 16:9 video is shown whole in it, with bars (decision V30). In
/// Photo, whose picture fills the area, nothing changes.
struct VideoPictureArea: ViewModifier {
    /// The recording's size (`CameraModel.videoDimensions`), or `nil` in Photo.
    let dimensions: PhotoDimensions?

    /// Creates the modifier.
    ///
    /// - Parameter dimensions: The recording's size, or `nil` in Photo.
    init(dimensions: PhotoDimensions?) {
        self.dimensions = dimensions
    }

    /// The content, as large as the video's picture and on it.
    ///
    /// - Parameter content: What is drawn on the picture.
    func body(content: Content) -> some View {
        if let dimensions {
            GeometryReader { proxy in
                let frame = FrameGuideGeometry.picture(of: dimensions, areaAspectRatio: proxy.size.aspectRatio)
                    .frame(in: proxy.size)
                content
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
            }
        } else {
            content
        }
    }
}

/// The frame guide on the camera's picture area: the shape of another picture, as thin lines, with
/// the video's picture shaded outside it (issue #22; docs/design/release-1.3.md, section 4a).
///
/// On screen only and never recorded. Shapes only, as the grid, so it adds nothing to the
/// accessibility tree: the format line says which guide is on. It takes no touches.
struct FrameGuideLayer: View {
    /// The guide.
    let guide: VideoSettings.FrameGuide

    /// The recording's size.
    let dimensions: PhotoDimensions

    /// Which way the recording lies, which the guide follows.
    let orientation: RecordedOrientation

    /// Creates the layer.
    ///
    /// - Parameters:
    ///   - guide: The guide; `VideoSettings/FrameGuide/off` draws nothing.
    ///   - dimensions: The recording's size.
    ///   - orientation: Which way the recording lies.
    init(guide: VideoSettings.FrameGuide, dimensions: PhotoDimensions, orientation: RecordedOrientation) {
        self.guide = guide
        self.dimensions = dimensions
        self.orientation = orientation
    }

    /// The guide on the video's picture.
    var body: some View {
        GeometryReader { proxy in
            let area = proxy.size.aspectRatio
            if let place = FrameGuideGeometry.guide(
                guide, on: dimensions, areaAspectRatio: area, isTurned: orientation.isTurned(areaIsLandscape: area > 1))
            {
                FrameGuideOverlay(place: place)
                    .modifier(VideoPictureArea(dimensions: dimensions))
            }
        }
        .allowsHitTesting(false)
    }
}

/// One guide over a picture: the shade outside it, and its line with the grid's widths, in medium gray
/// (the maintainer's decision of 2026-12-28).
struct FrameGuideOverlay: View {
    /// The guide's place in the picture.
    let place: GuideRectangle

    /// How dark the picture is outside the guide: dark enough to see the shape at a glance, light
    /// enough to see what is about to enter it. This app's choice, to be judged on a device.
    static let shadeOpacity = 0.5

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Creates the guide.
    ///
    /// - Parameter place: Its place in the picture.
    init(place: GuideRectangle) {
        self.place = place
    }

    /// The line's color: medium gray, and the grid's white with Increase Contrast, and in night mode, whose
    /// multiply makes white its red and would make gray a dim one.
    ///
    /// - Parameters:
    ///   - isNightMode: Whether night mode is on.
    ///   - increasesContrast: Whether Increase Contrast is on.
    /// - Returns: The color.
    static func lineColor(isNightMode: Bool, increasesContrast: Bool) -> Color {
        isNightMode || increasesContrast ? NopeColor.pictureGuide.opacity(0.9) : NopeColor.frameGuide
    }

    /// The shade under the line's dark outline and the line.
    var body: some View {
        let line = FrameGuideShape(place: place, inset: GridOverlay.outlineWidth / 2)
        FrameGuideShade(place: place)
            .fill(NopeColor.pictureGuideEdge.opacity(Self.shadeOpacity), style: FillStyle(eoFill: true))
            .overlay(line.stroke(NopeColor.pictureGuideEdge.opacity(0.6), lineWidth: GridOverlay.outlineWidth))
            .overlay(
                line.stroke(
                    Self.lineColor(isNightMode: isNightMode, increasesContrast: contrast == .increased), lineWidth: GridOverlay.lineWidth))
    }
}

/// The guide's rectangle.
struct FrameGuideShape: Shape {
    /// The guide's place in the picture.
    let place: GuideRectangle

    /// How far inside the guide's edge the line runs, in points, so all of it shows where the guide
    /// ends at the picture's edge.
    let inset: CGFloat

    /// Creates the guide's rectangle.
    ///
    /// - Parameters:
    ///   - place: The guide's place in the picture.
    ///   - inset: How far inside the guide's edge the line runs, in points.
    init(place: GuideRectangle, inset: CGFloat) {
        self.place = place
        self.inset = inset
    }

    /// The rectangle.
    ///
    /// - Parameter rect: The picture's rectangle.
    func path(in rect: CGRect) -> Path {
        Path(place.frame(in: rect.size).offsetBy(dx: rect.minX, dy: rect.minY).insetBy(dx: inset, dy: inset))
    }
}

/// The picture outside the guide, filled with the even-odd rule.
struct FrameGuideShade: Shape {
    /// The guide's place in the picture.
    let place: GuideRectangle

    /// Creates the shade.
    ///
    /// - Parameter place: The guide's place in the picture.
    init(place: GuideRectangle) {
        self.place = place
    }

    /// The picture's rectangle with the guide's in it.
    ///
    /// - Parameter rect: The picture's rectangle.
    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRect(place.frame(in: rect.size).offsetBy(dx: rect.minX, dy: rect.minY))
        return path
    }
}

/// The Frame Guides menu in Manual Tools, first under Live Aids, while the camera is in Video (decision
/// V21): the same setting as Settings › Video › Frame Guides.
struct FrameGuidePicker: View {
    /// The camera.
    let model: CameraModel

    /// The person's settings, which keep the choice.
    let settings: NopeSettings

    /// Creates the menu.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - settings: The person's settings.
    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    /// The menu, or nothing in Photo.
    var body: some View {
        if model.video.isOn {
            Picker(
                selection: Binding(
                    get: { settings.video.frameGuide }, set: { guide in settings.changeVideo { $0.frameGuide = guide } })
            ) {
                ForEach(VideoSettings.FrameGuide.allCases, id: \.self) { guide in
                    Text(verbatim: FrameGuideText.name(of: guide)).tag(guide)
                }
            } label: {
                Text(SettingsText.videoFrameGuides)
            }
            .accessibilityIdentifier("manualTools.frameGuides")
        }
    }
}
