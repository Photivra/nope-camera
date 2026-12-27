import Foundation
import Observation

/// How many of the photos that were waiting together were not saved, for the one message that
/// reports a failure while other photos were still saving (issue #129, step 3; design
/// release-1.1.md, 3.4): "2 of 3 photos were not saved: …".
///
/// Stability: stable since 1.2.
public struct SaveFailureCount: Equatable, Sendable {
    /// How many of the photos were not saved, at least 1.
    public let notSaved: Int

    /// How many photos were waiting together when the first of them failed, at least 2: the one
    /// that failed and those still saving behind it.
    public let total: Int

    /// Creates a count.
    ///
    /// - Parameters:
    ///   - notSaved: How many were not saved.
    ///   - total: How many were waiting together.
    public init(notSaved: Int, total: Int) {
        self.notSaved = notSaved
        self.total = total
    }
}

/// The single photos the camera has returned whose results haven't been reported yet: the queue
/// that lets the next photo be taken while earlier ones save (issue #129, step 3; design
/// release-1.1.md, 3.2 and 3.4).
///
/// Stability: stable since 1.2.
///
/// The rules it keeps:
/// - **Capture order.** Saves run one at a time, in the order the photos were taken, so Photos
///   and the Last Photo viewer keep that order; each result is reported in the same order, and
///   never while the camera is taking the next photo, so ``CameraModel/captureStatus`` reads
///   ``CaptureStatus/capturing`` for as long as a photo is in the camera.
/// - **The limit (decision 10).** At most ``mostSmallPhotos`` photos wait at sizes up to 12 MP,
///   and ``mostLargePhotos`` at larger sizes or once the system has said memory is low: a waiting
///   RAW is tens of megabytes. The shutter is unavailable at the limit, as it is during a save in
///   1.0.0. Device check 12 confirms the numbers.
/// - **One message for a failure.** After a photo fails, no further photo is taken until the
///   photos behind it have their results; then one message reports how many were not saved
///   (``SaveFailureCount``). Each photo that was saved is still reported, once, in order.
///
/// ``CameraModel`` owns it; an interface reads ``photoCount`` for the count on the Last Photo
/// spot. Privacy: the previews it keeps are memory only, and are dropped when the app leaves the
/// foreground (``dropPreviews()``).
@MainActor
@Observable
public final class SaveQueue {
    /// The most photos that may wait at sizes up to 12 MP: 2 (decision 10, set by the design lead
    /// on 2026-11-29 as the conservative default; device check 12).
    public static let mostSmallPhotos = 2

    /// The most photos that may wait at sizes above 12 MP, or once the system has said memory is
    /// low: 1, as in 1.0.0, where the shutter waits for each save (decision 10).
    public static let mostLargePhotos = 1

    /// The largest pixel count that is still a 12 MP photo: under 12.5 million, which states as
    /// 12 MP when rounded to whole megapixels as cameras state them. The sensor's 12 MP readout,
    /// 4032 × 3024, is 12.19 million pixels; the next size, 24 MP (5712 × 4284), is larger.
    public static let largestSmallPhotoPixelCount = 12_499_999

    /// A photo waiting for its save or for its result to be reported.
    struct Entry: Equatable {
        /// The entry's place in the queue, counted from 1 since the queue was made.
        let ticket: Int

        /// The photo's size, or `nil` for a press whose photo the camera never returned (it waits
        /// only to report its failure in order).
        let dimensions: PhotoDimensions?

        /// The photo as the Last Photo spot shows it while it saves, or `nil` for none.
        var pending: PendingPhoto?

        /// Whether its save has finished, so the next photo's save may start.
        var isSaveFinished: Bool

        /// Creates an entry.
        ///
        /// - Parameters:
        ///   - ticket: The entry's place in the queue.
        ///   - dimensions: The photo's size, or `nil` for a press whose photo the camera never returned.
        ///   - pending: The photo as the Last Photo spot shows it while it saves, or `nil`.
        ///   - isSaveFinished: Whether its save has finished.
        init(ticket: Int, dimensions: PhotoDimensions?, pending: PendingPhoto? = nil, isSaveFinished: Bool) {
            self.ticket = ticket
            self.dimensions = dimensions
            self.pending = pending
            self.isSaveFinished = isSaveFinished
        }
    }

