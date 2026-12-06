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

Applied word for word: decision 89's three texts (the selfie bullet, the "No AI or machine-learning frameworks" rule under "Code" after the C2PA bullet, the "Security checks" line, placed after the `check-security.sh` list) and decision 37's sentences, added to "Photos never linger" before the sentence on logs. "Name and wordmark" untouched. Decision 54 (3) is not applied; see "Questions".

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
- **AGENTS.md:** decision 54 (3) once its exact text is recorded (see "Questions"); rule 3's sentence on "Unprocessed RAW" (marketing decision 1), as recorded approved.
- **#209 remainder:** none in code; the About line is read in device check 42.

## Questions

1. **Decision 54 (3), "Vision settings".** The plan records 54 (a) as approving "the floor for disabled controls" with decision 51, but not the exact sentence, and no 2026-12-05 approval of "Disabled text and symbols keep at least 3:1 contrast against what is behind them, measured, in the normal colors and in Night Mode; with Increase Contrast, 4.5:1 outside Night Mode." Per the brief, AGENTS.md is edited only with text the plan records as approved, so it isn't written. Recommended: record the sentence as approved in the plan, then apply it (one bullet under "Vision settings").

## Tests

On the iOS 27.2 Simulator, slot 5, each test once (no retry, no second run):

- `build-for-testing` of `NopeApp` and of `NopeKit-Package`: pass.
- Unit tests (`NopeKit-Package`, coverage on): 2,352 tests pass (1 known issue, as before); `scripts/check-coverage.sh`: 100 % of lines and regions.
- UI tests, iPhone: 25 pass: `AboutBuildUITests` (9, with the new test), `FeedbackUITests`, `RateOrReviewUITests`, `testGuideOpensFromSettingsAndAbout`. iPad: the 9 `AboutBuildUITests` pass. The first iPhone run failed 5 About tests on "Text clipped" for the copyright line (the label on the `Text`); fixed as described above, then all passed.
- Script self-tests: `test-check-no-ai` 49, `test-check-archive` 39, `test-check-repo` 23, `test-check-store` 31, `test-workflows` 79, `test-run-all-tests` 43, `test-ci-scope` 135, `test-check-site` 165: all pass. `check-no-ai`, `check-repo`, `check-security`, `check-architecture`, `check-localization`, `ui-test-shards.sh check`: pass. `check-docs.sh`: the DocC build and 100 % documentation coverage pass (docs/api: see hand-off 4).
- Site: `check-site.sh --preview`: the static, manual, browser (axe) and Lighthouse checks pass; the Nu HTML Checker can't run on this Mac (no Java). The built JSON-LD publisher is unchanged.
