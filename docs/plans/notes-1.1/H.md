# Group H: Lock Screen settings copy (#134)

Branch `n110-H`, from `int-1.1.0` at `69d2a0b`. Plan: [1.1.0.md](../1.1.0.md), 3.11, 4.5 (row R8), 5.4 (row H), 5.9, 5.10 and section 6 (#134); design: [release-1.1.md](../../design/release-1.1.md), sections 9 and 40, strings 111 to 113 and 191 to 193 (39.1). Owner decisions 42 (a) and 43 (a). With no research phase (5.10, design 40), the read-back is built and the notice's states are those of 9.3; a hand-off that can't be read back shows nothing.

No flag and no hidden switch. `-NopeSimulatedHandOff` (Debug builds only) simulates the system's hand-off for the UI tests; it turns nothing on or off.

## What changed

### `NopeCore`

- New `LockScreenCopyStatus.swift`:
  - `LockScreenCopyHandOff` (`@MainActor` protocol): `send(_:)` and `readBack()`, the boundary to the system's app context.
  - `LockScreenCopyOutcome.handOver(_:using:)`: makes the copy, refuses one over the limit (decision 43: nothing sent, not even in part), hands it over, reads it back and compares. Outcomes: `confirmed`, `unconfirmed` (sent without an error, read-back threw: the R8 fallback, which shows nothing), `notReceived(cause)` with `handOffFailed`, `tooLarge`, `readBackDiffers`, `noUsableCopy` (H2, below).
  - `LockScreenCopyStatus` (`@Observable`): `state` (`current`, `sentUnconfirmed`, `notReceived(cause)`), `isChecking`, `isTryingAgain`, `announcement` (`received`, string 113; `stillNotReceived`, string 193, once per Try Again that fails), `showsNotice`. `settingsDidChange()`, `returnedToForeground()`, `tryAgain()`. Hand-offs run one at a time: a newer one waits for the one still running, then sends the settings as they are, and only the newest decides; one replaced before it began sends nothing (so an older copy can't arrive after a newer one was read back). The state changes only when a hand-off has finished, so no notice flashes up on a change; a failed or oversized hand-off is never reported as current.
  - `NopeSettings.applyLockScreenCopy(_:)`: the Lock Screen camera applies its copy, or with none or an unreadable one the first-launch settings (every optional detail removed, signing off). Fail closed: no older value stays.
  - `LockScreenSettingsCopy`: the app context's encoding (see "Size" below).
- `NopeSettingsSnapshot.swift`: unchanged. The snapshot still copies every settings key, so G's and F's new values need no edit there.

### App

- `App/Shared/SharedSettings.swift`: `SystemLockScreenCopyHandOff` (writes and reads `OpenCameraIntent`'s app context). `publishToLockScreenCamera(_:)`, which the Night Mode control calls, now goes through `LockScreenCopyOutcome.handOver` and logs a fixed sentence when the copy isn't confirmed; the app confirms a control's change the next time it is in the foreground.
- `App/Shared/OpenCameraIntent.swift`: `AppContext` is `LockScreenSettingsCopy`; documentation.
- `App/NopeApp/NopeApp.swift`: `lockScreenCopy` (a `LockScreenCopyStatus`, or the simulated one); `settingsDidChange()` calls `lockScreenCopy.settingsDidChange()`; on return to the foreground without a reloaded change, `returnedToForeground()`; the status goes into the environment (`lockScreenCopyStatus`), `nil` in the simulated Lock Screen camera. With `-NopeSimulatedHandOff`, the settings sync is created with a signal heard only in the process, so a UI test's changes run the hand-off. The app also hands off when it becomes active at launch (the foreground retry), so a copy that failed while the app was closed shows the notice the first time Settings opens.
- `App/NopeCaptureExtension/NopeCaptureExtension.swift`: `settings.applyLockScreenCopy(try? await OpenCameraIntent.appContext?.snapshot)`.
- `App/NopeControls/NightModeControl.swift`: documentation only.
- New `App/NopeApp/DebugTools/SimulatedHandOff.swift`: `succeeds`, `fails`, `failsOnce`, `tooLarge`, `differs`, `empty`, `slow` (design 9.5). `slow` differs from 9.5 in one point: its first hand-off fails at once, so the notice is there to show "Trying…" on Try Again, whose hand-off then takes three seconds and succeeds.

### `NopeUI`

- New `LockScreenCopyNotice.swift`: the `lockScreenCopyStatus` environment value; `LockScreenCopyText` (strings 111, 112, 113, 191, 192, 193, and the VoiceOver label "Warning. " + the sentence); `LockScreenCopyNotice` (triangle in the warning color, the sentence in the primary text color, Try Again as the capsule button 44 points high, the warning outline; at most half the page under the bar, the sentence at its measured height and scrolling inside it when it needs more (not `ViewThatFits`, which cut the second line by two points), the button always in view; "Trying…" with the small progress ring while Try Again runs, disabled); `LockScreenCopyNoticeInset` (the notice above each page, under the bar, the page scrolling below it, fades, at once with Reduce Motion; not an inset or bar over the page, where rows scrolled under the notice took the hit test and Try Again was not reachable); `LockScreenCopyAnnouncements` (on the Settings stack: the notice once when it appears at low priority, 113 and 193 once).
- `SettingsScreen.swift`: three short lines, all the same feature: `.lockScreenCopyNotice()` on the list and search results and on each pushed page, and `.lockScreenCopyAnnouncements()` on the stack. The plan's "one modifier, one inset on the navigation stack" could not be one call: anything outside the `NavigationStack` sits above the bar, not under it as 9.3 asks. No page's own file is edited.
- Strings: 111, 112, 113 and 193 in `Sources/NopeUI/Resources/Honesty.xcstrings`; 191, 192, Try Again (its own key, "Lock Screen copy: Try Again") and the VoiceOver label in `Localizable.xcstrings`. String 114 and string 120 are not in the build (design 40; 120 is never in 1.1.0).

## Size

The plan's size test (3.11) found the copy over half the limit: every setting at its longest value, with photo sizes for four lenses under identifiers as long as AVFoundation's, encoded to about 2,540 bytes, over the 2,048 the test allows (and about 2,020 without photo sizes, before F's and G's keys). The test now fails the build as the plan says, so the copy is compressed for the app context: `LockScreenSettingsCopy` holds the same snapshot, its values compressed with zlib (Foundation's `NSData.compressed(using:)`), about 1,280 bytes for the same copy. Foundation's zlib form is a bare deflate stream with no checksum, and a damaged one can still decompress to a property list with other values, so the copy also carries the values' length and a checksum (64-bit FNV-1a, in `NopeCore`, no new dependency); a copy that doesn't match is unreadable and the Lock Screen camera uses its first-launch settings. Compressed values over the 4,096-byte limit are refused before decompression, which bounds its output. The two forms share no key (`z`, `n`, `c` against 1.0.0's `values`). It still reads the uncompressed form 1.0.0 wrote, so after an update the Lock Screen camera keeps its copy until the app hands it a new one. Presets keep their own encoding, unchanged. This is an implementation choice inside H's files; listed for the reviewer under "Open questions".

The size test, `NopeSettingsSnapshotTests.theFullCopyIsAtMostHalfTheAppContextLimit` (replacing `snapshotFitsTheAppContextLimit`), finds the settings by reflection on `NopeSettings`' stored properties, as the presets tests do; a property with no key in the copy (a setting added later, such as F's or G's) is counted at a 64-character placeholder, longer than any Boolean, number or choice name stored, which the test checks. A new setting stored as JSON needs a line there, which the test's comment says.

## Tests

- Unit, new `LockScreenCopyTests` (30, six from the review: hand-offs one at a time; a copy that doesn't match its length or checksum; every single damaged bit and every cut-off length of a copy; compressed values over the limit; the checksum's test vectors; the property-list encoding): each outcome (confirmed, throws, copy can't be made, over the limit never sent, at the limit sent, differs, reads back nothing, can't be read back shows nothing); an unconfirmed hand-off after a notice removes it without saying it arrived; the copy sent is the settings'; Try Again ("Trying…" state, a second tap ignored, the notice kept while it runs, confirmed and 113 once); a failed retry says 193 once each time and a failed change doesn't; the foreground retry; a later change retries; the state lasts until a hand-off changes it; nothing on screen changes while a hand-off runs; only the newest of two changes decides; a retry replaced by a change still counts as the retry; the app context's encoding round trip, 1.0.0's form, an unreadable one; the Lock Screen camera with no copy, an unreadable copy and a readable one.
- Unit, `SharedSettingsTests`: the size test above.
- UI, new `App/NopeAppUITests/LockScreenCopyUITests.swift` (8, with audits): the notice for each cause on the list, a page and back; Try Again removes it after a confirmed hand-off; "Trying…" disabled while a slow retry runs; the retry on return to the foreground; the notice kept when Settings is closed and opened again, after a failed Try Again, and above the search results; the largest text size in portrait and landscape (iPhone), at most half the window, Try Again and a row reachable; Night Mode (all red) and right to left; no notice after a confirmed change. Added to `scripts/ui-test-shards.txt` with estimated times ("e"), in the shards with the least time. VoiceOver's announcement can't be observed by XCTest: the notice's single element and its "Warning." label are checked, and when it is announced is unit-tested.

## Handed to the integrator

- **`DesignTokens.swift` (R's in wave 3, possibly F's in wave 2):** a token for the system's grouped row, for example `static var groupedRow: Color { themed(Color(uiColor: .secondarySystemGroupedBackground), \.row) }`, and `LockScreenCopyNotice.rowFill` using it with Standard. Until then the notice is drawn on the page color: the row's white in the light appearance, the page's black (not the row's `#1C1C1E`) in the dark one, set apart by its outline. The strip behind it uses `.background.secondary` (light) or `.background` (dark) for the grouped page; a `groupedPage` token would replace that too.
- **T2 (wave 3):** the triangle as 13.3's filled warning chip on themes other than Standard (`warningMark()`); it is one `Image` in `LockScreenCopyNotice.message`.
- **ML (wave 4):** the Learn More line goes between the sentence and Try Again in `LockScreenCopyNotice.body` (topic `lock-screen-settings`).
- **K (wave 4):** the Honesty entry and `docs/PRIVACY.md` use string 114's sentence form, not string 120 (decision R8 row in 4.5).
- **Integration:** `docs/api/` for the new `NopeCore` symbols (`LockScreenCopyHandOff`, `LockScreenCopyOutcome`, `LockScreenCopyStatus`, `LockScreenSettingsCopy`, `NopeSettings.applyLockScreenCopy(_:)`); `docs/ARCHITECTURE.md`, "Shared settings: App Group, controls and the Lock Screen camera" (`NopeCore` API list and the Lock Screen camera's copy: confirmed by read-back, compressed); `docs/TESTING.md`: `-NopeSimulatedHandOff` with the debug arguments, and device check 14 to record; `llms.txt` lists this file or the notes are removed.
- **G and F:** their snapshot keys need nothing from H; the size test counts them.

## Help topics affected (for MW)

- `lock-screen-settings`: the Lock Screen camera uses a copy of the settings; each change is sent and read back; the notice and Try Again (strings 111, 112 and the button); the retry on return to the app; with no copy, the first-launch settings.
- `find-a-setting` or the Settings overview topic, if it describes what can appear at the top of Settings.

## Open questions

1. **The compressed app context** (above). Recommended: keep it. The alternative is to keep the uncompressed copy and raise the test's threshold, which the plan rules out ("half the limit"), or to drop photo sizes from the copy, which changes what the Lock Screen camera saves.

## Follow-up H2: the first-launch form of string 111

Owner decision, 2026-12-05: when the Lock Screen camera has no copy it can use (it never received one, or its copy is damaged or fails the checksum), so it uses its first-launch settings, the notice reads "The Lock Screen camera hasn't received your settings. It is using its first-launch settings." with Try Again. String 111 is unchanged otherwise. Branch `n110-H2`, from `int-1.1.0` at `875a409`.

- `NopeCore`: `Cause.readBackEmpty` became `noUsableCopy`: nothing read back, or a read-back that throws `LockScreenSettingsCopy.Unreadable` (now public), after a hand-off. A hand-off that throws now reads back what the Lock Screen camera has: none or damaged gives `noUsableCopy`, an earlier copy (or a read-back that fails too) `handOffFailed`.
- App: `SystemLockScreenCopyHandOff.readBack()` turns a `DecodingError` into `Unreadable`. Device check 14 should also confirm that a damaged app context reaches the app as a decoding error; if the system wraps it, the hand-off counts as unconfirmed and Settings shows nothing.
- Simulated hand-off: new `damaged` and `noCopy`. The simulated Lock Screen camera now starts with an earlier copy except with `noCopy` and `tooLargeNoCopy`; `empty` and `damaged` read back nothing or a damaged copy whatever it holds.
- `NopeUI`: `LockScreenCopyText.noUsableCopy` in `Honesty.xcstrings`, chosen for `noUsableCopy`. The VoiceOver label is "Warning. " + the sentence, so it needs no new string; 193 ("still hasn't received your settings") holds for both.
- Tests: `LockScreenCopyTests` (the new outcomes), new `LockScreenCopyTextTests` (the sentence for each cause), new UI test `testLockScreenCopyNoticeWhenTheLockScreenCameraHasNoUsableCopy` (`noCopy`, `empty`, `damaged`); `empty` left `testLockScreenCopyNoticeForEachCause`.
- Results (iOS 27.2 SDK and Simulators), with the 112 form: unit tests 2,053 passed after the review (349, 58, 50, 1,444 and 152), coverage 100% of lines and regions; H's 9 UI tests passed on iPhone and on iPad; architecture, security and localization checks pass.
- String 112, first-launch form (owner decision, 2026-12-05): a copy over the limit now reads back what the Lock Screen camera has too; with no usable copy the cause is `tooLargeNoUsableCopy` and the notice reads "The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is using its first-launch settings." with Try Again. 112 is unchanged otherwise. Simulated as `tooLargeNoCopy`; unit tests for the outcome and the sentence; a case in the no-usable-copy UI test.
- Review: a hand-off that throws, or a copy over the limit, while the read-back shows the Lock Screen camera already has this very copy (the settings didn't change since a hand-off that arrived) is `confirmed`, so no notice says "hasn't received this change" about settings it has. The simulated Lock Screen camera's earlier copy is now a fixed one that is never the current settings. Unit test `aFailedHandOffWhenTheCopyThereIsTheCurrentOneShowsNoNotice`.

## Results

On the Mac, Xcode with the iOS 27.2 SDK, iOS 27.2 Simulators:

- App, extensions and UI tests build for the iOS Simulator.
- Unit tests: 1,971 passed (338, 58, 50, 1,373 and 152 in the five test targets); `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 10,381/10,381 lines, 5,561/5,561 regions).
- UI tests, the 8 new and 10 affected existing (Settings redesign, search, Night Mode, Shutter Sound, Lock Screen camera): iPhone 18 run, 17 passed, 1 skipped (iPad only); iPad 18 passed.
- `check-architecture.sh`, `check-security.sh`, `check-localization.sh`, `ui-test-shards.sh check`: pass. `check-docs.sh` (DocC) not run; `docs/api/` is handed to integration.

After the code review (hand-offs one at a time; the copy's length and checksum; the bound on decompression; a UI test that a change itself hands the copy over): 1,977 unit tests passed, `scripts/check-coverage.sh` 100% of lines and regions (NopeCore 10,406/10,406 lines, 5,569/5,569 regions).
