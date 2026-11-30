# Group N: Level, pointing up (#152)

Branch `n110-N`, from `int-1.1.0` at `883a567` (T1 and B merged). Plan: [1.1.0.md](../1.1.0.md), 3.29, 5.3 (row N and the conflict notes after it) and 5.9; design: [release-1.1.md](../../design/release-1.1.md), section 15, the figure `release-1.1/level-up.svg`, and strings 142 to 144 (section 23). The owner decided the angles, the tap and the words on 2026-11-22; nothing in this group waited on a decision or research.

The level now also shows when the device points straight up, at a ceiling or the sky: the top-down level's figure (a fixed ring and an inner circle), its angles, its tolerance, its tap and its own VoiceOver words. No setting, no Q change, no flag.

## What changed

- **`Sources/NopeCore/Level.swift`**
  - `LevelState` gains `pointingUp(pitchDegrees:rollDegrees:isLevel:)`. The plan words this as "the flat state gains its direction, down or up"; it is built as a sibling case of `.flat` so that the 1.0.0 level tests, which construct and pattern-match `.flat` with three values, compile and pass unchanged (3.29, "Done when"). `isLevel` covers it.
  - `LevelTracker.update` picks one of three levels with a private `twoAxisDirection`: within `flatEntryAngle` (25°) of straight down the top-down level, within 25° of straight up the up level, the horizon level between. Each two-axis level keeps showing until `flatExitAngle` (35°) once shown, so near 30° the level that is showing stays. The two constants keep their 1.0.0 names and now document both levels. The tolerance (level within 1.0°, released at 1.5°) is the shared `isWithinTolerance`.
  - Signs (design 15, "seen from below"): pointing up, the screen faces down toward the person below. `pitchDegrees` is positive when the top edge is tipped toward the person (lowered), `rollDegrees` when the right edge is; `pitch = asin(g.y)`, `roll = asin(g.x)`, the top-down level's signs mirrored. With the existing drawing (offset right by roll, up by pitch), the inner circle moves toward the edge tipped toward the person, as the tilt looks on the screen. Device check 21 confirms this by eye; if it finds the circle mirrored, the two signs in `pointingUpState` and `eachEdgeTippedTowardThePersonIsPositive` change together.
  - `LevelTapRule` is unchanged in code. Its doc comment now names the three levels: changing between them while level throughout is not a new entry. The owner kept the 1.0.0 rule (2026-11-29): a change of level is never an entry by itself; a tap needs a reading that is not level followed by one that is, whichever level each belongs to, so a tilted level followed by a level one of another kind taps. In practice a two-axis level always starts at least 25° off, so not level (`turningFromUprightToStraightUpTapsOnlyAtStraightUp`).
- **`Sources/NopeUI/ViewfinderOverlays.swift`** (the level only): `LevelOverlay` draws `.pointingUp` with the top-down figure (the private `flat` drawing renamed `twoAxis`); `LevelText.description` gives strings 142 and 143 as the value; `LevelText.announcement(for:)` is new, returning the low-priority announcement (string 142 for the up level, the same words as its value), and `announceReached` posts it by the same code path as before. The element's label stays "Level". White with a dark edge on the picture, red in Night Mode, as the other levels (the existing tokens). iPad: the figure, words and announcement; `sensoryFeedback` plays no tap there, as for the other levels.
- **`Sources/NopeUI/OverlaySettingsView.swift`:** the Level explanation is string 144.
- **`App/NopeApp/DebugTools/SimulatedGravity.swift`** (the simulated gravity launch argument): `up` (0, 0, 1), `upTilted` (top edge tipped about 5° toward the person, (0, 0.087, 0.996)) and the sequence `becomesUpLevel` (upTilted, then up after `levelAfterSeconds`). The Lock Screen camera hosts the same `CameraScreen` with `MotionGravitySource`, so it shows the up level with no change.

## Tests

