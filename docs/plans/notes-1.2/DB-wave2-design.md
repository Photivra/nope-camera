# Developer base, wave 2: design for groups BS, XS and XD (#206, parts 2 and 4)

Plan: the 1.2.0 developer base plan, sections 3.2, 3.4, 5.1 to 5.4 and 6.4, decisions 175 to 205.

Read on `int-1.2.0` with group BR merged. Nothing was built, run on a simulator, changed, committed or pushed for this note; `scripts/check-brand.sh` was run and lists 443 lines. Every line number below is of that tree. A statement that was not checked by reading the code or by a script is labeled **Assumption**.

This note makes the design calls the plan marks "design pass" for wave 2, so the three groups can build without further design. Section 7 lists what only the maintainer can choose. Section 8 lists five places where this design differs from the plan's wording, each with its reason, so they can be overruled before building.

## 0. In short

| Group | Builds |
| --- | --- |
| BS | NopeUI reads the brand from the environment value `\.nopeBrand`. 100 catalog entries take the app's name as a value; 2 About sentences and 1 mail-handling paragraph become brand notices in the app's catalogs. About's rows follow the brand's addresses. The manual's source uses `{app:name}` and `{app:short}`. `check-brand.sh` passes on `Sources/` and joins `repo-checks`. 21 strings take the save destination's name. |
| XS | `SettingsStoring`, `UserDefaultsSettingsStore`, `InMemorySettingsStore`, `NopeSettings.init(store:configuration:)`. `NopeConfiguration` (metadata policy, factory settings, factory camera, the items on when customizing). `MetadataPolicy`. The Home Screen name and the controls' kind prefix in `App/Brand/Brand.xcconfig`. |
| XD | `NopeViewfinder` (sixth product). `NopeWatchLink` (seventh product: both ends of the Watch link; the watch target can't link `NopeCapture`). Location and motion in `NopeCapture`. `SaveDestinationName`. The app's own Watch channel (decision 200). The Xcode project and the app's entry files. |

Photivra Nope Camera changes only where it passes its brand and configuration. Every default behaves as 1.1.0.

## 1. BS: the brand in NopeUI (plan 5.2)

### 1.1 How NopeUI gets the brand

- **One environment value**, in a new file `Sources/NopeUI/BrandEnvironment.swift`:

  ```swift
  extension EnvironmentValues {
      /// The brand of the app that hosts these views. The app sets it on the root of every scene
      /// that shows a NopeUI view. Without it, views show ``NopeBrand/notSet``.
      @Entry public var nopeBrand: NopeBrand = .notSet
  }

  extension NopeBrand {
      /// The stand-in for a brand the app did not set: it names no app, has no address and no
      /// notice, so a missing brand shows as "App name not set" and never as another app's name.
      static let notSet = NopeBrand(fullName: "App name not set", shortName: "Not set", logSubsystem: "invalid.brand-not-set")
  }
  ```

- **Why a stand-in and not an optional.** In wave 2 the public screens can't yet require the brand as an initializer argument: `CameraScreen.swift`'s initializer is XT's in wave 3 (plan 6.5). Until then the environment needs some default. An optional would put `brand?.fullName ?? ""` in about 100 places and show an empty name without anyone noticing. A crash on a missing brand would stop every small view test that sets no environment. The stand-in is visible on screen, names no app, hides every address row, and is caught three ways: the unit test `BrandEnvironmentTests.defaultNamesNoApp`; this app's existing UI tests, whose texts would read "App name not set"; and, from wave 3, the compiler, when XT makes `brand:` a required argument of `CameraScreen`, `SettingsScreen` and `ManualReader`, which set the value for their content. `notSet` is internal to NopeUI: `NopeBrand` in NopeCore keeps having no default.
- **No global.** NopeUI keeps no static or shared brand. A string that names the app is a function of the brand: a view reads `@Environment(\.nopeBrand)` and passes `brand` (or `brand.fullName`) down. A `static let` text that names the app becomes `static func name(_ brand: NopeBrand)`; this includes the texts Settings search indexes and the texts VoiceOver announcements use, whose callers are views and get the brand from the environment.
- **`CameraCommands`** is not a view, so it takes the brand directly: `public init(model: CameraModel, brand: NopeBrand)`. The app passes `.app`.
- **Wave 2 wiring in the app:** `.environment(\.nopeBrand, .app)` on the root view of the app's window, of the Lock Screen camera's scene and of each Debug gallery that hosts a NopeUI view (XD applies these lines, section 6).

### 1.2 Small helpers (`Sources/NopeUI/BrandText.swift`, new, unit-tested)

| Helper | Result for Photivra Nope Camera | Rule |
| --- | --- | --- |
| `BrandText.spokenShortName(_ brand:)` | "nope" | The short name without trailing punctuation and spaces; if nothing is left, the full name. Replaces the two literal `"nope"` labels (`FirstRunView.swift:36`, `ComparisonScreen.swift:637`). VoiceOver reads "nope." and "nope" the same way; the accessibility audit flags only the form with the period. A name with no trailing punctuation is passed through unchanged. |
| `BrandText.shortNameEndingSentence(_ brand:)` | "nope." | The short name, with a period added unless it already ends with one. For the one sentence where today's short name ends the sentence (`PresetsScreen.swift:552`). |
| `BrandText.shownAddress(_ url:)` | "github.com/Photivra/nope-camera/issues", "nope.photivra.com/help" | The address without its scheme and without a trailing slash: host and path. Replaces `AboutScreen.issuesValue` and the address typed in `ManualText.swift:170`. |

### 1.3 Where the short name is used

`brand.shortName` replaces "nope." in exactly these places: the first-run heading (`FirstRunView.swift:32`), the compare view's side label (`ComparisonScreen.swift:888`), the three sentences that send the person to the system Settings app, where iOS lists the app by its Home Screen name (`CameraScreen.swift:364`, `PrivacySettingsView.swift:94`, `PresetsScreen.swift:552`), and the quoted Siri phrase (`AccessibilitySettingsView.swift:65`). So a brand's short name must equal its Home Screen name (`NOPE_DISPLAY_NAME`, section 3.6); BS adds that sentence to `NopeBrand.shortName`'s doc comment and to `App/Brand/README.md` (XS's file, one line handed over).

### 1.4 The string pattern

- The name is an interpolated value: `Text("\(brand.fullName) contains no networking code and makes no network connections.", tableName: "Honesty", bundle: .module, comment: …)`. The catalog key is the same sentence with `%@` where the name was. `String(localized:)` and `LocalizedStringResource` form the same key.
- **The new key of every entry is its old key with the name replaced by `%@`, and nothing else changed.** No sentence's wording changes. With this app's brand every screen reads byte for byte as before; `%@` filled with "Photivra Nope Camera" is the old sentence.
- **Translator comment.** The sentence `Keep "Photivra Nope Camera" unchanged: it is the app's full name.` (and its variants) is replaced by one fixed sentence: `%@ is the app's full name; keep it as given.` With more than one value: `The second %@ is the app's full name; keep it as given.` For the short name: `%@ is the app's short name, as on the Home Screen; keep it as given.` The rest of each comment stays.
- **Entries with device variants** (8 of the entries below): every English value of the entry gets the same replacement as its key.
- **Draft strings 565 onward** (plan section 13) are these new keys, numbered at integration in the order of the list in 1.6. Three more are new texts: `Update the app.` (1.5), `Save destination: Photos` and `Save destination: the Photos app` (section 4).

### 1.5 About, the addresses and Send Feedback

`AboutScreen`'s static addresses (`sourceAddress`, `sourceURL`, `privacyPolicyAddress`, `privacyPolicyURL`, `issuesAddress`, `issuesURL`, `issuesValue`, `pronunciation`) are removed; the screen reads the brand.

| Part of About | Shown when | Text |
| --- | --- | --- |
| Header: the full name | Always | `brand.fullName` |
| Header: pronunciation line | `brand.notices.pronunciation != nil` | The notice, as given, hidden from assistive technologies as today |
| Version, Built from Commit, Help, copyright | Always | Built from Commit is a link when `buildInfo.commitURL(source: brand.addresses.source)` is not `nil`; with a commit and no source address it is plain text with the short hash, and the full hash stays under it |
| License: the GPL row | Always (the package is GPL-3.0-only) | Unchanged |
| License: the summary sentence | `brand.notices.licenceSummary != nil` | The notice |
| Third-Party Notices: DNG notice, Notices and Trademarks row | Always | Unchanged |
| Third-Party Notices: footer | `brand.notices.trademark != nil`; no footer otherwise | The notice |
| Privacy Policy section, with its footer | `brand.addresses.privacyPolicy != nil` | The row's VoiceOver value is the address's `absoluteString` |
| Source Code section, with its footer | `brand.addresses.source != nil` | The address's `absoluteString`; the footer is `Opens in your browser. %@ itself makes no network connections.` |
| Feedback section | Either row below is shown | Header unchanged |
| Send Feedback, the address shown when Mail did not open, the first footer paragraph | `brand.feedbackAddress != nil` | `Opens Mail with a message to %@. It starts with … %@ sends nothing itself.` (the address, then the full name) |
| Second footer paragraph (how mail to the address is handled) | `brand.notices.feedbackHandling != nil` | The notice (new field, below) |
| Report a Problem on GitHub, with its footer | `brand.addresses.issues != nil` | VoiceOver value `BrandText.shownAddress(issues)` |
| App Store: Rate or Review | The App Store ID is set (below) | Unchanged |

Settings search hides the entry of each hidden row, the way it already hides Rate or Review without an App Store ID. `SettingsText.reportProblem` keeps its wording; `NopeBrand.Addresses.issues`'s doc comment says the row reads "Report a Problem on GitHub", so in 1.2.0 it is meant for a GitHub issues address (other wording is a derivative's own catalog, decision 182).

