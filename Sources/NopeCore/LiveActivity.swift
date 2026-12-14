import Foundation

/// What the Live Activity shows on the Lock Screen and in the Dynamic Island while a series or
/// its saving runs (issue #64): counts and status only, never image data, location or metadata
/// (docs/PRIVACY.md, "Live Activity").
///
/// ``LiveActivityCoordinator`` makes one from the camera model and hands it to the app's
/// ``LiveActivityPresenting``, which shows it with ActivityKit. The app and its widget extension
/// use it as the activity's content state, so it is `Codable`. An interface renders
/// ``kind``, ``statusLine``, ``signingLine`` and ``progress``; it holds no rules of its own.
///
/// iOS shows an app's Live Activity only while the app isn't on screen, and the camera stops when
/// the app leaves the foreground, so what people see is mostly a paused series, frames still being
/// saved, or how the run ended.
public struct LiveActivityContent: Codable, Hashable, Sendable {
    /// What runs.
    public enum Kind: String, Codable, Hashable, Sendable, CaseIterable {
        /// An interval series (issue #48).
        case interval
        /// The astro helper's frames, and the countdown before them (issue #60).
        case astro
        /// A burst (issue #46), and the countdown before one the Apple Watch started with a delay
        /// (issue #181).
        case burst
        /// The self-timer and its photo (issue #39).
        case timer
        /// A focus bracket's frames (issue #90). Its start delay shows as the self-timer's.
        case focusBracket
    }

    /// How far the run has got.
    public enum Phase: String, Codable, Hashable, Sendable, CaseIterable {
        /// The countdown before the photo or the first frame runs; ``countdownEnd`` says when it
        /// ends.
        case countingDown
        /// Photos are being taken, which happens only while the app is open.
        case running
        /// The app left during an interval series or astro run, or the camera paused one: it
        /// continues when the app is open and the camera runs again.
        case paused
        /// The app left, so no more photos are taken; the ones taken are being saved.
        case saving
        /// The app left and iOS gave it no more time before every photo was saved; opening the
        /// app lets the save continue.
        case savingPaused
        /// The run ended as planned.
        case finished
        /// The run ended early: stopped, or the camera stopped, or the countdown was cancelled.
        case stopped
        /// A photo couldn't be taken or saved; the app says what went wrong.
        case failed
    }

    /// Whether the saved photos are signed (Content Credentials).
    public enum Signing: String, Codable, Hashable, Sendable, CaseIterable {
        /// Every saved photo is signed.
        case allSigned
        /// At least one saved photo isn't signed, although signing was on or couldn't be offered.
        case notAllSigned
        /// No saved photo is signed, because the person has signing turned off
        /// (``SignatureStatus/UnsignedReason/turnedOff``): the person's choice, not a problem.
        case off
    }

    /// Why an interval series stopped by itself before a photo (issue #213), for its final
    /// line. A series that the person, the camera or a failed photo stopped has none.
    public enum StopReason: String, Codable, Hashable, Sendable, CaseIterable {
        /// The battery was at or below ``AstroModel/stopBatteryLevel`` and not charging
        /// (``IntervalEnd/batteryLow``).
        case batteryLow
        /// The next photo might not have fit in the free storage (``IntervalEnd/storageFull``).
        case storageFull
    }

    /// What runs.
    public var kind: Kind

    /// How far it has got.
    public var phase: Phase

    /// The photos taken so far. For an interval series, only photos taken and saved are
    /// counted, as on the camera screen (``IntervalProgress/taken``).
    public var taken: Int

    /// The photos the run takes, or `nil` when it has no set number (a burst, the self-timer, or
    /// an interval series that stops after a time).
    public var total: Int?

    /// When an interval series that stops after a time started and when it ends, or `nil`. The
    /// system counts down to the end and fills the progress bar by time on screen, so the content
    /// isn't updated for it. The time keeps running while the series is paused
    /// (``IntervalProgress/timeSpan(date:now:)``).
    public var seriesTime: ClosedRange<Date>?

