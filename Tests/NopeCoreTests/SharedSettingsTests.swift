import Foundation
import Testing

@testable import NopeCore

/// A settings change signal that records posts and delivers signals on request.
final class FakeChangeSignal: SettingsChangeSignaling, @unchecked Sendable {
    /// Lives as long as the stream from ``changes()``, so its release shows the listener ended.
    private final class Listener: Sendable {}

    /// Guards everything below.
    private let lock = NSLock()

    /// How many times ``post()`` was called.
    private var postCount = 0

    /// Signals delivered that the listener hasn't taken yet.
    private var pending = 0

    /// The listener's wait for the next signal.
    private var waiter: CheckedContinuation<Void?, Never>?

    /// The stream's listener, while its stream exists.
    private weak var listener: Listener?

    /// The number of posts so far.
    var posts: Int { lock.withLock { postCount } }

    /// Whether the listener stopped listening: its task ended or was cancelled, and the stream
    /// was released.
    var listenerEnded: Bool { lock.withLock { listener == nil } }

    func post() {
        lock.withLock { postCount += 1 }
    }

    func changes() -> AsyncStream<Void> {
        let listener = Listener()
        lock.withLock { self.listener = listener }
        return AsyncStream(unfolding: { [self] in
            withExtendedLifetime(listener) {}
            return await nextSignal()
        })
    }

    /// The next signal, or `nil` when the listening task is cancelled.
    private func nextSignal() async -> Void? {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                // Checked under the lock, so a cancellation either comes first and is seen
                // here, or comes after and finds the waiter.
                let answer: Void?? = lock.withLock {
                    if Task.isCancelled { return .some(nil) }
                    guard pending == 0 else {
                        pending -= 1
                        return .some(())
                    }
                    waiter = continuation
                    return nil
                }
                if let answer { continuation.resume(returning: answer) }
            }
        } onCancel: {
            lock.withLock {
                defer { waiter = nil }
                return waiter
            }?.resume(returning: nil)
        }
    }

    /// Delivers a signal as if another process had posted it.
    func deliverFromAnotherProcess() {
        let waiting: CheckedContinuation<Void?, Never>? = lock.withLock {
            guard let waiter else {
                pending += 1
                return nil
            }
            self.waiter = nil
            return waiter
        }
        waiting?.resume(returning: ())
    }
}

/// Waits on the main actor until a condition holds, up to about two seconds.
///
/// - Parameter condition: The condition.
/// - Returns: Whether it held in time.
@MainActor
func eventually(_ condition: @MainActor () -> Bool) async -> Bool {
    for _ in 0..<200 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}

