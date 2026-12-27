# Group EX of release 1.2.0: the example app (#206, part 5)

Plan: `docs/plans/1.2.0-developer-base.md` on `plan-1.2.0`, sections 5.6, 5.7, 6.6 and 7, decisions
185, 209 and 213. Built on branch `db-EX`, from `db-PK` at `9df13b0c`. This note is removed before
the release pull request.

## What was built

| Commit | What |
| --- | --- |
| `d65b4fe2` | `scripts/third_party_notices.py --output <folder> --app-name <name>`: writes `THIRD-PARTY-NOTICES.txt` and `C2PA-LIBRARY-LICENSES.txt` for another app, from the checked copies in `App/NopeUIResources/`, with that app's name in their opening sentence. Every license text and notice is kept as it is. It fails if the name isn't once in a file's first three lines, or if Photivra Nope Camera's name is left anywhere |
| `e012062c` | `Examples/ExampleCamera/`: the Xcode project, six Swift files, two String Catalogs, the `.cube` table, the icon, the privacy manifest and a two-test unit-test target |
| `1b9488ba` | The repository checks read `Examples/` (below) |
| `3c5ac14b` | The three screens for the guide: `docs/design/screens/example-camera.png`, `example-settings.png`, `example-about.png` |

### The example

- **Project.** `ExampleCamera.xcodeproj`, one iOS app target `ExampleCamera` (iOS 26, iPhone and
  iPad, Swift 6, warnings as errors) and one hosted unit-test target `ExampleCameraTests`; one
  shared scheme. The package by local path (`../..`), products `NopeCore`, `NopeCapture`,
  `NopeDevelop`, `NopeSigning`, `NopeViewfinder`. Synchronized folders, so a file added to a folder
  joins its target. Automatic signing with no team: it builds with `CODE_SIGNING_ALLOWED=NO`. The
  project's `Package.resolved` is a copy of the root one.
- **Brand.** "Example Camera", `org.example.camera`, version 1.0. The icon is drawn from scratch
  (a rounded rectangle, a rectangle and two circles on a plain field), with no letterforms and no
  Photivra asset.
