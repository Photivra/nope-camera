import Foundation
import Testing

@testable import NopeCore

/// Which way a recording lies for each shape (``VideoTurn``).
struct VideoTurnTests {
    @Test func aHalfTurnOrNoneIsWide() {
        #expect([0, 180, 360].allSatisfy(VideoTurn.isWide))
        #expect([90, 270].allSatisfy { !VideoTurn.isWide($0) })
    }

    /// The stored names never change.
    @Test func theShapesAreStoredByName() throws {
        #expect(VideoShape.allCases.map(\.rawValue) == ["asHeld", "wide", "vertical"])
        var video = VideoSettings()
        #expect(video.shape == .asHeld && !video.isVertical)
        video.isVertical = true
        #expect(video.shape == .vertical && video.isVertical)
        video.isVertical = false
        #expect(video.shape == .wide)
        let read = VideoSettings.decoded(from: Data(#"{"shape": "later"}"#.utf8), base: video)
        #expect(read.shape == .wide, "an unknown shape is the base's")
    }

    /// As held, the recording lies as the device does, as before the setting.
    @Test(arguments: [nil, 0, 90, 180, 270] as [Double?])
    func asHeldFollowsTheDevice(held: Double?) {
        #expect(VideoTurn.angle(held: held, lastWide: 180, lastVertical: 270, shape: .asHeld) == held)
    }

    /// Wide: the way it is held when that is wide, else the side it last lay on, else the camera's own.
    @Test(arguments: [
        (0, nil, 0), (180, nil, 180), (180, 0, 180), (90, nil, 0), (270, nil, 0), (90, 180, 180), (270, 0, 0), (nil, nil, 0),
        (nil, 180, 180),
    ] as [(Double?, Double?, Double)])
    func aWideRecordingHasAWideAngle(held: Double?, lastWide: Double?, expected: Double) {
        #expect(VideoTurn.angle(held: held, lastWide: lastWide, lastVertical: 270, shape: .wide) == expected)
    }

    /// Vertical: the way it is held when that is vertical, else the way it last stood, else upright.
    @Test(arguments: [
        (90, nil, 90), (270, nil, 270), (270, 90, 270), (0, nil, 90), (180, nil, 90), (0, 270, 270), (180, 90, 90), (nil, nil, 90),
        (nil, 270, 270),
    ] as [(Double?, Double?, Double)])
    func aVerticalRecordingHasAVerticalAngle(held: Double?, lastVertical: Double?, expected: Double) {
        #expect(VideoTurn.angle(held: held, lastWide: 180, lastVertical: lastVertical, shape: .vertical) == expected)
    }

    @Test func theLastAngleOfEachShapeIsKept() {
        var angles = VideoTurn.LastAngles()
        #expect(angles.wide == nil && angles.vertical == nil)
        angles.note(180)
        #expect(angles.wide == 180 && angles.vertical == nil)
        angles.note(270)
        #expect(angles.wide == 180 && angles.vertical == 270)
        angles.note(0)
        angles.note(90)
        #expect(angles.wide == 0 && angles.vertical == 90)
    }

    /// The notice is for a device held against the chosen shape. Upright is an upright area that
    /// isn't held across, or a wide one that is.
    @Test(arguments: [(false, false, true), (false, true, false), (true, false, false), (true, true, true)])
    func thePersonIsAskedToTurnADeviceHeldTheOtherWay(area: Bool, across: Bool, isUpright: Bool) {
        #expect(VideoTurn.asksToTurn(shape: .wide, areaIsLandscape: area, isHeldAcross: across) == isUpright)
        #expect(VideoTurn.asksToTurn(shape: .vertical, areaIsLandscape: area, isHeldAcross: across) == !isUpright)
        #expect(!VideoTurn.asksToTurn(shape: .asHeld, areaIsLandscape: area, isHeldAcross: across))
    }
}
