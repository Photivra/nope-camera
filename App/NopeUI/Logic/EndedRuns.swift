import NopeCore

// Which ended run a mode card still shows (issue #275). App logic under the coverage gate
// (App/NopeUI/Logic/).

/// The ends the mode cards (``ModeCards``) show until the next action: a burst's summary or why it
/// stopped, a bracket's saved photos, and why an interval series or an astro run ended.
///
/// It is a plain value with the rules for when an end shows and what clears it. The camera screen
/// keeps it (``EndedRunsPresence``), so it lasts when the cards are rebuilt.
@MainActor
struct EndedRuns {
    /// A burst whose summary or end message shows, or `nil`.
    private(set) var burst: BurstResult?

    /// An interval series whose end message shows (issue #213), or `nil`.
    private(set) var interval: IntervalResult?

    /// An astro run whose end message shows on Astro's card (owner decision, 2026-12-06), or `nil`.
    private(set) var astro: BurstResult?

    /// The card of the last bracket saved, or `nil`.
    private(set) var bracket: BracketCardState?

    /// Creates the value with no ended run.
    init() {}

    /// Keeps a burst's end when it has something to say (``ModeCardState/showsEnd(_:)``).
    ///
    /// - Parameter result: How the last burst ended, or `nil` when a new one starts.
    mutating func burstEnded(_ result: BurstResult?) {
        burst = result.flatMap { ModeCardState.showsEnd($0) ? $0 : nil }
    }

    /// Keeps the end of a watch burst the phone ended for a lost link, to say so (string 168),
    /// also when it took fewer photos than a summary needs. The guard records it just after the
    /// burst ends.
    ///
    /// - Parameters:
    ///   - result: The burst the guard ended, or `nil`.
    ///   - lastBurst: The camera's last burst.
    mutating func watchBurstEnded(_ result: BurstResult?, lastBurst: BurstResult?) {
        if let result, result == lastBurst { burst = result }
    }

    /// Keeps an interval series' end when it missed photos or stopped for the battery or the
    /// storage (issue #213).
    ///
    /// - Parameter result: How the last series ended, or `nil` when a new one starts.
    /// - Returns: The message, for VoiceOver to hear once, or `nil`.
    mutating func intervalEnded(_ result: IntervalResult?) -> String? {
        let message = result.flatMap(ModeCardText.intervalEndMessage)
        interval = message == nil ? nil : result
        return message
    }

    /// Keeps an astro run's end when it ended by itself.
    ///
    /// - Parameter result: How the last run ended, or `nil` when a new one starts.
    mutating func astroEnded(_ result: BurstResult?) {
        astro = result.flatMap { AstroText.endMessage($0) == nil ? nil : $0 }
    }

    /// Keeps a bracket that was just saved, and clears it at the next photo.
    ///
    /// - Parameters:
    ///   - status: The capture's status.
    ///   - focusRun: How the last focus bracket ended, or `nil`.
    mutating func captureChanged(to status: CaptureStatus, focusRun: FocusBracketResult?) {
        bracket = BracketCardState.saved(from: status, focusRun: focusRun)
    }

    /// Clears a burst's end when another photo starts.
    ///
    /// - Parameter isBurstPhoto: Whether the photo is one of a running burst's, which keeps it.
    mutating func photoStarted(isBurstPhoto: Bool) {
        if !isBurstPhoto { burst = nil }
    }

    /// Clears what a new drive mode ends. An astro run's end stays: the drive mode isn't Astro's.
    mutating func driveModeChanged() {
        burst = nil
        interval = nil
        bracket = nil
    }

    /// Clears a bracket's end when the bracket changes.
    mutating func bracketChanged() {
        bracket = nil
    }

    /// Clears an interval series' end when the interval's settings change.
    mutating func intervalChanged() {
        interval = nil
    }

    /// Clears an astro run's end when its settings change or its next countdown starts.
    mutating func astroChanged() {
        astro = nil
    }

    /// Clears every end: another lens, Astro turned on or off, or Photo changed to Video or back.
    mutating func clear() {
        self = EndedRuns()
    }
}
