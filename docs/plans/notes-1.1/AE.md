# Group AE: Astro and Interval end reasons on the Astro card and the Live Activity

Branch `n110-AE`, from `int-1.1.0` at `cdd3ee69` (wave 4). Plan: [1.1.0.md](../1.1.0.md), 3.70 and
3.71; design: [release-1.1.md](../../design/release-1.1.md), sections 44 and 45. Follows the hand-off
in [IV.md](IV.md) ("Live Activity and the watch") and the owner's decision of 2026-12-06: the Astro
card shows the end reason in 1.1.0, as the Interval card does.

## What changed

- **The Astro card's ended state** (`Sources/NopeUI/DriveControls.swift`): `ModeCardState.astroReady`
  gained `ended:`, `resolve` and `current` take `endedAstro`, and `ModeCards` keeps the last run's
  result while `AstroText.endMessage(_:)` has a sentence for it (finished, storage full, battery low,
  the camera stopped). The card's second line is that sentence in place of the summary
  (`ModeCardText.astroDetail`) until the next action: Astro turned off, another lens, another frame
  count or start delay, or a new countdown. The sentences are the existing ones VoiceOver already
  hears; `AstroFeedback` still announces them. A run the person stopped, or whose frame failed,
  keeps the summary, as before. No new string.
- **The Live Activity** (`Sources/NopeCore/LiveActivity.swift`, `CameraModel+LiveActivity.swift`,
  `LiveActivityCoordinator.swift`, `App/Shared/SeriesActivity.swift`): `LiveActivityContent` gained
  `missed` and `stopReason` (`StopReason.batteryLow`, `.storageFull`). A running or paused series
  with photos missed, and a series that finished with photos missed or stopped for the battery or
  the storage, has its own status line. The progress bar counts a missed photo, as the card does. A
  missed photo alone (counted while the series is paused) sends an update
  (`hasOtherCounts(than:)`). The outcome reads `ManualControlsModel.lastIntervalResult`.
  - Texts reused word for word from the card (strings 319 to 321, and IV's timed form): "%lld of
    %lld photos taken, %lld missed", "%lld photos taken, %lld missed · %@ left", "Interval series
    finished. Photos saved: %lld. Missed: %lld.", "Interval series stopped: the battery is low.
    Photos saved: %lld", "Interval series stopped: storage is full. Photos saved: %lld".
  - Two paused lines join the card's paused text with the Live Activity's existing "Open nope. to
    continue.": "Paused: %lld of %lld photos taken, %lld missed. Open nope. to continue." and
    "Paused: %lld photos taken, %lld missed · %@ left. Open nope. to continue." (kept by the owner,
    below).
  - All seven are in `App/Shared/Honesty.xcstrings`.
- **The manual:** `manual/en-US/astro.md`, from `n110-MW` at `48fd66f3`: VoiceOver's sentence now
  names Astro's card too (250 words). `manual.json` rebuilt on this branch; rebuild it after merging
  MW.
- **Docs:** BUILD-SPEC.md 3.5 (the Astro row), ARCHITECTURE.md (the Live Activity's two values).

## Tests

- Unit: `LiveActivityTests.intervalLinesCarryTheMissedPhotosAndTheStopReason`; in
  `IntervalOptionsTests`, the outcomes of a battery stop, a storage stop and a series with a photo
  missed, and the content of a paused series with a photo missed; in `DriveCardsTests`,
  `anAstroRunsEndKeepsItsCardUntilTheNextAction` and `theAstroCardsSecondLineSaysHowTheRunEnded`.
- UI (`AstroUITests`): `testTheAstroCardSaysWhenTheFramesFinished`,
  `testTheAstroCardSaysWhyTheFramesStopped`; added to the shard list.

## Results (iOS 27.2, slot 2)

- Build: `build-for-testing` of the app with its UI tests, succeeded.
- Unit tests with coverage: 2,483 passed (412, 59, 74, 1,754 with 1 known issue from before, 184).
  Coverage gate: 100% of lines and regions. The first run failed one expectation in this group's own
  new test: once a missed photo is counted, the series is running toward its next photo, not paused.
  The test now expects that.
- UI, the Astro, Astro Night Mode, Interval options, Live Activity and drive card tests (30): 30
  passed on iPhone; 29 passed and 1 skipped by design on iPad. All passed on the first attempt.
- check-repo, check-localization, check-manual, check-no-ai, check-security, check-architecture,
  check-docs and the shard check: pass.
- Watch tests not run: no watch code changed.

## For the integrator

- **K:** the comments of the four `AstroText.endMessage` strings say "Announced to VoiceOver"; they
  are now on Astro's card too. Comment only, no rewording.
- **docs/api:** exported on this branch with `scripts/check-docs.sh --write` (it also picks up
  earlier groups' changes that were not exported); export again after merging.
- **CHANGELOG:** the Astro card says how the frames ended; the Live Activity counts missed photos and
  says why a series stopped.

## The owner's answers (2026-12-06)

1. The two paused Live Activity lines with photos missed are kept exactly as written: "Paused: %lld
   of %lld photos taken, %lld missed. Open nope. to continue." and "Paused: %lld photos taken, %lld
   missed · %@ left. Open nope. to continue."
2. No watch change in 1.1.0. The watch never starts an interval series and shows only "busy" while
   one runs; its last result is the result of the watch's own request ("Last Photo", "Last Burst").

## The review (2026-12-06)

Merged `int-1.1.0` at `7a848730` (group MW). One conflict, in `manual/en-US/astro.md`: MW's text is
kept with this group's sentence ("Astro's card and VoiceOver give the number saved"); the topic is
within 250 words and `manual.json` is rebuilt. After the merge `scripts/check-docs.sh` exports
nothing but this review's one symbol: the earlier export on this branch (group T2's Appearance
symbols) matches the code.

Fixed:

- **The new Live Activity lines were drawn by no test.** The Debug gallery had no example with
  photos missed or a stop reason, so the seven lines of `SeriesActivityText` were never read from
  the catalog or audited. The gallery has the seven states now, and
  `testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` reads each (with "1 photo taken" for
  the plural) and audits them at the default and the largest text size and in Night Mode. The
  out-of-date test counts 15 cards. The test is in the shard list.
- **Content written by 1.0.0 did not decode.** `LiveActivityContent.missed` is not optional, so
  content state without it failed to decode. `init(from:)` reads a missing count as 0. Whether iOS
  keeps an activity across an app update was not checked on a device.

Checked, no change:

- The card's end line clears on a new countdown, a new run, another lens, frame count or start
  delay, and Astro off; it is part of the Astro Settings button's VoiceOver value. A change of
  the exposure keeps the line, as a change of the exposure keeps the interval card's.
- A photo is counted as missed once per pause, so a pause sends at most one more Live Activity
  update than before.

Results (iOS 27.2, slot 2): unit tests 2,483 passed, coverage 100% of lines and regions. UI, 39
tests (Astro, Interval, Live Activity, drive cards): iPhone 39 passed; iPad 38 passed, 1 skipped
by design; no retry. The repository checks, check-docs and the shard test pass.

For the integrator, besides the list above: `manual/en-US/interval.md` says the card counts
missed photos and says why a series ended; the Live Activity does too now (MW's words).

Open for the owner: Astro's card also shows "Astro finished. Frames saved: N" after a complete
run and "the camera stopped"; the interval card shows no line after a complete series with no
photo missed. Kept as built until answered. Answered below.

## The owner's decision on the end lines (2026-12-06)

Astro keeps its "Astro finished. Frames saved: N" and "the camera stopped" end lines on its card.
For a run the person stops and for a failed frame, Astro shows no line, as Interval does. This is
how the group is built; no change.

## Integration (2026-12-06)

Merged into `int-1.1.0` after group ML, with no conflict. Applied by the integrator:

- **CHANGELOG.md:** one entry under "Changed" for the Astro card's end line and the Live
  Activity's missed photos and stop reasons (#213).
- **`manual/en-US/interval.md`:** "During the series" names the Live Activity beside the card for
  missed photos and the battery or storage stop; two sentences shortened to stay within 250 words.
  `manual.json` rebuilt.
- **docs/api:** `scripts/check-docs.sh` after the merge: 100% documented, `docs/api/` matches the
  code; nothing to export.
- **Not applied, waits for K:** the four `AstroText.endMessage` strings are 1.0.0 strings in
  `AstroControls.swift`, K's file in wave 4, not AE's own. Their comment item is in
  [K.md](K.md), "Part 2".
