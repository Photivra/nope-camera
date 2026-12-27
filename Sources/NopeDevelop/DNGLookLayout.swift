import Foundation
import NopeCore

/// Places a picture style's develop settings in a DNG: one `XMLPacket` entry (tag 700, `0x02BC`,
/// type BYTE; XMP part 3, section 3.2.2, "TIFF") inserted into IFD0, and the packet appended at the
/// end of the file (`DNGLookSettings`; issue #362).
///
/// The walk, the checks and the insertion are ``DNGPreviewLayout``'s: IFD0 stays where it is, no
/// tag is removed or rewritten, every offset that points past the new entry moves 12 bytes, and the
/// RAW image data is only moved. IFD0 must stay in place: with IFD0 rewritten at the end of the
/// file, ImageIO reports `public.tiff` with no image instead of a DNG
/// (docs/research/dng-look-settings.md).
///
/// This is byte-level code that can't be avoided, because no system API adds an XMP packet to a
/// DNG, so it is fuzz-tested (`DNGLookLayoutTests`; AGENTS.md, "Prevention first"). A file it can't
/// change safely is refused, and the DNG is saved without the style. Whatever it returns is read
/// back, and its tag 700 compared with the packet byte for byte, before it is kept.
enum DNGLookLayout {
    /// The BYTE field type (TIFF 6.0, section 2), which the XMP specification gives the tag.
    static let byteType = 1

    /// Adds develop settings to a DNG.
    ///
    /// - Parameters:
    ///   - packet: The XMP packet.
    ///   - dng: The DNG as the camera wrote it, not yet signed.
    ///   - maximumFileSize: The largest file allowed. Tests pass a smaller one.
    /// - Returns: The DNG with the settings.
    /// - Throws: ``DNGPreviewLayout/Failure`` if the file can't take them safely: also when it
    ///   already holds settings, or a Content Credentials store, whose signature must cover them.
    static func insert(
        packet: Data, into dng: Data, maximumFileSize: Int = DNGPreviewLayout.maximumFileSize
    ) throws(DNGPreviewLayout.Failure) -> Data {
        // Up to 4 bytes would have to be stored in the entry itself (TIFF 6.0, section 2).
        guard packet.count > 4 else { throw .emptySettings }
        let tag = Int(DNGLookSettings.tag)
        var layout = try DNGPreviewLayout.Layout(bytes: [UInt8](dng))
        try layout.walk(refusing: [
            tag: .alreadyHasSettings, DNGPreviewLayout.contentCredentialsTag: .alreadySigned,
        ])
        return Data(
            try layout.inserting(tag: tag, type: byteType, count: packet.count, maximumFileSize: maximumFileSize) { _ in
                [UInt8](packet)
            })
    }
}

extension RAWDeveloper: DNGLookWriting {
    /// The DNG with a picture style's develop settings (``DNGLookLayout``).
    ///
    /// - Parameters:
    ///   - look: The develop settings.
    ///   - dng: The DNG as the camera wrote it.
    /// - Returns: The file with the settings, or `nil` for a HEIF or JPEG and when they can't be
    ///   added safely.
    public func addingLook(_ look: DNGLookSettings, to dng: PhotoFile) -> PhotoFile? {
        guard dng.format == .raw, let data = try? DNGLookLayout.insert(packet: look.packet, into: dng.data)
        else { return nil }
        return PhotoFile(format: .raw, data: data)
    }
}
