import Foundation

/// A base correction an app may put under a picture style in a DNG's develop settings: one curve
/// per channel, applied to the editor's rendered color before the style's table.
///
/// Why it exists: a RAW editor develops the DNG with its own default rendering, which is brighter
/// and has more contrast than a copy the package develops. The curve maps the editor's default
/// rendering to the package's development, so the styled DNG opens close to the styled copy. It
/// is the app's measurement and so its configuration: the package has no default (decision 211).
///
/// The curve is given at equally spaced inputs from 0 to 1, in sRGB-encoded values, and is read
/// with linear interpolation between them.
public struct DNGLookBaseCurve: Equatable, Sendable {
    /// The fewest samples a channel may have: its two ends.
    public static let minimumSampleCount = 2

    /// The red channel's outputs at equally spaced inputs from 0 to 1.
    public let red: [Double]
    /// The green channel's outputs at equally spaced inputs from 0 to 1.
    public let green: [Double]
    /// The blue channel's outputs at equally spaced inputs from 0 to 1.
    public let blue: [Double]

    /// Creates a curve.
    ///
    /// - Parameters:
    ///   - red: The red outputs, 0 to 1, at equally spaced inputs from 0 to 1.
    ///   - green: The green outputs, likewise.
    ///   - blue: The blue outputs, likewise.
    /// - Returns: `nil` unless every channel has at least ``minimumSampleCount`` samples and
    ///   every sample is a number from 0 to 1.
    public init?(red: [Double], green: [Double], blue: [Double]) {
        let channels = [red, green, blue]
        guard channels.allSatisfy({ $0.count >= Self.minimumSampleCount }),
            channels.joined().allSatisfy({ $0 >= 0 && $0 <= 1 })
        else { return nil }
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// One channel's output for an input.
    ///
    /// - Parameters:
    ///   - input: The input, clamped to 0 to 1; a NaN reads as 0.
    ///   - samples: The channel's samples.
    /// - Returns: The output, interpolated linearly between the two samples around the input.
    static func value(at input: Double, in samples: [Double]) -> Double {
        let clamped = input.isNaN ? 0 : min(max(input, 0), 1)
        let scaled = clamped * Double(samples.count - 1)
        let index = min(Int(scaled), samples.count - 2)
        let fraction = scaled - Double(index)
        return samples[index] + fraction * (samples[index + 1] - samples[index])
    }
}

/// A picture style as the develop settings a DNG can carry for RAW editors that read Adobe
/// Camera Raw settings: an XMP packet for TIFF tag 700 (`XMLPacket`; XMP part 3, section 3.2.2,
/// "TIFF") that holds one look with its own RGB table.
///
/// What the packet says: develop this file with the editor's defaults, then apply the look. The
/// look is the style's table, sampled over sRGB-encoded inputs from 0 to 1 at up to
/// ``maximumTableSize`` points per axis, with the app's ``DNGLookBaseCurve`` composed in front of
/// it when the app passes one (``storedSize(of:baseCurve:)``). Nothing here touches the RAW image data: the settings are
/// instructions an editor can apply, change or turn off.
///
/// The table's layout is the one Adobe's DNG SDK reads and writes for a table kept in XMP
/// (`dng_rgb_table` and `dng_big_table` in the SDK's `dng_big_table.cpp`; written from the format
/// and checked against a sidecar a RAW editor wrote and against the editor's rendering,
/// docs/research/dng-look-settings.md):
/// - a block of little-endian values: four 32-bit words (1, 1, 3 and the points per axis), then
///   three unsigned 16-bit samples per point with red outermost and blue innermost, each stored
///   as its difference from the identity table modulo 65,536, then three 32-bit words (the
///   primaries, the gamma and the gamut handling) and two 64-bit floats (the smallest and largest
///   amount);
/// - the block's length as a 32-bit word and the block as a zlib stream (RFC 1950), written here
///   with stored blocks only (RFC 1951, section 3.2.4), so the package needs no compressor;
/// - that as text in the SDK's base 85 alphabet, in a property named `crs:Table_` and 32
///   hexadecimal digits, which the look's `crs:RGBTable` names.
///
/// Privacy rule: the packet holds the look and nothing else. Its name is the style's name only
/// when the person's Picture Style Name switch is on, otherwise a fixed word the app passes; its
/// identifiers are computed from the table and the name, so the same style always gives the same
/// packet and nothing in it is random, a date, or about the device or the person. The read-back
/// accepts tag 700 in a DNG only when its bytes are exactly this packet (AGENTS.md, "Fail
/// closed").
public struct DNGLookSettings: Equatable, Sendable {
    /// The most points per axis a table in XMP may have (the SDK's `kMaxDivisions3D_InMemory`).
    public static let maximumTableSize = 32
    /// The `XMLPacket` tag, 700 (XMP part 3, section 3.2.2).
    public static let tag: UInt16 = 0x02BC

