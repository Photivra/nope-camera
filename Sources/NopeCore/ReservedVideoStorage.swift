import Foundation

/// Space on the device that iOS keeps free for recording at a high data rate, as the person set it up
/// in iOS Settings. Apple calls it Pro Video Storage (`AVProVideoStorage`, iOS 27).
///
/// Stability: stable since 1.3.
///
/// A ProRes recording to the device is written there while ``isUsed(for:)`` says so, so other use of
/// the storage doesn't slow it down. The app never changes how much is kept free, and only asks iOS to
/// fill it up again after a recording used some.
public struct ReservedVideoStorage: Equatable, Sendable {
    /// The least space a recording is started in, in bytes. **Assumption** until the device check
    /// "Pro Video Storage" (docs/TESTING.md): Apple doesn't say what happens to a recording when the
    /// space runs out, so nearly empty space isn't used. About a minute and a half of ProRes 422 HQ in
    /// 4K at 30 frames a second.
    static let leastBytes: Int64 = 10_000_000_000

    /// The free space that must remain for photos and everything else after the reserved space is
    /// filled up again, in bytes: the project's own choice.
    static let spareBytes: Int64 = 5_000_000_000

    /// The space the person set up, in bytes; 0 for none.
    public let capacityBytes: Int64

    /// What is left of it, in bytes. A recording uses it up until it is filled again.
    public let remainingBytes: Int64

    /// What iOS is doing with the space, which keeps a recording from starting in it.
    public enum Activity: Hashable, Sendable, CaseIterable {
        /// It is being created or its size changed, after the person changed it in iOS Settings.
        case resizing
        /// A recording is being written to it, by this app or another.
        case recording
        /// It is being filled up again after recordings used some.
        case filling
    }

    /// Whether iOS is changing or using it now. No recording can start in it then.
    public let isBusy: Bool

    /// What iOS is doing with it now, for an interface to say; empty when ``isBusy`` is `false` or the
    /// reason isn't known.
    public let activities: Set<Activity>

    /// Whether the device records ProRes to its own storage only in this space, so that without it ProRes
    /// needs an external drive.
    public let isRequired: Bool

    /// Creates a reading.
    ///
    /// - Parameters:
    ///   - capacityBytes: The space the person set up, in bytes. A negative number, which is how iOS
    ///     reports that it couldn't read it, counts as none.
    ///   - remainingBytes: What is left, in bytes; a negative number counts as nothing.
    ///   - isBusy: Whether iOS is changing or using it. Defaults to `false`.
    ///   - activities: What iOS is doing with it. Any makes it busy. Defaults to none.
    ///   - isRequired: Whether the device records ProRes to its own storage only there. Defaults to `false`.
    public init(
        capacityBytes: Int64, remainingBytes: Int64, isBusy: Bool = false, activities: Set<Activity> = [], isRequired: Bool = false
    ) {
        self.capacityBytes = max(capacityBytes, 0)
        self.remainingBytes = max(remainingBytes, 0)
        self.isBusy = isBusy || !activities.isEmpty
        self.activities = activities
        self.isRequired = isRequired
    }

    /// Whether the person has set any space aside.
    public var isSetUp: Bool {
        capacityBytes > 0
    }

    /// Whether a recording to the device is written to this space.
    ///
    /// - Parameter codec: The recording's codec. HEVC's data rate doesn't need it.
    /// - Returns: `false` for HEVC, while iOS is busy with the space, and while too little is left.
    public func isUsed(for codec: VideoFormat.Codec) -> Bool {
        codec != .hevc && !isBusy && remainingBytes >= Self.leastBytes
    }

    /// Whether ProRes can be recorded to the device's own storage. While iOS fills the space up again its
    /// size counts, so that the camera doesn't change its format for that time.
    var allowsProRes: Bool {
        !isRequired || (isBusy ? capacityBytes : remainingBytes) >= Self.leastBytes
    }

    /// Whether some of the space was used and iOS isn't filling it: after a fill was due, it is what an
    /// interface says when the space couldn't be filled up again.
    var isShort: Bool {
        isSetUp && !isBusy && remainingBytes < capacityBytes
    }

    /// Whether iOS is to be asked to fill the space up again.
    ///
    /// - Parameter freeBytes: The device's free space, in bytes, or `nil` when unknown.
    /// - Returns: `true` when some was used, iOS isn't busy with it, and filling it leaves enough
    ///   free space for photos.
    func canBeFilled(freeBytes: Int64?) -> Bool {
        guard let freeBytes, !isBusy, remainingBytes < capacityBytes else { return false }
        return freeBytes - (capacityBytes - remainingBytes) >= Self.spareBytes
    }
}