struct SharedSettingsStoreTests {
    @Test func groupIdentifierComesFromTheInfoPlist() {
        let key = SharedSettingsStore.groupIdentifierInfoKey
        #expect(key == "NopeAppGroupIdentifier")
        #expect(
            SharedSettingsStore.groupIdentifier(infoDictionary: [key: "group.com.photivra.nope.dev"])
                == "group.com.photivra.nope.dev")
        #expect(SharedSettingsStore.groupIdentifier(infoDictionary: nil) == nil)
        #expect(SharedSettingsStore.groupIdentifier(infoDictionary: [:]) == nil)
        #expect(SharedSettingsStore.groupIdentifier(infoDictionary: [key: 42]) == nil)
        // Not an App Group, or a build setting the build didn't fill in.
        #expect(SharedSettingsStore.groupIdentifier(infoDictionary: [key: "com.photivra.nope"]) == nil)
        #expect(SharedSettingsStore.groupIdentifier(infoDictionary: [key: "group.$(NOPE_BUNDLE_IDENTIFIER)"]) == nil)
    }

    /// The controls' kind prefix (issue #206, part 4) comes from the Info.plist, as the App
    /// Group's identifier does.
    @Test func controlKindPrefixComesFromTheInfoPlist() {
        let key = SharedSettingsStore.controlKindPrefixInfoKey
        #expect(key == "NopeControlKindPrefix")
        #expect(SharedSettingsStore.controlKindPrefix(infoDictionary: [key: "com.example.camera.controls"]) == "com.example.camera.controls")
        #expect(SharedSettingsStore.controlKindPrefix(infoDictionary: nil) == nil)
        #expect(SharedSettingsStore.controlKindPrefix(infoDictionary: [:]) == nil)
        #expect(SharedSettingsStore.controlKindPrefix(infoDictionary: [key: 42]) == nil)
        #expect(SharedSettingsStore.controlKindPrefix(infoDictionary: [key: ""]) == nil)
        // A build setting the build didn't fill in.
        #expect(SharedSettingsStore.controlKindPrefix(infoDictionary: [key: "$(NOPE_CONTROL_KIND_PREFIX)"]) == nil)
    }

    @Test func storeAndSignalName() {
        let name = "group.NopeSharedSettingsTests.\(UUID().uuidString)"
        let store = SharedSettingsStore.defaults(groupIdentifier: name)
        #expect(store != nil)
        store?.removePersistentDomain(forName: name)
        #expect(SharedSettingsStore.changeSignalName(groupIdentifier: "group.a") == "group.a.settings-changed")
    }

    @Test func settingsKeys() {
        #expect(SharedSettingsStore.isSettingsKey("NopeSettings.isNightModeOn"))
        #expect(SharedSettingsStore.isSettingsKey("NopeSettings.overlays.showsGrid"))
        #expect(SharedSettingsStore.isSettingsKey("manualControlsEnabled"))
        #expect(!SharedSettingsStore.isSettingsKey("AppleLanguages"))
        #expect(!SharedSettingsStore.isSettingsKey(SharedSettingsStore.migrationKey))
    }

    @Test func migrationCopiesTheAppsSettingsOnce() {
        let old = ScratchDefaults()
        let shared = ScratchDefaults()
        old.defaults.set(true, forKey: "NopeSettings.isNightModeOn")
        old.defaults.set("always", forKey: "NopeSettings.flashMode")
        old.defaults.set(true, forKey: "manualControlsEnabled")
        old.defaults.set("unrelated", forKey: "SomethingElse")
        // A control already wrote this one before the app first ran: it is kept.
        shared.defaults.set("auto", forKey: "NopeSettings.flashMode")

        #expect(SharedSettingsStore.migrate(from: old.defaults, domainName: old.name, to: shared.defaults))
        #expect(shared.defaults.bool(forKey: "NopeSettings.isNightModeOn"))
        #expect(shared.defaults.string(forKey: "NopeSettings.flashMode") == "auto")
        #expect(shared.defaults.bool(forKey: "manualControlsEnabled"))
        #expect(shared.defaults.object(forKey: "SomethingElse") == nil)
        // The old values stay, for an earlier version.
        #expect(old.defaults.bool(forKey: "NopeSettings.isNightModeOn"))

        // Once only: a later change in the old store is not copied again.
        old.defaults.set(true, forKey: "NopeSettings.startsInCleanView")
        #expect(!SharedSettingsStore.migrate(from: old.defaults, domainName: old.name, to: shared.defaults))
        #expect(!shared.defaults.bool(forKey: "NopeSettings.startsInCleanView"))
    }

    @Test @MainActor func migratedSettingsLoad() {
        let old = ScratchDefaults()
        let shared = ScratchDefaults()
        let before = NopeSettings(defaults: old.defaults)
        before.setNightMode(true)
        before.setFormat(.jpeg, isSelected: true)
        before.setSignsPhotos(false)
        before.setShowsGrid(true)

        SharedSettingsStore.migrate(from: old.defaults, domainName: old.name, to: shared.defaults)
        let after = NopeSettings(defaults: shared.defaults)
        #expect(after.isNightModeOn)
        #expect(after.formats.contains(.jpeg))
        #expect(!after.signsPhotos)
        #expect(after.overlays.showsGrid)
    }

    @Test @MainActor func migratingA100StoreGivesShutterSoundOn() {
        // 1.0.0 stored no Shutter Sound value: after the move it reads on, and nothing is written
        // for it (issue #233, decision 143). A choice stored in either store is kept.
        let old = ScratchDefaults()
        let shared = ScratchDefaults()
        NopeSettings(defaults: old.defaults).setNightMode(true)
        SharedSettingsStore.migrate(from: old.defaults, domainName: old.name, to: shared.defaults)
        #expect(NopeSettings(defaults: shared.defaults).shutterSound)
        #expect(shared.defaults.object(forKey: NopeSettings.Key.shutterSound) == nil)

        let stored = ScratchDefaults()
        let offShared = ScratchDefaults()
        NopeSettings(defaults: stored.defaults).setShutterSound(false)
        SharedSettingsStore.migrate(from: stored.defaults, domainName: stored.name, to: offShared.defaults)
        #expect(!NopeSettings(defaults: offShared.defaults).shutterSound)
    }

    // MARK: - Last Photo Opens (issue #263)

    @Test @MainActor func aNewInstallOpensPhotos() {
        let old = ScratchDefaults()
        let shared = ScratchDefaults()
        SharedSettingsStore.prepareAppStore(from: old.defaults, domainName: old.name, to: shared.defaults)
        #expect(shared.defaults.string(forKey: NopeSettings.Key.lastPhotoOpens) == "photos")
        #expect(NopeSettings(defaults: shared.defaults).lastPhotoOpens == .photos)
        #expect(shared.defaults.object(forKey: SharedSettingsStore.migrationKey) != nil, "the copy still ran")
    }

    @Test @MainActor func aStoreWrittenBy100KeepsTheViewer() {
        // The store as 1.0.0 left it: its marker, and settings, but no Last Photo Opens.
        let old = ScratchDefaults()
        let shared = ScratchDefaults()
        shared.defaults.set(true, forKey: SharedSettingsStore.migrationKey)
        shared.defaults.set(true, forKey: NopeSettings.Key.isNightModeOn)
        SharedSettingsStore.prepareAppStore(from: old.defaults, domainName: old.name, to: shared.defaults)
        #expect(shared.defaults.string(forKey: NopeSettings.Key.lastPhotoOpens) == "viewer")
        let settings = NopeSettings(defaults: shared.defaults)
        #expect(settings.lastPhotoOpens == .viewer)
        #expect(settings.isNightModeOn)
    }

    @Test @MainActor func theMarkerIsReadBeforeTheCopyWritesIt() {
        // Had the copy run first, every store would hold the marker and look like 1.0.0's.
        let old = ScratchDefaults()
        let shared = ScratchDefaults()
        old.defaults.set(true, forKey: NopeSettings.Key.isNightModeOn)
        #expect(shared.defaults.object(forKey: SharedSettingsStore.migrationKey) == nil)
        SharedSettingsStore.prepareAppStore(from: old.defaults, domainName: old.name, to: shared.defaults)
        #expect(shared.defaults.bool(forKey: SharedSettingsStore.migrationKey))
        #expect(shared.defaults.bool(forKey: NopeSettings.Key.isNightModeOn))
        #expect(NopeSettings(defaults: shared.defaults).lastPhotoOpens == .photos)
    }

    @Test @MainActor func theDecisionIsWrittenOnceAndAStoredChoiceIsKept() {
        // A new install: Photos, then the person chooses Viewer; later launches keep it.
        let old = ScratchDefaults()
        let fresh = ScratchDefaults()
        SharedSettingsStore.prepareAppStore(from: old.defaults, domainName: old.name, to: fresh.defaults)
        NopeSettings(defaults: fresh.defaults).setLastPhotoOpens(.viewer)
        SharedSettingsStore.prepareAppStore(from: old.defaults, domainName: old.name, to: fresh.defaults)
        #expect(SharedSettingsStore.decideLastPhotoOpens(in: fresh.defaults) == nil)
        #expect(NopeSettings(defaults: fresh.defaults).lastPhotoOpens == .viewer)

        // An update: Viewer, then the person chooses Photos; the marker never brings Viewer back.
        let updated = ScratchDefaults()
        updated.defaults.set(true, forKey: SharedSettingsStore.migrationKey)
        #expect(SharedSettingsStore.decideLastPhotoOpens(in: updated.defaults) == .viewer)
        NopeSettings(defaults: updated.defaults).setLastPhotoOpens(.photos)
        SharedSettingsStore.prepareAppStore(from: old.defaults, domainName: old.name, to: updated.defaults)
        #expect(NopeSettings(defaults: updated.defaults).lastPhotoOpens == .photos)
    }

    @Test func theDecisionReturnsWhatItStored() {
        let fresh = ScratchDefaults()
        #expect(SharedSettingsStore.decideLastPhotoOpens(in: fresh.defaults) == .photos)
        #expect(SharedSettingsStore.decideLastPhotoOpens(in: fresh.defaults) == nil, "once")
        let updated = ScratchDefaults()
        updated.defaults.set(true, forKey: SharedSettingsStore.migrationKey)
        #expect(SharedSettingsStore.decideLastPhotoOpens(in: updated.defaults) == .viewer)
    }

    @Test @MainActor func anUpdateWithNoSaveSettingsKeepsTheEarlierFormatsOnce() {
        var factory = SaveSettings()
        factory.setFormat(.heif, isSelected: true)
        factory.metadata.set(.lensCorrections, isOn: true, outsideRemoveAll: [.lensCorrections])
        let updated = ScratchDefaults()
        #expect(SharedSettingsStore.keepEarlierFormats([.raw], of: factory, in: updated.defaults, isUpdate: true))
        let kept = NopeSettings(defaults: updated.defaults).save
        #expect(kept.formats == [.raw])
        #expect(kept.metadata == factory.metadata, "every other value is the factory's")
        #expect(updated.defaults.bool(forKey: SharedSettingsStore.earlierFormatsKey))
        // Once: a later choice of formats is never undone.
        NopeSettings(defaults: updated.defaults).setFormat(.jpeg, isSelected: true)
        #expect(!SharedSettingsStore.keepEarlierFormats([.raw], of: factory, in: updated.defaults, isUpdate: true))
        #expect(NopeSettings(defaults: updated.defaults).save.formats == [.raw, .jpeg])
    }

    @Test @MainActor func aNewInstallOrStoredSaveSettingsKeepTheirFormats() {
        var factory = SaveSettings()
        factory.setFormat(.heif, isSelected: true)
        let fresh = ScratchDefaults()
        #expect(!SharedSettingsStore.keepEarlierFormats([.raw], of: factory, in: fresh.defaults, isUpdate: false))
        #expect(fresh.defaults.object(forKey: NopeSettings.Key.save) == nil)
        #expect(fresh.defaults.bool(forKey: SharedSettingsStore.earlierFormatsKey), "a new install is decided too")
        // A later launch is no longer a new install (the marker is written), but stays decided.
        #expect(!SharedSettingsStore.keepEarlierFormats([.raw], of: factory, in: fresh.defaults, isUpdate: true))
        #expect(fresh.defaults.object(forKey: NopeSettings.Key.save) == nil)

        // An update from 1.1.0 with stored save settings, RAW only, keeps RAW only: the stored
        // formats are read, not the factory's RAW and HEIF.
        let stored = ScratchDefaults()
        stored.defaults.set(true, forKey: SharedSettingsStore.migrationKey)
        NopeSettings(defaults: stored.defaults).setSignsPhotos(true)
        #expect(!SharedSettingsStore.keepEarlierFormats([.raw], of: factory, in: stored.defaults, isUpdate: true))
        let kept = NopeSettings(defaults: stored.defaults).save
        #expect(kept.formats == [.raw] && kept.metadata.signsPhotos)

        let chosen = ScratchDefaults()
        NopeSettings(defaults: chosen.defaults).setFormat(.jpeg, isSelected: true)
        #expect(!SharedSettingsStore.keepEarlierFormats([.raw], of: factory, in: chosen.defaults, isUpdate: true))
        #expect(NopeSettings(defaults: chosen.defaults).save.formats.contains(.jpeg))
    }

    @Test func migrationOfAnEmptyStore() {
        let shared = ScratchDefaults()
        #expect(SharedSettingsStore.migrate(from: shared.defaults, domainName: "NopeSharedSettingsTests.none", to: shared.defaults))
        #expect(shared.defaults.bool(forKey: SharedSettingsStore.migrationKey))
    }
}

