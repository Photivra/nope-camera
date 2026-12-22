import Foundation
import Testing

@testable import NopeCore

/// An app's look for its copies (decision 208, issue #358): it keeps what it is given, and says
/// whether it changes a copy's pixels.
struct CopyLookTests {
    typealias Point = ToneCurve.Point

    /// A 2 × 2 × 2 table whose outputs equal its inputs.
    static func identityTable() throws -> ColorLookupTable {
        var entries: [ColorLookupTable.Color] = []
        for blue in 0...1 { for green in 0...1 { for red in 0...1 {
            entries.append(.init(red: Float(red), green: Float(green), blue: Float(blue)))
        } } }
        return try ColorLookupTable(size: 2, entries: entries)
    }

    @Test func noneHasNothing() {
        let none = CopyLook.none
        #expect(none.toneCurve == nil && none.colorTable == nil)
        #expect(none.profileName == nil && none.dngLookTableSize == nil)
        #expect(!none.changesCopies)
    }

    @Test func aLookKeepsWhatItIsGiven() throws {
        let curve = try ToneCurve(points: [Point(input: 0, output: 0), Point(input: 0.5, output: 0.6), Point(input: 1, output: 1)])
        let table = try Self.identityTable()
        let name = try ProfileName("Warm")
        let size = try DNGLookTableSize(hue: 36, saturation: 8, value: 16)
        let look = CopyLook(toneCurve: curve, colorTable: table, colorTableSpace: .displayP3, profileName: name, dngLookTableSize: size)
        #expect(look.toneCurve == curve && look.colorTable == table)
        #expect(look.profileName == name && look.dngLookTableSize == size)
        #expect(look.changesCopies)
    }

    @Test func onlyACurveThatBendsOrATableChangesTheCopies() throws {
        let identity = try ToneCurve(points: [ToneCurve.blackPoint, ToneCurve.whitePoint])
        let bent = try ToneCurve(points: [Point(input: 0, output: 0), Point(input: 0.5, output: 0.6), Point(input: 1, output: 1)])
        #expect(!CopyLook(toneCurve: identity, colorTable: nil, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil).changesCopies)
        #expect(CopyLook(toneCurve: bent, colorTable: nil, colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil).changesCopies)
        #expect(CopyLook(toneCurve: nil, colorTable: try Self.identityTable(), colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil).changesCopies)
        // The profile's name and size alone change no pixel: nothing writes them yet.
        let profileOnly = CopyLook(
            toneCurve: nil, colorTable: nil, colorTableSpace: .displayP3, profileName: try ProfileName("Name"),
            dngLookTableSize: try DNGLookTableSize(hue: 1, saturation: 2, value: 1))
        #expect(!profileOnly.changesCopies)
    }

    @Test func theDevelopmentOptionsCarryTheLook() throws {
        var options = DevelopmentOptions.neutral
        #expect(options.look == .none && options.isNeutral)
        options.look = CopyLook(toneCurve: nil, colorTable: try Self.identityTable(), colorTableSpace: .displayP3, profileName: nil, dngLookTableSize: nil)
        #expect(!options.isNeutral)
        #expect(options.look.colorTable != nil)
    }
}
