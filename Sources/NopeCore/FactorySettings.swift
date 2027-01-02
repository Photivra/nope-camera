import Foundation

/// Every setting's value before the person changes it, written out by an app (decision 211,
/// question 7 (a)): one field per setting ``NopeSettings`` stores, each required, so a setting an
/// app leaves out is a compile error rather than a value the package chose.
///
/// Stability: stable since 1.2.
///
/// An app turns it into its ``NopeConfiguration/factorySettings`` with
/// ``NopeSettingsSnapshot/init(factory:)``. A setting added to the package later is a new field
/// here, which every app then has to write out. Assistant Access, Shutter Sound, When Sharing,
/// Neutral File Names, the hidden shooting modes, Last Photo Opens and Calibration are part
/// of it too, although no preset stores them: they are still settings with a first value.
///
/// Privacy rule (AGENTS.md, "Fail closed"): whatever the app writes here, stored save settings
/// that can't be read fall back to ``SaveSettings/init()``, the most private choice.
///
/// ```swift
/// var values = FactorySettings(...)          // every field written out
/// values.isNightModeOn = true                 // an app that opens in night mode
/// let snapshot = NopeSettingsSnapshot(factory: values)
/// ```
public struct FactorySettings: Equatable, Sendable {
    /// The save settings: the formats, the metadata switches, the developed look, the RAW
    /// pairing, front-camera mirroring and the copies' file options (``NopeSettings/save``).
    /// ``SaveSettings/init()`` leaves the pairing, mirroring and file options unset, so they read
    /// as their built-in values and are stored only once the person changes them.
    public var save: SaveSettings
    /// Whether the manual controls are shown (``NopeSettings/showsManualControls``).
    public var showsManualControls: Bool
    /// Whether the camera opens in the clean view (``NopeSettings/startsInCleanView``).
    public var startsInCleanView: Bool
    /// What tapping the last photo opens (``NopeSettings/lastPhotoOpens``).
    public var lastPhotoOpens: LastPhotoOpens
    /// The viewfinder overlays (``NopeSettings/overlays``).
    public var overlays: OverlayOptions
    /// How solid the backgrounds over the live picture are (``NopeSettings/overlayOpacity``).
    public var overlayOpacity: OverlayOpacity
    /// The viewfinder tools that stay while the controls are hidden (``NopeSettings/cleanViewTools``).
    public var cleanViewTools: CleanViewTools
    /// The fast-shutter choice of full auto (``NopeSettings/fastShutter``).
    public var fastShutter: FastShutter
    /// When the flash fires (``NopeSettings/flashMode``).
    public var flashMode: FlashMode
    /// The torch's brightness, 0 to 1, clamped as ``LightModel`` does (``NopeSettings/torchLevel``).
    public var torchLevel: Double
    /// Whether night mode is on (``NopeSettings/isNightModeOn``).
    public var isNightModeOn: Bool
    /// Whether night mode tints the viewfinder (``NopeSettings/tintsViewfinderInNightMode``).
    public var tintsViewfinderInNightMode: Bool
    /// Whether the screen stays on (``NopeSettings/keepsScreenOn``).
    public var keepsScreenOn: Bool
    /// When the screen dims (``NopeSettings/dimAfter``).
    public var dimAfter: DimAfter
    /// Whether night mode stays on after Astro (``NopeSettings/keepsNightModeAfterAstro``).
    public var keepsNightModeAfterAstro: Bool
    /// Whether an interval series shows a Live Activity (``NopeSettings/showsLiveActivity``).
    public var showsLiveActivity: Bool
    /// Whether focus follows faces (``NopeSettings/followsFaces``).
    public var followsFaces: Bool
    /// Whether autofocus moves the lens more slowly in Photo (``NopeSettings/smoothsPhotoFocus``).
    public var smoothsPhotoFocus: Bool
    /// Whether photos ask the camera to hold the lens steady (``NopeSettings/stabilizesLens``).
    public var stabilizesLens: Bool
    /// What a light press of the capture button offers (``NopeSettings/captureControlItems``).
    public var captureControlItems: [CaptureControlItem]
    /// Whether the interface offers the lock of the controls (``NopeSettings/offersControlsLock``).
    public var offersControlsLock: Bool
    /// What a pinch on the viewfinder does (``NopeSettings/pinch``).
    public var pinch: PinchAction
    /// The shooting modes hidden from the drive menu (``NopeSettings/hiddenDriveModes``). Single
    /// is never hidden, whatever this holds.
    public var hiddenDriveModes: Set<ShootingMode>
    /// The manual controls left out of the row (``NopeSettings/hiddenManualControls``). A value that
    /// holds every control hides none.
    public var hiddenManualControls: Set<ManualControl>
    /// The self-timer's delay (``NopeSettings/timerDelay``).
    public var timerDelay: SelfTimerDelay
    /// The burst's speed (``NopeSettings/burstSpeed``).
    public var burstSpeed: BurstSpeed
    /// Whether the camera opens on Timer (``NopeSettings/startsOnTimer``).
    public var startsOnTimer: Bool
    /// The interval series the camera starts from (``NopeSettings/interval``, issue #274), or
    /// `nil` for none: the camera then keeps its own (``CameraSetup/intervalSettings``).
    public var interval: IntervalSettings?
    /// Whether the steady hint is shown (``NopeSettings/showsSteadyHint``).
    public var showsSteadyHint: Bool
    /// Whether the close-up hint is shown (``NopeSettings/showsCloseUpHint``).
    public var showsCloseUpHint: Bool
    /// The app's appearance, or `nil` for none (``NopeSettings/appearance``).
    public var appearance: AppearanceIdentifier?
    /// The person's custom colors (``NopeSettings/customColors``).
    public var customColors: ThemeCustomColors
    /// Whether the shutter makes its sound (``NopeSettings/shutterSound``).
    public var shutterSound: Bool
    /// What a share sends (``NopeSettings/whenSharing``).
    public var whenSharing: WhenSharing
    /// Whether shared files get neutral names (``NopeSettings/neutralFileNames``).
    public var neutralFileNames: Bool
    /// Whether the processed marker is shown (``NopeSettings/showsProcessedMarker``).
    public var showsProcessedMarker: Bool
    /// Whether the lens buttons say "No RAW" (``NopeSettings/showsNoRAWOnLensButtons``).
    public var showsNoRAWOnLensButtons: Bool
    /// Whether the lens buttons show focal lengths in millimeters
    /// (``NopeSettings/showsFocalLengths``).
    public var showsFocalLengths: Bool
    /// The photo size chosen per lens; an empty dictionary is every lens at its default size
    /// (``NopeSettings/photoSizes``).
    public var photoSizes: [Lens.ID: PhotoDimensions]
    /// Whether Siri and Shortcuts may act (``NopeSettings/assistantAccess``).
    public var assistantAccess: Bool
    /// How often Siri and Shortcuts ask first (``NopeSettings/assistantAsk``).
    public var assistantAsk: AssistantAskLevel
    /// Whether a processed photo keeps the camera's geometric distortion correction on, on a lens
    /// that lets apps turn it off (``NopeSettings/correctsDistortion``; decision 211, item A7).
    /// It never changes a DNG: RAW captures never have the correction applied
    /// (``DistortionCorrection``).
    public var correctsDistortion: Bool
    /// Calibration: the stops the Light Meter adds to its reading
    /// (``NopeSettings/meterMatch``; issue #391).
    public var meterMatch: MeterMatch
    /// Every video choice (``NopeSettings/video``; issue #22).
    public var video: VideoSettings
    /// Whether the camera opens in Photo or Video (``NopeSettings/cameraMode``).
    public var cameraMode: CameraMode
    /// The modes the camera offers (``NopeSettings/cameraModeOffer``).
    public var cameraModeOffer: CameraModeOffer

