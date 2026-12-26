import Foundation
import Testing

@testable import NopeCore

/// The copyright line: what is stored of the text a person types, and what presets do with it.
@MainActor
struct CopyrightLineTests {
    @Test(arguments: [
        ("© 2026 Ada Lovelace", "© 2026 Ada Lovelace"), ("  © Ada \n", "© Ada"), ("", ""), (" \u{0}\t", ""),
        ("© Ada\nAll rights\treserved", "© Ada All rights reserved"), ("\u{FEFF}© A\u{0}d\u{1F}\u{9F}a\u{FFFE}\u{FFFF}", "© Ada"),
        // Anything a file can hold stays as typed: spacing, marks, direction and joiners included.
        ("Ada  &  Bob; <c> \"d\" 写真 👩‍🚀", "Ada  &  Bob; <c> \"d\" 写真 👩‍🚀"), ("\u{200F}© עדה\u{200E} \u{E000}", "\u{200F}© עדה\u{200E} \u{E000}"),
        ("no rights at all", "no rights at all"),
    ])
    func onlyWhatAFileCantHoldIsTakenOut(typed: String, stored: String) {
        #expect(CopyrightLine.cleaned(typed) == stored)
        #expect(CopyrightLine.cleaned(stored) == stored)
    }

    @Test func aLongLineIsCutAtAWholeCharacter() {
        let longest = CopyrightLine.maximumByteCount
        for character in ["a", "é", "写", "👩‍🚀"] {
            let typed = String(repeating: character, count: longest + 1)
            let count = longest / character.utf8.count
            #expect(CopyrightLine.cleaned(typed) == String(repeating: character, count: count))
            #expect(CopyrightLine.limited(typed) == String(repeating: character, count: count))
        }
        let words = String(repeating: "a", count: longest - 1) + " b"
        #expect(CopyrightLine.cleaned(words) == String(repeating: "a", count: longest - 1), "no space where it was cut")
        // While typing, a space at the end stays: the next word may follow.
        #expect(CopyrightLine.limited("© Ada ") == "© Ada ")
    }

    @Test func theLineIsStoredCleanedAndDoesNotTurnItsSwitchOn() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setCopyrightNotice("")
        #expect(scratch.defaults.object(forKey: NopeSettings.Key.save) == nil, "no change, nothing stored")
        settings.setCopyrightNotice(" © Ada ")
        #expect(settings.metadata.copyrightNotice == "© Ada")
        #expect(!settings.metadata.isOn(.nameAndCopyright) && settings.metadata.removesAllOptionalDetails)
        // Turning the details off keeps the text for next time.
        settings.setMetadataItem(.nameAndCopyright, isIncluded: true)
        settings.setRemovesAllOptionalDetails(true)
        #expect(!settings.metadata.isOn(.nameAndCopyright))
        #expect(NopeSettings(defaults: scratch.defaults).metadata.copyrightNotice == "© Ada")
    }

    /// Privacy: a preset holds the switch, never the text, and applying one leaves the text alone.
    @Test func noPresetHoldsOrChangesTheLine() async throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setMetadataItem(.nameAndCopyright, isIncluded: true)
        settings.setCopyrightNotice("© Ada")
        let preset = try presets.saveCurrent(named: "Named", camera: nil)
        #expect(settings.metadata.copyrightNotice == "© Ada")
        let reader = NopeSettings(defaults: ScratchDefaults().defaults)
        #expect(reader.apply(preset.settings))
        #expect(reader.metadata.isOn(.nameAndCopyright) && reader.metadata.copyrightNotice.isEmpty)

        settings.setRemovesAllOptionalDetails(true)
        settings.setCopyrightNotice("© Ada Lovelace")
        #expect(await presets.apply(.saved(preset.id), camera: nil, location: nil).isApplied)
        #expect(settings.metadata.isOn(.nameAndCopyright))
        #expect(settings.metadata.copyrightNotice == "© Ada Lovelace")
        // Undo keeps a line changed after the preset was applied, as the apply did.
        settings.setCopyrightNotice("© A. Lovelace")
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(!settings.metadata.isOn(.nameAndCopyright))
        #expect(settings.metadata.copyrightNotice == "© A. Lovelace")
    }

    @Test func factoryDefaultsRemovesTheLineAndUndoPutsItBack() async {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        let presets = SettingsPresets(settings: settings)
        settings.setCopyrightNotice("© Ada")
        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil).isApplied)
        #expect(settings.metadata.copyrightNotice.isEmpty)
        #expect(await presets.undo(camera: nil, location: nil))
        #expect(settings.metadata.copyrightNotice == "© Ada")
        // An assistant never changes a Privacy setting.
        #expect(await presets.apply(.factoryDefaults, camera: nil, location: nil, keepsPrivacySettings: true).isApplied)
        #expect(settings.metadata.copyrightNotice == "© Ada")
    }
}
