import NopeCore
import SwiftUI

/// The words for the drive modes, the self-timer and bursts (issues #39 and #46). The modes' own
/// names are the drive strip's (`DriveWord`).
@MainActor
enum DriveText {
    /// A number of seconds in the system's short form, such as "3s" or "3 Sek.".
    ///
    /// - Parameter seconds: The seconds.
    static func shortSeconds(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.seconds], width: .narrow))
    }

    /// A number of seconds in words, such as "3 seconds", for VoiceOver.
    ///
    /// - Parameter seconds: The seconds.
    static func spokenSeconds(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.seconds], width: .wide))
    }

    /// What the shutter does now, for VoiceOver, or `nil` in single mode with nothing running.
    ///
    /// - Parameter model: The camera model.
    static func shutterValue(_ model: CameraModel) -> Text? {
        let drive = model.drive
        if model.manual.intervalProgress != nil {
            return Text("Interval series running. Press to stop.", bundle: .module, comment: "VoiceOver value of the shutter while an interval series runs: pressing the shutter stops it.")
        }
        if drive.countdown.isRunning {
            return Text("Counting down. Press to cancel.", bundle: .module, comment: "VoiceOver value of the shutter while the self-timer counts down: pressing the shutter cancels the photo.")
        }
        if drive.burstProgress != nil {
            return Text("Taking a burst. Press to stop.", bundle: .module, comment: "VoiceOver value of the shutter while a burst runs: pressing the shutter stops it.")
        }
        if model.bracketing.isRunning {
            return FocusBracketText.shutterRunning
        }
        if model.isBracketOn, let bracket = model.manual.bracket {
            return BracketText.shutterValue(bracket)
        }
        if model.isFocusBracketOn {
            return FocusBracketText.shutterValue(model.bracketing.focus)
        }
        switch drive.mode {
        case .single: return nil
        case .timer(let delay):
            return Text("Self-timer: \(spokenSeconds(delay.seconds))", bundle: .module, comment: "VoiceOver value of the shutter when the self-timer is on. The value is a number of seconds in words, such as 3 seconds, formatted by the system.")
        case .burst:
            return burstValue(model.burstSpeed)
        case .interval:
            return Text("Interval shooting. Press to start the series.", bundle: .module, comment: "VoiceOver value of the shutter in the interval drive mode: one press starts a series of photos at a fixed interval.")
        }
    }

    /// The shutter's VoiceOver value in burst mode: "Burst, fast." or "Burst, slow.".
    ///
    /// - Parameter speed: The burst speed.
    static func burstValue(_ speed: BurstSpeed) -> Text {
        switch speed {
        case .fast:
            Text("Burst, fast.", bundle: .module, comment: "VoiceOver value of the shutter in burst mode at the Fast speed: photos are taken as fast as the camera is ready while the shutter is held.")
        case .slow:
            Text("Burst, slow.", bundle: .module, comment: "VoiceOver value of the shutter in burst mode at the Slow speed: up to 2 photos a second while the shutter is held.")
        }
    }

    /// The shutter's VoiceOver hint in burst mode while nothing runs, or `nil` otherwise.
    ///
    /// - Parameter model: The camera model.
    static func shutterHint(_ model: CameraModel) -> Text? {
        guard model.drive.mode == .burst, !model.astro.isOn, !model.drive.isBusy else { return nil }
        return Text("Double tap for one photo. Double tap and hold for a burst.", bundle: .module, comment: "VoiceOver hint of the shutter in burst mode: a double tap takes one photo; a double tap and hold takes photos until the finger lifts.")
    }

    /// What to announce when a burst ends other than by the person, or `nil`.
    ///
    /// - Parameter result: How the burst ended.
    static func endMessage(_ result: BurstResult) -> String? {
        switch result.end {
        case .stopped, .failed, .countReached:
            // A burst of a chosen count is a Siri or Shortcuts request, which Siri reports.
            nil
        case .limitReached:
            String(localized: "Burst stopped at \(result.saved) photos, the most one burst takes.", bundle: .module, comment: "Announced and shown when a burst stops because it reached its maximum number of photos. The number is that count of photos, such as 50.")
        case .storageFull:
            String(localized: "Burst stopped: storage is full.", bundle: .module, comment: "Announced and shown when a burst stops because the next photo wouldn't fit in the device's free storage.")
        case .cameraStopped:
            String(localized: "Burst stopped: the camera stopped.", bundle: .module, comment: "Announced and shown when a burst stops because the camera was interrupted or switched lenses.")
        case .batteryLow:
            // Only astro runs stop for a low battery (AstroText.endMessage).
            nil
        }
    }
}

extension EnvironmentValues {
    /// The guard of bursts the Apple Watch starts (`WatchBurstGuard`, issue #181), so the burst
    /// card can say when the phone ended one because the watch stayed out of reach (string 168).
    /// `nil` by default, as in the Lock Screen camera and previews; the app sets its watch link's
    /// guard.
    @Entry public var watchBurstGuard: WatchBurstGuard?

    /// Plays a Watch Haptics pattern on the Apple Watch, for Settings (issue #22). `nil` by default,
    /// and where no Apple Watch can be paired, which has no Watch Haptics; the app sets its watch
    /// link's.
    @Entry public var watchHapticTrial: WatchHapticTrial?
}

/// The large countdown number in the middle of the picture while the self-timer, or Astro's start
/// delay, runs: large enough to read from a distance (docs/design/drive.html, "Timer, counting
/// down"). VoiceOver hears each number through an announcement instead (``DriveFeedback``), so it
/// is hidden from assistive technologies. Its backing keeps it legible over a bright picture.
struct CountdownNumber: View {
    /// The drive model.
    let drive: DriveModel

    /// Creates the number.
    ///
    /// - Parameter drive: The drive model.
    init(drive: DriveModel) {
        self.drive = drive
    }

    /// The number, or nothing.
    var body: some View {
        if let remaining = drive.countdown.remainingSeconds {
            Text(remaining, format: .number)
                .nopeCountdownFont()
                .monospacedDigit()
                .foregroundStyle(NopeColor.label)
                .padding(.horizontal, NopeSpace.l)
                .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.large))
                .accessibilityHidden(true)
        }
    }
}

/// A run of Astro's frames, as its card shows it.
struct AstroRun: Equatable {
    /// The frames taken so far.
    let taken: Int

    /// The frames the run takes.
    let frameCount: Int

    /// Whether the run is paused (the camera is interrupted); it continues after the start delay.
    let isPaused: Bool

    /// Each frame's shutter, in seconds, or `nil` before the camera reports one.
    let shutter: Double?

    /// Creates a run.
    ///
    /// - Parameters:
    ///   - taken: The frames taken so far.
    ///   - frameCount: The frames the run takes.
    ///   - isPaused: Whether the run is paused.
    ///   - shutter: Each frame's shutter, in seconds, or `nil`.
    init(taken: Int, frameCount: Int, isPaused: Bool, shutter: Double?) {
        self.taken = taken
        self.frameCount = frameCount
        self.isPaused = isPaused
        self.shutter = shutter
    }

    /// The frame being taken now, counted from 1, never past the last.
    var frameNumber: Int { min(taken + 1, frameCount) }

    /// How much of the run is done, from 0 to 1.
    var fractionDone: Double { Double(taken) / Double(max(frameCount, 1)) }

    /// The exposure time of the frames still to take, in seconds, or `nil` without a shutter.
    /// Like Astro Settings' "Exposure Time in All", it leaves out the time each frame takes to
    /// save, which nothing reports (`AstroEstimate.totalExposureSeconds`).
    var exposureSecondsLeft: Double? {
        shutter.map { $0 * Double(max(frameCount - taken, 0)) }
    }
}

/// What the mode card on the picture's lower edge shows (docs/design/BUILD-SPEC.md, 3.5;
/// docs/design/BURST.md, 5.3): one case per state that has a card. Single has none, and Timer
/// has none while idle: the shutter shows the delay, and the strip names the mode.
///
/// It is plain data worked out from the camera's state (``resolve(mode:countdownRemaining:isCountdownToBurst:burst:endedBurst:burstSpeed:intervalProgress:intervalSettings:endedInterval:isAstroOn:astroRun:astroStartDelay:astroEstimate:endedAstro:showsControls:)``),
/// so which card shows is tested without drawing.
enum ModeCardState: Equatable {
    /// Timer is chosen and nothing runs: "Photo after 3 seconds" over "Press the shutter to
    /// start.". The whole card is the button Timer Settings, which opens the Self-Timer sheet
    /// (issue #225; docs/design/release-1.1-final.md, section 8).
    case timerIdle(SelfTimerDelay)

    /// The self-timer counts down: "Photo in 3s" and Cancel, named Cancel Timer.
    case timerCountdown(remaining: Int)

    /// The self-timer counts down before a burst the Apple Watch started: "Burst in 10s" and
    /// Cancel Timer (`WatchBurstGuard/isCountingDownToBurst`).
    case burstCountdown(remaining: Int)

    /// Astro's start delay counts down before the first frame: "First frame in 8s" and Stop
    /// Frames.
    case astroCountdown(remaining: Int)

    /// Burst is chosen and nothing runs: the speed, what the shutter does, and Start Burst.
    case burstIdle(BurstSpeed)

    /// A burst takes photos: "Photos taken: 12", the measured rate, and "Release to stop" while
    /// the shutter holds it, or Stop Burst.
    case burstRunning(BurstProgress)

    /// A burst took its last photo and the last ones are being saved: "Saving: 9 of 12 photos
    /// saved" and a bar. The shutter is dimmed until they are.
    case burstSaving(saved: Int, taken: Int)

    /// A burst ended: the summary ("12 photos saved", the time and the rate), or why it stopped
    /// by itself (``DriveText/endMessage(_:)``), until the next action.
    case burstEnded(BurstResult)

    /// Interval is chosen and no series runs: "Every 10 seconds, 10 photos", or "Every 10
    /// seconds, for 1 hour, 30 minutes". The whole card is the button Interval Settings. After a
    /// series that missed photos or stopped for the battery or the storage, its second line says
    /// so until the next action (issue #213).
    case intervalIdle(IntervalSettings, ended: IntervalResult?)

    /// An interval series' start delay counts down (issue #213): "Photo in 3s", in place of its
    /// progress, and Stop.
    case intervalCountdown(remaining: Int)

