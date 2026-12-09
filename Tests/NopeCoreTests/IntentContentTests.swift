import Foundation
import Testing

@testable import NopeCore

/// Leave less behind (issue #135): what Siri, Shortcuts and the Apple Watch hand the app and get
/// back carries no file, image, path, photo identifier or capture detail, so nothing about a
/// photo can be kept by the system's records of what an action did.
///
/// The intents themselves are in the app target, which has no unit-test target; their parameter
/// types are checked by `scripts/check-security.sh` (rule 9). This test checks the types they are
/// made of: every case of ``ShortcutRequest``, ``ShortcutOutcome``, ``WatchResult``,
/// ``WatchStatus`` and ``WatchCommand``, and ``PhoneUpdate`` in every status.
///
/// Each enum has a mirror enum here and two exhaustive switches: a case added to the app's enum
/// stops this file compiling until it is added to the mirror and given a sample, so a new case
/// is always checked.
struct IntentContentTests {
    // MARK: - What a value may hold

    /// Types that are a file, an image, a path, an identifier or a capture detail. None may
    /// appear anywhere inside a request, an outcome or a watch result.
    static let forbiddenTypes: [Any.Type] = [
        Data.self, URL.self, Date.self, UUID.self, PhotoFile.self, PhotoThumbnail.self, PhotoPreview.self,
        CapturedPhoto.self, SavedPhoto.self, PhotoDetails.self, PhotoLocation.self, MetadataInventory.self,
    ]

    /// Every place inside a value that holds something it may not, as a path such as
    /// `presetApplied.choice`. Empty for a value that holds only switches, numbers and the app's
    /// own enumerations.
    ///
    /// Allowed: `Bool`, `Int` and `Double`; an enumeration case without a payload; a
    /// preset's identifier (``PresetChoice``, the person's own saved preset, never a photo); and a
    /// preset's name (``PresetApplyResult/name``), which the person typed. Everything else is
    /// looked inside, and a ``forbiddenTypes`` value or a string anywhere else is reported. A
    /// `nil` or an empty collection is reported too: it would leave what it can hold unchecked,
    /// so every sample sets every optional value and fills every list.
    ///
    /// - Parameters:
    ///   - value: The value.
    ///   - path: Where the value is.
    static func violations(in value: Any, path: String = "") -> [String] {
        if value is PresetChoice { return [] }
        if value is String || forbiddenTypes.contains(where: { $0 == type(of: value) }) { return [path] }
        let mirror = Mirror(reflecting: value)
        if mirror.children.isEmpty {
            if value is Bool || value is Int || value is Double { return [] }
            // A `nil` or an empty list would hide what it could hold: each sample fills them.
            return mirror.displayStyle == .enum ? [] : [path]
        }
        return mirror.children.enumerated().flatMap { index, child -> [String] in
            // The preset's name, as the person typed it.
            if value is PresetApplyResult && child.label == "name" { return [] }
            // A tuple's unlabeled elements are labeled ".0", ".1" and so on.
            let label = child.label.map { $0.hasPrefix(".") ? String($0.dropFirst()) : $0 } ?? String(index)
            return violations(in: child.value, path: path + "." + label)
        }
    }

    @Test func theCheckFindsWhatIsForbidden() {
        #expect(Self.violations(in: Data([1])) == [""])
        #expect(Self.violations(in: URL(fileURLWithPath: "/tmp/a.dng")) == [""])
        #expect(Self.violations(in: "a path") == [""])
        #expect(Self.violations(in: Optional(UUID()) as Any) == [".some"])
        #expect(Self.violations(in: [PhotoFile(format: .raw, data: Data([1]))]) == [".0"])
        #expect(Self.violations(in: (1, Float(2))) == [".1"])
        #expect(Self.violations(in: PresetApplyResult(choice: .factoryDefaults, name: "Mine", isApplied: true, notices: [.lensUnavailable])).isEmpty)
        #expect(Self.violations(in: (name: "not a preset", count: 1)) == [".name"])
        #expect(Self.violations(in: PresetChoice.saved(UUID())).isEmpty)
        #expect(Self.violations(in: [Int]()) == [""])
        #expect(Self.violations(in: Optional<Int>.none as Any) == [""])
        #expect(Self.violations(in: [1, 2]).isEmpty)
        #expect(Self.violations(in: Optional(3) as Any).isEmpty)
        #expect(Self.violations(in: (true, 2, 3.0, Lens.Kind.wide)).isEmpty)
    }

