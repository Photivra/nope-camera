import Foundation

/// A photo the camera has returned that is not saved yet, or whose save just failed: what the
/// Last Photo spot shows between the capture and the result (issue #129; design release-1.1.md,
/// 3.2 to 3.4).
///
/// Stability: stable since 1.2.
///
/// The rule it serves: feedback at capture says a photo was taken; only a confirmed save says it
/// was saved. A pending photo is never in ``SessionPhotos``, so it can't be paged to in the
/// viewer or opened in Photo Details, and nothing about it says "saved". ``CameraModel`` sets it
/// when the camera returns a photo (``CameraModel/pendingPhoto``) and clears it when the save is
/// confirmed; a failed save leaves it ``Phase/notSaved`` until the next capture.
///
/// ``CameraModel/captureStatus`` keeps its documented meaning: an interface that ignores this
/// type still shows a correct, if plainer, saving state.
public struct PendingPhoto: Equatable, Sendable {
    /// Where the photo's save stands.
    public enum Phase: Equatable, Sendable {
        /// The photo's files are being built, checked and added. Show the preview dimmed, with a
        /// ring, read as "Last photo, saving", and not openable.
        case saving

        /// The save failed. Show the preview dimmed with a warning mark, read as "Last photo, not
        /// saved", for exactly as long as the interface shows the failure's message; then the
        /// last saved photo (decision 9).
        case notSaved
    }

    /// How long a save may run before VoiceOver is told "Photo taken. Saving.": 1 second
    /// (decision 11; design 3.3). A quicker save gets only the saved sentence, so the usual photo
    /// has one announcement, as in 1.0.0.
    public static let savingAnnouncementDelay: Duration = .seconds(1)

    /// The photo's number among the photos the camera returned since the model was created,
    /// from 1. Two pending photos with the same preview are told apart by it.
    public let number: Int

    /// The camera's own preview of the photo (``CapturedPhoto/preview``), or `nil` for the
    /// neutral Saving tile: the camera delivered none, the photo is a burst's frame, the app was
    /// in the background, or the save failed the metadata check, which drops it.
    ///
    /// Privacy: memory only, never written anywhere.
    public internal(set) var preview: PhotoThumbnail?

    /// Where the save stands.
    public internal(set) var phase: Phase

    /// Whether a slow save is announced: `false` for a photo of an interval series or an astro
    /// run, which have no per-photo speech (docs/design/BURST.md; design 3.3).
    public let announcesSlowSave: Bool

    /// Whether it stands for an exposure bracket's frames (its newest one), which a slow save
    /// announces in the plural: "Photos taken. Saving." (the owner, 2026-11-29).
    public let isBracket: Bool

    /// Creates a pending photo that is saving.
    ///
    /// - Parameters:
    ///   - number: The photo's number, from 1.
    ///   - preview: The camera's preview, or `nil` for the neutral tile.
    ///   - announcesSlowSave: Whether a save longer than ``savingAnnouncementDelay`` is announced.
    ///   - isBracket: Whether it stands for a bracket's frames.
    public init(number: Int, preview: PhotoThumbnail?, announcesSlowSave: Bool = true, isBracket: Bool = false) {
        self.number = number
        self.isBracket = isBracket
        self.preview = preview
        self.announcesSlowSave = announcesSlowSave
        phase = .saving
    }

    /// Whether VoiceOver should be told "Photo taken. Saving." once the photo has been saving
    /// for a time: it is still saving, its series doesn't forbid per-photo speech, and the time
    /// is at least ``savingAnnouncementDelay``. An interface waits that long from when it first
    /// sees the photo (its ``number``) and asks once, so it is said at most once per photo.
    ///
    /// The model reads no clock for it, so taking a photo reads the clock exactly as in 1.0.0
    /// and the capture timings of Photo Details are unchanged.
    ///
    /// - Parameter elapsed: How long the photo has been saving.
    /// - Returns: Whether to announce it.
    public func announcesSaving(after elapsed: Duration) -> Bool {
        phase == .saving && announcesSlowSave && elapsed >= Self.savingAnnouncementDelay
    }

    /// Marks the save as failed.
    ///
    /// - Parameter dropsPreview: Whether to drop the preview: when the files failed the metadata
    ///   check, nothing of the photo is kept (design 3.2).
    mutating func fail(dropsPreview: Bool) {
        phase = .notSaved
        if dropsPreview { preview = nil }
    }
}

/// When the picture dims to mark an exposure (issue #129; design release-1.1.md, 3.2 and 3.4).
///
/// The camera's own "will capture" moment (``CaptureEvent/exposureStarted``) dims the picture
/// briefly, so the person sees when the photo was really taken. Two rules keep it from flashing:
/// an exposure dims only when at least ``minimumSpacing`` has passed since the last dimming
/// began, so the picture never dims more than twice in any second, under the limit of three
/// flashes a second (WCAG 2.2, success criterion 2.3.1); and nothing dims while a burst runs, at
/// any speed (decision 71), because `docs/design/BURST.md` says nothing blinks for each photo of
/// a burst. Single photos, brackets and series (interval, astro) follow the spacing rule.
@_spi(NopeInternals) public struct CaptureDimming: Equatable, Sendable {
    /// The least time from the start of one dimming to the start of the next: 0.5 seconds
    /// (design 3.2, "never twice within 0.5 s").
    public static let minimumSpacing: Duration = .milliseconds(500)

    /// When the last dimming began, or `nil` before the first.
    public private(set) var lastDimming: ContinuousClock.Instant?

    /// Creates the rule with no dimming yet.
    public init() {}

    /// Whether an exposure dims the picture: never during a burst; otherwise when there was no
    /// dimming before, or the last one began at least ``minimumSpacing`` earlier.
    ///
    /// - Parameters:
    ///   - exposure: When the exposure started.
    ///   - lastDimming: When the last dimming began, or `nil` for none.
    ///   - isBurstRunning: Whether a burst is running.
    /// - Returns: Whether this exposure dims the picture.
    public static func dims(
        exposureAt exposure: ContinuousClock.Instant, lastDimming: ContinuousClock.Instant?, isBurstRunning: Bool
    ) -> Bool {
        guard !isBurstRunning else { return false }
        guard let lastDimming else { return true }
        return exposure - lastDimming >= minimumSpacing
    }

    /// The exposures of a run that dim the picture: the rule of
    /// ``dims(exposureAt:lastDimming:isBurstRunning:)`` applied in order.
    ///
    /// - Parameters:
    ///   - exposures: When each exposure started, in order.
    ///   - isBurstRunning: Whether they are a burst's.
    /// - Returns: The exposures that dim.
    public static func dimmings(
        of exposures: [ContinuousClock.Instant], isBurstRunning: Bool
    ) -> [ContinuousClock.Instant] {
        var rule = CaptureDimming()
        return exposures.filter { rule.exposureStarted(at: $0, isBurstRunning: isBurstRunning) }
    }

    /// Applies the rule to an exposure that just started, and records the dimming if it dims.
    ///
    /// - Parameters:
    ///   - exposure: When the exposure started.
    ///   - isBurstRunning: Whether a burst is running.
    /// - Returns: Whether the picture dims for it.
    public mutating func exposureStarted(at exposure: ContinuousClock.Instant, isBurstRunning: Bool) -> Bool {
        guard Self.dims(exposureAt: exposure, lastDimming: lastDimming, isBurstRunning: isBurstRunning) else {
            return false
        }
        lastDimming = exposure
        return true
    }
}
