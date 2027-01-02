# What the package stores, and how your app manages it

This page is for a developer whose app is built on the Swift package in this repository, NopeKit. It
says what the package keeps on the device, how your app reads and changes it, how to keep settings of
your own beside it, how to carry stored data from one version of your app to the next, and how to
reset or delete it. The last part lists every stored value.

The code samples are copied from
[`Tools/PackageConsumer/`](../Tools/PackageConsumer/Sources/PackageConsumer/ConsumerStoredData.swift),
which is built in CI with plain imports only. `AppSetting`, `StoredDataUpdate` and
`SettingsPresets.reload()` are new in 1.3.0. What Photivra Nope Camera itself stores, and why, is in
[PRIVACY.md](PRIVACY.md).

## At a glance

| Data | Where it is kept | Read and change it with |
| --- | --- | --- |
| The person's settings | The settings store your app passes, `SettingsStoring` | `NopeSettings` |
| Your app's own settings | The same store | `AppSetting`, through `NopeSettings` |
| Saved presets | The same store | `SettingsPresets` |
| Imported LUTs (picture styles in the code) | A folder your app chooses | `PictureStyles` |
| Imported viewfinder tables | Another folder your app chooses | `ViewfinderTables` |
| Photos and videos | Not kept: handed to the save destination your app passes | `PhotoLibrary`, `RecordingSaver` |
| Files used during a save, share or recording | The temporary directory, deleted afterwards | `TemporaryFiles` |

Everything stays on the device unless a store or save destination your app writes sends it
elsewhere. The package makes no network calls and keeps no log of photos. Device backups include the
settings and the folders, as they include any app's data.

## Four rules

