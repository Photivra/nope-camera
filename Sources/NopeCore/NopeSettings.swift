import Foundation
import Observation

/// The person's settings, stored on the device: what each photo saves (``SaveSettings``: formats,
/// metadata and signing) and the camera screen options.
///
/// Stability: stable since 1.2.
///
/// Every interface reads the same object and changes it only through its methods, which apply
/// the rules of ``SaveSettings`` and ``MetadataSettings`` (at least one format, the metadata
/// master switch). Each change is saved at once. The app passes ``save`` to
/// ``CameraModel/saveSettings`` whenever it changes, so the next photo uses it.
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): settings are stored on the device only,
/// in a ``SettingsStoring`` store: for the app, ``UserDefaultsSettingsStore`` over its App Group's
/// suite, shared with its extensions (``SharedSettingsStore``). They are never synced through
/// iCloud or sent anywhere.
///
/// A setting the store doesn't hold reads as the app's factory value
/// (``NopeConfiguration/factorySettings``), and then as the package's default.
///
/// The model is isolated to the main actor, so an interface can read its properties directly.
///
/// ```swift
/// let settings = NopeSettings(store: UserDefaultsSettingsStore(.standard), configuration: .app)
/// settings.setFormat(.jpeg, isSelected: true)
/// settings.setSignsPhotos(false)
/// model.saveSettings = settings.save
/// ```
@MainActor
@Observable
public final class NopeSettings {
    /// What each photo saves: formats, the HEIF and JPEG options, metadata and the signature switch.
    public private(set) var save: SaveSettings

    /// Whether the camera screen shows the manual controls. Off by default, so the camera stays
    /// simple unless the person asks (AGENTS.md, "Cognitive").
    public private(set) var showsManualControls: Bool

    /// Whether the camera screen starts in clean view, with only the viewfinder, the shutter
    /// and honesty warnings. Off by default.
    public private(set) var startsInCleanView: Bool

    /// What a tap on Last Photo, the picture beside the shutter, opens (Last Photo Opens, issue
    /// #263; docs/design/release-1.1-final.md, section 35): the Photos app or the app's own viewer.
    ///
    /// A missing value reads as ``LastPhotoOpens/photos``, the default of a new install and of
    /// Factory Defaults. People who update from 1.0.0 keep the viewer: at the app's first launch
    /// of 1.1.0, ``SharedSettingsStore/prepareAppStore(from:domainName:to:)`` stores Viewer on a
    /// store 1.0.0 wrote and Photos on any other, once; after that the stored choice is kept.
    ///
    /// It is how the camera screen behaves, not how a photo is taken, so no saved preset stores
    /// or changes it (``Key/presetExcludedKeys``), as Shooting Modes. Factory Defaults sets
    /// Photos. The Lock Screen camera, which can't open Photos, opens its viewer whatever it is.
    public private(set) var lastPhotoOpens: LastPhotoOpens

    /// The viewfinder overlays: grid, level, focus peaking, histogram and live camera readout.
    /// Every overlay is off by default. Change them with the setters in `OverlayOptions.swift`
    /// or ``setOverlays(_:)``.
    public private(set) var overlays: OverlayOptions

    /// How solid the backgrounds of everything over the live picture are (issue #446), for the
    /// interface to draw with; the package only stores it. One choice for Photo and Video, in the Lock
    /// Screen camera's copy, and in no preset (``Key/presetExcludedKeys``). ``OverlayOpacity/solid``
    /// where neither the person nor the app's factory settings chose one. It changes nothing in a
    /// saved photo or video.
    ///
    /// Stability: stable since 1.3.
    public private(set) var overlayOpacity: OverlayOpacity

    /// The viewfinder tools that stay while the controls are hidden, in Photo and in Video (issue #447).
    /// ``CleanViewTools/none`` where neither the person nor the app's factory settings chose. In the
    /// Lock Screen camera's copy, and in no preset (``Key/presetExcludedKeys``).
    ///
    /// Stability: stable since 1.3.
    public private(set) var cleanViewTools: CleanViewTools

    /// How fast a shutter full auto prefers. ``FastShutter/handheld`` by default; the camera
    /// screen applies it with ``AutoControlIntent/setFastShutter(_:)``.
    public private(set) var fastShutter: FastShutter

    /// When the flash fires, remembered between launches. ``FlashMode/off`` by default. The app
    /// passes it to ``CameraModel/light`` with ``LightIntent/setFlashMode(_:)``.
    public private(set) var flashMode: FlashMode

    /// The torch's brightness, remembered between launches (the torch itself always starts off).
    /// ``LightModel/defaultTorchLevel`` by default. The app passes it to ``CameraModel/light``
    /// with ``LightIntent/setTorchLevel(_:)``.
    public private(set) var torchLevel: Double

    /// Whether night mode is on: every screen of the app in red on black, to keep eyes used to the
    /// dark (issue #61). Off by default, remembered between launches, never switched on or off
    /// automatically. The app never changes the screen's brightness; people use the device's own
    /// brightness control.
    ///
    /// Other features read it to work in the dark. The astro helper turns it on, and turns it off
    /// again when the helper ends if it turned it on (``CameraModel/setAstro(_:settings:)``).
    public private(set) var isNightModeOn: Bool

    /// Whether night mode stays on after the astro helper ends, when the helper turned it on.
    /// Off by default: leaving Astro returns night mode to what it was before (owner decision for
    /// 1.0.0). A night mode the person turned on, or changed while the helper was on, is never
    /// turned off by the helper either way.
    public private(set) var keepsNightModeAfterAstro: Bool

    /// Whether night mode is on because the astro helper turned it on, and the person hasn't
    /// changed it since. Leaving the helper turns night mode off again while this is `true`
    /// (unless ``keepsNightModeAfterAstro``).
    ///
    /// It is stored in the shared store, so a change from another process (a Control Center
    /// control) clears it; a relaunch clears it too, keeping night mode as it was
    /// (``CameraModel/forgetNightModeFromAstroAtLaunch(settings:)``). It is
    /// kept under a key outside ``SharedSettingsStore/keyPrefix``: it is the app's state, not a
    /// setting, so presets and the Lock Screen camera's snapshot don't carry it.
    public private(set) var isNightModeFromAstro: Bool

    /// Where the next recording's timecode starts while Timecode is Record Run (``RecordRun``).
    ///
    /// Kept under a key outside ``SharedSettingsStore/keyPrefix``: it is a count, not a setting, so presets,
    /// Factory Defaults and the Lock Screen camera's copy don't carry it.
    public private(set) var recordRun: RecordRun

    /// Whether the app says, after saving, that a file holds an entry it doesn't recognize, once for
    /// each new entry name (``noteUnrecognizedEntries(_:)``). On unless the person turned it off. The
    /// entry is marked in the file's details either way
    /// (``PhotoDetails/TagEntry/Control/notRecognized``).
    public private(set) var notesUnrecognizedEntries: Bool

    /// The names of the unrecognized entries the person was already told about, so each is said once.
    ///
    /// Privacy: these are names of parts of a file format, such as `moov/trak/abcd` or
    /// `primary 0xC7FF`, never a value from a photo or a video. Factory Defaults forgets them.
    public private(set) var notedUnrecognizedEntries: Set<String>

    /// Whether night mode also tints the live viewfinder red. Off by default: the viewfinder
    /// keeps its natural colors. Only the preview on screen is tinted; photos never change.
    public private(set) var tintsViewfinderInNightMode: Bool

    /// Whether the screen stays on while the camera is showing (Keep Screen On, issue #97). Off
    /// by default. ``SeriesScreenKeeper`` applies it with ``KeepScreenOnRule``: the screen dims
    /// after a while without a touch or a photo, and the phone's Auto-Lock applies again after
    /// ``KeepScreenOnRule/limit``. The Lock Screen camera doesn't use it.
    public private(set) var keepsScreenOn: Bool

    /// How long Keep Screen On waits without a touch or photo before it dims the screen (Dim
    /// After, issue #119). ``DimAfter/standard`` (2 minutes) by default, so nothing changes for
    /// anyone who doesn't choose. ``SeriesScreenKeeper`` applies it through
    /// ``KeepScreenOnConditions/dimAfter``; Low Power Mode and heat still dim sooner, and a
    /// series still dims at once.
    public private(set) var dimAfter: DimAfter

    /// Whether a Live Activity shows a series and its saving on the Lock Screen and in the
    /// Dynamic Island (issue #64). Off by default.
    public private(set) var showsLiveActivity: Bool

    /// Whether faces the camera detects steer autofocus and auto exposure (Face Detection, issue
    /// #57). Off by default (owner decision, issue #80); on gives the system's own behavior. The
    /// app passes it to ``CameraModel/manual`` with ``AutoControlIntent/setFollowsFaces(_:)``.
    public private(set) var followsFaces: Bool

    /// Whether autofocus moves the lens more slowly in Photo. Off by default: the slower movement is
    /// meant for video (`AVCaptureDevice.isSmoothAutoFocusEnabled`), which has its own choice
    /// (``VideoSettings/smoothsFocus``). The app passes it to ``CameraModel`` with
    /// ``AutoControlIntent/setSmoothsPhotoFocus(_:)``.
    public private(set) var smoothsPhotoFocus: Bool

    /// Whether photos ask the camera to hold the lens steady while they are taken (Optical
    /// Stabilization; new in 1.3). Its first value is the app's (``FactorySettings/stabilizesLens``);
    /// a value neither the store nor the factory settings hold is off, as the package took photos
    /// before the choice existed. The app passes it to ``CameraModel`` with
    /// ``CameraIntent/setLensStabilization(_:)``.
    ///
    /// The lens moves; the picture isn't processed, and nothing about it is written into a file
    /// (``CaptureRequest/stabilizesLens``). Presets store it, as a choice about how a photo is
    /// taken.
    public private(set) var stabilizesLens: Bool

    /// What a light press of the capture button offers (the Camera Control; new in 1.3), in the
    /// order of `CaptureControlItem.allCases`. Its first value is the app's
    /// (``FactorySettings/captureControlItems``); a value neither the store nor the factory
    /// settings hold is no item, with which the button is the shutter only, as before the choice
    /// existed. The app passes it to ``CameraModel`` with
    /// ``CameraIntent/setCaptureControlItems(_:)``. Presets store it.
    public private(set) var captureControlItems: [CaptureControlItem]

    /// Whether the interface offers to lock the controls against touches (new in 1.3). Its first
    /// value is the app's (``FactorySettings/offersControlsLock``); a value neither the store nor the
    /// factory settings hold is off, so nothing about the camera screen changes until the person asks
    /// for it. Presets store it.
    ///
    /// It says only that the lock is offered. The lock itself is ``CameraModel/areControlsLocked``,
    /// which is never stored; an interface that turns this off while the controls are locked unlocks
    /// them (``CameraIntent/setControlsLocked(_:)``).
    public private(set) var offersControlsLock: Bool

    /// What a pinch on the viewfinder does (issue #95): ``PinchAction/switchLenses`` by default.
    /// The camera screen reads it with ``CameraModel/pinchSwitchesLenses(setting:)``.
    public private(set) var pinch: PinchAction

    /// The modes left out of the camera's row of shooting modes (Shooting Modes, issue #172;
    /// docs/design/release-1.1.md, section 27). Empty by default: every mode is shown. It never
    /// holds ``ShootingMode/single``, so the camera always has a mode.
    ///
    /// A hidden mode leaves the row only (``DriveModeVisibility``): its settings are kept, and it
    /// still runs from Siri, Shortcuts, the Apple Watch and a preset. It is kept across updates,
    /// is in the Lock Screen camera's snapshot, and is not stored in presets, so applying a saved
    /// preset never changes which controls exist (``Key/presetExcludedKeys``). Factory Defaults
    /// empties it. A stored mode this device doesn't offer is kept and has no effect.
    public private(set) var hiddenDriveModes: Set<ShootingMode>

    /// The manual controls left out of the camera's row (issue #441), one choice for Photo and Video.
    /// Empty, every control shown, where neither the person nor the app's factory settings chose. It
    /// never holds all of them (``ManualControlVisibility``).
    ///
    /// The app gives it to ``ManualControlsModel/hiddenControls``. It is in the Lock Screen camera's
    /// copy, and in no preset, so applying one never changes which controls exist
    /// (``Key/presetExcludedKeys``).
    ///
    /// Stability: stable since 1.3.
    public private(set) var hiddenManualControls: Set<ManualControl>