- **Unit, new `Tests/NopeCoreTests/LevelUpTests.swift`:**
  - `LevelUpTests`: straight up is the up level, level; entry within 25° (24° in, 26° not), held to 34°, out at 36°, and 30° does not start it again after leaving (hysteresis); each edge tipped toward the person is positive (top +pitch, bottom −pitch, right +roll, left −roll); the same physical move reads +10° pointing down and −10° pointing up (the mirrored signs); level within 1.0° (0.999), held to 1.5° (1.499), released at 1.51°, the larger axis decides; the top-down level unchanged beside it.
  - `LevelUpTapTests`: one tap on becoming level pointing up, none while held, none within a second of the last; none on the first reading; a held-back entry dropped and not played when the hold-back ends; turning the lens from upright to straight up in steps gives one tap, at 89.5° (within 1° of straight up), the up level starting at 65.5° (within 25°); moving between the horizon, top-down and up levels while level throughout gives no tap, and not level in one and level in another gives one, as test 8 of the 1.0.0 tap tests.
  - The 1.0.0 tests (`LevelTests` in `ViewfinderOverlayTests.swift`, `LevelTapRuleTests`, `LevelTapHeldBackTests`) are not edited.
- **Unit, `Tests/NopeUITests/OverlayTextTests.swift`:** `levelAndHistogramDescriptions` draws the two up-level values; new `levelAnnouncementsMatchTheirValues`: the announcement for each level is its "level" value ("Level", "Pointing straight down, level", "Pointing straight up, level") at low priority, and `announceReached` runs.
- **UI, new `App/NopeAppUITests/LevelUpUITests.swift`** (an extension of `NopeAppUITests`):
  - `testUpLevelBecomesLevel`: `becomesUpLevel`; the value "Pointing up, not level"; from a screenshot, the inner circle's outline is white 15 pt above the ring's middle, 12 pt to either side, and not at the same points below it (the circle is toward the top edge, the edge tipped toward the person), and the middle is not filled; audit; then "Pointing straight up, level", the middle filled; audit.
  - `testUpLevelIsRedInNightMode`: `up` with Night Mode and the red viewfinder; the filled middle is full red; in the 80 pt square around the figure there are red pixels and no non-red pixel (the rule of `nonRedPixels`); audit.
  - `testLevelExplanationNamesStraightUp`: Settings › Viewfinder Overlays shows string 144; audit (contrast on iPhone only, as `testLevelExplanationSaysItTaps`, for the iPad popover's open finding).
  - All three are in `scripts/ui-test-shards.txt` with estimated times (twice the local time, "e"), in the shards with the least time on each device.

### Results

Results (2026-11-29, iOS 27.2 Simulator, Xcode 27.2):

- `xcodebuild build-for-testing`, scheme `NopeApp`, generic iOS Simulator destination: passes (the app, the Lock Screen camera extension, the widget extension, the watch app and both UI test bundles). The String Catalogs are untouched by the build.
- Unit tests, scheme `NopeKit-Package`, on `n110 slot3 iPhone`, with coverage and the atomic counters: 1,647 tests pass on the first run after a compile fix (265, 56, 35, 1,162 and 129). `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,059/9,059 lines, 4,819/4,819 regions; the other modules unchanged at 100%).
- `scripts/check-architecture.sh`, `check-security.sh`, `check-manual.sh`, `check-localization.sh`, `ui-test-shards.sh check`: pass.
- UI tests, once each with `scripts/run-ui-test-shard.sh --only` (no retry), from this branch's `build-for-testing` products: the three new tests and every existing test that shows the level or its explanation (`testLevelBecomesLevel`, `testFlatLevelBecomesLevel`, `testLevelBecomesLevelUnderASheetAndDuringABurst`, `testLevelExplanationSaysItTaps`, `OverlayUITests/testFlatLevelSaysItPointsDown`, `testGridOnlyAndLevelOnly`, `testGridAndLevelFromTheQuickControls`), 10 in all.
  - `n110 slot3 iPhone` (iPhone 18 Pro, iOS 27.2): 10 passed. New: `testUpLevelBecomesLevel` 47 s, `testUpLevelIsRedInNightMode` 17 s, `testLevelExplanationNamesStraightUp` 23 s.
  - `n110 slot3 iPad` (iPad Air 11-inch (M4), iOS 27.2): 10 passed. New: 46 s, 16 s, 23 s.
- Not run: the full shards, the watch tests (integration), the Accessibility and search level tests (their files and words are unchanged).

## Strings

For the integrator to add to `Sources/NopeUI/Resources/Localizable.xcstrings` (5.1); none is an Honesty string.

| # | Key (English) | Comment |
| --- | --- | --- |
| 142 | Pointing straight up, level | VoiceOver value of the up level when the device points straight up, at a ceiling or the sky, and is level. Also announced at the moment it becomes level. |
| 143 | Pointing up, not level | VoiceOver value of the up level when the device points up, at a ceiling or the sky, but is tilted. |
| 144 | A horizon bar, or a two-axis level when you point straight down or straight up. On iPhone, you feel a tap when it's level. Uses the motion sensors only while it shows. | Explains the Level switch. |

String 144 replaces the 1.0.0 key "A horizon bar, or a top-down level when you point straight down. On iPhone, you feel a tap when it's level. Uses the motion sensors only while it shows.", which is then stale and should be removed from the catalog, in the same change as the manual's token below.

## Hand-offs

- **`Sources/NopeUI/SettingsSearch.swift` (group C's in wave 1):** the Level keywords gain "up", "ceiling", "sky": `defaultValue: "horizon, straight, tap, haptic, vibration, up, ceiling, sky"` in the `CameraPointer(id: "level", …)` line, and the same in the catalog's "Search keywords: Level" entry.
- **Accessibility page:** no sentence (plan 3.29 and design 15: "…and marks the moment the level is level." names no direction and stays true).
- **`docs/design/level-haptic.md`:** in the table of section 1, a row after "Top-down level": "Up level | Two angles, pitch and roll, the edge tipped toward the person below positive. Level when the larger is within the tolerance. Starts within 25° of straight up, ends beyond 35° | `LevelTracker.pointingUpState`, `flatEntryAngle`, `flatExitAngle`"; in section 2, "Roll and pitch", after the top-down paragraph: "**Up level** (pointing straight up, issue #152): the top-down level's figure and rules. Seen from below, the inner circle moves toward the edge tipped toward the person. One tap when both axes are within the tolerance, with the same hold-backs; VoiceOver says "Pointing straight up, level"." and the "Changing between the two" line as "between the three".
- **`manual/en-US/grid-and-level.md` (MW):** the `{ui:…}` token under "Level" quotes the 1.0.0 explanation; it becomes string 144 when the catalog gains it. Its `tests:` front matter could add `NopeAppUITests/testUpLevelBecomesLevel`, `testUpLevelIsRedInNightMode`, `testLevelExplanationNamesStraightUp`.
- **Doc comments and documents outside N's files that say "a top-down level when the device points straight down"** and stay true but incomplete: `Sources/NopeCore/OverlayOptions.swift` (`showsLevel`), `docs/ARCHITECTURE.md` ("Level"), and in `docs/TESTING.md`, "On-device checks", the level line: add "pointing straight up shows the up level, and raising each edge toward you moves the inner circle toward that edge (device check 21)".
- **Integration:** `docs/api/` (the new case and the doc comments); this file in `llms.txt` or removed (5.6); a CHANGELOG line, for example: "The level also shows when you point straight up: the two-axis level, with its tap on iPhone and the VoiceOver words "Pointing straight up, level" (issue #152)."
- **Design:** redraw the level screens when the release design is folded in (5.6); `level-up.svg` already draws it.
- **Design, at integration:** design 15's sentence "Moving from one level to another never plays it by itself" is corrected to match the 1.0.0 rule the owner kept (2026-11-29): a change of level is never an entry by itself; a tap needs a reading that is not level followed by one that is, whichever level each belongs to.
- **On a device (device check 21):** the phone pointed straight up from below: the level appears and leaves at the designed angles; raising each edge moves the circle toward that edge as seen on the screen; the tap at level; VoiceOver's words. An iPad: the same without the tap.

## Questions

None. Every visible choice (figure, angles, tolerance, tap, words, explanation, keywords) is the design's.

## Review (Fable, 2026-11-29): merge

The owner kept the 1.0.0 tap rule. Applied in a new commit: the `LevelTapRule` comment says a change of level is never an entry by itself; the drawing comments say "tipped toward the person"; `testUpLevelBecomesLevel` checks the value again right after its screenshot, so a late screenshot fails naming the cause; new unit tests `theEdgesAreExactToATenthOfADegree` (24.9/25.1, 34.9/35.1) and `theTopDownHysteresisDoesNotHoldTheUpLevel` (showing the top-down level, 30° from straight up is the horizon level). Runs after the fixes on `n110 slot5 iPhone` (iOS 27.2): `build-for-testing` passes; unit tests 1,649 pass, coverage 100%; the three `LevelUpUITests` pass once each.
