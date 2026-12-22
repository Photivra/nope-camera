# Group PK of release 1.2.0: the package's stable tier (#202)

Plan: `docs/plans/1.2.0-developer-base.md` on `plan-1.2.0`, sections 3.1, 5.1, 5.5, 6.6, 6.7 and 7,
decisions 175 to 177, 184 and 196 (as changed by decision 209). Built on branch `db-PK`, from
`int-1.2.0` at `645740e3`, after groups UM, UD, UL and LT. Marks only: no behavior, no string and
no signing setting changed. This note is removed before the release pull request.

## What was built

| Commit | What |
| --- | --- |
| `ed983e0e` | `@_spi(NopeInternals)` on 20 NopeCore declarations, 21 `CameraModel` members and one `PhotoSaver` member; `@_spi(NopeInternals) import` in the package's modules, tests and the app's `DebugTools/` files that use them |
| `06e9e7a0` | "Stability: stable since 1.2." in the doc comment of each of the 361 stable top-level declarations |
| `ad630eb3` | `scripts/check-architecture.sh`: no `@_spi(` and no `@testable import` in a non-test target of `App/` (decision 196); imports with an argument-taking attribute are read by the module check; cases in `scripts/test-check-architecture.sh` |
| `da97cf52` | `scripts/check-package-api.sh`, its baseline `scripts/package-api-baseline.txt` and `scripts/test-check-package-api.sh`; `scripts/docs_tool.py` marks not-promised entries and lists conformances in `docs/api/`; one step in `repo-checks.yml` |
| `184c46cf` | `Tools/PackageConsumer/`: an outside project with the six products, plain imports only |
| (docs) | `docs/PACKAGE.md`, with the table of each setting's built-in value; this note; two lines in `llms.txt` |

## How the tier was measured

The method of spike S2, from the other side: start from the most that could be not promised, and
let the compiler put back what is needed.

