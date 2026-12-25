import CoreGraphics
import Foundation
import NopeCore

/// Places lens correction instructions in a DNG: one `OpcodeList3` entry in IFD0, and the list directly
/// after IFD0, before the image data, where ImageIO needs it to open the file.
enum DNGLensCorrectionLayout {
    /// The `OpcodeList3` tag (DNG 1.7, chapter 4).
    static let tag = 0xC74E
    /// The UNDEFINED field type, which the tag has.
    static let undefinedType = 7

    /// The DNG with the instructions.
    ///
    /// - Parameters:
    ///   - instructions: The list's bytes, more than 4.
    ///   - dng: An unsigned DNG without the tag.
    ///   - maximumFileSize: The largest file allowed, in bytes.
    /// - Returns: The new file. Its RAW image data and every other tag are the same.
    /// - Throws: ``DNGPreviewLayout/Failure`` when the file can't take them safely.
    static func insert(
        instructions: Data, into dng: Data, maximumFileSize: Int = DNGPreviewLayout.maximumFileSize
    ) throws(DNGPreviewLayout.Failure) -> Data {
        guard instructions.count > 4 else { throw .emptyLensCorrections }
        var layout = try DNGPreviewLayout.Layout(bytes: [UInt8](dng))
        try layout.walk(refusing: [
            tag: .alreadyHasLensCorrections, DNGPreviewLayout.contentCredentialsTag: .alreadySigned,
        ])
        return Data(
            try layout.inserting(
                tag: tag, type: undefinedType, value: [UInt8](instructions), maximumFileSize: maximumFileSize))
    }
}

/// Adds lens correction instructions to a DNG, and keeps them only if the DNG still gives a picture:
/// the read-back checks a file's tags, not whether ImageIO decodes it.
struct DNGLensCorrectionWriter: Sendable {
    /// The longest side of the picture the check decodes, in pixels.
    static let checkedLongestSide = 256

    /// Decodes a DNG to at most a longest side, or `nil`. Tests pass their own.
    let picture: @Sendable (_ dng: Data, _ longestSide: Int) -> CGImage?

    /// Creates a writer.
    ///
    /// - Parameter picture: Decodes a DNG; the preview step's decoding by default.
    init(picture: @escaping @Sendable (_ dng: Data, _ longestSide: Int) -> CGImage? = DNGPreviewWriter.decodedPicture) {
        self.picture = picture
    }

    /// The DNG with the instructions, or `nil` for a HEIF or JPEG, when they can't be added safely,
    /// and when the result gives no picture.
    ///
    /// - Parameters:
    ///   - instructions: The list's bytes.
    ///   - dng: The DNG.
    /// - Returns: The new file, or `nil`.
    func addingLensCorrections(_ instructions: Data, to dng: PhotoFile) -> PhotoFile? {
        guard dng.format == .raw,
            let data = try? DNGLensCorrectionLayout.insert(instructions: instructions, into: dng.data),
            picture(data, Self.checkedLongestSide) != nil
        else { return nil }
        return PhotoFile(format: .raw, data: data)
    }
}

extension RAWDeveloper: DNGLensCorrectionWriting {
    /// The DNG with the camera's lens correction instructions (`DNGLensCorrectionWriter`).
    ///
    /// - Parameters:
    ///   - instructions: The bytes of the camera's `OpcodeList3`.
    ///   - dng: The DNG as the camera wrote it.
    /// - Returns: The same file with the instructions added, or `nil` when they can't be added safely.
    public func addingLensCorrections(_ instructions: Data, to dng: PhotoFile) -> PhotoFile? {
        DNGLensCorrectionWriter().addingLensCorrections(instructions, to: dng)
    }
}