    /// Creates the values. Every argument is required: the package chooses none.
    ///
    /// - Parameters:
    ///   - save: See ``save``.
    ///   - showsManualControls: See ``showsManualControls``.
    ///   - startsInCleanView: See ``startsInCleanView``.
    ///   - lastPhotoOpens: See ``lastPhotoOpens``.
    ///   - overlays: See ``overlays``.
    ///   - overlayOpacity: See ``overlayOpacity``.
    ///   - cleanViewTools: See ``cleanViewTools``.
    ///   - fastShutter: See ``fastShutter``.
    ///   - flashMode: See ``flashMode``.
    ///   - torchLevel: See ``torchLevel``; 0 to 1.
    ///   - isNightModeOn: See ``isNightModeOn``.
    ///   - tintsViewfinderInNightMode: See ``tintsViewfinderInNightMode``.
    ///   - keepsScreenOn: See ``keepsScreenOn``.
    ///   - dimAfter: See ``dimAfter``.
    ///   - keepsNightModeAfterAstro: See ``keepsNightModeAfterAstro``.
    ///   - showsLiveActivity: See ``showsLiveActivity``.
    ///   - followsFaces: See ``followsFaces``.
    ///   - smoothsPhotoFocus: See ``smoothsPhotoFocus``.
    ///   - stabilizesLens: See ``stabilizesLens``.
    ///   - captureControlItems: See ``captureControlItems``.
    ///   - offersControlsLock: See ``offersControlsLock``.
    ///   - pinch: See ``pinch``.
    ///   - hiddenDriveModes: See ``hiddenDriveModes``.
    ///   - hiddenManualControls: See ``hiddenManualControls``.
    ///   - timerDelay: See ``timerDelay``.
    ///   - burstSpeed: See ``burstSpeed``.
    ///   - startsOnTimer: See ``startsOnTimer``.
    ///   - interval: See ``interval``.
    ///   - showsSteadyHint: See ``showsSteadyHint``.
    ///   - showsCloseUpHint: See ``showsCloseUpHint``.
    ///   - appearance: See ``appearance``.
    ///   - customColors: See ``customColors``.
    ///   - shutterSound: See ``shutterSound``.
    ///   - whenSharing: See ``whenSharing``.
    ///   - neutralFileNames: See ``neutralFileNames``.
    ///   - showsProcessedMarker: See ``showsProcessedMarker``.
    ///   - showsNoRAWOnLensButtons: See ``showsNoRAWOnLensButtons``.
    ///   - showsFocalLengths: See ``showsFocalLengths``.
    ///   - photoSizes: See ``photoSizes``.
    ///   - assistantAccess: See ``assistantAccess``.
    ///   - assistantAsk: See ``assistantAsk``.
    ///   - correctsDistortion: See ``correctsDistortion``.
    ///   - meterMatch: See ``meterMatch``.
    ///   - video: See ``video``.
    ///   - cameraMode: See ``cameraMode``.
    ///   - cameraModeOffer: See ``cameraModeOffer``.
    public init(
        save: SaveSettings, showsManualControls: Bool, startsInCleanView: Bool, lastPhotoOpens: LastPhotoOpens,
        overlays: OverlayOptions, overlayOpacity: OverlayOpacity, cleanViewTools: CleanViewTools, fastShutter: FastShutter, flashMode: FlashMode, torchLevel: Double, isNightModeOn: Bool,
        tintsViewfinderInNightMode: Bool, keepsScreenOn: Bool, dimAfter: DimAfter, keepsNightModeAfterAstro: Bool,
        showsLiveActivity: Bool, followsFaces: Bool, smoothsPhotoFocus: Bool, stabilizesLens: Bool,
        captureControlItems: [CaptureControlItem], offersControlsLock: Bool, pinch: PinchAction,
        hiddenDriveModes: Set<ShootingMode>, hiddenManualControls: Set<ManualControl>,
        timerDelay: SelfTimerDelay, burstSpeed: BurstSpeed, startsOnTimer: Bool, interval: IntervalSettings?,
        showsSteadyHint: Bool, showsCloseUpHint: Bool,
        appearance: AppearanceIdentifier?, customColors: ThemeCustomColors, shutterSound: Bool, whenSharing: WhenSharing,
        neutralFileNames: Bool, showsProcessedMarker: Bool, showsNoRAWOnLensButtons: Bool, showsFocalLengths: Bool,
        photoSizes: [Lens.ID: PhotoDimensions], assistantAccess: Bool, assistantAsk: AssistantAskLevel,
        correctsDistortion: Bool, meterMatch: MeterMatch, video: VideoSettings, cameraMode: CameraMode,
        cameraModeOffer: CameraModeOffer
    ) {
        self.save = save
        self.showsManualControls = showsManualControls
        self.startsInCleanView = startsInCleanView
        self.lastPhotoOpens = lastPhotoOpens
        self.overlays = overlays
        self.overlayOpacity = overlayOpacity
        self.cleanViewTools = cleanViewTools
        self.fastShutter = fastShutter
        self.flashMode = flashMode
        self.torchLevel = torchLevel
        self.isNightModeOn = isNightModeOn
        self.tintsViewfinderInNightMode = tintsViewfinderInNightMode
        self.keepsScreenOn = keepsScreenOn
        self.dimAfter = dimAfter
        self.keepsNightModeAfterAstro = keepsNightModeAfterAstro
        self.showsLiveActivity = showsLiveActivity
        self.followsFaces = followsFaces
        self.smoothsPhotoFocus = smoothsPhotoFocus
        self.stabilizesLens = stabilizesLens
        self.captureControlItems = captureControlItems
        self.offersControlsLock = offersControlsLock
        self.pinch = pinch
        self.hiddenDriveModes = hiddenDriveModes
        self.hiddenManualControls = hiddenManualControls
        self.timerDelay = timerDelay
        self.burstSpeed = burstSpeed
        self.startsOnTimer = startsOnTimer
        self.interval = interval
        self.showsSteadyHint = showsSteadyHint
        self.showsCloseUpHint = showsCloseUpHint
        self.appearance = appearance
        self.customColors = customColors
        self.shutterSound = shutterSound
        self.whenSharing = whenSharing
        self.neutralFileNames = neutralFileNames
        self.showsProcessedMarker = showsProcessedMarker
        self.showsNoRAWOnLensButtons = showsNoRAWOnLensButtons
        self.showsFocalLengths = showsFocalLengths
        self.photoSizes = photoSizes
        self.assistantAccess = assistantAccess
        self.assistantAsk = assistantAsk
        self.correctsDistortion = correctsDistortion
        self.meterMatch = meterMatch
        self.video = video
        self.cameraMode = cameraMode
        self.cameraModeOffer = cameraModeOffer
    }
}