@MainActor
struct NopeSettingsReloadTests {
    @Test func reloadReadsAnotherWritersChanges() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        #expect(!settings.reload())

        let other = NopeSettings(defaults: scratch.defaults)
        other.setNightMode(true)
        other.setTintsViewfinderInNightMode(true)
        other.setFormat(.jpeg, isSelected: true)
        other.setShowsManualControls(true)
        other.setStartsInCleanView(true)
        other.setShowsGrid(true)
        other.setFastShutter(.freezeMotion)
        other.setFlashMode(.on)
        other.setTorchLevel(0.5)
        other.setShowsLiveActivity(true)

        #expect(settings.reload())
        #expect(settings.isNightModeOn)
        #expect(settings.tintsViewfinderInNightMode)
        #expect(settings.formats.contains(.jpeg))
        #expect(settings.showsManualControls)
        #expect(settings.startsInCleanView)
        #expect(settings.overlays.showsGrid)
        #expect(settings.fastShutter == .freezeMotion)
        #expect(settings.flashMode == .on)
        #expect(settings.torchLevel == 0.5)
        #expect(settings.showsLiveActivity)
        #expect(!settings.reload())
    }
}

/// An optional type, whatever it wraps, for looking at a property's type.
private protocol OptionalType {
    /// The type it wraps.
    static var wrapped: Any.Type { get }
}