    /// A failure held back until the photos waiting with it have their results.
    struct HeldFailure: Equatable {
        /// The first failure's error, in capture order: the message's reason.
        let firstError: CaptureError

        /// How many photos were waiting when the first failure was reported.
        let total: Int

        /// How many of them were not saved so far.
        var notSaved: Int

        /// The newest photo that was not saved, marked as such, which the spot shows while the
        /// message does; `nil` when none was returned by the camera.
        var newestNotSaved: PendingPhoto?

        /// Creates a held failure.
        ///
        /// - Parameters:
        ///   - firstError: The first failure's error, in capture order.
        ///   - total: How many photos were waiting when the first failure was reported.
        ///   - notSaved: How many of them were not saved so far.
        ///   - newestNotSaved: The newest photo that was not saved, or `nil`.
        init(firstError: CaptureError, total: Int, notSaved: Int, newestNotSaved: PendingPhoto? = nil) {
            self.firstError = firstError
            self.total = total
            self.notSaved = notSaved
            self.newestNotSaved = newestNotSaved
        }
    }

    /// The photos waiting, oldest first.
    private(set) var entries: [Entry] = []

    /// The failure held back, or `nil`.
    private(set) var heldFailure: HeldFailure?

    /// Whether the system has said memory is low during this visit: the limit is
    /// ``mostLargePhotos`` until the app next leaves the foreground ("fewer whenever the system
    /// reports memory pressure", decision 10).
    public private(set) var isMemoryLow = false

    /// Whether the camera is taking a photo: results wait until it has returned it. The model
    /// sets it from ``CameraModel/captureStatus``.
    @ObservationIgnored var isCameraBusy = false {
        didSet { resumeReporter() }
    }

    /// The last ticket given.
    @ObservationIgnored private var lastTicket = 0

    /// The saves waiting for their turn, by ticket.
    @ObservationIgnored private var saveWaiters: [Int: CheckedContinuation<Void, Never>] = [:]

    /// The results waiting for their turn to be reported, by ticket.
    @ObservationIgnored private var reportWaiters: [Int: CheckedContinuation<Void, Never>] = [:]

    /// The failed photos waiting for the one message that reports them.
    @ObservationIgnored private var failureWaiters: [CheckedContinuation<Void, Never>] = []

    /// Creates an empty queue.
    public init() {}

    /// How many photos the camera returned that are still saving, as far as the person has been
    /// told: their result isn't reported yet. The Last Photo spot shows the count from 2
    /// (design string 10). A press whose photo was never returned isn't counted.
    public var photoCount: Int {
        entries.count(where: { $0.dimensions != nil })
    }

    /// Whether nothing waits.
    public var isEmpty: Bool {
        entries.isEmpty
    }

    /// Whether a failure is held back, so no photo may be taken until it is reported.
    public var holdsFailure: Bool {
        heldFailure != nil
    }

    /// Whether a photo of this size counts as larger than 12 MP.
    ///
    /// - Parameter dimensions: The size.
    /// - Returns: Whether it is above ``largestSmallPhotoPixelCount``.
    static func isLarge(_ dimensions: PhotoDimensions) -> Bool {
        dimensions.pixelCount > largestSmallPhotoPixelCount
    }

    /// The most photos that may wait now: ``mostLargePhotos`` when memory is low, a waiting photo
    /// is larger than 12 MP, or the next one will be; otherwise ``mostSmallPhotos``.
    ///
    /// - Parameter nextPhotoSize: The size the next photo will have, or `nil` when the lens
    ///   doesn't say: the waiting photos' sizes decide then.
    /// - Returns: The limit.
    public func limit(nextPhotoSize: PhotoDimensions?) -> Int {
        if isMemoryLow { return Self.mostLargePhotos }
        let sizes = entries.compactMap(\.dimensions) + [nextPhotoSize].compactMap { $0 }
        return sizes.contains(where: Self.isLarge) ? Self.mostLargePhotos : Self.mostSmallPhotos
    }