1. **Go through the types above.** Don't write the package's keys or files yourself. The setters
   hold the rules (the last format can't be turned off, a number is kept in its range), tell the
   interface, and save at once.
2. **Never reuse the package's names.** Every key it stores starts with `Nope`, and a later version
   may add more. Give your own keys another start, or use `AppSetting`, which keeps a place where the
   package stores nothing.
3. **Never rename what you have shipped.** The name of an `AppSetting`, a stored choice's raw value,
   a folder's name and the App Group's identifier are how the next version finds the data.
4. **Read stored data as if it could be damaged.** The package does: a value it can't read becomes
   the default, and unreadable save settings become the most private ones. One damaged preset or LUT
   is left out without losing the others.

## Choose the store

`NopeSettings` takes any `SettingsStoring`. There are two in the package:

- `UserDefaultsSettingsStore`, over `UserDefaults.standard`, or over an App Group's `UserDefaults`
  when your app has controls or widgets that read the settings
  (`SharedSettingsStore.defaults(groupIdentifier:)`).
- `InMemorySettingsStore`, for tests and previews. It keeps nothing.

You can write your own, for example one that also keeps the values in iCloud. It must be safe to call
from any thread, and call its observers after each change. A store that sends the values off the
device changes what your app can say about privacy.

**When the store changes without your objects**, call `reload()` on them. This happens when another
process of your app writes the store, or your own store receives a value from elsewhere:

```swift
static func storeChangedElsewhere(settings: NopeSettings, presets: SettingsPresets) {
    settings.reload()
    presets.reload()
}
```

`SharedSettingsSync` does the first of the two for you, between your app and its extensions. It
reloads the settings, not the presets: call `presets.reload()` when your app returns to the
foreground if another process saves presets.

## Read and change the settings

Read a property of `NopeSettings`, and change it with its setter. An interface that reads a property
follows its changes through Observation. The first value of each setting is your app's to choose
([BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md), "Give your app its names and
configuration"), and the built-in ones are in [PACKAGE.md](PACKAGE.md), "Each setting's built-in
value". A setting nobody changed isn't stored, so a new factory value reaches everyone who never
chose. The settings in `NopeSettings.save` are stored together, and so are the video ones: changing
one stores the others as they are.

## Keep settings of your own

Declare each setting once, with a name, a default and a scope. The value can be any type that is
`Codable` and `Sendable`:

```swift
extension AppSetting where Value == TipChoice {
    /// Which tips the app shows. Presets include it and Factory Defaults resets it.
    static var tips: Self { Self(name: "tips", defaultValue: .all, scope: .withSettings) }
}

extension AppSetting where Value == Bool {
    /// The switch that `tips` replaced, read only by the update below.
    static var showsTips: Self { Self(name: "showsTips", defaultValue: true, scope: .withSettings) }

    /// Whether the person has seen the introduction. No preset or reset changes it.
    static var hasSeenIntroduction: Self { Self(name: "hasSeenIntroduction", defaultValue: false, scope: .onItsOwn) }
}
```

Then read it with `settings.value(of: .tips)`, change it with `setValue(_:of:)`, and return it to its
default with `resetValue(of:)`:

```swift
static func finishIntroduction(in settings: NopeSettings, showsTips: Bool) {
    settings.setNightMode(false)
    settings.setValue(showsTips ? .all : .never, of: .tips)
    settings.setValue(true, of: .hasSeenIntroduction)
}
```

The scope decides what else holds the setting:

| | `.withSettings` | `.onItsOwn` |
| --- | --- | --- |
| Saved in presets, and applied with them | Yes | No |
| Returned to its default by Factory Defaults | Yes | No |
| In the Lock Screen camera's copy | Yes | No |
| Use it for | How the camera looks or behaves | Something answered once, or a value about the device |

- **Keep `.withSettings` values small.** Apple allows the Lock Screen camera's copy 4 KB for all
  settings together, and a larger copy isn't sent. Without the app's own settings, the longest copy
  measured is 2,421 bytes ([ARCHITECTURE.md](ARCHITECTURE.md), "Shared settings").
- **A preset saved before the setting existed** returns it to its default when applied. To leave it as
  it is instead, call `SettingsPresets.olderPresetsKeep(_:)` with the setting, once, right after
  creating the presets. A preset saved from then on holds the setting also at its default.
- **Your factory value is `defaultValue`.** The package's factory snapshot doesn't hold app settings.
- **Large or many items** (pictures, lists that grow) belong in files of your own, not in a setting.

## Update stored data between versions

**The package's data needs nothing from you.** Each version reads what earlier versions stored: a new
setting starts at its factory value, a removed one is deleted or ignored, and a choice an older
version doesn't know reads as the default. This also holds for presets and LUTs.

**For your own data**, add a `StoredDataUpdate` when a new version stores something in another way.
Each has a number, and runs once on a device, in order:

```swift
static let updates = [
    StoredDataUpdate(to: 1) { store in
        // A switch became a choice: whoever had turned tips off keeps them off.
        if AppSetting.showsTips.storedValue(in: store) == false {
            AppSetting.tips.store(.never, in: store)
        }
        store.removeValue(forKey: AppSetting.showsTips.key)
    }
]

/// Opens the settings: the updates first, then the settings that read their result.
static func openSettings(in store: any SettingsStoring) -> NopeSettings {
    StoredDataUpdate.run(updates, in: store)
    return NopeSettings(store: store, configuration: ConsumerConfiguration.configuration)
}
```

- Run the updates in the app only, before it creates `NopeSettings`. An extension may run first, on
  data the app hasn't updated, and must then use the defaults.
- Keep every update you have shipped, because a person may skip versions, and give each new one a
  higher number.
- An update must do no harm on a new install, where nothing is stored, or when it runs twice, which
  happens if the app is closed in the middle of it.
- **Presets keep the old form.** They hold the settings as they were when saved, and updates don't
  change them. If a setting presets include must change its form, make the new type read the old
  form too, in its `init(from:)`, and keep the name. In the sample, a preset saved with tips off
  shows every tip once this update has shipped, because it holds only the old name.

**If your app used `UserDefaults.standard` first and moves to an App Group**, call
`SharedSettingsStore.prepareAppStore(from:domainName:to:)` before the updates. It copies the
package's settings and your `.withSettings` ones, once. It doesn't copy presets, `.onItsOwn` settings
or keys of your own; copy those in an update.

## Presets

`SettingsPresets` saves the current settings under a name, and renames, deletes and applies presets.
Applying one replaces every setting it holds, asks for location access when it turns Location on, and
can be undone. A preset leaves out what is marked "No" under "In presets" below. Factory Defaults is
always there, isn't stored, and keeps the saved presets.

## LUTs and viewfinder tables

Give each list a folder of its own in your app's container:

```swift
static func openTables() -> (styles: PictureStyles, viewfinderTables: ViewfinderTables) {
    let folder = URL.applicationSupportDirectory
    return (
        PictureStyles(store: PictureStyleFileStore(folder: folder.appending(path: "Picture Styles")), capacity: 25),
        ViewfinderTables(store: PictureStyleFileStore(folder: folder.appending(path: "Viewfinder Tables")), capacity: 25)
    )
}
```

`PictureStyleFileStore` writes an index, `styles.json`, and one `.table` file for each LUT, with
complete file protection. While the device is locked they can't be read: `isLoaded` is then `false`,
and `reloadIfNeeded()` reads them when your app becomes active again. Import, rename, reorder and
delete through `PictureStyles` and `ViewfinderTables`, which check every file and never keep an
imported byte. The settings and presets refer to a LUT by a random identifier, so a deleted LUT is
simply no longer in use.

**LUTs your app comes with.** Make each with `PictureStyle.builtIn(named:id:isEnabled:table:)`, from
a `ColorLookupTable` your app builds in code or reads from a file it bundles, and pass them to
`PictureStyles(store:capacity:builtIn:)`. They are listed with the person's LUTs. The person can
turn one off and move it, but not rename or delete it; it takes none of the capacity and is in no
backup. Give each a fixed identifier, the same in every version of your app: the person's order and
switch are kept under it. `PictureStyleFileStore` stores that place and switch in its index, never
the table. A LUT your app no longer passes is left out.

**A store of your own.** To keep the LUTs somewhere else, pass your own `PictureStyleStoring`.
`load()` makes each style with `PictureStyle(named:id:isEnabled:table:)`, and a style your app
comes with as `PictureStyle.builtIn(…)` with the stored switch. `save(_:)` is given every style;
`isBuiltIn` says which are your app's. When something else writes your store, such as a copy of the
person's LUTs arriving from another of their devices, call `PictureStyles.reload()` and give
`CameraModel.pictureStyles` the new `library`. The package itself never uses the network; what
your store does is your app's.

`PictureStyleBackup` makes the ZIP the person can export, with the tables, names, order and
switches. Settings and presets have no export.

## Photos, videos and temporary files

The package keeps no photo or video. Each one is checked and handed to your save destination
([BUILDING-YOUR-OWN-CAMERA.md](BUILDING-YOUR-OWN-CAMERA.md), "The extension points"); what happens
next is up to that code. `PhotoKitLibrary` adds to Photos and can't read the library, so an app that
needs to show, change or delete saved photos keeps them itself, as the example's `FolderLibrary`
does, or asks for more access.

Files the package needs for a moment go in four folders of the temporary directory: `NopeStaging`,
`NopeShare`, `NopeRecording` and `NopeRecordingWhileLocked`. Each file is deleted when it is done
with. Call `TemporaryFiles.sweep()` once at launch, before the camera starts, to delete what an app
that was closed in the middle left behind.

## Reset and delete

| To | Do this |
| --- | --- |
| Return every setting to your factory values | `presets.apply(.factoryDefaults, camera:location:)` |
| Return one setting of your own to its default | `settings.resetValue(of:)` |
| Delete a preset, LUT or viewfinder table | `delete(_:)` of its list |
| Delete everything | The sample below |

```swift
static func deleteEverything(
    in store: any SettingsStoring, settings: NopeSettings, presets: SettingsPresets, styles: PictureStyles,
    viewfinderTables: ViewfinderTables
) {
    for style in styles.library.styles { styles.delete(style.id) }
    for table in viewfinderTables.tables { viewfinderTables.delete(table.id) }
    for key in store.keys(withPrefix: "Nope") { store.removeValue(forKey: key) }
    settings.reload()
    presets.reload()
}
```

This leaves the photos already saved, and any keys and files of your own. If your app ever moved from
`UserDefaults.standard` to an App Group, delete the same keys from `UserDefaults.standard` too:
otherwise the next launch copies the old settings back. Objects that read a value once, such as
`GuideInvitation`, show the change after the next launch. Deleting the app deletes all of it.

## Every stored value

For reading a backup or a bug report, and for choosing names that don't collide. The keys and their
forms are not an API to write to: a later version may add keys, and changes to a form are made so
that the package still reads the old one. `StoredKeysDocumentTests` fails when these tables and the
code differ.

### Settings

Every setting here is in the Lock Screen camera's copy. Of `NopeSettings.video` it holds only the values
that camera uses and that differ from the app's factory settings.

| Key | Form | What it is | In presets |
| --- | --- | --- | --- |
| `NopeSettings.save` | JSON | Formats, details in each file, signing, file options, RAW pairing, the external drive for photos (its identifier; not in the Lock Screen camera's copy), the LUT in use and its options (`SaveSettings`) | Yes |
| `NopeSettings.photoSizes` | JSON | The photo size chosen for each lens | Yes |
| `NopeSettings.neutralFileNames` | Boolean | Neutral file names | No |
| `NopeSettings.whenSharing` | `asSaved`, `withoutOptionalDetails`, `askEachTime` | What Share shares | No |
| `NopeSettings.correctsDistortion` | Boolean | Distortion correction | Yes |
| `NopeSettings.showsManualControls` | Boolean | Manual controls shown | Yes |
| `NopeSettings.startsInCleanView` | Boolean | Start in clean view | Yes |
| `NopeSettings.lastPhotoOpens` | `photos`, `viewer` | What a tap on the last photo opens | No |
| `NopeSettings.fastShutter` | `handheld`, `freezeMotion`, `freezeFastMotion` | How fast a shutter full auto prefers | Yes |
| `NopeSettings.flashMode` | `off`, `auto`, `on` | Flash | Yes |
| `NopeSettings.torchLevel` | Number, 0.01 to 1 | The light's brightness | Yes |
| `NopeSettings.followsFaces` | Boolean | Focus on faces | Yes |
| `NopeSettings.smoothsPhotoFocus` | Boolean | Smooth autofocus in photos | Yes |
| `NopeSettings.stabilizesLens` | Boolean | Lens stabilization for photos | Yes |
| `NopeSettings.pinch` | `switchLenses`, `off` | What a pinch does | Yes |
| `NopeSettings.captureControlItems` | List of `exposureCompensation`, `iso`, `shutter`, `aperture`, `lens` | The settings the capture button (the Camera Control) shows after a light press | Yes |
| `NopeSettings.offersControlsLock` | Boolean | Whether locking the controls is offered. The lock itself is never stored | Yes |
| `NopeSettings.hiddenDriveModes` | List of `timer`, `burst`, `bracket`, `interval` | Shooting modes left out | No |
| `NopeSettings.hiddenManualControls` | List of `exposureCompensation`, `iso`, `shutter`, `aperture`, `focus`, `whiteBalance`, never all of them | Manual controls left out of the row (`ManualControl`) | No |
| `NopeSettings.timerDelay` | Whole number, 3 or 10 | The self-timer's seconds | Yes |
| `NopeSettings.burstSpeed` | `fast`, `slow` | Burst speed | Yes |
| `NopeSettings.startsOnTimer` | Boolean | The camera opens on the timer | Yes |
| `NopeSettings.interval` | JSON | The interval series used last | Yes |
| `NopeSettings.isNightModeOn` | Boolean | Night mode | Yes |
| `NopeSettings.tintsViewfinderInNightMode` | Boolean | Red viewfinder | Yes |
| `NopeSettings.keepsNightModeAfterAstro` | Boolean | Keep night mode after Astro | Yes |
| `NopeSettings.keepsScreenOn` | Boolean | Keep the screen on | Yes |
| `NopeSettings.dimAfter` | `oneMinute` to `oneHour`, `never` (`DimAfter`) | When the screen dims | Yes |
| `NopeSettings.showsLiveActivity` | Boolean | Live Activity | Yes |
| `NopeSettings.showsSteadyHint` | Boolean | Steady hint | Yes |
| `NopeSettings.showsCloseUpHint` | Boolean | Close-up hint | Yes |
| `NopeSettings.showsProcessedMarker` | Boolean | Processed marker | Yes |
| `NopeSettings.showsNoRAWOnLensButtons` | Boolean | "No RAW" on lens buttons; not read by Photivra Nope Camera from 1.3.0 on | Yes |
| `NopeSettings.showsFocalLengths` | Boolean | Focal lengths in millimeters on lens buttons | Yes |
| `NopeSettings.shutterSound` | Boolean | Shutter sound | No |
| `NopeSettings.meterMatch` | Whole number, thirds of a stop | Calibration of the light meter | No |
| `NopeSettings.appearance` | Text the app chooses | The appearance (`AppearanceIdentifier`) | Yes |
| `NopeSettings.customColors.background` | `#RRGGBB` | The custom background color | Yes |
| `NopeSettings.customColors.foreground` | `#RRGGBB` | The custom text color | Yes |
| `NopeSettings.overlays.showsGrid` | Boolean | Grid | Yes |
| `NopeSettings.overlays.gridStyle` | `thirds`, `fourByFour`, `square` | Grid style | Yes |
| `NopeSettings.overlays.showsLevel` | Boolean | Level | Yes |
| `NopeSettings.overlays.showsFocusPeaking` | Boolean | Focus peaking | Yes |
| `NopeSettings.overlays.peakingColor` | `magenta`, `red`, `green`, `blue`, `white` | Focus peaking's color | Yes |
| `NopeSettings.overlays.peakingStrength` | `low`, `medium`, `high` | Focus peaking's strength | Yes |
| `NopeSettings.overlays.showsHistogram` | Boolean | Histogram | Yes |
| `NopeSettings.overlays.showsWaveform` | Boolean | Waveform | Yes |
| `NopeSettings.overlays.waveformStyle` | `luma`, `rgb` | Waveform style: brightness, or red, green and blue | Yes |
| `NopeSettings.overlays.showsVectorscope` | Boolean | Vectorscope | Yes |
| `NopeSettings.overlays.showsLiveReadout` | Boolean | Live readout | Yes |
| `NopeSettings.overlays.showsZebras` | Boolean | Zebras | Yes |
| `NopeSettings.overlays.zebraLevel` | `clipping`, `percent95`, `percent90`, `percent80`, `percent70` | Zebra level | Yes |
| `NopeSettings.overlays.showsFalseColor` | Boolean | False color | Yes |
| `NopeSettings.overlays.places` | Text (`OverlayPlaces`) | Where the person moved overlays. The Lock Screen camera's copy leaves out the waveform's and the vectorscope's places, to stay under its size limit; there they stand where the app puts them, in the aids column, where no other overlay stands | Yes |
| `NopeSettings.overlayOpacity` | Whole number, 10 to 100 | How solid the backgrounds over the picture are, in percent (`OverlayOpacity`) | No |
| `NopeSettings.cleanViewTools` | Whole number, 0 to 15 | The tools that stay in clean view (`CleanViewTools`): 1 the scopes and 2 the guides in Photo, 4 and 8 the same in Video, added up | No |
| `NopeSettings.assistantAccess` | Boolean | Assistant access | No |
| `NopeSettings.assistantAsk` | `everyAction`, `beforePhoto`, `never` | When an assistant asks first | No |
| `NopeSettings.video` | JSON | Every video choice (`VideoSettings`) | Yes |
| `NopeSettings.cameraMode` | `photo`, `video` | The mode the camera was left in | Yes |
| `NopeSettings.cameraModeOffer` | `photoAndVideo`, `photoOnly`, `videoOnly` | The modes offered | Yes |

Your `.withSettings` settings are stored as JSON under `NopeSettings.app.` and their name. Photivra
Nope Camera has two (`App/NopeUI/Logic/NopeSkinSettings.swift`): `NopeSettings.app.skin`, the name of
the camera screen's skin (`none` or `cameraBody`), and `NopeSettings.app.skinMark`, whether the
skin shows the app's name.

### Beside the settings

Not in presets or the Lock Screen camera's copy. Applying any preset clears the astro marker, and
Factory Defaults applied in the app clears the assistant tip's counter, turns the note about
unrecognized entries on and forgets the names already noted; the rest stay.

| Key | Form | What it is |
| --- | --- | --- |
| `NopePresets.saved` | JSON | The saved presets |
| `NopeAstro.isNightModeFromAstro` | Boolean | The astro helper turned night mode on |
| `NopeRecordRun.end` | JSON | Where the next video's timecode starts with Record Run (`RecordRun`): a frame number and its frame rate |
| `NopeGuide.invitationAnswered` | Boolean | The guide's invitation was answered (`GuideInvitation`) |
| `NopeAssistant.confirmedCount` | Whole number, up to 6 | The assistant tip's counter (`AssistantSession`) |
| `NopeUnrecognizedEntries.notes` | Boolean | Note Unrecognized Entries: a note after saving a file with an entry the app doesn't recognize |
| `NopeUnrecognizedEntries.noted` | List of text | The entry names already noted, so each is noted once. Names only, never values |
| `NopeSharedSettings.migratedFromAppDefaults` | Boolean | `migrate(from:domainName:to:)` has run |
| `NopeSharedSettings.keptEarlierFormats` | Boolean | `keepEarlierFormats(_:of:in:isUpdate:)` has run |
| `NopeSharedSettings.appDataNumber` | Whole number | The app's last `StoredDataUpdate` |

Your `.onItsOwn` settings are stored as JSON under `NopeApp.` and their name.

### From earlier versions

| Key | What it was |
| --- | --- |
| `manualControlsEnabled` | Manual controls shown, before `NopeSettings` existed. Moved to `NopeSettings.showsManualControls` once |
| `NopeSettings.burstLimit` | The burst count of 1.0.0. Deleted at launch |
| `NopeSettings.overlays.pinsLiveReadout` | Keep Readout in Clean View, up to 1.1.0. Deleted at launch |
| `NopeSettings.overlays.spiralPlacement` | The golden spiral's place, from a build before issue #76. Deleted when the overlays next change |
