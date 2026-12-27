import NopeCore
import Testing

@testable import NopeUI

/// The one-rear-lens label (issue #302; docs/design/release-1.2.md, section 3.1).
struct LensGroupContentTests {
    static let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: nil, magnification: 1)
    static let ultraWide = Lens(id: "ultra", kind: .ultraWide, bayerRAWFormat: "bgg4", magnification: 0.5)
    static let front = Lens(id: "front", kind: .front, bayerRAWFormat: nil)

    @Test func theOnlyRearLensInUseIsALabel() {
        #expect(LensGroupContent.resolve([Self.wide], selectedID: "wide") == .label(Self.wide))
    }

    @Test func theOnlyRearLensIsAButtonWhileTheFrontCameraIsInUse() {
        #expect(LensGroupContent.resolve([Self.wide], selectedID: "front") == .buttons)
        #expect(LensGroupContent.resolve([Self.wide], selectedID: nil) == .buttons)
    }

    @Test func twoOrMoreLensesAndNoLensesAreButtons() {
        #expect(LensGroupContent.resolve([Self.ultraWide, Self.wide], selectedID: "wide") == .buttons)
        #expect(LensGroupContent.resolve([], selectedID: "wide") == .buttons)
    }

    @Test func theGroupComesFromTheSwitchRule() {
        let lenses = [Self.wide, Self.front]
        #expect(
            LensGroupContent.resolve(CameraSwitch.lensGroup(lenses: lenses, selected: Self.wide), selectedID: "wide")
                == .label(Self.wide))
        #expect(
            LensGroupContent.resolve(CameraSwitch.lensGroup(lenses: lenses, selected: Self.front), selectedID: "front")
                == .buttons)
    }
}