    /// An interval series runs or is paused: the count, or for a series that stops after a time
    /// the count and the time left, a progress bar and Stop.
    case intervalRunning(IntervalProgress)

    /// Astro is on and ready: the frames and the estimate. The whole card is the button Astro
    /// Settings, which opens Interval Shooting with Astro's settings (issue #214). After a run
    /// that ended by itself (finished, or stopped for the storage, the battery or the camera),
    /// its second line says so in place of the estimate until the next action, as the interval
    /// card does (``AstroText/endMessage(_:)``; owner decision, 2026-12-06).
    case astroReady(frameCount: Int, startDelay: SelfTimerDelay, estimate: AstroEstimate?, ended: BurstResult? = nil)

    /// Astro's frames run or are paused: the frame, a progress bar and Stop Frames.
    case astroRunning(AstroRun)

    /// An exposure bracket: idle, counting down, taking, saving or saved (``BracketCardState``).
    case bracket(BracketCardState)

    /// Whether the card shows something that runs, and so stays in clean view: stopping never
    /// depends on bringing the controls back.
    var isRunning: Bool {
        switch self {
        case .timerCountdown, .burstCountdown, .astroCountdown, .burstRunning, .burstSaving, .intervalCountdown,
            .intervalRunning, .astroRunning:
            true
        case .timerIdle, .burstIdle, .burstEnded, .intervalIdle, .astroReady: false
        case .bracket(let bracket): bracket.isRunning
        }
    }

    /// The card for the camera's state, or `nil` for none. A running series or countdown comes
    /// first; an idle card shows only while the controls are shown (not in clean view). In
    /// burst mode: running, saving, ended (until the next action), idle. Single has no card: it
    /// has nothing to say or set (issue #225).
    ///
    /// - Parameters:
    ///   - mode: The drive mode.
    ///   - countdownRemaining: The self-timer's seconds left, or `nil` when it isn't counting.
    ///   - isCountdownToBurst: Whether the countdown is before a burst the Apple Watch started,
    ///     not before a photo.
    ///   - burst: The running burst, or `nil`.
    ///   - endedBurst: A burst whose summary or end message still shows, or `nil`.
    ///   - burstSpeed: The speed a burst on the selected lens uses, for the idle card.
    ///   - intervalProgress: The running interval series, or `nil`.
    ///   - intervalSettings: The next interval series.
    ///   - endedInterval: A series whose end message still shows, or `nil`.
    ///   - isAstroOn: Whether Astro is on.
    ///   - astroRun: Astro's running frames, or `nil`.
    ///   - astroStartDelay: Astro's start delay.
    ///   - astroEstimate: What Astro's next run will take, or `nil`.
    ///   - endedAstro: An astro run whose end message still shows, or `nil`.
    ///   - showsControls: Whether the controls are shown (not clean view).
    /// - Returns: The card, or `nil`.
    static func resolve(
        mode: DriveMode, countdownRemaining: Int?, isCountdownToBurst: Bool = false, burst: BurstProgress?, endedBurst: BurstResult?,
        burstSpeed: BurstSpeed = .fast, intervalProgress: IntervalProgress?,
        intervalSettings: IntervalSettings, endedInterval: IntervalResult? = nil, isAstroOn: Bool, astroRun: AstroRun?,
        astroStartDelay: SelfTimerDelay, astroEstimate: AstroEstimate?, endedAstro: BurstResult? = nil, showsControls: Bool
    ) -> ModeCardState? {
        if let intervalProgress {
            // The series' start delay is the self-timer's countdown (issue #213).
            if let countdownRemaining { return .intervalCountdown(remaining: countdownRemaining) }
            return .intervalRunning(intervalProgress)
        }
        // After a pause, Astro runs its start delay again; the card keeps the run's progress.
        if let astroRun { return .astroRunning(astroRun) }
        if let countdownRemaining {
            if isAstroOn { return .astroCountdown(remaining: countdownRemaining) }
            return isCountdownToBurst ? .burstCountdown(remaining: countdownRemaining) : .timerCountdown(remaining: countdownRemaining)
        }
        if let burst {
            return burst.isSaving ? .burstSaving(saved: burst.saved, taken: burst.taken) : .burstRunning(burst)
        }
        guard showsControls else { return nil }
        if isAstroOn {
            return .astroReady(
                frameCount: astroEstimate?.frameCount ?? 0, startDelay: astroStartDelay, estimate: astroEstimate, ended: endedAstro)
        }
        switch mode {
        case .interval: return .intervalIdle(intervalSettings, ended: endedInterval)
        case .burst: return endedBurst.map { .burstEnded($0) } ?? .burstIdle(burstSpeed)
        case .timer(let delay): return .timerIdle(delay)
        case .single: return nil
        }
    }

    /// Whether a burst's end keeps a card until the next action: a summary, or why it stopped
    /// by itself.
    ///
    /// - Parameter result: How the burst ended.
    @MainActor
    static func showsEnd(_ result: BurstResult) -> Bool {
        result.hasSummary || DriveText.endMessage(result) != nil
    }

    /// The card for the camera model's state, or `nil` (see ``resolve(mode:countdownRemaining:isCountdownToBurst:burst:endedBurst:burstSpeed:intervalProgress:intervalSettings:endedInterval:isAstroOn:astroRun:astroStartDelay:astroEstimate:endedAstro:showsControls:)``).
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - isCountdownToBurst: Whether the self-timer counts down before a burst the Apple Watch
    ///     started (`WatchBurstGuard/isCountingDownToBurst`).
    ///   - endedBurst: A burst whose summary or end message still shows, or `nil`.
    ///   - showsControls: Whether the controls are shown.
    ///   - savedBracket: The card of the last bracket saved, shown until the next action, or `nil`.
    ///   - endedInterval: An interval series whose end message still shows, or `nil`.
    ///   - endedAstro: An astro run whose end message still shows, or `nil`.
    /// - Returns: The card, or `nil`.
    @MainActor
    static func current(
        _ model: CameraModel, isCountdownToBurst: Bool = false, endedBurst: BurstResult?, showsControls: Bool,
        savedBracket: BracketCardState? = nil, endedInterval: IntervalResult? = nil, endedAstro: BurstResult? = nil
    ) -> ModeCardState? {
        // A bracket's card, unless a series runs (a series started by Siri while a bracket is on).
        if model.manual.intervalProgress == nil, model.astro.progress == nil, model.drive.burstProgress == nil,
            let bracket = BracketCardState.current(model, saved: savedBracket, showsControls: showsControls)
        {
            return .bracket(bracket)
        }
        let astro = model.astro
        let estimate = model.astroEstimate
        let run = astro.progress.map {
            AstroRun(taken: $0.taken, frameCount: astro.frameCount, isPaused: astro.isPaused, shutter: estimate?.shutter)
        }
        let ready = resolve(
            mode: model.drive.mode, countdownRemaining: model.drive.countdown.remainingSeconds,
            isCountdownToBurst: isCountdownToBurst, burst: model.drive.burstProgress, endedBurst: endedBurst,
            burstSpeed: model.burstSpeed, intervalProgress: model.manual.intervalProgress,
            intervalSettings: model.manual.interval, endedInterval: endedInterval, isAstroOn: astro.isOn, astroRun: run,
            astroStartDelay: astro.startDelay, astroEstimate: estimate, endedAstro: endedAstro, showsControls: showsControls)
        // The frame count is Astro's own, whether or not the camera can estimate the run yet.
        if case .astroReady(_, let delay, let estimate, let ended) = ready {
            return .astroReady(frameCount: astro.frameCount, startDelay: delay, estimate: estimate, ended: ended)
        }
        return ready
    }
}

/// When an interval series' next photo is due, for the running card's "Next photo in 6s", or that
/// the series is behind schedule.
///
/// `NopeCore` publishes the next photo's start (`IntervalProgress.nextPhotoStart`): one interval
/// after the last photo started, on the monotonic clock, so neither the time a photo takes nor a
/// change of the device's time moves it (issues #106, #123). Until the first photo is taken, and
/// while the series is paused, the card shows no time rather than a guessed one.
struct NextPhotoTiming: Equatable {
    /// When the next photo is due, on the monotonic clock.
    let due: ContinuousClock.Instant

    /// Whether the last photo took longer than the interval, so the next starts at once.
    let isBehindSchedule: Bool

    /// Creates the timing.
    ///
    /// - Parameters:
    ///   - due: When the next photo is due, on the monotonic clock.
    ///   - isBehindSchedule: Whether the last photo took longer than the interval.
    init(due: ContinuousClock.Instant, isBehindSchedule: Bool = false) {
        self.due = due
        self.isBehindSchedule = isBehindSchedule
    }

    /// The timing of a running series, or `nil` before its first photo.
    ///
    /// - Parameter progress: The series' progress.
    init?(_ progress: IntervalProgress) {
        guard let due = progress.nextPhotoStart else { return nil }
        self.init(due: due, isBehindSchedule: progress.isBehindSchedule)
    }

    /// The whole seconds until the next photo, rounded up, or `nil` once it is due (it is being
    /// taken or waits for the camera) or the series is behind schedule.
    ///
    /// - Parameter now: The current moment of the monotonic clock.
    /// - Returns: The seconds left, at least 1, or `nil`.
    func secondsLeft(at now: ContinuousClock.Instant) -> Int? {
        guard !isBehindSchedule else { return nil }
        let left = (due - now) / .seconds(1)
        guard left > 0 else { return nil }
        return Int(left.rounded(.up))
    }
}