    /// The photos saved so far.
    public var saved: Int

    /// When the countdown ends, while ``phase`` is ``Phase/countingDown``; otherwise `nil`. The
    /// system counts down to it on screen, so the content isn't updated every second.
    public var countdownEnd: Date?

    /// Whether the saved photos are signed, once the run has ended with photos saved; otherwise
    /// `nil`.
    public var signing: Signing?

    /// Whether night mode is on (issue #61), so the activity is red on black too.
    public var isNightMode: Bool

    /// The photos of an interval series missed so far: cut short by a pause while Retake
    /// Interrupted Photos is off (``IntervalProgress/missed``, issue #213). Each keeps its place
    /// in the series, so ``taken`` and ``missed`` together count toward ``total``. 0 for other
    /// runs.
    public var missed: Int

    /// Why an ended interval series stopped by itself, or `nil` (issue #213).
    public var stopReason: StopReason?

    /// Creates content.
    ///
    /// - Parameters:
    ///   - kind: What runs.
    ///   - phase: How far it has got.
    ///   - taken: The photos taken so far.
    ///   - total: The photos the run takes, or `nil`.
    ///   - saved: The photos saved so far.
    ///   - countdownEnd: When the countdown ends, or `nil`.
    ///   - signing: Whether the saved photos are signed, or `nil`.
    ///   - isNightMode: Whether night mode is on.
    ///   - seriesTime: When an interval series that stops after a time started and ends, or
    ///     `nil`.
    ///   - missed: The photos of an interval series missed so far.
    ///   - stopReason: Why an ended interval series stopped by itself, or `nil`.
    public init(
        kind: Kind, phase: Phase, taken: Int = 0, total: Int? = nil, saved: Int = 0, countdownEnd: Date? = nil,
        signing: Signing? = nil, isNightMode: Bool = false, seriesTime: ClosedRange<Date>? = nil, missed: Int = 0,
        stopReason: StopReason? = nil
    ) {
        self.kind = kind
        self.phase = phase
        self.taken = taken
        self.total = total
        self.seriesTime = seriesTime
        self.saved = saved
        self.countdownEnd = countdownEnd
        self.signing = signing
        self.isNightMode = isNightMode
        self.missed = missed
        self.stopReason = stopReason
    }