**Changes to `NopeBrand`** (BR's file; BS owns it in wave 2; all additive, with defaults, so no caller breaks):

```swift
// NopeBrand
/// The app's numeric App Store ID, from which About builds Rate or Review, or `nil` to hide it.
public var appStoreID: String?                      // init parameter `appStoreID: String? = nil`

// NopeBrand.Notices
/// What happens to mail sent to ``NopeBrand/feedbackAddress``: who receives and stores it, and for
/// how long. Shown under Send Feedback. A `nil` sentence is not shown.
public var feedbackHandling: String?                // init parameter `feedbackHandling: String? = nil`
```

- **The three notices are the app's own sentences**, so they leave NopeUI's catalogs and go to the app's, and `App/Brand/Brand.swift` reads them with `String(localized:)` (the app stays ready for other languages):
  - `Photivra Nope Camera is free software: you can redistribute it and modify it under the terms of this license.` (`AboutScreen.swift:195`) → `App/Shared/Localizable.xcstrings`, same key and comment → `notices.licenceSummary`.
  - `Photivra, Nope Camera, the app icon and the wordmark are trademarks and aren't covered by the GPL.` (`:214`) → `App/Shared/Localizable.xcstrings` → `notices.trademark`.
  - `If you write, your message and your email address are forwarded to us by Cloudflare Email Routing …` (`:310`) → `App/Shared/Honesty.xcstrings`, same key and comment → `notices.feedbackHandling`. It names no app, so `check-brand.sh` does not list it, but it states how this project handles mail and would be false under another app's address.
  - `Photivra (foh-TIV-ruh, /foʊˈtɪvɹə/)` (`:407`) is shown as written and is not translated: a literal in `Brand.swift` → `notices.pronunciation`.
- **The App Store ID.** `AboutScreen.appStoreID` (`AboutScreen.swift:65`) is this app's ID inside the library and is the default of `\.appStoreID`, so another app's About would link to this app's App Store page. It moves to `NopeBrand.app` in `App/Brand/Brand.swift`. `\.appStoreID` stays for the UI tests' simulation, as an override: its type becomes a small enum `AppStoreIDOverride { case brand, id(String), none }` with default `.brand`; About uses `brand.appStoreID` unless overridden. `scripts/check-app-store-id.sh` and `scripts/build-site.py:667` read `App/Brand/Brand.swift`; `scripts/build-site.py:756` reads the pronunciation line there too.

**`BuildInfo` (NopeCore).** `repositoryAddress`, `commitAddress` and `commitURL` are removed. New:

```swift
/// The commit's address under the app's source address, `<source>/commit/<hash>`, or `nil`
/// without a commit or without a source address. Built only from an accepted hash.
public func commitURL(source: URL?) -> URL?
```

**`FeedbackMessage` (NopeCore).** `static let address` is removed. The draft takes its recipient:

```swift
public let address: String
public init(address: String, subject: String, appLine: String, systemLine: String)
```

`link` uses `address`. `AboutScreen.feedbackMessage(brand:info:system:)` returns `nil` when `brand.feedbackAddress` is `nil`. `scripts/check-security.sh`'s rule (a mail link is built only in `FeedbackMessage.swift`) is unchanged. The doc comment's example uses "Example Camera".

**Help's fallback line** (`ManualText.swift:170`): `static func updateOrReadOnline(_ brand:)` returns `Update the app, or read the same topics at %@.` with `BrandText.shownAddress(brand.addresses.helpSite)`, or, without a help site, the new string `Update the app.`.

**Other hand-overs from BR.**

- `SimulatedCaptureBackend.swift:25`: `Data("simulated photo".utf8)`. It is test data and reaches no file a person keeps.
- Comments that name the app are reworded to "the app" or "an earlier version": `TemporaryFiles.swift:19`, `:67`, `:156`; `SystemCaptureHardware.swift:1265`, `:1560`; `PhotoThumbnail.swift:61`; `FeedbackMessage.swift:20`, `:21`; `BuildInfo.swift:127`; in NopeUI `CameraCommands.swift:5`, `CameraScreen.swift:170`, `:271`, `ComparisonScreen.swift:634`, `FirstRunView.swift:34`, `GuideView.swift:849`, `PhotoViewer.swift:251`, `:663`, `:671`. Three more are in XS's files and XS rewords them: `MetadataSettings.swift:41`, `SharedSettings.swift:28`, `AssistantAccess.swift:76`.
- `NoticeForms.swift:645` and `:659` (the Debug notice gallery's literal sentences) take `brand.fullName`.
- Eight catalog entries name the app only in their translator comment and keep their key: `Quick Start`, `This App Only`, `This app: %@`, `Present, no readable value`, `Split: %@ this app, %@ phone processing`, `The time keeps running while the series is paused, so the series ends on time.` (Localizable); `Claim generator: %@ %@`, `What Assistants Get` (Honesty). Their comments say "the app" in place of the name.

### 1.6 The catalog entries that name the app: 102, in 31 files

Counted on this tree: **102 entries name the app in their key** (the plan counted 101 on an earlier tree): 97 with the full name (9 in `Localizable.xcstrings`, 88 in `Honesty.xcstrings`), 3 with the short name, 1 with the help site's address, 1 trademark sentence. Of the 102, **100 get a new key in NopeUI** and 2 move to the app's catalog (1.5). Honesty review: all 88 Honesty entries are listed for the review with the statement that only the name became a value.

`L` is `Localizable.xcstrings`, `H` is `Honesty.xcstrings`. Each line gives the Swift line and the new key (long keys are cut with "…"; the rule of 1.4 gives the rest). Values, in order, are the full name unless noted.

**`AboutScreen.swift`** (6)

- :195 (L) moves to the app's catalog as `notices.licenceSummary` (1.5); no new key in NopeUI
- :214 (L) moves to the app's catalog as `notices.trademark` (1.5); no new key in NopeUI
- :243 (L) `Opens in your browser. %@ itself makes no network connections.`
- :305 (H; device variants; values: the feedback address, the full name) `Opens Mail with a message to %@. It starts with the app's version and your iOS version; you can edit or delete them. %@ sends nothing itself.`
- :373 (L) `%@ feedback`
- :375 (L; values: the full name, the version, the build) `%@ %@ (%@)`

**`AccessibilitySettingsView.swift`** (1)

- :65 (H; values: the short name, the full name) `“Take a photo with %@” works after you turn on Assistant Access in Settings › Privacy. %@ then asks before each action; Only Before a Photo or N…`

**`AssistantAccessSettingsView.swift`** (9)

- :345 (H) `Lets Siri, Shortcuts and other assistants on this device use %@'s actions, such as taking a photo or switching lenses. While this is off, the app r…`
- :365 (H) `%@ names each action and asks before it runs.`
- :366 (H) `Changes run without asking. %@ asks before an action that takes photos.`
- :378 (H) `After an action, the assistant gets one sentence about what happened, such as “Photo saved.” It never gets a photo, a location or a photo’s details…`
- :384 (H) `This covers %@’s own actions. The shutter, the volume buttons, Camera Control, the Apple Watch app and the Control Center controls are not affected…`
- :390 (H) `No requests since %@ opened.`
- :393 (H) `Kept in memory only. Cleared when %@ closes.`
- :397 (H) `You’ve confirmed 5 assistant requests. You can change how %@ asks.`
- :405 (H; device variants; values: the full name, the count) `Assistant Access is off. %@ refused %lld requests since it opened.`

**`AstroControls.swift`** (1)

- :21 (H) `%@ takes single frames one after another and saves each one as its own photo, in the formats you chose. It never stacks or merges them: stack them …`

**`BracketControls.swift`** (2)

- :836 (H) `Focus is a position on this lens’s own scale from 0 to 1, not a distance. Kept by %@ until it closes; not written to the files.`
- :841 (H) `Kept by %@ until it closes, to group the frames here. Not written to the files; in Photos each frame is a separate photo.`

**`CameraCommands.swift`** (1)

- :64 (L) `%@ Help`

**`CameraScreen.swift`** (2)

- :364 (L; value: the short name) `To take photos, turn on camera access for %@ in the Settings app.`
- :383 (L) `This device has no camera that %@ can use.`

**`CaptureFeedback.swift`** (3)

- :62 (H; also NoticeForms.swift:645) `%@ couldn't confirm that the photo holds only the details you chose.`
- :64 (H) `%@ isn't allowed to add photos. You can allow it in the Settings app.`
- :839 (L) `Photos shows your whole library. The viewer shows the photos taken since %@ opened, with what's in each one and Share….`

**`ComparisonScreen.swift`** (3)

- :743 (H; values: the delay, the full name) `A second photo, started %@ after the photo from %@, with the processing iOS applies when an app asks for the highest quality. It may combine several frames, and it may differ from what other camera apps save.`
- :861 (H; also PhotoDetailsTags.swift:259) `%@'s Content Credentials signature.`
- :869 (H) `%@ never writes this.`

**`FirstRunView.swift`** (1)

- :50 (H) `%@ never connects to the internet and collects nothing about you.`

**`FocusBracketControls.swift`** (1)

- :650 (H; device variants) `Even steps on this lens’s own focus scale, from 0 (its closest focus) to 1 (far). iPhone doesn’t report focus as a distance, so %@ shows none.`

**`FormatChip.swift`** (1)

- :497 (H) `Each photo is one frame from the sensor. RAW is off, so %@ saves only the HEIF or JPEG copies it develops from that frame, with no frames merged.`

**`GuideView.swift`** (3)

- :941 (H) `%@ saves each photo with as little processing as the camera allows, so it can look flatter or noisier at first.`
- :959 (H) `%@ never connects to the internet, and you choose which details each photo keeps.`
- :990 (L) `%@ uses this device's one camera.`

**`HonestyScreen.swift`** (26)

- :85 (H; values: the full name, the lens label) `%@ never changes lenses for you, not even for a close-up. Each lens is a separate camera with its own sensor, so the photo comes from the lens you cho…`
- :91 (H) `%@ never changes lenses for you, not even for a close-up. Each lens is a separate camera with its own sensor, so the photo comes from the lens you …`
- :103 (H) `%@ contains no networking code and makes no network connections.`
- :108 (H) `%@ contains no analytics, crash-reporting or advertising code, and collects no data.`
- :114 (H) `%@ asks to add photos, never to read them. With that permission, iOS doesn't let the app see or change what is in your library. The small pictures …`
- :120 (H) `Turn on App Privacy Report (Settings › Privacy & Security). It lists every domain an app contacts during the last 7 days, starting from when you tu…`
- :126 (H) `The HEIF and JPEG look in Settings changes only the copies %@ develops from the RAW. The RAW itself is never changed by it.`
- :135 (H) `%@ adds no AI image processing. It has no machine-learning models, no AI enhancement and no generated pixels. A RAW photo is one frame from the sen…`
- :149 (H) `Location is off unless you turn it on under Details in Each Photo in %@'s settings. Then the app uses your location only while the camera is open, …`
- :155 (H) `Photos aren't signed unless you turn on Sign Each Photo in %@'s settings. A cryptographically signed photo lets anyone check that it hasn't changed…`
- :161 (H) `Share in %@ sends the file as saved, or a copy without optional details, as you choose in When Sharing. The app you send it to may rename it or add…`
- :168 (H; device variants) `With Compare on, %@ takes a second photo with the phone's processing, only to show it next to yours. That photo is never saved, signed or shared, a…`
- :174 (H) `%@ keeps your settings. It adds nothing about your photos to system search or the clipboard, and removes its temporary files after each save and sh…`
- :181 (H) `The Lock Screen camera uses a copy of your settings. %@ sends it each change, and Settings tells you when it knows one has not arrived.`
- :188 (H) `%@ on Apple Watch sends only your commands, such as the shutter and the delay, to the app on your iPhone, and gets back only short status, such as …`
- :194 (H) `Siri, Shortcuts and other assistants can use %@ only if you turn on Assistant Access, and the app asks before each action unless you choose otherwi…`
- :241 (H) `Photos keeps its own record of when each photo was added and which app added it. That record isn't in the file, and %@ can't change it.`
- :263 (H) `A signature covers the file exactly as %@ saved it. An edit, or sharing in a way that converts the file, removes or breaks it. To keep it, share th…`
- :269 (H) `With Location on, iOS works out where you are from GPS, nearby Wi-Fi networks and cell towers, and it may exchange data with Apple to do that. %@ r…`
- :275 (H) `When you ask Siri to use %@, Siri may send your request to Apple.`
- :281 (H) `iOS may also show %@'s Live Activity on a paired Apple Watch, in CarPlay or on a Mac. It shows the same counts.`
- :299 (H; device variants) `On a lens that can't save RAW, the phone processes the photo before %@ receives it, and the app can't turn that processing off. The camera marks th…`
- :311 (H) `Where iOS offers it, the camera keeps its most recent frames in memory, so a photo can be the frame from the moment you pressed. That frame was cap…`
- :317 (H) `iOS may detect faces in the viewfinder to decide where to focus. Focus on Faces in %@'s settings decides only whether the app's autofocus and auto …`
- :361 (H) `A copy you shared, or saved somewhere else, is held by the person, app or service that has it. %@ can't reach, change or delete it.`
- :375 (H) `An update to %@ can read everything the app can read, and could add a network connection this version does not have. The app can't protect against …`

**`IntervalControls.swift`** (1)

- :80 (H) `Each photo is separate. Nothing is combined. Keep %@ open while the series runs.`

**`LensPinchViews.swift`** (1)

- :218 (H) `Spread two fingers on the picture for the next longer lens, or pinch for the next wider one. %@ never enlarges or crops the picture.`

**`ManualText.swift`** (1)

- :170 (L; value: `BrandText.shownAddress(helpSite)`) `Update the app, or read the same topics at %@.`

**`PhotoDetailsGroups.swift`** (7)

- :45 (H) `Exposure Settings is off, so the files don't hold the exposure. These are the values the camera reported for this photo. %@ keeps them only until i…`
- :380 (H) `Not measured: %@ can't read how this camera lays out its RAW samples.`
- :382 (H) `Not measured: the camera's RAW file doesn't give black and white levels that %@ can apply.`
- :437 (H) `The preview is a small processed picture that %@ makes from the same RAW data, so Finder and Files can show a thumbnail. The RAW data is not change…`
- :558 (H) `%@ didn't change this file's picture.`
- :573 (H) `One overall tone curve. %@ turns off noise reduction, sharpening and local tone mapping.`
- :575 (H) `No contrast curve. %@ turns off noise reduction, sharpening and local tone mapping.`

**`PhotoDetailsSheet.swift`** (4)

- :251 (H) `Only for photos taken since %@ opened: the app can't read your photo library, and these details aren't stored.`
- :317 (H) `The RAW sensor data as the camera delivered it. %@ didn't develop it.`
- :319 (H) `Developed by %@ from the RAW, Standard look`
- :321 (H) `Developed by %@ from the RAW, Flat look`

**`PhotoDetailsSignature.swift`** (3)

- :90 (H) `The signature lets anyone check that a file hasn't changed since %@ saved it. It doesn't show who took the photo or on which device.`
- :94 (H) `Signing was on, but %@ couldn't create the signature for this photo. The files were saved without one. The camera shows Not Signed after a photo th…`
- :98 (H) `Signing was on, but the signed file didn't pass %@'s check, so the file that passed was saved without a signature. The camera shows Not Signed afte…`

**`PhotoDetailsSummary.swift`** (2)

- :278 (H; values: the format names, the full name) `RAW: one frame of sensor data, and a %@ copy developed by %@`
- :280 (H; values: the format names, the full name) `RAW: one frame of sensor data, and %@ copies developed by %@`

**`PhotoDetailsTags.swift`** (2)

- :44 (H) `Every tag, block and property %@ read back from each file before saving it, with its value.`
- :91 (H; device variants; values: the count, the full name) `%lld tags, blocks and properties in this file, as %@ read them back before saving it. Names are the standards' own.`

**`PhotoViewer.swift`** (4)

- :641 (H) `%@ holds only its newest photos, and lets them go when you leave the app. To see this one in full or share it, open the Photos app. When Sharing do…`
- :650 (H) `%@ holds only its newest photos, and lets them go when you leave the app. To see this one in full, open the Photos app.`
- :666 (H) `%@ couldn't make a preview of this photo. The photo is saved in Photos.`
- :674 (H) `On the Lock Screen, %@ doesn't make previews. The photo is saved in Photos.`

**`PresetsScreen.swift`** (2)

- :83 (H) `%@ doesn't sync or send presets. Your device backups include them, like other app settings.`
- :552 (H; value: `BrandText.shortNameEndingSentence`) `Location stays off, because location access isn't allowed for %@ You can allow it in Settings.`

**`PrivacySettingsView.swift`** (2)

- :94 (H; value: the short name) `Location access is off for %@, so photos can't include a location. To add one, allow location access in Settings.`
- :299 (H) `Off: some RAW editors can't choose their color profile for this camera and use the file's own color data instead. The DNG standard requires this it…`

**`ProcessingNote.swift`** (4)

- :63 (H; device variants) `The phone's camera processes this file before %@ receives it. The app can't turn that processing off.`
- :73 (H) `Nothing more to this lens's file. HEIF and JPEG copies that %@ develops from a RAW get the Standard look: one overall tone curve. For them, the app…`
- :78 (H) `Nothing more to this lens's file. HEIF and JPEG copies that %@ develops from a RAW get the Flat look: no contrast curve. For them, the app turns of…`
- :93 (H) `Distortion correction: this lens lets apps turn it off, and %@ does.`

**`SessionStatusView.swift`** (1)

- :104 (L) `The camera works only when %@ fills the screen.`

**`SettingsScreen.swift`** (2)

- :405 (H) `Adds a cryptographic signature to each photo. It lets anyone check that the photo hasn't changed since it was signed. The signature names %@ and it…`
- :534 (H) `Shows a series' progress on the Lock Screen and in the Dynamic Island when you leave %@. Counts only; the app sends nothing.`

**`ShareCopyViews.swift`** (2)

- :400 (H) `Not shared: %@ couldn't confirm that the copy holds only the details listed.`
- :406 (H; also ShareWithoutDetailsSummary.swift:158) `%@ no longer holds this photo's file. Share it from Photos; When Sharing does not apply there.`

**`ShutterSoundSettingRow.swift`** (3)

- :11 (H) `Off: %@ asks iOS to take photos silently. iOS still plays the sound where it is required.`
- :54 (H) `The shutter sound belongs to iOS. While Shutter Sound is on, iOS plays it for each photo unless Silent Mode is on. While it is off, %@ asks for sil…`
- :62 (H; device variants) `The shutter sound belongs to iOS. On this iPhone, iOS always plays it for each photo, so %@ has no Shutter Sound setting here.`

**`WhenSharingSettingRow.swift`** (1)

- :29 (H) `As Saved shares the file as it is, with every detail in it and its signature. Without Optional Details shares a copy with those details removed. Th…`

### 1.7 The manual's source

Read: `manual/FORMAT.md`, `scripts/manual_tool.py` (`TOKEN_RE` at :101, `parse_tokens` at :646, `resolve_ui` at :734, `serialize` at :1441), `scripts/site_manual.py:31`, `Sources/NopeCore/Manual.swift:446`, `Sources/NopeUI/ManualHomeView.swift:121`. Today 30 topics name the app 48 times in their own words, 45 `{ui:…}` tokens quote a NopeUI catalog sentence that names it, and 3 quote the app's own `Open nope.`.

- **Placeholders in the source** (`manual/en-US/*.md`, body and header lines such as `summary:` and `index:`):
  - `{app:name}` is the full name; `{app:short}` is the short name. The 48 uses of "Photivra Nope Camera" in the manual's own words become `{app:name}`; the plain-word uses of "nope." (`open-the-camera.md:4`, `:7`; `take-a-photo.md:7`; the quoted Siri phrase at `siri-and-shortcuts.md:31`) become `{app:short}`.
  - A quoted catalog sentence names its key as the catalog has it, with `%@`, and says what each value is, in order, after a `|`: `{ui:%@ contains no networking code and makes no network connections.|name}`. Roles: `name` (the full name), `short` (the short name), `shortEnd` (the short name ending a sentence), `photos` and `photosApp` (the save destination's two forms, section 4). Example with two values: `{ui:“Take a photo with %@” works after … %@ then asks …|short,name}`. A key with a placeholder and no role list, a role count that differs from the placeholder count, or any other placeholder (`%lld`) stays an error, as today.
  - `{ui:Open nope.}` and other keys of the app's own catalogs (`App/Shared/`) keep their keys: those catalogs belong to the app and may name it.
- **Where the names come from.** `manual_tool.py` reads `fullName:` and `shortName:` from `App/Brand/Brand.swift` (one function, `read_brand(root)`, with a test for a missing or changed declaration), so the brand has one source. `photos` and `photosApp` are the English values of the two new catalog entries of section 4. `scripts/site_manual.py`'s `APP_NAME` and `TITLE_SUFFIX` use the same function.
- **Where they are substituted: when the manual is built**, in `parse_tokens`. The parse that `load_manual` returns, the app's `manual.json`, each topic's hash and the site's pages therefore hold the names as today. **The built `manual.json` must come out byte for byte unchanged**; `scripts/check-manual.sh` on the unchanged committed file is the proof, and `manual/released-ids.txt` does not change.
- **`check-brand.sh` and the built file.** The built manual is this app's content and names it on 31 lines. It is in `Sources/NopeUI/Resources/Manual/` only until group XH moves it to the app in wave 3 (plan 6.5), where Help becomes the app's data. BS adds that one folder to `check-brand.sh`'s skipped paths with a comment that names XH, and XH removes the skip with the move; `scripts/test-check-brand.sh` gets a case for the skip. No name is substituted while the app runs: that code would be replaced one wave later.
- `manual/FORMAT.md` documents the two tokens and the role list. `check_former_names` and the rule at `manual_tool.py:930` ("nope." in the manual's own words is an error) stay; `{app:short}` is the allowed way to write the short name.

### 1.8 Scripts and tests for BS

- `scripts/check-brand.sh` passes on `Sources/`; it and `scripts/test-check-brand.sh` join `.github/workflows/repo-checks.yml` (and `scripts/run-all-tests.sh`'s repository checks).
- `scripts/localization_check.py`: `NAME_ALLOWED_KEYS["Sources/NopeUI/Resources/"]` becomes empty (NopeUI's catalogs name no app); the name rule for `App/Shared/` is unchanged; `scripts/test-check-localization.sh` follows.
- `scripts/build-site.py:763` compares the site's sentences with the Honesty keys word for word: it fills `%@` in a key with the full name before comparing, for keys whose comment holds "is the app's full name".
- Unit tests (NopeUITests): `BrandEnvironmentTests` (the default names no app; the three helpers); About's row rules for a brand with every address, with none, and with each one alone (the rules as a pure function, `AboutRows(brand:buildInfo:appStoreID:)`, so no UI test is needed); a second brand ("Example Camera") through every text function, asserting no "Photivra", "Nope Camera" or "nope." in any result; the existing catalog tests (`HonestyLimitsCatalogTests`, `FeedbackCatalogTests`, `PhotoDetailsSummaryCatalogTests`, `LockScreenCopyTextTests`, `ManualFactsTests`, `ManualCoverageTests`, `NopeUITests`, `FeedbackDraftTests`) with `TestBrand`, each still comparing with the full 1.1.0 sentence written out. NopeCoreTests: `BuildInfoTests`, `FeedbackMessageTests`.
- UI tests: none new. Every existing text assertion is the test that this app reads the same; the pseudo-language and right-to-left runs cover the rewritten strings. Lane 1.

## 2. XS: the settings store (plan 5.3)

Read: `NopeSettings.swift` (82 uses of the store: 37 reads in `init` at :259 to :329, the setters' writes, the migration at :1029 to :1049), `NopeSettingsSnapshot.swift` (`dictionaryRepresentation()` at :53, :66, :100), `SharedSettings.swift` (`SharedSettingsSync` observes `UserDefaults.didChangeNotification` at :283), `SettingsPresets.swift:251`, `:509`, `:541`, `:551`, `GuideInvitation.swift:45`, `AssistantAccess.swift:309`, `:347`, `:447`, `OverlayOptions.swift:68`, `:87`, `App/Shared/SharedSettings.swift`. `NopeSettings(defaults:)` is called 341 times in `Tests/` and `App/`.

### 2.1 The protocol

New file `Sources/NopeCore/SettingsStore.swift`:

```swift
/// Where the person's settings are kept: property-list values by key, on this device.
///
/// Privacy rule: a store keeps its values on the device. A store that syncs or sends them breaks
/// the `settingsStayOnDevice` promise, and this app's checks forbid one in `App/`.
///
/// Isolation: a store is a reference that any isolation may call; its methods are synchronous and
/// thread-safe. `NopeSettings` calls it from the main actor.
public protocol SettingsStoring: AnyObject, Sendable {
    /// The stored value, or `nil` when the key holds none.
    func object(forKey key: String) -> Any?
    /// Stores a property-list value (Boolean, number, string, data, or an array or dictionary of
    /// them); `nil` removes the key. Tells every observer once the value is stored.
    func set(_ value: Any?, forKey key: String)
    /// Removes the key's value; tells every observer.
    func removeValue(forKey key: String)
    /// Every key that holds a value and starts with a prefix.
    func keys(withPrefix prefix: String) -> [String]
    /// Calls `handler` after each change made through this store in this process, on the thread
    /// that made the change and before the changing call returns. Ends when the returned value is
    /// released.
    func observeChanges(_ handler: @escaping @Sendable () -> Void) -> SettingsStoreObservation

    // Typed reads. Requirements with default implementations (below), so a store may answer them itself.
    func bool(forKey key: String) -> Bool
    func integer(forKey key: String) -> Int
    func double(forKey key: String) -> Double
    func string(forKey key: String) -> String?
    func stringArray(forKey key: String) -> [String]?
    func data(forKey key: String) -> Data?
}

/// Keeps an observation alive; releasing it ends it.
public final class SettingsStoreObservation: Sendable {
    public init(cancel: @escaping @Sendable () -> Void)   // `deinit` calls `cancel`
}
```

- **Default typed reads** (a protocol extension, over `object(forKey:)`, following the conversions `UserDefaults` documents): `bool` is the value of a Boolean or number, or of a string as `NSString.boolValue` reads it ("YES", "true", "1"), else `false`; `integer` and `double` are a number's value or a string's `integerValue` / `doubleValue`, else 0; `string` is a string, or a number's `stringValue`; `stringArray` is an array whose elements are all strings; `data` is a `Data` value. This matters: UI tests pass settings as launch arguments (`-NopeSettings.showsManualControls YES`), which arrive as strings.
- **A callback, not an `AsyncStream`.** The plan says "a change stream". `SharedSettingsSync` relies on the change being signalled on the changing thread, before the setter returns (`SharedSettings.swift:281`, its comment), so the Darwin signal is posted at once. A stream would deliver later, on another task, and change when the controls hear of a change. The callback keeps today's timing exactly.
- **`Any` and `Sendable`.** The values are property-list values read and written synchronously on the caller's isolation; nothing crosses an isolation boundary, so `Any` is enough and the protocol's `Sendable` is about the store's reference only.

### 2.2 The two stores

```swift
/// The store in a `UserDefaults`: `.standard`, an App Group suite, or a test's own.
public final class UserDefaultsSettingsStore: SettingsStoring {
    public let defaults: UserDefaults
    public init(_ defaults: UserDefaults)
}

/// A store in memory, for tests and for building a factory snapshot (section 3.4). Nothing is written to disk.
public final class InMemorySettingsStore: SettingsStoring {
    public init(values: [String: Any] = [:])
}
```

- `UserDefaultsSettingsStore` forwards every method to the same `UserDefaults` method the code calls today (`object(forKey:)`, `bool(forKey:)` and the other typed reads, `set(_:forKey:)`, `removeObject(forKey:)`), so every key, every stored type and every conversion is what 1.1.0 has. `keys(withPrefix:)` filters `dictionaryRepresentation().keys`, so a snapshot still includes values given as launch arguments, as `makeSnapshot()` documents. `observeChanges` adds a `NotificationCenter` observer of `UserDefaults.didChangeNotification` for its `defaults` with `queue: nil`, the same observation `SharedSettingsSync` makes today, and removes it when the observation is released.
- `InMemorySettingsStore` keeps a dictionary behind a lock (`@unchecked Sendable`, as the tests' `MemoryDefaults.Storage`), uses the default typed reads, and calls its observers synchronously after each `set` and `removeValue`.
- **Assumption:** `UserDefaults` is `Sendable` in this SDK, so `UserDefaultsSettingsStore` needs no `@unchecked`. If the compiler disagrees, the class is marked `@unchecked Sendable` with a comment that `UserDefaults` is documented as thread-safe.

### 2.3 `NopeSettings` and the types that share its store

- `public init(store: any SettingsStoring, configuration: NopeConfiguration)` is the designated initializer (section 3 gives `NopeConfiguration`). It keeps `let store: any SettingsStoring` (internal) and `let configuration: NopeConfiguration` (internal).
- **The existing path stays and behaves as today:** `public convenience init(defaults: UserDefaults)` calls `self.init(store: UserDefaultsSettingsStore(defaults), configuration: .standard)`. The 341 call sites and the tests' `MemoryDefaults` (a `UserDefaults` subclass) need no change. There is no initializer without an argument today, and none is added.
- Every `defaults.x(forKey:)` in `NopeSettings.swift`, `NopeSettingsSnapshot.swift`, `OverlayOptions.swift`, `SettingsPresets.swift`, `GuideInvitation.swift` and `AssistantAccess.swift` becomes the same call on the store, with the same `Key` constant. `removeObject(forKey:)` becomes `removeValue(forKey:)`. No key is renamed, no stored type changes, no default changes. `reload()` (`:669`) makes its comparison copy with `NopeSettings(store: store, configuration: configuration)`.
- `makeSnapshot()`, `makePresetSnapshot()` and `apply(_:)` read the copied keys with `store.keys(withPrefix: SharedSettingsStore.keyPrefix)` plus the one key outside the prefix that `isSettingsKey` accepts (`Key.legacyManualControls`, when `store.object(forKey:)` holds it), and each value with `object(forKey:)`.
- `GuideInvitation` and `AssistantSession` gain `public init(store: any SettingsStoring)`; their `init(defaults:)` stay as conveniences that wrap the store, and their `init(settings:)` pass `settings.store`. `OverlayOptions.init(defaults:)` and `store(in:)` are internal and take the store.
- **`SharedSettingsSync`** replaces its `NotificationCenter` observer with `settings.store.observeChanges { signal.post(); Task { @MainActor in self?.scheduleChange() } }` and keeps the returned observation in `Observers`. The signal, the reload task and `onChange` are unchanged.
- **The App Group helpers keep `UserDefaults`:** `SharedSettingsStore.defaults(groupIdentifier:)`, `migrate(from:domainName:to:)`, `prepareAppStore(from:domainName:to:)` and `decideLastPhotoOpens(in:)` read a persistent domain, which only `UserDefaults` has, and run before `NopeSettings` exists. Their signatures do not change. `App/Shared/SharedSettings.swift`'s `store()` and `appStore()` keep returning `UserDefaults`; the app wraps the result (section 6).
- **Device check 7** (an update keeps every setting) rests on the first two bullets: the app's store is the same App Group suite, and every key and type is unchanged.

### 2.4 Tests for the settings store

- `SettingsStoreTests` (NopeCoreTests): every method of both stores; the default typed reads for each value type and for launch-argument strings; `keys(withPrefix:)`; an observation that is called synchronously and ends when released; the same assertions run against `UserDefaultsSettingsStore` over the tests' `MemoryDefaults` and against `InMemorySettingsStore`, so the two can't differ where `NopeSettings` relies on them.
- The existing `NopeSettings`, snapshot, presets, guide, assistant and shared-settings tests run unchanged through `init(defaults:)`. A new `SettingsStoreSecondImplementationTests` runs a settings round trip, a preset save and apply, and a `SharedSettingsSync` change through `InMemorySettingsStore`, as the plan's "second implementation".
- No simulator lane.

## 3. XS: the app's configuration (decisions 201 and 202)

Read: `MetadataPlan.swift` (`allowlist(for:signed:developSettings:)` at :202, `properties(for:from:orientation:)` at :279, `writes(_:in:)` at :180), `MetadataField.swift` (`catalog` at :210, the internal initializer at :91), `MetadataSettings.swift` (`init()` at :121, `isOnWhenCustomizing` at :46, `setRemovesAllOptionalDetails` at :147), `MetadataVerifier.swift` (it checks a read-back against `plan.allowlist(…)`), `PhotoSaver.swift` (`plan(for:)` at :114, the read-back at :275 and :424), `PhotoDetails.swift:680` and `:729`, `SettingsPresets.swift:90` and `:382` to `:410`, `CameraSetup.swift:205`.

### 3.1 The value: `NopeConfiguration`

New file `Sources/NopeCore/NopeConfiguration.swift`:

```swift
/// The product choices an app makes beside its brand: which metadata a photo may carry, and what
/// every setting is before the person changes it. `standard` is Photivra Nope Camera's rules,
/// written out in this package.
public struct NopeConfiguration: Equatable, Sendable {
    /// What a saved file may carry, and which switch allows each item (decision 201).
    public var metadataPolicy: MetadataPolicy
    /// The value of every setting before the person changes it, and what Factory Defaults returns
    /// to (decision 202). A setting the snapshot does not hold has the package's default.
    public var factorySettings: NopeSettingsSnapshot
    /// The camera's lens, exposure, drive and astro values that Factory Defaults returns to.
    public var factoryCamera: CameraSetup
    /// The optional details that come on when the person turns off Remove All Optional Details.
    public var itemsOnWhenCustomizing: Set<MetadataItem>

    public init(
        metadataPolicy: MetadataPolicy = .standard,
        factorySettings: NopeSettingsSnapshot = SettingsPreset.factorySettings,
        factoryCamera: CameraSetup = .factory,
        itemsOnWhenCustomizing: Set<MetadataItem> = MetadataItem.standardItemsOnWhenCustomizing)

    /// This package's defaults: what Photivra Nope Camera 1.1.0 does.
    public static let standard = NopeConfiguration()
}
```

- **Unlike the brand, it has a default**, because decisions 201 and 202 say this app's rules are the default.
- **Where the app declares it:** a new file `App/Brand/Configuration.swift`, `extension NopeConfiguration { static let app = NopeConfiguration() }`, with a comment that each argument left out is the package's default. (A file of its own beside `Brand.swift`, so XS and BS do not edit the same file; section 8.)
- **Where it is passed:** `NopeSettings(store:configuration:)` (factory settings, factory camera through `SettingsPresets`, the customizing items) and `PhotoSaver(…, metadataPolicy:)` (the policy). The app passes `.app` at each (section 6). Nothing else takes it.

### 3.2 `MetadataPolicy`

New file `Sources/NopeCore/MetadataPolicy.swift`:

```swift
/// The metadata a saved file may carry: the fields, and for each one whether it is always written
/// (locked) or which of the person's switches allow it.
///
/// Privacy rule (AGENTS.md, "Metadata is allowlisted and verified"): the policy is the allowlist.
/// A file's metadata is built from it and read back against it; a tag outside it is removed, or
/// the photo is not saved. That method is fixed whatever the policy holds.
public struct MetadataPolicy: Equatable, Sendable {
    /// The fields, in the order they are written.
    public var fields: [MetadataField]
    public init(fields: [MetadataField])
    /// This package's allowlist: `MetadataField.catalog`, documented in docs/PRIVACY.md.
    public static let standard = MetadataPolicy(fields: MetadataField.catalog)
}
```

- `MetadataField`'s initializer (`MetadataField.swift:91`) becomes public, with its doc comment, so an app can add a field: its name, TIFF directory and tag, ImageIO keys, group (`.locked(…)` or `.optional([items])`) and formats.
- **What a policy can change in 1.2.0: the fields and the switch each belongs to.** It can add a field, remove one, or move one between switches. What stays fixed in `MetadataPlan`: the container blocks of JPEG and HEIF, the derived ImageIO keys, the DNG's required tags and its four always-present TIFF fields, the preview rules, the XMP mirrors, the text rules for `Software`, the generic camera model, the name and the copyright, and the Content Credentials tag and blocks. These describe how a file is built, not which details it carries. (Question 2 in section 7.)
- **How the policy reaches the plan and the read-back.** `MetadataPlan` gains `public let policy: MetadataPolicy` and `init(settings:appVersion:softwareName:policy: MetadataPolicy = .standard)`. Its two loops over `MetadataField.catalog` (`:203` and `:282`) loop over `policy.fields`. `PhotoSaver` gains the initializer parameter `metadataPolicy: MetadataPolicy = .standard`, stored, and `plan(for:)` (`:114`) passes it. Every read-back already checks `plan.allowlist(for:signed:developSettings:)` (`PhotoSaver.swift:275`, `:424`; the share copy through the same plan), so the fail-closed check follows the policy with no change to `MetadataVerifier`. `PhotoDetails.swift:680` (a tag's name) and `:729` (whether a tag belongs to an optional item) read the plan's `policy.fields` in place of `MetadataField.catalog`, carried the way BR carried the plan's software name. `DNGDetailFreeWriter` (NopeDevelop) and `SimulatedSaving.swift:301` already take a plan.
- **A field the writer can't produce.** A policy may list a field whose ImageIO key the system never supplies. The allowlist then allows it, `properties(…)` finds no value to copy, and the read-back passes, because a tag that is allowed and absent is no violation; only the DNG's required tags must be present. This is the plan's third test case.
- **Byte for byte for this app:** `MetadataPolicy.standard.fields` is `MetadataField.catalog`, so every loop runs over the same fields in the same order. The existing metadata tests keep asserting the exact tag set of every format for each switch combination, through `TestBrand` and the default policy.

### 3.3 The privacy switches' defaults

- **Their starting values** (Remove All Optional Details on, every item off, signing off, no name or copyright; `MetadataSettings.init()`) are part of the settings: an app that wants others puts them in its factory settings (3.4), under the key `NopeSettings.save`.
- **Fail closed stays fixed:** stored save settings that can't be read still fall back to `SaveSettings()`, the most private choice (`NopeSettings.swift:261`), whatever the factory settings hold.
- **The items that come on when customizing** are today a property of `MetadataItem` (`isOnWhenCustomizing`). It stays, as the source of `MetadataItem.standardItemsOnWhenCustomizing` (new, `Set(allCases.filter(\.isOnWhenCustomizing))`). `MetadataSettings.setRemovesAllOptionalDetails(_:customizing:)` takes the set, with the standard set as its default argument, and `NopeSettings`' setter passes `configuration.itemsOnWhenCustomizing`.

### 3.4 Factory settings (decision 202)

- **Today** `SettingsPreset.factorySettings` (`SettingsPresets.swift:90`) is the empty snapshot, and Factory Defaults applies it: every stored setting is removed, and each then reads as its built-in default.
- **Design: the app's factory settings are a layer under the store.** `NopeSettings` reads each value from the store and, when the store holds none, from `configuration.factorySettings`, and only then uses the built-in default. One internal type in `NopeSettings.swift` does it:

  ```swift
  /// Reads a setting from the store, then from the app's factory settings.
  struct SettingsReader {
      let store: any SettingsStoring
      let factory: InMemorySettingsStore?     // nil when the factory snapshot holds no value
      func object(forKey key: String) -> Any? // store's value, else factory's
      // bool, integer, double, string, stringArray, data: the store's own typed read when the
      // store holds the key, else the factory's
  }
  ```

  Every read in `NopeSettings.init` and `OverlayOptions.init` goes through it. Writes, snapshots, the migration, the retired-key cleanup and the observation use the store alone. The factory snapshot's values are filtered through `NopeSettings.isCopied(_:)`, so it can set only settings keys.
- **Consequences, each as today when the factory snapshot is empty:**
  - First launch: nothing is stored, so every setting reads its factory value.
  - Factory Defaults keeps applying the empty snapshot (`SettingsPresets.swift:382`): stored values are removed, and reads fall to the factory values. `SettingsPreset.factorySettings` stays the empty snapshot; its comment says "no stored setting, so every one is the app's factory value". Its camera part becomes `settings.configuration.factoryCamera` in place of `.factory`.
  - The rules of a reset stay in the package and are untouched (`:399` to `:410`: what a reset keeps, Assistant Access, Shutter Sound, When Sharing, the look).
  - A saved preset applied on top removes the settings it does not hold, which then read their factory values, as "a preset saved before a setting existed sets it to its default" says today.
  - Snapshots hold stored values only, so the Lock Screen camera's copy is unchanged; that extension makes its `NopeSettings` with the same configuration and so has the same factory values.
  - `SharedSettingsStore.decideLastPhotoOpens(in:)` stores Last Photo Opens at the app's first launch, so for an app that calls it the stored choice wins over a factory value. This app calls it; the guide says so.
- **How an app makes its factory snapshot,** with the public API only:

  ```swift
  let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .standard)
  settings.setFormat(.heif, isSelected: true)
  let factory = try settings.makeSnapshot()
  ```

- **Not in XS:** the camera's own state at first launch (lens, exposure mode, drive) comes from `CameraModel`, which is not XS's file. `factoryCamera` is applied by Factory Defaults. (Question 1 in section 7.)

### 3.5 What XS leaves for group PR (wave 3)

- The `metadataAllowlist` promise's check. XS supplies what it needs: `MetadataPolicy` is `Equatable` and `MetadataPolicy.standard` exists, so PR's check is `configuration.metadataPolicy == .standard`.
- Whether a promise also depends on the privacy defaults (a factory snapshot that turns signing or location on) is PR's design pass.
- `docs/PRIVACY.md` says the allowlist it documents is `MetadataPolicy.standard`; XS adds that sentence and the note that an app's own policy is that app's statement.

### 3.6 The Home Screen name and the controls' kinds in `App/Brand/Brand.xcconfig`

- **Home Screen name.** New setting `NOPE_DISPLAY_NAME = nope.` in `Brand.xcconfig`. The eight lines `INFOPLIST_KEY_CFBundleDisplayName = nope.;` of the Xcode project (`project.pbxproj:700`, `:724`, `:787`, `:807`, `:828`, `:846`, `:863`, `:886`) become `INFOPLIST_KEY_CFBundleDisplayName = "$(NOPE_DISPLAY_NAME)";`. Proof, as BR's: `xcodebuild -showBuildSettings -alltargets` for Debug and Release is identical before and after, and the built `Info.plist` of each target holds `nope.`.
- **Controls' kinds.** New setting `NOPE_CONTROL_KIND_PREFIX = com.photivra.nope.controls` (a literal: the kinds do not follow the development bundle identifier, so a placed control keeps working). `App/NopeApp-Info.plist` and `App/NopeControls/Info.plist` gain the key `NopeControlKindPrefix` with the value `$(NOPE_CONTROL_KIND_PREFIX)`, beside `NopeAppGroupIdentifier`. `SharedSettingsStore` (NopeCore, beside `groupIdentifier(infoDictionary:)`) gains `controlKindPrefixInfoKey = "NopeControlKindPrefix"` and `controlKindPrefix(infoDictionary:) -> String?` (`nil` when the key is missing, empty or still holds `$(`), unit-tested in NopeCoreTests, because the app has no unit test target. `NopeControlKind` (`App/Shared/SharedSettings.swift:109`) reads the prefix once from the main bundle's Info.plist through it and forms `<prefix>.open-camera` and `<prefix>.night-mode`: the same strings as today. Read: only `NopeApp.swift:517` and the two files in `App/NopeControls/` use `NopeControlKind`; the Lock Screen camera compiles the file but never reads the kinds, so its Info.plist needs no key.
- `App/Shared/SharedSettings.swift:24`'s logger takes its subsystem from the same place the other app code does; it is the app's own file and may keep the literal. XS leaves it.
- `App/Brand/README.md`: the "Not yet moved here" sentence goes; the two settings and `Configuration.swift` are listed.

### 3.7 Tests for the configuration

- `MetadataPolicyTests`: a second policy with one more field under an existing switch, through the plan (`allowlist`, `properties`), `MetadataVerifier` and `PhotoSaver`'s read-back with a fake reader, for the switch on and off; a policy with a field the writer can't produce (allowed, absent, passes); a policy without a standard optional field (the read-back fails closed when the fake file still holds it); `.standard` equals the catalog.
- `FactorySettingsTests`: a second factory snapshot through first launch (every setting reads the factory value), Factory Defaults (returns to it; the reset rules keep what they keep), a saved preset applied on top, Undo, a stored value winning over the factory value, an unreadable stored `save` still falling back to `SaveSettings()`, and a factory snapshot with a non-settings key (ignored). `factoryCamera` through Factory Defaults with a fake camera.
- `itemsOnWhenCustomizing`: a second set through the setter.
- The existing `SettingsPresetsTests` and metadata tests keep asserting this app's values with the default configuration.

## 4. XD and BS: the save destination's name (decision 182)

### 4.1 The type (XD, `Sources/NopeCore/PhotoFile.swift`, beside `PhotoLibrary`)

```swift
/// The name of the place photos are saved to, for the sentences that say where a photo went.
///
/// `photos` is the system's Photos app, whose name the interface takes from its own catalog. An
/// app that saves elsewhere (its own `PhotoLibrary`) gives the two forms itself, already in the
/// person's language.
public struct SaveDestinationName: Equatable, Sendable {
    /// The name alone, as in "Saved to Photos." `nil` for the Photos app.
    public let name: String?
    /// The name as a place, as in "open the Photos app". `nil` for the Photos app.
    public let place: String?
    /// The system's Photos app.
    public static let photos = SaveDestinationName()
    /// A destination of the app's own.
    public init(name: String, place: String)
}
```

- **Two forms**, because today's sentences use two: "Photos" and "the Photos app". One form would force a wording change in this app's sentences or leave "the … app" around another destination's name.
- **Whether "Open in …" is offered is not part of the value.** The interface already has it: `\.openPhotosApp` (`CameraEnvironment.swift:88`) is `nil` in the Lock Screen camera, and then Open in Photos, the Open Photos button and Settings' Last Photo Opens are not shown (`SettingsScreen.swift:201`, `PhotoViewer.swift:835`, `CameraReadyView.swift:415`). An app whose destination can't be opened leaves the action unset; one that can sets it to its own action. A second switch in `SaveDestinationName` could disagree with the action. The environment value keeps its name.
- **Environment value** (BS, `Sources/NopeUI/CameraEnvironment.swift`): `@Entry public var saveDestinationName: SaveDestinationName = .photos`. The default is right for any app that saves with `PhotoKitLibrary`, so this app sets nothing.
- **Resolving the two forms** (BS, `BrandText.swift`): `SaveDestinationText.name(_:)` returns `name` or the new catalog string `Save destination: Photos` (default value "Photos"; comment: "The name of Apple's Photos app, as iOS shows it in this language."); `SaveDestinationText.place(_:)` returns `place` or `Save destination: the Photos app` (default value "the Photos app").

### 4.2 The strings that take the name in 1.2.0: 21

Each says where a photo is, where it is being put, or names the button that goes there. The sentence keeps its words; "Photos" or "the Photos app" becomes `%@`. Seven of them also take the app's name (1.6) and so have two values.

| File:line | Text today | Form |
| --- | --- | --- |
| `ComparisonScreen.swift:641` | Saved to Photos. | name |
| `PhotoDetailsSheet.swift:246` | Adding to Photos | name |
| `PhotoDetailsGroups.swift:422` | In Photos | name |
| `GuideView.swift:929` | Press the shutter or a volume button. Photos are saved to the Photos app. | place |
| `PhotoViewer.swift:633` | Saved in Photos | name |
| `PhotoViewer.swift:641` | … To see this one in full or share it, open the Photos app. When Sharing doesn't apply there. | place (and the app's name) |
| `PhotoViewer.swift:650` | … To see this one in full, open the Photos app. | place (and the app's name) |
| `PhotoViewer.swift:666` | … couldn't make a preview of this photo. The photo is saved in Photos. | name (and the app's name) |
| `PhotoViewer.swift:674` | On the Lock Screen, … doesn't make previews. The photo is saved in Photos. | name (and the app's name) |
| `ShareWithoutDetailsSummary.swift:158`, `ShareCopyViews.swift:406` (one entry) | … no longer holds this photo's file. Share it from Photos; When Sharing does not apply there. | name (and the app's name) |
| `ShareWithoutDetailsSummary.swift:69` | The app or place you send it to keeps its own copy. The photo in Photos is not changed. | name |
| `HonestyScreen.swift:168` | With Compare on, … Only your own photo goes to Photos. | name (and the app's name) |
| `BracketControls.swift:841` | Kept by … until it closes, to group the frames here. Not written to the files; in Photos each frame is a separate photo. | name (and the app's name) |
| `PhotoViewer.swift:737`, `CaptureFeedback.swift:759`, `PhotoDetailsSheet.swift:121` (one entry) | Open in Photos | name |
| `CaptureFeedback.swift:1109` | Open Photos | name |
| `CaptureFeedback.swift:1123` | Open Photos: second name (shows "Photos") | the resolved name; the entry is retired |
| `CaptureFeedback.swift:827` | Last Photo Opens: Photos (shows "Photos") | the resolved name; the entry is retired |
| `CaptureFeedback.swift:845`, `:1126` (one entry) | Opens the Photos app. | place |
| `CaptureFeedback.swift:858` | Opens Photos when the camera is done. | name |
| `CaptureFeedback.swift:306` | Photos Couldn't Be Opened | name |
| `CaptureFeedback.swift:299` | Photos couldn't be opened. | name |

The Debug notice gallery's two literals (`NoticeForms.swift:647`, `:659`) follow their sentences.

### 4.3 The strings that say "Photos" and stay

They describe what Apple's Photos app or iCloud does, name a permission, or use "photos" as a plain word. They are true only with the Photos app and are not sentences about where a photo went; whether a brand without the Photos app shows them is for group PR's grouping of the Honesty statements (wave 3).

- **Photos the app's behavior:** `CaptureFeedback.swift:839` (Photos shows your whole library …); `FormatsSettingsView.swift:110` (Photos keeps one copy with the RAW …); `PrivacySettingsView.swift:195` (… Photos may show or keep a name of its own) and `:294` (Off: Photos sorts it by the date it was saved instead.); `HonestyScreen.swift:212` to `:217` (iCloud Photos, three entries), `:223`, `:227`, `:229` (Analysis in Photos), `:233`, `:235` (How a RAW Looks in Photos), `:239`, `:241` (What Photos Records), `:255`, `:257` (Sharing from Photos); `AssistantAccessSettingsView.swift:384` and `HonestyScreen.swift:194` (… Photos saved to Photos … are up to iOS).
- **The permission:** `FirstRunView.swift:55` (Photos access is asked the first time you save.); `HonestyScreen.swift:114` (… asks to add photos, never to read them …, which also names the button that opens the Photos app); `CaptureFeedback.swift:64` (… isn't allowed to add photos …).
- **"Photos" as a plain word or another control:** Retake Interrupted Photos, Photos taken: %lld, Photos that still fit on this device …, Storage low …, Taking Photos, Number of Photos, the Settings section "Photos", %lld of %lld Photos Not Saved, No Photos Taken, Photos taken. Saving., the three Interval series sentences, Photos as the camera took them, Photos with as little processing as this phone allows., Photos aren't signed unless ….

### 4.4 The manual

The manual quotes seven of the 21 (`{ui:Open in Photos}`, `{ui:Open Photos}`, `{ui:Saved in Photos}`, `{ui:Last Photo Opens: Photos}` and three sentences). Their tokens name the new keys with the roles `photos` or `photosApp` (1.7): `{ui:Open in %@|photos}`; `{ui:Last Photo Opens: Photos}` becomes `{ui:Save destination: Photos}`. The built manual is unchanged.

### 4.5 Tests

- XD: `SaveDestinationNameTests` (NopeCoreTests): `.photos` holds no name; a custom name keeps both forms.
- BS: a second destination ("Example Folder", "your Example Folder") through each of the 21 text functions, asserting no "Photos" in the result; `.photos` through each, compared with the 1.1.0 sentence written out.

## 5. XD: the viewfinder, location, motion and the Watch link (decisions 183, 199, 200)

### 5.1 Can the watch target link `NopeCapture`? No: the Watch link gets a module of its own

- `Package.swift` declares `platforms: [.iOS(.v26), .watchOS(.v26)]`, but the watch app links only `NopeCore` (the Xcode project's package products, `project.pbxproj:1019` to `:1063`: the app and the Lock Screen camera link all five, the controls and the watch app only `NopeCore`).
- `NopeCapture` imports AVFoundation in 13 files and Photos in 2, with no platform condition, and uses the capture session, the photo output and the photo library. Apple's documentation lists none of these for watchOS. **Assumption** (not built for this note): `NopeCapture` does not compile for watchOS. XD confirms it with one build of `NopeCapture` for a generic watchOS device in a scratch copy before starting; whatever the result, the watch app should not link the capture adapters to get a 300-line link.
- **So: a seventh product, `NopeWatchLink`,** importing `NopeCore`, Foundation and WatchConnectivity, built for iOS and watchOS. Location and motion go into `NopeCapture`, as decision 199 says.

### 5.2 Module layout and file moves

| From | To |
| --- | --- |
| `App/NopeApp/Camera/CameraPreviewView.swift` | `Sources/NopeViewfinder/Viewfinder.swift` (`Viewfinder`, `ViewfinderPlaceholder`) and `Sources/NopeViewfinder/CameraPreviewView.swift` (`CameraPreviewView`, `PreviewHostView`, `SharedPreviewLayer`, `PreviewLayerView`) |
| `App/NopeApp/Location/CoreLocationProvider.swift` | `Sources/NopeCapture/CoreLocationProvider.swift` (the logic) and `Sources/NopeCapture/SystemLocation.swift` (the Core Location calls) |
| `App/NopeApp/Camera/MotionGravitySource.swift` | `Sources/NopeCapture/MotionGravitySource.swift` (the logic) and `Sources/NopeCapture/SystemDeviceMotion.swift` (the Core Motion calls) |
| `App/NopeApp/Watch/PhoneWatchSession.swift` | `Sources/NopeWatchLink/PhoneWatchSession.swift` |
| `App/NopeWatch/WatchSessionLink.swift` | `Sources/NopeWatchLink/WatchSessionLink.swift` |
| new | `Sources/NopeWatchLink/WatchConnectivitySession.swift` (the protocol and `SystemWatchSession`), `Sources/NopeCore/WatchAppMessages.swift` (the app's channel), a DocC catalog for each new module |

`Package.swift` (changed at integration; XD's list): products `NopeViewfinder` and `NopeWatchLink`; targets `NopeViewfinder` (dependencies `NopeCore`, `NopeCapture`), `NopeWatchLink` (dependency `NopeCore`), `NopeViewfinderTests`, `NopeWatchLinkTests`, all with `strictSettings`.

Allowed imports, for `AGENTS.md`'s module table and `scripts/check-architecture.sh` (`allowed_for`), each with a passing and a failing case in `scripts/test-check-architecture.sh`:

| Module | Holds | May import |
| --- | --- | --- |
| `NopeCapture` | AVFoundation and PhotoKit adapters, and the location and motion adapters, that implement `NopeCore` protocols | `NopeCore`, AVFoundation, Photos, CoreLocation, CoreMotion (and CoreMedia, CoreVideo as today) |
| `NopeWatchLink` | Both ends of the Apple Watch link over WatchConnectivity | `NopeCore`, WatchConnectivity |
| `NopeViewfinder` | The live viewfinder view | `NopeCore`, `NopeCapture`, SwiftUI, UIKit, AVFoundation |

`AGENTS.md`'s "Logic is interface-free" sentence adds `NopeWatchLink` to the modules that never import SwiftUI, UIKit or AppKit. `NopeViewfinder` is the one module that imports UIKit and AVFoundation with SwiftUI. The color-token rule of `check-architecture.sh` covers `Sources/NopeUI` only; the viewfinder keeps its two literal colors (black behind the layer, the dark gray placeholder), because `NopeViewfinder` can't import NopeUI's tokens, which become public only in wave 3 (XT).

Coverage: `scripts/check-coverage.sh`'s module list gains `NopeWatchLink`. `scripts/coverage-exclusions.txt` gains `Sources/NopeCapture/SystemLocation.swift`, `Sources/NopeCapture/SystemDeviceMotion.swift` and the `SystemWatchSession` file, each with its reason, as the existing hardware adapters have. `NopeViewfinder` is an interface module, outside the gate like `NopeUI`.

### 5.3 `NopeViewfinder`: public API

```swift
/// The live viewfinder for a camera's preview source: the session's preview layer for the
/// AVFoundation backend, and a placeholder for any other source (the simulated backend).
public struct Viewfinder<Placeholder: View>: View {
    public init(source: any CameraPreviewSource, @ViewBuilder placeholder: () -> Placeholder)
}
extension Viewfinder where Placeholder == ViewfinderPlaceholder {
    /// The viewfinder with the standard placeholder.
    public init(source: any CameraPreviewSource)
}
/// The standard placeholder: a plain dark gray area.
public struct ViewfinderPlaceholder: View { public init() }
/// One session's preview layer, upright in every orientation, shared by every view of the session.
public struct CameraPreviewView: UIViewRepresentable {
    public init(source: CaptureSessionPreviewSource)
}
```

- `PreviewHostView`, `SharedPreviewLayer` and `PreviewLayerView` stay internal.
- **What stays in the app:** the Debug placeholders. Today the view reads `SimulatedViewfinderImage` and `SimulatedCameraLaunch` under `#if DEBUG && !NOPE_CAPTURE_EXTENSION` (`CameraPreviewView.swift:41`). In the app, `Viewfinder(source:) { … }` passes that Debug content as the placeholder (a small view in `App/NopeApp/DebugTools/SimulatedViewfinderPlaceholder.swift`); Release builds and the Lock Screen camera use `Viewfinder(source:)`. The view on screen is the same in every build.
- `CameraProbe.swift:45` and `TagCheckScreen.swift:81` import `NopeViewfinder`.
- Tests (`NopeViewfinderTests`, on the Simulator): `Viewfinder` chooses the layer view for a `CaptureSessionPreviewSource` and the placeholder otherwise; `SharedPreviewLayer` moves the one layer to the host that came on screen last, and a host drops a layer of an earlier source. Group LT adds the table mode here in wave 3.

### 5.4 Location and motion in `NopeCapture`: public API

```swift
/// The device's location for photos, from Core Location. "While using the app" access only.
@MainActor public final class CoreLocationProvider: LocationProviding {
    public init()
    init(authorization: any LocationAuthorizing, updates: @escaping @Sendable () -> AsyncStream<LocationFix>)
}
/// The level's gravity readings from Core Motion, 20 a second, only while a stream is read.
public struct MotionGravitySource: GravitySource {
    public init()
    init(makeMotion: @escaping @Sendable () -> any DeviceMotionProviding)
}
```

- Internal seams, so the logic is tested with fakes at 100%: `LocationAuthorizing` (the status, `requestWhenInUse()`, a change callback), `LocationFix` (latitude, longitude, altitude, horizontal and vertical accuracy) and `DeviceMotionProviding` (`isAvailable`, `start(interval:handler:)`, `stop()`). The tested logic is what the app's files hold today: the status-to-access mapping, the callers waiting for the prompt, skipping a fix without a valid position, leaving out an altitude without a valid vertical accuracy, the update interval, ending the stream at once without device motion, and stopping when the stream ends.
- `SystemLocation.swift` (`CLLocationManager` and its delegate, `CLLocationUpdate.liveUpdates()`) and `SystemDeviceMotion.swift` (`CMMotionManager` and its queue) only call the system and are excluded from the gate, verified on a device as today (docs/TESTING.md, "Location").
- The privacy comments move with the code: only "while using the app" access; the location is written only into the person's own photos, only when their switch allows it; gravity readings are used on screen only.
- The usage description strings and the entitlements stay in the app.

### 5.5 `NopeWatchLink`: public API

```swift
/// What the link needs from WatchConnectivity. `SystemWatchSession` is the system's; tests pass a fake.
public protocol WatchConnectivitySession: AnyObject {
    var isSupported: Bool { get }
    var isActivated: Bool { get }
    var isReachable: Bool { get }
    /// Sets the events' receiver and activates the session.
    func activate(events: any WatchSessionEvents)
    func send(_ message: Data, reply: @escaping @Sendable (Data) -> Void, failure: @escaping @Sendable () -> Void)
}
/// The session's callbacks, delivered on the main actor.
@MainActor public protocol WatchSessionEvents: AnyObject {
    func sessionChanged()                                   // activation finished or reachability changed
    func received(_ message: Data) async -> Data            // the reply to send back
}
/// `WCSession.default` and its delegate. On iPhone it activates the session again after a switch
/// to another paired watch. Does nothing where WatchConnectivity isn't supported (iPad).
public final class SystemWatchSession: NSObject, WatchConnectivitySession { public override init() }

/// The iPhone app's end. Conforms to NopeCore's `WatchLink`.
@MainActor public final class PhoneWatchSession: WatchLink {
    public init(session: any WatchConnectivitySession = SystemWatchSession())
    public let burstGuard: WatchBurstGuard
    public func activate()
    public func serve(model: CameraModel, inbox: ShortcutInbox) async
    public var isWatchReachable: Bool { get }
    public func send(_ message: Data) async -> Bool
    public let appMessages: WatchAppMessages               // decision 200
}
/// The watch app's end. Conforms to NopeCore's `PhoneLink`.
@MainActor public final class WatchSessionLink: PhoneLink {
    public init(session: any WatchConnectivitySession = SystemWatchSession())
    public func connect(to remote: WatchRemote)
    public var isPhoneReachable: Bool { get }
    public func send(_ message: Data) async throws -> Data
    public let appMessages: WatchAppMessages               // decision 200
}
```

- Both link classes hold only logic over the protocol, so both compile and are tested on the iOS Simulator; only `SystemWatchSession` touches `WCSession` (its two iPhone-only delegate methods are under `#if os(iOS)`).
- Behavior as today: the phone answers a command through the camera screen's `WatchCommandServer`, or with `WatchCommandServer.notServingReply` while no camera screen is shown; the watch confirms each update from the phone with an empty reply and hands it to `WatchRemote.receive(_:)`; reachability changes go to the server and to the remote.
- **What stays in the app:** the wiring (`NopeApp.swift:74`, `NopeWatchApp.swift:45` and `:61`), the watch app's interface, and `SimulatedPhone.swift` (the fake `PhoneLink` of the watch UI tests).

### 5.6 The app's own Watch channel (decision 200)

`Sources/NopeCore/WatchAppMessages.swift` (Foundation only; tested in NopeCoreTests):

```swift
/// One family of an app's own messages on the Watch session: a request type, the reply type, and
/// the identifier that routes them. Both ends declare the same channel.
public struct WatchAppChannel<Request: Codable & Sendable, Response: Codable & Sendable>: Sendable {
    public let identifier: String
    public init(_ identifier: String)
}

/// An app's own typed messages, beside the package's commands, on one Watch session.
@MainActor public final class WatchAppMessages {
    /// Answers the requests of a channel that arrive at this end. Registering a channel's
    /// identifier again replaces its handler.
    public func register<Request, Response>(
        _ channel: WatchAppChannel<Request, Response>,
        handler: @escaping @MainActor (Request) async -> Response)

    /// Sends a request to the other end and returns its reply.
    public func send<Request, Response>(
        _ request: Request, on channel: WatchAppChannel<Request, Response>
    ) async throws(WatchMessageError) -> Response
}
```

`WatchMessageError` (`WatchMessages.swift:318`) gains three cases; the existing two keep their meaning:

| Case | When |
| --- | --- |
| `unreadable` (exists) | The bytes aren't a message, or a channel's body isn't its registered type |
| `otherVersion(Int)` (exists) | The other end uses another protocol version |
| `unknownChannel(String)` (new) | The receiving end has no handler for the identifier. Never guessed or passed to the package's handler |
| `notDelivered` (new) | The other end is not reachable, or the system reported that the message or its reply was not delivered |
| `unencodable` (new) | The request or the reply can't be encoded (a non-finite number, for example) |

**Routing, by the envelope.** The package's messages keep their bytes: `{"version":2,"body":…}`. An app's message adds one key: `{"version":2,"channel":"<identifier>","body":…}`. Each link passes every arriving message to `appMessages` first:

1. Not a JSON object with a `version`: the package's handler gets it and answers as today (`notUnderstood`).
2. No `channel` key: the package's handler (`WatchCommandServer.reply(to:)` on the phone, `WatchRemote.receive(_:)` on the watch). Nothing changes for the package's commands, status and results.
3. A `channel` key and another `version`: the reply is `{"version":2,"channel":…,"error":"otherVersion"}`; the sender throws `otherVersion` with the replying end's version.
4. A `channel` key with no registered handler: `"error":"unknownChannel"`; the sender throws `unknownChannel(identifier)`.
5. A registered channel whose body doesn't decode as its request: `"error":"unreadable"`.
6. Otherwise the handler runs on the main actor and its reply goes back as `{"version":2,"channel":…,"body":…}`.

Both directions work the same way: the phone registers handlers for the watch's requests and sends its own, and so does the watch. On the watch, an app message's reply is the handler's reply; the package's updates keep their empty confirmation. An end that links a package version without channels would read an app message as the package's and report another version, so both ends of an app are built from the same package version; the guide says so. This app registers no channel, so its messages are the bytes 1.1.0 sends.

Tests: `WatchAppMessagesTests` (NopeCoreTests): encode and decode of a request and a reply, each of the six routes, each error case, a replaced handler. `NopeWatchLinkTests`: a fake session pair joining a `PhoneWatchSession` and a `WatchSessionLink`; the package's command, reply and status update with their exact 1.1.0 bytes; a second message family in both directions; an unknown identifier; a malformed body; an unreachable end; the phone with no camera screen (`notServingReply`); a reachability change; iPad (`isSupported` false). The moved app tests' rules in `scripts/affected-tests-rules.txt` (`:117` `App/NopeApp/Watch/*`, `:128` `App/NopeApp/Location/*`) point at the new paths.

## 6. Files per group, the files two groups need, and their owners

The proposal in the task is confirmed with three additions: XS owns `MetadataSettings.swift`, `SharedSettings.swift` and `AssistantAccess.swift` whole (BS hands over three comment lines); the configuration gets its own file in `App/Brand/` so `Brand.swift` has one owner; and `NopeCore`'s `Manual.swift` is not touched in wave 2 (1.7).

Integration-only files are changed by nobody in a group (plan section 8): the four String Catalogs, `CHANGELOG.md`, `llms.txt`, `Package.swift`, `docs/api/`, `scripts/ui-test-shards.txt`, the built manual. Each group lists its strings and its `Package.swift` lines in its hand-over.

### 6.1 BS

- **NopeUI, every file** (`Sources/NopeUI/*.swift`), among them the 31 of section 1.6 and the files of section 4.2. New: `BrandEnvironment.swift`, `BrandText.swift`. `CameraEnvironment.swift` (the `\.saveDestinationName` entry, the `\.appStoreID` override).
- **NopeCore:** `NopeBrand.swift` (`appStoreID`, `Notices.feedbackHandling`, the short-name sentence), `BuildInfo.swift`, `FeedbackMessage.swift`, `SimulatedCaptureBackend.swift` (:25), `PhotoThumbnail.swift` (:61, comment).
- **NopeCapture:** `TemporaryFiles.swift` (:19, :67, :156) and `SystemCaptureHardware.swift` (:1265, :1560), comments only.
- **App:** `App/Brand/Brand.swift` (the four notices, `appStoreID`).
- **Manual:** `manual/en-US/*.md` (the 30 topics that name the app, and the quotes of sections 1.7 and 4.4), `manual/FORMAT.md`.
- **Scripts:** `manual_tool.py`, `build-manual.py` and their tests, `site_manual.py`, `build-site.py` (:667, :756, :763), `localization_check.py`, `test-check-localization.sh`, `check-brand.sh` (the one skipped folder), `test-check-brand.sh`, `check-app-store-id.sh`, `test-check-app-store-id.sh`, `.github/workflows/repo-checks.yml` (the brand check's two steps), `run-all-tests.sh` (the same).
- **Tests:** `Tests/NopeUITests/` (new `BrandEnvironmentTests`, `AboutRowsTests`, `SecondBrandTextTests`, `SaveDestinationTextTests`; the existing catalog and text tests named in 1.8), `Tests/NopeCoreTests/BuildInfoTests.swift`, `FeedbackMessageTests.swift`, `NopeBrandTests`.
- **Docs:** `docs/RELEASING.md`, `docs/PRIVACY.md` (only the App Store ID's and the feedback address's location), `docs/SECURITY_AUDIT.md`, `docs/TESTING.md` (the same), `docs/LOCALIZATION.md` (the name as a value).
- **Strings handed to integration:** 100 new keys in NopeUI's two catalogs and the 100 old ones removed; 8 comments reworded; 3 entries moved to the app's two catalogs; 3 new entries (`Update the app.`, `Save destination: Photos`, `Save destination: the Photos app`); 2 retired (`Open Photos: second name`, `Last Photo Opens: Photos`); the 21 of section 4.2 re-keyed.

### 6.2 XS

- **NopeCore, new:** `SettingsStore.swift` (the protocol, the observation, both stores), `NopeConfiguration.swift`, `MetadataPolicy.swift`.
- **NopeCore, changed:** `NopeSettings.swift`, `NopeSettingsSnapshot.swift` (not on the plan's list; it reads the store three times), `OverlayOptions.swift`, `SharedSettings.swift`, `SettingsPresets.swift`, `GuideInvitation.swift`, `AssistantAccess.swift`, `MetadataPlan.swift`, `MetadataField.swift`, `MetadataSettings.swift`, `PhotoDetails.swift` (:680, :729).
- **NopeCapture:** `PhotoSaver.swift` (the `metadataPolicy` parameter and `plan(for:)`).
- **App:** `App/Brand/Configuration.swift` (new), `App/Brand/Brand.xcconfig`, `App/Brand/README.md`, `App/Shared/SharedSettings.swift` (`NopeControlKind`), `App/NopeApp-Info.plist`, `App/NopeControls/Info.plist`, `App/NopeControls/NightModeControl.swift` (:51, :79), `App/NopeApp/DebugTools/SimulatedCameraLaunch.swift` (:259 to :265).
- **Tests:** `Tests/NopeCoreTests/` new `SettingsStoreTests`, `SettingsStoreSecondImplementationTests`, `NopeConfigurationTests`, `MetadataPolicyTests`, `FactorySettingsTests`, control-kind prefix cases in the shared-settings tests; `Tests/NopeCaptureTests/` a policy case in the saver's tests.
- **Docs:** `docs/PRIVACY.md` (the allowlist is `MetadataPolicy.standard`), `docs/ARCHITECTURE.md` (the settings store and the configuration).
- **Strings:** none.

### 6.3 XD

- **New modules:** `Sources/NopeViewfinder/` and `Sources/NopeWatchLink/` (5.2), their DocC catalogs, `Tests/NopeViewfinderTests/`, `Tests/NopeWatchLinkTests/`.
- **NopeCapture:** `CoreLocationProvider.swift`, `SystemLocation.swift`, `MotionGravitySource.swift`, `SystemDeviceMotion.swift`; tests in `Tests/NopeCaptureTests/`.
- **NopeCore:** `PhotoFile.swift` (`SaveDestinationName`), `WatchAppMessages.swift` (new), `WatchMessages.swift` (the three error cases); tests in `Tests/NopeCoreTests/`.
- **App, removed:** `App/NopeApp/Camera/CameraPreviewView.swift`, `App/NopeApp/Camera/MotionGravitySource.swift`, `App/NopeApp/Location/CoreLocationProvider.swift`, `App/NopeApp/Watch/PhoneWatchSession.swift`, `App/NopeWatch/WatchSessionLink.swift`.
- **App, changed:** `App/NopeCamera.xcodeproj/project.pbxproj`, `App/NopeApp/NopeApp.swift`, `App/NopeCaptureExtension/NopeCaptureExtension.swift`, `App/NopeWatch/NopeWatchApp.swift`, `App/NopeApp/DebugTools/SimulatedViewfinderPlaceholder.swift` (new), `App/NopeApp/DebugTools/TagCheckScreen.swift` and `CameraProbe.swift` (the import).
- **Repository:** `AGENTS.md` (the module table and the "Logic is interface-free" sentence), `scripts/check-architecture.sh`, `scripts/test-check-architecture.sh`, `scripts/check-coverage.sh` (the module list), `scripts/coverage-exclusions.txt`, `scripts/affected-tests-rules.txt` (:117, :128 and rules for the two new modules), `docs/ARCHITECTURE.md` (:611, :612, :684, :836 and the two modules), `docs/TESTING.md` (the moved files' names), the workflows' scheme and test-target lists where they name the package's test targets.
- **`Package.swift` lines for integration:** two products, two targets, two test targets (5.2).
- **Strings:** none.

### 6.4 Files two groups need

| File | Needed by | Owner | Lines handed over |
| --- | --- | --- | --- |
| `App/NopeCamera.xcodeproj/project.pbxproj` | XD (two package products on three targets; the two membership exceptions at :131 and :132 removed), XS (the display name) | **XD** | From XS: the eight lines :700, :724, :787, :807, :828, :846, :863, :886 become `INFOPLIST_KEY_CFBundleDisplayName = "$(NOPE_DISPLAY_NAME)";` |
| `App/NopeApp/NopeApp.swift` | XD (imports; :74 `PhoneWatchSession()`; :201 the viewfinder with the Debug placeholder; :478; :538), BS, XS | **XD** | From BS: `.environment(\.nopeBrand, .app)` on the window's root view and on each Debug gallery's root; `CameraCommands(model: model, brand: .app)`. From XS: :35 becomes `NopeSettings(store: UserDefaultsSettingsStore(makeSettingsStore()), configuration: .app)`; the saver's call at :564 to :588 gains `metadataPolicy: NopeConfiguration.app.metadataPolicy` |
| `App/NopeCaptureExtension/NopeCaptureExtension.swift` | XD (:90 viewfinder, :92 motion, imports), BS, XS | **XD** | From BS: `.environment(\.nopeBrand, .app)` on the scene's root. From XS: :51 becomes `NopeSettings(store: UserDefaultsSettingsStore(.standard), configuration: .app)`; the saver at :154 to :170 gains the policy |
| `App/NopeWatch/NopeWatchApp.swift` | XD only (:45, :61, the import) | **XD** | None. The watch interface names the app through its own catalog, not NopeUI |
| NopeUI files whose strings take the destination's name (4.2) | BS (the app's name), XD (the destination) | **BS** | From XD: the type's two forms and the list of section 4.2. XD merges `PhotoFile.swift` first, or BS starts against the type as written in 4.1 |
| `Sources/NopeUI/CameraEnvironment.swift` | BS (`\.appStoreID`), XD (`\.saveDestinationName`) | **BS** | From XD: the one `@Entry` line of 4.1 |
| `Sources/NopeCore/PhotoFile.swift` | XD only | **XD** | None |
| `Sources/NopeCore/MetadataSettings.swift` | XS (customizing set), BS (comment at :41) | **XS** | From BS: reword the comment at :41 so it names no app |
| `Sources/NopeCore/SharedSettings.swift`, `AssistantAccess.swift` | XS (store), BS (comments at :28 and :76) | **XS** | From BS: reword the two comments ("Open nope." becomes "the Open Camera control") |
| `Sources/NopeCore/SettingsPresets.swift`, `GuideInvitation.swift` | XS only (the plan lists BR; BR is merged) | **XS** | None |
| `Sources/NopeCapture/PhotoSaver.swift` | XS (policy); BS has no hit there | **XS** | None |
| `App/Brand/Brand.swift` | BS (notices, App Store ID); XS would have added the configuration | **BS** | None: XS's configuration is in `App/Brand/Configuration.swift` |
| `App/Brand/README.md` | XS (settings, configuration), BS (the short-name rule, the notices) | **XS** | From BS: one sentence, "The short name must equal `NOPE_DISPLAY_NAME`", and the list of notices |
| `App/Shared/SharedSettings.swift`, the two Info.plists, `App/NopeControls/*.swift` | XS only | **XS** | None |
| `Package.swift` | XD | **integration** | XD's six entries |
| `AGENTS.md` | XD (module table) | **XD** | None in wave 2 |
| `scripts/check-brand.sh` | BS | **BS** | None |
| `docs/ARCHITECTURE.md` | XD (modules, moved files), XS (settings store, configuration) | **XD** | From XS: one paragraph on `SettingsStoring` and `NopeConfiguration`, delivered as text |
| `docs/PRIVACY.md` | XS (the policy sentence), BS (where the feedback address and the App Store ID are declared) | **XS** | From BS: the two changed file references |
| `docs/TESTING.md` | XD (moved files), BS (the App Store ID's file) | **XD** | From BS: the changed file reference |
| `scripts/affected-tests-rules.txt` | XD (moved paths), XS and BS (rules for new files, if a new file matches no rule) | **XD** | From XS and BS: the rule lines for their new files |
| Test helpers `Tests/*/TestBrand.swift`, `MemoryDefaults.swift` | BS (new brand fields have defaults: no change), XS (no change needed) | **nobody** | Not changed in wave 2 |

**Order.** The three groups build in parallel from `int-1.2.0`. They are integrated XS, then XD (which then applies XS's and BS's handed-over lines in the entry files against the merged API), then BS. If XD is integrated before BS's API exists, the two BS lines (`\.nopeBrand`, `CameraCommands(model:brand:)`) are applied at BS's integration by the integrator, as listed here.

## 7. Questions for the maintainer

Each stands alone. The first option is the recommendation; the design above assumes it.

**1. Factory camera values at first launch.** Decision 202 lets an app give its own factory values. For settings, section 3.4 applies them at first launch and on Factory Defaults. For the camera's own state (lens, exposure mode, drive, astro helper), 1.2.0 can apply an app's values:
- (a) on Factory Defaults only; a fresh install opens in full auto on the default lens, as today. *Reason: full auto as the default is a stated rule of the package (AGENTS.md, "Every setting the device allows"), and the first launch is in `CameraModel`, outside wave 2.*
- (b) at first launch too, in a later group.

**Answered by the maintainer on 2026-12-19: (b).** An app's own factory camera values apply at first launch too, as decision 202 said. XS builds the Factory Defaults part as above; the first launch is built by the later group that owns `CameraModel` (hand-over in [DB-wave2-XS.md](DB-wave2-XS.md)).

**2. How far an app's metadata policy reaches in 1.2.0.** Decision 201 makes the fields and their switches the app's choice. The fixed text rules stay in the package in section 3.2 (the generic camera model, what `Software` holds, the limits on the name and the copyright):
- (a) keep them fixed in 1.2.0; a policy changes fields and switches only. *Reason: they are privacy rules of the method, and each one opened is a further promise to check.*
- (b) make them part of the policy too.

**Answered by the maintainer on 2026-12-19: (a).** A policy covers which fields are written and the switches' defaults; the fixed text rules (the generic camera model, the `Software` text, the limits on the name and the copyright) stay in the package. XS is built this way.

**3. The App Store ID moves to the brand.** It is this app's ID inside NopeUI today, so another app's About would offer a review of this app (1.5):
- (a) move it to `NopeBrand.appStoreID` in wave 2, with the check script and the site build reading `App/Brand/Brand.swift`. *Reason: it is a brand value the brand check does not catch.*
- (b) leave it and hide Rate or Review for other brands in a later release.

**4. About's paragraph on how feedback mail is handled.** It describes this project's mail handling and would be false under another app's address (1.5):
- (a) make it an optional brand notice, shown only when the brand gives one; this app's text is unchanged and stays under the Honesty review. *Reason: a derivative with its own address must not show this project's statement.*
- (b) keep it in NopeUI and show it only when the feedback address is this project's.

**5. The "Report a Problem on GitHub" row for a brand whose issues address is elsewhere.**
- (a) keep the wording in 1.2.0 and document that `addresses.issues` is a GitHub issues address; another host leaves it `nil` or changes the wording in its own catalog (decision 182). *Reason: no wording change for this app, and no new string.*
- (b) reword to "Report a Problem", with the host in the row's value, for every brand including this one.

**Answered by the maintainer on 2026-12-19: (a).** The wording stays; the guide (group DG) says that an app's `addresses.issues` must be a GitHub issues address in 1.2.0. This app's About screen doesn't change.

## 8. Where this design differs from the plan's wording

| Plan | This design | Reason |
| --- | --- | --- |
| 5.3: the store has "a change stream" | A synchronous callback (2.1) | The shared-settings signal must be posted before the setter returns, as today |
| Decision 199: the Watch link moves into NopeCapture | A module of its own, `NopeWatchLink` (5.1) | The watch target links only NopeCore; NopeCapture uses frameworks watchOS does not have |
| 5.2: the built manual holds the name as a placeholder, substituted in the reader | The source holds placeholders; the build substitutes; the built file is unchanged and its folder is skipped by the brand check until XH moves it in wave 3 (1.7) | A run-time substitution would be written in wave 2 and removed in wave 3; the site and the topic hashes stay identical |
| 5.2: 101 catalog entries | 102 counted; 100 re-keyed, 2 moved to the app's catalog (1.6) | Counted on the merged tree; two are the app's own notices |
| 5.1: the configuration beside the brand in `App/Brand/Brand.swift` | `App/Brand/Configuration.swift` (3.1) | One owner per file in wave 2 |

Also beyond the plan's lists: `NopeSettingsSnapshot.swift` and `OverlayOptions.swift` join XS; `NopeBrand` gains `appStoreID` and `Notices.feedbackHandling` (questions 3 and 4); `SharedSettingsStore` gains the control-kind prefix reader.

## 9. This app's content in the package (measured 2026-12-19)

Asked after the maintainer said that all of this app's content should not be in the package. Measured on `int-1.2.0` with group BR merged (`4fd13299`); XS's and XD's branches change none of these numbers except where noted. BS is paused until the direction is decided; nothing here is decided yet.

### 9.1 What in the package is this app's content today

| Where | What | Size |
| --- | --- | --- |
| `Sources/NopeUI/` | The whole interface: screens, controls, Settings, About, Honesty, Help reader | 105 Swift files, 48,665 lines |
| `Sources/NopeUI/Resources/Localizable.xcstrings` | Every interface string | 922 entries, 5,437 lines (240 KB); 12 name the app |
| `Sources/NopeUI/Resources/Honesty.xcstrings` | The Honesty and first-run statements | 432 entries, 2,551 lines (184 KB); 90 name the app |
| `Sources/NopeUI/Resources/Manual/` | The built manual (`manual.json` and 8 images), from 82 files in `manual/en-US/` | 384 KB |
| `Sources/NopeUI/Resources/` notice files | `GPL-3.0.txt`, `NOTICE.txt`, `THIRD-PARTY-NOTICES.txt`, `C2PA-LIBRARY-LICENSES.txt` | 624 KB; the package's own licence and notices, not this app's wording |
| `Sources/NopeUI/*.swift` | String literals and names: `scripts/check-brand.sh` finds 426 lines in NopeUI (of 443 in `Sources/`); `bundle: .module` 1,133 times | |
| `Sources/NopeCore/NopeTheme.swift` | This app's themes and their colors | 662 lines, 14 cases (16 after #257) |
| `Sources/NopeUI/DesignTokens.swift` | This app's colors, fonts, spacing | 1,304 lines |
| `Sources/NopeCore/MetadataField.swift` | `MetadataField.catalog`, this app's allowlist; on db-XS it is `MetadataPolicy.standard` | 347 lines |
| `Sources/NopeCore/SettingsPresets.swift` | `factorySettings` (:90), this app's factory values, and the built-in presets' names (the one NopeCore file with localized strings); on db-XS the default of `NopeConfiguration.standard` | 620 lines |
| NopeUI's camera layout | The fixed Q menu tiles (decision 180, kept fixed), the state pills and warnings lists | `QuickControls.swift`, `StatePills.swift`, `CameraWarnings.swift` |
| NopeCore, NopeCapture, NopeDevelop, NopeSigning | The capture, develop, sign and metadata method | No app wording after BR (comments only, 17 lines, handed to BS and XS) |

### 9.2 What moving NopeUI as a whole into the app would take

- **Files:** `Sources/NopeUI/` (105 files and its resources) moves under `App/`. The app and the Lock Screen camera both import NopeUI (13 files in `App/`: 12 in `App/NopeApp`, 1 in `App/NopeCaptureExtension`), so it becomes an embedded framework target in the Xcode project (or the files join both targets' memberships). `project.pbxproj` gains the target and loses the package product; the watch app doesn't use NopeUI.
- **`Package.swift`:** the `NopeUI` product, target and `NopeUITests` test target go (3 entries). The package keeps NopeCore, NopeCapture, NopeDevelop, NopeSigning, and XD's NopeViewfinder and NopeWatchLink.
- **Tests:** `Tests/NopeUITests/` (68 files, 9,438 lines) needs a unit-test target in the Xcode project; the project has only UI-test bundles today. `scripts/run-all-tests.sh` and `scripts/check-coverage.sh` read the package scheme's coverage, so the 100% gate for this code needs the new target's coverage added.
- **Scripts and workflows:** 25 scripts and 4 workflows (`build.yml`, `pages.yml`, `testflight.yml`, `codeql.yml`) name NopeUI or its paths: the manual build and checks, localization, brand, architecture (NopeUI's allowed imports), affected-tests rules, docs generation, site build, copyright year, App Store ID.
- **Plan decisions it reverses or changes:** 181 (a) (NopeUI offered with a small stable tier), 196 (a) (NopeUI uses only the stable tier, as the proof of the API), 182 (a) (names as values in NopeUI's catalogs; most of BS's 102 re-keyed strings would not be needed), 5.3's interface extension points (themes catalog, tokens, builders, Help as data: XT and XH in wave 3), and the example app (5.7), which today uses `CameraScreen`, `SettingsScreen` and `ManualReader` from NopeUI. Without NopeUI the example app needs its own small interface on NopeCore, and the guide teaches that.
- **What it would leave in the package:** the camera's logic and adapters, with no screen, string or manual of this app; `check-brand.sh` over `Sources/` would pass once BS's 17 comment lines are reworded, without re-keying any string.
- **A middle way, for comparison:** keep NopeUI's code in the package but move its resources (both catalogs, the manual, the themes and tokens' values) to the app, passed in. That is S3's override table and 5.3's catalog and manual source, which decision 182 (a) left out of 1.2.0.