    // MARK: - ShortcutRequest

    /// The cases of ``ShortcutRequest``.
    enum RequestCase: CaseIterable {
        case takePhoto, takeBracket, selectLens, setLight, startInterval, stopInterval, setFocusRange, setPhotoSize
        case applyPreset
    }

    /// The case of a request. Exhaustive: a new case doesn't compile until it is added here.
    static func kind(of request: ShortcutRequest) -> RequestCase {
        switch request {
        case .takePhoto: .takePhoto
        case .takeBracket: .takeBracket
        case .selectLens: .selectLens
        case .setLight: .setLight
        case .startInterval: .startInterval
        case .stopInterval: .stopInterval
        case .setFocusRange: .setFocusRange
        case .setPhotoSize: .setPhotoSize
        case .applyPreset: .applyPreset
        }
    }

    /// A request of each case, with every optional value set.
    static func sample(of kind: RequestCase) -> ShortcutRequest {
        switch kind {
        case .takePhoto: .takePhoto(PhotoShortcut(delaySeconds: 3, lensKind: .wide, count: 2, appliesBracketInApp: true))
        case .takeBracket:
            .takeBracket(
                BracketShortcut(
                    type: .focus, focusFrameCount: 5, focusRange: .wholeRange, frameCount: 3, step: 1, order: .brightestFirst,
                    delaySeconds: 3, lensKind: .ultraWide))
        case .selectLens: .selectLens(.telephoto)
        case .setLight: .setLight(isOn: true)
        case .startInterval: .startInterval(IntervalShortcut(intervalSeconds: 5, count: 3, durationSeconds: 60))
        case .stopInterval: .stopInterval
        case .setFocusRange: .setFocusRange(.closeUp)
        case .setPhotoSize: .setPhotoSize(PhotoSizeShortcut(lensKind: .wide, size: .largest))
        case .applyPreset: .applyPreset(.saved(UUID()))
        }
    }

    @Test(arguments: RequestCase.allCases)
    func aRequestCarriesNoFilePathIdentifierOrCaptureDetail(_ kind: RequestCase) {
        let request = Self.sample(of: kind)
        #expect(Self.kind(of: request) == kind)
        #expect(Self.violations(in: request).isEmpty, "\(Self.violations(in: request))")
    }

    // MARK: - ShortcutOutcome

    /// The cases of ``ShortcutOutcome``.
    enum OutcomeCase: CaseIterable {
        case saved, savedSeveral, notSaved, cancelled, timerStarted, busy, busyWithEarlierRequest, lensBusy
        case lensUnavailable, lensSelected, lightOn, lightOff, noLight, lightUnavailable, intervalStarted
        case intervalBlockedByAstro, intervalNotShorterThanTime, intervalStopped, noIntervalRunning, focusRangeSet
        case focusRangeUnavailable, photoSizeSet, noPhotoSizeChoice, bracketUnavailable, focusBracketUnavailable
        case focusBracketStopped, focusBracketBlockedByAstro, savedSome, cameraUnavailable, presetApplied
        case presetUnavailable, timerFinishedWithoutPhoto, photoNotConfirmed
    }

    /// The case of an outcome. Exhaustive: a new case doesn't compile until it is added here.
    static func kind(of outcome: ShortcutOutcome) -> OutcomeCase {
        switch outcome {
        case .saved: .saved
        case .savedSeveral: .savedSeveral
        case .notSaved: .notSaved
        case .cancelled: .cancelled
        case .timerStarted: .timerStarted
        case .busy: .busy
        case .busyWithEarlierRequest: .busyWithEarlierRequest
        case .lensBusy: .lensBusy
        case .lensUnavailable: .lensUnavailable
        case .lensSelected: .lensSelected
        case .lightOn: .lightOn
        case .lightOff: .lightOff
        case .noLight: .noLight
        case .lightUnavailable: .lightUnavailable
        case .intervalStarted: .intervalStarted
        case .intervalBlockedByAstro: .intervalBlockedByAstro
        case .intervalNotShorterThanTime: .intervalNotShorterThanTime
        case .intervalStopped: .intervalStopped
        case .noIntervalRunning: .noIntervalRunning
        case .focusRangeSet: .focusRangeSet
        case .focusRangeUnavailable: .focusRangeUnavailable
        case .photoSizeSet: .photoSizeSet
        case .noPhotoSizeChoice: .noPhotoSizeChoice
        case .bracketUnavailable: .bracketUnavailable
        case .focusBracketUnavailable: .focusBracketUnavailable
        case .focusBracketStopped: .focusBracketStopped
        case .focusBracketBlockedByAstro: .focusBracketBlockedByAstro
        case .savedSome: .savedSome
        case .cameraUnavailable: .cameraUnavailable
        case .presetApplied: .presetApplied
        case .presetUnavailable: .presetUnavailable
        case .timerFinishedWithoutPhoto: .timerFinishedWithoutPhoto
        case .photoNotConfirmed: .photoNotConfirmed
        }
    }

