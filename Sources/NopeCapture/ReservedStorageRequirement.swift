import Foundation

/// Which devices record ProRes to their own storage only in Pro Video Storage.
///
/// iOS has no value for it. Without the space, an iPhone 18 Pro raises "Capturing ProRes on this device
/// requires Pro Video Storage" as the recording starts, which ends the app (2026-12-29). An iPhone 16 Pro
/// Max has the space too, had none set up and saved ProRes inside (2026-12-29), so having it
/// (`AVProVideoStorage.isSupported`) doesn't show that it is needed. The hardware model decides instead.
enum ReservedStorageRequirement {
    /// The last hardware generation of each family that records ProRes without the space: the number after
    /// the name, as in `iPhone18,1`. The iPhone 18 Pro is `iPhone19`.
    ///
    /// **Assumption** for every model but the iPhone 16 Pro Max (`iPhone17,2`): published reports name the
    /// iPhone 18 Pro models only as needing it.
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
