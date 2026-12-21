import Foundation

/// An interval series as ``NopeSettings`` stores it, so the next launch starts from the series
/// used last (issue #274; docs/design/release-1.2.md, section 1): the interval, the number of
/// photos or the time, and the five options of issue #213, the same values a preset holds
/// (``CameraSetup/intervalSettings``).
///
/// Stored as JSON under ``NopeSettings/Key/interval``. Each field is read on its own: a missing
/// one (a later version that dropped it) reads as ``IntervalSettings/standard``'s, an end or a
/// start delay this version doesn't know reads as a series that stops after a number of photos
/// with no start delay, as a preset's does, and every number is moved into its allowed range by
/// ``IntervalSettings/init(interval:count:stopAfter:duration:startDelay:stopsOnLowBattery:checksStorage:retakesInterruptedPhotos:showsEstimate:)``.
struct StoredIntervalSettings: Codable, Equatable {
    /// The time between photos, in seconds.
    var interval: Double
    /// The number of photos.
    var count: Int
    /// What ends the series, an ``IntervalSettings/StopAfter`` raw value.
    var stopAfter: String
    /// How long the series runs, in seconds.
    var duration: Double
    /// The start delay in seconds, 0 for none.
    var startDelay: Int
    /// Whether a low battery stops the series.
    var stopsOnLowBattery: Bool
    /// Whether the series checks the storage before each photo.
    var checksStorage: Bool
    /// Whether a photo cut short by a pause is taken again.
    var retakesInterruptedPhotos: Bool
    /// Whether Interval Shooting shows the estimate.
    var showsEstimate: Bool

    /// The stored form of a series.
    ///
    /// - Parameter settings: The series.
    init(_ settings: IntervalSettings) {
        interval = settings.interval
        count = settings.count
        stopAfter = settings.stopAfter.rawValue
        duration = settings.duration
        startDelay = settings.startDelay?.seconds ?? 0
        stopsOnLowBattery = settings.stopsOnLowBattery
        checksStorage = settings.checksStorage
        retakesInterruptedPhotos = settings.retakesInterruptedPhotos
        showsEstimate = settings.showsEstimate
    }

    /// Reads a stored series, each missing field as the default series' value.
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: `DecodingError` when the data isn't an object, or a field has the wrong type.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let standard = Self(IntervalSettings.standard)
        interval = try container.decodeIfPresent(Double.self, forKey: .interval) ?? standard.interval
        count = try container.decodeIfPresent(Int.self, forKey: .count) ?? standard.count
        stopAfter = try container.decodeIfPresent(String.self, forKey: .stopAfter) ?? standard.stopAfter
        duration = try container.decodeIfPresent(Double.self, forKey: .duration) ?? standard.duration
        startDelay = try container.decodeIfPresent(Int.self, forKey: .startDelay) ?? standard.startDelay
        stopsOnLowBattery = try container.decodeIfPresent(Bool.self, forKey: .stopsOnLowBattery) ?? standard.stopsOnLowBattery
        checksStorage = try container.decodeIfPresent(Bool.self, forKey: .checksStorage) ?? standard.checksStorage
        retakesInterruptedPhotos =
            try container.decodeIfPresent(Bool.self, forKey: .retakesInterruptedPhotos) ?? standard.retakesInterruptedPhotos
        showsEstimate = try container.decodeIfPresent(Bool.self, forKey: .showsEstimate) ?? standard.showsEstimate
    }

    /// The series these values stand for.
    var settings: IntervalSettings {
        IntervalSettings(
            interval: interval, count: count, stopAfter: IntervalSettings.StopAfter(rawValue: stopAfter) ?? .numberOfPhotos,
            duration: duration, startDelay: SelfTimerDelay(rawValue: startDelay), stopsOnLowBattery: stopsOnLowBattery,
            checksStorage: checksStorage, retakesInterruptedPhotos: retakesInterruptedPhotos, showsEstimate: showsEstimate)
    }

    /// The series stored as data, or `nil` when the data isn't a stored series.
    ///
    /// - Parameter data: The stored data.
    /// - Returns: The series.
    static func settings(from data: Data) -> IntervalSettings? {
        (try? JSONDecoder().decode(Self.self, from: data))?.settings
    }

    /// A series as data to store.
    ///
    /// - Parameter settings: The series.
    /// - Returns: The data. Encoding numbers, strings and Booleans can't fail.
    static func data(of settings: IntervalSettings) -> Data {
        // Encoding a struct of numbers, a string and Booleans can't fail, as
        // NopeSettings.storeSave() relies on for its own.
        try! JSONEncoder().encode(Self(settings))
    }
}