/// The mode card's words (docs/design/BUILD-SPEC.md, section 4). Keys the string catalog doesn't
/// have yet carry their English as the default value.
@MainActor
enum ModeCardText {
    /// A duration in the system's narrow form with up to two units, such as "13s" or "5m 20s".
    ///
    /// - Parameter seconds: The duration, in seconds.
    static func shortDuration(_ seconds: Double) -> String {
        Duration.seconds(seconds).formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .narrow, maximumUnitCount: 2, fractionalPart: .hide(rounded: .up)))
    }

    /// A duration in words, such as "10 seconds", for the interval card.
    ///
    /// - Parameter seconds: The duration, in seconds.
    static func spokenDuration(_ seconds: Double) -> String {
        Duration.seconds(seconds).formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .wide, maximumUnitCount: 2, fractionalPart: .hide(rounded: .up)))
    }

    /// "Every 10 seconds, 10 photos", or for a series that stops after a time, "Every 10
    /// seconds, for 1 hour, 30 minutes".
    ///
    /// - Parameter settings: The series.
    static func intervalSummary(_ settings: IntervalSettings) -> String {
        switch settings.stopAfter {
        case .numberOfPhotos:
            String(
                localized: "Every \(spokenDuration(settings.interval)), \(settings.count) photos", bundle: .module,
                comment: "Interval card on the camera, before a series starts: the time between photos, then how many photos the series takes. The first placeholder is a duration formatted by the system, such as \"10 seconds\"; the number is at least 2.")
        case .time:
            String(
                localized: "Every \(spokenDuration(settings.interval)), for \(spokenDuration(settings.duration))", bundle: .module,
                comment: "Interval card on the camera, before a series that stops after a time starts: the time between photos, then how long the series runs. Both placeholders are durations formatted by the system, such as \"10 seconds\" and \"1 hour, 30 minutes\".")
        }
    }

    /// The idle card's second line: why the shutter can't start the series, or `nil`.
    ///
    /// - Parameter settings: The series.
    static func intervalIdleDetail(_ settings: IntervalSettings) -> String? {
        settings.isIntervalShorterThanTime ? nil : intervalNotShorterThanTimeString
    }

    /// "Choose an interval shorter than the time.": the interval isn't shorter than the series'
    /// time (`IntervalBlocker.intervalNotShorterThanTime`).
    static var intervalNotShorterThanTimeString: String {
        String(
            localized: "Choose an interval shorter than the time.", bundle: .module,
            comment: "Shown on the interval card and under the disabled Start button when the series stops after a time that is no longer than the time between photos, so it would take only one photo.")
    }

    /// ``intervalNotShorterThanTimeString`` as text.
    static var intervalNotShorterThanTime: Text {
        Text(verbatim: intervalNotShorterThanTimeString)
    }

    /// The time left of a series that stops after a time, in the system's abbreviated form with
    /// hours and minutes, the minutes rounded up: "1 hr, 12 min", or in words for VoiceOver.
    ///
    /// - Parameters:
    ///   - seconds: The time left, in seconds.
    ///   - width: How the units are written: abbreviated on screen, wide for VoiceOver.
    static func timeLeftDuration(_ seconds: Double, width: Duration.UnitsFormatStyle.UnitWidth = .abbreviated) -> String {
        Duration.seconds(seconds).formatted(
            .units(allowed: [.hours, .minutes], width: width, maximumUnitCount: 2, fractionalPart: .hide(rounded: .up)))
    }

    /// "12 photos taken · 1 hr, 12 min left", or "Paused: 12 photos taken · 1 hr, 12 min left",
    /// for a series that stops after a time. VoiceOver reads the units in full.
    ///
    /// - Parameters:
    ///   - progress: The series' progress.
    ///   - now: The current moment of the monotonic clock.
    static func intervalTimeProgress(_ progress: IntervalProgress, at now: ContinuousClock.Instant) -> Text {
        Text(verbatim: intervalTimeProgressString(progress, at: now))
            .accessibilityLabel(Text(verbatim: intervalTimeProgressString(progress, at: now, width: .wide)))
    }

    /// The words of ``intervalTimeProgress(_:at:)``.
    ///
    /// - Parameters:
    ///   - progress: The series' progress.
    ///   - now: The current moment of the monotonic clock.
    ///   - width: How the units of the time left are written.
    static func intervalTimeProgressString(
        _ progress: IntervalProgress, at now: ContinuousClock.Instant, width: Duration.UnitsFormatStyle.UnitWidth = .abbreviated
    ) -> String {
        let left = timeLeftDuration(progress.secondsLeft(at: now) ?? 0, width: width)
        if progress.missed > 0 { return intervalTimeProgressWithMissed(progress, left: left) }
        if progress.isPaused {
            return String(
                localized: "Paused: \(progress.taken) photos taken · \(left) left", bundle: .module,
                comment: "Interval shooting that stops after a time, paused because the camera is paused (for example by a call) or the app is in the background: it continues when the camera is back, and its time keeps running meanwhile. The number is a count of photos; the placeholder is the time left, such as \"1 hr, 12 min\", formatted by the system.")
        }
        return String(
            localized: "\(progress.taken) photos taken · \(left) left", bundle: .module,
            comment: "Interval shooting progress for a series that stops after a time: how many photos are taken so far, and the time left. The number is a count of photos; the placeholder is the time left, such as \"1 hr, 12 min\", formatted by the system.")
    }

    /// "12 photos taken, 1 missed · 1 hr, 12 min left", or paused: a series that stops after a
    /// time with photos missed (issue #213, the pattern of string 319).
    ///
    /// - Parameters:
    ///   - progress: The series' progress, with photos missed.
    ///   - left: The time left, formatted.
    private static func intervalTimeProgressWithMissed(_ progress: IntervalProgress, left: String) -> String {
        if progress.isPaused {
            return String(
                localized: "Paused: \(progress.taken) photos taken, \(progress.missed) missed · \(left) left", table: "Honesty",
                bundle: .module,
                comment: "Interval card for a series that stops after a time, paused (the camera is paused or the app is in the background), when photos were missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The numbers are the photos taken and the photos missed; the placeholder is the time left, such as \"1 hr, 12 min\", formatted by the system. Must not claim more than the English.")
        }
        return String(
            localized: "\(progress.taken) photos taken, \(progress.missed) missed · \(left) left", table: "Honesty", bundle: .module,
            comment: "Interval card for a series that stops after a time, when photos were missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The numbers are the photos taken and the photos missed; the placeholder is the time left, such as \"1 hr, 12 min\", formatted by the system. Must not claim more than the English.")
    }

    /// "Ends at 9:41 PM", or with the day when the series ends on another day: "Ends at Tue 9:41
    /// PM".
    ///
    /// - Parameters:
    ///   - end: When the series ends.
    ///   - now: The current time.
    static func intervalEnds(at end: Date, now: Date) -> String {
        let format: Date.FormatStyle =
            Calendar.current.isDate(end, inSameDayAs: now)
            ? .dateTime.hour().minute() : .dateTime.weekday(.abbreviated).hour().minute()
        return String(
            localized: "Ends at \(end.formatted(format))", bundle: .module,
            comment: "Interval card on the camera while a series that stops after a time is paused: the time on the clock when it ends, such as 9:41 PM, with the day of the week when it is not today. Formatted by the system.")
    }

    /// "Interval Settings".
    static var intervalSettings: Text {
        Text("Interval Settings", bundle: .module, comment: "Action of the interval pill on the camera: opens the time between photos and the number of photos.")
    }

    /// "3 of 10 photos taken", or "Paused: 3 of 10 photos taken"; with photos missed (issue
    /// #213), "3 of 10 photos taken, 1 missed" (string 319).
    ///
    /// - Parameter progress: The series' progress.
    static func intervalProgress(_ progress: IntervalProgress) -> Text {
        let total = progress.total ?? progress.taken
        if progress.missed > 0 { return intervalProgressWithMissed(progress, total: total) }
        return if progress.isPaused {
            Text("Paused: \(progress.taken) of \(total) photos taken", bundle: .module, comment: "Interval shooting progress while the series is paused because the camera is paused (for example by a call) or the app is in the background: it continues when the camera is back. Both numbers are counts of photos; the second is at least 2.")
        } else {
            Text("\(progress.taken) of \(total) photos taken", bundle: .module, comment: "Interval shooting progress: how many photos of the series are taken so far. Both numbers are counts of photos; the second is at least 2.")
        }
    }

    /// "3 of 10 photos taken, 1 missed", or paused (string 319).
    ///
    /// - Parameters:
    ///   - progress: The series' progress, with photos missed.
    ///   - total: The photos in the series.
    private static func intervalProgressWithMissed(_ progress: IntervalProgress, total: Int) -> Text {
        if progress.isPaused {
            Text(
                "Paused: \(progress.taken) of \(total) photos taken, \(progress.missed) missed", tableName: "Honesty", bundle: .module,
                comment: "Interval card on the camera while a series is paused (the camera is paused or the app is in the background), when photos were missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The first two numbers are the photos taken of the series' photos; the third is the photos missed. Must not claim more than the English.")
        } else {
            Text(
                "\(progress.taken) of \(total) photos taken, \(progress.missed) missed", tableName: "Honesty", bundle: .module,
                comment: "Interval card on the camera while a series runs, when photos were missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The first two numbers are the photos taken of the series' photos; the third is the photos missed. Must not claim more than the English.")
        }
    }

    /// What to say when an interval series ends with photos missed, or stops for the battery or
    /// the storage (strings 320 and 321), or `nil`: a series that finished with none missed, or
    /// that the person, the camera or a failed photo stopped, is reported as before.
    ///
    /// - Parameter result: How the series ended.
    static func intervalEndMessage(_ result: IntervalResult) -> String? {
        switch result.end {
        case .finished where result.missed > 0:
            String(
                localized: "Interval series finished. Photos saved: \(result.taken). Missed: \(result.missed).", table: "Honesty",
                bundle: .module,
                comment: "Interval card and VoiceOver announcement when a series ends with photos missed: cut short by a pause and not taken again because Retake Interrupted Photos is off. The first number is the photos saved, the second the photos missed. Must not claim more than the English.")
        case .finished, .stopped:
            nil
        case .batteryLow:
            String(
                localized: "Interval series stopped: the battery is low. Photos saved: \(result.taken)", table: "Honesty", bundle: .module,
                comment: "Interval card and VoiceOver announcement when a series stops before a photo because the battery is nearly empty and not charging (Stop When Battery Is Low). The number is how many photos were saved. Must not claim more than the English.")
        case .storageFull:
            String(
                localized: "Interval series stopped: storage is full. Photos saved: \(result.taken)", table: "Honesty", bundle: .module,
                comment: "Interval card and VoiceOver announcement when a series stops before a photo that might not fit in the free storage (Check Storage Before Each Photo). The number is how many photos were saved. Must not claim more than the English.")
        }
    }

    /// "Each photo takes longer than the interval": the interval card's second line, in place of
    /// the countdown, while photos take longer than the interval (issue #123). Plain text, not a
    /// warning: the series keeps going.
    static var behindScheduleString: String {
        String(
            localized: "Each photo takes longer than the interval", table: "Honesty", bundle: .module,
            comment: "Interval card on the camera while a series runs: the last photo took longer to take and save than the time between photo starts, so the next photo starts as soon as the camera is ready instead of on schedule. No photo is skipped or taken twice. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }

    /// "Next photo in 6s" (BUILD-SPEC.md, figure drive-interval-running).
    ///
    /// - Parameter seconds: The seconds left.
    static func nextPhoto(in seconds: Int) -> Text {
        Text(
            String(
                localized: "Next photo in %@", defaultValue: "Next photo in \(DriveText.shortSeconds(seconds))",
                bundle: .module,
                comment: "Interval card on the camera while a series runs: the next photo is taken after this many seconds. The value is a short number of seconds, such as 6s, formatted by the system."))
    }

    /// "Astro frames: 20".
    ///
    /// - Parameter frameCount: The frames the run takes.
    static func astroFrames(_ frameCount: Int) -> String {
        String(localized: "Astro frames: \(frameCount)", bundle: .module, comment: "Shown on the camera while the night sky helper is on: how many frames the shutter will take.")
    }

    /// "After 10 seconds · 20 s in all · at most 486 MB", or `nil` before the camera reports a
    /// shutter for the estimate.
    ///
    /// - Parameters:
    ///   - startDelay: Astro's start delay.
    ///   - estimate: What the run will take.
    static func astroSummary(startDelay: SelfTimerDelay, estimate: AstroEstimate?) -> String? {
        guard let estimate, let total = estimate.totalExposureSeconds else { return nil }
        let delay = DriveText.spokenSeconds(startDelay.seconds)
        let inAll = Duration.seconds(total).formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2, fractionalPart: .hide(rounded: .up)))
        let storage = estimate.bytes.formatted(.byteCount(style: .file))
        return String(
            localized: "After \(delay) · \(inAll) in all · at most \(storage)", bundle: .module,
            comment: "Astro card on the camera, before the frames start: the start delay (a duration such as \"10 seconds\"), the total time of all frames (such as \"20 s\"), and the most storage they can use (such as \"486 MB\"). All three values are formatted by the system.")
    }

    /// The Astro card's second line: why the last run ended, while the card keeps it
    /// (``AstroText/endMessage(_:)``, the sentence VoiceOver hears), otherwise the summary
    /// (``astroSummary(startDelay:estimate:)``).
    ///
    /// - Parameters:
    ///   - startDelay: Astro's start delay.
    ///   - estimate: What the next run will take, or `nil`.
    ///   - ended: The run whose end the card shows, or `nil`.
    /// - Returns: The line, or `nil`.
    static func astroDetail(startDelay: SelfTimerDelay, estimate: AstroEstimate?, ended: BurstResult?) -> String? {
        ended.flatMap(AstroText.endMessage) ?? astroSummary(startDelay: startDelay, estimate: estimate)
    }

    /// "First frame in 8s" (figure drive-astro-countdown).
    ///
    /// - Parameter seconds: The seconds left.
    static func firstFrame(in seconds: Int) -> Text {
        Text(
            String(
                localized: "First frame in %@", defaultValue: "First frame in \(DriveText.shortSeconds(seconds))",
                bundle: .module,
                comment: "Astro card on the camera while the start delay counts down: the first frame is taken after this many seconds. The value is a short number of seconds, such as 8s, formatted by the system."))
    }

    /// "Frame 7 of 20", or "Paused: 7 of 20 frames".
    ///
    /// - Parameter run: The run.
    static func astroProgress(_ run: AstroRun) -> Text {
        if run.isPaused {
            Text("Paused: \(run.taken) of \(run.frameCount) frames", bundle: .module, comment: "Shown on the camera while the night sky helper's frames are paused because the camera is paused (for example by a call): they continue, after the start delay, when the camera is back. Both numbers are counts of frames.")
        } else {
            Text("Frame \(run.frameNumber) of \(run.frameCount)", bundle: .module, comment: "Progress of the night sky helper on the camera: which frame is being taken, of how many. Both numbers are counts of frames.")
        }
    }

    /// "13 s left": the exposure time of the frames still to take (figure drive-astro-running).
    ///
    /// - Parameter seconds: The exposure time left, in seconds.
    static func exposureLeft(_ seconds: Double) -> Text {
        Text(
            String(
                localized: "%@ left", defaultValue: "\(shortDuration(seconds)) left", bundle: .module,
                comment: "Astro card on the camera while the frames run: the exposure time of the frames still to take, such as 13s or 5m 20s, formatted by the system. Saving each frame adds time, so this is the least time left."))
    }

    /// "Photo in 3s".
    ///
    /// - Parameter seconds: The seconds left.
    static func photoIn(_ seconds: Int) -> Text {
        Text("Photo in \(DriveText.shortSeconds(seconds))", bundle: .module, comment: "Self-timer progress on the camera: the photo is taken after this many seconds. The value is a short number of seconds, such as 3s, formatted by the system.")
    }

    /// "Burst in 10s": the self-timer's countdown before a burst the Apple Watch started.
    ///
    /// - Parameter seconds: The seconds left.
    static func burstIn(_ seconds: Int) -> String {
        String(
            localized: "Burst in \(DriveText.shortSeconds(seconds))", bundle: .module,
            comment: "Card on the camera while the self-timer counts down before a burst started from the Apple Watch: the burst starts after this many seconds and takes photos until it is stopped. The value is a short number of seconds, such as 10s, formatted by the system.")
    }

    /// "Photos taken: 12".
    ///
    /// - Parameter taken: The photos taken so far.
    static func burstTaken(_ taken: Int) -> Text {
        Text("Photos taken: \(taken)", bundle: .module, comment: "Burst progress on the camera: how many photos of the running burst are taken so far.")
    }

    /// A burst's measured rate, "2.6 a second", with one decimal place.
    ///
    /// - Parameter rate: Photos a second.
    static func burstRate(_ rate: Double) -> String {
        let number = rate.formatted(.number.precision(.fractionLength(1)))
        return String(
            localized: "%@ a second", defaultValue: "\(number) a second", bundle: .module,
            comment: "Burst card on the camera: the rate measured from the photos of this burst, in photos a second, such as 2.6. The value is a number with one decimal place, formatted by the system. It is a measurement, not a promise.")
    }

    /// A burst's time from its first photo to its last, "4.2 seconds".
    ///
    /// - Parameter duration: The time.
    static func burstDuration(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.minutes, .seconds], width: .wide, maximumUnitCount: 2, fractionalPart: .show(length: 1)))
    }

    /// Two parts of a card's detail line, "4.2 seconds · 2.6 a second".
    ///
    /// - Parameters:
    ///   - first: The first part.
    ///   - second: The second part.
    static func joined(_ first: String, _ second: String) -> String {
        String(
            localized: "%@ · %@", defaultValue: "\(first) · \(second)", bundle: .module,
            comment: "Burst card on the camera: two details joined, such as a duration (\"4.2 seconds\") and a measured rate (\"2.6 a second\"), or a rate and \"Release to stop\" or \"Press to stop\".")
    }

    /// The idle card's title: "Fast burst", or "Slow burst: up to 2 a second".
    ///
    /// - Parameter speed: The burst speed.
    static func burstIdleTitle(_ speed: BurstSpeed) -> Text {
        switch speed {
        case .fast:
            Text("Fast burst", bundle: .module, comment: "Burst card on the camera, before a burst: the speed in use. Photos are taken as fast as the camera is ready.")
        case .slow:
            Text("Slow burst: up to \(speed.maximumPhotosPerSecond ?? 2) a second", bundle: .module, comment: "Burst card on the camera, before a burst: the speed in use. The number is the most photos a second, 2; it can be fewer.")
        }
    }

    /// The running card's title: "Photos taken: 12".
    ///
    /// - Parameter progress: The burst's progress.
    static func burstRunningTitle(_ progress: BurstProgress) -> Text {
        burstTaken(progress.taken)
    }

    /// The ended card's title: why the burst stopped by itself, or the photos saved ("12
    /// photos saved").
    ///
    /// - Parameter result: How the burst ended.
    static func burstEndedTitle(_ result: BurstResult) -> String {
        DriveText.endMessage(result) ?? photosSaved(result.saved)
    }

    /// "The burst ended because the watch lost its connection." (string 168): under the summary
    /// of a burst the Apple Watch started and the phone ended when the watch stayed out of reach
    /// (`WatchBurstGuard`, issue #181; docs/design/release-1.1.md, 26.5).
    static var endedByLostLink: String {
        String(localized: "The burst ended because the watch lost its connection.", table: "Honesty", bundle: .module, comment: "Burst card on the phone, under the burst's summary, and announced to VoiceOver: a burst started from the Apple Watch was ended by the phone because the watch stayed out of reach for a few seconds. Every photo taken was saved. Must not claim more than the English.")
    }

    /// "Hold the shutter. A tap takes one photo."
    static var burstIdleDetail: Text {
        Text("Hold the shutter. A tap takes one photo.", bundle: .module, comment: "Burst card on the camera, before a burst: what the shutter does in burst mode.")
    }

    /// "Start Burst".
    static var startBurst: Text {
        Text("Start Burst", bundle: .module, comment: "Button on the burst card, VoiceOver action on the shutter and Voice Control name: starts a burst that runs without holding the shutter.")
    }

    /// "Release to stop".
    static var releaseToStop: String {
        String(localized: "Release to stop", bundle: .module, comment: "Burst card on the camera while the shutter is held: letting go of it ends the burst.")
    }

    /// The running burst's detail: the rate and "Release to stop" while held, or the rate alone,
    /// or `nil` before a rate and without a hold.
    ///
    /// - Parameter progress: The burst's progress.
    static func burstRunningDetail(_ progress: BurstProgress) -> String? {
        let rate = progress.rate.map(burstRate)
        let howToStop: String
        switch progress.start {
        case .held: howToStop = releaseToStop
        case .started, .counted: return rate
        }
        return rate.map { joined($0, howToStop) } ?? howToStop
    }

    /// "Saving: 9 of 12 photos saved".
    ///
    /// - Parameters:
    ///   - saved: The photos saved so far.
    ///   - taken: The photos the burst took.
    static func burstSaving(saved: Int, taken: Int) -> Text {
        Text("Saving: \(saved) of \(taken) photos saved", bundle: .module, comment: "Burst card on the camera after the shutter is let go: the photos still waiting are being saved. Both numbers are counts of photos. The Live Activity has the same sentence.")
    }

    /// "12 photos saved".
    ///
    /// - Parameter saved: The photos saved, at least 2.
    static func photosSaved(_ saved: Int) -> String {
        String(localized: "\(saved) photos saved", bundle: .module, comment: "Burst card on the camera after a burst: how many photos it saved, at least 2.")
    }

    /// The ended card's detail: the time and the rate after a summary or the limit, the photos
    /// saved after the other stops, or `nil`; with ``endedByLostLink`` after them when the phone
    /// ended a watch burst because the watch stayed out of reach (string 168).
    ///
    /// - Parameters:
    ///   - result: How the burst ended.
    ///   - endedByLostLink: Whether the phone ended it for the watch's lost link
    ///     (`WatchBurstGuard.endedByLostLink(_:)`).
    static func burstEndedDetail(_ result: BurstResult, endedByLostLink: Bool) -> String? {
        let detail = burstEndedDetail(result)
        guard endedByLostLink else { return detail }
        return detail.map { "\($0)\n\(Self.endedByLostLink)" } ?? Self.endedByLostLink
    }

    /// The ended card's detail without the watch's line (see
    /// ``burstEndedDetail(_:endedByLostLink:)``).
    ///
    /// - Parameter result: How the burst ended.
    static func burstEndedDetail(_ result: BurstResult) -> String? {
        switch result.end {
        case .stopped, .limitReached:
            return burstTiming(result)
        case .storageFull, .cameraStopped:
            return result.saved > 0 ? photosSaved(result.saved) : nil
        case .countReached, .batteryLow, .failed:
            return nil
        }
    }

    /// A burst's time and rate, "4.2 seconds · 2.6 a second", or the time alone without a
    /// rate; `nil` for fewer than two photos.
    ///
    /// - Parameter result: How the burst ended.
    private static func burstTiming(_ result: BurstResult) -> String? {
        guard result.taken >= 2 else { return nil }
        let duration = burstDuration(result.duration)
        return result.rate.map { joined(duration, burstRate($0)) } ?? duration
    }

    /// "Cancel Timer": the VoiceOver and Voice Control name of Cancel while the self-timer counts
    /// down.
    static var cancelTimer: Text {
        Text("Cancel Timer", bundle: .module, comment: "Button that stops the self-timer without taking a photo.")
    }

    /// "Cancel", the visible word of the button on a countdown's card that has taken no photo
    /// (docs/design/release-1.1-final.md, section 7).
    static var cancel: Text {
        Text(String(localized: "Mode card: Cancel", defaultValue: "Cancel", bundle: .module, comment: "Button on a shooting mode's card while the self-timer counts down before a photo or a burst: stops the countdown; no photo is taken. Its VoiceOver name is Cancel Timer."))
    }

    /// "Stop" (string 440): the visible word of the one button on every running card. VoiceOver
    /// and Voice Control use each mode's own name (decision 96 (a)), with this word as an input
    /// label.
    static var stop: Text {
        // Keyed: "Stop" alone is already the interval sheet's Stop, with its own comment.
        Text(String(localized: "Mode card: Stop", defaultValue: "Stop", bundle: .module, comment: "The one button on a running shooting-mode card. Ends the series; photos already taken are kept."))
    }

    /// "Stop Burst": the VoiceOver and Voice Control name of Stop while a burst runs.
    static var stopBurst: Text {
        Text("Stop Burst", bundle: .module, comment: "Button that stops a running burst. Every photo already taken is saved.")
    }

    /// "Stop Interval" (string 449): the VoiceOver and Voice Control name of Stop while an
    /// interval series runs.
    static var stopInterval: Text {
        Text("Stop Interval", bundle: .module, comment: "VoiceOver and Voice Control name of Stop while an interval series runs.")
    }

    /// "Stop Frames": the VoiceOver and Voice Control name of Stop while Astro's frames run.
    static var stopFrames: Text {
        Text("Stop Frames", bundle: .module, comment: "Button that stops the night sky helper's frames. Every frame already taken is saved.")
    }

    /// The Timer card's title, "Photo after 3 seconds" (string 441).
    ///
    /// - Parameter delay: The self-timer's delay.
    static func photoAfter(_ delay: SelfTimerDelay) -> String {
        String(
            localized: "Photo after \(DriveText.spokenSeconds(delay.seconds))", bundle: .module,
            comment: "What the shutter will do with Timer selected; the placeholder is a duration such as \"3 seconds\", formatted by the system.")
    }

    /// "Press the shutter to start." (string 442), under the Timer card's title.
    static var timerIdleDetail: String {
        String(localized: "Press the shutter to start.", bundle: .module, comment: "Under \"Photo after 3 seconds\" on the Timer card.")
    }

    /// "Timer Settings" (string 443), the Timer card's VoiceOver and Voice Control name.
    static var timerSettings: Text {
        Text("Timer Settings", bundle: .module, comment: "Name of the Timer card's button, which opens the Self-Timer sheet.")
    }
}