    /// Whether a press whose photo the camera never returned waits to report its failure in
    /// order. No photo is taken until it has: after a failure the shutter stays unavailable until
    /// the photos still waiting have their results (design release-1.1.md, 3.4).
    public var holdsFailedPress: Bool {
        entries.contains { $0.dimensions == nil }
    }

    /// Whether another photo may be taken now: fewer photos wait than the limit, no failure is
    /// held back, and no failed press waits to be reported.
    ///
    /// - Parameter nextPhotoSize: The size the next photo will have, or `nil` when unknown.
    /// - Returns: Whether there is room.
    public func hasRoom(nextPhotoSize: PhotoDimensions?) -> Bool {
        !holdsFailure && !holdsFailedPress && photoCount < limit(nextPhotoSize: nextPhotoSize)
    }

    /// Whether the photo with this number waits in the queue.
    ///
    /// - Parameter number: A ``PendingPhoto/number``.
    /// - Returns: Whether it waits.
    func contains(number: Int) -> Bool {
        entries.contains { $0.pending?.number == number }
    }

    /// Adds a photo the camera returned, or a press whose photo it didn't return, at the end.
    ///
    /// - Parameters:
    ///   - dimensions: The photo's size, or `nil` for a press with no photo.
    ///   - pending: The photo as the spot shows it, or `nil`.
    /// - Returns: The entry's ticket, for the calls that follow.
    func enqueue(dimensions: PhotoDimensions?, pending: PendingPhoto?) -> Int {
        lastTicket += 1
        entries.append(Entry(ticket: lastTicket, dimensions: dimensions, pending: pending, isSaveFinished: dimensions == nil))
        return lastTicket
    }

    /// Waits until the entry's save may start: every earlier save has finished.
    ///
    /// - Parameter ticket: The entry's ticket.
    func waitForTurnToSave(_ ticket: Int) async {
        guard nextToSave != ticket else { return }
        await withCheckedContinuation { saveWaiters[ticket] = $0 }
    }

    /// Records that the entry's save has finished, and lets the next save start.
    ///
    /// - Parameter ticket: The entry's ticket.
    func saveFinished(_ ticket: Int) {
        guard let index = entries.firstIndex(where: { $0.ticket == ticket }) else { return }
        entries[index].isSaveFinished = true
        if let next = nextToSave, let waiter = saveWaiters.removeValue(forKey: next) { waiter.resume() }
    }

    /// Waits until the entry's result may be reported: every earlier result has been, and the
    /// camera isn't taking a photo.
    ///
    /// The turn is checked again after each wake: the caller runs a moment after it is woken, and
    /// the camera may have started the next photo in between. The result then waits for that
    /// photo too, so no result is ever reported while the camera is taking one.
    ///
    /// - Parameter ticket: The entry's ticket.
    func waitForTurnToReport(_ ticket: Int) async {
        while !mayReport(ticket) {
            await withCheckedContinuation { reportWaiters[ticket] = $0 }
        }
    }

    /// Removes an entry whose photo was saved and is being reported now.
    ///
    /// - Parameter ticket: The entry's ticket.
    func reportedSaved(_ ticket: Int) {
        remove(ticket)
    }

    /// Records a failure being reported now, in capture order, and removes its entry. The first
    /// failure counts the photos waiting with it; the message waits until they have their results
    /// .
    ///
    /// - Parameters:
    ///   - ticket: The entry's ticket.
    ///   - error: What went wrong.
    ///   - notSavedPhoto: The photo as the spot shows it once not saved, or `nil` when the camera
    ///     returned none.
    ///
    /// Once nothing waits, the model reports ``heldFailure`` and calls ``failureReported()``.
    func reportedFailure(_ ticket: Int, error: CaptureError, notSavedPhoto: PendingPhoto?) {
        var failure = heldFailure ?? HeldFailure(firstError: error, total: entries.count, notSaved: 0)
        failure.notSaved += 1
        if let notSavedPhoto { failure.newestNotSaved = notSavedPhoto }
        heldFailure = failure
        remove(ticket)
    }

    /// Waits until the held failure has been reported (``failureReported()``).
    func waitForFailureReport() async {
        guard holdsFailure else { return }
        await withCheckedContinuation { failureWaiters.append($0) }
    }