    /// Reads content. ``missed`` was added in 1.1.0 (issue #213), and content written by 1.0.0 has
    /// none, so a missing count reads as 0 instead of failing: the content state of an activity
    /// started by the earlier version still decodes.
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: `DecodingError` when another value is missing or isn't of its type.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        kind = try values.decode(Kind.self, forKey: .kind)
        phase = try values.decode(Phase.self, forKey: .phase)
        taken = try values.decode(Int.self, forKey: .taken)
        total = try values.decodeIfPresent(Int.self, forKey: .total)
        seriesTime = try values.decodeIfPresent(ClosedRange<Date>.self, forKey: .seriesTime)
        saved = try values.decode(Int.self, forKey: .saved)
        countdownEnd = try values.decodeIfPresent(Date.self, forKey: .countdownEnd)
        signing = try values.decodeIfPresent(Signing.self, forKey: .signing)
        isNightMode = try values.decode(Bool.self, forKey: .isNightMode)
        missed = try values.decodeIfPresent(Int.self, forKey: .missed) ?? 0
        stopReason = try values.decodeIfPresent(StopReason.self, forKey: .stopReason)
    }

    /// Whether the activity offers Stop: for an interval series, astro run or focus bracket that
    /// runs or is paused, because they have photos still to take that Stop would prevent, and
    /// for a focus bracket's start delay (docs/design/device-feedback-1.0.md, section 6). Every
    /// photo already taken is saved either way.
    public var canStop: Bool {
        switch kind {
        case .interval, .astro: phase == .running || phase == .paused
        case .focusBracket: phase == .countingDown || phase == .running || phase == .paused
        case .burst, .timer: false
        }
    }

    /// Whether the run has ended, so the activity shows its final state.
    public var hasEnded: Bool {
        phase == .finished || phase == .stopped || phase == .failed
    }

    /// Whether this content counts other photos than `shown`: taken, saved or, for an interval
    /// series, missed (issue #213). A missed photo is counted while the series is paused, so it
    /// can be the only change.
    ///
    /// - Parameter shown: The content shown now.
    /// - Returns: Whether a count differs.
    func hasOtherCounts(than shown: LiveActivityContent) -> Bool {
        taken != shown.taken || saved != shown.saved || missed != shown.missed
    }

    /// Whether this content can start an activity: a countdown or a run that has just begun. An
    /// activity can only be started while the app is in the foreground (ActivityKit,
    /// `Activity.request`), so it starts when the run starts.
    var startsActivity: Bool {
        phase == .countingDown || phase == .running
    }

    /// How far a run with a set number of photos has got, from 0 to 1, or `nil` for a run without
    /// one or a countdown. A missed photo of an interval series keeps its place, so it counts
    /// toward the progress as on the camera's card (``IntervalProgress/fractionDone(at:)``).
    public var progress: Double? {
        guard let total, total > 0, phase != .countingDown else { return nil }
        return min(Double(taken + missed) / Double(total), 1)
    }

    /// The one number beside the Dynamic Island: the photos taken while they are being taken (and
    /// for an interval series, always), the photos saved once saving has begun, or `nil` during a
    /// countdown (the countdown is shown instead) and after a failure (a warning symbol is shown).
    public var compactCount: Int? {
        switch phase {
        case .countingDown, .failed: nil
        case .running, .paused: taken
        case .saving, .savingPaused, .finished, .stopped: kind == .interval ? taken : saved
        }
    }

    /// Whether the content holds a date iOS draws from: a countdown's end (``countdownEnd``) or a
    /// timed series' time (``seriesTime``), which are worked out again when the device's clock
    /// changes (``LiveActivityCoordinator/clockChanged(_:)``, which since issue #150 sends every
    /// shown content again, for its stale date too).
    public var hasDates: Bool {
        countdownEnd != nil || seriesTime != nil
    }

    /// Whether the activity shows the time left of an interval series that stops after a time,
    /// with a progress bar by time (``seriesTime``): while the series runs or is paused.
    public var showsTimeLeft: Bool {
        seriesTime != nil && (phase == .running || phase == .paused)
    }

    /// The main line of text: what is happening, with the counts. An interval series with
    /// photos missed, or that stopped for the battery or the storage, says so as the camera's
    /// card does (issue #213; docs/design/release-1.1.md, section 44).
    public var statusLine: LiveActivityStatusLine {
        if kind == .interval, let line = intervalEndLine ?? missedLine { return line }
        if seriesTime != nil, let line = timedSeriesLine { return line }
        let total = total ?? taken
        switch phase {
        case .countingDown:
            // A burst counts down only before one the Apple Watch started (issue #181).
            return kind == .astro ? .astroStartsIn : kind == .burst ? .burstIn : .photoIn
        case .running:
            switch kind {
            case .interval: return .photosTaken(taken: taken, total: total)
            case .astro, .focusBracket: return .frame(number: min(taken + 1, total), total: total)
            case .burst: return .burstPhotosTaken(taken)
            case .timer: return .takingPhoto
            }
        case .paused:
            return kind == .astro || kind == .focusBracket
                ? .framesPaused(taken: taken, total: total) : .paused(taken: taken, total: total)
        case .saving:
            return kind == .timer ? .savingPhoto : .saving(saved: saved, taken: taken)
        case .savingPaused:
            return .savingPaused
        case .finished:
            return kind == .interval ? .seriesDone(taken: taken, total: total) : .photosSaved(saved)
        case .stopped:
            return stoppedLine(total: total)
        case .failed:
            return .failed
        }
    }

    /// The final line of an interval series that stopped for the battery or the storage, or
    /// finished with photos missed (strings 320 and 321), or `nil`: other ends read as before.
    private var intervalEndLine: LiveActivityStatusLine? {
        switch phase {
        case .stopped:
            switch stopReason {
            case .batteryLow: .seriesStoppedBatteryLow(saved: taken)
            case .storageFull: .seriesStoppedStorageFull(saved: taken)
            case nil: nil
            }
        case .finished:
            missed > 0 ? .seriesFinishedMissed(saved: taken, missed: missed) : nil
        case .countingDown, .running, .paused, .saving, .savingPaused, .failed:
            nil
        }
    }

    /// The line of an interval series that runs or is paused with photos missed (string 319, and
    /// its form for a series that stops after a time), or `nil` with none missed.
    private var missedLine: LiveActivityStatusLine? {
        guard missed > 0 else { return nil }
        let isTimed = seriesTime != nil
        switch phase {
        case .running:
            return isTimed
                ? .photosTakenMissedTimeLeft(taken: taken, missed: missed)
                : .photosTakenMissed(taken: taken, total: total ?? taken, missed: missed)
        case .paused:
            return isTimed
                ? .pausedMissedTimeLeft(taken: taken, missed: missed)
                : .pausedMissed(taken: taken, total: total ?? taken, missed: missed)
        case .countingDown, .saving, .savingPaused, .finished, .stopped, .failed:
            return nil
        }
    }

    /// The status line of an interval series that stops after a time, or `nil` for a phase it
    /// shares with other runs.
    private var timedSeriesLine: LiveActivityStatusLine? {
        switch phase {
        case .running: .photosTakenTimeLeft(taken)
        case .paused: .pausedTimeLeft(taken)
        case .finished: .seriesDoneAfterTime(taken)
        case .stopped: .seriesStoppedBeforeTime(taken)
        case .countingDown, .saving, .savingPaused, .failed: nil
        }
    }

    /// The status line of a run that ended early.
    ///
    /// - Parameter total: The photos the run was to take.
    /// - Returns: The line.
    private func stoppedLine(total: Int) -> LiveActivityStatusLine {
        switch kind {
        case .interval: .seriesStopped(taken: taken, total: total)
        case .timer: saved > 0 ? .photosSaved(saved) : .noPhotoTaken
        case .astro, .burst: .stoppedPhotosSaved(saved)
        case .focusBracket: .bracketStopped(saved: saved, total: total)
        }
    }

    /// The time added after the next expected change before the content counts as out of date,
    /// in seconds (issue #150; docs/design/release-1.1.md, 21.2). Provisional until device check
    /// 23 (docs/plans/1.1.0.md, section 7).
    public static let staleMarginSeconds: Double = 30

    /// How long content that says photos are being saved stays current after it was sent, in
    /// seconds: each photo saved sends it again, and iOS gives only a short time to finish
    /// (docs/design/release-1.1.md, 21.2).
    public static let savingStaleSeconds: Double = 60

    /// How long content that expects nothing until the app is opened stays current after the app
    /// left the screen, in seconds: a paused series with a set number of photos, and saving
    /// paused. Ten minutes, decided by the owner on 2026-11-29 (docs/plans/1.1.0.md, decision 66):
    /// iOS may end the app meanwhile, and "Open the app to continue" is then no longer true.
    public static let unattendedStaleSeconds: Double = 600

    /// When this content goes out of date, for its stale date (issue #150), or `nil` once the
    /// run has ended. It is always after the next change the content expects
    /// (docs/design/release-1.1.md, 21.2):
    /// - counting down: the countdown's end, plus ``staleMarginSeconds``;
    /// - running (the app is open): one change after the next update, or `nextChange` if that is
    ///   later, plus ``staleMarginSeconds``. A change of the counts alone is sent at most every
    ///   ``LiveActivityCoordinator/minimumUpdateInterval``, and one that comes sooner is skipped
    ///   and not sent again: the next update is then the one with the change after it, which
    ///   comes `changeSeconds` later (a 30-second interval series stayed current only because of
    ///   this);
    /// - saving: ``savingStaleSeconds`` after it was sent;
    /// - paused, a series that stops after a time: the series' end, plus ``staleMarginSeconds``;
    /// - paused otherwise, and saving paused: ``unattendedStaleSeconds`` after the app left the
    ///   screen, or after it was sent while the app is still on screen.
    ///
    /// - Parameters:
    ///   - sentAt: When the content is sent, on the wall clock.
    ///   - nextChange: When the running content next expects a change, such as the next photo of
    ///     an interval series (``CameraModel/liveActivityNextChange(at:)``), or `nil`.
    ///   - changeSeconds: How long from one change of the running content to the next, in
    ///     seconds (``CameraModel/liveActivityChangeSeconds``): an interval series' interval, or
    ///     one frame's exposure and save.
    ///   - leftScreenAt: When the app left the screen, on the wall clock, or `nil` while it is on
    ///     screen.
    /// - Returns: The stale date, or `nil`.
    public func staleDate(sentAt: Date, nextChange: Date?, changeSeconds: Double, leftScreenAt: Date?) -> Date? {
        let margin = Self.staleMarginSeconds
        switch phase {
        case .finished, .stopped, .failed:
            return nil
        case .countingDown:
            return (countdownEnd ?? sentAt).addingTimeInterval(margin)
        case .running:
            let nextUpdate = sentAt.addingTimeInterval(LiveActivityCoordinator.minimumUpdateInterval)
            let afterASkippedChange = nextUpdate.addingTimeInterval(changeSeconds)
            return max(afterASkippedChange, nextChange ?? afterASkippedChange).addingTimeInterval(margin)
        case .saving:
            return sentAt.addingTimeInterval(Self.savingStaleSeconds)
        case .paused:
            if let end = seriesTime?.upperBound { return end.addingTimeInterval(margin) }
            return (leftScreenAt ?? sentAt).addingTimeInterval(Self.unattendedStaleSeconds)
        case .savingPaused:
            return (leftScreenAt ?? sentAt).addingTimeInterval(Self.unattendedStaleSeconds)
        }
    }

    /// The last count the out-of-date activity shows (issue #150; strings 195 to 199), or `nil`
    /// once the run has ended: the one sentence that fits what the activity last knew.
    public var staleCountLine: LiveActivityStaleCountLine? {
        guard !hasEnded else { return nil }
        // A self-timer, or a start delay, that had saved nothing.
        if kind == .timer || phase == .countingDown { return .noPhotoSaved }
        if phase == .saving || phase == .savingPaused { return .photosSaved(saved: saved, taken: taken) }
        switch kind {
        case .interval:
            guard seriesTime == nil, let total else { return .photosTaken(taken) }
            return .photosTakenOf(taken: taken, total: total)
        case .astro, .focusBracket, .timer:
            return .framesTaken(taken: taken, total: total ?? taken)
        case .burst:
            return .photosTaken(taken)
        }
    }

    /// The line about signatures, once the run has ended with photos saved, or `nil`. A missing
    /// signature is never hidden (AGENTS.md, "Honesty").
    public var signingLine: LiveActivitySigningLine? {
        guard hasEnded, let signing else { return nil }
        switch signing {
        case .allSigned: return .signed
        case .notAllSigned: return saved > 1 ? .notAllSigned : .notSigned
        case .off: return .signingOff
        }
    }
}