/// The selected drive mode's card on the picture's lower edge (docs/design/BUILD-SPEC.md, 3.5;
/// docs/design/release-1.1-final.md, sections 7 and 8): idle, it names what the shutter will do
/// and opens the mode's options; running, it shows progress and one Stop. One card at a time,
/// from ``ModeCardState``.
///
/// - Timer, Interval and Astro, idle: the whole card is one button that opens their settings.
///   Burst's idle card opens the Burst sheet where the lens offers more than one speed, and keeps
///   Start Burst as its own button. Single has no card.
/// - Running: the count, a progress bar where the end is known, and Stop (``ModeCardStopButton``),
///   or Cancel for a countdown that has taken no photo. It stays in clean view until the run
///   ends, so stopping never depends on a gesture; the shutter stops it too.
/// - A burst that stopped by itself says why until the next action: another photo, a new mode,
///   lens or Astro.
struct ModeCards: View {
    /// The camera model.
    let model: CameraModel

    /// Whether the controls are shown (not clean view).
    let showsControls: Bool

    /// Opens Interval Settings, also from Astro's card: Astro's settings are in Interval Shooting
    /// (issue #214).
    let openIntervalSettings: () -> Void

    /// Opens Bracket Settings.
    let openBracketSettings: () -> Void

    /// Opens the Self-Timer sheet (``SelfTimerSheet``), from the Timer card.
    let openTimerOptions: () -> Void

