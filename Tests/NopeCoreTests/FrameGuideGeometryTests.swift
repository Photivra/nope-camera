import Foundation
import Testing

@testable import NopeCore

/// Where a video's picture and its frame guide are on the camera's picture area, and which way the
/// recording lies (issue #22; docs/design/release-1.3.md, section 4a).
struct FrameGuideGeometryTests {
    /// A 16:9 recording.
    static let wide = PhotoDimensions(width: 3840, height: 2160)

    /// A 4:3 recording, open gate.
    static let openGate = PhotoDimensions(width: 4032, height: 3024)

    /// Compares two rectangles, allowing for rounding.
    static func isClose(_ first: GuideRectangle, _ second: GuideRectangle) -> Bool {
        zip([first.x, first.y, first.width, first.height], [second.x, second.y, second.width, second.height])
            .allSatisfy { abs($0 - $1) < 1e-9 }
    }

    // MARK: The video's picture

    @Test func aWideVideoHasBarsAtItsSidesUprightAndAboveAndBelowLyingDown() {
        let upright = FrameGuideGeometry.picture(of: Self.wide, areaAspectRatio: 3.0 / 4)
        #expect(Self.isClose(upright, GuideRectangle(x: 0.125, y: 0, width: 0.75, height: 1)))
        let lyingDown = FrameGuideGeometry.picture(of: Self.wide, areaAspectRatio: 4.0 / 3)
        #expect(Self.isClose(lyingDown, GuideRectangle(x: 0, y: 0.125, width: 1, height: 0.75)))
        // The size may name either side first.
        let turned = PhotoDimensions(width: 2160, height: 3840)
        #expect(FrameGuideGeometry.picture(of: turned, areaAspectRatio: 3.0 / 4) == upright)
    }

    @Test(arguments: [3.0 / 4, 4.0 / 3])
    func openGateFillsTheArea(area: Double) {
        #expect(Self.isClose(FrameGuideGeometry.picture(of: Self.openGate, areaAspectRatio: area), .whole))
    }

    @Test(arguments: [0.0, -1, .nan, .infinity])
    func anAreaWithoutAShapeIsFilled(area: Double) {
        #expect(FrameGuideGeometry.picture(of: Self.wide, areaAspectRatio: area) == .whole)
    }

    @Test func aSizeWithoutAShapeFillsTheArea() {
        #expect(FrameGuideGeometry.picture(of: PhotoDimensions(width: 1920, height: 0), areaAspectRatio: 0.75) == .whole)
        #expect(GuideRectangle.centered(aspectRatio: .leastNonzeroMagnitude, inAreaOf: 2) == .whole)
    }

    // MARK: The guide

    @Test(arguments: VideoSettings.FrameGuide.allCases, [false, true])
    func theGuideIsTheLargestOfItsShapeInTheMiddle(guide: VideoSettings.FrameGuide, isTurned: Bool) throws {
        for (dimensions, area) in [(Self.wide, 0.75), (Self.wide, 4.0 / 3), (Self.openGate, 0.75), (Self.openGate, 4.0 / 3)] {
            let place = FrameGuideGeometry.guide(guide, on: dimensions, areaAspectRatio: area, isTurned: isTurned)
            guard let ratio = guide.aspectRatio else {
                #expect(place == nil)
                continue
            }
            let rectangle = try #require(place)
            // Its shape, measured in pixels of the picture as it is shown.
            let (width, height) = area > 1 ? (dimensions.width, dimensions.height) : (dimensions.height, dimensions.width)
            let shown = rectangle.width * Double(width) / (rectangle.height * Double(height))
            #expect(abs(shown - (isTurned ? 1 / ratio : ratio)) < 1e-9)
            // As large as it can be, and in the middle.
            #expect(abs(max(rectangle.width, rectangle.height) - 1) < 1e-9)
            #expect(abs(2 * rectangle.x + rectangle.width - 1) < 1e-9)
            #expect(abs(2 * rectangle.y + rectangle.height - 1) < 1e-9)
        }
    }

    @Test func aGuideOfThePicturesOwnShapeIsThePicture() throws {
        let upright = try #require(FrameGuideGeometry.guide(.vertical, on: Self.wide, areaAspectRatio: 0.75, isTurned: false))
        #expect(Self.isClose(upright, .whole))
        let sideways = try #require(FrameGuideGeometry.guide(.widescreen, on: Self.wide, areaAspectRatio: 0.75, isTurned: true))
        #expect(Self.isClose(sideways, .whole))
    }

    // MARK: Which way the recording lies

    @Test(arguments: [(false, false, false), (false, true, true), (true, false, true), (true, true, false)])
    func theRecordingLiesAsTheDeviceIsHeld(area: Bool, across: Bool, isLandscape: Bool) {
        var orientation = RecordedOrientation()
        #expect(!orientation.isLandscape)
        orientation.update(areaIsLandscape: area, isHeldAcross: across, isRecording: false)
        #expect(orientation.isLandscape == isLandscape)
        // An area that stands still while the device turns shows the recording turned.
        #expect(orientation.isTurned(areaIsLandscape: area) == across)
    }

    @Test func aRecordingKeepsTheWayItStarted() {
        var orientation = RecordedOrientation()
        orientation.update(areaIsLandscape: false, isHeldAcross: true, isRecording: false)
        // An iPhone turned upright while recording: the file still lies down.
        orientation.update(areaIsLandscape: false, isHeldAcross: false, isRecording: true)
        #expect(orientation.isLandscape)
        #expect(orientation.isTurned(areaIsLandscape: false))
        orientation.update(areaIsLandscape: false, isHeldAcross: false, isRecording: false)
        #expect(!orientation.isLandscape)
    }

    /// A chosen shape holds however the device is held, so an area that stands the other way shows
    /// the recording turned.
    @Test(arguments: [(false, false), (false, true), (true, false), (true, true)])
    func aChosenShapeHoldsHoweverTheDeviceIsHeld(area: Bool, across: Bool) {
        var orientation = RecordedOrientation()
        orientation.update(areaIsLandscape: area, isHeldAcross: across, isRecording: false, shape: .wide)
        #expect(orientation.isLandscape)
        #expect(orientation.isTurned(areaIsLandscape: area) == !area)
        orientation.update(areaIsLandscape: area, isHeldAcross: across, isRecording: false, shape: .vertical)
        #expect(!orientation.isLandscape)
        #expect(orientation.isTurned(areaIsLandscape: area) == area)
        orientation.update(areaIsLandscape: area, isHeldAcross: across, isRecording: false, shape: .asHeld)
        #expect(orientation.isLandscape == (area != across))
    }
}