extension Optional: OptionalType {
    static var wrapped: Any.Type { Wrapped.self }
}

@MainActor
struct NopeSettingsSnapshotTests {
    @Test func snapshotCarriesEverySettingToAnotherStore() throws {
        let app = ScratchDefaults()
        let settings = NopeSettings(defaults: app.defaults)
        settings.setNightMode(true)
        settings.setFormat(.jpeg, isSelected: true)
        settings.setMetadataItem(.lensMakeAndModel, isIncluded: true)
        settings.setSignsPhotos(false)
        settings.setFlashMode(.auto)
        app.defaults.set("not a setting", forKey: "SomethingElse")

        let snapshot = try settings.makeSnapshot()
        let lockScreen = ScratchDefaults()
        lockScreen.defaults.set(true, forKey: "NopeSettings.startsInCleanView")
        let locked = NopeSettings(defaults: lockScreen.defaults)
        #expect(locked.startsInCleanView)

        #expect(locked.apply(snapshot))
        #expect(locked.isNightModeOn)
        #expect(locked.formats.contains(.jpeg))
        #expect(locked.metadata.isOn(.lensMakeAndModel))
        #expect(!locked.signsPhotos)
        #expect(locked.flashMode == .auto)
        // A setting missing from the snapshot goes back to its default.
        #expect(!locked.startsInCleanView)
        #expect(lockScreen.defaults.object(forKey: "SomethingElse") == nil)
    }

    /// The choice whose stored name is longest.
    private static func longest<Choice: CaseIterable & RawRepresentable>(_: Choice.Type) -> Choice
    where Choice.RawValue == String {
        Choice.allCases.max { $0.rawValue.count < $1.rawValue.count }!
    }

    /// A stand-in for a setting this test doesn't set: 64 characters, longer than any Boolean,
    /// number or choice name the settings store (checked below).
    private static let placeholder = String(repeating: "x", count: 64)

    /// Whether a value of a type is always short in the store, so ``placeholder`` can stand for it: a
    /// Boolean, a number or a case of a choice. Text, collections and structures aren't.
    ///
    /// - Parameter type: The type of a ``NopeSettings`` property.
    private static func isShortValue(_ type: Any.Type) -> Bool {
        let type = (type as? any OptionalType.Type)?.wrapped ?? type
        return type is Bool.Type || type is any BinaryInteger.Type || type is any BinaryFloatingPoint.Type
            || (type is any CaseIterable.Type && type is any RawRepresentable.Type)
    }

    @Test func aPlaceholderStandsOnlyForShortValues() {
        for type: Any.Type in [Bool.self, Int.self, Double.self, FlashMode.self, FlashMode?.self] {
            #expect(Self.isShortValue(type), "\(type)")
        }
        // The types of `interval`, `video`, `save` and `photoSizes`, and text of any length.
        for type: Any.Type in [
            IntervalSettings?.self, VideoSettings.self, SaveSettings.self, [Lens.ID: PhotoDimensions].self, String.self,
            Data.self,
        ] {
            #expect(!Self.isShortValue(type), "\(type)")
        }
    }