    /// Opens the Burst sheet (``BurstSheet``), from the Burst card where the lens offers more
    /// than one speed.
    let openBurstOptions: () -> Void

    /// A burst whose summary or end message the card shows until the next action.
    @State private var endedBurst: BurstResult?

    /// An interval series whose end message the card shows until the next action (issue #213).
    @State private var endedInterval: IntervalResult?

    /// An astro run whose end message Astro's card shows until the next action (owner decision,
    /// 2026-12-06).
    @State private var endedAstro: BurstResult?

    /// The last bracket saved, whose card shows until the next action.
    @State private var savedBracket: BracketCardState?

    /// The guard of bursts the Apple Watch starts, or `nil` where there is no watch link (the
    /// Lock Screen camera, previews): it says when the phone ended a watch burst for a lost link.
    @Environment(\.watchBurstGuard) private var watchBurstGuard

    /// Creates the cards.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - showsControls: Whether the controls are shown.
    ///   - openIntervalSettings: Opens Interval Settings.
    ///   - openBracketSettings: Opens Bracket Settings.
    ///   - openTimerOptions: Opens the Self-Timer sheet.
    ///   - openBurstOptions: Opens the Burst sheet.
    init(
        model: CameraModel, showsControls: Bool, openIntervalSettings: @escaping () -> Void,
        openBracketSettings: @escaping () -> Void = {}, openTimerOptions: @escaping () -> Void = {},
        openBurstOptions: @escaping () -> Void = {}
    ) {
        self.model = model
        self.showsControls = showsControls
        self.openIntervalSettings = openIntervalSettings
        self.openBracketSettings = openBracketSettings
        self.openTimerOptions = openTimerOptions
        self.openBurstOptions = openBurstOptions
    }

    /// The card for now.
    private var state: ModeCardState? {
        ModeCardState.current(
            model, isCountdownToBurst: watchBurstGuard?.isCountingDownToBurst == true, endedBurst: endedBurst,
            showsControls: showsControls, savedBracket: savedBracket, endedInterval: endedInterval, endedAstro: endedAstro)
    }

