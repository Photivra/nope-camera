# Group AB: About shows the build and its source commit (#203)

Branch `n110-AB`, from `int-1.1.0` at `875a409`. Plan: [1.1.0.md](../1.1.0.md), 3.67, 5.11 (row AB) and section 6 (#203); design: [release-1.1.md](../../design/release-1.1.md), section 42, strings 300 to 305.

No flag and no hidden switch. `-NopeSimulatedSourceCommit` (Debug builds only) simulates a build's recorded commit for the UI tests; it turns nothing on or off.

## What changed

- **`NopeCore/BuildInfo.swift` (new):** the version, build number and recorded source (`commit(hash, modified:)` or `notRecorded`) read from an Info.plist dictionary (`NopeSourceCommit`, `NopeSourceModified`). A commit is accepted only as exactly 40 lowercase hexadecimal characters; the short form (7 characters) and the address `https://github.com/Photivra/nope-camera/commit/<hash>` are built only from an accepted hash. `withSource(from:)` serves the Debug simulation. `AboutScreen.version(from:)` is gone; its test in `Tests/NopeUITests/NopeUITests.swift` is replaced by `versionTextNamesTheBuildNumber`.
- **`NopeUI/AboutScreen.swift`:** the `buildInfo` environment value (the app's Info.plist by default); the Version row reads string 300; Built from Commit under it: with a commit a link (one element, label string 301, the short hash spelled out as its value, the hint "Opens in your browser.", link trait, Voice Control name string 301) with the full hash under it as selectable monospaced text (one element, the hash spelled out as its label, no button trait); with uncommitted changes the value is string 302 and the link stays; without a commit plain text, string 303, no hash. The first section's footer is string 304, or 305 without a commit. `FeedbackMessage.swift` is unchanged.
- **Build settings and plists:** `NOPE_SOURCE_COMMIT` (empty) and `NOPE_SOURCE_MODIFIED` (`NO`) in `Config/Base.xcconfig`; the two keys in `App/NopeApp-Info.plist`, `App/NopeCaptureExtension/Info.plist`, `App/NopeControls/Info.plist` and the new `App/NopeWatch-Info.plist`. No build phase runs `git`; script sandboxing stays on. Checked on a build with the two settings on the command line: all four bundles carry the commit.
- **Scripts:** new `scripts/source-commit.sh` (prints the two settings from `git rev-parse HEAD` and `git status --porcelain`; untracked files that git doesn't ignore count as changes). `scripts/archive-app.sh` refuses a tree with uncommitted changes before `xcodebuild` runs, passes the two settings, and runs `scripts/check-archive.sh <archive> --commit <hash>`. `scripts/check-archive.sh` takes an optional `--commit <hash>` and fails when any `.app` or `.appex` in the archive has no commit, one that isn't 40 lowercase hexadecimal characters, `NopeSourceModified` other than `NO`, a commit that differs from another bundle's, or (with `--commit`) one that isn't the commit given. `scripts/export-and-upload.sh` still calls it without `--commit` (its job checks out `main`, not the archived commit): there the bundles must agree and be unmodified, and the output says no commit was compared.
- **Docs:** `docs/RELEASING.md` steps 4 and 5 (archive from Terminal with `$(scripts/source-commit.sh)`, check with `--commit "$(git rev-parse HEAD)"`; Product › Archive in Xcode records no commit and fails step 5) and the TestFlight job's description; `docs/TESTING.md`, the launch argument's row and the two script lines.

## Handed to the integrator

1. **String catalogs** (plan 5.1), keys as the code uses them:
   - `Sources/NopeUI/Resources/Localizable.xcstrings`: `%@ (build %@)` (string 300; the design writes `%1$@ (build %2$@)`), `Built from Commit` (301), `Not recorded` (303). Comments as in the code.
   - `Sources/NopeUI/Resources/Honesty.xcstrings`: `%@, with uncommitted changes` (302), `The source commit recorded when this build was made. It opens on GitHub in your browser. It is not proof that the app on your device matches that source.` (304), `This build did not record a source commit.` (305). "Opens in your browser." already exists.
2. **Settings search:** add "commit", "build" and "source" to the About entry's keywords (design 42, "at integration"); `SettingsSearch.swift` is not this group's.
3. **Files outside the plan's list, edited here because the feature needs them** (each a few lines):
   - `App/NopeCamera.xcodeproj/project.pbxproj`: `INFOPLIST_FILE = "NopeWatch-Info.plist"` in the watch target's Debug and Release, and a file reference for it beside `NopeApp-Info.plist`. The watch app's generated keys stay (checked in the built plist).
   - `.gitignore`: `c2pa-lib-work/`. The `testflight` and `build` workflows build the C2PA library there, untracked and not ignored, so without this line `scripts/archive-app.sh` would refuse the CI tree as modified.
   - `App/NopeApp/DebugTools/SimulatedAppStore.swift`: `SimulatedAppStore.Override` also applies `SimulatedBuildInfo.Override()`, as it applies `SimulatedMailOpen`, so `NopeApp.swift` needs no line.
   - `Tests/NopeUITests/NopeUITests.swift`: the old `version(from:)` test replaced (above).
   - `scripts/ui-test-shards.txt`: the eight new tests, at twice their local times, marked "e".
4. **Manual:** `about-and-licenses` gains two sentences (MW, after this group).
5. **Not verified here:** the `testflight` archive job with the new refusal (no CI run). If the runner leaves another untracked, unignored file in the tree before the archive step, the job stops with "uncommitted changes", which is the intended behavior; the fix would be an ignore line, not weakening the check.

## Tests

All on the iOS 27.2 Simulator, slot 6, each test once (no retry, no second run):

- `build-for-testing` of `NopeApp` (generic iOS Simulator): passes.
- Unit tests (`NopeKit-Package`, coverage on): 2,054 tests pass (`BuildInfoTests` 12 tests, 23 cases; `versionTextNamesTheBuildNumber`, `commitWithChangesNamesTheShortHash`); `scripts/check-coverage.sh`: 100% of lines and regions.
- `scripts/test-check-archive.sh`: 26 cases pass (17 new). `scripts/test-workflows.sh`: 72 pass (11 new: the source settings passed, the watch app's other commit refused, a changed, staged and untracked file each refused before `xcodebuild`, `source-commit.sh` on a clean tree and outside a repository).
- `check-architecture`, `check-security`, `check-localization`, `check-manual`, `ui-test-shards.sh check` for the new tests: pass. `check-repo`: fails only on `llms.txt` not listing the notes files, as before.
- UI tests, iPhone: the 8 new tests pass. `testBuiltFromCommitAtTheLargestTextSize` failed on the first run (the footer is out of view at that size; the test now scrolls to it) and passed after the fix. The 13 tests of `FeedbackUITests` and `RateOrReviewUITests` pass.
- UI tests, iPad: the 8 new tests and 9 of the 13 About tests pass. Four `FeedbackUITests` fail at the same line each (`sendFeedbackFooter`, the iPadOS variant of string 136), which exists only in the catalog at integration (group M's notes say the same); not caused by this group.
- Not run: the full shards, the watch tests, an archive or upload, the `testflight` workflow.

## Review

- `.gitignore`: `.DS_Store`, so Finder's file never makes a release tree count as changed on a Mac without that line in the person's own git settings.
- `scripts/archive-app.sh` lists the changed files after its refusal; `docs/RELEASING.md`, "If a run fails", explains that refusal and that the upload job's check (the one on `main`) refuses an archive of a ref from before #203.
- `scripts/test-workflows.sh`: 79 pass (7 new: the refusal names the file; the repository's `.gitignore` ignores what the `testflight` workflow writes before the archive step, and `.DS_Store`).
- Checked on Release builds without signing: the watch app's Info.plist before and after differs only by the two new keys; the app, both extensions and the watch app carry the commit passed, and `scripts/check-archive.sh --commit` reads all four.