    /// The size check of issue #134: the full copy, every setting at its longest value, is at most
    /// 3,584 of the system's 4,096 bytes once encoded as the app context holds it
    /// (``LockScreenSettingsCopy``), so a release can't reach the "too large" notice and settings
    /// added later still fit.
    ///
    /// Up to 1.2 the check allowed 2,048 bytes, half the limit, a margin of the app's own. The copy
    /// met it only because the check left out moved overlays and counted the interval settings with
    /// ``placeholder``. With both at their longest, and before the Lock Screen camera had Video, 625 readings in 25 launches gave 2,352 to 2,421
    /// bytes, 2,385 in the middle (Simulator, 2026-12-24). The size differs between readings because
    /// the order of the keys does; the check holds for each reading. With the video settings that
    /// camera uses, the copyright line and the live aids of 1.3.0, eight launches gave 3,039 to 3,091 bytes
    /// (Simulator, 2026-12-26), so the check allows seven eighths of the limit instead of the three
    /// quarters it allowed until then. Photo sizes are counted for four
    /// lenses, the most a supported iPhone has: three at the rear and one at the front, or two and
    /// two on iPhone Duo. The app still never sends a copy over 4,096 bytes
    /// (``NopeSettingsSnapshot/appContextLimit``).
    ///
    /// Every setting is found by enumeration, not listed here: each stored property of
    /// ``NopeSettings`` (the same reflection the presets tests use) must have a key in the copy, and
    /// one this test doesn't set to its longest value (a setting added later) is counted with
    /// ``placeholder`` under its key. A placeholder can stand only for one short value
    /// (``isShortValue(_:)``): a new setting of any other type, stored as JSON like `save` and
    /// `photoSizes`, fails the test until it is set to its largest value here.
    @Test func theFullCopyIsAtMostSevenEighthsOfTheAppContextLimit() throws {
        let app = ScratchDefaults()
        let settings = NopeSettings(defaults: app.defaults)
        for format in PhotoFormat.allCases { settings.setFormat(format, isSelected: true) }
        settings.setRemovesAllOptionalDetails(false)
        for item in MetadataItem.allCases { settings.setMetadataItem(item, isIncluded: true) }
        // A full copyright line that zlib can't shorten much: 90 different characters, then some again.
        settings.setCopyrightNotice(
            String((0..<CopyrightLine.maximumByteCount).map { Character(UnicodeScalar(UInt8(33 + $0 * 37 % 90))) }))
        #expect(settings.metadata.copyrightNotice.utf8.count == CopyrightLine.maximumByteCount)
        settings.setSignsPhotos(true)
        settings.setWritesColorSpaceTags(false)
        settings.setWritesRAWPreview(false)
        settings.setRAWPairing(.heif)
        settings.setMirrorsFrontCamera(true)
        var files = DevelopedFileOptions()
        files.heifQuality = Self.longest(CompressionQuality.self)
        files.jpegQuality = Self.longest(CompressionQuality.self)
        files.heifBitDepth = HEIFBitDepth.allCases.max { $0.rawValue < $1.rawValue }!
        files.colorSpace = Self.longest(OutputColorSpace.self)
        files.size = OutputSize.allCases.filter { $0 != .full }.max { $0.rawValue.count < $1.rawValue.count }!
        settings.setFileOptions(files)
        settings.setShowsManualControls(true)
        settings.setStartsInCleanView(true)
        var overlays = OverlayOptions()
        overlays.showsGrid = true
        overlays.gridStyle = Self.longest(GridStyle.self)
        overlays.showsLevel = true
        overlays.showsFocusPeaking = true
        overlays.focusPeakingColor = Self.longest(FocusPeakingColor.self)
        overlays.focusPeakingStrength = Self.longest(FocusPeakingStrength.self)
        overlays.showsHistogram = true
        overlays.showsWaveform = true
        overlays.waveformStyle = Self.longest(WaveformStyle.self)
        overlays.showsVectorscope = true
        overlays.showsLiveReadout = true
        overlays.showsZebras = true
        overlays.zebraLevel = Self.longest(ZebraLevel.self)
        overlays.showsFalseColor = true
        // Every overlay moved in every layout, no place twice.
        for (row, overlay) in MovableOverlay.allCases.enumerated() {
            for (column, layout) in OverlayLayout.allCases.enumerated() {
                overlays.places[overlay, layout] = OverlayPlace(
                    x: 0.137 + 0.211 * Double(column) + 0.043 * Double(row), y: 0.891 - 0.173 * Double(row) - 0.059 * Double(column))
            }
        }
        settings.setOverlays(overlays)
        settings.setFastShutter(Self.longest(FastShutter.self))
        settings.setFlashMode(Self.longest(FlashMode.self))
        settings.setTorchLevel(0.123456789)
        settings.setNightMode(true)
        settings.setTintsViewfinderInNightMode(true)
        settings.setKeepsScreenOn(true)
        settings.setDimAfter(Self.longest(DimAfter.self))
        settings.setKeepsNightModeAfterAstro(true)
        settings.setShowsLiveActivity(true)
        settings.setFollowsFaces(false)
        settings.setSmoothsPhotoFocus(true)
        settings.setStabilizesLens(true)
        for item in CaptureControlItem.allCases { settings.setCaptureControl(item, isOn: true) }
        settings.setOffersControlsLock(true)
        settings.setPinch(Self.longest(PinchAction.self))
        for mode in ShootingMode.allCases { settings.setShootingMode(mode, isShown: false) }
        settings.setShowsSteadyHint(false)
        settings.setShowsCloseUpHint(false)
        settings.storeRememberedDrive(
            RememberedDrive(
                timerDelay: .tenSeconds, burstSpeed: Self.longest(BurstSpeed.self), startsOnTimer: true,
                interval: IntervalSettings(
                    interval: 1234.5678901234567, count: 987, stopAfter: Self.longest(IntervalSettings.StopAfter.self),
                    duration: 76543.210987654321, startDelay: .tenSeconds, stopsOnLowBattery: false, checksStorage: false,
                    retakesInterruptedPhotos: false, showsEstimate: false)))
        settings.setWhenSharing(Self.longest(WhenSharing.self))
        settings.setNeutralFileNames(true)
        settings.setShowsNoRAWOnLensButtons(false)
        settings.setShowsFocalLengths(true)
        settings.setCorrectsDistortion(true)
        settings.setMeterMatch(MeterMatch(thirds: -6))
        settings.setLastPhotoOpens(Self.longest(LastPhotoOpens.self))
        settings.setCustomColor(NopeRGB(hex: 0x12_34_56), for: .background)
        settings.setCustomColor(NopeRGB(hex: 0xFE_DC_BA), for: .foreground)
        settings.setAppearance("purpleAndYellow")  // Photivra Nope Camera's longest identifier
        settings.setShutterSound(true)
        settings.setOverlayOpacity(.solid)
        settings.setCleanViewTools(CleanViewTools(photo: .all, video: .all))
        settings.setHiddenManualControls([.exposureCompensation, .aperture, .shutter, .focus, .whiteBalance])
        settings.setShowsProcessedMarker(false)
        settings.setAssistantAccess(true)
        settings.setAssistantAsk(Self.longest(AssistantAskLevel.self))
        settings.setVideo(Self.longestVideo(factory: settings.factoryVideo))
        settings.setPhotoDrive(UUID().uuidString)
        settings.setCameraMode(Self.longest(CameraMode.self))
        settings.setCameraModeOffer(Self.longest(CameraModeOffer.self))
        // A larger size for every lens kind, under identifiers as long as AVFoundation's
        // `uniqueID` ("com.apple.avfoundation.avcapturedevice.built-in_video:0").
        for (index, kind) in Lens.Kind.allCases.enumerated() {
            let sizes = [PhotoDimensions(width: 4032, height: 3024), PhotoDimensions(width: 8064, height: 6048)]
            let lens = Lens(
                id: "com.apple.avfoundation.avcapturedevice.built-in_video:\(index)", kind: kind, bayerRAWFormat: nil,
                photoDimensions: sizes)
            settings.setPhotoSize(sizes[1], for: lens)
        }

        var values = try #require(settings.makeLockScreenSnapshot().storedValues())
        // The waveform's and the vectorscope's places stay out of this copy, to keep it under the
        // limit; the other overlays' places, and the two graphs' switches and style, are in it.
        let places = try #require(values[OverlayOptions.placesKey] as? String)
        #expect(!places.contains("wave@") && !places.contains("scope@"))
        #expect(places.contains("histogram@upright=") && places.contains("legend@") && places.contains("readout@"))
        #expect(values["NopeSettings.overlays.showsWaveform"] as? Bool == true)
        #expect(values["NopeSettings.overlays.waveformStyle"] as? String == Self.longest(WaveformStyle.self).rawValue)
        #expect(values["NopeSettings.overlays.showsVectorscope"] as? Bool == true)
        let whole = try #require(
            PropertyListSerialization.propertyList(from: settings.makeSnapshot().values, format: nil) as? [String: Any])
        #expect((whole[OverlayOptions.placesKey] as? String)?.contains("wave@sideways=") == true, "presets keep them")
        // The placeholder is longer than every value this test set that isn't JSON or a list of places.
        // A list of names, as the Camera Control settings are stored, counts as its names: its
        // description adds brackets, line breaks and indents that aren't in the store.
        for (key, value) in values where !(value is Data) && key != OverlayOptions.placesKey {
            let text = (value as? [String])?.joined(separator: ",") ?? String(describing: value)
            #expect(text.count < Self.placeholder.count, "\(key)")
        }
        // Every setting, by enumeration: one without a key in the copy is counted at the
        // placeholder's length.
        // `appValues` holds the settings of an app built on the package, which keeps them small itself
        // (docs/STORED-DATA.md); Photivra Nope Camera has none.
        let notSettings: Set<String> = [
            "store", "configuration", "$observationRegistrar", "isNightModeFromAstro", "recordRun", "factoryVideo", "appValues",
            // Kept outside the settings' prefix, so no copy holds them (`UnrecognizedEntryNotesTests`).
            "notesUnrecognizedEntries", "notedUnrecognizedEntries",
        ]
        let properties = Mirror(reflecting: settings).children.compactMap { child in
            child.label.map { (name: $0.hasPrefix("_") ? String($0.dropFirst()) : $0, type: type(of: child.value)) }
        }
        .filter { !notSettings.contains($0.name) }
        #expect(properties.count >= 20, "the enumeration found the settings")
        for property in properties {
            let key = SharedSettingsStore.keyPrefix + property.name
            let isStored = values.keys.contains { $0 == key || $0.hasPrefix(key + ".") }
            guard !isStored else { continue }
            #expect(
                Self.isShortValue(property.type),
                "\(property.name) can be longer than the placeholder: set it to its largest value above")
            values[key] = Self.placeholder
        }
        // The keys as the copy writes them.
        let short = values.map { key, value in
            (key.hasPrefix(SharedSettingsStore.keyPrefix) ? "." + key.dropFirst(SharedSettingsStore.keyPrefix.count) : key, value)
        }
        let full = NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(
                fromPropertyList: Dictionary(uniqueKeysWithValues: short), format: .binary, options: 0))

        let size = try LockScreenSettingsCopy(full).encodedSize()
        #expect(size <= 3584, "the full copy is \(size) bytes")
        #expect(size < (try full.encodedSize()), "compressed: smaller than the form 1.0.0 wrote")
        #expect(NopeSettingsSnapshot.appContextLimit == 4096)
    }

    /// Every video setting the Lock Screen camera's copy holds, different from the factory's and as
    /// long as it gets.
    private static func longestVideo(factory: VideoSettings) -> VideoSettings {
        var video = factory
        video.format = Self.longest(VideoFormat.self)
        video.resolution = Self.longest(VideoResolution.self)
        video.frameRate = .fps23_98
        video.keepsShutterAngle.toggle()
        video.stabilization = Self.longest(VideoStabilization.self)
        video.reducesLowLightNoise.toggle()
        video.smoothsFocus.toggle()
        video.locksExposureAndWhiteBalance.toggle()
        video.recordsSound.toggle()
        video.soundChannels = .mono
        video.recordsUncompressedSound.toggle()
        video.usesSystemSoundProcessing.toggle()
        // As a USB microphone's `AVAudioSessionPortDescription.uid`, which is longer than a built-in one's.
        video.microphoneID = "AppleUSBAudioEngine:Manufacturer Name:Microphone Model Name:0123456789ABCDEF:1"
        video.microphoneDirection = .bottom
        video.inputGain = 0.123456789012
        video.monitorsSound.toggle()
        video.monitorVolume = 0.987654321098
        video.timecode = .recordRun
        video.showsTimecode.toggle()
        video.showsShutterAngle.toggle()
        video.showsCleanMonitorPicture.toggle()
        video.slowMotionPlayback = .markedAsSlowMotion
        video.isTimeLapse.toggle()
        video.timeLapseInterval = 12.345678901234
        video.timeLapsePlaybackRate = 25
        video.photoWhileRecording = .heif
        video.frameGuide = Self.longest(VideoSettings.FrameGuide.self)
        video.showsSafeArea.toggle()
        video.viewfinderLook = .normalContrast
        video.showsRedFrame.toggle()
        video.showsFlickerHint.toggle()
        video.showsTooBrightHint.toggle()
        video.recordsInThemeColor.toggle()
        return video
    }

    /// The Lock Screen camera's copy writes its keys short, to stay under Apple's limit; both forms give the
    /// stored keys, and the copy of an earlier version is still read.
    @Test func theLockScreenCopyWritesItsKeysShort() throws {
        let settings = NopeSettings(defaults: ScratchDefaults().defaults)
        settings.setNightMode(true)
        settings.setOverlayOpacity(.solid)
        let copy = try settings.makeLockScreenSnapshot(), whole = try settings.makeSnapshot()
        let written = try #require(PropertyListSerialization.propertyList(from: copy.values, format: nil) as? [String: Any])
        #expect(!written.isEmpty && written.keys.allSatisfy { $0.hasPrefix(".") })
        #expect(copy.values.count < whole.values.count)
        #expect(try #require(copy.storedValues()) as NSDictionary == #require(whole.storedValues()) as NSDictionary)
        for snapshot in [copy, whole] {
            let lockScreen = NopeSettings(defaults: ScratchDefaults().defaults)
            #expect(lockScreen.applyLockScreenCopy(snapshot))
            #expect(lockScreen.isNightModeOn && lockScreen.overlayOpacity == .solid)
        }
        let other = NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(fromPropertyList: ["other": 1], format: .binary, options: 0))
        #expect(other.storedValues()?.keys.first == "other", "no setting's key")
        #expect(NopeSettingsSnapshot(values: Data("nope".utf8)).storedValues() == nil)
    }

    /// The one settings key without the prefix keeps its name in the copy, and a key in both forms is
    /// one value.
    @Test func aKeyWithoutThePrefixKeepsItsName() throws {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        store.set(true, forKey: NopeSettings.Key.legacyManualControls)
        let copy = try settings.makeLockScreenSnapshot()
        let written = try #require(PropertyListSerialization.propertyList(from: copy.values, format: nil) as? [String: Any])
        #expect(written[NopeSettings.Key.legacyManualControls] as? Bool == true)
        let stored = try #require(copy.storedValues())
        #expect(stored[NopeSettings.Key.legacyManualControls] as? Bool == true)

        let key = SharedSettingsStore.keyPrefix + "twice"
        let both = NopeSettingsSnapshot(
            values: try PropertyListSerialization.data(fromPropertyList: [".twice": 1, key: 1], format: .binary, options: 0))
        let one = try #require(both.storedValues())
        #expect(one.count == 1 && one[key] as? Int == 1)
    }

    @Test func unreadableSnapshotChangesNothing() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        settings.setNightMode(true)
        #expect(!settings.apply(NopeSettingsSnapshot(values: Data("nope".utf8))))
        #expect(settings.isNightModeOn)
    }

    @Test func snapshotRoundTripsThroughJSON() throws {
        let snapshot = NopeSettingsSnapshot(values: Data([1, 2, 3]))
        let decoded = try JSONDecoder().decode(NopeSettingsSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(decoded == snapshot)
    }

    @Test func snapshotOfAStoreThatHoldsSomethingElse() {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        // Not a property list value: NopeSettings never stores one, but the snapshot reports it.
        scratch.defaults.set(["NopeSettings.bad": "x"], forKey: "NopeSettings.nested")
        #expect((try? settings.makeSnapshot()) != nil)
    }
}