    /// The self-timer's delay, remembered between launches (issue #265;
    /// docs/design/release-1.1-final.md, section 37). ``SelfTimerDelay/threeSeconds`` by default,
    /// for new installs and for people who update from 1.0.0, which stored no value: a missing or
    /// unknown value reads as the default, and nothing is written at launch.
    ///
    /// The app stores the delay chosen on the camera (``DriveModel/timerDelay``) with
    /// ``storeRememberedDrive(_:changedFrom:)``, and gives it back at launch with
    /// ``CameraModel/restoreDrive(from:)``. It is in presets and in the Lock Screen camera's
    /// snapshot; Factory Defaults returns to 3 seconds. A Siri, Shortcuts or Apple Watch request
    /// with its own delay doesn't change it.
    public private(set) var timerDelay: SelfTimerDelay

    /// The burst speed, remembered between launches (issue #265, which replaces
    /// docs/design/BURST.md, decision 13). ``BurstSpeed/fast`` by default, for new installs and for
    /// people who update from 1.0.0: a missing or unknown value reads as the default. Slow stays
    /// stored on a lens that offers only Fast, whose bursts use Fast (``CameraModel/burstSpeed``).
    /// Stored, restored, in presets and in the snapshot as ``timerDelay`` is; Factory Defaults
    /// returns to Fast. A counted burst from Siri, Shortcuts or the watch, always Fast, doesn't
    /// change it.
    public private(set) var burstSpeed: BurstSpeed

    /// Whether the camera opens on Timer: it was on Timer when it was last closed (issue #265,
    /// decision 149 (a)). Off by default ("Timer Off"), for new installs and for people who
    /// update from 1.0.0. The camera opens on Timer, with the stored delay, only while this is on;
    /// after Burst, Bracket, Interval or Single it opens on Single, as before. Stored as
    /// ``timerDelay`` is, and in presets, though a preset's own drive mode
    /// (``CameraSetup/drive``) decides the mode it applies; Factory Defaults turns it off.
    public private(set) var startsOnTimer: Bool

    /// The interval series used last (issue #274; docs/design/release-1.2.md, section 1): its
    /// interval, its number of photos or time, and its options, so the next launch starts from
    /// it. `nil` until the camera's series first changes (a new install, an update from 1.1.0) and
    /// after Factory Defaults; the camera then keeps its own. Stored when it changes
    /// (``storeRememberedDrive(_:changedFrom:)``) and given to the camera at launch
    /// (``CameraModel/restoreDrive(from:)``); the camera never reopens on Interval as its mode.
    /// In presets, though a preset's own series (``CameraSetup/intervalSettings``) is the one it
    /// applies, and is then stored.
    public private(set) var interval: IntervalSettings?

    /// Whether the camera shows "Hold it steady or use a tripod." when the shutter is slow for
    /// hand-holding (Show Steady Hint, issue #178; docs/design/release-1.1.md, section 29). On by
    /// default, for new installs and for people who update from 1.0.0, which stored no value.
    /// Off hides that hint only (``CameraModel/showsSteadyHint``): the readout, Photo Details and
    /// every warning are unchanged. Stored, in presets and in the Lock Screen camera's snapshot,
    /// as Show Processed Marker is; Factory Defaults turns it on.
    public private(set) var showsSteadyHint: Bool

    /// Whether the camera says that the subject may be too close to focus, and suggests the ultra
    /// wide lens, in Photo and in Video. On by default, also for people who update from a version
    /// without the setting, which stored no value. Off hides that hint only
    /// (``CameraModel/closeUpLens``). Stored, in presets and in the Lock Screen camera's snapshot,
    /// as ``showsSteadyHint`` is.
    ///
    /// Stability: stable since 1.3.
    public private(set) var showsCloseUpHint: Bool

    /// The chosen appearance (Appearance, issue #138; docs/design/release-1.1.md, section 13), as
    /// an open identifier: the package stores it and gives it back, and what it means is the
    /// app's own (decision 209). ``AppearanceIdentifier/custom`` is the person's own colors
    /// (``customColors``). `nil` when the store holds none and the app's factory settings give
    /// none; an identifier the app doesn't know is kept as stored, and the app decides how to
    /// draw it.
    ///
    /// It changes the interface's colors only, never a photo. It is in the Lock Screen camera's
    /// snapshot, so that camera has the same look, and in presets: a preset saved in 1.1.0 holds
    /// it and the custom colors, and one saved before holds neither and leaves the look as it is
    /// (``SettingsPresets``). Factory Defaults returns to the factory value. No Siri or Shortcuts
    /// action changes it by itself.
    public private(set) var appearance: AppearanceIdentifier?

    /// The person's two custom colors, used while ``appearance`` is Custom and kept while
    /// another appearance is chosen, so Custom can be returned to. Black and white
    /// (``ThemeCustomColors/standard``) by default; Factory Defaults returns to them. They are not checked for contrast (decided:
    /// docs/design/release-1.1.md, 13.1).
    public private(set) var customColors: ThemeCustomColors

    /// Whether the system plays its shutter sound for each photo (Shutter Sound, issues #128 and
    /// #233). On by default, as the built-in Camera app behaves, for new installs and for people
    /// who update from 1.0.0, which stored no value (docs/plans/1.1.0-final.md, decision 143): a
    /// missing value reads as on, and nothing writes one at launch, so a stored choice, Off
    /// included, is kept. On asks for nothing, so the system's own sound plays by its own rules,
    /// and Silent Mode mutes it (issue #232). Off asks the system for silence, which the system
    /// grants only where it allows it (``DeviceCapabilities/shutterSound(isOn:)``).
    ///
    /// It is in the Lock Screen camera's snapshot, which uses on when it has none. No saved
    /// preset stores or changes it (decision 5; ``Key/presetExcludedKeys``). No action changes
    /// it; Factory Defaults turns it on, also through Shortcuts.
    public private(set) var shutterSound: Bool

    /// What Share… in the app shares (When Sharing, issue #132): ``WhenSharing/asSaved`` by
    /// default, for new installs and for people who update from 1.0.0, which stored no value
    /// (docs/plans/1.1.0.md, 3.9).
    ///
    /// It is in the Lock Screen camera's snapshot. No saved preset stores or changes it
    /// (``Key/presetExcludedKeys``); Factory Defaults sets it to As Saved. No Siri or Shortcuts
    /// action changes it. It applies to Share… in the app only, not to sharing from the Photos
    /// app.
    public private(set) var whenSharing: WhenSharing

    /// Whether every name the app gives a file is random, also when the file holds its date and
    /// time (Neutral File Names, issue #133). Off by default: a name then holds the date and time
    /// only when the file does (``ExportFileName``).
    ///
    /// It is not a detail in the file, so Remove All Optional Details leaves it unchanged. It is
    /// in the Lock Screen camera's snapshot; no preset stores or changes it, and Factory Defaults
    /// leaves it unchanged too (docs/plans/1.1.0.md, decision 40).
    public private(set) var neutralFileNames: Bool

    /// Whether the camera shows the "Processed" marker before a photo is taken with a lens
    /// without Bayer RAW (issue #80). On by default. Off hides the marker only: the photo is
    /// still the labeled processed fallback, VoiceOver still names its format, and the photo's
    /// details still say the phone processed it.
    public private(set) var showsProcessedMarker: Bool

    /// Whether the lens buttons say "No RAW" (or show the struck "RAW") on a lens without Bayer
    /// RAW (issue #267). On by default. Off draws such a lens like the others, and changes only
    /// what is drawn: the format status still says the photo won't be RAW, and VoiceOver still
    /// reads "No RAW" with the lens.
    public private(set) var showsNoRAWOnLensButtons: Bool

    /// Whether the lens buttons name each lens by its 35 mm equivalent focal length in
    /// millimeters (``Lens/equivalentFocalLength``), such as 24, in place of its magnification,
    /// such as 1× (the maintainer's decision of 2026-12-29). Off by default, also for people who
    /// update from a version without the setting, which stored no value. It changes only what is
    /// drawn: the lenses, and what a photo or a video holds, stay as they are. Stored and in
    /// presets, as ``showsNoRAWOnLensButtons`` is.
    ///
    /// Stability: stable since 1.3.
    public private(set) var showsFocalLengths: Bool

    /// The photo size chosen for each lens that offers a choice (``Lens/photoSizeChoices``,
    /// issue #57). Empty by default: every lens at its default size. The app passes it to the
    /// camera with ``CameraIntent/setPhotoSizes(_:)``. Lens identifiers are the app's own and
    /// stay on the device.
    public private(set) var photoSizes: [Lens.ID: PhotoDimensions]

    /// Whether Siri, Shortcuts and other assistants may use the app's actions (Assistant Access,
    /// issue #82). Off by default, for fresh installs and updates. It changes only on its
    /// Settings page (``setAssistantAccess(_:)``) and with Factory Defaults applied in the app:
    /// never through an assistant, a control or a preset (`docs/design/assistant-access.md`,
    /// 3.5). The check is ``assistantAccess(deviceIsLocked:)``.
    public private(set) var assistantAccess: Bool

    /// When the app asks before an assistant action runs. ``AssistantAskLevel/everyAction`` by
    /// default; kept while ``assistantAccess`` is off and used when it is turned on. Changed
    /// only as ``assistantAccess`` is.
    public private(set) var assistantAsk: AssistantAskLevel

    /// Whether a processed photo keeps the camera's geometric distortion correction on, on a lens
    /// that lets apps turn it off (Distortion Correction; decision 211, item A7). Its first value
    /// is the app's (``FactorySettings/correctsDistortion``); a value neither the store nor the
    /// factory settings hold is off, the least processing, as the package did before the
    /// setting existed. The app passes it to the camera with
    /// ``CameraIntent/setDistortionCorrection(_:)``.
    ///
    /// It never changes a DNG: Apple's documentation says "RAW photo captures never have GDC
    /// applied" (`AVCaptureDevice.h`), and the DNG's lens correction instructions follow only
    /// ``MetadataItem/lensCorrections``. Presets store it, as a choice about how a photo is
    /// taken.
    public private(set) var correctsDistortion: Bool

    /// Calibration (issue #391): how many stops the Light Meter adds to its reading, so that
    /// it agrees with a meter the person trusts. ``MeterMatch/off`` by default; one for the
    /// device, whichever lens is in use. It changes only the Light Meter's exposure value and the
    /// settings it works out for another camera: never the camera's exposure, the meter scale,
    /// For This Photo, or any photo or file.
    ///
    /// It is about the device and the person's meter, not a shooting setup, so no saved preset
    /// stores or changes it (``Key/presetExcludedKeys``); Factory Defaults turns it off (the
    /// maintainer, 2026-12-22). A stored value outside the range is moved inside it.
    public private(set) var meterMatch: MeterMatch

    /// Every video choice (issue #22). An interface sends them to the camera with
    /// ``VideoIntent/setSettings(_:)``. In presets; the Lock Screen camera's copy has the ones it uses
    /// (``makeLockScreenSnapshot()``).
    public private(set) var video: VideoSettings

    /// Every video choice before the person changes it: the configuration's factory settings
    /// (``NopeConfiguration/factorySettings``). An interface compares ``video`` with it, or
    /// returns a choice to it.
    public let factoryVideo: VideoSettings

    /// Whether the camera was left in Photo or Video, where it opens next, the Lock Screen camera
    /// too. In presets.
    public private(set) var cameraMode: CameraMode

    /// The modes the camera offers, the Lock Screen camera too: Settings › Camera › Camera Modes
    /// (decision V29). In presets.
    public private(set) var cameraModeOffer: CameraModeOffer

    /// The stored values of the app's own settings (``AppSetting``), by key, in their stored form.
    /// Read and changed through ``value(of:)``, ``setValue(_:of:)`` and ``resetValue(of:)``.
    var appValues: [String: Data]

    /// Where the settings are stored. ``SharedSettingsSync`` watches it and
    /// ``makeSnapshot()`` copies it.
    let store: any SettingsStoring

    /// The app's configuration: its factory settings, factory camera and the items that come on
    /// when customizing (``NopeConfiguration``).
    let configuration: NopeConfiguration