    /// The card, or nothing.
    var body: some View {
        // A stack, not a group: a group's modifiers go to each card, so its change handlers
        // would start again with each new card and miss the change that brought it.
        VStack(spacing: 0) {
            if let state { card(for: state) }
        }
        .onChange(of: model.drive.lastBurst) { _, result in
            endedBurst = result.flatMap { ModeCardState.showsEnd($0) ? $0 : nil }
        }
        // A watch burst the phone ended for a lost link keeps its card to say so (string 168),
        // also when it took fewer photos than a summary needs. The guard records it just after
        // the burst ends.
        .onChange(of: watchBurstGuard?.lastEndedBurst) { _, ended in
            if let ended, ended == model.drive.lastBurst { endedBurst = ended }
        }
        // The next action clears a burst's end message.
        .onChange(of: model.drive.mode) { endedBurst = nil }
        .onChange(of: model.selectedLensID) { endedBurst = nil }
        .onChange(of: model.astro.isOn) { endedBurst = nil }
        .onChange(of: model.captureStatus == .capturing) { _, isCapturing in
            if isCapturing, model.drive.burstProgress == nil { endedBurst = nil }
        }
        // A saved bracket's card shows until the next action: another photo, a change to the
        // bracket, the mode, the lens or Astro.
        .onChange(of: model.captureStatus) { _, status in
            savedBracket = BracketCardState.saved(from: status, focusRun: model.bracketing.lastRun)
        }
        .onChange(of: model.manual.bracket) { savedBracket = nil }
        .onChange(of: model.bracketing.focus) { savedBracket = nil }
        .onChange(of: model.bracketing.isFocusOn) { savedBracket = nil }
        .onChange(of: model.drive.mode) { savedBracket = nil }
        .onChange(of: model.selectedLensID) { savedBracket = nil }
        .onChange(of: model.astro.isOn) { savedBracket = nil }
        .bracketFeedback(model)
        // VoiceOver hears once that photos take longer than the interval, when it first applies
        // (docs/design/finish-1.0.md, section 7); the card's line says it while it lasts.
        .onChange(of: model.manual.intervalProgress?.isBehindSchedule == true) { _, isBehind in
            if isBehind { AccessibilityNotification.Announcement(ModeCardText.behindScheduleString).post() }
        }
        // A series that missed photos, or stopped for the battery or the storage, says so on its
        // card until the next action, and VoiceOver hears it once (issue #213).
        .onChange(of: model.manual.lastIntervalResult) { _, result in
            let message = result.flatMap(ModeCardText.intervalEndMessage)
            endedInterval = message == nil ? nil : result
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
        .onChange(of: model.drive.mode) { endedInterval = nil }
        .onChange(of: model.selectedLensID) { endedInterval = nil }
        .onChange(of: model.astro.isOn) { endedInterval = nil }
        .onChange(of: model.manual.interval) { endedInterval = nil }
        // An astro run that ended by itself says so on Astro's card until the next action, as an
        // interval series does (owner decision, 2026-12-06). VoiceOver hears it from
        // ``AstroFeedback``, which announces the same sentence.
        .onChange(of: model.astro.lastRun) { _, result in
            endedAstro = result.flatMap { AstroText.endMessage($0) == nil ? nil : $0 }
        }
        .onChange(of: model.astro.isOn) { endedAstro = nil }
        .onChange(of: model.selectedLensID) { endedAstro = nil }
        .onChange(of: model.astro.frameCount) { endedAstro = nil }
        .onChange(of: model.astro.startDelay) { endedAstro = nil }
        .onChange(of: model.drive.countdown.isRunning) { _, isRunning in
            if isRunning { endedAstro = nil }
        }
    }

    /// One state's card.
    ///
    /// - Parameter state: The state.
    @ViewBuilder private func card(for state: ModeCardState) -> some View {
        switch state {
        case .timerIdle(let delay):
            SettingsCard(
                title: ModeCardText.photoAfter(delay), detail: ModeCardText.timerIdleDetail, name: ModeCardText.timerSettings,
                action: openTimerOptions)
        case .timerCountdown(let remaining):
            ModeCard(title: ModeCardText.photoIn(remaining)) {
                ModeCardCancelButton(title: ModeCardText.cancel, name: ModeCardText.cancelTimer) { send(.drive(.cancelTimer)) }
            }
        case .burstCountdown(let remaining):
            // The watch's Start Burst with a delay: the self-timer counts down, then the burst
            // starts. Cancel ends it before any photo, as on the watch.
            ModeCard(title: Text(verbatim: ModeCardText.burstIn(remaining))) {
                ModeCardCancelButton(title: ModeCardText.cancel, name: ModeCardText.cancelTimer) { send(.drive(.cancelTimer)) }
            }
        case .astroCountdown(let remaining):
            ModeCard(title: ModeCardText.firstFrame(in: remaining)) {
                ModeCardStopButton(name: ModeCardText.stopFrames) { send(.drive(.cancelTimer)) }
            }
        case .burstIdle(let speed):
            // The rest of the card opens the Burst sheet only where there is a speed to choose.
            BurstIdleCard(
                speed: speed, openOptions: model.burstSpeeds.count > 1 ? openBurstOptions : nil,
                startBurst: { send(.drive(.startBurst)) })
        case .burstRunning(let progress):
            // One element for VoiceOver, updated politely: the count, then the rate.
            ModeCard(
                title: ModeCardText.burstRunningTitle(progress),
                detail: ModeCardText.burstRunningDetail(progress).map { Text(verbatim: $0) }
            ) {
                // A held burst ends when the shutter comes up; the others need a button.
                if progress.start != .held {
                    ModeCardStopButton(name: ModeCardText.stopBurst) { send(.drive(.stopBurst)) }
                }
            }
        case .burstSaving(let saved, let taken):
            ModeCard(
                title: ModeCardText.burstSaving(saved: saved, taken: taken), detail: Text?.none,
                fractionDone: Double(saved) / Double(max(taken, 1))
            ) { EmptyView() }
        case .burstEnded(let result):
            // Start Burst stays on the card, so a burst never needs a hold, even before the next
            // action clears the summary (docs/design/BURST.md, 4.2). A watch burst the phone
            // ended for a lost link says so under the summary (string 168).
            ModeCard(
                title: Text(verbatim: ModeCardText.burstEndedTitle(result)),
                detail: ModeCardText.burstEndedDetail(result, endedByLostLink: watchBurstGuard?.endedByLostLink(result) == true)
                    .map { Text(verbatim: $0) }
            ) {
                StartBurstButton { send(.drive(.startBurst)) }
            }
        case .intervalIdle(let settings, let ended):
            SettingsCard(
                title: ModeCardText.intervalSummary(settings),
                detail: ended.flatMap(ModeCardText.intervalEndMessage) ?? ModeCardText.intervalIdleDetail(settings),
                name: ModeCardText.intervalSettings, action: openIntervalSettings)
        case .intervalCountdown(let remaining):
            ModeCard(title: ModeCardText.photoIn(remaining)) {
                ModeCardStopButton(name: ModeCardText.stopInterval) { send(.manual(.stopInterval)) }
            }
        case .intervalRunning(let progress) where progress.isTimed:
            IntervalTimeCard(progress: progress, nextPhoto: NextPhotoTiming(progress), clock: model.clock) {
                ModeCardStopButton(name: ModeCardText.stopInterval) { send(.manual(.stopInterval)) }
            }
        case .intervalRunning(let progress):
            ModeCard(
                title: ModeCardText.intervalProgress(progress),
                detail: progress.isPaused ? nil : NextPhotoTiming(progress).map { NextPhotoDetail(timing: $0, clock: model.clock) },
                fractionDone: progress.fractionDone(at: model.clock.now())
            ) {
                ModeCardStopButton(name: ModeCardText.stopInterval) { send(.manual(.stopInterval)) }
            }
        case .astroReady(let frameCount, let startDelay, let estimate, let ended):
            SettingsCard(
                title: ModeCardText.astroFrames(frameCount),
                detail: ModeCardText.astroDetail(startDelay: startDelay, estimate: estimate, ended: ended),
                name: AstroText.settings, action: openIntervalSettings)
        case .astroRunning(let run):
            ModeCard(
                title: ModeCardText.astroProgress(run),
                detail: run.isPaused ? nil : run.exposureSecondsLeft.map { ModeCardText.exposureLeft($0) },
                fractionDone: run.fractionDone
            ) {
                ModeCardStopButton(name: ModeCardText.stopFrames) { send(.astro(.stop)) }
            }
        case .bracket(let bracket):
            BracketCard(state: bracket, openSettings: openBracketSettings, send: send) { send(.drive(.cancelTimer)) }
        }
    }

    /// Sends an intent to the camera.
    ///
    /// - Parameter intent: The intent.
    private func send(_ intent: CameraIntent) {
        let model = model
        Task { await model.send(intent) }
    }
}

/// The running card of an interval series that stops after a time: the photos taken and the time
/// left, the next photo's time (or, paused, when the series ends), a progress bar by time, and
/// Stop. The time keeps running while the series is paused, so the card counts it down then too.
/// The time left is read from the monotonic clock at each redraw; only the redraws and the end
/// time shown follow the wall clock (issue #106).
struct IntervalTimeCard<Accessory: View>: View {
    /// How often the time left and the bar are redrawn, in seconds: the time is shown in whole
    /// minutes, counted from the series' start.
    static var refreshSeconds: Double { 60 }

    /// The series' progress.
    let progress: IntervalProgress

    /// When the next photo is due, or `nil` before a photo is counted.
    let nextPhoto: NextPhotoTiming?

    /// The camera model's clock.
    let clock: NopeClock

    /// The Stop capsule.
    let accessory: Accessory

    /// Creates the card.
    ///
    /// - Parameters:
    ///   - progress: The series' progress; its `IntervalProgress.deadline` is set.
    ///   - nextPhoto: When the next photo is due, or `nil`.
    ///   - clock: The camera model's clock.
    ///   - accessory: The Stop capsule.
    init(
        progress: IntervalProgress, nextPhoto: NextPhotoTiming?, clock: NopeClock, @ViewBuilder accessory: () -> Accessory
    ) {
        self.progress = progress
        self.nextPhoto = nextPhoto
        self.clock = clock
        self.accessory = accessory()
    }

    /// The card, redrawn each minute of the series.
    var body: some View {
        let start = progress.timeSpan(date: clock.date(), now: clock.now())?.lowerBound ?? .now
        TimelineView(.periodic(from: start, by: Self.refreshSeconds)) { context in
            let now = clock.now()
            ModeCard(
                title: ModeCardText.intervalTimeProgress(progress, at: now),
                detail: IntervalTimeDetail(progress: progress, nextPhoto: nextPhoto, clock: clock),
                fractionDone: progress.fractionDone(at: now)
            ) {
                accessory
            }
        }
    }
}

/// The second line of ``IntervalTimeCard``: "Next photo in 6s" while it runs, "Ends at 9:41 PM"
/// while it is paused.
struct IntervalTimeDetail: View {
    /// The series' progress.
    let progress: IntervalProgress

    /// When the next photo is due, or `nil`.
    let nextPhoto: NextPhotoTiming?

    /// The camera model's clock: the end is shown as a date of its wall clock.
    let clock: NopeClock

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - progress: The series' progress.
    ///   - nextPhoto: When the next photo is due, or `nil`.
    ///   - clock: The camera model's clock.
    init(progress: IntervalProgress, nextPhoto: NextPhotoTiming?, clock: NopeClock) {
        self.progress = progress
        self.nextPhoto = nextPhoto
        self.clock = clock
    }

