import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Every HEIF and JPEG copy is saved at maximum quality, whatever was saved before (the
/// maintainer's decision of 2026-12-19, "Remove the compression choices. Always max quality"): the
/// app's value in `FilesConfig`, applied to the save settings the camera uses; a lower quality
/// stored in the settings or a preset still decodes and is ignored; and the copies page offers
/// Restore Defaults only for an option it shows.
@MainActor
struct CopyQualityTests {
    /// File options with both compressions lowered and every other option changed.
    static var lowered: DevelopedFileOptions {
        var options = DevelopedFileOptions()
        options.heifQuality = .medium
        options.jpegQuality = .high
        options.heifBitDepth = .eight
        options.colorSpace = .sRGB
        options.size = .half
        return options
    }

    /// The app passes maximum quality for both copies.
    @Test func theAppsCopyQualityIsMaximum() {
        #expect(FilesConfig.copyQuality == .maximum)
        #expect(FilesConfig.copyQuality.lossyCompressionQuality == 1.0)
    }

    /// Only the two compressions change; the formats, metadata, mirroring and the other file options
    /// are the person's.
    @Test(arguments: CompressionQuality.allCases)
    func everyStoredCompressionGivesMaximum(stored: CompressionQuality) {
        var save = SaveSettings()
        save.setFormat(.heif, isSelected: true)
        save.setFormat(.jpeg, isSelected: true)
        save.mirrorsFrontCamera = true
        var options = Self.lowered
        options.heifQuality = stored
        options.jpegQuality = stored
        save.fileOptions = options
        let used = FilesConfig.withCopyQuality(save)
        #expect(used.fileOptions.heifQuality == .maximum)
        #expect(used.fileOptions.jpegQuality == .maximum)
        #expect(used.fileOptions.quality(for: .heif).lossyCompressionQuality == 1.0)
        #expect(used.fileOptions.quality(for: .jpeg).lossyCompressionQuality == 1.0)
        #expect(used.fileOptions.heifBitDepth == .eight)
        #expect(used.fileOptions.colorSpace == .sRGB)
        #expect(used.fileOptions.size == .half)
        #expect(used.formats == save.formats)
        #expect(used.mirrorsFrontCamera)
        #expect(used.metadata == save.metadata)
    }

    /// A fresh install: HEIF's built-in value is the system encoder's quality and JPEG's is
    /// maximum, and both copies are saved at maximum.
    @Test func aFreshInstallSavesBothAtMaximum() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        #expect(settings.fileOptions.heifQuality == .systemDefault)
        let used = FilesConfig.withCopyQuality(settings.save)
        #expect(used.fileOptions.heifQuality == .maximum)
        #expect(used.fileOptions.jpegQuality == .maximum)
        #expect(used.fileOptions.isDefault == false)
    }

    /// Settings stored before the choice was removed, with Medium Quality, still open as stored,
    /// and the camera gets maximum.
    @Test func aStoredMediumStillDecodesAndGivesMaximum() throws {
        var stored = SaveSettings()
        var options = DevelopedFileOptions()
        options.heifQuality = .medium
        options.jpegQuality = .medium
        stored.fileOptions = options
        let data = try JSONEncoder().encode(stored)
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("\"medium\""))
        let store = InMemorySettingsStore(values: ["NopeSettings.save": data])
        let settings = NopeSettings(store: store, configuration: .app)
        #expect(settings.fileOptions.heifQuality == .medium)
        #expect(settings.fileOptions.jpegQuality == .medium)
        let used = FilesConfig.withCopyQuality(settings.save)
        #expect(used.fileOptions.heifQuality == .maximum)
        #expect(used.fileOptions.jpegQuality == .maximum)
        #expect(!CopiesRestore.isOffered(for: settings.fileOptions))
    }

    /// A preset saved with Medium Quality still opens and applies, and the camera gets maximum.
    @Test func aPresetWithMediumStillAppliesAndGivesMaximum() async throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        var options = DevelopedFileOptions()
        options.heifQuality = .medium
        options.jpegQuality = .medium
        settings.setFileOptions(options)
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Smaller", camera: nil)
        settings.setFileOptions(DevelopedFileOptions())
        let decoded = try JSONDecoder().decode(SettingsPreset.self, from: JSONEncoder().encode(preset))
        #expect(decoded.id == preset.id)
        let result = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(result.isApplied)
        #expect(settings.fileOptions.heifQuality == .medium)
        let used = FilesConfig.withCopyQuality(settings.save)
        #expect(used.fileOptions.heifQuality == .maximum)
        #expect(used.fileOptions.jpegQuality == .maximum)
    }

    /// Restore Defaults is offered only for the bit depth, color space or size, never for a
    /// stored compression alone.
    @Test func restoreDefaultsIgnoresTheCompression() {
        #expect(!CopiesRestore.isOffered(for: DevelopedFileOptions()))
        for quality in CompressionQuality.allCases {
            var options = DevelopedFileOptions()
            options.heifQuality = quality
            options.jpegQuality = quality
            #expect(!CopiesRestore.isOffered(for: options))
        }
        var depth = DevelopedFileOptions()
        depth.heifBitDepth = .eight
        #expect(CopiesRestore.isOffered(for: depth))
        var space = DevelopedFileOptions()
        space.colorSpace = .sRGB
        #expect(CopiesRestore.isOffered(for: space))
        var size = DevelopedFileOptions()
        size.size = .quarter
        #expect(CopiesRestore.isOffered(for: size))
        #expect(CopiesRestore.isOffered(for: Self.lowered))
    }

    /// The photo details name a copy's quality; Photivra Nope Camera's copies are always
    /// "Maximum Quality".
    @Test func theDetailsNameEachQuality() {
        #expect(FilesSection.string(of: .maximum) == "Maximum Quality")
        #expect(FilesSection.string(of: .high) == "High Quality")
        #expect(FilesSection.string(of: .medium) == "Medium Quality")
        #expect(FilesSection.string(of: .systemDefault) == "System Default")
        #expect(FilesSection.title(of: FilesConfig.copyQuality) == Text(verbatim: "Maximum Quality"))
    }
}