    /// Loads the settings. Each value is read from the store; a value the store doesn't hold is
    /// read from the configuration's factory settings (``NopeConfiguration/factorySettings``);
    /// a value neither holds, or one that can't be read, is the package's default.
    ///
    /// Unreadable stored save settings fall back to ``SaveSettings/init()``, which removes every
    /// optional detail and doesn't sign: the most private choice (AGENTS.md, "Fail closed"),
    /// whatever the factory settings hold.
    ///
    /// Stored save settings that predate a detail's own switch outside the master switch
    /// (``NopeConfiguration/itemsOutsideRemoveAll``) read that switch from the factory settings
    /// (``MetadataSettings/adoptFactoryChoices(of:outside:)``); it is stored with the person's
    /// next change to the save settings.
    ///
    /// Side effects: moves the "Manual controls" option stored before this type existed, and
    /// removes the values of removed settings (``Key/retiredKeys``), in the store.
    ///
    /// - Parameters:
    ///   - store: The store to read and write, such as ``UserDefaultsSettingsStore`` over the
    ///     App Group's suite. Tests pass ``InMemorySettingsStore``.
    ///   - configuration: The app's configuration. There is none by default (decision 209): an
    ///     app passes its own, such as `.app` in its configuration folder.
    public init(store: any SettingsStoring, configuration: NopeConfiguration) {
        self.store = store
        self.configuration = configuration
        let reader = SettingsReader(store: store, factorySettings: configuration.factorySettings)
        var loadedSave =
            reader.data(forKey: Key.save).flatMap { try? JSONDecoder().decode(SaveSettings.self, from: $0) }
        // Privacy: stored settings from before a detail got its own switch outside Remove All
        // Optional Details take the factory value for that switch (the maintainer's decision of
        // 2026-12-21). Unreadable settings are left at the most private choice below.
        if let factorySave = reader.factorySaveSettings {
            loadedSave?.metadata.adoptFactoryChoices(
                of: factorySave.metadata, outside: configuration.itemsOutsideRemoveAll)
        }
        save = loadedSave ?? SaveSettings()
        // A value from a launch argument (`-NopeSettings.showsManualControls YES`) arrives as a
        // string, which `bool(forKey:)` reads; a missing value is the default, off.
        showsManualControls = reader.bool(forKey: Key.showsManualControls)
        startsInCleanView = reader.bool(forKey: Key.startsInCleanView)
        // A missing value (a fresh install before the app's first launch decided it, a control's
        // store, a preset) or an unknown one is the default, Photos.
        lastPhotoOpens = reader.string(forKey: Key.lastPhotoOpens).flatMap(LastPhotoOpens.init(rawValue:)) ?? .photos
        overlays = OverlayOptions(reader: reader)
        overlayOpacity =
            reader.object(forKey: Key.overlayOpacity) == nil
            ? .solid : OverlayOpacity(percent: reader.integer(forKey: Key.overlayOpacity))
        cleanViewTools = CleanViewTools(storedValue: reader.integer(forKey: Key.cleanViewTools))
        // An unknown stored value, for example from a later version, falls back to the default.
        fastShutter = reader.string(forKey: Key.fastShutter).flatMap(FastShutter.init(rawValue:)) ?? .handheld
        flashMode = reader.string(forKey: Key.flashMode).flatMap(FlashMode.init(rawValue:)) ?? .off
        torchLevel = reader.object(forKey: Key.torchLevel) == nil
            ? LightModel.defaultTorchLevel : LightModel.clampedTorchLevel(reader.double(forKey: Key.torchLevel))
        isNightModeOn = reader.bool(forKey: Key.isNightModeOn)
        tintsViewfinderInNightMode = reader.bool(forKey: Key.tintsViewfinderInNightMode)
        // A missing value is the default, off; so is a preset saved before the setting existed.
        keepsScreenOn = reader.bool(forKey: Key.keepsScreenOn)
        // A missing value (settings or a preset from before the choice) or an unknown one is
        // the default, 2 Minutes.
        dimAfter = reader.string(forKey: Key.dimAfter).flatMap(DimAfter.init(rawValue:)) ?? .standard
        // A missing value is the default, off: leaving Astro restores night mode.
        keepsNightModeAfterAstro = reader.bool(forKey: Key.keepsNightModeAfterAstro)
        isNightModeFromAstro = reader.bool(forKey: Key.isNightModeFromAstro)
        // A missing or unreadable count starts at zero.
        recordRun = reader.data(forKey: Key.recordRun)
            .flatMap { try? JSONDecoder().decode(RecordRun.self, from: $0) } ?? .zero
        // A missing value is the default, on; a missing or unreadable list is empty.
        notesUnrecognizedEntries =
            reader.object(forKey: Key.notesUnrecognizedEntries) == nil || reader.bool(forKey: Key.notesUnrecognizedEntries)
        notedUnrecognizedEntries = Set(reader.object(forKey: Key.notedUnrecognizedEntries) as? [String] ?? [])
        showsLiveActivity = reader.bool(forKey: Key.showsLiveActivity)
        // A missing value is the default, off.
        followsFaces = reader.bool(forKey: Key.followsFaces)
        smoothsPhotoFocus = reader.bool(forKey: Key.smoothsPhotoFocus)
        // A missing value (a store and factory settings from before the setting) is off.
        stabilizesLens = reader.bool(forKey: Key.stabilizesLens)
        // A missing value is no item; a name this version doesn't know is left out.
        captureControlItems = CaptureControlItem.ordered(
            (reader.stringArray(forKey: Key.captureControlItems) ?? []).compactMap(CaptureControlItem.init(rawValue:)))
        offersControlsLock = reader.bool(forKey: Key.offersControlsLock)
        // A missing value (settings or a preset from before 1.0.0) or an unknown one is the
        // default, Switch Lenses.
        pinch = reader.string(forKey: Key.pinch).flatMap(PinchAction.init(rawValue:)) ?? .switchLenses
        // A missing value is the default, every mode shown. A name this version doesn't know (a
        // later version's mode) is dropped, and Single is never hidden.
        hiddenDriveModes = DriveModeVisibility.storable(
            Set((reader.stringArray(forKey: Key.hiddenDriveModes) ?? []).compactMap(ShootingMode.init(rawValue:))))
        hiddenManualControls = ManualControlVisibility.storable(
            Set((reader.stringArray(forKey: Key.hiddenManualControls) ?? []).compactMap(ManualControl.init(rawValue:))))
        // A missing value (a fresh install, the settings of 1.0.0, a preset from before 1.1.0) or an
        // unknown one is the default: 3 seconds, Fast, and not on Timer (issue #265).
        timerDelay = SelfTimerDelay(rawValue: reader.integer(forKey: Key.timerDelay)) ?? .threeSeconds
        burstSpeed = reader.string(forKey: Key.burstSpeed).flatMap(BurstSpeed.init(rawValue:)) ?? .fast
        startsOnTimer = reader.bool(forKey: Key.startsOnTimer)
        // A missing value (a new install, an update from 1.1.0, Factory Defaults) or unreadable
        // data is none: the camera keeps its own series.
        interval = reader.data(forKey: Key.interval).flatMap(StoredIntervalSettings.settings(from:))
        // A missing value (a fresh install, the settings of 1.0.0, or a preset from before the
        // setting) is the default, on.
        showsSteadyHint = reader.object(forKey: Key.showsSteadyHint) == nil || reader.bool(forKey: Key.showsSteadyHint)
        // A missing value (a store or a preset from before 1.3.0) is the default, on.
        showsCloseUpHint = reader.object(forKey: Key.showsCloseUpHint) == nil || reader.bool(forKey: Key.showsCloseUpHint)
        // Any stored identifier is kept, a later version's included; the app says what it means.
        // A missing value (the factory settings give none) is nil.
        appearance = reader.string(forKey: Key.appearance).map(AppearanceIdentifier.init(rawValue:))
        // A missing or unreadable color is black and white (ThemeCustomColors.standard).
        customColors = ThemeCustomColors(
            background: reader.string(forKey: Key.customBackground).flatMap(ThemeCustomColors.color(from:))
                ?? ThemeCustomColors.standard.background,
            foreground: reader.string(forKey: Key.customForeground).flatMap(ThemeCustomColors.color(from:))
                ?? ThemeCustomColors.standard.foreground)
        // A missing value (a fresh install, the settings of 1.0.0, or a Lock Screen camera with
        // no snapshot) is the default, on (issue #233, decision 143). Reading writes nothing.
        shutterSound = reader.object(forKey: Key.shutterSound) == nil || reader.bool(forKey: Key.shutterSound)
        // A missing value (a fresh install or the settings of 1.0.0) or an unknown one is the
        // default, As Saved.
        whenSharing = reader.string(forKey: Key.whenSharing).flatMap(WhenSharing.init(rawValue:)) ?? .asSaved
        // A missing value is the default, off.
        neutralFileNames = reader.bool(forKey: Key.neutralFileNames)
        showsProcessedMarker =
            reader.object(forKey: Key.showsProcessedMarker) == nil || reader.bool(forKey: Key.showsProcessedMarker)
        showsNoRAWOnLensButtons =
            reader.object(forKey: Key.showsNoRAWOnLensButtons) == nil || reader.bool(forKey: Key.showsNoRAWOnLensButtons)
        // A missing value (a store or a preset from before 1.3.0) is the default, off.
        showsFocalLengths = reader.bool(forKey: Key.showsFocalLengths)
        // Unreadable sizes fall back to the defaults: every lens at its default size.
        photoSizes = reader.data(forKey: Key.photoSizes).flatMap {
            try? JSONDecoder().decode([Lens.ID: PhotoDimensions].self, from: $0)
        } ?? [:]
        // A missing value is the default, off; an unknown choice falls back to Every Action.
        assistantAccess = reader.bool(forKey: Key.assistantAccess)
        assistantAsk = reader.string(forKey: Key.assistantAsk).flatMap(AssistantAskLevel.init(rawValue:)) ?? .everyAction
        // A missing value (a store and factory settings from before the setting) is off.
        correctsDistortion = reader.bool(forKey: Key.correctsDistortion)
        // A missing value (a store from before the setting) is 0, Off.
        meterMatch = MeterMatch(thirds: reader.integer(forKey: Key.meterMatch))
        video = reader.videoSettings()
        factoryVideo = reader.factoryVideoSettings()
        // A missing value (a store from before 1.3.0) or an unknown one is Photo, and both modes.
        cameraMode = reader.string(forKey: Key.cameraMode).flatMap(CameraMode.init(rawValue:)) ?? .photo
        cameraModeOffer =
            reader.string(forKey: Key.cameraModeOffer).flatMap(CameraModeOffer.init(rawValue:)) ?? .photoAndVideo
        appValues = AppSettingScope.storedValues(in: store)
        // Never encoded with the save settings; carried in them to the camera (issues #132,
        // #133 and #178).
        save.neutralFileNames = neutralFileNames
        save.whenSharing = whenSharing
        save.showsSteadyHint = showsSteadyHint
        save.showsCloseUpHint = showsCloseUpHint
        migrateManualControlsOption()
        removeRetiredSettings()
    }

    /// The formats each photo is saved in. Never empty; RAW only by default.
    public var formats: Set<PhotoFormat> {
        save.formats
    }

    /// Which optional metadata items each file carries. The default removes them all.
    public var metadata: MetadataSettings {
        save.metadata
    }

    /// Whether each photo is signed with Content Credentials. Off by default, and separate from
    /// the metadata master switch (`docs/PRIVACY.md`, "Metadata plan").
    public var signsPhotos: Bool {
        save.metadata.signsPhotos
    }

    /// The selected formats in display order: RAW, HEIF, JPEG.
    public var orderedFormats: [PhotoFormat] {
        PhotoFormat.allCases.filter(formats.contains)
    }

    /// Whether a format can be chosen on a device.
    ///
    /// - Parameters:
    ///   - format: A format.
    ///   - deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW
    ///     (``DeviceCapabilities/supportsBayerRAW``).
    /// - Returns: `false` only for RAW on a device without Bayer RAW.
    public static func isAvailable(_ format: PhotoFormat, deviceSupportsBayerRAW: Bool) -> Bool {
        format != .raw || deviceSupportsBayerRAW
    }

    /// The selected formats the device can save, in display order.
    ///
    /// On a device without Bayer RAW, a selection of RAW alone (the default) leaves nothing the
    /// device can save; HEIF then stands in, the processed fallback a lens gives by default
    /// (``Lens/processedFallback``), so the list is never empty.
    ///
    /// - Parameter deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW.
    /// - Returns: ``orderedFormats`` without RAW on a device that has none, or HEIF when nothing
    ///   else is left.
    public func selectedFormats(deviceSupportsBayerRAW: Bool) -> [PhotoFormat] {
        let available = orderedFormats.filter { Self.isAvailable($0, deviceSupportsBayerRAW: deviceSupportsBayerRAW) }
        return available.isEmpty ? [.heif] : available
    }

    /// Whether the person can turn a selected format off.
    ///
    /// Every photo needs at least one format the device can save, so the last one can't be
    /// turned off.
    ///
    /// - Parameters:
    ///   - format: A selected format.
    ///   - deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW.
    /// - Returns: `false` when the format is the only one left that the device can save.
    public func canTurnOff(_ format: PhotoFormat, deviceSupportsBayerRAW: Bool) -> Bool {
        selectedFormats(deviceSupportsBayerRAW: deviceSupportsBayerRAW) != [format]
    }

