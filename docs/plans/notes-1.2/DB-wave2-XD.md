# Developer base, wave 2: group XD (#206, part 4)

Design: [DB-wave2-design.md](DB-wave2-design.md), sections 0, 4.1, 5, 6 and 8. Decisions 182, 183, 199 and 200.

Built on branch `db-XD` from `61f022f8`, on the maintainer's Mac, compile only: no Simulator was booted and no test was run (a full Simulator run was in progress). The unit tests below compile and run later. Tools: Xcode 27.3 (27C47).

## 1. What was built

| Part | Where | Notes |
| --- | --- | --- |
| `SaveDestinationName` (decision 182) | `Sources/NopeCore/PhotoFile.swift` | As design 4.1: `name`, `place`, `.photos` (both `nil`), `init(name:place:)`. Tests: `Tests/NopeCoreTests/SaveDestinationNameTests.swift`. Applied to no string here (BS, section 4). |
| The app's own Watch channel (decision 200) | `Sources/NopeCore/WatchAppMessages.swift` | `WatchAppChannel`, `WatchAppMessages` (`register`, `send`, `reply(to:)`), the six routes of design 5.6. `WatchMessageError` (`WatchMessages.swift`) gains `unknownChannel(String)`, `notDelivered` and `unencodable`; `unreadable` and `otherVersion` keep their meaning. Tests: `WatchAppMessagesTests`. |
| Location and motion in `NopeCapture` (decision 199) | `Sources/NopeCapture/CoreLocationProvider.swift`, `SystemLocation.swift`, `MotionGravitySource.swift`, `SystemDeviceMotion.swift` | Moved from `App/NopeApp/Location/` and `App/NopeApp/Camera/`. Public: `CoreLocationProvider()`, `MotionGravitySource()`, `MotionGravitySource.updateInterval`. Internal seams `LocationAuthorizing`, `LocationFix`, `DeviceMotionProviding`. The privacy comments moved with the code. Tests: `CoreLocationProviderTests`, `MotionGravitySourceTests` (NopeCaptureTests). |
| `NopeViewfinder`, the sixth product (decision 183) | `Sources/NopeViewfinder/Viewfinder.swift`, `CameraPreviewView.swift`, DocC catalog | `Viewfinder(source:)`, `Viewfinder(source:placeholder:)`, `ViewfinderPlaceholder`, `CameraPreviewView`. `PreviewHost`, `PreviewHostView`, `SharedPreviewLayer`, `PreviewLayerView` are internal. Tests: `Tests/NopeViewfinderTests/ViewfinderTests.swift`. |
| `NopeWatchLink`, the seventh product (decision 199) | `Sources/NopeWatchLink/WatchConnectivitySession.swift`, `SystemWatchSession.swift`, `PhoneWatchSession.swift`, `WatchSessionLink.swift`, DocC catalog | Moved from `App/NopeApp/Watch/` and `App/NopeWatch/`. Tests: `Tests/NopeWatchLinkTests/WatchLinkTests.swift`. |
| The app's wiring | `App/NopeCamera.xcodeproj/project.pbxproj`, `App/NopeApp/NopeApp.swift`, `App/NopeCaptureExtension/NopeCaptureExtension.swift`, `App/NopeWatch/NopeWatchApp.swift`, `App/NopeApp/DebugTools/SimulatedViewfinderPlaceholder.swift` (new), `TagCheckScreen.swift`, `CameraProbe.swift` | The app links `NopeViewfinder` and `NopeWatchLink`, the Lock Screen camera `NopeViewfinder`, the watch app `NopeWatchLink`. The two membership exceptions (`Camera/CameraPreviewView.swift`, `Camera/MotionGravitySource.swift`) are removed. |
| Repository | `AGENTS.md`, `scripts/check-architecture.sh`, `scripts/test-check-architecture.sh`, `scripts/check-coverage.sh`, `scripts/coverage-exclusions.txt`, `scripts/affected-tests-rules.txt`, `docs/ARCHITECTURE.md`, `docs/TESTING.md` | As design 5.2 and 6.3. The signpost table in `docs/TESTING.md` is untouched (group SG). |

### 1.1 The app behaves as before

