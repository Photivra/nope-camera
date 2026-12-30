import Foundation
import Testing

@testable import NopeCore

/// The video choices, how they are stored, and what presets do with them.
@MainActor
struct VideoSettingsTests {
    /// Every choice other than ``VideoSettings/neutral``'s.
    nonisolated static var changed: VideoSettings {
        var video = VideoSettings()
        video.format = .appleLog2ProRes422
        video.resolution = .hd1080
        video.frameRate = 24
        video.keepsShutterAngle = true
        video.stabilization = .cinematicExtendedEnhanced
        video.reducesLowLightNoise = true
        video.smoothsFocus = true
        video.locksExposureAndWhiteBalance = true
        video.recordsSound = false
        video.soundChannels = .mono
        video.recordsUncompressedSound = true
        video.usesSystemSoundProcessing = true
        video.microphoneID = "usb"
        video.microphoneDirection = .back
        video.inputGain = 0.5
        video.monitorsSound = true
        video.monitorVolume = 0.25
        video.driveID = "drive"
        video.alsoSavesUnmodified = true
        video.finishesSavingWhileLocked = true
        video.timecode = .fromZero
        video.showsTimecode = true
        video.showsShutterAngle = true
        video.showsCleanMonitorPicture = true
        video.slowMotionPlayback = .markedAsSlowMotion
        video.isTimeLapse = true
        video.timeLapseInterval = nil
        video.timeLapsePlaybackRate = 25
        video.photoWhileRecording = .off
        video.frameGuide = .scope
        video.showsSafeArea = true
        video.viewfinderLook = .ownTable
        video.viewfinderTable = ViewfinderTableID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000393")!)
        video.showsRedFrame = false
        video.showsFlickerHint = false
        video.showsTooBrightHint = false
        video.recordsInThemeColor = true
        video.namesClips = true
        video.clipCamera = "B"
        video.clipReel = 2
        video.clipScene = "12A"
        video.clipTake = 3
        video.watchHaptics = WatchRecordingHaptics(
            isOn: false, started: .init(isOn: false, pattern: .success), saved: .init(isOn: false, pattern: .increase),
            failed: .init(isOn: false, pattern: .warning))
        return video
    }

    /// A choice added to the type without a place in the encoding fails here.
    @Test func everyChoiceIsStored() throws {
        let data = try JSONEncoder().encode(Self.changed)
        #expect(VideoSettings.decoded(from: data, base: .neutral) == Self.changed)
        #expect(try JSONDecoder().decode(VideoSettings.self, from: data) == Self.changed)
        let names = Mirror(reflecting: Self.changed).children.compactMap(\.label)
        // Nine names are stored short, for the Lock Screen camera's copy, and one is the switch's it replaced.
        let short = [
            "locksExposureAndWhiteBalance": "locksAEWB", "showsShutterAngle": "showsAngle",
            "showsCleanMonitorPicture": "cleanMonitor", "showsTooBrightHint": "tooBright",
            "reducesLowLightNoise": "lowLightNR", "usesSystemSoundProcessing": "soundProc",
            "recordsUncompressedSound": "pcmSound", "microphoneDirection": "micSide", "stabilization": "stabilizes", "showsSafeArea": "safeArea",
        ]
        let stored = names.map { short[$0] ?? $0 }
        #expect(Set(stored) == Set(VideoSettings.CodingKeys.allCases.map(\.rawValue)))
        let neutral = Mirror(reflecting: VideoSettings.neutral).children
        for (child, changed) in zip(neutral, Mirror(reflecting: Self.changed).children) {
            #expect("\(child.value)" != "\(changed.value)", "\(child.label ?? "") isn't changed by the fixture")
        }
    }