/// The main line of a Live Activity's text (``LiveActivityContent/statusLine``). Each case says
/// what an interface shows; counts are numbers of photos.
public enum LiveActivityStatusLine: Equatable, Sendable {
    /// "Photo in" followed by the system's countdown to ``LiveActivityContent/countdownEnd``.
    case photoIn
    /// "Astro starts in" followed by the system's countdown.
    case astroStartsIn
    /// "Burst in" followed by the system's countdown: the delay before a burst the Apple Watch
    /// started (issue #181), as the camera's card says it.
    case burstIn
    /// "Taking the photo…": the self-timer's photo is being taken.
    case takingPhoto
    /// "12 of 120 photos taken": an interval series runs.
    case photosTaken(taken: Int, total: Int)
    /// "12 photos taken · 1:12:00 left", the time counted down by the system to the end of
    /// ``LiveActivityContent/seriesTime``: an interval series that stops after a time runs.
    case photosTakenTimeLeft(Int)
    /// "Paused: 12 photos taken · 1:12:00 left. Open the app to continue.": an interval series that
    /// stops after a time is paused, and its time keeps running.
    case pausedTimeLeft(Int)
    /// "Done: 120 photos taken.": an interval series that stops after a time reached its time.
    case seriesDoneAfterTime(Int)
    /// "Stopped: 42 photos taken.": an interval series that stops after a time ended before it.
    case seriesStoppedBeforeTime(Int)
    /// "12 of 120 photos taken, 1 missed": an interval series runs with photos missed (issue #213,
    /// string 319).
    case photosTakenMissed(taken: Int, total: Int, missed: Int)
    /// "12 photos taken, 1 missed · 1:12:00 left": an interval series that stops after a time
    /// runs with photos missed.
    case photosTakenMissedTimeLeft(taken: Int, missed: Int)
    /// "Paused: 42 of 120 photos taken, 1 missed. Open the app to continue.": an interval series
    /// with photos missed is paused.
    case pausedMissed(taken: Int, total: Int, missed: Int)
    /// "Paused: 12 photos taken, 1 missed · 1:12:00 left. Open the app to continue.": an interval
    /// series that stops after a time, with photos missed, is paused.
    case pausedMissedTimeLeft(taken: Int, missed: Int)
    /// "Interval series finished. Photos saved: 9. Missed: 1.": an interval series ended at its
    /// count or its time with photos missed (string 320).
    case seriesFinishedMissed(saved: Int, missed: Int)
    /// "Interval series stopped: the battery is low. Photos saved: 4" (string 321).
    case seriesStoppedBatteryLow(saved: Int)
    /// "Interval series stopped: storage is full. Photos saved: 7" (string 321).
    case seriesStoppedStorageFull(saved: Int)
    /// "Frame 5 of 20": the astro helper takes this frame.
    case frame(number: Int, total: Int)
    /// "Photos taken: 12": a burst runs.
    case burstPhotosTaken(Int)
    /// "Paused: 42 of 120 photos taken. Open the app to continue."
    case paused(taken: Int, total: Int)
    /// "Paused: 4 of 20 frames. Open the app to continue.": an astro run.
    case framesPaused(taken: Int, total: Int)
    /// "Saving: 4 of 7 photos saved."
    case saving(saved: Int, taken: Int)
    /// "Saving the photo…"
    case savingPhoto
    /// "Saving paused. Open the app to finish."
    case savingPaused
    /// "Done: 120 of 120 photos taken."
    case seriesDone(taken: Int, total: Int)
    /// "Stopped: 42 of 120 photos taken."
    case seriesStopped(taken: Int, total: Int)
    /// "Photos saved: 7."
    case photosSaved(Int)
    /// "Stopped. Photos saved: 5."
    case stoppedPhotosSaved(Int)
    /// "Bracket stopped: 4 of 12 photos saved", as the focus bracket's card says it: a focus
    /// bracket ended before its last frame.
    case bracketStopped(saved: Int, total: Int)
    /// "Stopped. No photo taken."
    case noPhotoTaken
    /// "A photo wasn't saved. Open the app for details."
    case failed
}

