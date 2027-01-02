import Foundation
import Testing

@_spi(NopeInternals) @testable import NopeCore

/// Moving the histogram, the false-color legend and the live camera readout (issue #259;
/// docs/design/release-1.2.md, section 13): where an overlay may stay, the steps of the Move
/// actions, the stored places, and how presets and Factory Defaults treat them.
struct OverlayPlacementTests {
    /// A 400 by 300 point picture.
    static let picture = OverlayFrame(x: 0, y: 0, width: 400, height: 300)

    /// The picture less a 12-point margin.
    static let area = picture.grown(by: -12)

    // MARK: - Layouts, places and regions

    @Test func theLayoutFollowsTheColumnAndTheTurn() {
        #expect(OverlayLayout.current(isColumn: true, isSideways: false) == .column)
        #expect(OverlayLayout.current(isColumn: true, isSideways: true) == .column)
        #expect(OverlayLayout.current(isColumn: false, isSideways: false) == .stackedUpright)
        #expect(OverlayLayout.current(isColumn: false, isSideways: true) == .stackedSideways)
    }

    @Test func aPlaceIsTwoFractionsFromZeroToOne() {
        #expect(OverlayPlace(x: 0, y: 1) != nil)
        #expect(OverlayPlace(x: -0.01, y: 0.5) == nil)
        #expect(OverlayPlace(x: 0.5, y: 1.01) == nil)
        #expect(OverlayPlace(x: .nan, y: 0.5) == nil)
        #expect(OverlayPlace(x: 0.5, y: .infinity) == nil)
    }

    @Test(arguments: [
        (0.1, 0.1, OverlayRegion.topLeading), (0.5, 0.1, .top), (0.9, 0.1, .topTrailing),
        (0.1, 0.5, .leading), (0.5, 0.5, .center), (0.9, 0.5, .trailing),
        (0.1, 0.9, .bottomLeading), (0.5, 0.9, .bottom), (0.9, 0.9, .bottomTrailing),
    ])
    func eachNinthHasItsName(x: Double, y: Double, region: OverlayRegion) throws {
        #expect(try #require(OverlayPlace(x: x, y: y)).region == region)
    }

