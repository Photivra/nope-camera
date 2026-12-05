#if DEBUG
// Debug-only: a simulated hand-off of the settings copy to the Lock Screen camera (issue #134),
// so the UI tests can reach each state of the Settings notice. XCTest can't open the Lock Screen
// camera or make the system's hand-off fail. Compiled only in the Debug configuration.

import Foundation
import NopeCore

/// Replaces the system's hand-off while the app was launched with
/// `-NopeSimulatedHandOff <value>` (design, release-1.1.md, 9.5). With it, a settings change in a
/// UI test runs the hand-off code, which the UI tests otherwise skip; nothing reaches the real
/// Lock Screen camera.
///
/// The values (``Behavior``): `succeeds`, `fails`, `failsOnce`, `tooLarge`, `differs`, `empty`,
/// `damaged`, `noCopy`, `tooLargeNoCopy` and `slow`. Except with `empty`, `damaged`, `noCopy` and
/// `tooLargeNoCopy`, the simulated Lock
/// Screen camera starts with an earlier copy (the settings at launch), as after the app's first
/// hand-off.
@MainActor
final class SimulatedHandOff: LockScreenCopyHandOff {
    /// The launch argument.
    static let argument = "-NopeSimulatedHandOff"

    /// How the simulated hand-off behaves.
    enum Behavior: String {
        /// Every hand-off is read back as sent.
        case succeeds
        /// Every hand-off throws.
        case fails
        /// The first hand-off throws and later ones succeed, for Try Again and the retry on
        /// return to the foreground.
        case failsOnce
        /// Every copy is padded past the system's limit, so nothing is sent.
        case tooLarge
        /// As `tooLarge`, and the Lock Screen camera never had a copy.
        case tooLargeNoCopy
        /// The read-back isn't what was sent.
        case differs
        /// The read-back returns nothing: the Lock Screen camera has no copy.
        case empty
        /// The read-back finds a damaged copy (``LockScreenSettingsCopy/Unreadable``).
        case damaged
        /// Every hand-off throws, and the Lock Screen camera never had a copy.
        case noCopy
        /// The first hand-off throws at once, so the notice shows; each later one takes
        /// ``slowSeconds`` and then succeeds, for the "Trying…" state of Try Again.
        case slow
    }

    /// How long a `slow` hand-off takes, in seconds (design, 9.5: three seconds).
    static let slowSeconds = 3.0

    /// The behavior from the launch arguments, or `nil` without the argument or with an unknown
    /// value.
    static var behavior: Behavior? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else { return nil }
        return Behavior(rawValue: arguments[index + 1])
    }

    /// The status with the simulated hand-off for this launch, or `nil` without the argument.
    /// With `tooLarge`, every copy is padded past the system's limit.
    ///
    /// - Parameter settings: The settings to copy.
    /// - Returns: The status.
    static func status(settings: NopeSettings) -> LockScreenCopyStatus? {
        guard let behavior else { return nil }
        let handOff = SimulatedHandOff(behavior: behavior, earlier: try? settings.makeSnapshot())
        guard behavior == .tooLarge || behavior == .tooLargeNoCopy else {
            return LockScreenCopyStatus(settings: settings, handOff: handOff)
        }
        return LockScreenCopyStatus(handOff: handOff) {
            let real = try settings.makeSnapshot()
            // Random bytes, so the compressed copy is over the limit too.
            let padding = (0..<NopeSettingsSnapshot.appContextLimit).map { _ in UInt8.random(in: 0...255) }
            return NopeSettingsSnapshot(values: real.values + Data(padding))
        }
    }

    /// Tells whether the settings copy changed since the last call, starting from the copy at
    /// launch, so the app's own writes at launch (the astro record, a migration) don't count as a
    /// change in a UI test.
    ///
    /// - Parameter settings: The settings.
    /// - Returns: A check that is `true` when the copy differs from the one it last saw.
    static func settingsChangeFilter(settings: NopeSettings) -> @MainActor () -> Bool {
        var last = try? settings.makeSnapshot()
        return {
            let current = try? settings.makeSnapshot()
            defer { last = current }
            return current != last
        }
    }

    /// The error a failing hand-off throws.
    struct Failure: Error {}

    /// How this hand-off behaves.
    let behavior: Behavior

    /// The copy last sent, which a read-back returns.
    private var stored: NopeSettingsSnapshot?

    /// How many hand-offs were made.
    private var sends = 0

    /// Creates the hand-off.
    ///
    /// - Parameters:
    ///   - behavior: How it behaves.
    ///   - earlier: The copy the simulated Lock Screen camera starts with, ignored with `noCopy` and
    ///     `tooLargeNoCopy`.
    init(behavior: Behavior, earlier: NopeSettingsSnapshot?) {
        self.behavior = behavior
        stored = behavior == .noCopy || behavior == .tooLargeNoCopy ? nil : earlier
    }

    /// Stores the copy, or throws, or waits, by the behavior.
    ///
    /// - Parameter snapshot: The copy.
    /// - Throws: ``Failure`` for `fails`, and for the first hand-off with `failsOnce`.
    func send(_ snapshot: NopeSettingsSnapshot) async throws {
        sends += 1
        switch behavior {
        case .fails, .noCopy: throw Failure()
        case .failsOnce where sends == 1, .slow where sends == 1: throw Failure()
        case .slow: try? await Task.sleep(for: .seconds(Self.slowSeconds))
        default: break
        }
        stored = snapshot
    }

    /// The copy as the behavior reads it back.
    ///
    /// - Returns: The stored copy, another one for `differs`, or `nil` for `empty`.
    /// - Throws: ``LockScreenSettingsCopy/Unreadable`` for `damaged`.
    func readBack() async throws -> NopeSettingsSnapshot? {
        switch behavior {
        case .differs: return NopeSettingsSnapshot(values: Data("another copy".utf8))
        case .empty: return nil
        case .damaged: throw LockScreenSettingsCopy.Unreadable()
        default: return stored
        }
    }
}

/// A settings change signal heard only inside this process, so a UI test with
/// `-NopeSimulatedHandOff` follows its own settings changes without signalling the controls.
struct LocalSettingsChangeSignal: SettingsChangeSignaling {
    /// Signals no one: this process's own changes are followed through `UserDefaults`.
    func post() {}

    /// A stream that never yields.
    ///
    /// - Returns: The stream.
    func changes() -> AsyncStream<Void> {
        AsyncStream { _ in }
    }
}
#endif
