import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// VoiceOver's reason on a lens without RAW, and that no lens button or setting says "No RAW" any more
/// (the maintainer's decision of 2026-12-31).
@MainActor
struct LensNoRAWHintTests {
    static let withoutRAW = Lens(id: "wide", kind: .wide, bayerRAWFormat: nil, magnification: 1)
    static let withRAW = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", magnification: 1)

    @Test func voiceOverSaysWhyALensHasNoRAWInPhotoOnly() {
        #expect(LensNoRAWHint.applies(to: Self.withoutRAW, inVideo: false))
        #expect(!LensNoRAWHint.applies(to: Self.withoutRAW, inVideo: true))
        #expect(!LensNoRAWHint.applies(to: Self.withRAW, inVideo: false))
        #expect(!LensNoRAWHint.applies(to: Self.withRAW, inVideo: true))
        #expect(!EnvironmentValues().lensesAreInVideo)
    }

    /// With and without RAW the button is the same picture, selected and not.
    @Test(arguments: [false, true])
    func aLensWithoutRAWLooksAsTheOthersDo(isSelected: Bool) throws {
        let picture = { (lens: Lens) throws -> Data in
            let button = LensButton(lens: lens, isSelected: isSelected) {}.environment(\.colorScheme, .dark)
            return try #require(ImageRenderer(content: button).uiImage?.pngData())
        }
        #expect(try picture(Self.withoutRAW) == picture(Self.withRAW))
    }

    @Test(arguments: ["no raw", "lens labels", "Show No RAW"])
    func settingsSearchFindsNoSwitchForIt(_ word: String) {
        #expect(!SettingsID.allCases.contains { $0.rawValue == "settings.showNoRAWOnLensButtons" })
        let found = SettingsSearch.settings(matching: word, availability: .init(offersProcessedMarker: true))
        #expect(!found.contains { String(localized: SettingsText.title(of: $0)).contains("No RAW") }, "\(found)")
    }
}