1. **Candidates.** From the symbol graphs of `scripts/check-docs.sh`'s DocC build: every public
   top-level declaration of NopeCore that no Swift file of a non-test target of `App/` (outside
   `DebugTools/`) names, that is not a protocol, and that the plan does not name for the stable
   tier (5.1, and LT's note for the color table types); the public members of `CameraModel` and
   `PhotoSaver` that the app doesn't name, outside the 14 the guide names and `PhotoSaver.init`;
   in NopeCapture, the three types public only for NopeViewfinder (`PreviewFrame`,
   `PreviewFrameHandler`, `CaptureSessionPreviewSource`); in NopeWatchLink, the three the app
   doesn't name. 104 top-level declarations and 25 members.
2. **The package's own signatures.** Each candidate marked `@_spi(NopeInternals)`, then
   `swift build` for the iOS triple. A candidate in a stable declaration's signature or default
   value ("cannot use … here; it is SPI") went back to the stable tier, until the package built.
   The other modules got `@_spi(NopeInternals) import` where they use what is left.
3. **The app.** `xcodebuild build-for-testing` of the `NopeApp` scheme (the app, the Lock Screen
   camera, the controls, the watch app, `NopeUI`), Debug and Release, and of the `NopeUI` scheme.
   A candidate the app needed would go back to the stable tier; none was needed. Two `DebugTools/`
   files import the not-promised tier, as decision 196 allows.
4. **The tests.** The package's test files that use the tier got `@_spi(NopeInternals)`
   imports. The app's unit tests use none of it and are unchanged. `@testable import` does not reach an
   `@_spi` declaration (measured: "is inaccessible due to '@_spi' protection level"), so the test
   files need the attribute too.

## Counts

| | Stable | Not promised |
| --- | --- | --- |
| NopeCore, top-level | 327 | 20 |
| `CameraModel` and `PhotoSaver` members | the rest | 21 + 1 |
| NopeCapture, NopeDevelop, NopeSigning, NopeViewfinder, NopeWatchLink, top-level | 11, 7, 8, 3, 5 | 0 |
| `docs/api/` entries | 5,378 entries and conformances, plus 8 product and platform lines: 5,386 baseline items | 201 entries |

The 20 NopeCore declarations: `BurstPreviewSize`, `CaptureDimming`, `CopyImageAccount`,
`CopyImageData`, `DNGPreviewRules`, `HardwareButtonPhase`, `HEIFLayout`, `LevelTracker`,
`LiveUpdateRate`, `MetadataVerifier`, `MetadataViolation`, `PhotoSizeEstimate`, `PreviewRateRule`,
`RateLimiter`, `SaveBufferPolicy`, `SeriesGuard`, `SeriesStop`, `SimulatedPreviewSource`,
`WatchCommandServer`, `WatchRetrySchedule`. They are S2's 18 left over, the same names, plus two.

## Tier calls

- **`DNGPreviewRules` and `WatchCommandServer` are not promised.** S2 counted both among the app
  targets' 25 types. After XD and UD the app's non-test targets no longer use them: only
  `DebugTools/SimulatedSaving.swift` and `DebugTools/SimulatedWatchBurst.swift` do, and the Watch
  link's server is now NopeWatchLink's. By "its size is what the app uses" they leave the tier.
- **Three `CameraModel` stored properties stay stable although the app doesn't use them:**
  `isLightMeterOpen`, `isWatchInUse` and `previewRate`. `@_spi` on a stored property of an
  `@Observable` class fails to compile: the macro copies the attribute onto its private backing
  storage ("private property cannot be declared '@_spi'"; measured with Xcode 27.3). They could
  leave the tier only by a change to the declarations, which PK does not make.
- **Kept stable by the compiler** (a stable signature or default value needs them): 83 of the 104
  top-level candidates (and `WatchAppMessages`, put back by hand because 5.1 names it), among them `AssistantGateOutcome`, `NeutralFileName` (a default argument),
  `WatchAppChannel`, the three NopeCapture types (`CameraPreviewView.init(source:)` takes a
  `CaptureSessionPreviewSource`) and the three NopeWatchLink types (the default argument of both
  ends' initializers).
- **Named by the plan and kept stable whatever the app uses:** every NopeCore protocol (the
  capability protocols), `SimulatedCaptureBackend`, `InMemorySettingsStore` (the example app's
  settings store, 5.7), `SettingsStoring`, `NopeBrand`, `NopeConfiguration`, `MetadataPolicy`,
  `AppearanceIdentifier`, `NopeRGB`, `WatchAppMessages`, and LT's and UL's inputs:
  `ColorLookupTable`, `OneDimensionalColorLookupTable`, `CubeFile`, `ColorLookupTableError`,
  `ToneCurve`, `ProfileName`, `DNGLookTableSize`, `LookInputError`, `CopyLook`, `CopyRendering`,
  `PerCopyPhotoDeveloping`, `DriveOptions`, `TimingOptions`.
- **Granularity.** As in S2, members were tried one by one only for `CameraModel` and
  `PhotoSaver`. Every other stable type keeps all its public members stable. The five smaller
  modules' public types are all stable, as 5.1 says for NopeCapture, NopeDevelop and NopeSigning
  ("every public type's initializer and protocol conformance") and for NopeViewfinder's views and
  NopeWatchLink's two ends. Their other public members are stable with them; 5.1 doesn't settle
  whether only initializers and conformances were meant.

## The API check

- **Tool: the second way of spike S1.** `swift package diagnose-api-breaking-changes` works with
  the iOS triple, but it builds the package twice and needs the network for the Apple packages and
  `C2PAC`; `repo-checks` runs on Ubuntu in seconds with no build. So the check reads the stable
  tier from `docs/api/`, which `check-docs.sh` generates from the code and CI compares with it.
  `docs_tool.py` now writes "(SPI, not promised)" after the access level of an `@_spi` entry (the
  symbol graph's `spi` flag, which members of an `@_spi` type carry too) and a "Conforms to:" line
  for each type, so the check covers conformances. The products and platforms come from
  `Package.swift`.
- **It fails on any difference.** 5.5 drafts "fails when the stable tier differs and the change
  log has no line under 'For developers'". `CHANGELOG.md` is a shared file and its 1.2.0 entry is
  written at integration, so the check fails on any difference and the message says to record the
  baseline with `--write` and add the changelog line. Checking the changelog line in the script
  is left for the integration, if wanted.
- **Cases** (`scripts/test-check-package-api.sh`, 15): the baseline matches; a removed stable
  function; a changed declaration; a removed conformance; an added function, before and after
  `--write`; a stable function moved to the not-promised tier; a removed or changed not-promised
  entry and a changed internal one (pass); a changed doc comment (pass); a raised platform; a
  removed product; no baseline; no export.

## Checks run

All on this branch's final commit, on this Mac (Xcode 27.3, Swift 6.4.4):

- `scripts/check-repo.sh`, `check-architecture.sh` and its test (89 cases),
  `check-security.sh`, `check-no-ai.sh`, `check-manual.sh`, `check-brand.sh` and its test,
  `check-package-api.sh` and its test, `test-run-all-tests.sh`, `test-workflows.sh`: pass.
- `scripts/check-docs.sh <dd> --write`, then `check-docs.sh <dd>`: pass, 100% documentation
  coverage.
- `Tools/PackageConsumer`: `BUILD SUCCEEDED` for `generic/platform=iOS`.
- Builds: `NopeApp` (`build-for-testing`, Debug and Release, with the watch app and the
  extensions), `NopeUI`, and the package's test targets.
- Unit tests and the coverage gate: see "Test results" below (the gate failed by one region).

## Test results

On the Simulator "b9 iPhone 18 Pro" (iOS 27.3), with code coverage:

- **The package** (`NopeKit-Package`): 2,584 tests in six test targets passed (2,117 + 260 + 97 +
  69 + 21 + 20), with the two known issues the test helpers record on purpose
  (`ShortcutLimitTests`, `WaitUntilTests`).
- **The app's unit tests** (`NopeUI` scheme): 691 tests passed.
- **The coverage gate** (`scripts/check-coverage.sh <pkg> --app <app>`): **failed by one region.**
  NopeCore, NopeCapture, NopeSigning and NopeWatchLink are at 100% of lines and regions; NopeDevelop
  is at 1,212/1,212 lines and 695/696 regions: the `: nil` arm of the ternary at
  `Sources/NopeDevelop/DNGDetailFreeWriter.swift:496`. `App/NopeUI/Logic` (179/179 lines, 84/84
  regions) and `App/NopeUI/Configs` (88/88, 17/17) pass when the gate's app half is run on its own
  (the script stops at the first failure).
  - **Why, measured:** the test that takes that arm,
    `DNGDetailFreeWriterTests.aValueWithARuleThatIsntTextIsReplacedByTheRulesText`, ran and passed,
    and its own lines count 1. In `llvm-cov export` the arm has no counter of its own: it is the
    enclosing region's count (5,473) minus the other arm's (5,473), so one increment of the
    enclosing counter was lost. The file and the test are unchanged by this group except for an
    import line, and group UD's run measured 100% with the same code. **Assumption:** the loss is a
    race between Swift Testing's parallel tests on the non-atomic coverage counters; it was not
    reproduced.
  - **Not rerun**, by the rule against rerunning until green. A test cannot fix a lost counter
    update; the gate's robustness (for example running the NopeDevelop tests serially under
    coverage) is for the maintainer to decide.

## What is left

- **The `package-consumer` CI job** (plan 7): a new job in `build.yml`, with a scope rule
  (`ci-scope-rules.txt`), a step in `scripts/run-all-tests.sh` (its test requires a step for every
  CI job) and a new required check name in the release pull request. That is more than adding a
  step, so it is not wired here. The command is in `docs/PACKAGE.md`.
- **The example app** (group EX) may use only the stable tier; what it lacks comes back here.
- **The licence paragraph** of `docs/PACKAGE.md` waits for decision 186.
- **`THIRD_PARTY.md`** needed no change: the consumer adds no dependency.
- **`docs/TESTING.md`** lists the repository checks by hand (line 121 names the architecture
  check); the API check could join that list at integration.
- **watchOS** is not checked by the API check's tool path; the tier is the same source on both
  platforms (**assumption**, as in S1).

## UI tests

Nothing here can change what a UI test sees: the changes are access attributes, import attributes,
doc comments, scripts and documents. The app's sources changed only in two `DebugTools/` import
lines. The UI test bundles were built (`build-for-testing`) and not run.

## The coverage gate, measured again (2026-12-20)

The first run was one region short in `DNGDetailFreeWriter.swift:496`, code this group did not change. That run left out the flag `docs/TESTING.md` gives for coverage runs, `-Xllvm -instrprof-atomic-counter-update-all`, without which parallel tests can lose counter updates. With the documented commands on the same commit and Simulator: the package's tests (2,117 in the main bundle, the 2 known issues the helpers record on purpose) and the app's unit tests passed, and `scripts/check-coverage.sh` passed at 100% of lines and regions in every module, `App/NopeUI/Logic` and `App/NopeUI/Configs`.

No UI test was run: the group changes access attributes, comments, scripts and documents, and no code that runs. The UI test bundles compile. The whole UI suite runs on the release's final commit.

## The five smaller modules, narrowed to the plan (2026-12-21)

Built on branch `db-PK2`, from `db-MN` at `f3154815`.

**The decision.** The maintainer's decision of 2026-12-21, "Narrow to the plan", settles the
question left open under "Granularity" above. In NopeCapture, NopeDevelop, NopeSigning,
NopeViewfinder and NopeWatchLink the stable tier keeps only each public type (and
`platformKeyProvider()`, which the app calls), its initializers, its protocol conformances and the
members those conformances require, the members that Photivra Nope Camera's non-test targets,
`Examples/ExampleCamera` or `Tools/PackageConsumer` call (decision 196), and the items plan 5.1
names (`ClaimGenerator.init(name:version:)`, `CoreLocationProvider`, `MotionGravitySource`,
NopeViewfinder's views, NopeWatchLink's two ends and `WatchAppMessages`). Every other public
member is marked `@_spi(NopeInternals)`; top-level declarations keep their "Stability: stable
since 1.2." line, and members never had one. NopeCore is unchanged. No behavior changed.

**Method.** Every public member that is neither an initializer nor a protocol witness was marked,
then the package with its tests (`build-for-testing` of `NopeKit-Package`), the `NopeApp` scheme
(`build-for-testing`, Debug, with the extensions, the watch app and `NopeUI`; and a Release build
for `generic/platform=iOS`), `Examples/ExampleCamera` and `Tools/PackageConsumer` (both for
`generic/platform=iOS`) were built, and what they needed went back to the stable tier.
NopeViewfinder (`CameraPreviewView.swift`, `ColorTableMode.swift`), 11 package test files and
`App/NopeApp/DebugTools/ContainerScan.swift` got `@_spi(NopeInternals) import NopeCapture`,
`NopeDevelop` or `NopeSigning` where they use the moved members.

**Counts** (from `scripts/package-api-baseline.txt`: types are top-level declarations and the
outside types a module extends; members are every other entry; conformances are "Conforms to"
items):

| Module | Before: types / members / conformances | After |
| --- | --- | --- |
| NopeCapture | 14 / 64 / 41 | 14 / 48 / 41 |
| NopeDevelop | 7 / 30 / 26 | 7 / 19 / 26 |
| NopeSigning | 9 / 16 / 21 | 9 / 12 / 21 |
| NopeViewfinder | 5 / 12 / 6 | 5 / 12 / 6 |
| NopeWatchLink | 5 / 37 / 21 | 5 / 37 / 21 |

31 members moved (16, 11, 4, 0, 0; listed in `docs/PACKAGE.md`), and the baseline went from 5,386
to 5,355 items. `docs/api/` has 232 not-promised entries (201 before).

**Stayed stable because the apps use them** (each confirmed by a build failure when marked):

- `TemporaryFiles.sweep()`: the app and the Lock Screen camera at launch.
- `WatchSessionLink.connect(to:)`: the watch app.
- `PhoneWatchSession.activate()`, `burstGuard` and `serve(model:inbox:)`: the app. The build
  stopped at `activate()`; `burstGuard` and `serve(model:inbox:)` are named on the lines after it
  in `App/NopeApp/NopeApp.swift` (322, 338, 340) and were put back without a separate failing
  build, then the build passed.
- `View.viewfinderColorTable(_:)`, `MotionGravitySource.init(updateInterval:)`,
  `ImageIOThumbnailer.init(maximumPixelSize:)` and the other initializers the three apps call are
  initializers or views, stable by the rule.

**Stayed stable for another reason:**

- `TemporaryFiles.app`: the default value of the stable `ShareStaging.init(files:)` ("static
  property 'app' cannot be used in a default argument value because it is SPI").
- `PhoneWatchSession.appMessages` and `WatchSessionLink.appMessages`: no app target uses them, but
  they are the only way to reach `WatchAppMessages`, which plan 5.1 names with the two ends, and
  the NopeWatchLink article tells an app to register its messages there. **A call for the
  maintainer:** if 5.1's `WatchAppMessages` was not meant to reach outside apps, both can move.
- The members `WCSessionDelegate` declares optional (`session(_:didReceiveMessageData:replyHandler:)`,
  `sessionReachabilityDidChange(_:)`) are kept with the required ones, as members the conformance
  declares.

**Couldn't move:** none. No member of these modules is a stored property of an `@Observable`
type, so the limit PK hit with `CameraModel` didn't apply. `@_spi` on enum cases compiles; the
cases of `TemporaryFiles.Folder` and `PhotoSigningError` moved, while both types, their
conformances (`CaseIterable`, `RawRepresentable`, `Error`, `Equatable`, `Hashable`) and the
synthesized members stay stable. **A call for the maintainer:** an outside app that switches over
`PhotoSigningError` now needs a `default` arm or the SPI import.

**Docs.** `docs/PACKAGE.md` describes the narrower rule and lists the 31 members. The NopeCapture
DocC article named `CaptureSessionPreviewSource/connect(_:)`; it now names the preview source.
`docs/BUILDING-YOUR-OWN-CAMERA.md`, `docs/BUILDING-AN-INTERFACE.md` and the other articles name
none of the moved members (`ClaimGenerator(name:version:)` is an initializer).

**Checks run**, on this branch's final code, on this Mac (Xcode 27.3):

- `scripts/check-repo.sh`, `check-architecture.sh` and its test (96 cases), `check-security.sh`,
  `check-no-ai.sh`, `check-brand.sh` and its test, `check-package-api.sh` and its test (15 cases),
  `check-manual.sh`: pass.
- `scripts/check-docs.sh <dd> --write`, then `check-docs.sh <dd>`: pass, 100% documentation
  coverage, `docs/api/` matches the code.
- Builds: `NopeApp` (`build-for-testing`, Debug; and Release for `generic/platform=iOS`),
  `Examples/ExampleCamera` and `Tools/PackageConsumer` for `generic/platform=iOS`, plain imports
  only.
- Unit tests with coverage and `-Xllvm -instrprof-atomic-counter-update-all`, on the Simulator
  "b9 iPhone 18 Pro": the package's 2,584 tests (2,117 + 260 + 97 + 69 + 21 + 20) passed, with the
  two known issues the helpers record on purpose; the app's 691 unit tests passed.
  `scripts/check-coverage.sh` passed at 100% of lines and regions in every module,
  `App/NopeUI/Logic` and `App/NopeUI/Configs`.
- No UI test was run: the change is access attributes, import attributes and documents.