    /// Whether any selected format is developed by the app from the RAW (HEIF or JPEG).
    public var savesDevelopedFormat: Bool {
        formats.contains(where: \.isDevelopedFromRAW)
    }

    /// Turns a format on or off, and saves the change.
    ///
    /// - Parameters:
    ///   - format: The format to change.
    ///   - isSelected: Whether photos should be saved in the format.
    /// - Returns: `false`, changing nothing, when the change would leave no format selected.
    ///   Interfaces also check ``canTurnOff(_:deviceSupportsBayerRAW:)`` first.
    @discardableResult
    public func setFormat(_ format: PhotoFormat, isSelected: Bool) -> Bool {
        let changed = save.setFormat(format, isSelected: isSelected)
        storeSave()
        return changed
    }

    /// The details with a switch of their own, outside the metadata master switch: the
    /// configuration's ``NopeConfiguration/itemsOutsideRemoveAll``. An interface shows them apart
    /// from the details the master switch turns off.
    public var itemsOutsideRemoveAll: Set<MetadataItem> {
        configuration.itemsOutsideRemoveAll
    }

    /// Turns the metadata master switch on or off, and saves the change.
    ///
    /// Turning it off turns on the configuration's ``NopeConfiguration/itemsOnWhenCustomizing``.
    ///
    /// - Parameter isOn: See ``MetadataSettings/setRemovesAllOptionalDetails(_:customizing:keeping:)``.
    public func setRemovesAllOptionalDetails(_ isOn: Bool) {
        save.metadata.setRemovesAllOptionalDetails(
            isOn, customizing: configuration.itemsOnWhenCustomizing, keeping: configuration.itemsOutsideRemoveAll)
        storeSave()
    }

    /// Turns one metadata item on or off, and saves the change.
    ///
    /// - Parameters:
    ///   - item: The item. See ``MetadataSettings/set(_:isOn:outsideRemoveAll:)``.
    ///   - isIncluded: Whether files should carry the item.
    public func setMetadataItem(_ item: MetadataItem, isIncluded: Bool) {
        save.metadata.set(item, isOn: isIncluded, outsideRemoveAll: configuration.itemsOutsideRemoveAll)
        storeSave()
    }

    /// Changes the copyright line written while ``MetadataItem/nameAndCopyright`` is on, and saves
    /// the change. The switch doesn't change.
    ///
    /// The line is about the person, not about how a photo is taken, so no saved preset stores or
    /// changes it; Factory Defaults applied in the app removes it.
    ///
    /// - Parameter line: The line as typed, stored as ``CopyrightLine/cleaned(_:)`` gives it. Empty
    ///   means that nothing is written.
    public func setCopyrightNotice(_ line: String) {
        let line = CopyrightLine.cleaned(line)
        guard line != save.metadata.copyrightNotice else { return }
        save.metadata.copyrightNotice = line
        storeSave()
    }

    /// Turns signing on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether each photo is signed.
    public func setSignsPhotos(_ isOn: Bool) {
        save.metadata.signsPhotos = isOn
        storeSave()
    }

    /// Turns the color space tags on or off, and saves the change.
    ///
    /// - Parameter isOn: See ``MetadataSettings/writesColorSpaceTags``.
    public func setWritesColorSpaceTags(_ isOn: Bool) {
        save.metadata.writesColorSpaceTags = isOn
        storeSave()
    }

    /// The name of ``setWritesColorSpaceTags(_:)`` in 1.2, when the choice covered more tags.
    ///
    /// - Parameter isOn: See ``MetadataSettings/writesColorSpaceTags``.
    @available(*, deprecated, renamed: "setWritesColorSpaceTags(_:)")
    public func setWritesStandardFileTags(_ isOn: Bool) {
        setWritesColorSpaceTags(isOn)
    }

    /// Turns the RAW files' preview for file browsers on or off, and saves the change.
    ///
    /// - Parameter isOn: See ``MetadataSettings/writesRAWPreview``.
    public func setWritesRAWPreview(_ isOn: Bool) {
        save.metadata.writesRAWPreview = isOn
        storeSave()
    }

    /// Which processed copy is saved as one photo with the RAW. ``RAWPairing/separate``, every
    /// file its own photo, by default (``SaveSettings/rawPairing``).
    public var rawPairing: RAWPairing {
        save.rawPairing
    }

    /// The choices of ``rawPairing`` with the selected formats
    /// (``SaveSettings/rawPairingChoices``).
    public var rawPairingChoices: [RAWPairing] {
        save.rawPairingChoices
    }

    /// Whether the choice of ``rawPairing`` applies: RAW and a copy are selected and the device
    /// has Bayer RAW.
    ///
    /// - Parameter deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW.
    /// - Returns: `true` when an interface should offer the choice.
    public func offersRAWPairingChoice(deviceSupportsBayerRAW: Bool) -> Bool {
        deviceSupportsBayerRAW && save.offersRAWPairingChoice
    }

    /// Sets which processed copy is paired with the RAW, if any, and saves the change.
    ///
    /// - Parameter pairing: The copy to pair, or ``RAWPairing/separate``.
    public func setRAWPairing(_ pairing: RAWPairing) {
        save.rawPairing = pairing
        storeSave()
    }

    /// Whether front camera photos are saved mirrored, as the viewfinder shows them. Off by
    /// default.
    public var mirrorsFrontCamera: Bool {
        save.mirrorsFrontCamera
    }

    /// Sets whether front camera photos are saved mirrored, and saves the change.
    ///
    /// - Parameter isOn: Whether they are mirrored.
    public func setMirrorsFrontCamera(_ isOn: Bool) {
        save.mirrorsFrontCamera = isOn
        storeSave()
    }

    /// Sets the external drive photos are saved to, or Photos, and saves the change
    /// (``SaveSettings/photoDriveID``).
    ///
    /// Stability: stable since 1.3.
    ///
    /// - Parameter id: The drive (``ExternalDrive/id``), or `nil` for Photos.
    public func setPhotoDrive(_ id: String?) {
        save.photoDriveID = id
        storeSave()
    }

    /// Chooses the picture style for the HEIF and JPEG copies, or None, and saves the choice
    /// (plan decisions PS6 and PS7). The interface passes what ``PictureStyleLibrary/step(_:from:)``
    /// returns for a swipe, or the person's pick in the format menu or Settings.
    ///
    /// - Parameter id: The style's identifier, or `nil` for None.
    public func setChosenPictureStyle(_ id: PictureStyleID?) {
        save.chosenPictureStyle = id
        storeSave()
    }

    /// Sets Tone Curve with LUTs (plan decision PS24), and saves the change.
    ///
    /// - Parameter isOn: Whether a styled copy gets the standard tone curve first.
    public func setToneCurveWithStyles(_ isOn: Bool) {
        save.toneCurveWithStyles = isOn
        storeSave()
    }

    /// Sets Show LUT Name (issue #362), and saves the change.
    ///
    /// - Parameter isOn: Whether the camera shows the active picture style's name.
    public func setShowsPictureStyleName(_ isOn: Bool) {
        save.showsPictureStyleName = isOn
        storeSave()
    }

    /// Sets Show Swipe Hint (issue #362, plan decision PS19), and saves the change.
    ///
    /// - Parameter isOn: Whether a swipe on the camera with no picture style turned on shows the
    ///   hint.
    public func setShowsPictureStyleSwipeHint(_ isOn: Bool) {
        save.showsPictureStyleSwipeHint = isOn
        storeSave()
    }

    /// Sets Also Save Unmodified (plan decision PS23), and saves the change.
    ///
    /// - Parameter isOn: Whether the unmodified copy is saved beside a styled one.
    public func setAlsoSaveUnmodified(_ isOn: Bool) {
        save.alsoSaveUnmodified = isOn
        storeSave()
    }

    /// Sets LUT in RAW Files (issue #362), and saves the change.
    ///
    /// Stability: stable since 1.2.
    ///
    /// - Parameter isOn: Whether a RAW file holds the style in use. See
    ///   ``SaveSettings/storesPictureStyleInRAW``.
    public func setStoresPictureStyleInRAW(_ isOn: Bool) {
        save.storesPictureStyleInRAW = isOn
        storeSave()
    }

    /// Sets whether a styled photo names its picture style (plan decision PS8, the switch on
    /// Details in Each File), and saves the change.
    ///
    /// - Parameter isOn: Whether a styled photo names its style. See
    ///   ``MetadataSettings/namesPictureStyle``.
    public func setNamesPictureStyle(_ isOn: Bool) {
        save.metadata.namesPictureStyle = isOn
        storeSave()
    }

    /// How the HEIF and JPEG copies are encoded. ``DevelopedFileOptions/init()`` by default.
    public var fileOptions: DevelopedFileOptions {
        save.fileOptions
    }

    /// Sets how the HEIF and JPEG copies are encoded, and saves the change.
    ///
    /// - Parameter options: The options.
    public func setFileOptions(_ options: DevelopedFileOptions) {
        save.fileOptions = options
        storeSave()
    }

    /// Shows or hides the manual controls on the camera screen, and saves the change.
    ///
    /// - Parameter isOn: Whether the manual controls are shown.
    public func setShowsManualControls(_ isOn: Bool) {
        showsManualControls = isOn
        store.set(isOn, forKey: Key.showsManualControls)
    }

    /// Sets whether the camera screen starts in clean view, and saves the change.
    ///
    /// - Parameter isOn: Whether the camera starts in clean view.
    public func setStartsInCleanView(_ isOn: Bool) {
        startsInCleanView = isOn
        store.set(isOn, forKey: Key.startsInCleanView)
    }

    /// Sets what a tap on Last Photo opens, and saves the change. Only the Settings row, Factory
    /// Defaults and the app's first launch of 1.1.0 change it.
    ///
    /// - Parameter choice: The Photos app or the app's own viewer.
    public func setLastPhotoOpens(_ choice: LastPhotoOpens) {
        lastPhotoOpens = choice
        store.set(choice.rawValue, forKey: Key.lastPhotoOpens)
    }

    /// Replaces the viewfinder overlay options, and saves the change.
    ///
    /// - Parameter options: The new options.
    public func setOverlays(_ options: OverlayOptions) {
        overlays = options
        options.store(in: store)
    }

    /// Sets how fast a shutter full auto prefers, and saves the change.
    ///
    /// - Parameter choice: The choice.
    public func setFastShutter(_ choice: FastShutter) {
        fastShutter = choice
        store.set(choice.rawValue, forKey: Key.fastShutter)
    }

    /// Sets when the flash fires, and saves the change.
    ///
    /// - Parameter mode: The flash mode.
    public func setFlashMode(_ mode: FlashMode) {
        flashMode = mode
        store.set(mode.rawValue, forKey: Key.flashMode)
    }

    /// Sets the torch's brightness, and saves the change.
    ///
    /// - Parameter level: The brightness, moved inside ``LightModel/torchLevelRange``.
    public func setTorchLevel(_ level: Double) {
        torchLevel = LightModel.clampedTorchLevel(level)
        store.set(torchLevel, forKey: Key.torchLevel)
    }

    /// Turns night mode on or off as the person's choice, and saves the change. Use it for every
    /// control the person uses: the Night Mode switch, the Control Center and Lock Screen control,
    /// and Siri and Shortcuts.
    ///
    /// The choice is the person's from then on: if the astro helper had turned night mode on,
    /// leaving the helper no longer turns it off (``isNightModeFromAstro`` becomes `false`).
    ///
    /// - Parameter isOn: Whether the app's screens are red on black.
    public func setNightMode(_ isOn: Bool) {
        storeNightMode(isOn)
        setNightModeFromAstro(false)
    }

    /// Sets whether night mode stays on after the astro helper ends, and saves the change.
    ///
    /// - Parameter isOn: Whether night mode stays on when the helper that turned it on ends.
    public func setKeepsNightModeAfterAstro(_ isOn: Bool) {
        keepsNightModeAfterAstro = isOn
        store.set(isOn, forKey: Key.keepsNightModeAfterAstro)
    }

    /// Turns night mode on for the astro helper, if it is off, and records that the helper did,
    /// so ``nightModeAstroDidEnd()`` can turn it off again. A night mode already on is left as
    /// it is: it is the person's.
    func turnOnNightModeForAstro() {
        guard !isNightModeOn else { return }
        storeNightMode(true)
        setNightModeFromAstro(true)
    }