    /// Clears the held failure once the model has reported it, so the shutter is free again, and
    /// lets the failed photos' callers go on.
    func failureReported() {
        heldFailure = nil
        let waiters = failureWaiters
        failureWaiters = []
        waiters.forEach { $0.resume() }
    }

    /// Records that the system said memory is low: the limit is ``mostLargePhotos`` for the rest
    /// of the visit.
    func memoryIsLow() {
        isMemoryLow = true
    }

    /// Drops the waiting photos' previews and the memory warning, when the app leaves the
    /// foreground. Privacy: no preview outlasts the visit (docs/PRIVACY.md).
    func dropPreviews() {
        for index in entries.indices { entries[index].pending?.preview = nil }
        heldFailure?.newestNotSaved?.preview = nil
        isMemoryLow = false
    }

    /// The entry whose save goes next, or `nil` when every save has finished.
    private var nextToSave: Int? {
        entries.first { !$0.isSaveFinished }?.ticket
    }

    /// Whether the entry's result may be reported now.
    ///
    /// - Parameter ticket: The entry's ticket.
    private func mayReport(_ ticket: Int) -> Bool {
        !isCameraBusy && entries.first?.ticket == ticket
    }

    /// Removes an entry and lets the next result be reported when its turn has come.
    ///
    /// - Parameter ticket: The entry's ticket.
    private func remove(_ ticket: Int) {
        entries.removeAll { $0.ticket == ticket }
        resumeReporter()
    }

    /// Lets the first entry's result be reported, if it waits and may be.
    private func resumeReporter() {
        guard let first = entries.first?.ticket, mayReport(first), let waiter = reportWaiters.removeValue(forKey: first)
        else { return }
        waiter.resume()
    }
}

/// How many frames of a burst may wait to be saved while the next ones are taken (plan 1.1.0,
/// 3.56, part 2; issue #179): the save queue's limit (``SaveQueue``, decision 10) extended to a
/// burst, so frames are taken while earlier ones are developed, checked, signed and saved.
///
/// The depth is bounded by memory: the frames waiting may hold at most ``memoryShare`` of the
/// device's memory (`ProcessInfo.physicalMemory`), counting each frame's file and its reference
/// RAW data. Storage bounds the run as before: no frame is taken unless it fits beside every frame
/// not yet saved (`CameraModel.takeFrames`). When the buffer is full, the burst waits for the
/// oldest frame's save; no frame is ever dropped. Once the system has said memory is low
/// (``SaveQueue/isMemoryLow``), only ``fewestFrames`` may wait, as in 1.0.0; the same in the Lock
/// Screen camera (``CameraModel/keepsOneBurstFrameWaiting``), an extension whose memory limit
/// isn't measured yet. An astro run is not a burst: it keeps ``fewestFrames`` waiting (part 5,
/// only saving and signing overlap its frames), so a stop leaves at most one save to finish
/// besides the last frame's own.
@_spi(NopeInternals) public enum SaveBufferPolicy {
    /// The share of the device's memory that frames waiting to be saved may hold: one sixteenth.
    /// A provisional tool setting, chosen low because zero shutter lag and responsive capture also
    /// use "additional memory" (Apple, `AVCapturePhotoOutput.h`); device check 28 records a
    /// burst's memory peak with it, and may change it.
    public static let memoryShare = 1.0 / 16

    /// The fewest frames that may wait: 1, as in 1.0.0, where one frame saves while the next is
    /// taken.
    public static let fewestFrames = 1

    /// How many frames may wait to be saved.
    ///
    /// - Parameters:
    ///   - frameBytes: The bytes one frame holds in memory until it is saved, from the latest
    ///     frame.
    ///   - physicalMemory: The device's memory, in bytes.
    ///   - isMemoryLow: Whether the system has said memory is low.
    /// - Returns: The depth, at least ``fewestFrames``.
    public static func depth(frameBytes: Int, physicalMemory: UInt64, isMemoryLow: Bool) -> Int {
        guard !isMemoryLow, frameBytes > 0 else { return fewestFrames }
        let bound = Double(physicalMemory) * memoryShare / Double(frameBytes)
        return max(fewestFrames, Int(bound.rounded(.down)))
    }
}