    /// An outcome of each case.
    static func sample(of kind: OutcomeCase) -> ShortcutOutcome {
        switch kind {
        case .saved: .saved(isSigned: true)
        case .savedSeveral: .savedSeveral(count: 3, allSigned: false)
        case .notSaved: .notSaved(.metadataNotAllowed)
        case .cancelled: .cancelled
        case .timerStarted: .timerStarted(seconds: 30)
        case .busy: .busy
        case .busyWithEarlierRequest: .busyWithEarlierRequest
        case .lensBusy: .lensBusy
        case .lensUnavailable: .lensUnavailable
        case .lensSelected: .lensSelected(.front)
        case .lightOn: .lightOn
        case .lightOff: .lightOff
        case .noLight: .noLight
        case .lightUnavailable: .lightUnavailable
        case .intervalStarted: .intervalStarted
        case .intervalBlockedByAstro: .intervalBlockedByAstro
        case .intervalNotShorterThanTime: .intervalNotShorterThanTime
        case .intervalStopped: .intervalStopped
        case .noIntervalRunning: .noIntervalRunning
        case .focusRangeSet: .focusRangeSet(.far)
        case .focusRangeUnavailable: .focusRangeUnavailable
        case .photoSizeSet: .photoSizeSet
        case .noPhotoSizeChoice: .noPhotoSizeChoice
        case .bracketUnavailable: .bracketUnavailable
        case .focusBracketUnavailable: .focusBracketUnavailable
        case .focusBracketStopped: .focusBracketStopped(saved: 2, total: 5)
        case .focusBracketBlockedByAstro: .focusBracketBlockedByAstro
        case .savedSome: .savedSome(saved: 1, total: 3)
        case .cameraUnavailable: .cameraUnavailable(.notRunning)
        case .presetApplied:
            .presetApplied(
                PresetApplyResult(
                    choice: .saved(UUID()), name: "Night walk", isApplied: false,
                    notices: [.locationNotAllowed, .lensUnavailable], keptPrivacySettings: true))
        case .presetUnavailable: .presetUnavailable
        case .timerFinishedWithoutPhoto: .timerFinishedWithoutPhoto
        case .photoNotConfirmed: .photoNotConfirmed
        }
    }

    @Test(arguments: OutcomeCase.allCases)
    func anOutcomeCarriesNoFilePathIdentifierOrCaptureDetail(_ kind: OutcomeCase) {
        let outcome = Self.sample(of: kind)
        #expect(Self.kind(of: outcome) == kind)
        #expect(Self.violations(in: outcome).isEmpty, "\(Self.violations(in: outcome))")
    }

    // MARK: - WatchResult

    /// The cases of ``WatchResult``.
    enum WatchCase: CaseIterable {
        case saved, savedSeveral, savedBurst, savedSome, notSaved, notConfirmed, notInBurst, cancelled, busy, notTaken, notUnderstood
    }

    /// The case of a watch result. Exhaustive: a new case doesn't compile until it is added here.
    static func kind(of result: WatchResult) -> WatchCase {
        switch result {
        case .saved: .saved
        case .savedSeveral: .savedSeveral
        case .savedBurst: .savedBurst
        case .savedSome: .savedSome
        case .notSaved: .notSaved
        case .notConfirmed: .notConfirmed
        case .notInBurst: .notInBurst
        case .cancelled: .cancelled
        case .busy: .busy
        case .notTaken: .notTaken
        case .notUnderstood: .notUnderstood
        }
    }

