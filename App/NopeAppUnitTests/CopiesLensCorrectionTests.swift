import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The Lens Correction switch on the HEIF and JPEG Copies page (the maintainer's decision of
/// 2026-12-27: offered, off by default, labeled as processing): what it reads and writes, that the
/// app starts with it off, that the camera gets the choice, and where Settings lists it.
@MainActor
struct CopiesLensCorrectionTests {
    /// A fresh install has the switch off, the app's own development has lens correction off, and
    /// Restore Defaults isn't offered.
    @Test func itStartsOff() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        #expect(settings.fileOptions.lensCorrection == nil)
        #expect(FactorySettingsConfig.values.save.fileOptions.lensCorrection == nil)
        #expect(!DevelopmentConfig.options.lensCorrection)
        #expect(!CopiesLensCorrection.isOn(in: settings.fileOptions))
        #expect(!CopiesRestore.isOffered(for: settings.fileOptions))
    }

    /// On stores the person's choice; off stores no choice, so the options equal the defaults
    /// again. Every other option is kept.
    @Test func theSwitchWritesTheChoiceAndKeepsTheOtherOptions() {
        var options = DevelopedFileOptions()
        options.colorSpace = .sRGB
        options.size = .half
        let on = CopiesLensCorrection.setting(true, in: options)
        #expect(on.lensCorrection == true)
        #expect(CopiesLensCorrection.isOn(in: on))
        #expect(on.colorSpace == .sRGB && on.size == .half)
        let off = CopiesLensCorrection.setting(false, in: on)
        #expect(off.lensCorrection == nil)
        #expect(!CopiesLensCorrection.isOn(in: off))
        #expect(off == options)
        #expect(CopiesLensCorrection.setting(false, in: CopiesLensCorrection.setting(true, in: DevelopedFileOptions())) == DevelopedFileOptions())
    }

    /// A stored "off" reads as off, as no choice does.
    @Test func aStoredOffReadsAsOff() {
        var options = DevelopedFileOptions()
        options.lensCorrection = false
        #expect(!CopiesLensCorrection.isOn(in: options))
        #expect(!CopiesRestore.isOffered(for: options))
    }

    /// Restore Defaults is offered while the switch is on, and turns it off.
    @Test func restoreDefaultsIsOfferedWhileItIsOnAndTurnsItOff() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.setFileOptions(CopiesLensCorrection.setting(true, in: settings.fileOptions))
        #expect(CopiesRestore.isOffered(for: settings.fileOptions))
        settings.setFileOptions(DevelopedFileOptions())
        #expect(!CopiesLensCorrection.isOn(in: settings.fileOptions))
        #expect(!CopiesRestore.isOffered(for: settings.fileOptions))
    }

    /// The choice is stored with the settings, and the save settings the camera uses keep it
    /// beside the app's copy quality.
    @Test func theChoiceIsStoredAndReachesTheCamera() {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .app)
        settings.setFileOptions(CopiesLensCorrection.setting(true, in: settings.fileOptions))
        #expect(FilesConfig.withCopyQuality(settings.save).fileOptions.lensCorrection == true)
        let reopened = NopeSettings(store: store, configuration: .app)
        #expect(CopiesLensCorrection.isOn(in: reopened.fileOptions))
    }

    /// A preset saved with the switch on turns it on again.
    @Test func aPresetKeepsTheChoice() async throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.setFileOptions(CopiesLensCorrection.setting(true, in: settings.fileOptions))
        let presets = SettingsPresets(settings: settings)
        let preset = try presets.saveCurrent(named: "Corrected", camera: nil)
        settings.setFileOptions(DevelopedFileOptions())
        let result = await presets.apply(.saved(preset.id), camera: nil, location: nil)
        #expect(result.isApplied)
        #expect(CopiesLensCorrection.isOn(in: settings.fileOptions))
    }

    /// Settings lists the switch on HEIF and JPEG Copies, under Photos, by its name, and search
    /// finds it by the words for darker corners.
    @Test func settingsListsAndFindsIt() throws {
        #expect(SettingsID.copiesLensCorrection.rawValue == "settings.copies.lensCorrection")
        #expect(SettingsID.copiesLensCorrection.group == .photos)
        #expect(String(localized: SettingsText.title(of: .copiesLensCorrection)) == "Lens Correction")
        #expect(SettingsSearch.place(of: .copiesLensCorrection) == SettingsSearch.place(of: .colorSpace))
        #expect(SettingsSearch.searchable.contains(.copiesLensCorrection))
        let keywords = try #require(SettingsText.keywords(of: .copiesLensCorrection))
        #expect(String(localized: keywords) == "vignetting, vignette, dark corners, corner shading, lens profile")
        for word in ["vignette", "dark corners", "lens correction"] {
            #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.copiesLensCorrection), "\(word)")
        }
    }

    /// The page's sentence is the one the catalog holds.
    @Test func theExplanationIsATextOfItsOwn() {
        #expect(CopiesSettingsView.lensCorrectionText != CopiesSettingsView.developmentText)
    }
}