extension FactorySettings {
    /// Creates the values as 1.2 did, without the twelve that 1.3 added. They get the package's
    /// built-in values: ``overlayOpacity`` ``OverlayOpacity/solid``, ``cleanViewTools`` ``CleanViewTools/none``, ``smoothsPhotoFocus`` and ``stabilizesLens`` off, no ``captureControlItems``,
    /// no ``hiddenManualControls``,
    /// ``offersControlsLock`` off, ``showsCloseUpHint`` on, ``showsFocalLengths`` off,
    /// ``VideoSettings/neutral``,
    /// ``CameraMode/photo`` and ``CameraModeOffer/photoAndVideo``.
    ///
    /// - Parameters:
    ///   - save: See ``save``.
    ///   - showsManualControls: See ``showsManualControls``.
    ///   - startsInCleanView: See ``startsInCleanView``.
    ///   - lastPhotoOpens: See ``lastPhotoOpens``.
    ///   - overlays: See ``overlays``.
    ///   - fastShutter: See ``fastShutter``.
    ///   - flashMode: See ``flashMode``.
    ///   - torchLevel: See ``torchLevel``; 0 to 1.
    ///   - isNightModeOn: See ``isNightModeOn``.
    ///   - tintsViewfinderInNightMode: See ``tintsViewfinderInNightMode``.
    ///   - keepsScreenOn: See ``keepsScreenOn``.
    ///   - dimAfter: See ``dimAfter``.
    ///   - keepsNightModeAfterAstro: See ``keepsNightModeAfterAstro``.
    ///   - showsLiveActivity: See ``showsLiveActivity``.
    ///   - followsFaces: See ``followsFaces``.
    ///   - pinch: See ``pinch``.
    ///   - hiddenDriveModes: See ``hiddenDriveModes``.
    ///   - timerDelay: See ``timerDelay``.
    ///   - burstSpeed: See ``burstSpeed``.
    ///   - startsOnTimer: See ``startsOnTimer``.
    ///   - interval: See ``interval``.
    ///   - showsSteadyHint: See ``showsSteadyHint``.
    ///   - appearance: See ``appearance``.
    ///   - customColors: See ``customColors``.
    ///   - shutterSound: See ``shutterSound``.
    ///   - whenSharing: See ``whenSharing``.
    ///   - neutralFileNames: See ``neutralFileNames``.
    ///   - showsProcessedMarker: See ``showsProcessedMarker``.
    ///   - showsNoRAWOnLensButtons: See ``showsNoRAWOnLensButtons``.
    ///   - photoSizes: See ``photoSizes``.
    ///   - assistantAccess: See ``assistantAccess``.
    ///   - assistantAsk: See ``assistantAsk``.
    ///   - correctsDistortion: See ``correctsDistortion``.
    ///   - meterMatch: See ``meterMatch``.
    @available(
        *, deprecated,
        message: "Pass overlayOpacity, cleanViewTools, smoothsPhotoFocus, stabilizesLens, captureControlItems, offersControlsLock, hiddenManualControls, showsCloseUpHint, showsFocalLengths, video, cameraMode and cameraModeOffer too (docs/UPGRADING.md, 1.2 to 1.3)."
    )
    public init(
        save: SaveSettings, showsManualControls: Bool, startsInCleanView: Bool, lastPhotoOpens: LastPhotoOpens,
        overlays: OverlayOptions, fastShutter: FastShutter, flashMode: FlashMode, torchLevel: Double, isNightModeOn: Bool,
        tintsViewfinderInNightMode: Bool, keepsScreenOn: Bool, dimAfter: DimAfter, keepsNightModeAfterAstro: Bool,
        showsLiveActivity: Bool, followsFaces: Bool, pinch: PinchAction, hiddenDriveModes: Set<ShootingMode>,
        timerDelay: SelfTimerDelay, burstSpeed: BurstSpeed, startsOnTimer: Bool, interval: IntervalSettings?,
        showsSteadyHint: Bool,
        appearance: AppearanceIdentifier?, customColors: ThemeCustomColors, shutterSound: Bool, whenSharing: WhenSharing,
        neutralFileNames: Bool, showsProcessedMarker: Bool, showsNoRAWOnLensButtons: Bool,
        photoSizes: [Lens.ID: PhotoDimensions], assistantAccess: Bool, assistantAsk: AssistantAskLevel,
        correctsDistortion: Bool, meterMatch: MeterMatch
    ) {
        self.init(
            save: save, showsManualControls: showsManualControls, startsInCleanView: startsInCleanView,
            lastPhotoOpens: lastPhotoOpens, overlays: overlays, overlayOpacity: .solid, cleanViewTools: .none, fastShutter: fastShutter, flashMode: flashMode,
            torchLevel: torchLevel, isNightModeOn: isNightModeOn,
            tintsViewfinderInNightMode: tintsViewfinderInNightMode, keepsScreenOn: keepsScreenOn, dimAfter: dimAfter,
            keepsNightModeAfterAstro: keepsNightModeAfterAstro, showsLiveActivity: showsLiveActivity,
            followsFaces: followsFaces, smoothsPhotoFocus: false, stabilizesLens: false, captureControlItems: [], offersControlsLock: false, pinch: pinch, hiddenDriveModes: hiddenDriveModes, hiddenManualControls: [], timerDelay: timerDelay,
            burstSpeed: burstSpeed, startsOnTimer: startsOnTimer, interval: interval,
            showsSteadyHint: showsSteadyHint, showsCloseUpHint: true, appearance: appearance, customColors: customColors,
            shutterSound: shutterSound, whenSharing: whenSharing, neutralFileNames: neutralFileNames,
            showsProcessedMarker: showsProcessedMarker, showsNoRAWOnLensButtons: showsNoRAWOnLensButtons,
            showsFocalLengths: false, photoSizes: photoSizes, assistantAccess: assistantAccess, assistantAsk: assistantAsk,
            correctsDistortion: correctsDistortion, meterMatch: meterMatch, video: .neutral, cameraMode: .photo,
            cameraModeOffer: .photoAndVideo)
    }
}