    /// The line, or nothing.
    var body: some View {
        if progress.isPaused, let end = progress.endDate(clock: clock) {
            Text(verbatim: ModeCardText.intervalEnds(at: end, now: clock.date()))
        } else if !progress.isPaused, let nextPhoto {
            NextPhotoDetail(timing: nextPhoto, clock: clock)
        }
    }
}

/// "Next photo in 6s", counting down each second until the photo is due, or "Each photo takes
/// longer than the interval" while the series is behind schedule (issue #123).
struct NextPhotoDetail: View {
    /// When the next photo is due.
    let timing: NextPhotoTiming

    /// The camera model's clock.
    let clock: NopeClock

    /// Creates the detail.
    ///
    /// - Parameters:
    ///   - timing: When the next photo is due.
    ///   - clock: The camera model's clock.
    init(timing: NextPhotoTiming, clock: NopeClock) {
        self.timing = timing
        self.clock = clock
    }

    /// The seconds left, or nothing once the photo is due; behind schedule, a plain line that says
    /// photos take longer than the interval.
    var body: some View {
        if timing.isBehindSchedule {
            Text(verbatim: ModeCardText.behindScheduleString)
        } else {
            // Redrawn once a second, on the second before the photo is due, and only while a series
            // runs and this card is on screen. The seconds are read from the monotonic clock.
            TimelineView(.periodic(from: clock.date(of: timing.due), by: 1)) { _ in
                if let seconds = timing.secondsLeft(at: clock.now()) {
                    ModeCardText.nextPhoto(in: seconds)
                }
            }
        }
    }
}

/// The measures of a mode card's anatomy (docs/design/release-1.1-final.md, section 7).
enum ModeCardMetrics {
    /// The progress bar's thickness, in points: ``NopeSize/modeCardBar``, 4 (design 7,
    /// "Progress").
    static let barHeight: CGFloat = NopeSize.modeCardBar

    /// The least width of Stop and Cancel, in points: two 44-point targets, 88 (design 7,
    /// "Stop"), so the one button is the same size in every mode.
    static let actionMinWidth: CGFloat = 2 * NopeSize.minTarget
}

/// One mode card (docs/design/release-1.1-final.md, section 7): 16 points of padding on every
/// side; a text column of the title over an optional detail; an accessory (Stop, Cancel or Start
/// Burst) trailing, centered on the text column; and a 4-point progress bar the width of the
/// content, 12 points under it, where the end is known. At accessibility text sizes the text
/// takes the full width, the bar is under it, and the accessory is a full-width button under the
/// bar. `NopeRadius.large`, on `NopeMaterial.backing`, outlined in night mode and with Increase
/// Contrast.
struct ModeCard<Detail: View, Accessory: View>: View {
    /// What the mode does or how far it is.
    let title: Text

    /// A second, smaller line, or `nil`.
    let detail: Detail?

    /// How much is done, from 0 to 1, or `nil` for no progress bar.
    let fractionDone: Double?

    /// The trailing control.
    let accessory: Accessory

    /// The text size: at accessibility sizes the accessory goes under the text.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates a card.
    ///
    /// - Parameters:
    ///   - title: What the mode does or how far it is.
    ///   - detail: A second, smaller line, or `nil`.
    ///   - fractionDone: How much is done, from 0 to 1, or `nil` for no progress bar.
    ///   - accessory: The trailing control.
    init(title: Text, detail: Detail?, fractionDone: Double? = nil, @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.detail = detail
        self.fractionDone = fractionDone
        self.accessory = accessory()
    }

    /// The card.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.s) {
            if dynamicTypeSize.isAccessibilitySize {
                lines
                bar
                accessory
            } else {
                HStack(spacing: NopeSpace.s) {
                    lines
                    accessory
                }
                bar
            }
        }
        .padding(NopeSpace.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ModeCardBackground())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ModeCard")
    }

    /// The text column. Its words change as the mode runs: VoiceOver reads it again on focus
    /// rather than on a timer (design 7, "Accessibility").
    private var lines: some View {
        ModeCardLines(title: title, detail: detail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.updatesFrequently)
    }

    /// The bar, where the end is known.
    @ViewBuilder private var bar: some View {
        if let fractionDone {
            ModeCardBar(fractionDone: fractionDone)
        }
    }
}

/// A running card's progress bar (design 7, "Progress"): 4 points thick, the width of the card's
/// content, the done part in the label color over a track in the secondary label color. It is
/// drawn rather than a `ProgressView`, whose thickness is the system's and can't be set to the
/// design's 4 points. Hidden from VoiceOver: the card's title says the same in words.
struct ModeCardBar: View {
    /// How much is done, from 0 to 1; values outside are clamped.
    let fractionDone: Double

    /// Creates the bar.
    ///
    /// - Parameter fractionDone: How much is done, from 0 to 1.
    init(fractionDone: Double) {
        self.fractionDone = fractionDone
    }

    /// The bar.
    var body: some View {
        GeometryReader { proxy in
            // A stack, so the done part starts on the leading edge in either text direction.
            HStack(spacing: 0) {
                Capsule()
                    .fill(NopeColor.label)
                    .frame(width: proxy.size.width * min(max(fractionDone, 0), 1))
                Spacer(minLength: 0)
            }
            .background(Capsule().fill(CameraColor(NopeColor.labelSecondary).opacity(0.4)))
        }
        .frame(height: ModeCardMetrics.barHeight)
        .accessibilityHidden(true)
    }
}

/// The one Stop of every running card (design 7, "Stop"; decision 96 (a)): 44 points high and at
/// least 88 wide, the stop fill with the dark mark ink and the stop square, and the word "Stop"
/// (string 440). VoiceOver and Voice Control use the mode's own name ("Stop Burst", "Stop
/// Frames", "Stop Bracket", "Stop Interval"), and Voice Control also answers to "Stop". In night
/// mode it is the filled red control with the stop square: shape, not color, marks it.
struct ModeCardStopButton: View {
    /// The mode's own name for the button, for VoiceOver and Voice Control.
    let name: Text

    /// Stops the run.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - name: The mode's own name for it, such as "Stop Burst".
    ///   - action: Stops the run.
    init(name: Text, action: @escaping () -> Void) {
        self.name = name
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            Label {
                ModeCardText.stop
            } icon: {
                Image(systemName: "stop.fill")
            }
            .labelStyle(.titleAndIcon)
        }
        .buttonStyle(ModeCardActionStyle(kind: .stop))
        .accessibilityLabel(name)
        .accessibilityInputLabels([name, ModeCardText.stop])
        // One identifier for every mode's Stop, so a test finds the card's one button whatever
        // the mode's name for it is.
        .accessibilityIdentifier("Stop")
    }
}

/// Cancel on a countdown's card that has taken no photo (design 7, "Cancel"): Stop's place and
/// size, the neutral capsule, and the word "Cancel".
struct ModeCardCancelButton: View {
    /// The visible word.
    let title: Text

    /// The name for VoiceOver and Voice Control, or `nil` to use the visible word.
    let name: Text?

    /// Stops the countdown.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameters:
    ///   - title: The visible word.
    ///   - name: The name for VoiceOver and Voice Control, such as "Cancel Timer", or `nil`.
    ///   - action: Stops the countdown.
    init(title: Text, name: Text? = nil, action: @escaping () -> Void) {
        self.title = title
        self.name = name
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            title
        }
        .buttonStyle(ModeCardActionStyle(kind: .cancel))
        .accessibilityLabel(name ?? title)
        .accessibilityInputLabels(name.map { [$0, title] } ?? [title])
    }
}

/// Start Burst, on Burst's idle and ended cards: a compact capsule, full width under the text at
/// accessibility text sizes.
struct StartBurstButton: View {
    /// Starts a burst.
    let action: () -> Void

    /// The text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the button.
    ///
    /// - Parameter action: Starts a burst.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            ModeCardText.startBurst
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
        }
        .buttonStyle(NopeCapsuleStyle(isCompact: true, idleFill: .tile))
    }
}

/// Burst's idle card (issue #225; design 8, "Burst"): the speed and what the shutter does, and
/// Start Burst as its own button. Where the lens offers more than one speed, the rest of the card
/// is the target that opens the Burst sheet, with the forward mark; with one speed there is no
/// mark and nothing to open.
struct BurstIdleCard: View {
    /// The speed a burst uses now.
    let speed: BurstSpeed

    /// Opens the Burst sheet, or `nil` where the lens offers one speed.
    let openOptions: (() -> Void)?

    /// Starts a burst.
    let startBurst: () -> Void

    /// The text size: at accessibility sizes Start Burst goes under the text.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the card.
    ///
    /// - Parameters:
    ///   - speed: The speed a burst uses now.
    ///   - openOptions: Opens the Burst sheet, or `nil` for none.
    ///   - startBurst: Starts a burst.
    init(speed: BurstSpeed, openOptions: (() -> Void)?, startBurst: @escaping () -> Void) {
        self.speed = speed
        self.openOptions = openOptions
        self.startBurst = startBurst
    }

    /// The card.
    var body: some View {
        if let openOptions {
            VStack(alignment: .leading, spacing: NopeSpace.s) {
                if dynamicTypeSize.isAccessibilitySize {
                    optionsButton(openOptions, showsMark: true)
                    StartBurstButton(action: startBurst)
                } else {
                    HStack(spacing: NopeSpace.s) {
                        optionsButton(openOptions, showsMark: false)
                        StartBurstButton(action: startBurst)
                        // The mark is part of the target, not a second control.
                        Button(action: openOptions) {
                            ModeCardForwardMark()
                        }
                        .buttonStyle(ModeCardButtonStyle())
                        .accessibilityHidden(true)
                    }
                }
            }
            .padding(NopeSpace.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(ModeCardBackground())
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ModeCard")
        } else {
            ModeCard(title: ModeCardText.burstIdleTitle(speed), detail: ModeCardText.burstIdleDetail) {
                StartBurstButton(action: startBurst)
            }
        }
    }

    /// The text column as the button that opens the Burst sheet; at accessibility sizes with the
    /// forward mark on its first line.
    ///
    /// - Parameters:
    ///   - action: Opens the Burst sheet.
    ///   - showsMark: Whether the mark is drawn inside it.
    private func optionsButton(_ action: @escaping () -> Void, showsMark: Bool) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.s) {
                ModeCardLines(title: ModeCardText.burstIdleTitle(speed), detail: ModeCardText.burstIdleDetail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if showsMark { ModeCardForwardMark() }
            }
            .contentShape(.rect)
        }
        .buttonStyle(ModeCardButtonStyle())
        // The card's words are the button's name; the hint says what it opens, as on the
        // selected word (design 8).
        .accessibilityHint(DriveWord.opensSettingsHint)
    }
}