    /// Returns night mode to what it was before the astro helper turned it on: off, when the
    /// helper turned it on, the person hasn't changed it since, and
    /// ``keepsNightModeAfterAstro`` is off. Otherwise night mode stays as it is. Either way, the
    /// helper no longer owns it.
    func nightModeAstroDidEnd() {
        guard isNightModeFromAstro else { return }
        setNightModeFromAstro(false)
        if !keepsNightModeAfterAstro { storeNightMode(false) }
    }

    /// Records night mode and saves it.
    ///
    /// - Parameter isOn: Whether night mode is on.
    private func storeNightMode(_ isOn: Bool) {
        isNightModeOn = isOn
        store.set(isOn, forKey: Key.isNightModeOn)
    }

    /// Records whether the astro helper turned night mode on, and saves it.
    ///
    /// - Parameter isOn: The new ``isNightModeFromAstro``.
    func setNightModeFromAstro(_ isOn: Bool) {
        isNightModeFromAstro = isOn
        store.set(isOn, forKey: Key.isNightModeFromAstro)
    }

    /// Sets whether night mode tints the live viewfinder red, and saves the change.
    ///
    /// - Parameter isOn: Whether the viewfinder is tinted in night mode.
    public func setTintsViewfinderInNightMode(_ isOn: Bool) {
        tintsViewfinderInNightMode = isOn
        store.set(isOn, forKey: Key.tintsViewfinderInNightMode)
    }

    /// Turns Keep Screen On on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether the screen stays on while the camera is showing.
    public func setKeepsScreenOn(_ isOn: Bool) {
        keepsScreenOn = isOn
        store.set(isOn, forKey: Key.keepsScreenOn)
    }

    /// Sets how long Keep Screen On waits before it dims the screen, and saves the change.
    ///
    /// - Parameter choice: The Dim After choice.
    public func setDimAfter(_ choice: DimAfter) {
        dimAfter = choice
        store.set(choice.rawValue, forKey: Key.dimAfter)
    }

    /// Turns the Live Activity on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether a Live Activity shows a series and its saving.
    public func setShowsLiveActivity(_ isOn: Bool) {
        showsLiveActivity = isOn
        store.set(isOn, forKey: Key.showsLiveActivity)
    }

    /// Reads every setting from the store again, for a change made by another process (a
    /// Control Center control) or by ``apply(_:)``.
    ///
    /// Only values that differ are assigned, so the interface redraws only for what changed. A
    /// setting added to this type needs a line here.
    ///
    /// - Returns: `true` when any setting changed.
    @discardableResult
    public func reload() -> Bool {
        let stored = NopeSettings(store: store, configuration: configuration)
        let changes = [
            update(\.save, from: stored),
            update(\.showsManualControls, from: stored),
            update(\.startsInCleanView, from: stored),
            update(\.lastPhotoOpens, from: stored),
            update(\.overlays, from: stored),
            update(\.overlayOpacity, from: stored),
            update(\.cleanViewTools, from: stored),
            update(\.fastShutter, from: stored),
            update(\.flashMode, from: stored),
            update(\.torchLevel, from: stored),
            update(\.isNightModeOn, from: stored),
            update(\.tintsViewfinderInNightMode, from: stored),
            update(\.keepsScreenOn, from: stored),
            update(\.dimAfter, from: stored),
            update(\.keepsNightModeAfterAstro, from: stored),
            update(\.isNightModeFromAstro, from: stored),
            update(\.recordRun, from: stored),
            update(\.notesUnrecognizedEntries, from: stored),
            update(\.notedUnrecognizedEntries, from: stored),
            update(\.showsLiveActivity, from: stored),
            update(\.followsFaces, from: stored),
            update(\.smoothsPhotoFocus, from: stored),
            update(\.stabilizesLens, from: stored),
            update(\.captureControlItems, from: stored),
            update(\.offersControlsLock, from: stored),
            update(\.pinch, from: stored),
            update(\.hiddenDriveModes, from: stored),
            update(\.hiddenManualControls, from: stored),
            update(\.timerDelay, from: stored),
            update(\.burstSpeed, from: stored),
            update(\.startsOnTimer, from: stored),
            update(\.interval, from: stored),
            update(\.showsSteadyHint, from: stored),
            update(\.showsCloseUpHint, from: stored),
            update(\.appearance, from: stored),
            update(\.customColors, from: stored),
            update(\.shutterSound, from: stored),
            update(\.whenSharing, from: stored),
            update(\.neutralFileNames, from: stored),
            update(\.showsProcessedMarker, from: stored),
            update(\.showsNoRAWOnLensButtons, from: stored),
            update(\.showsFocalLengths, from: stored),
            update(\.photoSizes, from: stored),
            update(\.assistantAccess, from: stored),
            update(\.assistantAsk, from: stored),
            update(\.correctsDistortion, from: stored),
            update(\.meterMatch, from: stored),
            update(\.video, from: stored),
            update(\.cameraMode, from: stored),
            update(\.cameraModeOffer, from: stored),
            update(\.appValues, from: stored),
        ]
        return changes.contains(true)
    }

    /// Copies one setting from freshly loaded settings if it differs.
    ///
    /// - Parameters:
    ///   - keyPath: The setting.
    ///   - stored: Settings just loaded from the same store.
    /// - Returns: `true` when the value changed.
    private func update<Value: Equatable>(
        _ keyPath: ReferenceWritableKeyPath<NopeSettings, Value>, from stored: NopeSettings
    ) -> Bool {
        guard self[keyPath: keyPath] != stored[keyPath: keyPath] else { return false }
        self[keyPath: keyPath] = stored[keyPath: keyPath]
        return true
    }

    /// Changes the video choices, and saves the change. Numbers outside their range are brought
    /// inside it.
    ///
    /// - Parameter video: Every video choice.
    public func setVideo(_ video: VideoSettings) {
        self.video = video.clamped
        // Encoding a struct of numbers, strings and string-backed cases can't fail.
        store.set(try? JSONEncoder().encode(self.video), forKey: Key.video)
    }

    /// Turns the note about unrecognized entries on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether the app says so after saving.
    public func setNotesUnrecognizedEntries(_ isOn: Bool) {
        notesUnrecognizedEntries = isOn
        store.set(isOn, forKey: Key.notesUnrecognizedEntries)
    }

    /// Says which of a saved file's unrecognized entries the person hasn't been told about, and
    /// remembers them as told.
    ///
    /// - Parameter names: The names of the file's unrecognized entries
    ///   (``PhotoDetails/unrecognizedEntryNames``, ``VideoDetails/unrecognizedEntryNames``).
    /// - Returns: The new names, in the order given; empty when there are none or the note is off,
    ///   in which case nothing is remembered, so the note comes once it is turned on again.
    public func noteUnrecognizedEntries(_ names: [String]) -> [String] {
        guard notesUnrecognizedEntries else { return [] }
        var seen = notedUnrecognizedEntries
        let new = names.filter { seen.insert($0).inserted }
        guard !new.isEmpty else { return [] }
        notedUnrecognizedEntries = seen
        store.set(seen.sorted(), forKey: Key.notedUnrecognizedEntries)
        return new
    }

    /// Turns the note about unrecognized entries on again and forgets which entries were already
    /// noted: what Factory Defaults does. Undo doesn't bring the list back, so a note may come again.
    public func resetUnrecognizedEntryNotes() {
        setNotesUnrecognizedEntries(true)
        notedUnrecognizedEntries = []
        store.set([String](), forKey: Key.notedUnrecognizedEntries)
    }

    /// Keeps where the next recording's timecode starts with Record Run, for the next launch.
    ///
    /// - Parameter recordRun: ``VideoModel/recordRun`` after a recording was saved, or ``RecordRun/zero``
    ///   when the person resets it.
    public func setRecordRun(_ recordRun: RecordRun) {
        self.recordRun = recordRun
        // Encoding two numbers, or a number and a string, can't fail.
        store.set(try? JSONEncoder().encode(recordRun), forKey: Key.recordRun)
    }

    /// Remembers whether the camera is in Photo or Video, for the next launch.
    ///
    /// - Parameter mode: The mode the camera is in (``VideoModel/mode``).
    public func setCameraMode(_ mode: CameraMode) {
        cameraMode = mode
        store.set(mode.rawValue, forKey: Key.cameraMode)
    }

    /// Sets which modes the camera offers, and saves the change.
    ///
    /// - Parameter offer: Photo and Video, Photo Only or Video Only.
    public func setCameraModeOffer(_ offer: CameraModeOffer) {
        cameraModeOffer = offer
        store.set(offer.rawValue, forKey: Key.cameraModeOffer)
    }

    /// Turns Face Detection on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether detected faces steer autofocus and auto exposure.
    public func setFollowsFaces(_ isOn: Bool) {
        followsFaces = isOn
        store.set(isOn, forKey: Key.followsFaces)
    }

    /// Turns smooth autofocus in Photo on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether autofocus moves the lens more slowly in Photo.
    public func setSmoothsPhotoFocus(_ isOn: Bool) {
        smoothsPhotoFocus = isOn
        store.set(isOn, forKey: Key.smoothsPhotoFocus)
    }

    /// Turns Optical Stabilization on or off, and saves the change. It applies from the next photo
    /// (``CameraIntent/setLensStabilization(_:)``).
    ///
    /// - Parameter isOn: Whether photos ask the camera to hold the lens steady.
    public func setStabilizesLens(_ isOn: Bool) {
        stabilizesLens = isOn
        store.set(isOn, forKey: Key.stabilizesLens)
    }

    /// Adds an item to what a light press of the capture button offers, or takes it away, and
    /// saves the change. The app then sends ``captureControlItems`` to the camera
    /// (``CameraIntent/setCaptureControlItems(_:)``).
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - isOn: Whether the button offers it.
    public func setCaptureControl(_ item: CaptureControlItem, isOn: Bool) {
        let items = isOn ? captureControlItems + [item] : captureControlItems.filter { $0 != item }
        captureControlItems = CaptureControlItem.ordered(items)
        store.set(captureControlItems.map(\.rawValue), forKey: Key.captureControlItems)
    }

    /// Turns the offer to lock the controls on or off, and saves the change
    /// (``offersControlsLock``). It locks and unlocks nothing itself.
    ///
    /// - Parameter isOn: Whether the interface offers the lock.
    public func setOffersControlsLock(_ isOn: Bool) {
        offersControlsLock = isOn
        store.set(isOn, forKey: Key.offersControlsLock)
    }

    /// Sets what a pinch on the viewfinder does, and saves the change.
    ///
    /// - Parameter action: Switch Lenses or Off.
    public func setPinch(_ action: PinchAction) {
        pinch = action
        store.set(action.rawValue, forKey: Key.pinch)
    }

    /// Shows or hides one mode in the camera's row of shooting modes, and saves the change.
    /// Single can't be hidden: hiding it does nothing.
    ///
    /// Hiding the mode the camera is in doesn't change the camera by itself: the interface
    /// that hides it also sends ``CameraModel/leaveHiddenShootingMode(hidden:settings:)``.
    ///
    /// - Parameters:
    ///   - mode: The mode.
    ///   - isShown: Whether the row shows it.
    public func setShootingMode(_ mode: ShootingMode, isShown: Bool) {
        var hidden = hiddenDriveModes
        if isShown { hidden.remove(mode) } else { hidden.insert(mode) }
        setHiddenDriveModes(hidden)
    }

    /// Replaces the hidden modes, and saves the change. Single is left out.
    ///
    /// - Parameter hidden: The modes to leave out of the row.
    func setHiddenDriveModes(_ hidden: Set<ShootingMode>) {
        hiddenDriveModes = DriveModeVisibility.storable(hidden)
        // Sorted, so the same choice is always stored the same way.
        store.set(hiddenDriveModes.map(\.rawValue).sorted(), forKey: Key.hiddenDriveModes)
    }

    /// Shows or hides one control in the row of manual controls, and saves the change. The last one
    /// shown can't be hidden: hiding it does nothing (``ManualControlVisibility/canHide(_:hidden:)``).
    ///
    /// It doesn't change the camera by itself: the interface that hides a control also sends
    /// ``CameraModel/leaveHiddenManualControl(_:)``.
    ///
    /// - Parameters:
    ///   - control: The control.
    ///   - isShown: Whether the row shows it.
    public func setManualControl(_ control: ManualControl, isShown: Bool) {
        var hidden = hiddenManualControls
        if isShown {
            hidden.remove(control)
        } else if ManualControlVisibility.canHide(control, hidden: hidden) {
            hidden.insert(control)
        }
        setHiddenManualControls(hidden)
    }

