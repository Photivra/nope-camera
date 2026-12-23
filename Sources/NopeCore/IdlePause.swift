import Foundation

/// The idle pause (issue #179; docs/design/release-1.1.md, 37.2 and 37.3): after a period with no
/// touch, photo, hardware press or watch request, the camera stops to save battery, and the
/// picture's place says so. Any touch, a watch request or a Siri or Shortcuts request resumes it.
///
/// Stability: stable since 1.2.
///
/// The rule only; ``CameraModel`` owns one, tells it about activity and about what blocks a pause,
/// stops and starts the session when it says so, and waits for ``deadline`` with its clock
/// instead of polling (AGENTS.md, "no timers that keep running").
///
/// - **Never paused** during a countdown, a burst, a bracket, a series or a save; while the watch
///   app is in use; while Compare or the Light Meter page is open; and while VoiceOver or Switch
///   Control is running (plan, decision 73). Voice Control doesn't block it (changed by the owner
///   on 2026-12-05): the paused message's button has the Voice Control name "Resume", and iOS
///   gives apps no way to ask whether Voice Control is running. While anything blocks it, the
///   idle time doesn't run: it counts again from the moment the block ends. Keep Screen On
///   blocks it until the screen dims at the Dim After time, and then the camera pauses at once
///   (issue #260, ``update(at:blockers:pausesNow:)``).
/// - **Resuming:** a touch, or the message's button activated another way (Voice Control's
///   "Resume", a keyboard), resumes the camera and does nothing else (the control under it isn't
///   pressed and no photo is taken); a watch, Siri or Shortcuts request resumes it and is then
///   carried out; VoiceOver or Switch Control turned on while paused resumes it.
///
/// ```swift
/// var pause = IdlePause(lastActivity: clock.now(), pauseAfter: .seconds(180))
/// pause.noteActivity(at: clock.now())             // a touch, a photo, a press
/// if pause.update(at: clock.now(), blockers: []) == .pause { await stopForIdle() }
/// let outcome = pause.resume(at: clock.now(), by: .touch)  // outcome.consumesInput == true
/// ```
public struct IdlePause: Equatable, Sendable {
    /// What keeps the camera from pausing.
    public struct Blockers: OptionSet, Equatable, Sendable {
        /// The bits.
        public let rawValue: Int

        /// Creates a set from its bits.
        ///
        /// - Parameter rawValue: The bits.
        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        /// A self-timer countdown.
        public static let countdown = Blockers(rawValue: 1 << 0)
        /// A burst, a bracket, a focus bracket, an interval or astro series.
        public static let series = Blockers(rawValue: 1 << 1)
        /// A photo still being saved or signed.
        public static let saving = Blockers(rawValue: 1 << 2)
        /// The watch app in use.
        public static let watchInUse = Blockers(rawValue: 1 << 3)
        /// Compare open.
        public static let compare = Blockers(rawValue: 1 << 4)
        /// The Light Meter page open.
        public static let lightMeter = Blockers(rawValue: 1 << 5)
        /// VoiceOver or Switch Control running (decision 73). Not Voice Control (changed
        /// 2026-12-05).
        public static let assistiveTechnology = Blockers(rawValue: 1 << 6)
        /// Keep Screen On holding the camera live until the screen dims (issue #260, plan decision
        /// 168 (a); ``KeepScreenOnIdleHold/holdsLive``).
        public static let keepScreenOn = Blockers(rawValue: 1 << 7)
        /// A recording in progress or being saved.
        public static let recording = Blockers(rawValue: 1 << 8)
    }

    /// What resumed a paused camera.
    public enum ResumeCause: Equatable, Sendable {
        /// A touch anywhere on the camera screen, or the paused message's button activated another
        /// way (Voice Control's "Resume", a keyboard). It resumes and does nothing else.
        case touch
        /// A request from the watch.
        case watchRequest
        /// A Siri or Shortcuts request.
        case assistantRequest
        /// VoiceOver or Switch Control turned on.
        case assistiveTechnology
    }

    /// What ``update(at:blockers:pausesNow:)`` asks the model to do.
    public enum Action: Equatable, Sendable {
        /// Nothing changes.
        case none
        /// Stop the session and show the paused message.
        case pause
        /// Start the session again, as when the app comes back from the background.
        case resume
    }