- **Viewfinder.** In Debug builds the app passes `SimulatedViewfinderPlaceholder` as the placeholder; it shows the same pictures in the same order as the old `#if DEBUG && !NOPE_CAPTURE_EXTENSION` block (the still, the target, the color, else the dark gray). Release builds and the Lock Screen camera use `Viewfinder(source:)`, whose placeholder is `Color(white: 0.12)`, the old value. `TagCheckScreen` (Debug only) kept the Debug placeholder, as before. The `NOPE_CAPTURE_EXTENSION` condition is no longer read by any moved file; it stays defined in the project.
- **Location and motion.** The same calls in the same order: `requestWhenInUseAuthorization()`, `CLLocationUpdate.liveUpdates()` started only when the stream is first read, the same status mapping and fix filtering, `CMMotionManager` at 1/20 s on a serial queue, stopped on that queue when the stream ends.
- **Watch link.** The package's messages are produced by the unchanged `WatchMessageCoding` and passed through as given; `WatchLinkTests` checks that the bytes the fake session carries are the bytes the coder produced, and compares them as JSON with the written-out 1.1.0 messages. The order and the errors are 1.1.0's too:
  - **The watch confirms first.** As in 1.1.0, the watch's empty confirmation of a phone update is sent on WatchConnectivity's queue, before the update reaches `WatchRemote` on the main actor. The order is decided in tested code, `IncomingMessage.deliver` (`WatchConnectivitySession.swift`), which `SystemWatchSession`'s delegate and the tests' fake session both call: a link with `confirmsPackageMessagesAtOnce` (the watch's end) gets an empty reply at once for every message that isn't an app's (`WatchAppMessages.isAppMessage`), unreadable ones included, as in 1.1.0. The phone's end replies with its answer, as before. An app's own message to the watch waits for its handler's reply. Tests: `theWatchConfirmsAnUpdateBeforeTheModelGetsIt` (the reply is sent before `deliver` returns, while the model still shows Connecting), `theConfirmationGoesBeforeTheUpdateOverTheLink` (order "reply", then "received"), `thePhoneRepliesAfterItAnswers`, `anAppMessageToTheWatchWaitsForItsHandler`.
  - **The watch throws WatchConnectivity's error.** The session's failure handler carries the system's error, and `WatchSessionLink.send` throws it unchanged, as 1.1.0 did. `notDelivered` is used only by `WatchAppMessages` (an app's message to an unreachable end, or one the system failed). Test: `aMessageNotDeliveredFailsBothWays` (the watch's send throws `WCError` with code `messageReplyTimedOut`, the error the fake reports). Where WatchConnectivity isn't supported (iPad), `SystemWatchSession` reports `WCError(.sessionNotSupported)`; only the phone's end runs there, and it returns `false` without throwing, as before.
- **Measured: JSONEncoder's key order is not fixed.** Encoding the same `WatchCommand` and `PhoneUpdate` values in three runs of one program (macOS, Xcode 27.3 toolchain, with `WatchMessages.swift` compiled in) gave `{"version":2,"body":…}` in some runs and `{"body":…,"version":2}` in others. So 1.1.0's bytes on the wire already vary in key order, and the tests compare parsed JSON with the written-out values, not byte strings. `WatchAppMessages`' error replies are written out as text, so their bytes are fixed.

### 1.2 Where the build differs from the design's wording

| Design | Built | Reason |
| --- | --- | --- |
| `WatchConnectivitySession` with no isolation | `@MainActor` protocol | Both links are main-actor classes; `SystemWatchSession` then hops each delegate callback to the main actor itself. |
| `WatchSessionEvents.sessionChanged()` synchronous | `async` | The watch's handler awaits `WatchRemote.reachabilityChanged(isReachable:)`; an async requirement lets tests await it instead of polling a task. |
| `WatchSessionEvents` with two requirements | Also `confirmsPackageMessagesAtOnce`, and the protocol is `Sendable` | Keeps 1.1.0's order: the system session reads the flag once at activation and confirms on its own queue. `Sendable` (its conformers are main-actor classes) lets the session's callbacks hold the link. |
| `send(_:reply:failure:)` with `failure: () -> Void` | `failure: (any Error) -> Void` | The watch's `send` throws the system's error, as 1.1.0 did. |
| `WatchAppMessages` with no initializer shown | `init(transport:)`, plus `reply(to:)` | Each link gives its transport (sent only while the other end is reachable) and routes arriving messages through `reply(to:)`; `nil` means "the package's message". |
| `CameraPreviewView: UIViewRepresentable` | `CameraPreviewView: View`, wrapping an internal `PreviewHost: UIViewRepresentable` | A public representable must make its `UIViewType` public; this keeps `PreviewHostView` internal, as the design asks. |
| `PreviewHostView` final | not final | The tests subclass it to set whether it is on screen (`isOnScreen`), since a `UIWindow` needs a window scene, which a package test has none of. |
| A reply without a `channel` key | `otherVersion(version)` | Design 5.6: an end without channels answers with the package's reply; the sender reports another version. |

## 2. The watch-link module check

The design's assumption (5.1) was confirmed with one build before any change, on the unchanged tree:

```
xcodebuild build -scheme NopeCapture -destination 'generic/platform=watchOS' \
  -derivedDataPath <scratch> CODE_SIGNING_ALLOWED=NO
```

Result: **BUILD FAILED**, for both watch architectures (`arm64_32`, `arm64`): `Sources/NopeCapture/PhotoKitLibrary.swift:3:8: error: Unable to resolve module dependency: 'Photos'` (also imported at `PhotoKitMapping.swift:3`). NopeCore built for watchOS in the same run. The watchOS 27.3 SDK has no Photos module, so the watch app can't link NopeCapture, and the Watch link is a module of its own, `NopeWatchLink`, which imports only NopeCore, Foundation and WatchConnectivity.

## 3. Files added to XD's list

- `Sources/NopeWatchLink/SystemWatchSession.swift`: `SystemWatchSession` in its own file (the design put it with the protocol), so the coverage exclusion names only system calls.
- `Sources/NopeCapture/NopeCapture.docc/NopeCapture.md`: the two new public types in its overview and topics.
- This note.

No file of another group was needed.

## 4. `Package.swift` (an integration file, changed on this branch)

Two products, two targets, two test targets, all with `strictSettings`:

```swift
.library(name: "NopeViewfinder", targets: ["NopeViewfinder"]),
.library(name: "NopeWatchLink", targets: ["NopeWatchLink"]),

.target(name: "NopeViewfinder", dependencies: ["NopeCore", "NopeCapture"], swiftSettings: strictSettings),
.target(name: "NopeWatchLink", dependencies: ["NopeCore"], swiftSettings: strictSettings),

.testTarget(
    name: "NopeViewfinderTests", dependencies: ["NopeViewfinder", "NopeCapture", "NopeCore"],
    swiftSettings: strictSettings),
.testTarget(
    name: "NopeWatchLinkTests", dependencies: ["NopeWatchLink", "NopeCore"], swiftSettings: strictSettings),
```

## 5. Hand-overs

### 5.1 To BS: the save destination's name

- **The type** is on this branch as design 4.1 has it (`Sources/NopeCore/PhotoFile.swift`): `SaveDestinationName.name` (the name alone, "Photos"), `.place` (the name as a place, "the Photos app"), `.photos`, `init(name:place:)`.
- **The `@Entry` line** for `Sources/NopeUI/CameraEnvironment.swift` (BS's file; not added here):

  ```swift
  @Entry public var saveDestinationName: SaveDestinationName = .photos
  ```

- **The 21 strings** (design 4.2; "name" is `SaveDestinationText.name(_:)`, "place" is `SaveDestinationText.place(_:)`):

  | # | File:line on `61f022f8` | Text today | Form |
  | --- | --- | --- | --- |
  | 1 | `ComparisonScreen.swift:641` | Saved to Photos. | name |
  | 2 | `PhotoDetailsSheet.swift:246` | Adding to Photos | name |
  | 3 | `PhotoDetailsGroups.swift:422` | In Photos | name |
  | 4 | `GuideView.swift:929` | Press the shutter or a volume button. Photos are saved to the Photos app. | place |
  | 5 | `PhotoViewer.swift:633` | Saved in Photos | name |
  | 6 | `PhotoViewer.swift:641` | … To see this one in full or share it, open the Photos app. When Sharing doesn't apply there. | place (and the app's name) |
  | 7 | `PhotoViewer.swift:650` | … To see this one in full, open the Photos app. | place (and the app's name) |
  | 8 | `PhotoViewer.swift:666` | … couldn't make a preview of this photo. The photo is saved in Photos. | name (and the app's name) |
  | 9 | `PhotoViewer.swift:674` | On the Lock Screen, … doesn't make previews. The photo is saved in Photos. | name (and the app's name) |
  | 10 | `ShareWithoutDetailsSummary.swift:158`, `ShareCopyViews.swift:406` (one entry) | … no longer holds this photo's file. Share it from Photos; When Sharing does not apply there. | name (and the app's name) |
  | 11 | `ShareWithoutDetailsSummary.swift:69` | The app or place you send it to keeps its own copy. The photo in Photos is not changed. | name |
  | 12 | `HonestyScreen.swift:168` | With Compare on, … Only your own photo goes to Photos. | name (and the app's name) |
  | 13 | `BracketControls.swift:841` | Kept by … until it closes, to group the frames here. Not written to the files; in Photos each frame is a separate photo. | name (and the app's name) |
  | 14 | `PhotoViewer.swift:737`, `CaptureFeedback.swift:759`, `PhotoDetailsSheet.swift:121` (one entry) | Open in Photos | name |
  | 15 | `CaptureFeedback.swift:1109` | Open Photos | name |
  | 16 | `CaptureFeedback.swift:1123` | Open Photos: second name (shows "Photos") | the resolved name; the entry is retired |
  | 17 | `CaptureFeedback.swift:827` | Last Photo Opens: Photos (shows "Photos") | the resolved name; the entry is retired |
  | 18 | `CaptureFeedback.swift:845`, `:1126` (one entry) | Opens the Photos app. | place |
  | 19 | `CaptureFeedback.swift:858` | Opens Photos when the camera is done. | name |
  | 20 | `CaptureFeedback.swift:306` | Photos Couldn't Be Opened | name |
  | 21 | `CaptureFeedback.swift:299` | Photos couldn't be opened. | name |

  The Debug notice gallery's two literals (`NoticeForms.swift:647`, `:659`) follow their sentences.

### 5.2 Lines applied at integration, not on this branch

`db-XD` builds on its own, so the lines that need XS's or BS's API are left out. The integration order is XS, then XD, then BS (design 6.4). Applied at integration, with the line numbers of this branch:

- **From XS, `App/NopeCamera.xcodeproj/project.pbxproj`:** the eight lines `INFOPLIST_KEY_CFBundleDisplayName = nope.;` (`:710`, `:734`, `:797`, `:817`, `:838`, `:856`, `:873`, `:896`) become `INFOPLIST_KEY_CFBundleDisplayName = "$(NOPE_DISPLAY_NAME)";`. `NOPE_DISPLAY_NAME` is defined in XS's `App/Brand/Brand.xcconfig`.
- **From XS, `App/NopeApp/NopeApp.swift`:** `:37` `NopeSettings(defaults: makeSettingsStore())` becomes `NopeSettings(store: UserDefaultsSettingsStore(makeSettingsStore()), configuration: .app)`; the saver's call at `:568` gains `metadataPolicy: NopeConfiguration.app.metadataPolicy`.
- **From XS, `App/NopeCaptureExtension/NopeCaptureExtension.swift`:** `:52` `NopeSettings(defaults: .standard)` becomes `NopeSettings(store: UserDefaultsSettingsStore(.standard), configuration: .app)`; the saver at `:165` gains the same `metadataPolicy:` argument.
- **From BS, `App/NopeApp/NopeApp.swift`:** `.environment(\.nopeBrand, .app)` on the window's root view (in the `WindowGroup` at `:129`) and on each Debug gallery's root (`LiveActivityGallery`, `NopeButtonGallery`, `NoticeGallery`); `:167` `CameraCommands(model: model)` becomes `CameraCommands(model: model, brand: .app)`.
- **From BS, `App/NopeCaptureExtension/NopeCaptureExtension.swift`:** `.environment(\.nopeBrand, .app)` on the scene's root.
- `App/NopeWatch/NopeWatchApp.swift`: nothing (design 6.4).

### 5.3 To integration

- `scripts/check-docs.sh` lists five modules. Adding `NopeViewfinder` and `NopeWatchLink` there regenerates `docs/api/` (an integration file), so both were left for integration: add them to `modules=(…)`, run `scripts/check-docs.sh <dd> --write`, and list the two new API files in `llms.txt`.
- `llms.txt` should list this note.
- From XS and BS, the `scripts/affected-tests-rules.txt` lines for their new files, if a new file matches no rule (design 6.4).

## 6. Coverage

- Gated: `NopeWatchLink` joins `scripts/check-coverage.sh`'s modules. The new logic in NopeCore, NopeCapture and NopeWatchLink is written to be covered 100% by the unit tests above; this is to be confirmed by the coverage gate when the tests run.
- Excluded, each with its reason in `scripts/coverage-exclusions.txt`, as the existing hardware adapters are: `Sources/NopeCapture/SystemLocation.swift` (the prompt needs a person, the updates a device's location services), `Sources/NopeCapture/SystemDeviceMotion.swift` (the Simulator has no motion sensors), `Sources/NopeWatchLink/SystemWatchSession.swift` (WatchConnectivity needs a paired iPhone and Apple Watch). Each holds only system calls; the decisions are in the tested files.
- `NopeViewfinder` is an interface module, outside the gate like `NopeUI`. Its tests still check the source choice and the shared layer's moves.
- Default arguments and convenience initializers that make the system adapters (`CoreLocationProvider()`, `MotionGravitySource()`, `PhoneWatchSession()`, `WatchSessionLink()`) are each called once by a test, so their lines in the gated files are covered.

## 7. Checks

| Command | Result |
| --- | --- |
| `xcodebuild build -scheme NopeCapture -destination 'generic/platform=watchOS' …` (before any change) | Failed on `import Photos`, as section 2 |
| `xcodebuild build-for-testing -scheme NopeKit-Package -destination 'generic/platform=iOS' -derivedDataPath <scratch> CODE_SIGNING_ALLOWED=NO` | Failed only in `NopeSigningTests`, which this branch doesn't touch: its tests use `SimulatorSoftwareKeyProvider` and `SimulatorSoftwareSigningKey`, which exist only under `#if targetEnvironment(simulator)` (`Sources/NopeSigning/SimulatorSoftwareSigningKey.swift:5`), so that test target can't build for a device. Every error of the run is in five files of `Tests/NopeSigningTests/`. |
| `xcodebuild build-for-testing -scheme NopeKit-Package -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch> CODE_SIGNING_ALLOWED=NO` (compile only; no Simulator booted) | **TEST BUILD SUCCEEDED**: every target and test target, NopeWatchLinkTests included |
| `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -configuration Debug -destination 'generic/platform=iOS' … CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED** (the app, the Lock Screen camera, the controls and the embedded watch app) |
| `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeWatch -configuration Debug -destination 'generic/platform=watchOS' … CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED** |
| `scripts/check-architecture.sh`, `scripts/test-check-architecture.sh` | Passed; 9 new cases, passing and failing, for CoreLocation and CoreMotion in NopeCapture, NopeViewfinder and NopeWatchLink |
| `scripts/test-check-coverage.sh` | Passed |
| `scripts/test-affected-tests.sh`, `python3 -I scripts/affected_tests.py check` | Passed (194 rules) |
| `scripts/check-security.sh`, `scripts/test-check-security.sh`, `scripts/check-no-ai.sh`, `scripts/check-localization.sh` | Passed |
| `scripts/check-repo.sh` | See the final line of this section |

Not run, by the task's rule (a Simulator run was in progress): the unit tests, the coverage gate, the UI tests and `scripts/run-all-tests.sh`. The affected-tests rules send `Sources/NopeViewfinder/*`, the moved motion files and `App/*.xcodeproj/*` to the whole UI suite, the location files to `CaptureSettings*` and `PhotoDetails*`, and `Sources/NopeWatchLink/*` to the watch tests.

`scripts/check-repo.sh` after this note was added: fails only because `llms.txt` doesn't list this note (`llms.txt` is an integration file and was not edited).
