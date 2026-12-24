import C2PA
import Foundation
@_spi(NopeInternals) import NopeCore

/// Signing a recording: the same key, certificate and manifest rules as a photo, from file to file
/// (issue #22; docs/plans/1.3.0.md, 3.4).
extension ContentCredentialsSigner: RecordingSigning {
    /// How much of a recording is copied at a time, in bytes.
    static let copySize = 1 << 22

    /// Writes a signed copy of a recording, with a key made for it alone.
    ///
    /// The work is synchronous and reads the recording once and the copy once; the copy is as large
    /// as the recording plus its manifest. No other file is written.
    ///
    /// - Parameters:
    ///   - movie: The recording. It isn't changed.
    ///   - destination: Where the copy goes. Nothing may be there yet, and what is there after an
    ///     error isn't a signed file.
    ///   - plan: What was recorded, which the manifest states.
    ///   - pictureStyle: The picture style applied to the recording, which the manifest states, or `nil`.
    ///   - progress: Called with the part done, from 0 to 1, at most once per percent.
    /// - Throws: `RecordingSigningError.storageFull` when the copy doesn't fit, otherwise
    ///   `RecordingSigningError.signingFailed`.
    public func sign(
        _ movie: URL, to destination: URL, plan: VideoPlan, pictureStyle: AppliedPictureStyle?,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws(RecordingSigningError) {
        do {
            let manifest = ContentCredentialsManifest(
                recording: plan, generator: generator, instanceID: UUID(), pictureStyle: pictureStyle)
            try Self.embed(
                movie, to: destination, manifest: manifest, key: keyProvider.makeKey(), certificateName: certificateName,
                progress: progress)
        } catch {
            throw DiskFile.isOutOfSpace(error) ? .storageFull : .signingFailed
        }
    }

    /// Copies a recording with a signed manifest in it.
    ///
    /// 1. The library makes a placeholder box of the final size.
    /// 2. The recording is copied with the placeholder after `ftyp` (``MovieManifestSlot``).
    /// 3. The library hashes the copy without the box (`c2pa.hash.bmff.v3`, C2PA 2.2, section 9.2)
    ///    and signs the claim.
    /// 4. The signed box, the same size as the placeholder, replaces it.
    ///
    /// - Parameters:
    ///   - movie: The recording.
    ///   - destination: Where the copy goes.
    ///   - manifest: The manifest to embed.
    ///   - key: The recording's one-use key.
    ///   - certificateName: The certificate's common name.
    ///   - progress: Called with the part done.
    /// - Throws: Any error from the files, the certificate, the key or the library, a
    ///   ``MovieManifestSlot/Failure`` or a ``DiskFile/Failure``.
    static func embed(
        _ movie: URL, to destination: URL, manifest: ContentCredentialsManifest, key: any PerPhotoSigningKey,
        certificateName: String, progress: @escaping (Double) -> Void
    ) throws {
        let format = ContentCredentialsManifest.recordingMediaType
        let signer = try makeSigner(key: key, certificateName: certificateName)
        let builder = try Builder(context: OfflineC2PAContext.make(signer: signer), manifestJSON: manifest.json())
        let placeholder = try builder.placeholder(format: format)
        let source = try MovieFile(url: movie)
        let slot = try MovieManifestSlot(length: placeholder.count, in: source)
        // Two passes over the bytes: the copy, then the hash.
        let percent = PercentProgress(total: 2 * source.count, report: progress)
        let copy = try DiskFile(creating: destination) { percent.advance(by: $0) }
        for start in stride(from: 0, to: source.count, by: copySize) {
            // One pool per part, as in ``InMemoryStream``.
            try autoreleasepool {
                let range = start..<min(start + copySize, source.count)
                try write(slot.part(range, of: source), from: start, placeholder: placeholder, at: slot.insertion, to: copy)
                percent.advance(by: range.count)
            }
        }
        // The hash must cover the copy from its first byte: a copy that can't be read from there
        // is not signed.
        try copy.rewind()
        try builder.updateHashFromStream(format: format, stream: InMemoryStream.make(reading: copy))
        try copy.replace(placeholder.count, at: slot.insertion, with: builder.signEmbeddable(format: format))
        try copy.close()
    }

    /// Writes one part of the recording, with the placeholder in it where it belongs.
    ///
    /// - Parameters:
    ///   - bytes: The part.
    ///   - start: Where it starts in the recording.
    ///   - placeholder: The placeholder box.
    ///   - insertion: Where the box goes in the recording.
    ///   - copy: The signed copy.
    /// - Throws: The system's error.
    private static func write(
        _ bytes: [UInt8], from start: Int, placeholder: Data, at insertion: Int, to copy: DiskFile
    ) throws {
        // The slot is in the first part: `ftyp` is no longer than ``MovieManifestSlot/maximumFileTypeBox``.
        guard start == 0 else { return try copy.write(bytes) }
        try copy.write(bytes[..<insertion])
        try copy.write(placeholder)
        try copy.write(bytes[insertion...])
    }
}

/// Counts bytes and reports whole percents, so an interface isn't updated for every part of a
/// recording of many gigabytes.
final class PercentProgress {
    /// The bytes there are in all.
    private let total: Int
    /// The bytes done.
    private var done = 0
    /// The last percent reported.
    private var percent = 0
    /// Where the part done goes, from 0 to 1.
    private let report: (Double) -> Void

    /// Creates a counter at 0, which isn't reported.
    ///
    /// - Parameters:
    ///   - total: The bytes there are in all.
    ///   - report: Called with the part done, once for each percent reached.
    init(total: Int, report: @escaping (Double) -> Void) {
        self.total = total
        self.report = report
    }

    /// Counts more bytes. Bytes past the total, such as headers read twice, never report more than 1.
    ///
    /// - Parameter count: How many.
    func advance(by count: Int) {
        done += count
        let reached = min(100, Int(Double(done) / Double(max(total, 1)) * 100))
        guard reached > percent else { return }
        percent = reached
        report(Double(reached) / 100)
    }
}