    /// How a resume is carried out.
    public struct ResumeOutcome: Equatable, Sendable {
        /// Whether the camera was paused, so it must start again.
        public let startsCamera: Bool
        /// Whether the input that resumed is used up by the resume: `true` for a touch, which
        /// presses nothing and takes no photo (design 37.3); `false` for a watch, Siri or
        /// Shortcuts request, which is carried out once the camera runs.
        public let consumesInput: Bool

        /// Creates an outcome.
        ///
        /// - Parameters:
        ///   - startsCamera: Whether the camera must start again.
        ///   - consumesInput: Whether the input that resumed is used up.
        init(startsCamera: Bool, consumesInput: Bool) {
            self.startsCamera = startsCamera
            self.consumesInput = consumesInput
        }
    }

    /// The time without activity before this rule pauses the camera: the app's
    /// ``TimingOptions/idlePause`` (decision 211, item A18), except in the UI tests of a Debug
    /// build, which can't wait that long (`CameraPausedView`).
    public let pauseAfter: Duration

    /// The last activity, or the end of the last block, on the monotonic clock.
    public private(set) var lastActivity: ContinuousClock.Instant

    /// Whether the camera is paused for being idle.
    public private(set) var isPaused = false

    /// Creates the rule, with the idle time counted from a moment.
    ///
    /// - Parameters:
    ///   - lastActivity: When the camera screen was last used, usually when it appeared.
    ///   - pauseAfter: The time without activity before the camera pauses, usually the app's
    ///     ``TimingOptions/idlePause``. Required: the package has no default.
    public init(lastActivity: ContinuousClock.Instant, pauseAfter: Duration) {
        self.lastActivity = lastActivity
        self.pauseAfter = pauseAfter
    }

    /// When the camera pauses if nothing happens before then. `nil` while it is paused.
    public var deadline: ContinuousClock.Instant? {
        isPaused ? nil : lastActivity + pauseAfter
    }

    /// Records a touch, a photo, a hardware press or a watch request while the camera runs: the
    /// idle time starts again. While paused, use ``resume(at:by:)`` instead; this does nothing
    /// then, because a hardware press doesn't reach the app while the camera is stopped (design
    /// 37.3) and a touch is a resume.
    ///
    /// - Parameter instant: When it happened.
    public mutating func noteActivity(at instant: ContinuousClock.Instant) {
        guard !isPaused else { return }
        lastActivity = max(lastActivity, instant)
    }

    /// Decides whether the camera pauses or resumes now.
    ///
    /// - While running: ``Action/pause`` when nothing blocks and ``deadline`` has passed; with
    ///   any blocker the idle time restarts from `instant`.
    /// - While paused: ``Action/resume`` when VoiceOver or Switch Control is running (turning one on
    ///   while paused resumes, design 37.3); other blockers can't appear while paused, because
    ///   they start with an action that resumes first.
    ///
    /// - Parameters:
    ///   - instant: Now, on the monotonic clock.
    ///   - blockers: What keeps the camera from pausing now.
    ///   - pausesNow: Whether to pause now without waiting for ``deadline``, when nothing blocks
    ///     it: Keep Screen On's screen has just dimmed (``KeepScreenOnIdleHold/released``).
    ///     `false` by default.
    /// - Returns: What to do.
    public mutating func update(at instant: ContinuousClock.Instant, blockers: Blockers, pausesNow: Bool = false) -> Action {
        if isPaused {
            guard blockers.contains(.assistiveTechnology) else { return .none }
            _ = resume(at: instant, by: .assistiveTechnology)
            return .resume
        }
        guard blockers.isEmpty else {
            lastActivity = max(lastActivity, instant)
            return .none
        }
        guard pausesNow || instant >= lastActivity + pauseAfter else { return .none }
        isPaused = true
        return .pause
    }

    /// Resumes for a touch, a request or an assistive technology, and restarts the idle time.
    ///
    /// - Parameters:
    ///   - instant: Now, on the monotonic clock.
    ///   - cause: What resumed it.
    /// - Returns: Whether the camera must start, and whether the input is used up. When the camera
    ///   wasn't paused, nothing starts and nothing is used up: the input does what it always does.
    public mutating func resume(at instant: ContinuousClock.Instant, by cause: ResumeCause) -> ResumeOutcome {
        let wasPaused = isPaused
        isPaused = false
        lastActivity = max(lastActivity, instant)
        return ResumeOutcome(startsCamera: wasPaused, consumesInput: wasPaused && cause == .touch)
    }
}