@MainActor
struct SharedSettingsSyncTests {
    /// Another process's change, signalled and reloaded: a torch level no earlier step used.
    /// The reload task takes signals in order, after the main-actor work queued before it, so
    /// once the level shows, everything queued earlier has run. Two rounds, because that work
    /// may queue more (a reported change).
    ///
    /// - Parameters:
    ///   - scratch: The store.
    ///   - settings: The settings being kept in step.
    ///   - signal: The signal.
    ///   - rounds: The round numbers to use, distinct within a test.
    static func reloadAfterQueuedWork(
        _ scratch: ScratchDefaults, _ settings: NopeSettings, _ signal: FakeChangeSignal, rounds: [Int]
    ) async {
        for round in rounds {
            let level = 0.1 + Double(round) / 100
            NopeSettings(defaults: scratch.makeSecondHandle()).setTorchLevel(level)
            signal.deliverFromAnotherProcess()
            #expect(await eventually { settings.torchLevel == level })
        }
    }

    @Test func ownChangesArePostedAndReported() async {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let signal = FakeChangeSignal()
        var changes = 0
        let sync = SharedSettingsSync(settings: settings, signal: signal) { changes += 1 }

        settings.setNightMode(true)
        // Posted before the setter returns, so a short-lived control intent posts it too.
        #expect(signal.posts >= 1)
        #expect(await eventually { changes == 1 })

        // Several values written together are reported once: after the work they queued has
        // run (and two reloads, each reported), there is one more change, not several.
        settings.setOverlays(OverlayOptions())
        #expect(signal.posts > 2)
        await Self.reloadAfterQueuedWork(scratch, settings, signal, rounds: [1, 2])
        #expect(changes == 4, "changes: \(changes)")
        withExtendedLifetime(sync) {}
    }

