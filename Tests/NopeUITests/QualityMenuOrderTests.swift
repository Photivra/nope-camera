import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// The order of the quality and size menus (issue #241; docs/design/release-1.1-final.md, section
/// 18): the highest quality first, System Default last and set apart, every case once, and the
/// defaults unchanged.
@MainActor
struct QualityMenuOrderTests {
    @Test func compressionListsTheLevelsHighestFirstThenSystemDefaultApart() {
        #expect(CopiesSettingsView.compressionChoices == [[.maximum, .high, .medium], [.systemDefault]])
        #expect(CopiesSettingsView.compressionChoices.last == [.systemDefault])
        let shown = CopiesSettingsView.compressionChoices.flatMap { $0 }
        #expect(shown.count == CompressionQuality.allCases.count)
        #expect(Set(shown) == Set(CompressionQuality.allCases))
    }

    @Test func bitDepthListsTenBitFirst() {
        #expect(CopiesSettingsView.bitDepthChoices == [[.ten, .eight]])
        let shown = CopiesSettingsView.bitDepthChoices.flatMap { $0 }
        #expect(shown.count == HEIFBitDepth.allCases.count)
        #expect(Set(shown) == Set(HEIFBitDepth.allCases))
        #expect(shown.map(\.rawValue) == shown.map(\.rawValue).sorted(by: >))
    }

    @Test func colorSpaceAndCopySizeKeepTheirOrderWithEveryCaseOnce() {
        #expect(CopiesSettingsView.colorSpaceChoices == [[.displayP3, .sRGB]])
        #expect(CopiesSettingsView.colorSpaceChoices.flatMap { $0 } == OutputColorSpace.allCases)
        #expect(CopiesSettingsView.sizeChoices == [[.full, .half, .quarter]])
        #expect(CopiesSettingsView.sizeChoices.flatMap { $0 } == OutputSize.allCases)
        let scales = CopiesSettingsView.sizeChoices.flatMap { $0 }.map(\.scale)
        #expect(scales == scales.sorted(by: >))
    }

    /// Only the order shown changed: the defaults are what they were, and HEIF's default, System
    /// Default, is now the menu's last item.
    @Test func theDefaultsAreUnchanged() {
        let options = DevelopedFileOptions()
        #expect(options.heifQuality == .systemDefault)
        #expect(options.jpegQuality == .maximum)
        #expect(options.heifBitDepth == .ten)
        #expect(CopiesSettingsView.compressionChoices.flatMap { $0 }.last == options.heifQuality)
    }

    static let small = PhotoDimensions(width: 4032, height: 3024)
    static let medium = PhotoDimensions(width: 6048, height: 4536)
    static let large = PhotoDimensions(width: 8064, height: 6048)
    static let frontNoRAW = Lens(id: "front-no-raw", kind: .front, bayerRAWFormat: nil, photoDimensions: [small, large, medium])

    @Test func photoSizeListsTheLargestFirstAndEverySizeOnce() {
        let shown = PhotoSizeSettingsView.displayOrder(of: Self.frontNoRAW)
        #expect(shown == [Self.large, Self.medium, Self.small])
        #expect(Set(shown) == Set(Self.frontNoRAW.photoSizeChoices))
        #expect(shown.count == Self.frontNoRAW.photoSizeChoices.count)
    }

    /// `Lens.photoSizeChoices` stays smallest first, and its first item stays the default: the
    /// page and the shortcut read the default there, never from the order shown.
    @Test func photoSizeDefaultStaysTheSmallest() {
        #expect(Self.frontNoRAW.photoSizeChoices.first == Self.small)
        #expect(Self.frontNoRAW.defaultPhotoSize == Self.small)
        #expect(PhotoSizeSettingsView.displayOrder(of: Self.frontNoRAW).last == Self.frontNoRAW.defaultPhotoSize)
        #expect(FactWords.newSettings().photoSize(for: Self.frontNoRAW) == Self.small)
    }

    @Test func aLensWithRAWHasNoSizesToOrder() {
        let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", photoDimensions: [Self.small, Self.large])
        #expect(PhotoSizeSettingsView.displayOrder(of: wide).isEmpty)
    }
}
