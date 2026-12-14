# Group K: limits and wording, part 1 (#216 check, #209, AGENTS.md)

Branch `n110-K1`, from `int-1.1.0` at `7344d51c`. Plan: [1.1.0.md](../1.1.0.md), 3.68, 3.73, 5.4b, 5.4c and 5.11 (row K), section 6, decisions 37, 54 and 89; design: [release-1.1.md](../../design/release-1.1.md), sections 43 and 47.

Part 1 is the K work that changes no user-facing wording and needs no device check. Part 2 (below) follows after wave 3 (O, CP2, IV, T2) is merged. No flag and no hidden switch.

## What changed

### The no-AI check (#216, 3.73)

- **`scripts/check-no-ai.sh` (new):** fails when a file under `Sources/`, `App/` or `Tools/`, `Package.swift` or the Xcode project imports or links Core ML, Vision, Natural Language, Speech, Sound Analysis, Create ML (any `CreateML…` module) or Foundation Models: every form of the Swift import (attributes such as `@preconcurrency`, `@_exported`, `@_implementationOnly`, `@testable`; an access level; a single symbol, `import class CoreML.X`; several statements on a line), `canImport(...)` of one of them, the Objective-C `@import` and header, a `.framework` reference, `-framework` or `-weak_framework` (also split over lines, as in OTHER_LDFLAGS), `.linkedFramework(...)`; when one of those files names `MLModel…` or a Vision request (`VN…Request…`); and when the repository holds a `.mlmodel`, `.mlpackage` or `.mlmodelc` anywhere (tracked or untracked and not ignored). Names are whole words: VisionKit and AVSpeechSynthesizer pass. On `int-1.1.0` it finds nothing.
- **`scripts/test-check-no-ai.sh` (new):** 49 cases: passing trees (incl. VisionKit, a commented-out import, an import in `Tests/`), each framework, each form of the import, `MLModel`, `MLModelConfiguration`, a Vision request and its handler, `linkedFramework`, a project framework reference, split and weak linker flags, and model files in any letter case.
- **`scripts/check-archive.sh`:** also fails when any binary in the archive (each `.app` and `.appex` executable, each embedded framework, each `.dylib`) links one of those frameworks (`otool -L`; `OTOOL` overrides it for tests), and when a bundle has no executable, since it can't be checked. Checked by hand on this branch's Simulator build: none of the app's, extensions' or watch app's binaries links one. `scripts/test-check-archive.sh`: 13 new cases (each framework in the app, an extension, the watch app, a framework, a dylib; a missing executable; VisionKit passes).
- **`.github/workflows/repo-checks.yml`:** one step, "Test the no-AI check, then check that no AI or machine-learning framework is used" (`scripts/test-check-no-ai.sh && scripts/check-no-ai.sh`), and one for the new repository check test (`scripts/test-check-repo.sh`). `scripts/run-all-tests.sh` reads repo-checks.yml's commands, so it runs both with no change of its own (`scripts/test-run-all-tests.sh` passes).

### The copyright years (#209, 3.68)

