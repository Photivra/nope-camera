import Foundation

/// Match Your Meter (issue #391): how many stops the person adds to the Light Meter's reading so
/// that it agrees with a light meter they trust, in thirds of a stop from −2 to +2 stops.
///
/// Stability: stable since 1.2.
///
/// The person compares the two meters on the same scene and enters the difference: their meter's
/// exposure value less the Light Meter's. A meter that reads EV 12 where the Light Meter reads
/// EV 11 2/3 gives +1/3. The adjustment is one for the device, whichever lens is in use (the
/// maintainer, 2026-12-22): no difference between lenses has been measured.
///
/// It is added to the exposure value the page shows and to the exposure value the settings for
/// another camera are worked out from (``LightMeter/otherCamera(exposureValue:calculator:)``). It
/// never changes the camera's exposure, the meter scale, For This Photo, or any photo or file:
/// ``MeterReading/exposureValue`` stays the camera's own value.
///
/// Honesty: it is not a calibration. One fixed adjustment can be right in the light it was set in
/// and less right in much brighter or dimmer light, so an interface names it "matched to your
/// meter" and claims no accuracy.
///
/// ```swift
/// let match = MeterMatch(thirds: 1)           // +1/3 stop
/// match.adjusted(11.0)                         // 11.333…
/// ```
public struct MeterMatch: Equatable, Hashable, Sendable {
    /// The adjustment's range, in thirds of a stop: −2 to +2 stops (the maintainer, 2026-12-22).
    /// Two stops is the widest difference the evidence in issue #391 reports between two meters
    /// ("up to a stop") with a margin, and thirds are the steps the page's results are given in.
    public static let thirdsRange: ClosedRange<Int> = -6...6

    /// Thirds of a stop in one stop.
    public static let thirdsPerStop = 3

    /// No adjustment: the default, shown as "Off".
    public static let off = MeterMatch(thirds: 0)

    /// The adjustment in thirds of a stop, within ``thirdsRange``.
    public let thirds: Int

    /// Creates an adjustment, moved inside ``thirdsRange`` when it lies outside it, as a value
    /// stored by another version could.
    ///
    /// - Parameter thirds: The adjustment in thirds of a stop; positive makes the reading
    ///   brighter (a higher exposure value).
    public init(thirds: Int) {
        self.thirds = min(max(thirds, Self.thirdsRange.lowerBound), Self.thirdsRange.upperBound)
    }

    /// Whether an adjustment is set, so the page says so beside the reading.
    public var isOn: Bool { thirds != 0 }

    /// The adjustment in stops (EV): −2 to +2.
    public var stops: Double { Double(thirds) / Double(Self.thirdsPerStop) }

    /// An exposure value with the adjustment added.
    ///
    /// - Parameter exposureValue: The Light Meter's exposure value, in EV at ISO 100.
    /// - Returns: The exposure value matched to the person's meter, in EV at ISO 100.
    public func adjusted(_ exposureValue: Double) -> Double {
        exposureValue + stops
    }
}