/// The last count of an out-of-date Live Activity (``LiveActivityContent/staleCountLine``, issue
/// #150), under "May be out of date". Each case says what an interface shows; Honesty wording:
/// it says only what the activity last knew.
public enum LiveActivityStaleCountLine: Equatable, Sendable {
    /// "12 of 120 photos taken when last updated": an interval series with a set number of photos
    /// (string 195).
    case photosTakenOf(taken: Int, total: Int)
    /// "12 photos taken when last updated": an interval series that stops after a time, or a
    /// burst (string 196).
    case photosTaken(Int)
    /// "4 of 20 frames taken when last updated": an astro run or a focus bracket (string 197).
    case framesTaken(taken: Int, total: Int)
    /// "4 of 7 photos saved when last updated": the activity was saving (string 198).
    case photosSaved(saved: Int, taken: Int)
    /// "No photo saved when last updated": a self-timer or a start delay that had saved nothing
    /// (string 199).
    case noPhotoSaved
}

/// The line about signatures (``LiveActivityContent/signingLine``). Honesty wording: it never
/// implies a photo is signed when it isn't.
public enum LiveActivitySigningLine: Equatable, Sendable, CaseIterable {
    /// "Signed.": every saved photo is signed.
    case signed
    /// "Not signed. Open the app for details.": the one saved photo isn't signed.
    case notSigned
    /// "Not every photo is signed. Open the app for details."
    case notAllSigned
    /// "Not signed: signing is off in Settings.": signing is off by the person's choice, so the
    /// line states it without pointing to a problem.
    case signingOff
}