- **`NopeCore/CopyrightNotice.swift` (new):** parses "Copyright (C) 2026 <holder>" or "Copyright (C) 2026-2027 <holder>" (four-digit years, a plain hyphen, a last year after the first, a holder that starts with a letter); `years` ("2026" or "2026–2027"), `displayLine` ("© 2026–2027 <holder>"), `noticeLine`; `displayLine(forNotice:)` falls back to the notice's line as written. `CopyrightNoticeTests` (new): the forms, 17 refused lines, the repository's `NOTICE` in the expected form starting in 2026.
- **`NopeUI/AboutScreen.swift`:** one line at the foot of the first section, under How to Use: string 306, `Text(verbatim:)` built from the bundled `NOTICE.txt`; VoiceOver label "Copyright 2026 <holder>" or "Copyright 2026 to 2027 <holder>"; identifier `settings.about.copyright`. The label is on the row's element (the text in an `HStack`, children ignored, static-text trait), not on the `Text`: with the label on the `Text` itself, or as its `accessibilityRepresentation`, the iOS 27.2 audit reported "Text clipped" for the line in every About test that audits after scrolling. `AboutScreenTests` gains two tests (the bundled notice reads in the expected form; the spoken words). `AboutBuildUITests` gains `testTheCopyrightLineEndsTheFirstSection`.
- **`NOTICE`, `NOTICE.txt`, `copyright.txt`:** unchanged; the newest dated release is 2026, so the form is "2026" alone. **`README.md`, "License":** "© 2026 Shackelford Creative, LLC".
- **`scripts/set-copyright-year.sh` (new):** writes the year (default: the newest dated `CHANGELOG.md` release) to `NOTICE`, `NOTICE.txt`, `copyright.txt` and the README line. Run on this tree: no change.
- **`scripts/check-repo.sh`:** the four places name the same holder and last year, that year is the newest dated release's, `NOTICE.txt` is a copy of `NOTICE`, and each line is in its form. **`scripts/test-check-repo.sh` (new):** 23 cases, incl. one failing tree per file and `set-copyright-year.sh`.
- **`scripts/check-store.sh`:** the form of `copyright.txt` (years with an en dash, no sign, a holder). `scripts/test-check-store.sh`: 15 new cases.
- **`scripts/build-site.py`:** `notice_holder()` accepts "2026" or "2026-2027"; #210's `copyright_years` and `copyright_notice` apply unchanged (they read `copyright.txt`, not this function).
- **Docs:** `docs/store/README.md` (the copyright field), `docs/RELEASING.md` (the year step in the release's last push, the archive check's new rule, and the one-time #210 step after 1.1.0).

### AGENTS.md

Applied word for word: decision 89's three texts (the selfie bullet, the "No AI or machine-learning frameworks" rule under "Code" after the C2PA bullet, the "Security checks" line, placed after the `check-security.sh` list) and decision 37's sentences, added to "Photos never linger" before the sentence on logs. "Name and wordmark" untouched. Decision 54 (3): see "Review".

## Handed to the integrator

1. **String catalog** (`Sources/NopeUI/Resources/Localizable.xcstrings`), comments as in the code: `Copyright %@ %@` and `Copyright %@ to %@ %@` (the About line's VoiceOver label). String 306 itself is verbatim, not a catalog string.
2. **Files outside K's list, edited because the change needs them:** `scripts/test-workflows.sh` (its fake archive gains the three bundle executables and a fake `otool`, or its archive cases fail the new rule); `scripts/ui-test-shards.txt` (the new UI test, iPhone shard 2, iPad shard 3); `llms.txt` (this file's line).
3. **`docs/TESTING.md`, "Quick checks"** (not K's): add `scripts/test-check-repo.sh` and `scripts/test-check-no-ai.sh && scripts/check-no-ai.sh`.
4. **`docs/api/`:** not regenerated here. `scripts/check-docs.sh` passes the DocC build and 100 % documentation coverage on this branch, but `--write` also brings in other groups' symbols missing from `int-1.1.0`'s copy (group R's disabled-color API), so the regeneration is left to integration. This branch adds `CopyrightNotice` (NopeCore) and `AboutScreen.copyrightID`, `copyrightLine`, `copyrightNotice`, `copyrightSpokenLabel(_:)` and `copyrightSpokenText(_:)` (NopeUI).
5. **Settings search** (`SettingsSearch.swift`): no change for part 1.

## Part 2 (after wave 3 is merged)

Everything else of group K in the plan (5.4b, 5.4c, 5.4d, 5.11), all of it wording or waiting on device checks:

- **#216 (3.73), the wording:** the Honesty entry, string 328 as decided (decision 88 (a)), in `NopeUI/HonestyScreen.swift`; the keywords "AI" and "machine learning" in `SettingsSearch.swift`; the scoped headline "No AI image processing in your RAW photos." in `store/metadata/en-US/` and `site/content/home.json`, where the marketing design places claims; the scope rule in `scripts/check-store.sh` and `scripts/site_checks.py`, each with a failing case for "No AI" without its scope; the site check that keeps the app's entry and the site's the same, with a passing and a failing case; the claim's row in `docs/store/README.md`, with `scripts/check-no-ai.sh` as its proof; `docs/design/marketing-1.1.md` brought in step (its keyword note on "ai" stays); the claim and its source in `docs/PRIVACY.md` or `docs/research/privacy-claims.md`; `HonestyLimitsUITests` finds the entry and search finds it by "AI"; the new check in `docs/SECURITY_AUDIT.md`; the screenshot caption after integration (5.4d).
- **#137 (3.14) and the Honesty and privacy text of #132 to #136** (strings 119 to 121), each written only as far as its device check passed (checks 13 to 17 and 19): the four limits in "What No App Can Remove" (decision 47 (a)); `docs/PRIVACY.md`, `docs/research/privacy-claims.md`, `docs/SECURITY_AUDIT.md` (check 11 and the new checks), the store claim table; new `HonestyLimitsUITests.swift`.
- **Other Honesty strings:** #139's string 132 and "cryptographically" at the first mention on the Honesty screen (3.17); #131's string 147; the Light Meter's entry of #184 if built; #168's string 176 beside Share with App Developers, its keywords and the site check (3.55); 3.74's sentence (string 329) wherever copies are described, and the sentence handed to MW for the topics `unprocessed` and `look`.
- **#183 (3.57):** the full-name sweep (decision 64 (a)) of Settings, the guide, the Honesty screen, the Welcome statements, the camera's sheets, the viewer and Photo Details, and of the documents; string 177 on About, the site's home and support pages and the store description, with the site check that compares them; translator comments; `scripts/localization_check.py` and its test; the UI tests that match changed text; AGENTS.md, "Name and wordmark", by design section 35.
- **#197 (3.64):** string 255 in `AstroControls.swift` (after IV) with its comment, the comment in `DriveStrip.swift`, `SettingsSearch.swift` and `App/Shared/SeriesActivity.swift`, the catalogs; the format chip's sentence checked and reworded if it claims RAW when RAW is off (decision 65); `astro` then quotes the string (MW).
- **The store text and home page (5.4d):** `subtitle.txt`, `promotional_text.txt`, `description.txt`, `keywords.txt`, What's New; decisions 77, 78 and 79; the RAW group's third statement (3.74) in `description.txt`, `README.md`'s status paragraph and `home.json`; `docs/store/README.md` and `docs/store/STORE-PAGE-PLAN.md` in step; `site/content/home.json`, `common.json`, `site/templates/home.html`, `scripts/build-site.py`, `site/tools/render-images.mjs`, `scripts/site_checks.py` and `scripts/test_check_site.py` (the marketing design's 7.5), `llms.txt`, `docs/design/nope-site.md`; the store's accessibility statements (4.2); the two custom product pages' files in `store/custom-pages/` with `scripts/check-store.sh` and `docs/RELEASING.md`.
- **From group AE (integrator, 2026-12-06):** the translator comments of the four `AstroText.endMessage` strings ("Astro finished. Frames saved: %lld" and the three "Astro stopped: …" ones) in `AstroControls.swift` and `Localizable.xcstrings` still say only "Announced to VoiceOver"; since AE they are also shown on Astro's card (its second line, until the next action). Comment only, no rewording; same pass as string 255.
- **From group X (integrator, 2026-12-06):** `testFormatsAndPrivacySwitchesFollowTheRules` in `App/NopeAppUITests/NopeAppUITests.swift` expects Sign Each Photo's note as it is now ("Photivra Nope Camera", since efc17d7e). If #183's sweep or another K change rewords that note, change the test line with it.
- **AGENTS.md:** rule 3's sentence on "Unprocessed RAW" (marketing decision 1), as recorded approved.
- **#209 remainder:** none in code; the About line is read in device check 42.

## Questions

None open. Decision 54 (3)'s floor sentence is recorded in the plan as approved word for word on 2026-12-05, and is now in AGENTS.md under "Vision settings" (see "Review").

## Tests

On the iOS 27.2 Simulator, slot 5, each test once (no retry, no second run):

- `build-for-testing` of `NopeApp` and of `NopeKit-Package`: pass.
- Unit tests (`NopeKit-Package`, coverage on): 2,352 tests pass (1 known issue, as before); `scripts/check-coverage.sh`: 100 % of lines and regions.
- UI tests, iPhone: 25 pass: `AboutBuildUITests` (9, with the new test), `FeedbackUITests`, `RateOrReviewUITests`, `testGuideOpensFromSettingsAndAbout`. iPad: the 9 `AboutBuildUITests` pass. The first iPhone run failed 5 About tests on "Text clipped" for the copyright line (the label on the `Text`); fixed as described above, then all passed.
- Script self-tests: `test-check-no-ai` 49, `test-check-archive` 39, `test-check-repo` 23, `test-check-store` 31, `test-workflows` 79, `test-run-all-tests` 43, `test-ci-scope` 135, `test-check-site` 165: all pass. `check-no-ai`, `check-repo`, `check-security`, `check-architecture`, `check-localization`, `ui-test-shards.sh check`: pass. `check-docs.sh`: the DocC build and 100 % documentation coverage pass (docs/api: see hand-off 4).
- Site: `check-site.sh --preview`: the static, manual, browser (axe) and Lighthouse checks pass; the Nu HTML Checker can't run on this Mac (no Java). The built JSON-LD publisher is unchanged.

## Review (2026-12-05)

Merged `int-1.1.0` at `69544d54` (group O). Changes made in the review:

- **AGENTS.md:** the texts of decisions 37 and 89 match the plan word for word, and nothing else had changed. Added decision 54 (3)'s floor sentence, as the plan records it, as one bullet under "Vision settings".
- **`scripts/check-no-ai.sh`, cases it missed:** the vendored C2PA wrapper (`Vendor/`), `Config/` and any `.xcconfig`, a module map (`link framework`), a versioned package manifest; an import with the name on the next line, after a block comment or in backticks; a header in quotes; the linker's other framework flags (`-needed_framework` and the like); the main classes of Natural Language, Speech and Sound Analysis by name, as for `NSClassFromString`; and any path with a letter outside ASCII, which git printed quoted, so that neither a model file nor an import under it was seen (paths are now read NUL-separated). A framework path in a string (`dlopen`, `Bundle`) and a Vision request named in a string were already found and now have cases. `scripts/test-check-no-ai.sh`: 67 cases. The real tree passes.
- **The built binaries**, checked by hand on this build: the app, both extensions, the watch app, their dylibs and `C2PAC.framework` link none of the frameworks and hold no path to one.
- **`NOTICE` writes "Copyright (C) 2026" twice** (its copyright line and the sentence on the brand files). `scripts/set-copyright-year.sh` changed only the first, so a 2027 release would have left the notice with two different years. It now writes every one, and `scripts/check-repo.sh` fails a notice whose mentions differ. `scripts/test-check-repo.sh`: 24 cases. No file's text changes while the year is 2026.
- **Copyright, checked and unchanged:** `scripts/check-repo.sh` compares with the newest dated release, not the clock, so nothing fails on January 1 without a release; `notice_holder()` in `scripts/build-site.py` reads one year or a range; pull request #210's changes to `scripts/build-site.py` apply to this branch unchanged.
- **Hand-offs taken here:** the two VoiceOver strings in `Localizable.xcstrings`; the two lines of `docs/TESTING.md`, "Quick checks". `scripts/test-workflows.sh`, the shard line and the `llms.txt` line were already on the branch.
- **`testGuideOpensFromSettingsAndAbout` failed on iPad** (it wasn't in part 1's iPad run): with the copyright line under How to Use, the iPad audit at the default size reported the footer after it as "Dynamic Type font sizes are partially unsupported" in three audits in a row (the line itself when it is a plain text); the same test passes on `int-1.1.0` without the line. That audit of About now skips the Dynamic Type check, as the About tests' own default-size audits do; `testBuiltFromCommitAtTheLargestTextSize` audits Dynamic Type on About, with the line, and passes on both devices.
- **Tests in the review**, iOS 27.2 Simulator: unit tests 2,371 pass (1 known issue), coverage 100 % of lines and regions; the 25 About, Feedback, Rate or Review and guide UI tests pass on iPhone and on iPad (iPad after the change above); every script self-test passes; `check-no-ai`, `check-repo`, `check-store`, `check-security`, `check-architecture`, `check-localization`, `check-manual` and the shard check pass; `test-check-site.sh` 165 pass and `check-site.sh --preview` passes up to the Nu HTML Checker, which needs Java.
- **For the integrator:** `scripts/check-docs.sh` stops on a documentation warning that is on `int-1.1.0` (`Sources/NopeUI/CaptureFeedback.swift:349`, a link to `PhotosOpenStatus`, which is in NopeCore), so `docs/api/` wasn't compared or regenerated here.

## Part 2: what was built (2026-12-07)

Built on the owner's instruction of 2026-12-07: don't wait for device checks, and never claim more than was verified. Proof used: checks 14 and 17 passed on the iPhone; 13 and 15 (sharing) and 19 (the DNG preview) passed simulated; 16's container scan was clean, with gaps the scan can't see. Checks 11, 13 and 15 by hand are not done. A sentence that rests on an unrun check is in its conservative form and listed under "Verify on TestFlight".

### The app

- **#183, the full name (decision 64 (a), design sections 24 and 35):** Settings, the guide, the Honesty screen, the Welcome statements, the camera's sheets, the viewer and Photo Details say "Photivra Nope Camera" on first use in a passage and "the app" after it; headings say "the app" ("What the App Never Does"). About 85 catalog keys renamed with their translator comments; the Swift literals and the tests that match them changed with them. "nope." stays only for the brand mark, the permission and Settings-app strings, quoted Siri phrases and the open questions below. The Siri answers, intents and Live Activity strings in `App/Shared` are outside the sweep. `scripts/localization_check.py` enforces the rule for the catalogs under `Sources/NopeUI/Resources/` (an allowlist of the kept keys and patterns); `scripts/test-check-localization.sh` has 11 new cases.
- **String 177:** About shows the pronunciation under the name (`AboutScreen.pronunciation`, one literal, hidden from VoiceOver as the name is read already); the site check compares the store description and the site with it.
- **Honesty (3.14, 3.17, 3.55, 3.73, 3.74; strings 116 to 121, 132, 147, 176, 328):** in What the App Never Does: No AI Image Processing (328) and A Preview Inside RAW Files (147) before Location; Sharing from the App (119) before the comparison entry; What the App Leaves on This iPhone (121, with iPad and device variants) and The Lock Screen Camera's Settings (120, the design's 39.6 text) before Apple Watch; The Light Meter (#184, `LightMeterText`) last. Signing Is Your Choice is string 132, with "cryptographically". String 176 is a note under Share with App Developers (`HonestyStatement` gains an optional note). After This Build and the Source: Copies Outside the App (116), Backups to a Computer (117, first sentence only: Apple's "About encrypted backups" supports it; the second sentence had no source) and Updates to the App (118). String 115 (Deleting Is Not Erasing) is not added: see Questions.
- **Settings search:** Honesty is found by "AI", "machine learning", "backup", "update", "shared", "App Store" and "downloads".
- **#197 (3.64):** string 255 in `AstroControls.swift` with its comment; the "Astro" comments in `AstroControls.swift`, `SettingsSearch.swift`, `App/Shared/SeriesActivity.swift` and the catalogs say "a series of single frames for stacking in other software".
- **Decision 65, the format chip:** the sentence that claimed RAW is shown only while RAW is chosen (`FormatChip.savesRAW`); with RAW off the sheet says the app saves only the copies it develops from one frame, with no frames merged.
- **From AE:** the four `AstroText.endMessage` comments say the lines are announced to VoiceOver and shown as the second line of Astro's card until the next action.
- **From X:** the Sign Each Photo line in `testFormatsAndPrivacySwitchesFollowTheRules` is "The signature names Photivra Nope Camera and its version as the maker.", as on `int-1.1.0`.
- **The manual:** 23 topics' `{ui:}` quotes follow the renamed keys; six topics went over 250 words with the longer name and were cut by a word or two of prose each (`unprocessed`, `interval`, `share-a-copy`, `siri-and-shortcuts`, `photo-not-saved`, `not-signed`); `manual.json` rebuilt.
- **Docs:** `docs/research/privacy-claims.md` claims 30 to 39 with sources (read 2026-12-07); `docs/PRIVACY.md` (what the app leaves, sharing, the Lock Screen copy, no AI, the RAW preview); `docs/SECURITY_AUDIT.md` (check 11: system search and the clipboard by hand; check 18: `check-no-ai.sh`; the sign-off lines); the full-name sweep of quoted interface text in `docs/TESTING.md`, `docs/research/` and `docs/design/ACCESSIBILITY.md`. Design records of earlier releases (BUILD-SPEC, finish-1.0, device-feedback-1.0, assistant-access, BRACKETING, SETTINGS-PLAN, pinch-lens) keep the strings as they were drafted.
- **AGENTS.md:** rule 3's "Unprocessed RAW" sentence (marketing decision 1) and the "Name and wordmark" sentence of design section 35, word for word.
- **Tests added:** `CopyDevelopmentTests` (NopeCore: one capture request per photo, each copy developed from that frame's RAW, each Astro frame saved in exactly the chosen formats; 12 cases), `HonestyLimitsCatalogTests` (NopeUI: the entries exist, no "safe", "secure", "guarantee", "protects your" or "private", "proof" only as "not proof", the No AI scope, the iPad variants), `StatusLineTests.theFormatSheetSaysRAWOnlyWhileRAWIsChosen`, `thePronunciationIsString177`, and `HonestyLimitsUITests` (3 UI tests: order and text, search, largest text size, right to left and Night Mode, with audits), added to the shards.

### The store text, the custom product pages and the home page (commit `de093c80`, merged)

#### The gating rule used

The owner's instruction of 2026-12-07 (don't wait for device checks; never claim more than was verified). A store or site sentence is in only if the proof its claim-table row names exists now: an automated test or check in the repository, a device check recorded in `docs/TESTING.md`, or the owner's device results of 2026-12-06 (checks 14 and 17 passed on the iPhone; 13, 15 and 19 passed simulated; 16's container clean). A sentence whose row names only the Honesty review (decision 26) is in, and listed below. Where the row's proof is missing, the design's "if the gate is open" form is used (the bullet removed, or its given fallback); no sentence was softened. A What's New line is in when its facts are covered by automated tests and its device check verifies something the line doesn't state; it is held when the line states what only the device check shows (a sound that plays, a file browser's thumbnail, use without a connection, the real Camera Control or watch).

#### What changed

- **`store/metadata/en-US/`:** `subtitle.txt` "Unprocessed RAW. No tracking." (29); `promotional_text.txt`, the design's 4.3 (168); `keywords.txt`, the 4.6 fallback list without `manual`, `astro`, `burst` (100 bytes); `description.txt`, the design's 4.4 with decisions 77 to 79: the pronunciation (string 177) on line 2, string 327 as the RAW group's second bullet, string 329 word for word as its fourth, the groups' new headings, and only the bullets whose claims are recorded (2,838 characters; 2,947 with the store-only last line).
- **What's New:** the tool doesn't publish that field, so the list is in `docs/RELEASING.md`, "What's New, by hand" (12 lines).
- **`README.md`:** the status paragraph gains string 329's sentence (3.74).
- **`store/custom-pages/`** (new): `privacy-first/` and `signing-first/` with `en-US/promotional_text.txt` (169 and 170) and `en-US/keywords.txt`, and a README with the table where the owner records each page's ID.
- **`scripts/check-store.sh`:** every custom page checked like the default page (promotional text, keywords from the keyword field and on one page only, screenshot sizes and counts); the scope rule for "No AI" in every `.txt` under `store/`. `scripts/test-check-store.sh`: 21 new cases.
- **Docs:** `docs/RELEASING.md` ("What's New, by hand", "Custom product pages, by hand"); `docs/store/STORE-PAGE-PLAN.md` (a 1.1.0 note; section 2's rows; section 8); `docs/store/README.md` (the claim table gains the recorded 1.1.0 claims C19, C21, C22, C24, C25, C28, the No AI claim C31 with `scripts/check-no-ai.sh` and `scripts/check-archive.sh` as proof, and the copies claim C32 with its unit test); `docs/design/nope-site.md` (sections 4, 10, 13 and 14.3).
- **The home page:** `site/content/home.json` (the keys of the design's 6.2 that can be shown now; the `groups` map gives each description heading its section), `site/content/common.json` (the pronunciation), `site/templates/home.html`, `site/templates/support.html` (the pronunciation under the h1), `scripts/build-site.py` (sections, the set-apart statements, the Honesty entry in the Limits section, the closing App Store link, the figures from `site/assets/home/manifest.json`, JSON-LD `screenshot` and the first sentence as `description`; source checks: the pronunciation equals the description's line 2 and the About screen's literal, the No AI entry equals the Honesty catalog's, each sentence of the App Store totals entry is in the policy, each tagline part has its sentence; `CLAIM_IDS` gains the recorded claims), `site/tools/render-images.mjs` and `site/assets/social.png` (the promise and the scoped sentence), `scripts/site_checks.py` (a "home" group: the 7.5 checks 1 to 9 and the repository `llms.txt` address of 10; the No AI scope rule on every page; the font check lets IPA through only inside `lang="en-fonipa"`), `scripts/test_check_site.py` (new cases, each failing, plus passing ones).

#### Verify on TestFlight

Sentences in now that rest on a check not yet run by hand, or on the Honesty review:

1. Description, promotional text, signing-first promotional text, site lede: "cryptographically" (C21, M9): the Honesty review (decision 26) on the TestFlight build.
2. Description: "Anyone can check a signature. It shows whether the file has changed since it was signed, and names Photivra Nope Camera and its version as the maker." (C21): the same review.
3. Description, What's New: "Share a copy without its optional details. The picture data is the same, and the photo in your library isn't changed." / "Share a copy without its optional details from the Last Photo viewer. Choose how in Settings › Privacy › When Sharing." (C24, M12): device check 15 by hand (simulated 14/14 and 6/6 passed).
4. What's New: "A name the app gives a shared copy has no date unless the file holds one.": device check 13 by hand (simulated passed).
5. What's New: "Appearance: nine color themes, or your own two colors, from the last tile in Q.": device check 20.
6. What's New: "A new photo shows at once as saving, and is marked saved only when the save is confirmed." and "You can take the next photo while the last one is still saving.": device checks 3, 4 and 12.
7. What's New: "Apple Watch: one clear status at a time.": device checks 29 and 30.
8. What's New: Shooting Modes, Level, clean view and Night Mode's time and battery, the three Honesty limits (decision 26, check 18), Send Feedback and Report a Problem (device check 22): each feature's device check.
9. Site: the pronunciation's IPA is drawn by the fallback font (Inter's subset has no IPA): look at it on an iPhone and a Mac.

Held back (the design's open-gate form), each to add when its check is recorded in `docs/TESTING.md`:

- RAW group: "There is no digital zoom. Pinch to switch lenses: the picture is never enlarged or cropped." (M1, "Pinch to switch lenses on a device").
- RAW group: "Each RAW file holds a small preview, so file browsers can show a thumbnail. What's in This Photo lists it." and the What's New line "RAW files hold a small preview, so file browsers can show a thumbnail." (M11, device check 19 by hand: Finder and Files).
- Signing group: "After each save, the app says whether the photo was signed." (M17, the Secure Enclave signing check on a device); the signing-first page's image 3 goes with it.
- The whole group "MANUAL WHEN YOU WANT IT" and its site section, and the keywords `manual`, `astro`, `burst` (M2 "Manual controls on a device", M3 "Bracketing" and "Astro helper on a device"; with both open the design removes the group, so its Light Meter (M14, check 33), Night Mode (M4) and Appearance (M15) bullets go with it). `home.json` has no `manual` section entry yet: adding the group back fails the build until one is added (`manualHeadline`, `manualLede` of the design's 6.2, with claims C14, C15 once recorded).
- Devices group: "Open the camera from the Lock Screen, Control Center or the Action button." (M5), "On iPad, the app works in both orientations and in a window beside other apps." (M6), "Siri and Shortcuts can use the app only if you turn on Assistant Access. It is off by default." (M8); the watch bullet is M7's fallback without "or start and stop a burst" (#181's device check).
- FOR EVERYONE: "Help, a manual inside the app, explains each feature and setting, with search. It works without a connection." (M18, device check 38).
- What's New: Shutter Sound (device checks 1 and 2), Help (38), RAW preview (19), Light Meter (33), "Apple Watch: start and stop a burst from the watch." (29, 30), Half-press (10).

#### For the integrator

- **The app strings the site checks read** are on this branch: `AboutScreen.swift` must hold exactly one literal `"Photivra (foh-TIV-ruh, /foʊˈtɪvɹə/)"`, and `Honesty.xcstrings` must hold "No AI Image Processing", string 328's text, and one entry starting "The App Store gives the developer totals".
- **`docs/design/marketing-1.1.md`** is on `plan-1.1.0` only. To bring it in step: 4.4's third bullet is string 329 and 327 is a RAW bullet; 4.6's keywords are the fallback list until M2 and M3; the pictures are WebP and PNG, no AVIF (7.3, 7.5 item 5), as the owner decided for the manual; the keyword note on "ai" stays.
- **The home page's pictures:** `site/tools/render-images.mjs` has no `--home` mode yet. When the store set is captured (5.6), add one that writes each section's picture (the capture without its caption band, at about 240 and 480 px wide, WebP and PNG) and `site/assets/home/manifest.json` (`figures` → number → `source` (the store file), `caption` (from `store/screenshots/captions/en-US.json`), `alt`, `width`, `height`, `files` with each file's type, width and SHA-256); the build and checks already read that format (`add_home_figure` in `scripts/test_check_site.py` is an example), and the size budgets apply.
- **Site-only wording for the owner's review** (as group MS's were): the keys of `home.json` from the design's 6.2, and two not in it: `everyoneLink` ("Accessibility", the link under For everyone) and `closing` placed beside the repository link only when the app is available.
- **HTML validation:** `scripts/check-site.sh --preview` stops at the Nu HTML Checker on this Mac (no Java runtime); `--static-only` passes (promises, links, search, truth, size, manual, home). CI runs the validator.
- **`llms.txt`:** unchanged here (it already holds the site's address); the site's `/llms.txt` is group MS's and unchanged.

### Tests (part 2)

On the iOS 27.2 Simulator, slot 1, at background priority:

- `build-for-testing` of `NopeApp` and of `NopeKit-Package`: pass.
- Unit tests (`NopeKit-Package`, coverage on): 2,504 tests pass (1 known issue, as before); `scripts/check-coverage.sh`: 100 % of lines and regions. Fixed on the way, not rerun: `CopyDevelopmentTests` asked for 3 Astro frames, which isn't a frame count (now 5) and its arguments needed `nonisolated`; three tests that matched the old names (`DeviceFeedbackTests`, `SaveQueueSpotTests`, `PhotoDetailsTextTests`: "developed by nope." ended with the name's period).
- UI tests: the 41 tests whose code or text changed, with the About tests, the guide test and every Honesty test, on iPhone and iPad. First run: iPhone 37 of 41 and iPad 39 of 41 passed. Fixed: `testDetailsEveryTagPage` (the HEIF row needs a scroll now that the footer is longer); `HonestyLimitsUITests` (each search word gets a fresh launch: on iPad, a second search in one launch left the app never reporting its animations done, so every step waited a minute; the test scrolls to Honesty when "AI" puts it below the first screen of results; at the largest text size an entry is taller than the screen, so the test checks that it is on screen, not its center, and swipes fast while the entry is far). Their runs after the fixes pass on both devices. Times are in `scripts/ui-test-shards.txt`.
- Scripts: `test-check-localization`, `check-localization` (7 catalogs), `test-check-store`, `check-store`, `check-security`, `check-architecture`, `check-no-ai`, `test-check-no-ai`, `check-repo`, `check-manual` (77 topics), `test-check-manual` (180), `ui-test-shards.sh check`: pass. `test_check_site.py`: 249 pass and 6 fail; the same 6 fail on `int-1.1.0` (the captured-picture cases: the watch pictures of group MP aren't in the cases' manifest), so they go to the integrator. `check-site.sh --static-only` stops on the same manual pictures through the site's manual check.

### Verify on TestFlight (the app's strings)

The fork's list above covers the store and the site. In the app:

1. **String 119, Sharing from the App:** device check 15 by hand (AirDrop, Messages, Mail, Files); simulated passed.
2. **String 121, What the App Leaves on This iPhone:** device check 16 by hand for what the container scan can't see: system search (Spotlight) and the clipboard (`docs/SECURITY_AUDIT.md`, check 11).
3. **String 147, A Preview Inside RAW Files:** device check 19 by hand (Finder and Files show the thumbnail); simulated passed.
4. **String 120, The Lock Screen Camera's Settings:** a change made in the app reaches the Lock Screen camera, and the note shows when it hasn't.
5. **The Honesty review (decision 26, device check 18) on the TestFlight build:** strings 328 (No AI), 132 ("cryptographically"), 116, 117, 118, 176, 255 (Astro) and the format sheet's RAW-off sentence.
6. **String 177:** the pronunciation on About at the largest text size and with VoiceOver (hidden; the name is read).

### Questions for the owner: answered on 2026-12-07

The owner took each recommendation on 2026-12-07:

1. **String 115, Deleting Is Not Erasing:** stays out of 1.1.0; the three sourced limits ship.
2. **The compare view's labels:** "This App Only", "This app: %@" and "Split: %@ this app, %@ phone processing" (iPad and device variants with them), with translator comments saying "this app" is Photivra Nope Camera. Applied in `ComparisonScreen.swift`, `Localizable.xcstrings`, `ComparisonUITests`, the manual's `compare` topic, and taken off the allowlist in `scripts/localization_check.py`.
3. **"How to Use nope."** stays: the guide's title, its card and the search keyword (kept on the allowlist).
4. **What's New:** the lines whose facts automated tests cover stay; they're verified on TestFlight before submitting.
5. **Site:** the "Accessibility" link under For everyone, and "Download on the App Store" as the closing link (already in `home.json` as `everyoneLink` and `closing`).

After the answers (2026-12-07), once each: `test-check-localization`, `check-localization`, `test-check-store`, `check-store`, `check-manual`, `check-repo` pass; the 5 `ComparisonUITests` pass on iPhone and iPad; `test_check_site.py` 249 pass and the same 6 captured-picture cases fail as on `int-1.1.0`, and `check-site.sh --static-only` stops on the same manual pictures (group MP).

### Review changes (2026-12-07)

Owner answers of 2026-12-07 after the review:

- **A. The strings in `App/Shared` keep "nope." for 1.1.0:** the Siri answers, the Shortcuts descriptions, the Live Activity lines and the "Open nope." control. The sweep is issue #227 (milestone 1.2.0), which lists the 45 strings. The exception belongs in the name rule of `docs/design/release-1.1.md`, section 35; that file is on `plan-1.1.0` only, so the integrator adds: "Exception for 1.1.0 (owner, 2026-12-07): the strings in `App/Shared` (Siri answers, Shortcuts descriptions, the Live Activity and the Open nope. control) keep "nope."; issue #227 rewords them in 1.2.0."
- **B. What's New:** the clean view line is "Clean view hides the status bar. Night Mode shows the app's own red time and battery." (`docs/RELEASING.md`; no test or store file held the old line).

From the review: `docs/RELEASING.md` says the What's New lines are covered by automated tests and that the "Verify on TestFlight" list is run before pasting; the manual's `honesty-screen` heading and index say "What the App Never Does"; `open-the-camera` names the app in full; `docs/PRIVACY.md` (two places) and `docs/TESTING.md` quote the strings as they ship; `scripts/manual_tool.py` fails "nope." alone in a topic's own words (quotation marks, `{ui:}` quotes and the item names How to Use nope. and Open nope. are exempt), with two failing and two passing cases in `scripts/test-check-manual.sh`; `manual.json` rebuilt.

### Hand-offs

- **MW:** `astro` quotes string 255 with `{ui:}`; `unprocessed` and `look` use string 329's sentence ("the app develops each copy from the same single frame, with no frames merged"); `honesty-screen` quotes 328.
- **Integrator:** `docs/design/marketing-1.1.md` on `plan-1.1.0` (see the fork's notes); `docs/api/` regeneration (new: `AboutScreen.pronunciation`, `FormatChip.savesRAW(_:)`, `HonestyStatement.init(title:text:note:)`); `docs/TESTING.md`, "Quick checks", needs nothing new from part 2; the What's New line on Shooting Modes lost "The Burst Limit setting is gone; Start Burst stays." because `scripts/check-repo.sh` forbids the removed setting's name outside `CHANGELOG.md` (issue #180): say it in App Store Connect by hand if wanted.
- **Integrator, site tests:** the six captured-picture cases of `scripts/test_check_site.py` fail on `int-1.1.0` too (group MP's watch pictures under `Sources/NopeUI/Resources/Manual/images/` aren't in the cases' manifest).
- **Device checks:** the TestFlight list above and the fork's list.

## Integration (2026-12-07)

Merged into `int-1.1.0` after group MP, with no conflict. Applied by the integrator:

- `watch-remote`: "It takes no photos:" (one word cut), and MP's `watch-ready` picture with its
  site images (`site/assets/help/`, `node site/tools/render-images.mjs --manual`); `manual.json`
  rebuilt.
- `docs/api/` exported.
- `plan-1.1.0`: section 35's exception for `App/Shared` in `docs/design/release-1.1.md`, and
  `docs/design/marketing-1.1.md` in step (strings 327 and 329 in the RAW group, the fallback
  keywords, WebP and PNG without AVIF).
- The audit coverage table lists the three `HonestyLimitsUITests` tests.
- `scripts/test_check_site.py`: a captured picture is added to the repository's manifests instead
  of replacing them, so the six cases pass with MP's pictures (253 pass).