    @Test func anotherProcessesChangeReloads() async {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let signal = FakeChangeSignal()
        var changes = 0
        let sync = SharedSettingsSync(settings: settings, signal: signal) { changes += 1 }

        // Another process (here, another `UserDefaults` object for the same store) turns night
        // mode on; its write isn't this store object's change.
        NopeSettings(defaults: scratch.makeSecondHandle()).setNightMode(true)
        #expect(!settings.isNightModeOn)
        signal.deliverFromAnotherProcess()
        #expect(await eventually { settings.isNightModeOn })
        #expect(changes == 1, "changes: \(changes)")

        // A signal that changes nothing, such as the echo of this process's own, isn't reported:
        // the next signal, which changes something, is taken after it and is the only report.
        signal.deliverFromAnotherProcess()
        await Self.reloadAfterQueuedWork(scratch, settings, signal, rounds: [1])
        #expect(changes == 2, "changes: \(changes)")
        withExtendedLifetime(sync) {}
    }

    @Test func syncWithoutAChangeHandler() async {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let signal = FakeChangeSignal()
        let sync = SharedSettingsSync(settings: settings, signal: signal)
        settings.setNightMode(true)
        #expect(signal.posts >= 1)
        // The default handler runs (and does nothing) once the queued work has run.
        await Self.reloadAfterQueuedWork(scratch, settings, signal, rounds: [1, 2])
        withExtendedLifetime(sync) {}
    }

