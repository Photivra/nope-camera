import Foundation

// An 8-bit sRGB color (issue #138; docs/design/release-1.1.md, section 13). The package stores the
// person's two custom colors as this value (``ThemeCustomColors``); what a theme is, and which
// themes an app offers, is the app's own (decision 209). Photivra Nope Camera's themes are in
// App/NopeUI/Logic/NopeTheme.swift.

/// An 8-bit sRGB color with no transparency: the person's custom colors, and an app's theme colors
/// and the colors worked out from them.
public struct NopeRGB: Hashable, Sendable, Codable, CustomStringConvertible {
    /// The red component, 0 to 255.
    public var red: UInt8

    /// The green component, 0 to 255.
    public var green: UInt8

    /// The blue component, 0 to 255.
    public var blue: UInt8

    /// Creates a color from its 8-bit components.
    ///
    /// - Parameters:
    ///   - red: The red component.
    ///   - green: The green component.
    ///   - blue: The blue component.
    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Creates a color from a hexadecimal value such as `0x40C8E0`.
    ///
    /// - Parameter hex: The color as `0xRRGGBB`; higher bits are ignored.
    public init(hex: UInt32) {
        self.init(red: UInt8((hex >> 16) & 0xFF), green: UInt8((hex >> 8) & 0xFF), blue: UInt8(hex & 0xFF))
    }

    /// Creates a color from components in 0 to 1, as a color picker gives them, clamped to sRGB:
    /// a component below 0 or above 1 (a color outside sRGB, or a wide-gamut pick) is stored as 0
    /// or 1, and each is rounded to the nearest 8-bit step. A component that is not a number is 0.
    ///
    /// - Parameters:
    ///   - red: The red component.
    ///   - green: The green component.
    ///   - blue: The blue component.
    public init(clampingRed red: Double, green: Double, blue: Double) {
        func byte(_ value: Double) -> UInt8 {
            guard value.isFinite else { return value == .infinity ? 255 : 0 }
            return UInt8((min(max(value, 0), 1) * 255).rounded())
        }
        self.init(red: byte(red), green: byte(green), blue: byte(blue))
    }

    /// Black, `#000000`.
    public static let black = NopeRGB(hex: 0x000000)

    /// White, `#FFFFFF`.
    public static let white = NopeRGB(hex: 0xFFFFFF)

    /// The color as `#RRGGBB`.
    public var description: String {
        String(format: "#%02X%02X%02X", Int(red), Int(green), Int(blue))
    }

    /// The components as fractions of 255, for drawing.
    public var components: (red: Double, green: Double, blue: Double) {
        (Double(red) / 255, Double(green) / 255, Double(blue) / 255)
    }

    /// The WCAG 2.2 relative luminance, 0 for black to 1 for white.
    public var relativeLuminance: Double {
        func linear(_ byte: UInt8) -> Double {
            let value = Double(byte) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// The WCAG 2.2 contrast ratio with another color, 1 to 21.
    ///
    /// - Parameter other: The other color.
    /// - Returns: The ratio, the same whichever color is first.
    public func contrast(with other: NopeRGB) -> Double {
        let a = relativeLuminance
        let b = other.relativeLuminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// Black or white, whichever has more contrast with this color: the ink for words drawn on
    /// a color that can be anything, such as the Custom tile's name on the custom background
    /// (release-1.1.md, 13.10). Black when the two are equal. Whatever this color is, the ink
    /// has at least 4.58:1 with it.
    public var readableInk: NopeRGB {
        contrast(with: .black) >= contrast(with: .white) ? .black : .white
    }

    /// This color moved toward another, in sRGB components, each rounded to the nearest 8-bit
    /// step, a half to the even step (as the design's ratios were worked out).
    ///
    /// - Parameters:
    ///   - other: The color to move toward.
    ///   - share: How far: 0 is this color, 1 is `other`.
    /// - Returns: The mixed color.
    public func mixed(toward other: NopeRGB, by share: Double) -> NopeRGB {
        func channel(_ from: UInt8, _ to: UInt8) -> UInt8 {
            let value = Double(from) + (Double(to) - Double(from)) * min(max(share, 0), 1)
            return UInt8(value.rounded(.toNearestOrEven))
        }
        return NopeRGB(
            red: channel(red, other.red), green: channel(green, other.green), blue: channel(blue, other.blue))
    }
}