extension FactorySettings {
    /// Every value as the person's settings hold it now, for comparing a configuration's values
    /// with another's (the app's unit tests compare its factory settings with the package's
    /// built-in values this way).
    ///
    /// - Parameter settings: The settings to read.
    @MainActor
    public init(_ settings: NopeSettings) {
        self.init(
            save: settings.save, showsManualControls: settings.showsManualControls,
            startsInCleanView: settings.startsInCleanView, lastPhotoOpens: settings.lastPhotoOpens,
            overlays: settings.overlays, overlayOpacity: settings.overlayOpacity, cleanViewTools: settings.cleanViewTools, fastShutter: settings.fastShutter, flashMode: settings.flashMode,
            torchLevel: settings.torchLevel, isNightModeOn: settings.isNightModeOn,
            tintsViewfinderInNightMode: settings.tintsViewfinderInNightMode, keepsScreenOn: settings.keepsScreenOn,
            dimAfter: settings.dimAfter, keepsNightModeAfterAstro: settings.keepsNightModeAfterAstro,
            showsLiveActivity: settings.showsLiveActivity, followsFaces: settings.followsFaces,
            smoothsPhotoFocus: settings.smoothsPhotoFocus, stabilizesLens: settings.stabilizesLens,
            captureControlItems: settings.captureControlItems, offersControlsLock: settings.offersControlsLock,
            pinch: settings.pinch,
            hiddenDriveModes: settings.hiddenDriveModes, hiddenManualControls: settings.hiddenManualControls, timerDelay: settings.timerDelay,
            burstSpeed: settings.burstSpeed, startsOnTimer: settings.startsOnTimer, interval: settings.interval,
            showsSteadyHint: settings.showsSteadyHint, showsCloseUpHint: settings.showsCloseUpHint,
            appearance: settings.appearance,
            customColors: settings.customColors, shutterSound: settings.shutterSound,
            whenSharing: settings.whenSharing, neutralFileNames: settings.neutralFileNames,
            showsProcessedMarker: settings.showsProcessedMarker,
            showsNoRAWOnLensButtons: settings.showsNoRAWOnLensButtons,
            showsFocalLengths: settings.showsFocalLengths, photoSizes: settings.photoSizes,
            assistantAccess: settings.assistantAccess, assistantAsk: settings.assistantAsk,
            correctsDistortion: settings.correctsDistortion, meterMatch: settings.meterMatch, video: settings.video,
            cameraMode: settings.cameraMode, cameraModeOffer: settings.cameraModeOffer)
    }
}