/// How long an ended Live Activity stays on the Lock Screen.
public enum LiveActivityDismissal: Equatable, Sendable {
    /// It goes away now.
    case immediate
    /// It stays until this time, unless the person removes it first.
    case after(Date)
}

/// Shows the Live Activity. The app implements it with ActivityKit, updated from the device only:
/// no push token is ever requested and nothing is sent anywhere (AGENTS.md, "No network");
/// tests pass a fake.
///
/// One activity is shown at a time; ``LiveActivityCoordinator`` decides when it starts, changes
/// and ends.
@MainActor
public protocol LiveActivityPresenting: AnyObject {
    /// Whether the person allows Live Activities for the app, in the Settings app
    /// (ActivityKit, `ActivityAuthorizationInfo.areActivitiesEnabled`).
    var areActivitiesEnabled: Bool { get }

    /// Starts the activity with this content. Called only while the app is in the foreground.
    ///
    /// - Parameters:
    ///   - content: What it shows.
    ///   - staleDate: When it goes out of date if no update comes (issue #150), or `nil` for
    ///     never (``LiveActivityContent/staleDate(sentAt:nextChange:changeSeconds:leftScreenAt:)``). The system
    ///     then tells the views it is stale (ActivityKit, `ActivityContent.staleDate`).
    /// - Returns: Whether the system started it.
    func start(_ content: LiveActivityContent, staleDate: Date?) -> Bool

