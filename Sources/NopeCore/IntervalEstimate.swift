import Foundation

/// What an interval series will take, for the line above Start in Interval Shooting (issue #213,
/// docs/design/release-1.1.md, section 44): the least time a counted series runs, or the most
/// photos a timed series takes, the most storage it can need, and how many photos fit now.
///
/// Stability: stable since 1.2.
///
/// Every figure is a bound, never an exact claim: the storage is an upper bound
/// (``PhotoSizeEstimate``, as ``CameraModel/astroEstimate`` uses), and the time of a counted
/// series is a lower bound, because a photo that takes longer than the interval delays the rest.
/// An interface says "up to", "at least", "at most" and "about".
public struct IntervalEstimate: Equatable, Sendable {
    /// What ends the series.
    public let stopAfter: IntervalSettings.StopAfter

    /// The photos the series takes: its count, or for a series that stops after a time the most
    /// it can take (``IntervalSettings/maximumPhotoCount``).
    public let photoCount: Int

    /// The least time a series that stops after a number of photos runs, in seconds: the
    /// interval times one less than the count, from the first photo's start to the last one's.
    /// For a series that stops after a time, its time.
    public let leastSeconds: Double

    /// The most bytes the series' files can take: ``photoCount`` photos at the upper estimate.
    public let bytes: Int64

    /// How many photos fit in the free storage now.
    public let photosThatFit: Int

    /// Works out the estimate.
    ///
    /// - Parameters:
    ///   - settings: The series.
    ///   - bytesPerPhoto: The upper estimate of one photo's files (``PhotoSizeEstimate``).
    ///   - availableBytes: The free storage, in bytes.
    public init(settings: IntervalSettings, bytesPerPhoto: Int64, availableBytes: Int64) {
        stopAfter = settings.stopAfter
        photoCount = settings.maximumPhotoCount
        switch settings.stopAfter {
        case .numberOfPhotos: leastSeconds = settings.interval * Double(settings.count - 1)
        case .time: leastSeconds = settings.duration
        }
        bytes = bytesPerPhoto * Int64(photoCount)
        photosThatFit = Int(max(availableBytes, 0) / max(bytesPerPhoto, 1))
    }

    /// Whether every photo is expected to fit in the free storage now.
    public var fits: Bool {
        photosThatFit >= photoCount
    }
}

extension CameraModel {
    /// What the next interval series will take (``IntervalEstimate``), or `nil` when the free
    /// storage or the photo's size isn't known: before the camera is ready, and in the Lock
    /// Screen camera, which can't read the storage (``DeviceStatus/canRead``). Each photo's size
    /// is estimated with ``PhotoSizeEstimate`` for the selected formats and lens.
    public var intervalEstimate: IntervalEstimate? {
        guard deviceStatus.canRead, let lens = selectedLens else { return nil }
        let bytesPerPhoto = PhotoSizeEstimate.bytes(for: lens, settings: saveSettings)
        guard let photosThatFit = deviceStatus.photosThatFit(bytesPerPhoto: bytesPerPhoto) else { return nil }
        return IntervalEstimate(
            settings: manual.interval, bytesPerPhoto: bytesPerPhoto, availableBytes: Int64(photosThatFit) * bytesPerPhoto)
    }
}