    /// Replaces the hidden manual controls, and saves the change.
    ///
    /// - Parameter hidden: The controls to leave out of the row.
    func setHiddenManualControls(_ hidden: Set<ManualControl>) {
        hiddenManualControls = ManualControlVisibility.storable(hidden)
        // Sorted, so the same choice is always stored the same way.
        store.set(hiddenManualControls.map(\.rawValue).sorted(), forKey: Key.hiddenManualControls)
    }

    /// The Timer, Burst and Interval choices as stored (issues #265 and #274).
    public var rememberedDrive: RememberedDrive {
        RememberedDrive(timerDelay: timerDelay, burstSpeed: burstSpeed, startsOnTimer: startsOnTimer, interval: interval)
    }

    /// Stores the camera's Timer, Burst and Interval choices (``CameraModel/rememberedDrive``) when
    /// they changed (issues #265 and #274). Only a value that changed on the camera, and differs from the stored
    /// one, is written: a value that stays at its default is never written, and a value the camera
    /// didn't change keeps what a preset stored.
    ///
    /// - Parameters:
    ///   - choices: The camera's choices now.
    ///   - old: The camera's choices before the change, or `nil` to store every value that differs.
    public func storeRememberedDrive(_ choices: RememberedDrive, changedFrom old: RememberedDrive? = nil) {
        if choices.timerDelay != timerDelay, old?.timerDelay != choices.timerDelay {
            timerDelay = choices.timerDelay
            store.set(timerDelay.rawValue, forKey: Key.timerDelay)
        }
        if choices.burstSpeed != burstSpeed, old?.burstSpeed != choices.burstSpeed {
            burstSpeed = choices.burstSpeed
            store.set(burstSpeed.rawValue, forKey: Key.burstSpeed)
        }
        if choices.startsOnTimer != startsOnTimer, old?.startsOnTimer != choices.startsOnTimer {
            startsOnTimer = choices.startsOnTimer
            store.set(startsOnTimer, forKey: Key.startsOnTimer)
        }
        // No stored series counts as the default one, so a series left at its default is never
        // written, as for the other choices.
        if let series = choices.interval, series != (interval ?? .standard), old?.interval != series {
            interval = series
            store.set(StoredIntervalSettings.data(of: series), forKey: Key.interval)
        }
    }

    /// Forgets that the camera was left on Timer when the person has hidden Timer since
    /// (``hiddenDriveModes``), so the camera doesn't reopen on Timer once it is shown again
    /// (issue #265). The app calls it at launch, before ``CameraModel/restoreDrive(from:)``; the
    /// Lock Screen camera stores nothing.
    public func forgetTimerStartIfHidden() {
        guard startsOnTimer, hiddenDriveModes.contains(.timer) else { return }
        store.removeValue(forKey: Key.startsOnTimer)
        startsOnTimer = false
    }

    /// Writes the self-timer's delay even while it is the default, so a snapshot made now holds
    /// it and isn't taken for a preset from before 1.1.0 (``holdsTimerDelay(_:)``, issue #265), as
    /// ``storeLook()`` does for the look.
    func storeTimerDelay() {
        store.set(timerDelay.rawValue, forKey: Key.timerDelay)
    }

    /// Whether a preset's settings hold a self-timer delay: every preset saved by 1.1.0 or later
    /// does (``storeTimerDelay()``), and one saved before 1.1.0 doesn't (``SettingsPresets``,
    /// issue #265).
    ///
    /// - Parameter snapshot: The preset's settings.
    /// - Returns: `true` when the snapshot stores a delay.
    static func holdsTimerDelay(_ snapshot: NopeSettingsSnapshot) -> Bool {
        let values = try? PropertyListSerialization.propertyList(from: snapshot.values, format: nil) as? [String: Any]
        return values?[Key.timerDelay] != nil
    }

    /// Shows or hides the steady hint on the camera, and saves the change.
    ///
    /// - Parameter isOn: Whether the camera shows "Hold it steady or use a tripod." when the
    ///   shutter is slow for hand-holding.
    public func setShowsSteadyHint(_ isOn: Bool) {
        showsSteadyHint = isOn
        save.showsSteadyHint = isOn
        store.set(isOn, forKey: Key.showsSteadyHint)
    }

    /// Shows or hides the close-up hint on the camera, and saves the change.
    ///
    /// - Parameter isOn: Whether the camera says that the subject may be too close to focus.
    public func setShowsCloseUpHint(_ isOn: Bool) {
        showsCloseUpHint = isOn
        save.showsCloseUpHint = isOn
        store.set(isOn, forKey: Key.showsCloseUpHint)
    }

    /// Chooses an appearance, and saves the change. The custom colors are kept, so Custom can be
    /// returned to; choosing ``AppearanceIdentifier/custom`` applies them.
    ///
    /// - Parameter identifier: One of the app's appearances, or Custom.
    public func setAppearance(_ identifier: AppearanceIdentifier) {
        appearance = identifier
        store.set(identifier.rawValue, forKey: Key.appearance)
    }

    /// Stores one of the two custom colors, selects Custom, and saves the change. The other
    /// color keeps its stored value. The color is already 8-bit sRGB
    /// (``NopeRGB/init(clampingRed:green:blue:)`` clamps a picked one) and is not checked.
    ///
    /// - Parameters:
    ///   - color: The color.
    ///   - role: Which of the two it is.
    public func setCustomColor(_ color: NopeRGB, for role: ThemeColorRole) {
        var colors = customColors
        switch role {
        case .background: colors.background = color
        case .foreground: colors.foreground = color
        }
        storeCustomColors(colors)
        setAppearance(.custom)
    }

    /// Records the custom colors, and saves them.
    ///
    /// - Parameter colors: The two colors.
    private func storeCustomColors(_ colors: ThemeCustomColors) {
        customColors = colors
        store.set(colors.background.description, forKey: Key.customBackground)
        store.set(colors.foreground.description, forKey: Key.customForeground)
    }

    /// Writes the look (``appearance`` and ``customColors``) to the store even where it is still
    /// the default, so a preset saved now holds it: a preset without it is one from before 1.1.0,
    /// which leaves the look as it is (``SettingsPresets``).
    func storeLook() {
        if let appearance {
            setAppearance(appearance)
        }
        storeCustomColors(customColors)
    }

    /// Whether a snapshot holds a look: a preset saved in 1.1.0 or later does, one saved before
    /// does not, and an unreadable one is treated as holding none.
    ///
    /// - Parameter snapshot: A snapshot or a preset's settings.
    /// - Returns: `true` when it stores ``appearance``.
    static func holdsLook(_ snapshot: NopeSettingsSnapshot) -> Bool {
        let values = try? PropertyListSerialization.propertyList(from: snapshot.values, format: nil) as? [String: Any]
        return values?[Key.appearance] != nil
    }

    /// Whether a snapshot holds the video choices: a preset saved in 1.3.0 or later does; an
    /// unreadable one is treated as holding none.
    ///
    /// - Parameter snapshot: A snapshot or a preset's settings.
    /// - Returns: `true` when it stores ``video``.
    static func holdsVideo(_ snapshot: NopeSettingsSnapshot) -> Bool {
        let values = try? PropertyListSerialization.propertyList(from: snapshot.values, format: nil) as? [String: Any]
        return values?[Key.video] != nil
    }

    /// Turns Shutter Sound on or off, and saves the change. It applies from the next photo.
    ///
    /// - Parameter isOn: Whether the system plays its shutter sound for each photo.
    public func setShutterSound(_ isOn: Bool) {
        shutterSound = isOn
        store.set(isOn, forKey: Key.shutterSound)
    }

    /// Sets what Share… in the app shares, and saves the change. Only the When Sharing page and
    /// Factory Defaults change it.
    ///
    /// - Parameter choice: As Saved, Without Optional Details or Ask Each Time.
    public func setWhenSharing(_ choice: WhenSharing) {
        whenSharing = choice
        save.whenSharing = choice
        store.set(choice.rawValue, forKey: Key.whenSharing)
    }

    /// Turns Neutral File Names on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether every name the app gives a file is random.
    public func setNeutralFileNames(_ isOn: Bool) {
        neutralFileNames = isOn
        save.neutralFileNames = isOn
        store.set(isOn, forKey: Key.neutralFileNames)
    }

    /// Shows or hides the "Processed" marker, and saves the change.
    ///
    /// - Parameter isOn: Whether the camera shows the marker before a photo is taken with a lens
    ///   without Bayer RAW.
    public func setShowsProcessedMarker(_ isOn: Bool) {
        showsProcessedMarker = isOn
        store.set(isOn, forKey: Key.showsProcessedMarker)
    }

    /// Shows or hides "No RAW" on the lens buttons, and saves the change (issue #267).
    ///
    /// - Parameter isOn: Whether a lens button says "No RAW" on a lens without Bayer RAW.
    public func setShowsNoRAWOnLensButtons(_ isOn: Bool) {
        showsNoRAWOnLensButtons = isOn
        store.set(isOn, forKey: Key.showsNoRAWOnLensButtons)
    }

    /// Names the lens buttons by focal length or by magnification, and saves the change.
    ///
    /// - Parameter isOn: Whether the lens buttons show each lens's 35 mm equivalent focal length
    ///   in millimeters in place of its magnification.
    public func setShowsFocalLengths(_ isOn: Bool) {
        showsFocalLengths = isOn
        store.set(isOn, forKey: Key.showsFocalLengths)
    }

    /// Turns Distortion Correction on or off, and saves the change. The camera applies it from
    /// its next start (``CameraIntent/setDistortionCorrection(_:)``).
    ///
    /// - Parameter isOn: Whether a processed photo keeps the camera's geometric distortion
    ///   correction on, on a lens that lets apps turn it off.
    public func setCorrectsDistortion(_ isOn: Bool) {
        correctsDistortion = isOn
        store.set(isOn, forKey: Key.correctsDistortion)
    }

    /// Sets how solid the backgrounds over the live picture are, and saves the change.
    ///
    /// - Parameter opacity: The opacity, 10% to 100%.
    public func setOverlayOpacity(_ opacity: OverlayOpacity) {
        overlayOpacity = opacity
        store.set(opacity.percent, forKey: Key.overlayOpacity)
    }

    /// Sets which viewfinder tools stay while the controls are hidden, and saves the change.
    ///
    /// - Parameter tools: What stays in Photo and in Video.
    public func setCleanViewTools(_ tools: CleanViewTools) {
        cleanViewTools = tools
        store.set(tools.storedValue, forKey: Key.cleanViewTools)
    }

    /// Sets Calibration, and saves the change, on the device only. The Light Meter shows the
    /// new value at once.
    ///
    /// - Parameter match: The adjustment; ``MeterMatch/off`` for none.
    public func setMeterMatch(_ match: MeterMatch) {
        meterMatch = match
        store.set(match.thirds, forKey: Key.meterMatch)
    }

    /// The photo size chosen for a lens, as the camera will use it: the choice when the lens
    /// offers it, otherwise the lens's default.
    ///
    /// - Parameter lens: A lens.
    /// - Returns: The size, or `nil` when the lens reported none.
    public func photoSize(for lens: Lens) -> PhotoDimensions? {
        lens.photoSize(for: photoSizes[lens.id])
    }

    /// Chooses a lens's photo size, and saves the change. Choosing the lens's default removes
    /// the stored choice.
    ///
    /// - Parameters:
    ///   - size: One of the lens's ``Lens/photoSizeChoices``; any other size does nothing.
    ///   - lens: The lens.
    public func setPhotoSize(_ size: PhotoDimensions, for lens: Lens) {
        guard lens.photoSizeChoices.contains(size) else { return }
        photoSizes[lens.id] = size == lens.defaultPhotoSize ? nil : size
        // Encoding a dictionary of strings to pairs of integers can't fail.
        store.set(try? JSONEncoder().encode(photoSizes), forKey: Key.photoSizes)
    }

    /// Turns Assistant Access on or off, and saves the change. Only the Assistant Access page
    /// calls it.
    ///
    /// - Parameter isOn: Whether assistants may use the app's actions.
    public func setAssistantAccess(_ isOn: Bool) {
        assistantAccess = isOn
        store.set(isOn, forKey: Key.assistantAccess)
    }

    /// Sets when the app asks before an assistant action runs, and saves the change. Only the
    /// Assistant Access page calls it.
    ///
    /// - Parameter level: The choice.
    public func setAssistantAsk(_ level: AssistantAskLevel) {
        assistantAsk = level
        store.set(level.rawValue, forKey: Key.assistantAsk)
    }

