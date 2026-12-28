import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Frame guides and false color in Video: their words, where they are drawn, and the settings they
/// share (issue #22; docs/design/release-1.3.md, section 4a). Which rectangle a guide is, and false
/// color's bands, are the package's (`FrameGuideGeometryTests`, `ExposureBandsTests`).
@MainActor
struct FrameGuideTests {
    /// The locale the numbers are checked in.
    static let english = Locale(identifier: "en_US")

    // MARK: - The words

    @Test(arguments: [
        (VideoSettings.FrameGuide.off, "Off"), (.scope, "2.39:1"), (.scope235, "2.35:1"), (.twoToOne, "2:1"),
        (.flat, "1.85:1"), (.widescreen, "16:9"), (.fourByThree, "4:3"), (.square, "1:1"), (.portrait, "4:5"), (.vertical, "9:16"),
    ])
    func eachGuideIsNamedByItsRatio(guide: VideoSettings.FrameGuide, name: String) {
        #expect(FrameGuideText.name(of: guide, locale: Self.english) == name)
        #expect(FrameGuideText.lineValue(guide, locale: Self.english) == (guide == .off ? nil : "Guide \(name)"))
    }

    @Test func theNumbersFollowTheRegion() {
        #expect(FrameGuideText.name(of: .scope, locale: Locale(identifier: "de_DE")) == "2,39:1")
    }

    @Test(arguments: VideoSettings.FrameGuide.allCases)
    func theWrittenRatioIsTheOneDrawn(guide: VideoSettings.FrameGuide) {
        #expect(FrameGuideText.ratioParts(of: guide).map { $0.width / $0.height } == guide.aspectRatio)
    }

    @Test func theFormatLineNamesTheGuideBeforeTheTimeLeft() throws {
        let plan = try #require(VideoControlsTests.plan(.appleLogProRes))
        let guide = try #require(FrameGuideText.lineValue(.scope))
        #expect(VideoText.formatLine(plan, guide: .scope) == factLine("Apple Log · ProRes 422 HQ · 4K · 30 fps · \(guide)"))
        #expect(VideoText.formatLine(plan, guide: .scope, secondsLeft: 0).contains(factLine(" · \(guide) · Less")))
        #expect(VideoText.formatLine(plan, guide: .off) == VideoText.formatLine(plan))
    }

    // MARK: - Where it is drawn

    @Test func aRectangleInPoints() {
        let place = GuideRectangle(x: 0.125, y: 0, width: 0.75, height: 1)
        #expect(place.frame(in: CGSize(width: 400, height: 600)) == CGRect(x: 50, y: 0, width: 300, height: 600))
        #expect(CGSize(width: 300, height: 400).aspectRatio == 0.75)
        #expect(CGSize.zero.aspectRatio == 0)
    }

    @Test func theLineRunsInsideTheGuideAndTheShadeOutsideIt() {
        let place = GuideRectangle(x: 0, y: 0.25, width: 1, height: 0.5)
        let picture = CGRect(x: 10, y: 20, width: 100, height: 200)
        #expect(FrameGuideShape(place: place, inset: 1).path(in: picture).boundingRect == CGRect(x: 11, y: 71, width: 98, height: 98))
        let shade = FrameGuideShade(place: place).path(in: picture)
        #expect(shade.contains(CGPoint(x: 60, y: 30), eoFill: true), "above the guide")
        #expect(!shade.contains(CGPoint(x: 60, y: 120), eoFill: true), "in the guide")
        #expect(!shade.contains(CGPoint(x: 5, y: 30), eoFill: true), "outside the picture")
    }

