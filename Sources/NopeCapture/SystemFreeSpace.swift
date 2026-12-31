import Foundation

/// Reads how much space is free where a file is, for the checks before something large is written.
///
/// Stability: stable since 1.3.
///
/// It stands here and not in NopeCore because an app that links it declares the reason in its privacy
/// manifest (`NSPrivacyAccessedAPICategoryDiskSpace`), and NopeCore is also part of the controls
/// extension and the Watch app, which write nothing large and declare nothing.
///
/// ```swift
/// let saver = RecordingSaver(library: library, rewriter: rewriter, signer: signer, freeBytes: SystemFreeSpace.bytes(at:))
/// ```
public enum SystemFreeSpace {
    /// The free space where a file is or will be.
    ///
    /// - Parameter url: The file; its folder has to exist.
    /// - Returns: The bytes the system says are free, or `nil` when it can't say.
    @Sendable public static func bytes(at url: URL) -> Int64? {
        let values = try? url.deletingLastPathComponent().resourceValues(forKeys: [.volumeAvailableCapacityKey])
        return values?.volumeAvailableCapacity.map { Int64($0) }
    }
}