    /// Puts back the Privacy group's photo settings (Details in Each File, Location and Sign
    /// Each Photo, all held in ``metadata``), Assistant Access, Shutter Sound, When Sharing,
    /// Neutral File Names, Shooting Modes and Last Photo Opens, after a preset replaced the other
    /// settings. Privacy rule
    /// (`docs/design/assistant-access.md`, 7.4): a preset applied through an assistant never
    /// changes a Privacy setting, and no preset changes Assistant Access. No saved preset changes
    /// Shutter Sound (docs/plans/1.1.0.md, decision 5), When Sharing or Neutral File Names
    /// either (3.9 and 3.10).
    ///
    /// - Parameters:
    ///   - metadata: The metadata settings to keep, or `nil` to keep the preset's.
    ///   - assistant: The Assistant Access values to keep, or `nil` to keep the preset's.
    ///   - shutterSound: The Shutter Sound choice to keep, or `nil` to keep the preset's.
    ///   - whenSharing: The When Sharing choice to keep, or `nil` to keep the preset's.
    ///   - neutralFileNames: The Neutral File Names choice to keep, or `nil` to keep the
    ///     preset's.
    ///   - hiddenDriveModes: The Shooting Modes choice to keep, or `nil` to keep the preset's.
    ///   - lastPhotoOpens: The Last Photo Opens choice to keep, or `nil` for the preset's, which
    ///     holds none unless it is the settings from before an apply (Undo): Photos, the
    ///     default, for Factory Defaults. Either way the choice is stored, so a later launch
    ///     never decides it again (``SharedSettingsStore/prepareAppStore(from:domainName:to:)``).
    ///   - look: The appearance and custom colors to keep, or `nil` to keep the preset's: kept
    ///     when a preset from before 1.1.0, which holds no look, is applied.
    ///   - meterMatch: The Calibration adjustment to keep, or `nil` to keep the preset's,
    ///     which holds none: Off, for Factory Defaults.
    ///   - overlayOpacity: The overlay opacity to keep, or `nil` to keep the preset's, which holds
    ///     none: the app's first value, for Factory Defaults.
    ///   - hiddenManualControls: The hidden manual controls to keep, or `nil` to keep the preset's,
    ///     which holds none: the app's first value, for Factory Defaults.
    ///   - cleanViewTools: The tools kept while the controls are hidden, or `nil` to keep the preset's,
    ///     which holds none: the app's first value, for Factory Defaults.
    func restore(
        metadata: MetadataSettings?, assistant: (isOn: Bool, ask: AssistantAskLevel)?, shutterSound: Bool?,
        whenSharing: WhenSharing? = nil, neutralFileNames: Bool? = nil, hiddenDriveModes: Set<ShootingMode>? = nil,
        lastPhotoOpens: LastPhotoOpens? = nil, look: (appearance: AppearanceIdentifier?, colors: ThemeCustomColors)? = nil,
        meterMatch: MeterMatch? = nil, overlayOpacity: OverlayOpacity? = nil,
        hiddenManualControls: Set<ManualControl>? = nil, cleanViewTools: CleanViewTools? = nil
    ) {
        if let metadata {
            save.metadata = metadata
            storeSave()
        }
        if let assistant {
            setAssistantAccess(assistant.isOn)
            setAssistantAsk(assistant.ask)
        }
        if let shutterSound {
            setShutterSound(shutterSound)
        }
        if let whenSharing {
            setWhenSharing(whenSharing)
        }
        if let neutralFileNames {
            setNeutralFileNames(neutralFileNames)
        }
        if let hiddenDriveModes {
            setHiddenDriveModes(hiddenDriveModes)
        }
        setLastPhotoOpens(lastPhotoOpens ?? self.lastPhotoOpens)
        if let meterMatch {
            setMeterMatch(meterMatch)
        }
        if let overlayOpacity {
            setOverlayOpacity(overlayOpacity)
        }
        if let cleanViewTools {
            setCleanViewTools(cleanViewTools)
        }
        if let hiddenManualControls {
            setHiddenManualControls(hiddenManualControls)
        }
        if let look {
            storeCustomColors(look.colors)
            if let appearance = look.appearance {
                setAppearance(appearance)
            }
        }
    }

    /// The Assistant Access check with the stored choices.
    ///
    /// - Parameter deviceIsLocked: Whether the device is locked now.
    /// - Returns: The check.
    public func assistantAccess(deviceIsLocked: Bool) -> AssistantAccess {
        AssistantAccess(isOn: assistantAccess, ask: assistantAsk, deviceIsLocked: deviceIsLocked)
    }

    /// Moves the "Manual controls" option from the key used before `NopeSettings` existed,
    /// once: a stored value is kept unless this model already has one, and the old key is
    /// removed.
    private func migrateManualControlsOption() {
        guard store.object(forKey: Key.legacyManualControls) != nil else { return }
        if store.object(forKey: Key.showsManualControls) == nil {
            setShowsManualControls(store.bool(forKey: Key.legacyManualControls))
        }
        store.removeValue(forKey: Key.legacyManualControls)
    }

    /// Deletes the stored values of settings that were removed (``Key/retiredKeys``), once at
    /// the first launch of the version that removed them and whenever an older snapshot brings
    /// one back. A removed setting has no effect, so nothing tells the person.
    private func removeRetiredSettings() {
        for key in Key.retiredKeys where store.object(forKey: key) != nil {
            store.removeValue(forKey: key)
        }
    }

    /// Writes the save settings to the store.
    private func storeSave() {
        // Encoding a struct of Booleans, strings and sets of string-backed cases can't fail.
        store.set(try? JSONEncoder().encode(save), forKey: Key.save)
    }

    /// The store keys.
    enum Key {
        /// The save settings, as JSON-encoded ``SaveSettings``.
        static let save = "NopeSettings.save"
        /// Whether the manual controls are shown, a Boolean.
        static let showsManualControls = "NopeSettings.showsManualControls"
        /// The key the "Manual controls" option used before `NopeSettings`, migrated once.
        static let legacyManualControls = "manualControlsEnabled"
        /// Whether the camera starts in clean view, a Boolean.
        static let startsInCleanView = "NopeSettings.startsInCleanView"
        /// What a tap on Last Photo opens, a ``LastPhotoOpens`` raw value. Inside
        /// ``SharedSettingsStore/keyPrefix``; presets leave it out (``presetExcludedKeys``).
        static let lastPhotoOpens = "NopeSettings.lastPhotoOpens"
        /// How fast a shutter full auto prefers, a ``FastShutter`` raw value.
        static let fastShutter = "NopeSettings.fastShutter"
        /// When the flash fires, a ``FlashMode`` raw value.
        static let flashMode = "NopeSettings.flashMode"
        /// The torch's brightness, a number from 0.01 to 1.
        static let torchLevel = "NopeSettings.torchLevel"
        /// Whether night mode is on, a Boolean.
        static let isNightModeOn = "NopeSettings.isNightModeOn"
        /// Whether night mode tints the viewfinder, a Boolean.
        static let tintsViewfinderInNightMode = "NopeSettings.tintsViewfinderInNightMode"
        /// Whether the screen stays on while the camera is showing, a Boolean.
        static let keepsScreenOn = "NopeSettings.keepsScreenOn"
        /// How long Keep Screen On waits before it dims, a ``DimAfter`` raw value.
        static let dimAfter = "NopeSettings.dimAfter"
        /// The interval series used last, as JSON (``StoredIntervalSettings``, issue #274).
        /// Missing until the camera's series first changes, and after Factory Defaults.
        static let interval = "NopeSettings.interval"
        /// Whether night mode stays on after the astro helper ends, a Boolean.
        static let keepsNightModeAfterAstro = "NopeSettings.keepsNightModeAfterAstro"
        /// Whether the astro helper turned night mode on, a Boolean. Not a setting, so outside
        /// ``SharedSettingsStore/keyPrefix``: presets and snapshots don't carry it.
        static let isNightModeFromAstro = "NopeAstro.isNightModeFromAstro"
        /// Where Record Run's next timecode starts, as JSON (``RecordRun``). Not a setting, so outside
        /// ``SharedSettingsStore/keyPrefix``.
        static let recordRun = "NopeRecordRun.end"
        /// Whether the note about unrecognized entries is on, a Boolean. Not a camera setting, so
        /// outside ``SharedSettingsStore/keyPrefix``: no preset or snapshot holds it.
        static let notesUnrecognizedEntries = "NopeUnrecognizedEntries.notes"
        /// The names of the entries already noted, sorted strings; outside the prefix for the same reason.
        static let notedUnrecognizedEntries = "NopeUnrecognizedEntries.noted"
        /// Whether the Live Activity is on, a Boolean.
        static let showsLiveActivity = "NopeSettings.showsLiveActivity"
        /// Whether detected faces steer autofocus and auto exposure, a Boolean.
        static let followsFaces = "NopeSettings.followsFaces"
        /// Whether autofocus moves the lens more slowly in Photo, a Boolean.
        static let smoothsPhotoFocus = "NopeSettings.smoothsPhotoFocus"
        /// Whether photos ask the camera to hold the lens steady, a Boolean.
        static let stabilizesLens = "NopeSettings.stabilizesLens"
        /// What a light press of the capture button offers, an array of ``CaptureControlItem``
        /// raw values in the order of its cases.
        static let captureControlItems = "NopeSettings.captureControlItems"
        /// Whether the lock of the controls is offered.
        static let offersControlsLock = "NopeSettings.offersControlsLock"
        /// What a pinch on the viewfinder does, a ``PinchAction`` raw value.
        static let pinch = "NopeSettings.pinch"
        /// The modes left out of the camera's row, an array of ``ShootingMode`` raw values.
        /// Inside ``SharedSettingsStore/keyPrefix``, so the Lock Screen camera's snapshot carries
        /// it; presets leave it out (``presetExcludedKeys``).
        static let hiddenDriveModes = "NopeSettings.hiddenDriveModes"
        /// What stays while the controls are hidden, one number (``CleanViewTools/storedValue``; issue
        /// #447); presets leave it out (``presetExcludedKeys``).
        static let cleanViewTools = "NopeSettings.cleanViewTools"
        /// The manual controls left out of the row, a sorted list of ``ManualControl`` raw values
        /// (issue #441); presets leave it out (``presetExcludedKeys``).
        static let hiddenManualControls = "NopeSettings.hiddenManualControls"
        /// The self-timer's delay, a ``SelfTimerDelay`` raw value in seconds (issue #265). In the
        /// snapshot and in presets.
        static let timerDelay = "NopeSettings.timerDelay"
        /// The burst speed, a ``BurstSpeed`` raw value (issue #265). In the snapshot and in presets.
        static let burstSpeed = "NopeSettings.burstSpeed"
        /// Whether the camera opens on Timer, a Boolean (issue #265). In the snapshot and in presets.
        static let startsOnTimer = "NopeSettings.startsOnTimer"
        /// Whether the steady hint is shown, a Boolean.
        static let showsSteadyHint = "NopeSettings.showsSteadyHint"
        /// Whether the close-up hint is shown, a Boolean. In the snapshot and in presets.
        static let showsCloseUpHint = "NopeSettings.showsCloseUpHint"
        /// The chosen appearance, an ``AppearanceIdentifier`` raw value. In the snapshot and in
        /// presets.
        static let appearance = "NopeSettings.appearance"
        /// The custom background color, as `#RRGGBB`.
        static let customBackground = "NopeSettings.customColors.background"
        /// The custom text and buttons color, as `#RRGGBB`.
        static let customForeground = "NopeSettings.customColors.foreground"
        /// The key of the burst count setting, which 1.0.0 stored (issue #121) and 1.1.0 removed (issue
        /// #180). A 1.0.0 value is deleted at launch (``retiredKeys``) and ignored in a preset.
        static let removedBurstLimit = "NopeSettings.burstLimit"
        /// The key of Keep Readout in Clean View, which 1.0.0 and 1.1.0 stored (issue #52) and
        /// 1.2.0 removed. A stored value is deleted at launch (``retiredKeys``) and ignored in a preset.
        static let removedReadoutPin = "NopeSettings.overlays.pinsLiveReadout"
        /// The keys of removed settings: deleted from the store at launch, and never written back
        /// from a snapshot or a preset saved by an older version.
        static let retiredKeys: Set<String> = [removedBurstLimit, removedReadoutPin]
        /// Whether Shutter Sound is on, a Boolean; missing reads as on, the default, and is
        /// never written at launch (issue #233). Inside ``SharedSettingsStore/keyPrefix``, so
        /// the Lock Screen camera's snapshot carries it; presets leave it out
        /// (``presetExcludedKeys``).
        static let shutterSound = "NopeSettings.shutterSound"
        /// What Share… shares, a ``WhenSharing`` raw value. Inside
        /// ``SharedSettingsStore/keyPrefix``, so the Lock Screen camera's snapshot carries it;
        /// presets leave it out (``presetExcludedKeys``).
        static let whenSharing = "NopeSettings.whenSharing"
        /// Whether Neutral File Names is on, a Boolean. In the snapshot; presets leave it out.
        static let neutralFileNames = "NopeSettings.neutralFileNames"
        /// Whether the "Processed" marker is shown, a Boolean.
        static let showsProcessedMarker = "NopeSettings.showsProcessedMarker"
        /// Whether the lens buttons say "No RAW", a Boolean (issue #267).
        static let showsNoRAWOnLensButtons = "NopeSettings.showsNoRAWOnLensButtons"
        /// Whether the lens buttons show focal lengths in millimeters, a Boolean. In presets.
        static let showsFocalLengths = "NopeSettings.showsFocalLengths"
        /// The photo size chosen for each lens, as JSON-encoded `[Lens.ID: PhotoDimensions]`.
        static let photoSizes = "NopeSettings.photoSizes"
        /// Whether Assistant Access is on, a Boolean. Inside ``SharedSettingsStore/keyPrefix``,
        /// so the Lock Screen camera's snapshot shows it; presets leave it out
        /// (``assistantKeys``).
        static let assistantAccess = "NopeSettings.assistantAccess"
        /// When to ask first, an ``AssistantAskLevel`` raw value.
        static let assistantAsk = "NopeSettings.assistantAsk"
        /// Whether Distortion Correction is on, a Boolean (decision 211, item A7). In the
        /// snapshot and in presets.
        static let correctsDistortion = "NopeSettings.correctsDistortion"
        /// The opacity of the backgrounds over the picture, a whole number of percent (issue #446);
        /// presets leave it out (``presetExcludedKeys``).
        static let overlayOpacity = "NopeSettings.overlayOpacity"
        /// Calibration, a whole number of thirds of a stop (issue #391). Inside
        /// ``SharedSettingsStore/keyPrefix``; presets leave it out (``presetExcludedKeys``).
        static let meterMatch = "NopeSettings.meterMatch"
        /// Every video choice, as JSON-encoded ``VideoSettings``.
        static let video = "NopeSettings.video"
        /// The mode the camera was left in, a ``CameraMode`` raw value.
        static let cameraMode = "NopeSettings.cameraMode"
        /// The modes the camera offers, a ``CameraModeOffer`` raw value.
        static let cameraModeOffer = "NopeSettings.cameraModeOffer"
        /// The Assistant Access keys, which no preset stores or applies.
        static let assistantKeys: Set<String> = [assistantAccess, assistantAsk]
        /// Every key no preset stores or applies: Assistant Access; Shutter Sound, because
        /// applying a preset should never make the phone start or stop making a sound
        /// (docs/plans/1.1.0.md, decision 5); When Sharing, so a preset never changes what a share
        /// holds (3.9); Neutral File Names (3.10); Shooting Modes, so applying a preset never
        /// changes which controls exist (docs/design/release-1.1.md, section 27); and Last Photo
        /// Opens, which is how the camera screen behaves, not how a photo is taken
        /// (docs/design/release-1.1-final.md, 35.1); Calibration, which is about the
        /// device and the person's meter (issue #391); the overlay opacity, which is about the
        /// person's eyes and the light they stand in, not how a photo is taken (issue #446); the
        /// hidden manual controls, for the reason of Shooting Modes (issue #441); and the tools kept
        /// while the controls are hidden, which is how the camera screen behaves (issue #447).
        static let presetExcludedKeys: Set<String> = assistantKeys.union([
            shutterSound, whenSharing, neutralFileNames, hiddenDriveModes, lastPhotoOpens, meterMatch,
            overlayOpacity, hiddenManualControls, cleanViewTools,
        ])
    }
}