/// The forward mark of an idle card that opens options: where Stop is on a running card
/// (design 7, "Idle").
struct ModeCardForwardMark: View {
    /// Creates the mark. It holds no state.
    init() {}

    /// The mark, hidden from VoiceOver: the card's button says what it opens.
    var body: some View {
        Image(systemName: "chevron.forward")
            .font(NopeFont.status)
            .foregroundStyle(CameraColor(NopeColor.labelSecondary))
            .frame(minWidth: NopeSize.minTarget)
            .accessibilityHidden(true)
    }
}

/// How Stop and Cancel are drawn on a mode card (design 7): a capsule 44 points high and at least
/// 88 wide, in ``NopeFont/status``; full width and ``NopeSize/scrollingRowButton`` (64) high at
/// accessibility text sizes, as the scrolling layout's row buttons.
struct ModeCardActionStyle: ButtonStyle {
    /// Which button.
    enum Kind: Equatable, Sendable {
        /// Stop: the stop fill with the dark mark ink; the night red with black in night mode.
        case stop

        /// Cancel: the neutral capsule of a card's buttons.
        case cancel
    }

    /// Which button.
    let kind: Kind

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// The text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the style.
    ///
    /// - Parameter kind: Which button.
    init(kind: Kind) {
        self.kind = kind
    }

    /// The appearance of the button in a state (``NopeControlAppearance``).
    ///
    /// - Parameters:
    ///   - kind: Which button.
    ///   - isNightMode: Whether night mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: Stop's filled mark (night red in night mode), or the neutral capsule.
    static func appearance(of kind: Kind, isNightMode: Bool, increaseContrast: Bool) -> NopeControlAppearance {
        switch kind {
        case .stop:
            isNightMode ? .filled(isNightMode: true) : .stopFilled
        case .cancel:
            NopeControlAppearance.resolve(
                isSelected: false, idleFill: .tile, isNightMode: isNightMode, increaseContrast: increaseContrast)
        }
    }

    /// The styled button.
    ///
    /// - Parameter configuration: The button's label and press state.
    func makeBody(configuration: Configuration) -> some View {
        let appearance = Self.appearance(of: kind, isNightMode: isNightMode, increaseContrast: contrast == .increased)
        let isLarge = dynamicTypeSize.isAccessibilitySize
        configuration.label
            .font(NopeFont.status)
            .foregroundStyle(appearance.label)
            .lineLimit(isLarge ? nil : 1)
            .multilineTextAlignment(.center)
            .padding(.horizontal, NopeSpace.m)
            .frame(
                minWidth: ModeCardMetrics.actionMinWidth, maxWidth: isLarge ? .infinity : nil,
                minHeight: isLarge ? NopeSize.scrollingRowButton : NopeSize.minTarget)
            .fixedSize(horizontal: !isLarge, vertical: true)
            .modifier(NopeControlBackground(appearance: appearance, shape: Capsule()))
            .contentShape(.hoverEffect, .capsule)
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

extension ModeCard where Detail == Never {
    /// Creates a card with one line.
    ///
    /// - Parameters:
    ///   - title: What the mode does or how far it is.
    ///   - accessory: The trailing control.
    init(title: Text, @ViewBuilder accessory: () -> Accessory) {
        self.init(title: title, detail: nil, accessory: accessory)
    }
}

/// A card's title over its detail, read by VoiceOver as one text.
struct ModeCardLines<Detail: View>: View {
    /// The title.
    let title: Text

    /// The detail, or `nil`.
    let detail: Detail?

    /// Creates the lines.
    ///
    /// - Parameters:
    ///   - title: The title.
    ///   - detail: The detail, or `nil`.
    init(title: Text, detail: Detail?) {
        self.title = title
        self.detail = detail
    }

    /// The lines.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs / 2) {
            title
                .font(NopeFont.status.monospacedDigit())
                .foregroundStyle(NopeColor.label)
            if let detail {
                detail
                    .font(NopeFont.pill.monospacedDigit())
                    .foregroundStyle(CameraColor(NopeColor.labelSecondary))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .multilineTextAlignment(.leading)
        .accessibilityElement(children: .combine)
    }
}

/// An idle card that is one button: Timer Settings, Interval Settings, Astro Settings or Bracket
/// Settings. It shows what the shutter will do, with the mode card's padding and text column, and
/// the forward mark where a running card has Stop (design 7, "Idle"); at accessibility text sizes
/// the lines wrap and the mark stays on the first line (design 8). VoiceOver reads the button's
/// name, then the card's text as its value.
struct SettingsCard: View {
    /// What the shutter will do.
    let title: String

    /// A second line, or `nil`.
    let detail: String?

    /// The button's name: "Interval Settings" or "Astro Settings".
    let name: Text

    /// Opens the settings.
    let action: () -> Void

    /// The text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the card.
    ///
    /// - Parameters:
    ///   - title: What the shutter will do.
    ///   - detail: A second line, or `nil`.
    ///   - name: The button's name.
    ///   - action: Opens the settings.
    init(title: String, detail: String?, name: Text, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.name = name
        self.action = action
    }

    /// The card.
    var body: some View {
        Button(action: action) {
            HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .firstTextBaseline : .center, spacing: NopeSpace.s) {
                ModeCardLines(title: Text(verbatim: title), detail: detail.map { Text(verbatim: $0) })
                    .frame(maxWidth: .infinity, alignment: .leading)
                ModeCardForwardMark()
            }
            .padding(NopeSpace.m)
            .modifier(ModeCardBackground())
            .contentShape(.rect(cornerRadius: NopeRadius.large))
        }
        .buttonStyle(ModeCardButtonStyle())
        .accessibilityLabel(name)
        // The two lines, joined as the language joins a short list ("a, b" in English).
        .accessibilityValue(Text(verbatim: ([title] + (detail.map { [$0] } ?? [])).formatted(.list(type: .and, width: .narrow))))
        .accessibilityInputLabels([name, Text(verbatim: title)])
        .accessibilityIdentifier("ModeCard")
    }
}

/// The press and disabled states of a whole-card button (``NopePressEffect``).
struct ModeCardButtonStyle: ButtonStyle {
    /// Creates the style. It holds no state.
    init() {}

    /// The pressed card.
    ///
    /// - Parameter configuration: The card and its press state.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .hoverEffect(.highlight)
            .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

/// A mode card's background: the backing in a `NopeRadius.large` rectangle, with an outline in
/// night mode (the night outline, as the design draws it) and with Increase Contrast.
struct ModeCardBackground: ViewModifier {
    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Creates the background. It holds no state of its own.
    init() {}

    /// The outline's color, or `nil` for none.
    private var outline: Color? {
        if isNightMode { return NopeColor.nightOutlineUnderMultiply }
        return contrast == .increased ? NopeColor.labelSecondary : nil
    }

    /// The content on its background.
    ///
    /// - Parameter content: The card's content.
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: NopeRadius.large)
        content
            .nopeBackground(.backing, in: shape)
            .overlay {
                if let outline {
                    shape.strokeBorder(outline, lineWidth: NopeSize.outline)
                }
            }
    }
}

/// Feedback for the self-timer and bursts without looking at the screen: a haptic tick and a
/// spoken number each second of the countdown, and spoken start and end of a burst (AGENTS.md,
/// "Taking photos without seeing the screen"). Saved photos are announced by the camera's
/// usual save feedback.
struct DriveFeedback: ViewModifier {
    /// The drive model.
    let drive: DriveModel

    /// The guard of bursts the Apple Watch starts, or `nil`: a burst it ended is announced.
    @Environment(\.watchBurstGuard) private var watchBurstGuard

    /// Creates the feedback.
    ///
    /// - Parameter drive: The drive model.
    init(drive: DriveModel) {
        self.drive = drive
    }

    /// The content with the feedback attached.
    ///
    /// - Parameter content: The camera.
    func body(content: Content) -> some View {
        content
            .sensoryFeedback(NopeHaptic.countdownSecond, trigger: drive.countdown.remainingSeconds) { _, new in new != nil }
            .onChange(of: drive.countdown.remainingSeconds) { _, remaining in
                if let remaining { Self.announce(remaining.formatted()) }
            }
            // One light tap for each photo after the first; the shutter's own haptic marks the
            // first (docs/design/BURST.md, 4.3).
            .sensoryFeedback(NopeHaptic.burstFrame, trigger: drive.burstProgress?.taken) { _, taken in (taken ?? 0) > 1 }
            // Only a burst begun with Start Burst is announced: a held one is marked by the
            // shutter sound and the taps, which speech would lag behind.
            .onChange(of: drive.burstProgress?.start) { _, start in
                if start == .started {
                    Self.announce(String(localized: "Burst started.", bundle: .module, comment: "Announced to VoiceOver when a burst starts."))
                }
            }
            .onChange(of: drive.lastBurst) { _, result in
                if let result, let message = DriveText.endMessage(result) { Self.announce(message) }
            }
            // Once, after the summary: the guard records the burst it ended just after the burst
            // itself ends (string 168).
            .onChange(of: watchBurstGuard?.lastEndedBurst) { _, ended in
                if let ended, ended == drive.lastBurst { Self.announce(ModeCardText.endedByLostLink) }
            }
    }

    /// Posts a VoiceOver announcement.
    ///
    /// - Parameter message: What to say.
    private static func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}

extension View {
    /// Adds the self-timer and burst feedback (``DriveFeedback``).
    ///
    /// - Parameter drive: The drive model.
    func driveFeedback(_ drive: DriveModel) -> some View {
        modifier(DriveFeedback(drive: drive))
    }

    /// Adds what the shutter does in the current drive mode, or with the astro helper on, to
    /// its VoiceOver value.
    ///
    /// - Parameter model: The camera model.
    func shutterDriveValue(_ model: CameraModel) -> some View {
        accessibilityValue(AstroText.shutterValue(model) ?? DriveText.shutterValue(model) ?? Text(verbatim: ""))
            .accessibilityHint(DriveText.shutterHint(model) ?? Text(verbatim: ""))
    }
}
