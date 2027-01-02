import NopeCore
import Testing

@testable import NopeUI

/// The lens group on a device with one rear lens (issue #302;
/// docs/design/one-rear-lens.md).
struct LensGroupContentTests {
    static let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: nil, magnification: 1)
    static let ultraWide = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", magnification: 0.5)
    static let front = Lens(id: "front", kind: .front, bayerRAWFormat: nil)

    @Test func theOnlyRearLensShowsNothing() {
        #expect(LensGroupContent.resolve([Self.wide]) == .nothing)
    }

    @Test func twoOrMoreLensesAndNoLensesAreButtons() {
        #expect(LensGroupContent.resolve([Self.ultraWide, Self.wide]) == .buttons)
        #expect(LensGroupContent.resolve([]) == .buttons)
    }

    @Test func oneFrontLensIsAButton() {
        #expect(LensGroupContent.resolve([Self.front]) == .buttons)
    }

    @Test func theGroupComesFromTheSwitchRule() {
        let lenses = [Self.wide, Self.front]
        #expect(LensGroupContent.resolve(CameraSwitch.lensGroup(lenses: lenses, selected: Self.wide)) == .nothing)
        #expect(LensGroupContent.resolve(CameraSwitch.lensGroup(lenses: lenses, selected: Self.front)) == .nothing)
        #expect(LensGroupContent.resolve(CameraSwitch.lensGroup(lenses: lenses, selected: nil)) == .nothing)
        let three = [Self.ultraWide, Self.wide, Self.front]
        #expect(LensGroupContent.resolve(CameraSwitch.lensGroup(lenses: three, selected: Self.front)) == .buttons)
    }
}