    /// The settings as an XMP packet, UTF-8: the value of tag 700.
    public let packet: Data

    /// The style's own name when the settings hold it, because the person's Picture Style Name
    /// switch is on (``MetadataSettings/namesPictureStyle``); `nil` when they hold the app's fixed
    /// word. The claim names the style only then.
    var styleName: String?

    /// Creates the settings for a style.
    ///
    /// - Parameters:
    ///   - table: The style's table, applied in sRGB.
    ///   - name: The look's name, as an editor shows it: the style's name, or the app's fixed
    ///     word when the person doesn't name the style in files.
    ///   - group: The name of the group an editor lists the look under.
    ///   - baseCurve: The app's base correction, or `nil` for the style alone.
    public init(table: ColorLookupTable, name: String, group: String, baseCurve: DNGLookBaseCurve?) {
        let block = Self.tableBlock(of: table, baseCurve: baseCurve)
        let fingerprint = Self.fingerprint(of: block)
        let identifier = Self.fingerprint(of: block + Array(name.utf8))
        packet = Data(
            Self.packetText(
                name: name, group: group, tableName: fingerprint, lookIdentifier: identifier,
                table: Self.base85(Self.compressed(block))
            ).utf8)
    }

    /// The points per axis of the stored table: the style's own, at most ``maximumTableSize``;
    /// with a base curve always ``maximumTableSize``, because a table with fewer points (a style
    /// may have as few as 2) couldn't follow the curve between them.
    ///
    /// - Parameters:
    ///   - table: The style's table.
    ///   - baseCurve: The app's base correction, or `nil`.
    /// - Returns: The points per axis.
    static func storedSize(of table: ColorLookupTable, baseCurve: DNGLookBaseCurve?) -> Int {
        baseCurve == nil ? min(table.size, maximumTableSize) : maximumTableSize
    }

    /// The table's input at each point of one axis: the point's position from 0 to 1, after the
    /// base curve of the axis's channel.
    ///
    /// - Parameters:
    ///   - size: The points per axis, at least 2.
    ///   - samples: The channel's curve samples, or `nil` for no curve.
    /// - Returns: One input per point.
    static func inputs(size: Int, curve samples: [Double]?) -> [Float] {
        (0..<size).map { index in
            let position = Double(index) / Double(size - 1)
            return Float(samples.map { DNGLookBaseCurve.value(at: position, in: $0) } ?? position)
        }
    }

    /// The identity table's value at a point of an axis, as the SDK computes it: the point's
    /// position scaled to 16 bits, rounded to the nearest whole number.
    ///
    /// - Parameters:
    ///   - index: The point, 0 to `size - 1`.
    ///   - size: The points per axis, at least 2.
    /// - Returns: The identity value, 0 to 65,535.
    static func identity(at index: Int, size: Int) -> Int {
        (index * 0xFFFF + size / 2) / (size - 1)
    }

    /// A component as an unsigned 16-bit sample.
    ///
    /// - Parameter value: The component; clamped to 0 to 1, and a NaN reads as 0.
    /// - Returns: The sample, 0 to 65,535.
    static func sample(_ value: Float) -> Int {
        let clamped = value.isNaN ? 0 : min(max(Double(value), 0), 1)
        return Int((clamped * 65_535).rounded())
    }

