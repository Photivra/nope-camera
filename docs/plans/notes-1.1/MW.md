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