- **Files** (Swift, 551 lines with doc comments; the plan said about 450):
  - `ExampleCameraApp.swift`: the wiring. `NopeSettings` on the store the launch arguments
    choose; `CameraModel` on `AVFoundationCaptureBackend`, or on `SimulatedCaptureBackend` (a
    wide RAW lens and a front lens without RAW) in the Simulator; `PhotoSaver` with
    `RAWDeveloper`, `ContentCredentialsSigner` (`platformKeyProvider()`), `ImageIOReadBack` and
    the folder destination; `LocationTagging` on `CoreLocationProvider`; the save settings and
    location tasks as the app does them; a `TabView` of the three screens. Debug only:
    `-ExampleCameraStartTab settings|about` opens on that screen (used for the screenshots).
  - `ExampleConfiguration.swift`: every value written out: `NopeBrand`, `DriveOptions`,
    `TimingOptions`, the whole `NopeConfiguration` (`.documented`, full auto, no processing for
    copies, Bayer RAW where available, no DNG preview), the factory settings (every setting at
    the package's built-in value except the formats: HEIF only), the settings store choice and
    the viewfinder's table.
  - `FolderLibrary.swift`: a `PhotoLibrary` that writes each file into `Documents/Photos` with
    complete file protection and without overwriting; `CaptureError.saveFailed` on any failure.
  - `CameraView.swift`, `SettingsView.swift`, `AboutView.swift`: the three screens.
  - `Warm.cube`: a 2 × 2 × 2 table written for the example (blue lowered to 0.9).
- **No** Honesty, Help, themes, extension, watch app, intents, network, AI framework, `print` or
  new dependency.

## Stable-tier fit

Everything the example uses is in the stable tier: it imports the five products plainly, and
`check-architecture.sh` now fails on `@_spi(` or on `@testable import` of a package module in
any file under `Examples/` (its tests may use `@testable import ExampleCamera`). Nothing went back
to PK. Two notes for PK and DG:

- **`CameraModel.canChangeLens` is not promised** (`@_spi`), but `docs/BUILDING-AN-INTERFACE.md`
  tells an interface to enable its lens controls only when it is true. The example disables the
  lens picker while `lensChangeBlocker` (stable) is set instead. Either the guide names
  `lensChangeBlocker`, or `canChangeLens` goes back to the stable tier.
- The same guide says to enable the shutter with `canPressShutter` for drive modes; the example
  does that.

## Checks

| Check | Change | Cases added |
| --- | --- | --- |
| `check-architecture.sh` | `Examples/` held to the stable tier; the early exit counts `Examples/` | 7 (3 pass, 4 fail) |
| `check-no-ai.sh` | the app scope reads `Examples/`; label | 2 (pass, fail) |
| `check-brand.sh` | the source mode reads `Examples/` when it exists | 3 (pass, 2 fail) |
| `check-security.sh` | already read `Examples/` in the app scope (everything outside the package); comment and label say so | 4 (app pass, 2 app fail, package skips) |
| `check-repo.sh` | the example's notices can be made (`--output`); the UserDefaults rule reads `Examples/**/*Tests/` | 3 (2 fail, 1 pass) |
| `check-localization.sh`, `check-package-api.sh` | no change needed (the localization check reads every catalog) | — |

On this branch's final commit: `check-repo`, `check-architecture`, `check-security`,
`check-no-ai`, `check-brand`, `check-localization`, `check-package-api` and the tests
`test-check-repo`, `test-check-architecture`, `test-check-security`, `test-check-no-ai`,
`test-check-brand`, `test-check-localization`, `test-check-package-api`, `test-run-all-tests`,
`test-workflows`, `test-ci-scope`: pass. A `print` added to an example file made
`check-security.sh --scope app` fail, so the scope does read it.

### The brand check on the products: fails

`scripts/check-brand.sh --products <ExampleCamera.app>` fails on one file:
`Frameworks/C2PAC.framework/Info.plist`, whose `CFBundleIdentifier` is `com.photivra.nope.C2PAC`.
It is set by `scripts/build-c2pa-lib.sh` (line 80) and is part of the published `C2PAC`
release asset, so every app built on the package ships it. Nothing else in the product names
Photivra (the notices carry the example's name). Fixing it means a new `C2PAC` build with a
neutral identifier, a new release asset and a new checksum in `Package.swift`: a package change
outside this group, and a published asset, so it is left for the maintainer. The check was not
loosened. Until then the `example-app` CI job's brand step fails.

## Build, tests and launch

- `xcodebuild build -project Examples/ExampleCamera/ExampleCamera.xcodeproj -scheme
  ExampleCamera -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO -derivedDataPath
  <folder>`: **BUILD SUCCEEDED** (Xcode 27.3).
- Unit tests on "b9 iPhone 18 Pro" (iOS 27.3), `xcodebuild test ... -destination
  'id=<udid>' CODE_SIGNING_ALLOWED=NO`: 2 tests passed (the in-memory store behind the launch
  argument; the folder destination writes each file with its extension, and fails when its
  folder can't be made).
- One launch on the same Simulator (`simctl install`, `simctl launch` with
  `-ExampleCameraInMemorySettings` and the start tab): the three screens showed as designed. The
  Simulator has no camera, so the viewfinder is the plain placeholder; a photo was not taken.

## For integration: the CI job

Not wired here (plan 7: a job in `build.yml`, its scope rule for `Examples/`, a step in
`scripts/run-all-tests.sh` and the required check name in the release pull request). The job's
commands, from the repository root:

```
xcodebuild build -project Examples/ExampleCamera/ExampleCamera.xcodeproj -scheme ExampleCamera \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO -derivedDataPath "$RUNNER_TEMP/ex"
scripts/check-brand.sh --products "$RUNNER_TEMP/ex/Build/Products/Debug-iphoneos/ExampleCamera.app"
```

The build runs `python3 -I scripts/third_party_notices.py` in a sandboxed script phase, which
reads only the script and the two notice files.

## What is left

- The `C2PAC` bundle identifier (above), before the `example-app` job can pass.
- `docs/design/README.md` counts the screens in `docs/design/screens/`; the `example-` set should
  join its list of sets left out of the counts, at integration.
- **Two catalogs, not one:** the permission prompts and the Home Screen name are in
  `InfoPlist.xcstrings`, as AGENTS.md asks of every app catalog.
- The license line on About is a placeholder until decision 186: "License: to be written;
  awaiting legal review." (US spelling, as the repository uses.)
- The guide (group DG) takes its samples from these sources and its figures from the three
  screens.
- The example has no UI test (decision 185 (a)) and is outside the coverage gate.

## The maintainer's approval of the text (2026-12-21)

The example's on-screen text is approved as written: the 47 strings of `Localizable.xcstrings`, the Home Screen name and the two permission prompts of `InfoPlist.xcstrings`. The license line stays a placeholder until the legal review (decision 186).