/// Reads a setting from the store, then from the app's factory settings
/// (``NopeConfiguration/factorySettings``, decision 202).
///
/// Every read of ``NopeSettings/init(store:configuration:)`` and of ``OverlayOptions`` goes
/// through it. Writes, snapshots, the migration and the removal of retired settings use the
/// store alone, so the factory settings are never written and a snapshot holds stored values
/// only. A key the store holds is read from the store, whatever its value, so an unreadable
/// stored value falls back to the package's default and never to a factory value (AGENTS.md,
/// "Fail closed").
struct SettingsReader {
    /// The settings' store.
    let store: any SettingsStoring

    /// The factory settings' values, or `nil` when the factory snapshot holds no settings key or
    /// can't be read.
    let factory: InMemorySettingsStore?

    /// Creates a reader.
    ///
    /// - Parameters:
    ///   - store: The settings' store.
    ///   - factorySettings: The app's factory settings. Only settings keys are taken from it
    ///     (``NopeSettings/isCopied(_:)``); any other key is ignored.
    init(store: any SettingsStoring, factorySettings: NopeSettingsSnapshot) {
        self.store = store
        let values =
            (try? PropertyListSerialization.propertyList(from: factorySettings.values, format: nil) as? [String: Any])
            ?? [:]
        let settings = values.filter { NopeSettings.isCopied($0.key) }
        factory = settings.isEmpty ? nil : InMemorySettingsStore(values: settings)
    }

    /// The store that answers for a key: the settings' store when it holds the key or there are
    /// no factory settings, the factory settings otherwise.
    ///
    /// - Parameter key: The key.
    /// - Returns: The store to read.
    private func source(for key: String) -> any SettingsStoring {
        guard store.object(forKey: key) == nil, let factory else { return store }
        return factory
    }

    /// The value.
    ///
    /// - Parameter key: The key.
    /// - Returns: The stored value, else the factory value, else `nil`.
    func object(forKey key: String) -> Any? {
        source(for: key).object(forKey: key)
    }

    /// The value as a Boolean, as ``SettingsStoring/bool(forKey:)`` reads it.
    ///
    /// - Parameter key: The key.
    /// - Returns: The Boolean.
    func bool(forKey key: String) -> Bool {
        source(for: key).bool(forKey: key)
    }

    /// The value as an integer, as ``SettingsStoring/integer(forKey:)`` reads it.
    ///
    /// - Parameter key: The key.
    /// - Returns: The integer.
    func integer(forKey key: String) -> Int {
        source(for: key).integer(forKey: key)
    }

    /// The value as a number, as ``SettingsStoring/double(forKey:)`` reads it.
    ///
    /// - Parameter key: The key.
    /// - Returns: The number.
    func double(forKey key: String) -> Double {
        source(for: key).double(forKey: key)
    }

    /// The value as a string, as ``SettingsStoring/string(forKey:)`` reads it.
    ///
    /// - Parameter key: The key.
    /// - Returns: The string, or `nil`.
    func string(forKey key: String) -> String? {
        source(for: key).string(forKey: key)
    }

    /// The video choices, value by value: the stored one, else the factory settings' one, else
    /// ``VideoSettings/neutral``'s.
    ///
    /// - Returns: The choices.
    func videoSettings() -> VideoSettings {
        let base = factoryVideoSettings()
        return store.data(forKey: NopeSettings.Key.video).map { VideoSettings.decoded(from: $0, base: base) } ?? base
    }

    /// The factory settings' video choices, value by value, else ``VideoSettings/neutral``'s.
    ///
    /// - Returns: The choices.
    func factoryVideoSettings() -> VideoSettings {
        factory?.data(forKey: NopeSettings.Key.video).map { VideoSettings.decoded(from: $0, base: .neutral) } ?? .neutral
    }

    /// The value as an array of strings, as ``SettingsStoring/stringArray(forKey:)`` reads it.
    ///
    /// - Parameter key: The key.
    /// - Returns: The array, or `nil`.
    func stringArray(forKey key: String) -> [String]? {
        source(for: key).stringArray(forKey: key)
    }

    /// The factory settings' save settings, or `nil` when the factory settings hold none that
    /// can be read.
    var factorySaveSettings: SaveSettings? {
        factory?.data(forKey: NopeSettings.Key.save).flatMap { try? JSONDecoder().decode(SaveSettings.self, from: $0) }
    }

    /// The value as data, as ``SettingsStoring/data(forKey:)`` reads it.
    ///
    /// - Parameter key: The key.
    /// - Returns: The data, or `nil`.
    func data(forKey key: String) -> Data? {
        source(for: key).data(forKey: key)
    }
}

/// What a tap on Last Photo, the picture beside the shutter, opens (Last Photo Opens, issue #263;
/// docs/design/release-1.1-final.md, section 35).
///
/// Stability: stable since 1.2.
///
/// The raw values are stored in the settings and the Lock Screen camera's snapshot: never rename
/// one.
public enum LastPhotoOpens: String, CaseIterable, Sendable {
    /// The Photos app, at its own last place: iOS has no documented way to open Photos at one
    /// photo. The default for a new install and Factory Defaults.
    case photos
    /// The app's own Last Photo viewer, as in 1.0.0: kept for people who update from it.
    case viewer
}

/// What Share… in the app shares (When Sharing, issue #132; docs/design/release-1.1.md, 7.2).
///
/// Stability: stable since 1.2.
///
/// The raw values are stored in the settings and the Lock Screen camera's snapshot: never
/// rename one.
public enum WhenSharing: String, CaseIterable, Sendable {
    /// The saved file as it is, with every detail in it and its signature. The default.
    case asSaved
    /// A copy with the optional details removed, with no date and no signature
    /// (``ShareWithoutDetails``).
    case withoutOptionalDetails
    /// The share step asks each time, with neither option chosen.
    case askEachTime
}

/// Which of a custom theme's two colors (Appearance, issue #138; docs/design/release-1.1.md,
/// 13.10, "The Custom Colors rows").
///
/// Stability: stable since 1.2.
public enum ThemeColorRole: CaseIterable, Sendable {
    /// The background: the camera's rows, the viewer and pages.
    case background
    /// Text, symbols and buttons.
    case foreground
}

/// The person's two custom colors (``NopeSettings/customColors``), stored as `#RRGGBB`.
///
/// Stability: stable since 1.2.
public struct ThemeCustomColors: Hashable, Sendable {
    /// The background.
    public var background: NopeRGB

    /// The color for text and buttons.
    public var foreground: NopeRGB

    /// Creates the pair.
    ///
    /// - Parameters:
    ///   - background: The background.
    ///   - foreground: The color for text and buttons.
    public init(background: NopeRGB, foreground: NopeRGB) {
        self.background = background
        self.foreground = foreground
    }

    /// Standard's two colors, black and white: the default, before any color is chosen and after
    /// Factory Defaults (docs/design/release-1.1.md, 13.5).
    public static let standard = ThemeCustomColors(background: .black, foreground: .white)

    /// One of the two colors.
    ///
    /// - Parameter role: Which one.
    /// - Returns: The color.
    public func color(for role: ThemeColorRole) -> NopeRGB {
        switch role {
        case .background: background
        case .foreground: foreground
        }
    }

    /// Reads a stored color.
    ///
    /// - Parameter text: The color as `#RRGGBB`, as ``NopeRGB/description`` writes it.
    /// - Returns: The color, or `nil` for any other text.
    static func color(from text: String) -> NopeRGB? {
        guard text.count == 7, text.first == "#", text.dropFirst().allSatisfy(\.isHexDigit),
            let value = UInt32(text.dropFirst(), radix: 16)
        else { return nil }
        return NopeRGB(hex: value)
    }
}

/// The identifier of the appearance the person chose (Appearance, issue #138; decision 209).
///
/// Stability: stable since 1.2.
///
/// The package stores it and gives it back (``NopeSettings/appearance``); what it means is the
/// app's own. An app can use its themes' names (such as `standard` or `hotPink`); the key is the
/// one 1.1.0 stored its theme under, so an update keeps the chosen theme. The one
/// identifier the package knows is ``custom``, the person's own two colors
/// (``NopeSettings/customColors``), which ``NopeSettings/setCustomColor(_:for:)`` selects.
///
/// ```swift
/// settings.setAppearance("midnight")
/// let isMidnight = settings.appearance == "midnight"
/// ```
public struct AppearanceIdentifier: RawRepresentable, Hashable, Codable, Sendable, ExpressibleByStringLiteral {
    /// The stored string.
    public let rawValue: String

    /// Creates an identifier from its stored string.
    ///
    /// - Parameter rawValue: The string, such as `standard`.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Creates an identifier from a string literal.
    ///
    /// - Parameter value: The string.
    public init(stringLiteral value: String) {
        self.init(rawValue: value)
    }

    /// The person's own two colors (``NopeSettings/customColors``), stored as `custom`.
    public static let custom: AppearanceIdentifier = "custom"
}
