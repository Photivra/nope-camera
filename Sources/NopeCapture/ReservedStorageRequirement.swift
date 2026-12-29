import Foundation
import os

/// Which devices record ProRes to their own storage only in Pro Video Storage.
///
/// iOS has no value for it. Without the space, an iPhone 18 Pro raises "Capturing ProRes on this device
/// requires Pro Video Storage" as the recording starts, which ends the app (2026-12-29). An iPhone 16 Pro
/// Max has the space too, had none set up and saved ProRes inside (2026-12-29), so having it
/// (`AVProVideoStorage.isSupported`) doesn't show that it is needed. The hardware model is the first
/// guess, and iOS's own refusal of a recording corrects it (``Refusals``).
enum ReservedStorageRequirement {
    /// Whether iOS refused a ProRes recording to the device's own storage since the app started.
    ///
    /// The model list is a guess for every model that wasn't tried (issue #438 for iPads). Where it
    /// says a device doesn't need the space and iOS refuses the recording all the same, the refusal is
    /// remembered here, so the device counts as needing it from then on: the camera goes on in a
    /// format that records, and ProRes waits for the space or a drive. Kept in memory only, never
    /// stored or logged.
    final class Refusals: Sendable {
        /// The refusals of this run of the app.
        static let shared = Refusals()

        /// Whether one was noted.
        private let noted = OSAllocatedUnfairLock(initialState: false)

        /// Creates it with nothing refused.
        init() {}

        /// Whether iOS refused a ProRes recording to the device.
        var wasNoted: Bool {
            noted.withLock { $0 }
        }

        /// Remembers that iOS refused a ProRes recording to the device.
        func note() {
            noted.withLock { $0 = true }
        }
    }

    /// Whether this device records ProRes to its own storage only in the space.
    ///
    /// - Parameters:
    ///   - model: The hardware model, such as `iPhone19,2`.
    ///   - refusals: What iOS refused. Defaults to this run's.
    /// - Returns: `true` when the model list says so (``applies(to:)``), or iOS refused a ProRes
    ///   recording to an iPhone. An iPad's refusal changes nothing (the maintainer's decision of
    ///   2026-12-29): the camera says that the recording didn't start and keeps the chosen format,
    ///   since nothing shows that the space is what an iPad is missing (issue #438).
    static func isRequired(on model: String, refusals: Refusals = .shared) -> Bool {
        applies(to: model) || (refusals.wasNoted && !model.hasPrefix("iPad"))
    }

    /// The last hardware generation of each family that records ProRes without the space: the number after
    /// the name, as in `iPhone18,1`. The iPhone 18 Pro is `iPhone19`.
    ///
    /// **Assumption** for every model but the iPhone 16 Pro Max (`iPhone17,2`): published reports name the
    /// iPhone 18 Pro models only as needing it. No iPad was tried (issue #438).
    private static let lastGenerationWithout = ["iPhone": 18, "iPad": 17]

    /// Whether a device records ProRes to its own storage only in the space.
    ///
    /// - Parameter model: The hardware model, such as `iPhone19,2`.
    /// - Returns: `true` for a newer or an unknown model as well: there ProRes then waits for the space or a
    ///   drive, rather than the app ending as a recording starts.
    static func applies(to model: String) -> Bool {
        let family = String(model.prefix { $0.isLetter })
        guard let last = lastGenerationWithout[family],
            let generation = Int(model.dropFirst(family.count).prefix { $0.isNumber })
        else { return true }
        return generation > last
    }

    /// This device's hardware model from `uname`, such as `iPhone19,2`. It is used for the rule only: never
    /// logged, stored or written to a file.
    static var deviceModel: String {
        var info = utsname()
        uname(&info)
        let bytes = Mirror(reflecting: info.machine).children.compactMap { $0.value as? CChar }
            .prefix { $0 != 0 }
            .map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