    @Test func releasingTheSyncStopsIt() async {
        let scratch = ScratchDefaults()
        let settings = NopeSettings(defaults: scratch.defaults)
        let signal = FakeChangeSignal()
        var sync: SharedSettingsSync? = SharedSettingsSync(settings: settings, signal: signal)
        #expect(sync != nil)
        #expect(!signal.listenerEnded)
        sync = nil
        // The reload task is cancelled, so it stops listening; a later signal reaches no one.
        #expect(await eventually { signal.listenerEnded })
        NopeSettings(defaults: scratch.defaults).setNightMode(true)
        signal.deliverFromAnotherProcess()
        #expect(!settings.isNightModeOn)
        // The store object's own changes are no longer posted either: the observer is gone.
        settings.setTorchLevel(0.9)
        #expect(signal.posts == 0)
    }

    @Test func releasedSettingsEndTheReloads() async {
        let scratch = ScratchDefaults()
        let signal = FakeChangeSignal()
        var changes = 0
        var settings: NopeSettings? = NopeSettings(defaults: scratch.defaults)
        let sync = SharedSettingsSync(settings: settings!, signal: signal) { changes += 1 }
        settings = nil
        NopeSettings(defaults: scratch.makeSecondHandle()).setNightMode(true)
        signal.deliverFromAnotherProcess()
        // The next signal finds the settings gone and ends the reload task.
        #expect(await eventually { signal.listenerEnded })
        #expect(changes == 0)
        withExtendedLifetime(sync) {}
    }
}

struct DarwinSettingsChangeSignalTests {
    @Test func signalReachesListeners() async {
        let signal = DarwinSettingsChangeSignal(name: "NopeSharedSettingsTests.\(UUID().uuidString)")
        let second = DarwinSettingsChangeSignal(name: signal.name)
        let heard = Task {
            var count = 0
            for await _ in signal.changes() {
                count += 1
                break
            }
            return count
        }
        let alsoHeard = Task {
            for await _ in second.changes() { return true }
            return false
        }
        // Repeat the post until the listeners are registered.
        let poster = Task {
            while !Task.isCancelled {
                signal.post()
                try? await Task.sleep(for: .milliseconds(20))
            }
        }
        #expect(await heard.value == 1)
        #expect(await alsoHeard.value)
        poster.cancel()
    }

    @Test func endedStreamsStopListening() async {
        let name = "NopeSharedSettingsTests.\(UUID().uuidString)"
        let listening = Task {
            for await _ in DarwinSettingsChangeSignal(name: name).changes() {}
        }
        try? await Task.sleep(for: .milliseconds(20))
        listening.cancel()
        await listening.value
        DarwinNotificationListeners.shared.deliver(name)
        DarwinNotificationListeners.shared.deliver(nil)
    }
}