    /// Changes what the running activity shows.
    ///
    /// - Parameters:
    ///   - content: What it shows now.
    ///   - staleDate: When it goes out of date if no update comes, or `nil` for never.
    func update(_ content: LiveActivityContent, staleDate: Date?)

    /// Ends the running activity, showing its final content until it is dismissed.
    ///
    /// - Parameters:
    ///   - content: What it shows last.
    ///   - dismissal: When it goes away.
    func end(_ content: LiveActivityContent, dismissal: LiveActivityDismissal)
}

/// Asks iOS for a little time to finish saving photos after the app leaves the foreground. The app
/// implements it with `UIApplication.beginBackgroundTask(withName:expirationHandler:)`, which is
/// a limited extension of the app's run time, not a background mode (AGENTS.md, "Battery"); tests
/// pass a fake.
@MainActor
public protocol BackgroundTimeRequesting: AnyObject {
    /// Asks for time to finish. At most one request is open at a time.
    ///
    /// - Parameter onExpiration: Runs on the main actor when the time is about to run out. The
    ///   request is then over; don't call ``endBackgroundTime()`` for it.
    /// - Returns: Whether the system gave the time.
    func beginBackgroundTime(onExpiration: @escaping @MainActor () -> Void) -> Bool

    /// Says the work is done, so the app can be suspended.
    func endBackgroundTime()
}