    /// Missing and unknown values come from the base; a stored `null` is a choice.
    @Test func eachValueIsReadOnItsOwn() {
        let data = Data(#"{"format": "later", "frameRate": 60, "resolution": null, "soundChannels": 4}"#.utf8)
        let read = VideoSettings.decoded(from: data, base: Self.changed)
        var expected = Self.changed
        expected.frameRate = 60
        expected.resolution = nil
        #expect(read == expected)
        #expect(VideoSettings.decoded(from: Data("[]".utf8), base: Self.changed) == Self.changed)
    }

    /// A rate an earlier version stored reads the same, a broadcast rate is stored by its name, and one
    /// that isn't understood is the base's.
    @Test func aFrameRateIsStoredAsANumberOrAName() throws {
        func read(_ stored: String) -> VideoFrameRate {
            VideoSettings.decoded(from: Data(#"{"frameRate": \#(stored)}"#.utf8), base: Self.changed).frameRate
        }
        #expect(read("30") == 30 && read(#""29.97""#) == .fps29_97 && read("0") == 1)
        #expect(Self.changed.frameRate == 24)
        for unknown in [#""30""#, #""47.95""#, "29.97", "null", "[]"] { #expect(read(unknown) == 24, "\(unknown)") }
        for rate in VideoFrameRate.broadcastRates + [24, 240] {
            var video = Self.changed
            video.frameRate = rate
            #expect(VideoSettings.decoded(from: try JSONEncoder().encode(video), base: .neutral) == video)
        }
    }

    @Test func numbersAreBroughtIntoRange() {
        var video = VideoSettings()
        video.frameRate = 0
        video.inputGain = 2
        video.monitorVolume = -1
        video.timeLapseInterval = 1000
        video.timeLapsePlaybackRate = 7
        video.clipCamera = "a/"
        video.clipReel = 1000
        video.clipTake = 0
        video.clipScene = String(repeating: "a", count: 100)
        let clamped = video.clamped
        #expect(clamped.frameRate == 1)
        #expect(clamped.inputGain == 1 && clamped.monitorVolume == 0)
        #expect(clamped.timeLapseInterval == 60 && clamped.timeLapsePlaybackRate == 30)
        #expect(clamped.clipCamera.isEmpty && clamped.clipReel == 999)
        #expect(clamped.clipTake == 1 && clamped.clipScene.count == VideoSettings.maximumSceneLength)
        #expect(Self.changed.clamped == Self.changed)
    }

    @Test func theGuidesHaveTheirShapes() {
        let ratios = VideoSettings.FrameGuide.allCases.map { $0.aspectRatio }
        #expect(ratios == [nil, 2.39, 2.35, 2, 1.85, 16.0 / 9.0, 4.0 / 3.0, 1, 0.8, 9.0 / 16.0])
        // The names are stored; the first seven were there before the others.
        let names = VideoSettings.FrameGuide.allCases.map(\.rawValue)
        #expect(names == ["off", "scope", "scope235", "twoToOne", "flat", "widescreen", "fourByThree", "square", "portrait", "vertical"])
    }

    @Test func theOfferSaysWhichModeTheCameraIsIn() {
        #expect(CameraMode.allCases.allSatisfy(CameraModeOffer.photoAndVideo.allows))
        #expect(CameraModeOffer.photoOnly.allows(.photo) && !CameraModeOffer.photoOnly.allows(.video))
        #expect(CameraModeOffer.videoOnly.allows(.video) && !CameraModeOffer.videoOnly.allows(.photo))
        #expect(CameraModeOffer.photoAndVideo.mode(for: .video) == .video)
        #expect(CameraModeOffer.photoOnly.mode(for: .video) == .photo)
        #expect(CameraModeOffer.videoOnly.mode(for: .photo) == .video)
    }

    /// Stored under the settings' keys, read back by another instance, and carried in snapshots.
    @Test func theSettingsAreStored() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        let other = NopeSettings(store: store, configuration: .test)
        #expect(settings.video == .neutral && settings.cameraMode == .photo && settings.cameraModeOffer == .photoAndVideo)
        settings.setVideo(Self.changed)
        #expect(settings.factoryVideo == .neutral)
        settings.setCameraMode(.video)
        settings.setCameraModeOffer(.videoOnly)
        #expect(other.reload())
        #expect(other.video == Self.changed && other.cameraMode == .video && other.cameraModeOffer == .videoOnly)
        for key in [NopeSettings.Key.video, NopeSettings.Key.cameraMode, NopeSettings.Key.cameraModeOffer] {
            #expect(NopeSettings.isCopied(key) && !NopeSettings.Key.presetExcludedKeys.contains(key))
        }
    }

    /// Unknown stored modes are the defaults, and a value the store lacks is the app's own.
    @Test func whatTheStoreLacksIsTheFactorys() {
        var values = TestConfiguration.values110
        values.video = Self.changed
        let store = InMemorySettingsStore()
        store.set("later", forKey: NopeSettings.Key.cameraMode)
        store.set("later", forKey: NopeSettings.Key.cameraModeOffer)
        store.set(Data(#"{"frameRate": 60}"#.utf8), forKey: NopeSettings.Key.video)
        let settings = NopeSettings(store: store, configuration: FactorySettingsValuesTests.configuration(values))
        var expected = Self.changed
        expected.frameRate = 60
        #expect(settings.video == expected)
        #expect(settings.factoryVideo == Self.changed)
        #expect(settings.cameraMode == .photo && settings.cameraModeOffer == .photoAndVideo)
    }

    /// A preset saved now holds the video choices, also untouched ones, and returns them.
    @Test func aPresetReturnsTheVideoChoices() async throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Untouched", camera: nil)
        #expect(NopeSettings.holdsVideo(preset.settings))
        settings.setVideo(Self.changed)
        settings.setCameraMode(.video)
        settings.setCameraModeOffer(.videoOnly)
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        #expect(settings.video == .neutral && settings.cameraMode == .photo && settings.cameraModeOffer == .photoAndVideo)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.video == Self.changed && settings.cameraMode == .video && settings.cameraModeOffer == .videoOnly)
    }

    /// A preset from before 1.3.0 holds no video choices, so it leaves them as they are; Factory
    /// Defaults returns them to the app's.
    @Test func anOlderPresetKeepsTheVideoChoices() async throws {
        let older = NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(
                fromPropertyList: [NopeSettings.Key.showsManualControls: true], format: .binary, options: 0))
        #expect(!NopeSettings.holdsVideo(older))
        #expect(!NopeSettings.holdsVideo(NopeSettingsSnapshot(values: Data())))
        let preset = SettingsPreset(name: "Older", settings: older, camera: .factory)
        let store = InMemorySettingsStore()
        store.set(try JSONEncoder().encode(SettingsPresets.Library(presets: [preset])), forKey: SettingsPresets.storageKey)
        let settings = NopeSettings(store: store, configuration: .test)
        let presets = SettingsPresets(settings: settings)
        settings.setVideo(Self.changed)
        settings.setCameraMode(.video)
        settings.setCameraModeOffer(.videoOnly)
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        #expect(settings.showsManualControls)
        #expect(settings.video == Self.changed && settings.cameraMode == .video && settings.cameraModeOffer == .videoOnly)
        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil).isApplied)
        #expect(settings.video == .neutral && settings.cameraMode == .photo && settings.cameraModeOffer == .photoAndVideo)
    }
}