    /// The uncompressed table block.
    ///
    /// - Parameters:
    ///   - table: The style's table.
    ///   - baseCurve: The app's base correction, applied to each input before the table.
    /// - Returns: The block's bytes.
    static func tableBlock(of table: ColorLookupTable, baseCurve: DNGLookBaseCurve?) -> [UInt8] {
        let size = storedSize(of: table, baseCurve: baseCurve)
        let reds = inputs(size: size, curve: baseCurve?.red)
        let greens = inputs(size: size, curve: baseCurve?.green)
        let blues = inputs(size: size, curve: baseCurve?.blue)
        let identities = (0..<size).map { identity(at: $0, size: size) }
        var block: [UInt8] = []
        block.reserveCapacity(16 + size * size * size * 6 + 28)
        /// Adds a sample's difference from the identity, modulo 65,536, least significant byte
        /// first.
        func append(_ value: Float, at index: Int) {
            let delta = UInt16(truncatingIfNeeded: sample(value) - identities[index])
            block.append(UInt8(truncatingIfNeeded: delta))
            block.append(UInt8(truncatingIfNeeded: delta >> 8))
        }
        // The header: version 1, one table, three dimensions, the points per axis.
        for word in [1, 1, 3, size] { block += littleEndian(UInt32(word)) }
        for red in 0..<size {
            for green in 0..<size {
                for blue in 0..<size {
                    let output = table.color(
                        for: ColorLookupTable.Color(red: reds[red], green: greens[green], blue: blues[blue]))
                    append(output.red, at: red)
                    append(output.green, at: green)
                    append(output.blue, at: blue)
                }
            }
        }
        // sRGB primaries (0), the sRGB curve (1) and clipping to the gamut (0): the space the
        // package applies a style in (plan decision PS25).
        for word in [0, 1, 0] { block += littleEndian(UInt32(word)) }
        // The amount an editor may set, 0 to 2, as the SDK writes for a table with an amount.
        for amount in [0.0, 2.0] { block += littleEndian(amount.bitPattern) }
        return block
    }