    /// The colors at points of a view drawn at 300 × 400 points, over mid gray.
    private func brightness(of view: some View, at points: [CGPoint]) throws -> [Double] {
        let renderer = ImageRenderer(content: view.frame(width: 300, height: 400).background(Color(white: 0.5)))
        let image = try #require(renderer.cgImage)
        let context = try #require(
            CGContext(
                data: nil, width: 300, height: 400, bitsPerComponent: 8, bytesPerRow: 300, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 300, height: 400))
        let pixels = try #require(context.makeImage()?.dataProvider?.data as Data?)
        return points.map { Double(pixels[Int($0.y) * 300 + Int($0.x)]) / 255 }
    }

    /// A 16:9 video stands in the middle 225 of the area's 300 points.
    @Test func theGuideShadesTheVideosPictureAndNotTheBars() throws {
        let dimensions = PhotoDimensions(width: 3840, height: 2160)
        let layer = FrameGuideLayer(guide: .square, dimensions: dimensions, orientation: RecordedOrientation())
        let values = try brightness(of: layer, at: [CGPoint(x: 10, y: 10), CGPoint(x: 150, y: 10), CGPoint(x: 150, y: 200)])
        #expect(values[1] < values[0] - 0.1, "shaded above the square, not on the bar")
        #expect(abs(values[2] - values[0]) < 0.02, "the picture in the guide is as it was")
        let none = FrameGuideLayer(guide: .off, dimensions: dimensions, orientation: RecordedOrientation())
        let plain = try brightness(of: none, at: [CGPoint(x: 150, y: 10), CGPoint(x: 150, y: 200)])
        #expect(plain[0] == plain[1])
    }

    /// The line is a medium gray, except with Increase Contrast and in night mode, which reddens white.
    @Test func theLineIsMediumGray() {
        let color = FrameGuideOverlay.lineColor
        #expect(color(false, false) == NopeColor.frameGuide)
        for (isNightMode, increasesContrast) in [(true, false), (false, true), (true, true)] {
            #expect(color(isNightMode, increasesContrast) == NopeColor.pictureGuide.opacity(0.9))
        }
    }

    /// Over a dark, a middle and a bright picture, the line or its dark edge is at least 3:1 against the
    /// picture beside it, in the pixels drawn.
    @Test(arguments: [0.0, 0.5, 1.0])
    func theLineShowsOverAnyPicture(gray: Double) throws {
        let guide = FrameGuideOverlay(place: GuideRectangle(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
            .frame(width: 80, height: 80).background(Color(.sRGB, red: gray, green: gray, blue: gray))
        let renderer = ImageRenderer(content: guide)
        renderer.scale = 4
        let image = try #require(renderer.cgImage)
        let graySpace = try #require(CGColorSpace(name: CGColorSpace.genericGrayGamma2_2))
        let context = try #require(
            CGContext(
                data: nil, width: 320, height: 320, bitsPerComponent: 8, bytesPerRow: 320, space: graySpace,
                bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 320, height: 320))
        let pixels = try #require(context.makeImage()?.dataProvider?.data as Data?)
        // Across the guide's left side, from its edge at 20 points, through the 2.5-point outline and
        // the 1-point line in its middle, into the picture.
        let row = (80..<100).map { pow(Double(pixels[160 * 320 + $0]) / 255, 2.2) }
        let line = row[5], picture = row[19]
        #expect(abs(pow(line, 1 / 2.2) - 0.5) < 0.03, "medium gray: \(line)")
        let contrast = row[1...8].map { (max($0, picture) + 0.05) / (min($0, picture) + 0.05) }.max() ?? 0
        #expect(contrast >= 3, "\(contrast)")
    }

    @Test func whatIsDrawnOnAPictureStaysOnIt() throws {
        let points = [CGPoint(x: 10, y: 200), CGPoint(x: 150, y: 200)]
        let video = VideoPictureArea(dimensions: PhotoDimensions(width: 3840, height: 2160))
        let onVideo = try brightness(of: Color.black.modifier(video), at: points)
        #expect(onVideo[0] > 0.3 && onVideo[1] < 0.02, "a video's bars stay free")
        let onPhoto = try brightness(of: Color.black.modifier(VideoPictureArea(dimensions: nil)), at: points)
        #expect(onPhoto.allSatisfy { $0 < 0.02 }, "a photo fills the area")
    }

    // MARK: - The safe area

    /// A dark line at the box's edge, and the picture as it was inside and outside it. A 3:4 picture in
    /// a 3:4 area fills it, so the box of 80% has its left edge at 30 of 300 points.
    @Test func theSafeAreaIsALineWithoutAShade() throws {
        let dimensions = PhotoDimensions(width: 4000, height: 3000)
        let layer = FrameGuideLayer(guide: .off, dimensions: dimensions, orientation: RecordedOrientation(), safeAreaShare: 0.8)
        let values = try brightness(
            of: layer, at: [CGPoint(x: 10, y: 200), CGPoint(x: 150, y: 200), CGPoint(x: 30, y: 200), CGPoint(x: 32, y: 200)])
        #expect(abs(values[0] - values[1]) < 0.02, "no shade outside the box")
        #expect(min(values[2], values[3]) < values[1] - 0.1, "the line's dark edge")
    }

    /// With a guide, the box is in the guide, not in the picture: a square of 300 points in the middle of
    /// 400, whose 80% begins 80 points from the top.
    @Test func theSafeAreaIsOfTheGuideWhileOneIsOn() throws {
        let dimensions = PhotoDimensions(width: 4000, height: 3000)
        let values = { (share: Double?) in
            try brightness(
                of: FrameGuideLayer(
                    guide: .square, dimensions: dimensions, orientation: RecordedOrientation(), safeAreaShare: share),
                at: [CGPoint(x: 150, y: 80), CGPoint(x: 150, y: 82), CGPoint(x: 150, y: 41)])
        }
        let (plain, boxed) = (try values(nil), try values(0.8))
        #expect(min(boxed[0], boxed[1]) < min(plain[0], plain[1]) - 0.1, "the box's line")
        #expect(abs(boxed[2] - plain[2]) < 0.02, "nothing at 80% of the whole picture")
    }

    /// The line under the switch names the share the app draws.
    @Test func theSwitchNamesTheAppsShare() {
        #expect(FrameGuideText.safeAreaExplanation.contains("\(Int((ViewfinderConfig.safeAreaShare * 100).rounded()))%"))
        #expect(String(localized: SettingsText.title(of: .videoSafeArea)) == "Safe Area")
        #expect(SettingsSearch.place(of: .videoSafeArea) == "Video › All Video Settings")
    }

    // MARK: - Manual Tools

    @Test func theRowsAreOnlyInVideo() async {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .app)
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")
        let option = VideoFormatOption(
            format: .standard, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30],
            stabilization: [.standard: [30]])
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens]),
                recordable: VideoCapabilities(options: [lens.id: [option]]), capturePreference: .bayerRAWWhereAvailable))
        model.video.options = VideoConfig.options
        /// The height the rows take.
        func height() -> CGFloat {
            UIHostingController(rootView: VStack(spacing: 0) { FrameGuidePicker(model: model, settings: settings) })
                .sizeThatFits(in: CGSize(width: 300, height: 400)).height
        }
        await model.send(.start)
        #expect(height() == 0)
        await model.send(.video(.setMode(.video)))
        #expect(height() > 0)
    }

    // MARK: - False color's legend

    @Test func theLegendSaysWhenItsBandsAreApproximate() {
        let line = { String(localized: FalseColorText.lastLine(isApproximate: $0, isNightMode: $1)) }
        #expect(line(false, false) == "Preview · other areas in gray")
        #expect(line(false, true) == "Preview · other areas plain")
        #expect(line(true, false) == "Approximate · other areas in gray")
        #expect(line(true, true) == "Approximate · other areas plain")
        for isApproximate in [false, true] {
            #expect(ImageRenderer(content: FalseColorLegend(map: nil, isApproximate: isApproximate)).uiImage != nil)
        }
    }

    // MARK: - Settings

    @Test func falseColorIsOneSettingInTwoPlaces() {
        #expect(SettingsID.videoFalseColor.page == .video)
        #expect(SettingsID.overlaysFalseColor.page == .overlays)
        #expect(String(localized: SettingsText.title(of: .videoFalseColor)) == String(localized: SettingsText.title(of: .overlaysFalseColor)))
        #expect(SettingsSearch.place(of: .videoFalseColor) == "Video › All Video Settings")
    }
}