    @Test func thePlacesRoundTripThroughTheirStoredForm() throws {
        var places = OverlayPlaces()
        #expect(places.isEmpty)
        #expect(places.storedValue == "")
        places[.histogram, .column] = OverlayPlace(x: 0.25, y: 0.75)
        places[.falseColorLegend, .stackedSideways] = OverlayPlace(x: 1, y: 0)
        places[.liveReadout, .stackedUpright] = OverlayPlace(x: 0.1234, y: 0.5)
        places[.waveform, .stackedUpright] = OverlayPlace(x: 0.5, y: 0.25)
        #expect(!places.isEmpty)
        #expect(
            places.storedValue
                == "histogram@column=0.250,0.750;legend@sideways=1.000,0.000;readout@upright=0.123,0.500;wave@upright=0.500,0.250")
        let read = OverlayPlaces(storedValue: places.storedValue)
        #expect(read[.waveform, .stackedUpright] == OverlayPlace(x: 0.5, y: 0.25))
        #expect(read[.histogram, .column] == OverlayPlace(x: 0.25, y: 0.75))
        #expect(read[.falseColorLegend, .stackedSideways] == OverlayPlace(x: 1, y: 0))
        #expect(read[.liveReadout, .stackedUpright] == OverlayPlace(x: 0.123, y: 0.5))
        #expect(read[.histogram, .stackedUpright] == nil)
        places[.histogram, .column] = nil
        #expect(places[.histogram, .column] == nil)
    }

    /// The Lock Screen camera's copy of the settings leaves out the waveform's and the
    /// vectorscope's places, which don't fit under its size limit.
    @Test func placesCanLeaveOutSomeOverlays() {
        var places = OverlayPlaces()
        places[.histogram, .column] = OverlayPlace(x: 0.25, y: 0.75)
        places[.waveform, .column] = OverlayPlace(x: 0.5, y: 0.25)
        places[.vectorscope, .stackedUpright] = OverlayPlace(x: 0.5, y: 0.5)
        #expect(MovableOverlay.leftOutOfTheLockScreenCopy == [.waveform, .vectorscope])
        let kept = places.leavingOut(MovableOverlay.leftOutOfTheLockScreenCopy)
        #expect(kept.storedValue == "histogram@column=0.250,0.750")
        #expect(kept[.waveform, .column] == nil && kept[.vectorscope, .stackedUpright] == nil)
        #expect(places.leavingOut([]) == places)
        #expect(OverlayPlaces().leavingOut([.histogram]).isEmpty)
    }

    @Test func anEntryThatCantBeReadIsLeftOut() {
        let stored = [
            "histogram@column=0.2,0.3",  // read
            "histogram@column",  // no place
            "histogram=0.2,0.3",  // no layout
            "histogram@column@x=0.2,0.3",  // too many names
            "zebras@column=0.2,0.3",  // unknown overlay
            "histogram@tilted=0.2,0.3",  // unknown layout
            "legend@column=0.2",  // one fraction
            "legend@column=a,0.3",  // not a number
            "legend@column=0.2,b",  // not a number
            "legend@column=1.5,0.3",  // out of range
            "readout@upright=0.2=0.3",  // two equals signs
        ].joined(separator: ";")
        let places = OverlayPlaces(storedValue: stored)
        #expect(places.storedValue == "histogram@column=0.200,0.300")
    }

    // MARK: - Frames

    @Test func aFrameKnowsItsEdgesAndOverlaps() {
        let frame = OverlayFrame(centerX: 50, centerY: 40, width: 20, height: 10)
        #expect(frame == OverlayFrame(x: 40, y: 35, width: 20, height: 10))
        #expect(frame.maxX == 60 && frame.maxY == 45 && frame.midX == 50 && frame.midY == 40)
        #expect(!frame.isEmpty)
        #expect(OverlayFrame(x: 0, y: 0, width: 0, height: 5).isEmpty)
        #expect(OverlayFrame(x: 0, y: 0, width: 5, height: 0).isEmpty)
        // Touching edges don't overlap; an empty frame overlaps nothing.
        #expect(!frame.overlaps(OverlayFrame(x: 60, y: 35, width: 5, height: 5)))
        #expect(!frame.overlaps(OverlayFrame(x: 40, y: 45, width: 5, height: 5)))
        #expect(!frame.overlaps(OverlayFrame(x: 0, y: 0, width: 5, height: 5)))
        #expect(!frame.overlaps(OverlayFrame(x: 45, y: 36, width: 0, height: 5)))
        #expect(!OverlayFrame(x: 45, y: 36, width: 0, height: 5).overlaps(frame))
        #expect(frame.overlaps(OverlayFrame(x: 59, y: 44, width: 5, height: 5)))
        #expect(frame.overlaps(OverlayFrame(x: 30, y: 30, width: 11, height: 6)))
        #expect(frame.grown(by: 2) == OverlayFrame(x: 38, y: 33, width: 24, height: 14))
    }

    @Test func aFrameIsKeptInsideTheArea() {
        let area = Self.area
        let size = (width: 100.0, height: 50.0)
        let corners = [(-50.0, -50.0, 12.0, 12.0), (500, 500, 288, 238), (150, 100, 150, 100)]
        for (x, y, expectedX, expectedY) in corners {
            let clamped = OverlayPlacement.clamped(OverlayFrame(x: x, y: y, width: size.width, height: size.height), in: area)
            #expect(clamped == OverlayFrame(x: expectedX, y: expectedY, width: 100, height: 50))
        }
        // Wider than the area: centered across it.
        let wide = OverlayPlacement.clamped(OverlayFrame(x: 0, y: 20, width: 400, height: 20), in: area)
        #expect(wide.midX == area.midX)
        #expect(wide.y == 20)
    }

    // MARK: - Where it may stay

    @Test func aFreePlaceIsKept() {
        let wanted = OverlayFrame(x: 100, y: 100, width: 60, height: 40)
        #expect(OverlayPlacement.resolved(wanted, in: Self.area, avoiding: [], gap: 8) == wanted)
        // An empty blocked frame is ignored.
        let empty = OverlayFrame(x: 110, y: 110, width: 0, height: 0)
        #expect(OverlayPlacement.resolved(wanted, in: Self.area, avoiding: [empty], gap: 8) == wanted)
    }

    @Test func anOverlayLargerThanTheAreaIsLeftOut() {
        let tall = OverlayFrame(x: 0, y: 0, width: 50, height: 290)
        #expect(OverlayPlacement.resolved(tall, in: Self.area, avoiding: [], gap: 8) == nil)
        let wide = OverlayFrame(x: 0, y: 0, width: 390, height: 20)
        #expect(OverlayPlacement.resolved(wide, in: Self.area, avoiding: [], gap: 8) == nil)
    }

    @Test func droppedPastTheEdgeItStaysInside() {
        let wanted = OverlayFrame(x: 380, y: -30, width: 60, height: 40)
        #expect(
            OverlayPlacement.resolved(wanted, in: Self.area, avoiding: [], gap: 8)
                == OverlayFrame(x: 328, y: 12, width: 60, height: 40))
    }

    @Test func droppedOnAControlItGoesToTheNearestFreePlace() throws {
        // A control across the middle; dropped a little above its center, it goes up.
        let control = OverlayFrame(x: 100, y: 120, width: 200, height: 60)
        let wanted = OverlayFrame(centerX: 200, centerY: 140, width: 60, height: 40)
        let resolved = try #require(OverlayPlacement.resolved(wanted, in: Self.area, avoiding: [control], gap: 8))
        #expect(resolved == OverlayFrame(x: 170, y: 72, width: 60, height: 40))
        // Dropped near its trailing end, it goes past that end.
        let nearEnd = OverlayFrame(centerX: 290, centerY: 150, width: 60, height: 40)
        let beside = try #require(OverlayPlacement.resolved(nearEnd, in: Self.area, avoiding: [control], gap: 8))
        #expect(beside == OverlayFrame(x: 308, y: 130, width: 60, height: 40))
        #expect(!control.grown(by: 8).overlaps(beside))
    }

    @Test func itKeepsClearOfEveryBlockedFrame() throws {
        // Two overlays and a row: the nearest free place clears all of them.
        let blocked = [
            OverlayFrame(x: 12, y: 12, width: 376, height: 40),  // the status row
            OverlayFrame(x: 150, y: 60, width: 120, height: 80),  // another overlay
            OverlayFrame(x: 12, y: 240, width: 376, height: 48),  // the bottom stack
        ]
        let wanted = OverlayFrame(centerX: 210, centerY: 100, width: 100, height: 60)
        let resolved = try #require(OverlayPlacement.resolved(wanted, in: Self.area, avoiding: blocked, gap: 8))
        #expect(Self.area.grown(by: 0.001).contains(resolved))
        for frame in blocked { #expect(!frame.grown(by: 8).overlaps(resolved)) }
    }

    @Test func withNoFreePlaceItIsLeftOut() {
        let everything = OverlayFrame(x: 0, y: 0, width: 400, height: 300)
        let wanted = OverlayFrame(x: 100, y: 100, width: 60, height: 40)
        #expect(OverlayPlacement.resolved(wanted, in: Self.area, avoiding: [everything], gap: 8) == nil)
    }

    // MARK: - Moving without dragging

    @Test(arguments: [
        (OverlayStep.up, 150.0, 70.0), (.down, 150, 130), (.leading, 110, 100), (.trailing, 190, 100),
    ])
    func aStepIsATenthOfThePicture(step: OverlayStep, x: Double, y: Double) {
        let frame = OverlayFrame(x: 150, y: 100, width: 60, height: 40)
        let moved = OverlayPlacement.stepped(frame, step, picture: Self.picture, area: Self.area, avoiding: [], gap: 8)
        #expect(moved == OverlayFrame(x: x, y: y, width: 60, height: 40))
    }

    @Test func aStepStopsAtTheEdge() {
        let nearTop = OverlayFrame(x: 150, y: 20, width: 60, height: 40)
        #expect(
            OverlayPlacement.stepped(nearTop, .up, picture: Self.picture, area: Self.area, avoiding: [], gap: 8)
                == OverlayFrame(x: 150, y: 12, width: 60, height: 40))
        let atTop = OverlayFrame(x: 150, y: 12, width: 60, height: 40)
        #expect(OverlayPlacement.stepped(atTop, .up, picture: Self.picture, area: Self.area, avoiding: [], gap: 8) == nil)
    }

    @Test func aStepPassesWhatIsInTheWay() {
        let frame = OverlayFrame(x: 150, y: 100, width: 60, height: 40)
        let control = OverlayFrame(x: 100, y: 140, width: 200, height: 40)
        // One and two tenths down lie on the control; three tenths clear it.
        #expect(
            OverlayPlacement.stepped(frame, .down, picture: Self.picture, area: Self.area, avoiding: [control], gap: 8)
                == OverlayFrame(x: 150, y: 190, width: 60, height: 40))
        // An empty blocked frame is ignored.
        let empty = OverlayFrame(x: 150, y: 130, width: 0, height: 0)
        #expect(
            OverlayPlacement.stepped(frame, .down, picture: Self.picture, area: Self.area, avoiding: [empty], gap: 8)
                == OverlayFrame(x: 150, y: 130, width: 60, height: 40))
    }

    @Test func aStepWithNothingFreeToTheEdgeDoesNothing() {
        let frame = OverlayFrame(x: 150, y: 100, width: 60, height: 40)
        let below = OverlayFrame(x: 0, y: 145, width: 400, height: 155)
        #expect(OverlayPlacement.stepped(frame, .down, picture: Self.picture, area: Self.area, avoiding: [below], gap: 8) == nil)
    }

    @Test func aStepThatReachesTheEdgeOnlyAtTheLastTenthAndIsBlockedDoesNothing() {
        // The whole picture is the area, so only the tenth tenth reaches the bottom edge, and
        // every tenth down lies on what is in the way.
        let picture = OverlayFrame(x: 0, y: 0, width: 100, height: 100)
        let frame = OverlayFrame(x: 0, y: 0, width: 10, height: 5)
        let below = OverlayFrame(x: 0, y: 5, width: 100, height: 95)
        #expect(OverlayPlacement.stepped(frame, .down, picture: picture, area: picture, avoiding: [below], gap: 0) == nil)
    }

    // MARK: - Stored relative to the picture

    @Test func aPlaceIsTheCenterAsFractionsOfThePicture() throws {
        let picture = OverlayFrame(x: 10, y: 20, width: 400, height: 300)
        let frame = OverlayFrame(centerX: 110, centerY: 95, width: 60, height: 40)
        let place = try #require(OverlayPlacement.place(of: frame, in: picture))
        #expect(place == OverlayPlace(x: 0.25, y: 0.25))
        #expect(OverlayPlacement.frame(width: 60, height: 40, at: place, in: picture) == frame)
        // On another window size it keeps the same relative place.
        let wider = OverlayFrame(x: 0, y: 0, width: 800, height: 600)
        #expect(OverlayPlacement.frame(width: 60, height: 40, at: place, in: wider) == OverlayFrame(centerX: 200, centerY: 150, width: 60, height: 40))
        // A center outside the picture is kept at its edge; no picture, no place.
        let outside = try #require(OverlayPlacement.place(of: OverlayFrame(centerX: -5, centerY: 900, width: 2, height: 2), in: picture))
        #expect(outside == OverlayPlace(x: 0, y: 1))
        #expect(OverlayPlacement.place(of: frame, in: OverlayFrame(x: 0, y: 0, width: 0, height: 10)) == nil)
    }

    // MARK: - Settings, presets and Factory Defaults

    @Test @MainActor func aPlaceIsSavedAndReadBack() throws {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.overlays.places.isEmpty)
        let place = try #require(OverlayPlace(x: 0.2, y: 0.8))
        settings.setOverlayPlace(place, for: .histogram, in: .column)
        #expect(NopeSettings(defaults: scratch.defaults).overlays.places[.histogram, .column] == place)
        settings.setOverlayPlace(nil, for: .histogram, in: .column)
        #expect(NopeSettings(defaults: scratch.defaults).overlays.places.isEmpty)
    }

    @Test @MainActor func aUITestCanSetThePlacesWithALaunchArgument() {
        let scratch = ScratchDefaults()
        scratch.defaults.set("legend@upright=0.5,0.5", forKey: OverlayOptions.placesKey)
        #expect(NopeSettings(defaults: scratch.defaults).overlays.places[.falseColorLegend, .stackedUpright] == OverlayPlace(x: 0.5, y: 0.5))
    }

    @Test @MainActor func aPresetStoresAndRestoresThePlaces() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let place = try #require(OverlayPlace(x: 0.3, y: 0.3))
        settings.setOverlayPlace(place, for: .liveReadout, in: .stackedUpright)
        let moved = try presets.saveCurrent(named: "Moved", camera: nil)
        settings.setOverlayPlace(nil, for: .liveReadout, in: .stackedUpright)
        // A 1.2.0 preset saved with nothing moved holds the places too.
        let unmoved = try presets.saveCurrent(named: "Unmoved", camera: nil)
        #expect(NopeSettings.holdsOverlayPlaces(unmoved.settings))

        await presets.apply(.saved(moved.id), camera: nil, location: nil)
        #expect(settings.overlays.places[.liveReadout, .stackedUpright] == place)
        await presets.apply(.saved(unmoved.id), camera: nil, location: nil)
        #expect(settings.overlays.places.isEmpty, "the preset returns the readout to the app's place")
        // Undo returns the places it held.
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.overlays.places[.liveReadout, .stackedUpright] == place)
    }

    @Test @MainActor func aPresetFromBefore120LeavesThePlacesAsTheyAre() async throws {
        // A library as 1.1.0 stored it: a preset with no places key.
        let values: [String: Any] = [NopeSettings.Key.isNightModeOn: true]
        let older = NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0))
        #expect(!NopeSettings.holdsOverlayPlaces(older))
        #expect(!NopeSettings.holdsOverlayPlaces(NopeSettingsSnapshot(values: Data("nope".utf8))))
        let saved = SettingsPreset(name: "Old", settings: older, camera: .factory)
        let scratch = ScratchDefaults()
        scratch.defaults.set(
            try JSONEncoder().encode(SettingsPresets.Library(presets: [saved])), forKey: SettingsPresets.storageKey)
        let settings = NopeSettings(defaults: scratch.defaults)
        let presets = SettingsPresets(settings: settings)

        let place = try #require(OverlayPlace(x: 0.9, y: 0.1))
        settings.setOverlayPlace(place, for: .falseColorLegend, in: .column)
        #expect(await presets.apply(.saved(saved.id), camera: nil, location: nil).isApplied)
        #expect(settings.isNightModeOn, "its other settings apply")
        #expect(settings.overlays.places[.falseColorLegend, .column] == place)
    }

    @Test @MainActor func factoryDefaultsReturnEveryOverlayToItsPlace() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        let place = try #require(OverlayPlace(x: 0.9, y: 0.1))
        settings.setOverlayPlace(place, for: .histogram, in: .stackedSideways)
        await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.overlays.places.isEmpty)
    }
}

extension OverlayFrame {
    /// Whether another frame lies wholly inside this one, for the tests.
    ///
    /// - Parameter other: The other frame.
    /// - Returns: `true` when it does.
    func contains(_ other: OverlayFrame) -> Bool {
        other.x >= x && other.y >= y && other.maxX <= maxX && other.maxY <= maxY
    }
}
