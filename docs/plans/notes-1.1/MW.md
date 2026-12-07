# Group MW notes: manual topics, first batch

Branch `n110-MW`, from `int-1.1.0` (0652e569, group MT merged). Plan 5.4e, row MW: "Topics of
1.0.0 features: from wave 1. A topic of a 1.1.0 feature: after its group is merged." Design
`docs/design/manual-1.1.md` (on `plan-1.1.0`), sections 3, 7, 8.3, 10.2, 11 and 14.

## What this batch holds

The topics of every feature in the code on `int-1.1.0` (the 1.0.0 app and its release fixes),
written from the Swift of each screen, setting and control they name:

- **Start here:** take-a-photo, unprocessed, camera-screen.
- **Choose what gets saved:** save-copies, look, copy-file-options, paired-with-raw, photo-size,
  processed-marker, mirror-front-camera, open-raw-files (shoot-raw: MT's draft, unchanged).
- **Frame and focus:** lenses, focus-and-exposure, focus-aids, focus-peaking, grid-and-level,
  histogram-and-readout, viewfinder-overlays, focus-on-faces, flash-and-light (fast-shutter:
  MT's draft, unchanged).
- **Use Manual Controls:** manual-controls, manual-exposure, manual-focus-wb, pro-tools.
- **Timer, burst and series:** self-timer, burst, bracketing, interval, astro, live-activity,
  compare.
- **Check what you took:** last-photo, whats-in-this-photo, where-photos-go.
- **Privacy and signing:** details-in-each-photo, location, remove-all-details,
  standard-file-tags, sign-each-photo, assistant-access, no-connections, honesty-screen.
- **The screen:** clean-view, quick-menu, night-mode, keep-screen-on, presets, find-a-setting.
- **Apple Watch:** watch-remote (MT's draft, unchanged).
- **Open the camera, Siri and buttons:** open-the-camera, siri-and-shortcuts, buttons, ipad,
  iphone-duo.
- **Accessibility:** larger-text, accessibility-settings; voiceover and voice-switch-keyboard
  behind the new pending gate `accessibility-pass` (design 7: they wait for the manual pass
  recorded in `store/accessibility-status.json`, whose `manualPass` is null).
- **If something goes wrong:** photo-not-saved, not-signed, camera-access, warnings, devices,
  about-and-licenses.

Topics with a 1.1.0 part describe the code as it is now and leave that part out: take-a-photo
(the Saving state of #129), camera-screen (#169), grid-and-level (#152), burst (Burst Limit is
described as it stands; #180 removes it), clean-view (#166, #175), quick-menu (the Appearance
tile), night-mode (#176), find-a-setting (Show Steady Hint), honesty-screen (#137, #168),
sign-each-photo (#139), last-photo (#143, #148), siri-and-shortcuts (#149), about-and-licenses
(#183). Each needs a pass when its group is merged.

`manual/facts.json`, `settings.json` and `shots.json` gained the entries the topics use (62
facts at first, 62 settings, 8 pictures, the new ones pending capture by group MP).

## Skipped: 1.1.0 features not merged

| Topic | Why |
| --- | --- |
| raw-preview | Gate `raw-preview` pending (R11, #131) |
| half-press | Gate `half-press` pending (R6, #130); MT's draft kept as it is |
| light-meter | Gate `light-meter` pending (R16, #184) |
| camera-paused | Gate `camera-paused` pending (R15, #179) |
| shooting-modes | #172, group SE |
| share-a-copy | #132, group G (1.0.0 has no Share) |
| file-names | #133, group G |
| privacy-cover | #136, group I |
| lock-screen-settings | #134, group H |
| appearance | #138, groups T1 and T2 |
| shutter-sound | #128, group C |
| watch-burst | #181, group V |
| watch-status | #170 and #171, group V |
| get-help | #144, group M |

## Checks

Run under `taskpolicy -b nice -n 19`, no build, no Simulator:
`scripts/check-manual.sh` passes (64 topics in the output; notes only: pending gates, 14 planned
topics, pictures not captured, the app's folder not in the repository yet);
`scripts/test-check-manual.sh` passes (the tool is unchanged).

## Choices and findings

- **Headphone remote.** The 1.0.0 code has nothing for a headphone remote (the volume buttons and
  the Camera Control go through `onCameraCaptureEvent` only), so `buttons` has no headphone part
  and its title is "Buttons and a keyboard". The gate `headphone-remote` is now used by no topic.
- **Q tiles outside `QuickControls.swift`.** `load_identifiers` reads `q.` ids only from
  `QuickControls.swift`; the tiles grid, level, focusPeaking, liveReadout
  (`OverlaySettingsView.swift`), compare (`ComparisonScreen.swift`) and presets
  (`PresetsScreen.swift`) can't be named yet, so their topics name them in words with no
  identifier. The `q` regex wants to read all of `Sources/NopeUI` (a tooling change, MA or MT).
- **No namespaces yet** for drive modes, Siri and Shortcuts actions, warning chips, Pro Tools
  rows or the camera-access screens; their A to Z entries carry no identifier.
- **Strings that can't be quoted.** Catalog keys with device variants or placeholders were
  paraphrased (close-up hint, Photo Size explanation, Standard File Tags, Start Delay footer,
  Compare's Honesty sentence, Keep Screen On, Siri phrases with `${applicationName}`).
- **Accessibility page.** It holds six information sections and no switches; the topic says so
  (design 7 expected "the level's tap, the self-timer, sounds" as settings).
- **Space on iPad.** Not stated in `ipad` (issue #145: on the iPad Simulator, Space presses the
  focused button).

## Statements left out because the code did not back them

Typical file sizes; what RAW editors show; how to export a DNG from Photos; the exposure step in
thirds (only in comments; the fact reads the constant); a tap point overriding Focus on Faces;
the ultra wide lens having no flash; why iOS refuses the Light; that a signature can't be added
after saving; what other apps do without Standard File Tags; that Standard File Tags identify
nothing (removed: no claim backs it); that Compare's second photo differs from other camera apps;
the lens-change announcement for VoiceOver; Bold Text, Button Shapes and Switch Control groups;
heat as a warning chip (1.0.0 shows heat only as a pause message).

## Design lead's review (on 1329205c)

Fixed on this branch, with the wording given:

1. astro: the Honesty sentence "nope. takes single RAW frames…" is wrong with RAW off (to be filed
   as an app bug). The topic types instead: "Astro takes single frames one after another and
   saves each one as its own photo, in the formats you chose. It doesn't stack or merge them:
   stack them in other software." **For the Honesty review:** this paragraph, and Compare's
   paraphrase ("finished by iOS … may combine several frames").
2. paired-with-raw: a locked iPhone doesn't split pairs (staging is
   `completeFileProtectionUntilFirstUserAuthentication`, `ResourceStaging.swift`).
3. live-activity: the series that show it, Stop once the frames have started, and that leaving
   the app cancels the self-timer.
4. photo-not-saved: the blank-picture retry, the spinner, "this version of the app can't save
   photos", the "Bracket stopped:" prefix with Dismiss only, and the viewer's Photo Not Saved
   chip. Trimmed to stay within 250 words.
5. One-action pills act on a tap (`StatePills.swift`): compare, focus-and-exposure, focus-aids,
   and MT's fast-shutter draft ("Tap it to go back to Standard."; it said "choose Use Standard
   Shutter"). clean-view: the Light pill is a menu.
6. whats-in-this-photo, 7. quick-menu's tile order (`QuickControls.swift`), 8. larger-text,
   9. the hardware buttons work while the camera is running and the compare view is closed,
   10. focus-and-exposure, 11. devices in README's words (the fact `devices.minimumSystem` is
   removed), 12. "the app" or "Photivra Nope Camera" in typed text, "nope." only inside `{ui:}`
   tokens, the control "Open nope." and the Siri phrase (honesty-screen's heading is now "What the
   app never does"), 13. the minor points, with the new fact `focusBracket.startDelayDefault`.

Answers: the `accessibility-pass` gate is right; `headphone-remote` stays pending (device check
35); not-signed, camera-screen and the warnings list are right; "Q", "AE/AF", "0.5×" and "1×" stay
bold words (MA adds a checked literal list); the Compare paraphrase stays, for the Honesty review.

Waiting: MT's two tooling changes on `int-1.1.0` (`q.` ids from all of `Sources/NopeUI`; `tests:`
accepting `scripts/check-*.sh`). Then: merge `origin/int-1.1.0`, give the grid, level,
focusPeaking, liveReadout, compare and presets entries their `q.` identifiers, and set
no-connections' `tests:` to `scripts/check-no-networking.sh`.

## Questions for the design lead (first pass; answered above)

1. Compare: a claim, or a Honesty sentence without device variants, for "finished by iOS … may
   combine several frames"?
2. warnings: the 1.0.0 chips are Not Signed, Storage, Battery, Light Unavailable and Location On;
   heat is covered under the pause messages. Right?
3. `tests:` for no-connections: the proof is `scripts/check-no-networking.sh`; should `tests:`
   accept a check script?
4. Is the `accessibility-pass` gate right for voiceover and voice-switch-keyboard, and should
   `headphone-remote` be marked dropped?
5. not-signed covers the three reasons of design 7; signing turned off on purpose is a note. Right?
6. camera-screen describes the iPhone held upright and links `ipad` for the other layouts. Enough?
7. The Astro Honesty sentence says "single RAW frames"; frames are saved in the chosen formats.
   Is it right when RAW is off?
8. Interface names with no catalog key ("Q", "AE/AF", "0.5×", "1×") are written in bold. Facts?

## Second batch (2026-12-05): the wave 1 groups, and drafts for wave 2

Branch `n110-MW` with `int-1.1.0` merged (wave 1: B, C, D, I, J, L, M, N, P, S, V, MA). Plan
5.4e, 5.8 and 5.9; manual design 20.11; release design sections 2, 3, 7 to 10, 14, 15, 19, 21,
25, 26, 30, 31, 36 and 40.

### Topics written from the merged code

- **New:** `shutter-sound` (C), `privacy-cover` (I), `raw-preview` (L), `get-help` (M),
  `watch-burst` and `watch-status` (V). The gates `raw-preview`, `watch-burst` and
  `watch-status-layout` are `shipped`; `watch-remote` lost its fences and gained the last
  result's mark and sheet.
- **Passes:** `take-a-photo`, `photo-not-saved`, `last-photo` (D); `camera-screen` (D's dimming,
  S's scrolling drive strip); `grid-and-level` (N); `siri-and-shortcuts`, `live-activity` (P);
  `about-and-licenses` (M); `honesty-screen`, `accessibility-settings`, `presets` (C);
  `whats-in-this-photo`, `open-raw-files` (L); `clean-view`'s `tests:` (B).
- **Facts:** `shutterSound.default`, `watch.resultShownFor`, each with its case in
  `ManualFactsTests` (a test file outside `manual/`, edited because a fact without a case fails).
- **`ManualCoverageTests`:** left `awaitingTopics`: `settings.accessibility` (now in
  `accessibility-settings`' header), `settings.shutterSound`, `settings.honesty.shutterSound`,
  `watch.screen`, `watch.sheetAge`, `watch.sheetResult`, `watch.sheetTitle`, `watch.stopBurst`,
  `watch.result`, `watch.status`. Still awaited: `settings.howToUse`, `q.fastShutter`, and the
  `camera`, `drive`, `intent` and `warning` namespaces (not in this batch).

### Choices

- **`privacy-cover`'s title** is "The cover when you leave the app": the check refuses "privacy"
  in a title or keyword without a claim, and no claim of `docs/store/README.md` covers the cover.
  The id stays. **For the design lead:** keep this title, or name a claim.
- **Strings not in a catalog yet are typed, not quoted.** M's Feedback strings (Send Feedback,
  Report a Problem on GitHub, their footers), P's Live Activity and Siri answers and N's string
  144 are not in `Localizable.xcstrings` or `Honesty.xcstrings` on `int-1.1.0` (integration
  items). `get-help`, `about-and-licenses`, `live-activity`, `siri-and-shortcuts` and
  `grid-and-level` say them in plain words or bold; they become `{ui:…}` tokens once the catalogs
  have them. `sign-each-photo` waits for string 131 the same way.
- **Left out, to stay within 250 words or because nothing backs them:** the ISO readout's
  unit form (S; `manual-controls` is at its limit), the signature covering the RAW preview (no
  claim; string 147 is K's), the preview's pixel size (no fact), the watch's retry times.
- **Shutter Sound's wiring is not on `int-1.1.0`:** C's hand-offs D1, D2 and J (the model's
  `shutterSoundIsOn`, the backend's `askingForSilence`, the entry points' `onChange`) are not
  merged, so the switch changes the row but not yet the capture. `shutter-sound` describes the
  built setting as C's notes and the design define it; it is true once those lines land.
- **`privacy-cover`** describes what the code draws; that the system's app-switcher snapshot
  shows it is device check 17 (I's notes).

### Drafts for wave 2 (not in the output)

Each is written from `release-1.1.md` before its group is built, behind a pending gate whose
`draft` key says "confirm against the built group", with a **Draft.** note as its first block,
committed on its own:

| Group | Where | Gate |
| --- | --- | --- |
| E (#129 step 3) | `take-a-photo`, a part | `save-while-saving` |
| G (#132, #133) | `share-a-copy`, `file-names` (new files); the DNG copy and the names in Photos as parts | `share-a-copy`, `file-names`; `share-dng`, `photos-file-names` |
| H (#134) | `lock-screen-settings` (new file) | `lock-screen-settings` |
| Z (#175, #176) | `clean-view` and `night-mode`, a part each | `system-bars`, `night-status` |
| LM (#184) | `light-meter` (new file) | `light-meter` |

When a group is merged: check the draft against its code and strings (quote them as `{ui:…}`
tokens, add `settings:` identifiers and A to Z identifiers, `tests:` with the real names),
remove the **Draft.** note and the gate's `draft` key, set the gate `shipped`, and remove the
group's ids from `awaitingTopics`. The gates' `draft` key is read by nothing; `manual_tool.py`
and `ManualFactsTests` ignore unknown keys.

## Third batch (2026-12-05): the wave 2 and wave 3 groups merged so far

Branch `n110-MW` with `int-1.1.0` at 7344d51c merged (groups E, W, Z, H, LM, U2, AB, G, INT1,
CV, CP part 1, R and SE). Every topic below is checked against the merged code and strings.

### Topics

- **Drafts confirmed and shipped** (the **Draft.** notes and the gates' `draft` keys removed,
  the gates `shipped`): `light-meter` (LM), `share-a-copy` and `file-names` (G; their DNG and
  names-in-Photos parts are plain text now), `lock-screen-settings` (H, with the four notice
  forms of strings 111 and 112), the bars part of `clean-view` and the time and battery part
  of `night-mode` (Z: camera only; the viewer's lines are O's, wave 3), the save queue part of
  `take-a-photo` (E).
- **New:** `shooting-modes` (SE, #172).
- **Passes:** `clean-view` and `camera-screen` (CV's swipe below the picture; R's dimmed
  controls; the row's link to Shooting Modes), `fast-shutter` (Show Steady Hint, #178),
  `take-a-photo` (the guide, `settings.howToUse`, with its two links), `last-photo` (Share…),
  `photo-not-saved` (several photos not saved, E), `pro-tools` (the Light Meter row),
  `find-a-setting` (the Lock Screen notice), `about-and-licenses` (Built from Commit, AB),
  `get-help` (the feedback rows' identifiers and `{ui:}` names), `shutter-sound` (tests),
  `unprocessed` (zero shutter lag).
- **Screens claimed:** `screen.comparison` (compare), `screen.cameraAccess` (camera-access),
  `screen.warning` (warnings), `screen.everyTag` (whats-in-this-photo), as design 20.4 maps them.
- **Burst Limit:** no topic, entry, fact or setting names it (int's `burst` rewrite kept).

### Outside the four files

- `manual/settings.json`: seven entries (When Sharing, Neutral File Names, Shooting Modes, Show
  Steady Hint, Send Feedback, Report a Problem on GitHub, How to Use nope.). The check fails
  without an entry for every setting a topic names.
- `Tests/NopeUITests/ManualCoverageTests.swift`: `awaitingTopics` keeps only the `camera`,
  `drive`, `intent` and `warning` namespaces; `awaitingScreens` is empty.

### Not written: groups still building

`camera-paused` (CP part 2), `appearance` (T2) have no file; the viewer's Night Mode status
(O) and the `interval` and `astro` rewrites (IV) wait for those groups.

### Left out or typed

- Typed, not quoted: Built from Commit, Not recorded and the About footers (AB's strings are not
  in the catalogs on `int-1.1.0`), the Always On sentence (device variants).
- Zero shutter lag (CP part 1): two sentences in `unprocessed`, in the CHANGELOG's terms
  ("where iOS supports it"); whether iOS offers it for Bayer RAW is device check 39.
- Left out: the guide's Q page (it names T2's Appearance tile).

## Review of the third batch (2026-12-05)

Reviewed with `int-1.1.0` at 69544d54 merged (group O), each changed topic against the code.

### Group O's viewer, now written

- `night-mode`: the time and battery show in the Last Photo viewer too (`SystemBarsRule`,
  `.viewer`); the bolt is for a device that is plugged in (`NightStatus.isCharging`).
- `last-photo`: Close is where Last Photo was (not in the scrolling layout); the swipe down is
  also off at the largest text sizes; "Photos couldn't be opened." in the viewer and on the
  camera, and when it goes (`PhotosOpenStatus`).
- `ipad`: the viewer's buttons and text hide while What's in This Photo is open over it in a
  regular-width window (#140).
- The line of string 106 above the viewer's buttons: `share-a-copy` names no place for it, so
  nothing changes.

### Found and fixed

- `share-a-copy` said only bracket frames can't be shared. The model holds files for sharing
  only on the single-photo path (`CameraModel.holdSavedFiles` has one caller), so burst, bracket,
  focus bracket, Astro and Compare photos show string 106. The topic names them.
- `take-a-photo` said two of the guide's pages link to their settings; four do (`GuidePage.link`).
  It now says "some", with the same two examples. "The largest photo sizes" is "the larger photo
  sizes" (the limit is lower above 12 MP, `SaveQueue`).
- `light-meter`: at a match the number is 0 and the marker is teal, not the number.
- `lock-screen-settings`: the title says "hasn't received", the notice's own word. The last
  note said "your earlier settings" also when the notice says first-launch settings.

### For the integrator

- **Group G or the integrator:** should burst and Astro photos be held for Share… as single
  photos are? G's notes name only bracket frames as not held. If they become shareable,
  `share-a-copy`'s line changes with it.

## Fourth batch (2026-12-06): groups CP part 2, IV, AF and T2

Branch `n110-MW` with `int-1.1.0` at cdd3ee69 (fast-forward: CP part 2, K1, FU1, IV, AF, T2).
No build and no Simulator (the Mac was running timing benchmarks); the manual, localization,
repository and no-AI checks only.

### Topics

- **New:** `appearance` (T2): the tile, the sheet's ten themes, Custom Colors (choosing a color
  selects Custom; the two colors are kept), the footer (string 127, quoted), Night Mode (strings
  128 and 210, quoted), the filled warning and Stop marks outside Standard, presets and Factory
  Defaults, the Lock Screen camera (theme from its copy, no tile). It names `q.appearance` and
  `sheet.appearance`; both are out of `ManualCoverageTests`' awaiting lists.
- **Rewritten:** `interval` (IV: the Start Delay, the estimate and Show Estimate, the three
  options of During the Series with their defaults, missed photos and the end reasons on the
  card, the Lock Screen camera without the checks and the estimate, the Astro switch) and
  `astro` (IV and AF: the switch in Interval Shooting, Astro Settings on the card, the reasons
  the switch is unavailable, hiding Interval hides Astro, each frame saving while the next is
  taken).
- **Passes:** `quick-menu` (Appearance, last, no value under its name), `camera-screen` (the row
  has no Astro word), `ipad` (Interval Shooting, not the Astro settings, as a sheet),
  `unprocessed` (design 20.11's sentence: "With RAW on, as it is from the start, …").
- **Gate:** `camera-paused` is `shipped` (CP part 2 merged; the topic was checked against
  `CameraModel+IdlePause.swift`). CP's notes asked to flip it at the release step; this follows
  20.11 and what was done for `light-meter`.

### Typed, not quoted

The sentences with placeholders (string 311's battery level, 317 to 321, the Astro end
messages) are said in words. The battery level is not given: there is no fact for
`AstroModel.stopBatteryLevel` yet (adding one needs a `ManualFactsTests` case and a test run).
Astro's Honesty sentence stays typed (issue 197; string 255 still says "single RAW frames").
The interval and astro topics are at the 250-word limit, so most of IV's explanations are
paraphrased.

### For later

- **Pictures (MP):** none of the new parts has a picture; the appearance topic has none planned.
- **ML:** the Appearance sheet's "?" can open `appearance` now.

### Review of the fourth batch (2026-12-06)

Each claim was read against the code on `int-1.1.0` (cdd3ee69). Corrected:

- **`astro`:** the Astro card has no ended state; the end of a run is announced to VoiceOver only
  (`AstroFeedback`). The topic said the card counts the frames saved and says why they stopped.
- **`interval`:** the quoted sentence about the time that keeps running is shown, and true, only
  for a series that stops after Time; the card's end message appears only for missed photos, the
  battery and the storage (`ModeCardText.intervalEndMessage`); the Start Delay is off at first,
  so its step is optional; the estimate of a timed series is a number of photos, not a time.
- **`appearance`:** the sentence that the manual's pictures show the Standard theme (design 11.4
  and 20.11) was missing; a warning mark can be a symbol alone.

## For ML's Learn More rows and "?" buttons (2026-12-07, branch n110-MW2)

- `clean-view` claims `settings.startInCleanView` and `night-mode` claims `settings.nightMode` in
  `screens:`.
- `get-help` names `settings.help` (in `settings:`, with the A to Z entry "Help"), with one
  sentence pointing to Help; `manual/settings.json` gains its title and place ("Help", "More").
- **For the integrator:** when n110-ML merges, remove `"settings.help"` from
  `ManualCoverageTests.awaitingTopics` (ML adds it there; it isn't on this branch).
- **Not done: `sheet.astro`.** `IntervalControls.swift` on n110-ML passes `"sheet.astro"` to
  `sheetHelpButton` while Astro is on, but there is no `AstroSheet` view since IV (#214), so
  `scripts/check-manual.sh` refuses `screens: sheet.astro` ("a view named <Name>Sheet"). Either
  ML uses an id the check accepts, or the `sheet` namespace in `manual_tool.py` also reads the
  ids passed to `sheetHelpButton`; then `astro` gets `screens: sheet.astro`.
