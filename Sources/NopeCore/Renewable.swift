/// Something that can stop working for good once it has failed, such as a Metal command queue, with
/// the rule for replacing it: after a failure a new one is made, at most one each
/// ``shortestInterval``.
///
/// What is done with it may end later and out of order, so each use remembers ``number``. A failure of
/// one that was replaced since says nothing about the one in use, and changes nothing.
///
/// Not thread-safe by itself: its owner keeps it behind a lock.
///
/// ```swift
/// var context = Renewable(makeContext(), at: now)
/// let number = context.number
/// // ... drawing with context.value failed:
/// context.renew(afterFailureOf: number, at: later, makeContext)
/// ```
@_spi(NopeInternals) public struct Renewable<Value> {
    /// The shortest time between two replacements, in seconds. One that fails right after it was made
    /// isn't helped by another, and making one costs more than a frame takes. Chosen, not measured.
    public static var shortestInterval: Double { 1 }

    /// The one in use.
    public private(set) var value: Value
    /// How many were replaced before the one in use.
    public private(set) var number = 0
    /// When the one in use was made, in seconds.
    private var madeAt: Double

    /// Keeps the first one.
    ///
    /// - Parameters:
    ///   - value: The first one.
    ///   - time: The time, in seconds, on a clock that only goes forward.
    public init(_ value: Value, at time: Double) {
        self.value = value
        madeAt = time
    }

    /// Replaces the one in use after it failed, unless it is too new.
    ///
    /// - Parameters:
    ///   - failed: The ``number`` of the one that failed.
    ///   - time: The time, in seconds, on the clock of ``init(_:at:)``.
    ///   - make: Makes another, or gives `nil` when it can't: the one in use then stays, and the next
    ///     failure tries again.
    public mutating func renew(afterFailureOf failed: Int, at time: Double, _ make: () -> Value?) {
        guard failed == number, time - madeAt >= Self.shortestInterval, let new = make() else { return }
        value = new
        number += 1
        madeAt = time
    }
}

extension Renewable: Sendable where Value: Sendable {}
