import SwiftUI
import Testing
import UIKit
@testable import NopeUI

/// An iPhone's camera isn't drawn while its window lies on its side for a sheet
/// (``HidesCameraInSidewaysWindow``).
@MainActor
struct SidewaysWindowTests {
    /// Whether a red square with the modifier is drawn, over green.
    ///
    /// The green is needed: for a view that draws nothing at all `ImageRenderer` can return what an
    /// earlier drawing left (iOS 27.2 Simulator, among the other tests).
    ///
    /// - Parameters:
    ///   - hides: Whether the app keeps its camera in portrait.
    ///   - height: The window's height class.
    /// - Returns: Whether its middle is red.
    private func isDrawn(hides: Bool, height: UserInterfaceSizeClass?) throws -> Bool {
        let square = Color.red
            .frame(width: 4, height: 4)
            .modifier(HidesCameraInSidewaysWindow())
            .environment(\.hidesCameraInSidewaysWindow, hides)
            .environment(\.verticalSizeClass, height)
            .background(Color(.sRGB, red: 0, green: 1, blue: 0))
        let image = try #require(ImageRenderer(content: square).cgImage)
        // One pixel: red, green, blue and alpha.
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try #require(
            CGContext(
                data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        #expect(pixel[3] == 255)
        return pixel[0] > pixel[1]
    }

    /// Only the sideways window of an app that keeps its camera in portrait leaves it out.
    @Test func onlyASidewaysIPhoneWindowHidesTheCamera() throws {
        #expect(try !isDrawn(hides: true, height: .compact))
        #expect(try isDrawn(hides: true, height: .regular))
        #expect(try isDrawn(hides: true, height: nil))
        #expect(try isDrawn(hides: false, height: .compact))
    }
}
