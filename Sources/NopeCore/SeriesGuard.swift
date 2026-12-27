import Foundation

/// Why a series of photos stops before its next photo by itself, for the battery or the storage
/// (``SeriesGuard``).
@_spi(NopeInternals) public enum SeriesStop: Equatable, Sendable {
    /// The battery is at or below the app's ``TimingOptions/seriesStopBatteryLevel`` and not charging.
    case batteryLow

    /// The next photo's files might not fit in the free storage (the upper estimate,
    /// ``PhotoSizeEstimate``).
    case storageFull

    /// The same reason as a run of frames reports it (an astro run, a burst, a focus bracket).
    public var burstEnd: BurstEnd {
        switch self {
        case .batteryLow: .batteryLow
        case .storageFull: .storageFull
        }
    }

    /// The same reason as an interval series reports it.
    public var intervalEnd: IntervalEnd {
        switch self {
        case .batteryLow: .batteryLow
        case .storageFull: .storageFull
        }
    }
}

/// The battery and storage tests made before each photo of a series (issue #213): one function
/// for an astro run, a focus bracket, a burst's storage stop and an interval series, so the rule
/// is written once.
///
/// It reads the device's status again first. Where the status can't be read (the Lock Screen
/// camera, ``DeviceStatus/canRead``) an unknown value never stops a series: the free storage
/// fits every photo and the battery is never low (``DeviceStatus/fits(bytes:)``,
/// ``DeviceStatus/isBatteryBelow(_:)``).
@MainActor
@_spi(NopeInternals) public enum SeriesGuard {
    /// Why the series should stop before its next photo, or `nil` to take it.
    ///
    /// - Parameters:
    ///   - status: The device's free storage and battery, read again here.
    ///   - bytesPerPhoto: The upper estimate of one photo's files (``PhotoSizeEstimate``).
    ///   - checksBattery: Whether a battery at or below the app's
    ///     ``TimingOptions/seriesStopBatteryLevel`` (the status's ``DeviceStatus/timing``), not
    ///     charging, stops the series.
    ///   - checksStorage: Whether a photo that might not fit stops the series. `true` by default.
    /// - Returns: The reason, or `nil`. The battery is tested first.
    ///
    /// Side effects: refreshes `status`.
    public static func stop(
        _ status: DeviceStatus, bytesPerPhoto: Int64, checksBattery: Bool, checksStorage: Bool = true
    ) -> SeriesStop? {
        status.refresh()
        if checksBattery, status.isBatteryBelow(status.timing.seriesStopBatteryLevel) { return .batteryLow }
        if checksStorage, !status.fits(bytes: bytesPerPhoto) { return .storageFull }
        return nil
    }
}
