import Foundation
import Testing

@testable import NopeCore

/// The viewfinder tools the person keeps on the screen while the controls are hidden (issue #447):
/// what shows in each mode, what is measured for it, how the choice is stored, and that no preset holds
/// or changes it.
@MainActor
struct CleanViewToolsTests {
    /// Every overlay on that needs the live picture; false color and zebras can't both be measured.
    static var everything: OverlayOptions {
        var options = OverlayOptions()
        options.showsHistogram = true
        options.showsWaveform = true
        options.showsVectorscope = true
        options.showsFocusPeaking = true
        options.showsFalseColor = true
        return options
    }

    /// A started camera that can record too.
    func makeModel() async -> CameraModel {
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ManualVideoBackend(), saver: CameraModelTests.saver())
        await model.send(.start)
        return model
    }

    // MARK: - What shows

    @Test func eachModeKeepsItsOwnGroups() async {
        let model = await makeModel()
        let tools = CleanViewTools(photo: .scopes, video: .guides)
        #expect(model.shownTools(keeping: .none) == .all, "everything shows with the controls")
        await model.send(.setCleanView(true))
        #expect(model.shownTools(keeping: tools) == .scopes)
        #expect(model.shownTools(keeping: CleanViewTools(video: .all)).isEmpty, "Video's choice changes nothing in Photo")
        #expect(model.shownTools(keeping: .none).isEmpty)
        model.video.mode = .video
        #expect(model.video.isOn)
        #expect(model.shownTools(keeping: tools) == .guides)
        #expect(model.shownTools(keeping: CleanViewTools(photo: .all)).isEmpty, "Photo's choice changes nothing in Video")
        await model.send(.setCleanView(false))
        #expect(model.shownTools(keeping: tools) == .all)
    }

    @Test func onlyWhatShowsIsMeasured() {
        let options = Self.everything
        #expect(LiveAnalysisNeeds.needed(for: options, showing: []).isEmpty)
        #expect(LiveAnalysisNeeds.needed(for: options, showing: .scopes) == [.histogram, .waveform, .vectorscope])
        #expect(LiveAnalysisNeeds.needed(for: options, showing: .guides) == [.focusPeaking, .falseColor])
        #expect(
            LiveAnalysisNeeds.needed(for: options, showing: .all)
                == [.histogram, .waveform, .vectorscope, .focusPeaking, .falseColor])
        // A tool that is off isn't measured, whatever is kept.
        #expect(LiveAnalysisNeeds.needed(for: OverlayOptions(), showing: .all).isEmpty)
        var colors = OverlayOptions()
        colors.showsWaveform = true
        colors.waveformStyle = .rgb
        colors.showsZebras = true
        #expect(LiveAnalysisNeeds.needed(for: colors, showing: .all) == [.rgbParade, .zebras])
    }

    // MARK: - The setting

    @Test func aChoiceIsStored() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(settings.cleanViewTools == .none)
        for photo in [CleanViewTools.Groups(), .scopes, .guides, .all] {
            for video in [CleanViewTools.Groups(), .scopes, .guides, .all] {
                let tools = CleanViewTools(photo: photo, video: video)
                settings.setCleanViewTools(tools)
                #expect(settings.cleanViewTools == tools)
                #expect(NopeSettings(defaults: scratch.defaults).cleanViewTools == tools)
            }
        }
        // Bits a later version could add are dropped.
        scratch.defaults.set(0b11_0110, forKey: NopeSettings.Key.cleanViewTools)
        #expect(settings.reload())
        #expect(settings.cleanViewTools == CleanViewTools(photo: .guides, video: .scopes))
    }

    @Test func itReachesTheLockScreenCameraButNoPreset() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let first = CleanViewTools(photo: .guides, video: .all)
        settings.setCleanViewTools(first)
        let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(lockScreen.apply(try settings.makeSnapshot()))
        #expect(lockScreen.cleanViewTools == first)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Street", camera: nil)
        let values = try #require(
            PropertyListSerialization.propertyList(from: preset.settings.values, format: nil) as? [String: Any])
        #expect(values[NopeSettings.Key.cleanViewTools] == nil)
        // Applying a preset leaves a later choice as it is.
        let later = CleanViewTools(photo: .scopes)
        settings.setCleanViewTools(later)
        _ = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(settings.cleanViewTools == later)
        // Factory Defaults turns everything off, and undo brings the choice back.
        _ = await presets.apply(.factoryDefaults, camera: nil, location: nil)
        #expect(settings.cleanViewTools == .none)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.cleanViewTools == later)
    }
}