    /// A fixed-width integer's bytes, least significant first.
    ///
    /// - Parameter value: The value.
    /// - Returns: Its bytes.
    static func littleEndian<Value: FixedWidthInteger>(_ value: Value) -> [UInt8] {
        (0..<Value.bitWidth / 8).map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) }
    }

    /// The most bytes one stored block of a deflate stream holds (RFC 1951, section 3.2.4).
    static let storedBlockLimit = 65_535

    /// The block's length and the block as a zlib stream of stored blocks.
    ///
    /// - Parameter block: The table block.
    /// - Returns: A 32-bit length, the zlib header, the stored blocks and the Adler-32 checksum.
    static func compressed(_ block: [UInt8]) -> [UInt8] {
        var stream = littleEndian(UInt32(block.count))
        // CMF 0x78: deflate with a 32 KB window. FLG 0x01: no dictionary, lowest level, and a
        // check value that makes the two bytes a multiple of 31 (RFC 1950, section 2.2).
        stream += [0x78, 0x01]
        var start = 0
        repeat {
            let end = min(start + storedBlockLimit, block.count)
            let length = UInt16(end - start)
            stream.append(end == block.count ? 1 : 0)
            stream += littleEndian(length)
            stream += littleEndian(~length)
            stream += block[start..<end]
            start = end
        } while start < block.count
        // The checksum is stored most significant byte first (RFC 1950, section 2.2).
        stream += littleEndian(adler32(of: block)).reversed()
        return stream
    }

    /// The Adler-32 checksum of some bytes (RFC 1950, section 8.2).
    ///
    /// - Parameter bytes: The bytes.
    /// - Returns: The checksum.
    static func adler32(of bytes: [UInt8]) -> UInt32 {
        let modulus: UInt32 = 65_521
        var low: UInt32 = 1
        var high: UInt32 = 0
        for byte in bytes {
            low = (low + UInt32(byte)) % modulus
            high = (high + low) % modulus
        }
        return high << 16 | low
    }

    /// The SDK's base 85 alphabet (`dng_big_table.cpp`): every character is plain text in XML but
    /// `'`, which the packet's attribute values, in double quotes, may hold.
    static let base85Alphabet = Array("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ.-:+=^!/*?`'|()[]{}@%$#".utf8)

    /// Bytes as base 85 text: each four bytes, read as a little-endian word, become five
    /// characters, least significant first; a last group of one to three bytes becomes one
    /// character more than its bytes.
    ///
    /// - Parameter bytes: The bytes.
    /// - Returns: The text.
    static func base85(_ bytes: [UInt8]) -> String {
        var text: [UInt8] = []
        text.reserveCapacity(bytes.count * 5 / 4 + 5)
        var start = 0
        while start < bytes.count {
            let end = min(start + 4, bytes.count)
            var value: UInt32 = 0
            for index in (start..<end).reversed() { value = value << 8 | UInt32(bytes[index]) }
            for _ in 0..<(end - start == 4 ? 5 : end - start + 1) {
                text.append(base85Alphabet[Int(value % 85)])
                value /= 85
            }
            start = end
        }
        return String(decoding: text, as: UTF8.self)
    }

    /// A name for some bytes: 32 uppercase hexadecimal digits, the same for the same bytes.
    ///
    /// An editor uses the name only to match a table with the look that names it, and gives the
    /// table its own name when it saves (measured: docs/research/dng-look-settings.md). So this
    /// is not a cryptographic digest and protects nothing: it is two 64-bit FNV-1a hashes
    /// (Fowler, Noll and Vo), the second started from the first.
    ///
    /// - Parameter bytes: The bytes.
    /// - Returns: The name.
    static func fingerprint(of bytes: [UInt8]) -> String {
        let prime: UInt64 = 0x0000_0100_0000_01B3
        let first = bytes.reduce(UInt64(0xCBF2_9CE4_8422_2325)) { ($0 ^ UInt64($1)) &* prime }
        let second = bytes.reduce(first) { ($0 ^ UInt64($1)) &* prime }
        return [first, second].map { value in
            let digits = String(value, radix: 16, uppercase: true)
            return String(repeating: "0", count: 16 - digits.count) + digits
        }.joined()
    }

    /// Text made safe for an XML attribute value in double quotes or for element content: `&`,
    /// `<`, `>` and `"` are escaped, and characters XML 1.0 doesn't allow (control characters other than tab, line
    /// feed and carriage return, U+FFFE and U+FFFF; XML 1.0, section 2.2) are left out, as are
    /// those three and U+007F, so a name stays on one line.
    ///
    /// An apostrophe stays as it is. XML needs no escape for it here, and Camera Raw 19.1 drops a
    /// table whose base 85 text holds `&apos;`: it shows the look's name and renders the photo
    /// without it (docs/research/dng-look-settings.md).
    ///
    /// - Parameter text: The text.
    /// - Returns: The escaped text.
    static func escaped(_ text: String) -> String {
        var result = ""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += "&quot;"
            default:
                let isAllowed = scalar.value >= 0x20 && scalar.value != 0x7F && scalar.value != 0xFFFE && scalar.value != 0xFFFF
                if isAllowed { result.unicodeScalars.append(scalar) }
            }
        }
        return result
    }

    /// The Camera Raw settings version the packet declares: a version every editor that reads a
    /// look with a table understands.
    static let settingsVersion = "14.1"
    /// The process version the packet declares, the current one since that settings version.
    static let processVersion = "11.0"

    /// The packet's text.
    ///
    /// - Parameters:
    ///   - name: The look's name.
    ///   - group: The look's group.
    ///   - tableName: The table's 32-digit name.
    ///   - lookIdentifier: The look's 32-digit identifier.
    ///   - table: The table as base 85 text.
    /// - Returns: The XMP packet, with the packet wrapper XMP part 1 describes (section 7.3.2).
    static func packetText(name: String, group: String, tableName: String, lookIdentifier: String, table: String) -> String {
        """
        <?xpacket begin="\u{FEFF}" id="W5M0MpCehiHzreSzNTczkc9d"?>
        <x:xmpmeta xmlns:x="adobe:ns:meta/">
         <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
          <rdf:Description rdf:about="" xmlns:crs="http://ns.adobe.com/camera-raw-settings/1.0/"
           crs:Version="\(settingsVersion)" crs:ProcessVersion="\(processVersion)" crs:WhiteBalance="As Shot"
           crs:HasSettings="True" crs:AlreadyApplied="False"
           crs:Table_\(tableName)="\(escaped(table))">
           <crs:Look>
            <rdf:Description crs:Name="\(escaped(name))" crs:Amount="1" crs:UUID="\(lookIdentifier)"
             crs:SupportsAmount="false" crs:SupportsMonochrome="false" crs:SupportsOutputReferred="false">
             <crs:Group><rdf:Alt><rdf:li xml:lang="x-default">\(escaped(group))</rdf:li></rdf:Alt></crs:Group>
             <crs:Parameters crs:Version="\(settingsVersion)" crs:ProcessVersion="\(processVersion)" crs:ConvertToGrayscale="False"
              crs:RGBTable="\(tableName)"/>
            </rdf:Description>
           </crs:Look>
          </rdf:Description>
         </rdf:RDF>
        </x:xmpmeta>
        <?xpacket end="w"?>
        """
    }
}
