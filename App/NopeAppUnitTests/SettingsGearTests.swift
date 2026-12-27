import SwiftUI
import Testing

@testable import NopeUI

/// The camera's Settings button while Q is open: a plain drawing with nothing for
/// assistive technologies to read, that must look the same as the button it stands in for.
@MainActor
struct SettingsGearTests {
    /// The pixels of the Settings button.
    ///
    /// - Parameters:
    ///   - isHidden: Whether it is drawn as while Q is open.
    ///   - isNight: Whether night mode is on.
    ///   - isEnabled: Whether the camera's controls are enabled.
    /// - Returns: The pixels.
    private func pixels(isHidden: Bool, isNight: Bool, isEnabled: Bool) throws -> Data {
        let renderer = ImageRenderer(
            content: SettingsButton(isHiddenForQuickMenu: isHidden) {}
                .disabled(!isEnabled)
                .environment(\.isNightMode, isNight)
                .environment(\.colorScheme, .dark))
        renderer.scale = 3
        return try #require(renderer.cgImage?.dataProvider?.data as Data?)
    }

    @Test(arguments: [false, true], [false, true])
    func theGearLooksLikeTheButton(isNight: Bool, isEnabled: Bool) throws {
        let button = try pixels(isHidden: false, isNight: isNight, isEnabled: isEnabled)
        #expect(try pixels(isHidden: true, isNight: isNight, isEnabled: isEnabled) == button)
        // The pixels do show the look: they change with night mode.
        #expect(try pixels(isHidden: false, isNight: !isNight, isEnabled: isEnabled) != button)
    }

    /// The symbols of the 44-point icon buttons stay inside the circle at the largest text size
    /// (issue #416): the gear was larger than its circle.
    @Test(arguments: ["gearshape", "arrow.triangle.2.circlepath.camera", "video", "camera", "plus.magnifyingglass"])
    func theSymbolStaysInItsCircleAtTheLargestTextSize(symbol: String) throws {
        func size(isCapped: Bool) throws -> CGSize {
            let image = Image(systemName: symbol).font(.title3)
            let content = isCapped ? AnyView(image.iconButtonSymbolSize()) : AnyView(image)
            return try #require(ImageRenderer(content: content.dynamicTypeSize(.accessibility5)).uiImage).size
        }
        let drawn = try size(isCapped: true)
        #expect(max(drawn.width, drawn.height) <= NopeSize.iconButton, "\(symbol): \(drawn)")
        let grown = try size(isCapped: false)
        #expect(max(grown.width, grown.height) > NopeSize.iconButton, "\(symbol) needs no cap: \(grown)")
    }

    /// Open Photos' symbol stays inside the thumbnail's spot at the largest text size:
    /// the button looks as it does at XXXL, where the symbol fits the spot, and without the cap
    /// the symbol is larger than it.
    @Test func openPhotosSymbolStaysInItsSpotAtTheLargestTextSize() throws {
        /// The pixels of the button at a text size, in a frame with room for a symbol that sticks out.
        func pixels(at size: DynamicTypeSize) throws -> Data {
            let renderer = ImageRenderer(
                content: OpenPhotosButton {}
                    .dynamicTypeSize(size)
                    .environment(\.colorScheme, .dark)
                    .frame(width: NopeSize.thumbnail * 2, height: NopeSize.thumbnail * 2))
            renderer.scale = 2
            return try #require(renderer.cgImage?.dataProvider?.data as Data?)
        }
        // The symbol grows up to XXXL and no further.
        #expect(try pixels(at: .accessibility5) == pixels(at: .xxxLarge))
        #expect(try pixels(at: .large) != pixels(at: .xxxLarge))

        let symbol = Image(systemName: "photo.on.rectangle").font(.title3.weight(.semibold))
        func size(_ content: some View) throws -> CGSize {
            try #require(ImageRenderer(content: content.dynamicTypeSize(.accessibility5)).uiImage).size
        }
        let drawn = try size(symbol.iconButtonSymbolSize())
        #expect(max(drawn.width, drawn.height) <= NopeSize.thumbnail)
        let grown = try size(symbol)
        #expect(max(grown.width, grown.height) > NopeSize.thumbnail)
    }
}