extension NopeSettingsSnapshot {
    /// A factory snapshot holding every value of `factory`, stored as ``NopeSettings`` stores
    /// each one, so ``NopeSettings`` reads exactly these values from it.
    ///
    /// The values are written under every settings key: the snapshot then holds every setting, so
    /// none reads as the package's built-in value. A nil ``FactorySettings/appearance`` or
    /// ``FactorySettings/interval`` is left out, as the settings never store one. The save settings carry the steady hint,
    /// the close-up hint, When Sharing and Neutral File Names of their own fields, as the setters keep them.
    ///
    /// - Parameter factory: Every setting's value.
    public init(factory: FactorySettings) {
        let store = InMemorySettingsStore()
        typealias Key = NopeSettings.Key
        var save = factory.save
        save.showsSteadyHint = factory.showsSteadyHint
        save.showsCloseUpHint = factory.showsCloseUpHint
        save.whenSharing = factory.whenSharing
        save.neutralFileNames = factory.neutralFileNames
        // Encoding a struct of Booleans, strings, numbers and sets of string-backed cases can't
        // fail, as NopeSettings.storeSave() relies on.
        store.set(try? JSONEncoder().encode(save), forKey: Key.save)
        store.set(factory.showsManualControls, forKey: Key.showsManualControls)
        store.set(factory.startsInCleanView, forKey: Key.startsInCleanView)
        store.set(factory.lastPhotoOpens.rawValue, forKey: Key.lastPhotoOpens)
        factory.overlays.store(in: store)
        store.set(factory.overlayOpacity.percent, forKey: Key.overlayOpacity)
        store.set(factory.cleanViewTools.storedValue, forKey: Key.cleanViewTools)
        store.set(factory.fastShutter.rawValue, forKey: Key.fastShutter)
        store.set(factory.flashMode.rawValue, forKey: Key.flashMode)
        store.set(LightModel.clampedTorchLevel(factory.torchLevel), forKey: Key.torchLevel)
        store.set(factory.isNightModeOn, forKey: Key.isNightModeOn)
        store.set(factory.tintsViewfinderInNightMode, forKey: Key.tintsViewfinderInNightMode)
        store.set(factory.keepsScreenOn, forKey: Key.keepsScreenOn)
        store.set(factory.dimAfter.rawValue, forKey: Key.dimAfter)
        store.set(factory.keepsNightModeAfterAstro, forKey: Key.keepsNightModeAfterAstro)
        store.set(factory.showsLiveActivity, forKey: Key.showsLiveActivity)
        store.set(factory.followsFaces, forKey: Key.followsFaces)
        store.set(factory.smoothsPhotoFocus, forKey: Key.smoothsPhotoFocus)
        store.set(factory.stabilizesLens, forKey: Key.stabilizesLens)
        store.set(
            CaptureControlItem.ordered(factory.captureControlItems).map(\.rawValue), forKey: Key.captureControlItems)
        store.set(factory.offersControlsLock, forKey: Key.offersControlsLock)
        store.set(factory.pinch.rawValue, forKey: Key.pinch)
        store.set(
            DriveModeVisibility.storable(factory.hiddenDriveModes).map(\.rawValue).sorted(), forKey: Key.hiddenDriveModes)
        store.set(
            ManualControlVisibility.storable(factory.hiddenManualControls).map(\.rawValue).sorted(),
            forKey: Key.hiddenManualControls)
        store.set(factory.timerDelay.rawValue, forKey: Key.timerDelay)
        store.set(factory.burstSpeed.rawValue, forKey: Key.burstSpeed)
        store.set(factory.startsOnTimer, forKey: Key.startsOnTimer)
        if let interval = factory.interval { store.set(StoredIntervalSettings.data(of: interval), forKey: Key.interval) }
        store.set(factory.showsSteadyHint, forKey: Key.showsSteadyHint)
        store.set(factory.showsCloseUpHint, forKey: Key.showsCloseUpHint)
        if let appearance = factory.appearance { store.set(appearance.rawValue, forKey: Key.appearance) }
        store.set(factory.customColors.background.description, forKey: Key.customBackground)
        store.set(factory.customColors.foreground.description, forKey: Key.customForeground)
        store.set(factory.shutterSound, forKey: Key.shutterSound)
        store.set(factory.whenSharing.rawValue, forKey: Key.whenSharing)
        store.set(factory.neutralFileNames, forKey: Key.neutralFileNames)
        store.set(factory.showsProcessedMarker, forKey: Key.showsProcessedMarker)
        store.set(factory.showsNoRAWOnLensButtons, forKey: Key.showsNoRAWOnLensButtons)
        store.set(factory.showsFocalLengths, forKey: Key.showsFocalLengths)
        // Encoding a dictionary of strings to pairs of integers can't fail.
        store.set(try? JSONEncoder().encode(factory.photoSizes), forKey: Key.photoSizes)
        store.set(factory.assistantAccess, forKey: Key.assistantAccess)
        store.set(factory.assistantAsk.rawValue, forKey: Key.assistantAsk)
        store.set(factory.correctsDistortion, forKey: Key.correctsDistortion)
        store.set(factory.meterMatch.thirds, forKey: Key.meterMatch)
        // Encoding a struct of numbers, strings and string-backed cases can't fail.
        store.set(try? JSONEncoder().encode(factory.video.clamped), forKey: Key.video)
        store.set(factory.cameraMode.rawValue, forKey: Key.cameraMode)
        store.set(factory.cameraModeOffer.rawValue, forKey: Key.cameraModeOffer)
        // Every value above is a property-list value (a Boolean, number, string, array of strings
        // or data), so a binary property list of them can always be written.
        self.init(values: try! PropertyListSerialization.data(fromPropertyList: store.allValues, format: .binary, options: 0))
    }
}