    /// A watch result of each case.
    static func sample(of kind: WatchCase) -> WatchResult {
        switch kind {
        case .saved: .saved(isSigned: false)
        case .savedSeveral: .savedSeveral(allSigned: true)
        case .savedBurst: .savedBurst(WatchBurstSummary(saved: 12, allSigned: false, seconds: 4.9, rate: 2.4, endedByLostLink: true))
        case .savedSome: .savedSome(saved: 3, total: 5)
        case .notSaved: .notSaved
        case .notConfirmed: .notConfirmed
        case .notInBurst: .notInBurst
        case .cancelled: .cancelled
        case .busy: .busy
        case .notTaken: .notTaken(.permissionDenied)
        case .notUnderstood: .notUnderstood
        }
    }

    @Test(arguments: WatchCase.allCases)
    func aWatchResultCarriesNoFilePathIdentifierOrCaptureDetail(_ kind: WatchCase) {
        let result = Self.sample(of: kind)
        #expect(Self.kind(of: result) == kind)
        #expect(Self.violations(in: result).isEmpty, "\(Self.violations(in: result))")
        // What the phone sends the watch with it holds no more than the result, a status and
        // why photos aren't signed, in every status.
        for status in WatchStatusCase.allCases.map(Self.sample(of:)) {
            let update = PhoneUpdate(status: status, result: result, unsignedReason: .turnedOff)
            #expect(Self.violations(in: update).isEmpty, "\(Self.violations(in: update))")
        }
    }

    // MARK: - WatchStatus and WatchCommand

    /// The cases of ``WatchStatus``.
    enum WatchStatusCase: CaseIterable {
        case ready, burstReady, countingDown, countingDownToBurst, burstRunning, burstSaving, busy, unavailable
    }

    /// The case of a watch status. Exhaustive: a new case doesn't compile until it is added here.
    static func kind(of status: WatchStatus) -> WatchStatusCase {
        switch status {
        case .ready: .ready
        case .burstReady: .burstReady
        case .countingDown: .countingDown
        case .countingDownToBurst: .countingDownToBurst
        case .burstRunning: .burstRunning
        case .burstSaving: .burstSaving
        case .busy: .busy
        case .unavailable: .unavailable
        }
    }

    /// A watch status of each case.
    static func sample(of kind: WatchStatusCase) -> WatchStatus {
        switch kind {
        case .ready: .ready
        case .burstReady: .burstReady
        case .countingDown: .countingDown(secondsLeft: 3)
        case .countingDownToBurst: .countingDownToBurst(secondsLeft: 7)
        case .burstRunning: .burstRunning(count: 12)
        case .burstSaving: .burstSaving(count: 12)
        case .busy: .busy
        case .unavailable: .unavailable(.noCamera)
        }
    }

    @Test(arguments: WatchStatusCase.allCases)
    func aWatchStatusCarriesNoFilePathIdentifierOrCaptureDetail(_ kind: WatchStatusCase) {
        let status = Self.sample(of: kind)
        #expect(Self.kind(of: status) == kind)
        #expect(Self.violations(in: status).isEmpty, "\(Self.violations(in: status))")
    }

    /// The cases of ``WatchCommand``, what the watch asks the phone.
    enum WatchCommandCase: CaseIterable {
        case requestStatus, takePhoto, cancelTimer, startBurst, stopBurst
    }

    /// The case of a watch command. Exhaustive: a new case doesn't compile until it is added here.
    static func kind(of command: WatchCommand) -> WatchCommandCase {
        switch command {
        case .requestStatus: .requestStatus
        case .takePhoto: .takePhoto
        case .cancelTimer: .cancelTimer
        case .startBurst: .startBurst
        case .stopBurst: .stopBurst
        }
    }

    /// A watch command of each case.
    static func sample(of kind: WatchCommandCase) -> WatchCommand {
        switch kind {
        case .requestStatus: .requestStatus
        case .takePhoto: .takePhoto(delay: .tenSeconds)
        case .cancelTimer: .cancelTimer
        case .startBurst: .startBurst(delay: .threeSeconds)
        case .stopBurst: .stopBurst
        }
    }

    @Test(arguments: WatchCommandCase.allCases)
    func aWatchCommandCarriesNoFilePathIdentifierOrCaptureDetail(_ kind: WatchCommandCase) {
        let command = Self.sample(of: kind)
        #expect(Self.kind(of: command) == kind)
        #expect(Self.violations(in: command).isEmpty, "\(Self.violations(in: command))")
    }
}
