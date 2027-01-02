# Testing

Every change ships with tests (AGENTS.md, "Full test coverage"). This page says how to run them.
Local toolchain: Xcode 27.2 with the iOS 27.2 Simulator. The app supports iOS and iPadOS 26.0
and later, and its Apple Watch app watchOS 26.0 and later (issue #78).

## Run every test locally before CI

Every test that CI runs is run and verified locally before a branch is pushed for a CI run or
merged to `main` (AGENTS.md, "Pull requests and releases"). The maintainer runs them on their Mac
with one command, which runs what GitHub Actions runs, in CI's order:

```sh
scripts/run-all-tests.sh                  # everything a pull request runs in CI
scripts/run-all-tests.sh --site           # and the site's checks, when a change touches the site
scripts/run-all-tests.sh --oldest-os      # and the iOS 26 and watchOS 26 jobs, when their runtimes are installed
scripts/run-all-tests.sh --from ui-tests  # after a fix: that step and the ones after it
scripts/run-all-tests.sh --only docs      # one step
scripts/run-all-tests.sh --list           # the steps, and the CI jobs each one stands for
scripts/run-all-tests.sh --dry-run        # the commands, without running them
scripts/run-all-tests.sh --affected <base>   # while building: only what the change can affect
```

Run it when the Mac is otherwise idle: the UI tests are sensitive to load.

| Step | What it runs | CI job |
|---|---|---|
| `repo-checks` | Every command of `repo-checks.yml`, in its order (the quick checks below) | `repo-checks` |
| `unit-tests` | The coverage gate's and the tag dumper's tests, the NopeKit unit tests and the app's unit tests (the `NopeUI` scheme) with coverage on `build.yml`'s iPhone Simulator, `scripts/check-coverage.sh` ("Unit tests and coverage"), and the store page tool's tests (`swift test --package-path Tools/StorePage`) | `unit-tests-run`, `unit-tests` |
| `file-compat` | `scripts/check-file-compat.sh` on the unit tests' fixtures, when `c2patool` and `exiftool` are on `PATH` (`scripts/install-file-validators.sh`, "External validators"); otherwise skipped | `file-compat` |
| `package-consumer` | `Tools/PackageConsumer` built for a generic iOS device, from its own folder, with plain imports of the package's six products (`docs/PACKAGE.md`; issue #202). No Simulator | `package-consumer` |
| `example-app` | `Examples/ExampleCamera` built for a generic iOS device, then `scripts/check-brand.sh --products` on the built `ExampleCamera.app` (issue #206). No Simulator. | `example-app` |
| `ui-build` | One `build-for-testing` of the app and its UI tests, and the launch screen checks of the built app | `ui-build` |
| `ui-tests` | Every iPhone shard (`scripts/run-ui-test-shard.sh`) | `ui-tests 1/8` … `8/8`, `ui-tests` |
| `ui-tests-ipad` | Every iPad shard, without any test the iPad jobs skip (read from `build.yml`; none now) | `ui-tests-ipad 1/7` … `7/7`, `ui-tests-ipad` |
| `ui-tests-watch` | The watch app's build and UI tests, every shard in one run (`scripts/run-watch-ui-tests.sh`) | `ui-build-watch` and the three `ui-tests-watch` jobs |
| `docs` | `scripts/check-docs.sh` | `docs-run`, `docs` |
| `site` (`--site`) | The site's tools, `scripts/test-check-site.sh` and `scripts/check-site.sh --preview` ("The website") | `site build and checks` |
| `unit-tests-ios26`, `ui-tests-ios26`, `ui-tests-watch-watchos26` (`--oldest-os`) | The iOS 26 and watchOS 26 jobs, each when its runtime is installed (it isn't downloaded here; `xcodebuild -downloadPlatform iOS -buildVersion 26.5` adds it); otherwise skipped | none: the release's iOS 26 run (docs/RELEASING.md); CI has no iOS 26 job since issue #280 |

The devices and any iPad skip are read from `build.yml`, so a change there reaches the script.
`scripts/test-run-all-tests.sh`, in `repo-checks`, fails when a job of `build.yml`,
`repo-checks.yml` or `pages.yml` has no step in the script and no stated reason why not, or a step
stands for no job. The jobs with no step: `release-checks`,
the Release builds checked for networking code, Debug-only tools and the notices, run by hand
before a release (docs/SECURITY_AUDIT.md); `scope`, which decides which jobs a
change needs and isn't a test; the site's dependency review, which
GitHub runs on a pull request; and the site's deploy, which publishes.

It stops at the first failure with the step's name, the path of its log and its result bundle,
prints a table of the steps and their times at the end, and exits 0 only when every step that ran
passed; a skipped step is listed as skipped. Its logs, result bundles and builds are in
`build/run-all-tests` (`NOPE_RUN_ALL_DIR` sets another directory), and `--from` and `--only`
reuse the build of an earlier `ui-build` there. It runs in the working tree and posts nothing to
GitHub. Where it differs from CI, on purpose: there is no second run after an infrastructure
failure (each UI test runs once, with no retry, here and on CI alike); the runner's wait for a runtime remount is off. Here as on CI the builds use
the published C2PA library (c2pa-swift-offline) that `Package.swift` pins by checksum.

How long a full run takes: not measured yet. The time of the first full run on the maintainer's
Mac is recorded here.

A failure is fixed, not rerun until it passes, and a test that passed only on a second try counts
as a failure: the script runs each UI test once, so locally there is no second try, and CI has
none either ("Flaky tests").
The full run repeats after each fix until it is clean; only then does the branch go to CI.

`scripts/owner-mac-ui-proof.sh` is the full UI run of a release's final commit ("The Mac proof and
the smoke tests"): it runs every UI shard and the watch tests in a clean checkout of a commit that
is already on GitHub, and then posts the `ui-tests (owner Mac)` status. When that status is on the
pull request's head before its CI run starts, CI skips the UI shards and the watch tests and runs
the smoke tests instead. To use it before CI, push the commit to a branch that starts no workflow,
run the script there, and only then move the pull request's branch to that commit.

### Run the tests a change affects

A test runs once for each version of the code it tests. While a change is built, its branch runs
only what the change can affect; the whole suite runs once, on the final commit.

```sh
scripts/run-all-tests.sh --affected <base>            # what changed since the base, such as origin/int-1.1.0
scripts/run-all-tests.sh --affected <base> --dry-run  # the choice and its reasons, and the commands
python3 -I scripts/affected_tests.py select <base>    # the choice alone
```

The repository checks, the unit tests with the coverage gate, `file-compat`, `package-consumer`,
`example-app` and `docs` always run; they take minutes. The UI steps follow `scripts/affected_tests.py`, which reads the paths changed
since the base (committed, uncommitted and untracked) and gives each the first rule in
`scripts/affected-tests-rules.txt` that matches it:

- `full`: code every screen uses (the camera screen and its layout, the design tokens, the button
  styles, the camera model's core and its intents, the settings the capture path reads, the
  simulated camera and launch hooks the UI tests run against, the app
  target's wiring, the shared test helpers, the scripts that run the UI tests, `build.yml`'s
  devices, the package and its dependencies). Every iPhone and
  iPad shard and the watch tests run, as in a full run.
- `tests`: an area. Only the UI test files the rule names run, in one run on the iPhone Simulator
  and one on the iPad Simulator (`scripts/run-ui-test-shard.sh --only`); a watch path runs the
  watch tests. A changed UI test file runs its own tests, unless another UI test file calls one of
  its functions or names one of its types (a non-private member); then everything runs.
- `none`: documents, the site, the store text, the workflows, the unit tests (which always run),
  the example app and `Tools/PackageConsumer` (their builds always run), and the scripts no UI
  test uses.
- `texts`: a String Catalog. Its changed texts are traced to their screens ("When only texts change",
  below).
- A path that no rule names runs everything: the last rule is `full *`.

Each path's line in the output says which rule chose it and what it runs. `python3 -I scripts/affected_tests.py check` (in `scripts/test-affected-tests.sh`, part
of `repo-checks`) fails when a rule names a UI test file that doesn't exist, has an unknown kind,
or the last rule isn't `full *`. When a new screen or test file is added, add its rule.

What this doesn't replace: the full local run (`scripts/run-all-tests.sh`, or the Mac proof) on the
final commit before the release pull request. A test the rules didn't choose runs there; a failure
found there is fixed like any other, and the rule that missed it is corrected in the same fix.

#### When only texts change

By the maintainer's decision of 2026-12-25, from 1.3.0 on, a change of texts runs the tests of the
screens that show them, not the whole UI suite. All unit tests and repository checks always run.

`scripts/affected_tests.py` compares the String Catalogs with the base and traces each text that was
added, removed or changed (a translator comment alone is no change):

- Every Swift file that holds the text counts as changed, by its own rule in
  `scripts/affected-tests-rules.txt`. A text that was removed or reworded is looked up in the code of
  the base too.
- Every UI test that names the old or the new text, or a part of it of at least 8 characters, runs too,
  whether it names it itself or through a helper.
- **What can't be traced runs everything:** a text that no Swift string holds (a permission prompt, a
  Siri phrase, a text built from parts), one held by a file that draws nothing itself (a list of texts
  such as `VideoText.swift`), one on a view every screen shares, one that the tests' setup names, a
  catalog with any other change, and a run that doesn't know the base.

Tracing goes as far as a change of the same Swift file does: a view drawn inside another file's screen
runs the tests its own rule names. Measured on 2026-12-25 with 80 texts picked at random
from each of the app's two catalogs: 134 of the 160 were traced, and the other 26 run everything. Of
about 900 UI tests, a traced text runs a median of 36 (`Honesty.xcstrings`) or 49
(`Localizable.xcstrings`), and at most 690.

**After the full run has passed.** When the only change after a release's full run is to texts, with the
code that shows them, and the script doesn't choose everything, run on its commit all unit tests, the
repository checks and the chosen UI tests on iPhone and iPad
(`scripts/run-all-tests.sh --affected <the commit of the full run>`). The full run isn't repeated before
the merge. Record both commits and the results in this file. The run on `main` after the merge still
covers the whole suite on the final app, and must pass before the App Store submission.

GitHub doesn't apply this by itself: a push to a pull request that is ready starts the full suite when
the app changed, because its required checks count only results of the same app. Merging before that
run ends is the maintainer's decision. A hot release takes no change to interface text, as before.

## Quick checks (seconds, no build)

```sh
scripts/check-repo.sh
scripts/test-check-repo.sh
scripts/test-check-security.sh && scripts/check-security.sh
scripts/test-check-no-ai.sh && scripts/check-no-ai.sh
scripts/test-check-architecture.sh && scripts/check-architecture.sh
scripts/test-check-localization.sh && scripts/check-localization.sh   # also that the translator comments in the code and the catalogs match
scripts/test-check-coverage.sh
scripts/test-dump-tags.sh   # macOS only: the tag dumper's TIFF walker
scripts/test-check-file-compat.sh
scripts/test-check-launch-screen.sh && scripts/check-launch-screen.sh   # add a built .app to check its Info.plist
scripts/test-build-icon.sh   # the icon files are what docs/design/icon.html builds (scripts/build-icon.sh), and the mark is centered (scripts/check-icon-balance.sh)
scripts/check-icon-render.sh   # macOS with Xcode only, not in CI: the icon as Icon Composer's ictool draws it; skipped without ictool
scripts/test-check-app-store-id.sh
scripts/test-count-design-screens.sh   # the design screen counts (docs/design/README.md)
scripts/test-owner-mac-proof.sh   # the content key, the proof check and the proof dry run
scripts/test-ci-scope.sh   # which changes run which build jobs, and build.yml's scope rule
scripts/test-run-all-tests.sh   # scripts/run-all-tests.sh has a step for every CI job, and runs
scripts/test-workflows.sh   # the release workflows' rules, and the archive, source commit and upload scripts
scripts/test-check-store.sh && scripts/check-store.sh   # the store page check
scripts/test-check-honesty-review.sh && scripts/check-honesty-review.sh   # the strings that wait for the Honesty review; --list names them, and a release fails while one waits
scripts/test-check-archive.sh   # the archive check, the source commit in every bundle included
scripts/test-check-no-networking.sh   # macOS with Xcode only: the networking check on small dylibs, an empty one included
scripts/test-check-manual.sh && scripts/check-manual.sh   # the user manual ("The manual" below)
```

Before the release build, `scripts/check-app-store-id.sh` must pass: it fails while
`AboutScreen.appStoreID` is `nil`, and 1.0.0 ships with its Rate or Review row. It isn't run on
pull requests, because the id exists only once the app's App Store Connect record does
(`docs/SECURITY_AUDIT.md`, check 7).

`check-security.sh` reads tracked files only (`git ls-files`), so stage new files before running
it.

## The website

The public site (`docs/design/nope-site.md`) has its own build and checks, separate from the app's
CI: the `site` workflow (`.github/workflows/pages.yml`) runs them on pull requests that touch the
site or its sources, and before every publication.

```sh
(cd site && npm ci --ignore-scripts)   # once: the pinned Tailwind CLI and check tools
scripts/test-check-site.sh             # each build rule and check, with a passing and a failing case
scripts/check-site.sh --preview        # build, then every check; --static-only skips Chrome and Java
```

`check-site.sh` builds `_site/`, then runs `scripts/site_checks.py` (the site's promises, links,
search tags, truth rules and size budgets), the Nu HTML Checker (needs Java 11 or later; set `JAVA`
to use another one), a page load with axe-core in headless Chrome for every page (a sample of the API reference's) in both themes at
1280 and 320 pixels (`site/checks/browser-checks.mjs`), and Lighthouse on the mobile profile with
the floors of the design, section 14.3 (`site/checks/lighthouse.mjs`). Everything runs against
`127.0.0.1`. Without `--preview` the build also refuses an unfinished policy; `--preview` skips only
that rule, and the policy's version and dates while it is unfinished (`docs/RELEASING.md`).

The `site build and checks` job is path-filtered, so it isn't a required status check: a pull
request that touches none of its paths never runs it and would wait for it forever. A change to a
string of `App/NopeUI/AccessibilitySettingsView.swift` runs it too, and fails it when a
sentence of the accessibility page is no longer one of that screen's strings, until
`site/content/accessibility.json` is updated to match.

**The manual's pages, `/help/`** (release 1.1.0; `docs/design/manual-1.1.md`, section 10) are
built by `scripts/site_manual.py` from `manual/`, through the same `manual_tool.load_manual` call
as the app's Help, so a topic gets its page, its Markdown copy, its line in `/help/index.json` and
`/llms.txt`, and its A to Z entries as soon as it is in the manual's output. `site_checks.py`'s
`manual` group checks that each topic page's text, title, summary, hash, structured data and
Markdown copy are its topic's, the help pages' landmarks, headings, titles, descriptions, links and
budgets, and that nothing stray is under `help/`; `check-site.sh` then runs
`scripts/check-manual.sh --site _site`, which compares each page's hash with the app's file. The
browser checks run every help page; Lighthouse runs `/help/`, one task topic and `/help/a-z/`. A picture is on a page once group MP has captured it and
`node site/tools/render-images.mjs --manual` (run in `site/`) has written its site images to
`site/assets/help/`; until then a step has no picture, on the site as in the app.

**The package's reference and guides, `/developers/api/`** (release 1.2.0, decision 197) are built by
`scripts/site_api.py` from the committed `docs/api/*.md`, `docs/BUILDING-YOUR-OWN-CAMERA.md` and
`docs/BUILDING-AN-INTERFACE.md`: a page per module, a page per stable top-level declaration with its
members, and a page per guide. The not-promised tier and internal symbols have no page.
`site_checks.py`'s `developers` group works out each page's text from its committed file a second way
and compares them, and fails on a stray or missing page, a declaration its module doesn't list, or an
id used twice; the sitemap and `/llms.txt` checks cover the new pages too. A comment or guide with
Markdown the builder doesn't know stops the build, naming the declaration. The browser checks load a
sample of the declarations, the two largest and the longest-named of each module
(`site/checks/api-sample.mjs`), since those pages share one template; to load every one:

```sh
node site/checks/browser-checks.mjs _site --all
```

Their code samples are colored in the build by highlight.js (`site/tools/code-colors.mjs`, tested by
`site/tools/code-colors.test.mjs`). The build stops when coloring changes a sample's text or a fence
names a language the site doesn't color; axe checks the colors' contrast on the sampled pages.

The support page's identity chart for picture styles (issue #362) is written by
`scripts/site_style_chart.py`; `scripts/test_site_style_chart.py` checks each of its 262,144 pixels.

`scripts/test-check-site.sh` runs the builder's unit tests, `scripts/test_site_api.py`. Measure their
coverage with [coverage.py](https://coverage.readthedocs.io/) (100%, lines and branches):

```sh
python3 -m coverage run --branch --include=scripts/site_api.py scripts/test_site_api.py
python3 -m coverage report --show-missing --fail-under=100
```

Lighthouse's `robots-txt` audit is skipped: Lighthouse fetches `robots.txt` from inside the page,
and the site's Content-Security-Policy (`default-src 'none'`) blocks that fetch, so the audit
reports a CSP violation rather than anything about the file. `site_checks.py` checks the file's
lines instead.

The browser checks also judge the WCAG 2.2 AA rules axe doesn't (#322): every focusable element
shows its focus outline and isn't hidden while focused, targets are 24 px or spaced as 2.5.8 allows,
the current page's bar is whole (#215), nothing moves, and nothing scrolls sideways at 640 px or with
the reader's text spacing at 320 px. The rules are in `site/checks/page-rules.mjs`;
`scripts/test-check-site.sh` runs their unit tests (`page-rules.test.mjs`) at 100% line and branch
coverage.

**Manual pass of the site** (design, section 9: VoiceOver in Safari on iPhone and on a Mac,
keyboard only, 200% and 400% zoom, 320 px wide, both themes, print preview at Letter and A4):
keyboard, zoom, reflow, text spacing, target size, motion, forced colors and print were checked
in a browser on 2026-12-21, with a result per criterion and template in
[`docs/research/site-wcag-pass.md`](research/site-wcag-pass.md). VoiceOver on an iPhone and a Mac
is not yet done; record its date, devices and result there.

## The manual

The user manual, Help in the app and `/help/` on the site, has one source: `manual/`
(`docs/design/manual-1.1.md`, section 8). One Markdown file per topic in `manual/en-US/`, in a
fixed subset, with a header naming what the topic covers and the tests that prove it;
`manual.json` holds the groups and their topics, `gates.json` the gates, `shots.json` the
pictures, `facts.json` the values the code decides, `settings.json` the words of each named
setting's place, and `released-ids.txt` the identifiers that have shipped. `manual/FORMAT.md`
specifies the source, the app's file and what the site reads.

```sh
scripts/build-manual.py          # write the app's file from manual/ and the String Catalogs
scripts/test-check-manual.sh     # each rule of the check, with a passing and a failing case
scripts/check-manual.sh          # the committed file and every rule; seconds, no build
```

`scripts/build-manual.py` writes `App/NopeUIResources/Manual/en.lproj/manual.json`. Run it
after changing `manual/` or a string a topic quotes, and commit the file with the change: the
check fails while the committed file is not what the source builds, and when it is missing. Both
scripts run in `repo-checks`.

**Identifiers.** The header's `settings:`, `controls:` and `screens:`, and an A to Z entry's
optional `= identifier` (`index: Fast Shutter = settings.fastShutter; Freeze Motion`), name what
a topic covers. Each identifier is in one namespace, read from the code that the coverage tests
(`ManualCoverageTests`) read too:

| Namespace | Identifier | Read from |
| --- | --- | --- |
| `settings` | A `SettingsID` raw value, such as `settings.fastShutter` | `App/NopeUI/SettingsSearch.swift` |
| `q` | `q.` and the id of a Q tile, such as `q.fastShutter`: an id passed to `QuickControlItem(id: ...)` | `App/NopeUI/*.swift` (`QuickControls.swift`, and the tiles made in `OverlaySettingsView.swift`, `ComparisonScreen.swift` and `PresetsScreen.swift`) |
| `sheet` | `sheet.` and the name of a view `<Name>Sheet`, such as `sheet.formatDetails` for `FormatDetailsSheet`, or a `sheet.` id passed to `.sheetHelpButton(_:)`, such as `sheet.astro` for the Interval sheet in Astro mode | `App/NopeUI/*.swift` |
| `watch` | `watch.` and a watch accessibility identifier without its `Watch`, such as `watch.delay` for `WatchDelay` | `App/NopeWatch/*.swift` |
| `camera` | `camera.` and the id of a camera control Settings search points to, such as `camera.selfTimer` | `CameraPointer.all` in `App/NopeUI/SettingsSearch.swift` |
| `drive` | `drive.` and a mode of the drive strip, such as `drive.burst` | the cases of `DriveWord` in `App/NopeUI/DriveStrip.swift` |
| `intent` | `intent.` and a Siri and Shortcuts action, a struct `<Name>Intent` that is an `AppIntent`, such as `intent.takePhoto` | `App/**/*.swift` (not the controls' or the Live Activity's intents) |
| `warning` | `warning.` and the builder of a warning chip, such as `warning.storage` | `CameraWarnings.builders` in `App/NopeUI/CameraWarnings.swift` |
| `screen` | A screen that is neither a Settings page nor a sheet, such as `screen.comparison` | the cases of `HelpScreen` in `App/NopeUI/Logic/HelpScreen.swift` |

| `manualTools` | `manualTools.` and a Manual Tools row's accessibility identifier `"manualTools.<row>"`, such as `manualTools.setAllAuto` (Pro Tools before 1.1.0) | `App/NopeUI/ManualToolsSheet.swift` |

A new namespace is added to `NAMESPACES` in `scripts/manual_tool.py`, to this table and to
`ManualCoverageTests`.

**Names the code draws.** An interface name drawn as fixed text with no String Catalog key ("Q",
"AE/AF") is written `{code:Name}`: `CODE_NAMES` in `scripts/manual_tool.py` gives the file and
the text that draws it, and the check fails when the code no longer draws it, as for a renamed
`{ui:...}` string. A lens label such as "0.5×" is the name the system's own camera gives the lens
on each device (from the field of view when the system gives none) and isn't one of these; a topic
writes it in bold.

What `check-manual.sh` fails on:

- **The header.** An unknown, repeated, empty or missing key; an `id` that is not the file's
  name; an unknown `kind`, platform, claim (the claim table in `docs/store/README.md`) or gate; a
  `settings:` value that is no `SettingsID` raw value; a `controls:`, `screens:` or A to Z
  identifier in no namespace, or naming nothing in its code; a `needs:` value that is no property of
  `SettingsSearch.Availability`; a `tests:` entry (`File`, `File/testName`, or a repository check `scripts/check-*.sh`) with no such file
  in a test folder (a folder under `Tests/` or `App/` whose name ends in `Tests`), or no such test
  function in it; a summary that is not one sentence of 70 to 150 characters (the site's
  description of the topic's page is its summary).
- **The body.** Anything outside the subset: raw HTML and HTML entities, tables, nested lists,
  bullets other than `- ` and steps other than `1. `, rules, `_emphasis_`, other heading levels,
  headings without a `{#anchor}`, images that are not `shot:` pictures, links that are not
  `topic:` or `settings:` addresses, and bare web addresses. A line that goes on a bullet is
  indented by two spaces, one that goes on a step by three, and one that goes on a note starts
  with `>`; any other line after them needs a blank line first. A `:::` gate fence is on a line
  of its own, never inside a step, bullet or note. A `{ui:Key}` that is not a key of the app's String
  Catalogs (`{ui:watch:Key}` for the watch app's, `{ui:shortcuts:Key}` for the App Shortcuts
  catalog), a catalog of that list that is missing, or one with plural, device or phrase variants
  or a placeholder; a `{fact:id}` not in `facts.json`, or a fact no topic uses; a link to an
  unknown topic or a heading that isn't there; steps not numbered from 1; more than 250 words, or
  more than nine steps; a task with no steps.
- **Statements that need a source.** A word that marks a statement about processing, tracking,
  the network, signing, metadata, location or privacy, typed in a topic with no `claims:`: in its
  title, its summary, its A to Z entries or its body outside a `{ui:...}` token. A quoted string is the app's own
  reviewed text and covers only itself, so a sentence the topic types around it still needs a
  claim.
- **The structure.** A `related:` topic that is unknown or the topic itself (`related` in the
  app's file is the topics the body links to, then those `related:` adds); a topic in no group
  or in two; a screen claimed by two topics; an A to Z
  entry given twice, or pointing to a missing heading; an identifier of `released-ids.txt` that
  no longer exists (a removed topic is listed under `"removed"` in `manual.json` with its
  replacement); a language folder other than `en-US`, which is not built yet.
- **Gates.** A gate with no state or no decision named; a topic or part whose gate was dropped and
  that is still there. A topic or part whose gate is `pending` is checked as written but left out
  of every output, and its interface names, settings and tests are not looked up until it ships.
- **Pictures.** A `shot:` not in `shots.json`; a picture used by two topics (used by none: only
  with `--release`, since a topic's step is written after its picture is listed); a picture of
  `shots.json` without `shows` (a list of the identifiers of the controls its step names), with a
  `whole` that is not a reason in words, with an unknown key, or with no test
  `testManualShot<Name>` (its name in camel case) in `ManualShotsUITests.swift`, or
  `ManualShotsWatchUITests.swift` for the watch; alternative text that is not 20 to 250 characters, says "screenshot" or equals its caption;
  a captured file whose SHA-256 is not the one in `manual/shots/manifest.json`, or a manifest
  entry without its crop in whole pixels; a `settings.json` entry missing for a setting in the
  output, or one that is no `SettingsID` or is named by no topic; an app picture
  over 60 KB, or all of them over 2 MB, or more than 50 pictures. A picture that isn't captured
  yet is left out of the output.
- **Size.** The app's file over 400 KB (409,600 bytes).
- **The app's file.** Missing, or not byte for byte what `manual/` builds.

Options:

- `--release` also fails while any gate is pending, any topic of `manual.json` has no file, any
  link goes to a topic in no output, any picture is not captured or was captured for another
  version, or the app's file is missing. Run it before the release.
- `--site DIR` compares a built site with the app's file: every topic has a page at
  `help/<id>/index.html` whose `meta name="manual-hash"` equals the topic's hash in the app's
  file, and there is no page for a topic the app doesn't have.
- `--touched BASE` lists the topics whose file, tests, settings, controls, screens or quoted
  strings a diff since `BASE` touches, including a string whose English value changed under the
  same key (the app's built file is not counted), for the author and the reviewer. It never fails
  for that.

At a release, `scripts/build-manual.py --record-released` runs the release check and, only if it
passes, adds every topic id and heading anchor of the output to `manual/released-ids.txt`; from
then on the check keeps them from changing. `build-manual.py` runs Python isolated (`-I`), as the
check does.

### The manual's pictures

Each picture of `manual/shots.json` is taken by one UI test (`docs/design/manual-1.1.md`,
sections 11.2 and 20.5): `App/NopeAppUITests/ManualShotsUITests.swift` for the iPhone and
`App/NopeWatchUITests/ManualShotsWatchUITests.swift` for the watch, a test named
`testManualShot` plus the picture's name in camel case. Each test reaches the screen the way the
topic's steps say and checks the three rules of 20.5 before it attaches anything:

1. **The point is in the picture.** Every element of the entry's `shows` exists, and its frame
   lies wholly inside the crop. An entry of `shows` is what the test looks the element up by: its
   accessibility identifier, or its label where it has none.
2. **Cropped to the point.** The crop is at most 45% of the screen's height, unless the entry has
   `whole`, the reason in words that the subject is the screen or most of it.
3. **At a size to read.** The crop is no wider than the screen, and each control of `shows`
   (a button, switch, slider or cell) is at least 44 points in each direction inside the crop.
   A text is not measured: it is drawn at the app's own size. A control known to be smaller is
   listed in `underMinimumTargets` with its hand-off and measured as a strict expected failure,
   so the test fails once it is fixed until the entry is removed.

The test then attaches the screen as `manual-shot.<name>.png` and the crop, the screen's size in
points, `shows` and `whole` as `manual-shot.<name>.json`. The tests run in the UI test shards, so
each run proves every pictured screen is still reached as the manual says. The tests' `shows` and
`whole` must equal `shots.json`'s; the capture script fails when they differ.

```sh
scripts/capture-manual-shots.sh --dry-run --out /tmp/shots          # run, check, write nothing
scripts/capture-manual-shots.sh --only camera-lens-row --out /tmp/shots  # a trial, outside the repository
scripts/capture-manual-shots.sh                                     # the release set, into the repository
```

`scripts/capture-manual-shots.sh` builds the app for testing, sets the Simulator to the capture
settings of `shots.json` (the dark appearance, the default text size, the status bar at 9:41
with a full battery), runs the picture tests, exports the attachments from the result bundle,
crops each picture, removes its metadata (only the image and its color profile are kept), and
writes the lossless PNG to `manual/shots/`, the app's HEIC (with `sips`, 780 pixels wide for a
full-width iPhone crop, never enlarged) to `App/NopeUIResources/Manual/images/`, their
SHA-256, crop and HEIC quality to `manual/shots/manifest.json`, and `review.html` (each picture at the size the
reader draws it, with its step's crop, state and topic, for the look of 20.5, rule 4) beside its
work files, not in the repository. `--out DIR` writes the same folders under `DIR` instead, for a
trial. The viewfinder shows the store's still, `store/screenshots/source/viewfinder-creek.heic`
(`-NopeSimulatedViewfinderImage`, the store screenshots' argument); `--still PATH` takes another,
and `--still none` shows the simulated gray picture. The pictures of focus peaking and the histogram never use the still, since
those overlays measure the simulated frame. Run it at integration on an idle Mac, after the last
change to a pictured screen, then `scripts/check-manual.sh`.

Each app copy must fit the 60 KB picture budget, and fits it by quality, never by width or by a
larger budget (owner, 2026-12-06). The script writes the HEIC at `--quality` (default 70); if it
is over 60 KB it writes it again 5 lower, then 1 lower once within 10% of the budget, down to a
floor of 20, and records the quality used for each picture in the manifest. A picture still over
60 KB at 20 fails the capture; crop it tighter. Check each stepped-down picture in `review.html`:
its text and controls must stay sharp.

### Help in the app

The reader draws the committed file (`App/NopeUIResources/Manual/en.lproj/manual.json`),
decoded by `Manual` in `NopeCore` and searched by `ManualSearch`, a scan in memory that stores
nothing (`docs/design/manual-1.1.md`, sections 9 and 20). Its tests:

- `Tests/NopeCoreTests/ManualTests.swift`: the committed file decodes and its groups, topics, A to
  Z and help map agree; every block type decodes; a topic's search text follows the rule of
  `manual/FORMAT.md`; another format and unknown blocks are refused.
- `Tests/NopeCoreTests/ManualSearchTests.swift`: the words, the every-word-then-any-word rule,
  the order of title, entry or keyword, heading and text matches, the line under a result and its
  cut at 120 characters, where a result opens, the topics a device lacks last, and a search of a
  13,000-word manual within 250 ms on the Simulator, a check that the scan isn't grossly slow.
  The design's limit, 50 ms on the oldest supported iPhone, is a device check: open Help on that
  iPhone in Airplane Mode and type a search; each result list follows the keystroke at once.
- `App/NopeAppUnitTests/ManualCoverageTests.swift`: every setting Settings search lists, every
  camera control it points to, every drive mode, Q tile, Siri and Shortcuts action, warning chip
  and watch status is named by exactly one topic and has an A to Z entry; every identifier a topic
  names still exists; every Settings page, sheet the camera presents and Help screen has a topic
  in the help map. `awaitingTopics` and `awaitingScreens` list what the manual doesn't name yet;
  an item that is covered fails until it is removed, so the lists only shrink. **The rule:** a
  group whose merge adds a setting, control, drive mode, Q tile, action, warning or screen adds its
  identifier to the awaiting list in the same merge; group MW removes it when a topic names it.
  `scripts/check-manual.sh --release` fails while either list holds an identifier, so the release
  ships with every one covered.
- `App/NopeAppUnitTests/ManualFactsTests.swift`: one case for each fact of `manual/facts.json`,
  comparing its text with the value in the code (14.3); a fact with no case, or a case with no
  fact, fails; a fact behind a pending gate is skipped until the gate ships.
- `App/NopeAppUnitTests/ManualSettingsPlacesTests.swift`: each entry of `manual/settings.json` has
  the title Settings shows and the place Settings search shows.
- `App/NopeAppUnitTests/ManualViewsTests.swift`: the bundled file is the committed one; every block
  of every topic draws; links, the A to Z's sections, the setting buttons, the marked matches and
  the device's capabilities.
- `App/NopeAppUITests/ManualUITests.swift`: each page and state of the reader (20.1), with
  accessibility audits in light, dark and Night Mode, at the default and the largest text size,
  and right to left; in Night Mode no pixel that isn't black or red on the home page, a topic
  with a picture, the full-screen picture, the A to Z and the results.
- `App/NopeAppUITests/LearnMoreUITests.swift`: Help opened from screens outside Settings (5.2 and
  20.4): the Every Tag page's "?", and Learn More on the share step and its summary, the
  camera-access screens, a warning chip's explanation and the Lock Screen copy notice. Each opens
  its topic as a sheet whose Done returns to the screen below; the topic is audited, at the
  largest text size and right to left, all red in Night Mode, and on iPhone a warning's topic
  turns with the phone; the Lock Screen camera draws no "?" or Learn More.
- `App/NopeAppUITests/HelpLinksUITests.swift`: Help's entry points in Settings and on the
  camera's sheets (5.2, 20.2 to 20.4, 20.8 and 20.10): the "?" on every Settings page opens its
  topic, the list's "?" opens Help's home page, Learn More rows (at most three in each group of
  the list, and Back keeps the scroll), the Help rows in Settings and About, Settings search's
  Help section, the guide's link to Help, the "?" on the camera's sheets (Done returns to the
  sheet; Photo Format, Manual Tools, Bracket, Interval and Astro), no Help in the Lock Screen
  camera's Settings, and audits of the controls.

Until Help has its entry points in Settings, the guide and About, two Debug launch arguments
open it (`App/NopeApp/DebugTools/SimulatedHelp.swift`):

| Argument | What it does |
| --- | --- |
| `-NopeSimulatedHelp <place>` | Shows Help in a sheet over the camera when the app opens: `home`, `a-z`, `search:<text>`, a topic id, `<topic id>#<anchor>` (the topic pushed above the home page, at that heading), or `link:<topic id>` (the topic at the root, as a "?" opens it, with All Help Topics at its foot) |
| `-NopeSimulatedHelpFile <fixture>` | Reads a fixture in place of the bundled file: `unreadable` (bytes that aren't a manual: "Help Couldn't Be Opened"), or `pictures` (one topic, "Pictures in Help", with a picture that shows, drawn by the Debug tool, and one whose file is missing) |

## Unit tests and coverage

The logic modules are tested with Swift Testing, against fakes of the hardware protocols. The
package's scheme runs the package's tests only; the app's interface, `NopeUI`, is not part of the
package (decision 209), and its unit tests (`App/NopeAppUnitTests`, run without a host app) run
from the app's project with the `NopeUI` scheme. A developer who builds a different interface on
the package needs only the first command; a developer who keeps this app's interface runs both:

```sh
xcodebuild test -scheme NopeKit-Package \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' \
  -derivedDataPath DerivedData -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO \
  'OTHER_SWIFT_FLAGS=$(inherited) -Xllvm -instrprof-atomic-counter-update-all'
xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' \
  -derivedDataPath DerivedData-app -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO \
  'OTHER_SWIFT_FLAGS=$(inherited) -Xllvm -instrprof-atomic-counter-update-all'
scripts/check-coverage.sh DerivedData --app DerivedData-app
```

Without the app's tests, `scripts/check-coverage.sh DerivedData` gates the package alone; it asks
for `--app` only once `App/NopeUI/Logic/` holds a Swift file, which it then holds to the same
100%.

Keep the `OTHER_SWIFT_FLAGS` line (CI passes it too). Swift Testing runs tests in parallel, and
coverage counters are plain, non-atomic increments by default, so two threads running the same
code can lose a count. Swift's coverage data derives some regions by subtraction (for example the
`else` arm is the parent's count minus the `then` arm's), so a lost count in the parent can make
a region that ran show as 0. That is why the gate sometimes reported
`HEIFReader.swift: 134/135 regions` (issue #59), and `LensCatalog.swift: 36/37` in a local run
without the flag, though a test does run that code. `-instrprof-atomic-counter-update-all` makes
every counter update atomic (LLVM's `InstrProfiling` pass option, the same as Clang's
`-fprofile-update=atomic`), so the counts are exact; it changes only coverage builds. With it,
the unit tests and the gate passed 5 times in a row locally with 100% each time (2026-11-14).

`check-coverage.sh` requires 100% of lines and regions in `NopeCore`, `NopeCapture`,
`NopeDevelop`, `NopeSigning` and `NopeWatchLink`, and in the app's `App/NopeUI/Logic/` and
`App/NopeUI/Configs/`. The app's views and the viewfinder module, `NopeViewfinder`, are outside the
gate. Swift's coverage data records each branch arm (each `switch`
case, each side of a ternary or `guard`) as a region and has no separate branch records, so
100% region coverage is how branch coverage is measured; branch records are checked too if a
future toolchain emits them.

The only files excluded are hardware adapters listed in `scripts/coverage-exclusions.txt`:

| File | Why it can't run in a unit test | Verified by |
|---|---|---|
| `Sources/NopeCapture/SystemCameraAuthorization.swift` | Requesting access shows a system prompt | On-device check |
| `Sources/NopeCapture/SystemCaptureHardware.swift` | The capture session, camera input and photo output need camera hardware | On-device check |
| `Sources/NopeCapture/SystemLiveView.swift` | The live analysis video output and the readout's key-value observations need a running camera | On-device check |
| `Sources/NopeCapture/SystemCaptureControls.swift` | The Camera Control's pickers need a device with the button | On-device check ("Camera Control on a device") |
| `Sources/NopeCapture/SystemVideo.swift` | The movie output, the microphone and the video formats need camera hardware | On-device checks of the video sections below |
| `Sources/NopeCapture/SystemFrameRecorder.swift` | The video output of a time-lapse and of a video with a LUT needs a running camera | On-device checks ("Slow motion and time-lapse on a device", "A LUT in a video on a device") |
| `Sources/NopeCapture/SystemSound.swift` | The audio session, the level meter's audio output and the headphones need a microphone and an audio route | On-device check ("Sound for video on a device") |
| `Sources/NopeCapture/SystemExternalStorage.swift` | External drives need a device with a drive connected, and access shows a system prompt | On-device check ("External drives") |
| `Sources/NopeCapture/PreviewRotation.swift` | `AVCaptureDevice.RotationCoordinator` needs a camera device | On-device check |
| `Sources/NopeSigning/SecureEnclaveSigningKey.swift` | The Simulator has no Secure Enclave (the key, its signing and `SecureEnclaveKeyProvider`) | On-device check |
| `Sources/NopeCapture/PhotoKitLibrary.swift` | Asking for add-only access shows a system prompt, and adding changes the person's library | On-device check |
| `Sources/NopeCapture/PhotoKitMovieLibrary.swift` | As `PhotoKitLibrary.swift`, for videos | On-device check |
| `Sources/NopeDevelop/CoreImageRAWRenderer.swift` | Core Image's RAW filter needs a real Bayer DNG; ImageIO and Core Image don't decode a hand-built one | On-device check |
| `Sources/NopeCapture/SystemLocation.swift` | The location question needs a person, and location updates need a device's location services | On-device check ("File options, pairing, mirroring and location") |
| `Sources/NopeCapture/SystemDeviceMotion.swift` | Core Motion needs motion sensors | On-device check |
| `Sources/NopeWatchLink/SystemWatchSession.swift` | WatchConnectivity needs a paired iPhone and Apple Watch | On-device check ("Apple Watch on a device") |

Each excluded file is a thin wrapper; its logic lives in a tested file. For capture, the
decisions are in `LensCatalog` (which cameras and formats), `CapturePolicy` (every processing
switch), `PhotoSettingsFactory` (the photo settings) and `CaptureReadiness` (when to capture),
and `AVFoundationCaptureBackend` is tested against a fake `CaptureHardware`. For saving, the
decisions are in `PhotoKitMapping` (resource types and access), and `RAWDeveloper` and
`PhotoEncoder` are tested with a fake renderer.

### The package's unit tests that stopped printing on GitHub (issue #379)

In build runs 50693611729 and 50713387877 (pull request #368) the `unit-tests-run` job stopped
printing during the NopeSigning suites, about 25 seconds into the package's tests, and ran until the
job's 30-minute limit. The last line both times was `xctest … [mobileasset]
GetMobileAssetCatalog_block_invoke Failed to query metadata (Err: 1)`. In run 50687346966, with the
same package code, the job passed. On a Mac (Xcode 27.3, an iPhone 17 Pro Simulator on iOS 27.2) the
same command passed 5 times in 5, with no stretch over 30 seconds without output.

The two `xcodebuild test` steps of `unit-tests-run` now run under `scripts/run-with-watchdog.sh 300`.
When a run prints nothing for 5 minutes, the script prints a `sample` of every `xctest` process and
the Simulator's log of the last 5 minutes, then stops the run with exit 124. So the next hang names
the code that waits, instead of ending at the job's limit with nothing. The longest quiet stretch
of a passing run is about 2.5 minutes, while the tests are launched. `scripts/test-run-with-watchdog.sh`
(in repo-checks) checks that output and exit status pass through, that a command that goes quiet is
stopped with the diagnostics, and that one that keeps printing is not.

The watchdog caught the next hang, in build run 50724275346. Three threads of the test process's
cooperative pool were waiting, for 5 minutes, inside the system's HEIF encoder:
`PhotoEncoder.encode` → `CGImageDestinationFinalize` → `HEIFWritePlugin` → `VTTileCompressionSessionCompleteTiles`
→ `VCPHEVC` → `dispatch_semaphore_wait`. No thread was doing encode work. The three were
`FileCompatibilityTests`, `CopyLookSaveTests` and `ShareCopyHonestyTests`. Each suite was serialized
on its own, but the three ran beside each other. On the Mac the same stack came back with more encodes
than CPUs: 32 concurrent encodes hung every time (3 of 3, and at 512 × 384 as well as 4032 × 3024),
and 16 passed (18 CPUs). GitHub's runner has 3. A lock that let one encode run at a time still hung
(9 of 9), and so did encoding on a dedicated thread (2 of 2), because the waiting callers block the
pool's threads too. Our reading of these measurements: the HEVC tile encoder hands its work to Grand
Central Dispatch and waits for it, and that work gets no thread while every thread of the pool is
blocked.

So the tests that run the real save pipeline in `Tests/NopeSigningTests` are now one serialized suite,
`SavePipelineTests` (`SavePipelineTests.swift`). A test waiting for its turn hasn't started and holds
no thread. `NopeDevelopTests` already runs its ImageIO tests this way (`ImageIOTests`).
`scripts/check-repo.sh` fails on a file there whose tests use `PhotoSaver`, `RAWDeveloper` or
`PhotoEncoder` outside `extension SavePipelineTests {`. The app is not affected the same way: `SaveQueue` runs saves one at a time, in the order the
photos were taken.

In build run 50976978833 (pull request #392) the watchdog stopped a run that wasn't stuck. xcodebuild
finished building at 05:12:59 and printed nothing until the first test process started at about
05:19:55, 7 minutes later; the tests then passed one after another until the watchdog, which had
already begun its diagnostics, ended the run. In earlier passing runs that gap was 1 to 2.5 minutes. No
test ran in it. Build run 50978237664 (pull request #388) was stopped the same day in the same gap, and
its sample shows why it was quiet: `xctest` had been launched in the Simulator 1.5 minutes after the
build and 5 minutes later was still loading its libraries, waiting in dyld for the process that
watches it (`RemoteNotificationResponder::blockOnSynchronousEvent`). A Simulator that has just booted
does much work of its own at that moment on a runner with 3 CPUs; that this causes the wait is an
assumption. The job now boots the Simulator in a step of its own before the build, with that step's
own limits, and stops its background tasks (`scripts/prepare-simulator.sh`), so it has the build's
minutes to settle. The watchdog's 5 minutes are unchanged.

### Six tests at once

In build run 51960068108 the `unit-tests` job failed because 14 tests of `DriveTests` and
`CaptureQueueTests` passed their one-minute limit. Run on its own on Linux, each of the two suites
passes in 11 seconds or less. Swift Testing starts every test of a target together unless told
otherwise, so about 2,400 tests of `NopeCoreTests` shared the main actor and the runner's 3 CPUs. No test finished in the first 14 seconds, and tests
that need milliseconds reported 15 to 58 seconds, most of it waiting for each other.

`TEST_RUNNER_SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH=6` now lets at most six run at
once (`xcodebuild` hands a variable that starts with `TEST_RUNNER_` to the tests without that
prefix). Swift Testing 6.4 takes a test's turn before it starts the test's time limit
(`Runner.swift` and `Serializer.swift`), so waiting for a turn no longer counts against the limit.
Every test still runs, and the limits are unchanged. `build.yml`, `scripts/run-all-tests.sh` and
`scripts/run-unit-tests-oldest-os.sh` set it for the package's tests, and
`scripts/test-run-all-tests.sh` checks all three. The variable is named experimental: if a later
Swift Testing drops it, it would be ignored and the tests would start together again.

Measured on Linux with Swift Testing 6.4, in a copy of `NopeCore` and its tests with stand-ins for
the few Apple-only calls and without `LiveActivityTests`, which waits for a system notification
Linux doesn't have. This is not a measurement on a Mac or with `xcodebuild`:

| CPUs | At once | Whole run | Longest single case | Cases over 10 s |
|---|---|---|---|---|
| 3 | no limit | 57.8 s | 35.7 s | 246 |
| 3 | 1 | 112.3 s | 3.2 s | 0 |
| 3 | 3 | 51.6 s | 4.5 s | 0 |
| 3 | 6 | 48.4 s | 7.7 s | 0 |
| 3 | 12 | 48.6 s | 6.5 s | 0 |
| 3 | 24 | 57.3 s | 8.0 s | 0 |
| 1 | no limit | 117.0 s | 86.2 s | 298 |
| 1 | 6 | 112.0 s | 5.1 s | 0 |
| 1 | 12 | 124.8 s | 5.9 s | 0 |

The cases are the single runs of tests with arguments, the only ones timed one by one there. The
same 12 tests failed with and without the limit, because of the stand-ins. The faster turns also
showed a fault in one test, `burstIsSavingAfterItsLastPhotoUntilAllAreSaved`: it read the number of
saved photos before the second photo's save had ended, and failed in 2 of 7 runs with a limit. It
now waits for that save; it passed in all eight runs with a limit after that change.

On a Mac (Xcode 27.3) the limit reaches the tests through `xcodebuild`: the first test of
`NopeCoreTests` finished after 0.04 s with it and 1.8 s without it, the 500th after 3.3 s and 2.4 s,
and the last after 39.6 s and 39.7 s. All 3,416 tests of the package passed with it. The two runs
were of different commits, so the times show the order of the tests, not a change in speed. On that
Mac no test had come near its time limit before.

On GitHub's Macs, the first run with the limit (build run 52027795351, 2026-12-26) passed with no time
limit exceeded, against 14 in run 51960068108. The first, 500th and 1,000th test of `NopeCoreTests`
finished after 0.2 s, 12 s and 28 s, against 15 s, 37 s and 50 s, and all 2,369 after 68 s, against 97 s.
That is one run of each, on different runners, so it doesn't prove that the limit makes the run faster.

In 1.2.0, all 2,878 package tests passed with the setting on a Mac with `xcodebuild` (2026-12-26). 80
temporary test cases that counted themselves showed that it reaches the tests: at most 6 ran at once
with it, all 80 without it.

### UI tests that became unit tests in 1.3.0

By the maintainer's decision of 2026-12-27, the UI tests whose checks a unit test can hold were moved. Each
row says where the old test's checks are now. The seconds are iPhone plus iPad, from
`scripts/ui-test-shards.txt`; "e" is an estimate.

| Removed UI test | Seconds | Its checks are now in |
| --- | ---: | --- |
| `testRateOrReviewIsHiddenWithoutAnAppStoreID` | 163 | `AboutScreenTests.noRateAddressWithoutAValidID` (About draws the section only with an address), `SettingsSearchTests.rateOrReviewIsFoundByItsKeywordsOnlyWithAnID` |
| `testAnUpperCaseCommitIsNotRecorded` | 70 | `BuildInfoTests.aValueThatIsNotAFullLowercaseHashIsNotRecorded`; the row without a commit stays in the UI test `testBuiltFromCommitNotRecorded` |
| `testWithNeverAnActionRunsWithoutAsking` | 41 | `AssistantAccessTests.eachAskFirstChoiceAsksOrRuns`, `CameraNoticeTests.aSessionLineSaysTheActionAndWhatHappened`; the answer and the list in the app stay in the UI test `testAnActionThatRanIsShownOnTheCameraAndListed` |
| `testPinchSettingIsAbsentWithOneRearLens` | 41 | `LensPinchSearchTests.theEntryExistsOnlyWithTwoOrMoreRearLenses` (the row and search) |
| `testFlickerHintSwitch` | 120e | `VideoSettingsRowsTests.eachSwitchChangesItsOwnSettingOnly`, `LightFlickerTests.theSettingTurnsItOff`; the hint on the camera stays in the UI test `testClosingTheFlickerHint` |

What the unit tests don't see is the row, or its absence, drawn on the running app's screen.

Three checks need the running app but not a launch of their own, so they are now part of a UI test that opens
the same page, unchanged:

| Removed UI test | Seconds | Now in |
| --- | ---: | --- |
| `testPrivacyPolicyIsAnHTTPSLink` | 68 | `testBuiltFromCommitLinksTheCommit` |
| `testSourceCodeIsAnHTTPSLink` | 60 | `testBuiltFromCommitLinksTheCommit` |
| `testHonestyScreenSaysTheComparisonPhotoIsNeverSaved` | 36 | `testHonestyLimitsEntriesAreThereInOrder` |

`testACancelledQuestionChangesNothing` stays a UI test: that a canceled question ends without an answer or a
notice is decided in the app target (`AssistantGate`), which the unit tests can't load.

### Every text size in one launch

Nine UI tests measure texts at each of the nine text sizes and open the app again at each size. They are
listed at 4,802 s, iPhone plus iPad, 3,823 s of it estimates. Opening the app once and changing the size while
it runs would leave out eight of nine launches.

By the maintainer's decision of 2026-12-27 this is tried beside the tests as they are. The tests open the app
at each size as before, through one helper (`atEveryTextSize(open:measure:)`). A trial test for each
(`TextSizeInOneLaunchUITests.swift`) runs it both ways and fails when a text's width or height differs by more
than half a point, or was measured one way only. The log says how long each way took. In the one-launch way
the app sets the size as a trait of its window scene (`-NopeSimulatedTextSizes`, Debug builds only).

- **What one launch can't show:** a fault that appears only when the app opens at that size.
- **State:** not compiled or run yet. No test uses one launch until every trial test passes on iPhone and iPad
  and the maintainer has seen the result.
- **To run it:** the trial tests are skipped without `TEST_RUNNER_NOPE_TEXT_SIZE_TRIAL=1`:

  ```sh
  TEST_RUNNER_NOPE_TEXT_SIZE_TRIAL=1 scripts/run-ui-test-shard.sh --only "<the nine testOneLaunchMeasures… tests>" \
    "iPhone 18 Pro" <products dir> <result bundle>
  ```

### Settings in the unit tests

Unit tests keep settings in memory, never in a real `UserDefaults` store: `ScratchDefaults` gives
each test a fresh `MemoryDefaults`, a `UserDefaults` subclass that holds its values in a
dictionary (`Tests/NopeCoreTests/MemoryDefaults.swift`, and a copy in `App/NopeAppUnitTests`;
`makeSecondHandle()` stands in for another process or a relaunch). `scripts/check-repo.sh`
fails on `UserDefaults(suiteName:` or `UserDefaults.standard` anywhere else under `Tests/` or
`App/NopeAppUnitTests/`.

Why (item 48 of the 1.1.0 release bugs): `SettingsPresetsTests.undoRestoresTheSettingsAndCamera`
failed once and passed on the rerun (`Expectation failed: !settings.isNightModeOn` after Factory
Defaults). The unit tests made about 270 real suites per run, in parallel, on one Simulator,
whose preferences daemon (`cfprefsd`) keeps a file descriptor per loaded suite. The Simulator's
log from that run shows the daemon out of descriptors ("Too many open files", 164 times in two
seconds) and rejecting writes, among them `NopeSettings.isNightModeOn` ("Path not accessible");
the read that followed brought the earlier value back. With 150 suites preloaded into a private
Simulator's daemon, the ten settings suites run 30 times failed in two of three runs
(each a different settings test) with tens of thousands of rejected writes. On the in-memory
store the same recipe ran 50 times, 10,100 test runs, with no failure and no rejected write
(2026-12-11). A device app uses one or two stores, so this is a test-only problem.

The same failure came back once on 1.1.0 before this change (still on real suites), while two
Simulator UI runs were going. Another reading was that Apply refused because the camera still
counted as busy. That can't happen here: the test's camera has started and has no photo, series
or Compare view, and nothing in its scripted backend runs on a clock. The test now checks that
the camera has no blocker and that Apply reports itself applied with no notice. A busy refusal
would fail those checks with its notice. A lost write fails only the settings check after them.

### Metadata tests

- `MetadataPlanTests` asserts the exact tags each format may carry for all 16,384 switch
  combinations, signed and unsigned, against a hand-written table (`ExpectedTags`), and the
  exact ImageIO dictionary each file is written with.
- `MetadataReaderTests` covers the project's own tag reader: every TIFF directory in both byte
  orders, JPEG segments, HEIF boxes, items, properties and references, XMP, and every malformed
  case.
- `MetadataFailClosedFuzzTests` injects a simulated future system tag (`0xC7FF`) into every
  format and directory for random switch combinations, any tag off the allowlist, unexpected
  segments and items, and thousands of randomly damaged and random files (seeded, so runs are
  reproducible): every injected file is rejected and nothing crashes.
- `PhotoSaverTests` runs the whole save pipeline with fakes: nothing that fails the read-back
  reaches the library, and a signer that changes the RAW data is rejected.
- The DNG preview (issue #131): `DNGPreviewTests` (`ReadBack` and `Save`) checks the reader, every
  rule of `DNGPreviewRules` (the preview's directory and the segments and tags its JPEG may hold),
  the exact tag set for 443 switch combinations, damaged previews, and the save order (the
  preview, its read-back, then the signature; a preview that fails the read-back is dropped and
  the DNG saved as the camera wrote it); `DNGPreviewWriterTests` (`NopeDevelop`) checks that the
  writer adds the preview and changes nothing else, refuses what it can't place, and survives
  damaged files; `DNGPreviewSigningTests` (`NopeSigning`) checks that a signed DNG with its
  preview verifies and that one changed bit in the preview fails the signature.
- The camera's lens correction instructions (`OpcodeList3`, issue #58): `DNGLensCorrectionsTests`
  checks which lists are allowed (only `FixVignetteRadial` and `GainMap`, each exactly as long as its
  kind says, and a `GainMap` with a map for each of its one or three color planes; every other
  opcode, length and leftover byte is refused, and damaged lists never crash the check), the
  reader, and the save: the DNG holds the camera's bytes and RAW data, the signer gets
  the file that already holds them, and with the switch off or after a failed check the DNG is the
  camera's. `DNGLensCorrectionLayoutTests` (`NopeDevelop`) checks that the writer adds one entry and
  the list and changes nothing else, refuses what it can't place, survives damaged files, and keeps
  the list only when ImageIO still opens the DNG.
- `ImageIOReadBackTests` and `RAWDeveloperTests` (`NopeDevelop`) encode real HEIF and JPEG files
  in the Simulator and read them back clean for the first-launch and all-on settings. `NopeUI`'s views are not part of
the coverage gate: they are covered by the app's unit tests, UI tests and accessibility audits
instead. Logic placed in `App/NopeUI/Logic/` is gated at 100% from the app's unit tests.

### RAW not saved without four TIFF fields (issue #65)

**How it was found.** On an iPhone 16 Pro Max (iOS 27.2.1), every Bayer RAW capture failed
("The photo wasn't taken. Try again.") with the default "Remove all optional details". Debug
runs on the device showed that `AVCapturePhoto.fileDataRepresentation(with:)` returned `nil`:
it needs `DateTime`, `Make`, `Model` and `Software` in the replacement metadata's `{TIFF}`
dictionary. Leaving out any one fails; an empty text for each works; `NSNull` doesn't.

**Tests.** `MetadataPropertiesTests.rawPropertiesAlwaysHoldTheFourTIFFFields` checks, for all
16,384 switch combinations, that a DNG's dictionary has the four keys, each the system's value
when its switch is on and empty when it is off, and that HEIF and JPEG don't get them.
`MetadataVerifierTests.emptyTIFFFieldsInADNGAreAcceptedInEveryEncoding` checks that the read-back
accepts every way a TIFF writer can store an empty text (one NUL, a count of 0, several NULs)
and the tag left out, and rejects a space, any text and a non-text value. Which encoding
AVFoundation writes is a device check (`docs/PRIVACY.md`, "Device checks").

### RAW pairs not saved (PhotoKit error 3300)

**How it was found.** On an iPhone 16 Pro Max (iOS 27.2.1, Debug build of 0.2.0), every photo
that saved a RAW together with a HEIF or JPEG failed with "Not saved: the photo library couldn't
add the photo. Try again.", on the 0.5× and 5× lenses, in manual mode. RAW only, JPEG only and
HEIF plus JPEG saved. The DNG itself, signed, is accepted.

**Cause (measured in the iOS 27.2 Simulator, 2026-11-15).** The app's own files (the fixtures of
the file compatibility matrix below) added to the Simulator's photo library through the app with
add-only access: a `PHAssetCreationRequest` with a `.photo` and an `.alternatePhoto` fails with
`PHPhotosErrorDomain` 3300 (`PHPhotosErrorChangeNotSupported`, "The change request is not
supported as configured") whenever the alternate is added from memory
(`addResource(with:data:options:)`): a DNG with a HEIF or a JPEG, in either order, with or
without type identifiers or matching file names, with any `originalResourceChoice`, and also with
read-write access. The shape in Apple's RAW capture article (the DNG from a file, the processed
copy from memory) fails the same way. The same pair succeeds when the alternate is added from a
file (`addResource(with:fileURL:options:)`), with or without `shouldMoveFile`, whether the main
file comes from memory or from a file. Single resources from memory succeed, which matches the
device. The Photos daemon logs "PhotoKit validation failed" before reading the files, so the file
contents aren't the cause. Apple's documentation doesn't state this rule.

**Fix.** `PhotoKitLibrary` adds each pair's alternate from a file and everything else from
memory (`PhotoKitMapping.Resource.addsFromFile`, `PhotoKitMapping.prepare(_:stage:)`). The file
is written by `ResourceStaging` (protected until the first unlock after the device starts,
so it can be written and read while the device is locked) under a random name in the app's
temporary directory, moved into the library (`shouldMoveFile`), and anything left is deleted as
soon as the change ends, whether or not it succeeded. If the file can't be written (for example,
before the first unlock after the device starts, or when storage is full), the pair is saved
as two photos from memory, so the photo is still saved. A failed change logs the error's domain
and code (and its underlying error's), and each request's resource types, marked private; the
person sees only the plain banner. A Debug build run from Xcode shows the private values in
Xcode's console (an assumption from developer reports, not from Apple's documentation).

**Tests.** `PhotoKitRequestShapeTests` (`NopeCaptureTests`) checks every format combination
(RAW, HEIF, JPEG alone and in every combination, which is also every lens's processed fallback),
with each pairing: every request has one `.photo` first, from memory, and at most one
`.alternatePhoto`, from a file, only a DNG beside its HEIF or JPEG; every file is saved exactly
once; only the alternate is staged; and when staging fails, each file is its own request.
Burst, bracket, interval, Astro and comparison frames go through the same `PhotoSaver` call, so
the same shapes. `ResourceStagingTests` checks the file names, contents and deletion. Checked by
hand in the iOS 27.2 Simulator on 2026-11-15 with the real `PhotoKitLibrary` and the fixtures
of six cases (first launch signed, every item on unsigned, ultra wide, telephoto, front camera
mirrored, a burst and an Astro frame): all 7 format combinations with both pairings saved, the
library held the DNG as `.photo` with the chosen copy as `.alternatePhoto` and the other copy
on its own, and no file was left in the temporary directory.

Since 1.2.0 every file is its own asset, from memory (a JPEG from a file, see below), unless a copy is chosen in Paired with RAW.
Then the pair is the other way round, so that Photos shows the copy with its picture style: the
chosen copy is the `.photo` (from memory) and the DNG the `.alternatePhoto` (from a file).

Checked with real saves on 2026-12-23, in an iOS 27.2 Simulator (iPhone 18 Pro) and an iOS 26.5
Simulator (iPhone 17 Pro), with the real `PhotoKitLibrary` and add-only access, called from
throwaway code in the app. Each case was saved with two sets of files: the matrix's signed first
launch files, and a set made for this check, a 2048 × 1536 Bayer DNG in color with a gray HEIF and
JPEG, each with its format's name in the picture, because the matrix's pictures are one flat color.
On both systems and with both sets:

| Paired with RAW | Files | Assets |
|---|---|---|
| None | DNG, HEIF, JPEG | three, one file each |
| HEIF or JPEG | DNG and that copy | one: the copy as `.photo`, the DNG as `.alternatePhoto` |
| HEIF or JPEG | DNG, HEIF, JPEG | two: that pair, and the other copy on its own |

The staging folder (`NopeStaging`) was empty after every save. In Photos, the grid showed the copy
for every pair, and so did the opened photo (one HEIF pair and one JPEG pair opened on each
system), with the badge "JPEG + RAW". The DNG saved on its own showed in color, so Photos can draw
that DNG and still shows the copy of a pair. Not checked: a device, and a DNG from a camera.

### JPEGs are added from a file

**How it was found.** Photos taken on an iPhone (iOS 27.3.1, 2026-12-24) before 1.2.0 was final:
the app reported 4 photos as saved and signed; their DNG and HEIF files held valid signatures,
their JPEGs none. All 9 JPEGs, unsigned ones too, also held a thumbnail, `YCbCrPositioning`,
`ColorSpace` and `SceneCaptureType`, which the app doesn't write. The files copied over the cable
and the files exported from Photos were byte for byte the same.

**Cause (measured in the iOS 27.2 Simulator, 2026-12-24).** Photos rewrites a JPEG added with
`addResource(with:data:options:)`: 7 of 7 test JPEGs, signed and unsigned, with and without a
thumbnail, at quality 1.0 and 0.8, 12 MP and small, with any options. The same 7 files added with
`addResource(with:fileURL:options:)`, with or without `shouldMoveFile`, are byte for byte the same
in the library. HEIF files (3) are kept either way. Apple's documentation doesn't state this.

**Fix, in 1.2.0.** `PhotoKitMapping.Resource.addsFromFile` is also true for a JPEG:
`ResourceStaging` writes it and Photos moves it into the library. If it can't be written, nothing
is saved and the app says "Not saved": from memory, a photo reported as signed would lose its
signature. Checked on the iPhone with the fix (2026-12-26): a signed JPEG's signature is valid and
a one-bit change is detected.

**Tests.** `PhotoKitRequestShapeTests` checks that every JPEG is staged in every format combination
and pairing, and that one that can't be staged stops the change.

### Developed looks

The RAW renderer can't run on a hand-built DNG, so one test needs a real DNG and is skipped
unless it gets one. Never commit the file (`docs/TESTING.md`, "Tag check").

```sh
TEST_RUNNER_NOPE_TEST_DNG=/path/to/photo.dng xcodebuild test -scheme NopeKit-Package \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' -only-testing:NopeDevelopTests
```

`ToneCurveTests.neutralIsLinearAndTheFullCurveBends` renders the DNG at 0 and +1 EV in linear
Display P3: with a tone curve amount of 0 (Neutral, the app's since issue #353) every mid-tone
value doubles (no tone curve); with the full curve (1) it doesn't. Run on 2026-11-12, as
`DevelopedLookTests.flatIsLinearAndStandardHasACurve` with the same two amounts (Flat and
Standard), in the iOS 27.2 Simulator with a DNG from the device tag check: passed (on macOS 27
the median ratio was 2.01 for 0 and 2.51 for 1).

The wording that the app turns off noise reduction, sharpening and local tone mapping for the
HEIF and JPEG copies rests on the RAW decoder settings the renderer sets (`NeutralDevelopment`).
Two tests cover them:

- `NeutralDevelopmentTests` (always runs) checks, with a fake decoder, that noise reduction
  (luminance and color), sharpening, detail, moiré reduction, local contrast and local tone
  mapping are set to 0 and lens correction is turned off wherever the decoder offers them, that
  settings it doesn't offer are left alone, and that each copy's tone curve amount (0, 1 and a
  value between) reaches `boostAmount`.
- `ToneCurveTests.theDecoderKeepsTheNeutralSettings` (opt-in, with the DNG above) reads the
  same values back from Core Image's own `CIRAWFilter` after the renderer has set them. Run it on
  the iOS 26 and iOS 27 Simulators, since the decoder can differ between versions. Not yet run
  (no DNG on this branch's runs).

What a setting of 0 means is Apple's (`CIRAWFilter.h`); demosaicing itself smooths, and noise
reduction turned off means none is added. A device check compares one HEIF of a flat gray card with a
plain development of the same DNG (still to be done).

### The unit-test run on iOS 26 that stopped (issue #199)

In build 46229564115 (pull request #89) the `unit-tests (iOS 26)` job failed with 27 tests
"crashed with signal kill": ten `LevelTapHeldBackTests`, eight `WatchTests`, six
`IntervalScheduleTests`, two `MetadataFailClosedFuzzTests` and
`StandardFileTagsTests.theSettingIsStored()`, every test running at that moment. Its result
bundle (the artifact `unit-tests-oldest-os-xcresult`) shows that no test hung:

- `NopeCoreTests` started at 05:53:50. At 05:53:56.494 the disk image service (`simdiskimaged`)
  ejected `disk15` while removing a duplicate watchOS 27.0 runtime image it had failed to
  unmount three times; at 05:53:56.572 it logged "Disk unmount requested at
  …/mnt/iOS_23F73", the iOS 26.5 runtime, which had been attached at 05:45:00 under the same
  name, `disk15`. 50 ms later the Simulator's `launchd_sim` began a system shutdown; the test
  process got signal 9 at 05:53:58.
- `xcodebuild` then waited 120 seconds for the Simulator to boot again ("Timed out waiting 120
  seconds for simulator to boot"), marked every test that had started as crashed and restarted
  the run, which is the stop of about six minutes. The tests in the restart passed.

So the cause is the runner's Simulator runtime being unmounted under the running Simulator, the
same kind of event as "a downloaded runtime that went away" (#164). It is not in the tests or
the app, and nothing in the job can prevent it; it can't be retried (unit tests have no retry).
`scripts/run-unit-tests-oldest-os.sh` logs after a failed run whether the runtime is still
ready, so the cause shows in the log. Reading the code
found nothing that blocks the main actor either: `waitUntil` yields and then sleeps (the main
actor is free while it sleeps), and `FakeClock` resumes its sleeps outside its lock.

Changes (1.1.0): `DriveTests`, `IntervalScheduleTests`, `StandardFileTagsTests` and the new
`WaitUntilTests` have a time limit of one minute, as the signing and develop suites have, so a
test that does hang fails with its name instead of stalling the run. A time limit would not have
changed build 46229564115, where the process was killed. `waitUntil` returns as soon as its
condition holds (it went on checking the condition 10,500 times), and `WaitUntilTests` shows
that a condition that never holds ends the wait and that `waitOrFail` then fails. Those tests
pass small bounds (`yields:`, `sleeps:`) and check the number of checks, not an upper time: in
the parallel run on a busy Mac a wait with the helpers' own bounds took 21 to 24 seconds, and
one with the small bounds 11 seconds, most of it waiting for the main actor. The other suites that use `waitUntil` or `FakeClock` (in `BracketDriveTests`, `CaptureStatusTests`,
`IntervalTimeTests`, `LightModelTests`, `LiveActivityStaleTests`, `LiveActivityTests`,
`ManualControlsModelTests`, `NopeClockTests`, `SaveQueueTests`, `ViewfinderOverlayTests`,
`WatchBurstTests`, `WatchRetryTests` and `WatchTests`) don't have that limit in 1.1.0: a hang in
one of them still shows only as a stalled run, ended by the job's own time limit.

### The iOS 26.5 run of the 1.2.0 testing fixes (2026-12-17)

The release's iOS 26 check (docs/RELEASING.md, step 4), run on pull request #330 at `2d08a396`
(the unit tests, built from that commit) with `scripts/run-all-tests.sh --only unit-tests-ios26`,
`--only ui-tests-ios26` and `--only ui-tests-watch-watchos26`: an iPhone 17 Pro Simulator on iOS
26.5 and an Apple Watch Series 11 (46mm) Simulator on watchOS 26.5, built with Xcode 27.3 (27C47),
not CI's 27.2: Xcode updated itself on 2026-12-14. Each UI test ran once with no retry.

| Part | Tests run | Passed | Skipped | Failed |
|---|---|---|---|---|
| Unit tests (NopeKit) | 2174 | 2174 | 0 | 0 |
| iPhone shard 1 | 147 | 140 | 6 | 1 |
| Watch UI tests | 48 | 48 | 0 | 0 |

Two of the unit tests passed with a known issue each (Swift Testing's `withKnownIssue`:
`aWaitTheTestDidNotAcceptFailsInsteadOfHanging`, `waitOrFailReportsAConditionThatNeverHolds`), which don't fail
the run. Times: unit tests 2 min 8 s, iPhone shard 1 85 min 15 s, watch tests 16 min 36 s.

- **`testTheAstroSwitchIsDisabledWhileTheFramesRun`** failed, and failed twice more alone. The
  screen dims when Astro's frames begin, and a tap on a dimmed screen only brightens it. The test
  looked for Brighten Screen before the 10-second start delay had ended, so it tapped Stop on the
  dimmed screen and the frames went on (the recording shows the dim after "Frame 1 of 300"). It
  failed the same way on iOS 27.2 from a cold start. Test only: it now waits for the first frame
  before it brightens the screen and taps Stop (`3489455e`). It then passed twice on iOS 26.5,
  twice on iOS 27.2 and once on the iPad Air 11-inch (M4).

### The iOS 26.5 run of 1.1.0 (2026-12-14)

The full suite of the 1.1.0 commit (`77f16a36`, pull request #277) on iOS, iPadOS and watchOS
26.5 Simulators, the oldest supported version (issue #287): an iPhone 17 Pro, an iPad Air
11-inch (M4) and an Apple Watch Series 11 (46mm), built with Xcode 27.2 (27B52). The shards are
the Mac proof's. Each UI test ran once with no retry, and each test that didn't pass ran once more
alone. A test that failed both times counts as a failure.

| Part | Tests run | Passed | Skipped | Failed twice |
|---|---|---|---|---|
| Unit tests (NopeKit) | 2913 | 2908 | 3 | 0 |
| Watch UI tests | 48 | 42 | 0 | 6 |
| iPhone shards 1 and 2 | 283 | 254 | 10 | 18 |
| iPad shards 1 and 2 | 334 | 321 | 4 | 9 |

The two unit tests counted but neither passed nor skipped match the two known issues the unit
log reports (Swift Testing's `withKnownIssue`, as in `WaitUntilTests`), which don't fail the run. `testSteadyHintGivesWayToAstroAndDoesNotLinger` failed once
and passed alone. The run was paused during iPhone shard 3; iPhone shards 3 to 6 and iPad shards 3
to 5 ran later, with the fixes ("The fixes and the remaining shards", below).

The failures, by cause. Each passes on iOS 27.2.

- **Watch, six tests** (`WatchStatusUITests`): on watchOS 26.5 a swipe down didn't close the
  Last Photo sheet, and the first button in the tree is a button of the screen under it. The test
  now taps the sheet's Close button by its identifier (pull request #294). The six and the rest of
  `WatchStatusUITests` pass on watchOS 26.5 and 27.2.
- **The status bar, nine tests** (`SystemBarsUITests`: clean view, Settings over clean view, start
  in clean view, a warning while the bar hides, Night Mode's own time and battery and its status in
  clean view, the turned iPad in clean view, `testTurnedIPadInCleanViewMatchesAFreshLaunch`):
  on iOS 26.5 SpringBoard keeps its status bar element, with its frame, while the bar is hidden,
  and only its items go; on iOS 27.2 the element goes. The tests took the element for a shown
  bar. `statusBar(isShown:)` now looks for the bar's items. Test only.
- **The "?" buttons under 44 points, four tests** (`testNightBarsInCameraSheets`,
  `testNightBarsRightToLeftAndLargestText` on iPhone and iPad, `testBarButtonsLightAndDark` on
  iPad): iOS 26.5 gives a "?" in a navigation bar a smaller element than 27.2, while taps reach
  it across 44 by 44 points (iPhone 17 Pro Simulator: at 21 points from its center on every side,
  not at 24), and in Night Mode and the iPad Settings popover the glass around it can't be
  measured from the screen. Where neither the element nor the glass is 44 points, the target is
  now found by tapping 21.5 points from the center on each side (`barButtonTarget`). With the
  target found, `testNightBarsInCameraSheets` then counted 5 pixels that aren't Night Mode red
  in the Self-Timer and Burst sheets: grays from (25, 25, 25) to (34, 34, 34) along the scaled
  sheet's top corners, 415 to 460 points down and up to 55 points in from each side. iOS 27.2
  draws none there. Before iOS 27 only, the count now leaves out neutral grays no lighter than 40
  in the scaled sheets (`isScaledSheetRim`), at most 40 such pixels a bar; more count as found.
  Test only.
  In iPhone shards 3 to 6 and iPad shards 3 to 5, `testNightBarsInSettings` failed on iPhone and
  iPad 26.5, and failed again run alone: its tap beside the Presets page's "?" opened the Presets
  topic, which is pushed with the same title, and on iOS 26.5 the page and its "?" stay in the
  tree, hittable, under the topic (frames of the screen recording show the topic a second after
  the tap). The check read "opened nothing" and left the topic open. A tap now counts only when it
  opens something: a topic summary (`help.topic.summary`, which every topic starts with) that
  wasn't there, or, for the Settings list's "?", which opens Help's home page, a Help bar that
  wasn't there. Test only.
- **Found in iPhone shards 3 to 6 and iPad shards 3 to 5, three more tests.** Each failed again run alone on
  26.5, so none was caused by the parallel runs.
  - `testVoiceOverReadsTakePhotoBeforeThePhotosButton` (iPhone): VoiceOver's order put Open Photos
    before Take Photo, as in the viewer's row: iOS 26.5 doesn't reflect the shutter's sort priority
    in the shutter row. The shutter is now declared first, under the row, which keeps its place
    with a clear space of the shutter's width; the layout is unchanged. App fix (VoiceOver).
  - `testHideTheControlsPageReadsInOrderAndOpensStartInCleanView` (iPad): in the guide, Hide the
    Controls' link, Start in Clean View, was under the pinned Back and Next and couldn't be
    scrolled to: on iPadOS 26.5 a swipe up moved nothing, while on iPadOS 27.2 the same swipe moved
    the page 39 points and showed the link (screenshots and element frames of both, iPad Air
    11-inch (M4)). The foot was a bottom inset over the scrolling page; it is now under the page,
    so the page scrolls on both. The test now scrolls the link out from under the foot before it
    compares the order. App fix.
  - `testTurningIPadInNightModeNeverShowsTheStatusBar` (iPad): it still took SpringBoard's status
    bar element for a shown bar, which iOS 26.5 keeps while the bar is hidden; it now looks for the
    bar's items, as `statusBar(isShown:)` does. Test only.
- **Contrast on the A to Z's first header, two tests** (`testHelpAToZListsEveryEntryWithItsPlace`,
  `testHelpRightToLeft`): the iOS 26.5 audit reports the header "A", black on the list's light
  gray. `auditSettingAside` called `performAccessibilityAudit` directly; it now goes through
  `performCompleteAccessibilityAudit`, as every audit does, so the finding is measured and set
  aside at 7:1 or more ("Contrast findings set aside by measurement"). That alone still failed:
  the finding's frame is the whole header row (370 by 40 points), and measured whole it read
  1.05:1, the letter being a small part of it. For a one-capital-letter element wider than tall,
  `isSetAsideByMeasuredLetterHeader` now cuts a square as tall as the frame at each end of the
  row, where the letter is in either writing direction, and measures the end with more pixels
  other than its background, the letter's, with the same 7:1 minimum: 18.82:1 on iPhone 26.5,
  left to right and right to left. Test only.
- **The steady hint, three tests** (`testShowSteadyHintSwitch`,
  `testTheSteadyHintLeavesWithManualControls`, and, by the assertion that fails,
  `testFocusAidsAtTheLargestTextSize`): "Hold it steady or use a tripod." stayed away in four of
  five starts on iOS 26.5 although the camera wanted it. The hint watched the camera's state from
  a view that had nothing in it while the hint was hidden, and on iOS 26 that change didn't always
  arrive. The decision moved to `SteadyHintPresence`, on the camera screen, a view that is always
  there. App fix.
- **The Live Activity switch at the largest text size, one test**
  (`testLiveActivitySwitchAtTheLargestTextSize`): on iOS 26.5 the combined element of
  `ExplainedToggle` read "Live Activity" alone, without its explanation. The label now states the
  name and the explanation. App fix (VoiceOver).
- **The viewer's buttons, one test** (`testViewerRowLayoutOnIPhone`): on iOS 26.5 VoiceOver's
  order put Close before Share… and Open in Photos. Sort priorities alone didn't change the
  order on 26.5: iOS 26.5 doesn't reflect `accessibilitySortPriority` in that row, and the order
  of declaration holds. The row is now a `ZStack` that declares Share… and Open in Photos first and
  Close above them, so they read first on both versions while the layout is unchanged. App fix
  (VoiceOver).
- **Notes found by identifier, two tests** (`testPresetNoticesAreNoteLines` on iPad,
  `testACopyThatCantBeMadeOrCheckedSharesNothing`): a note line's mark carries the line's
  identifier too, and iOS 26.5 lists the mark first, so the test read "Warning" or the symbol's
  name. The tests now find the line's words (`noteLine`). Test only.
- **Done in photo Help, one test** (`testPhotoSheetsHelp`): on iOS 26.5 the sheet under a topic
  of the same title has its Done where the topic's was, so "Done closes the topic" never held. The
  test now counts the bars of that title. Test only.
- **Clipped text in Settings at the default size, two tests** (issue #299,
  `testSettingsPagesHaveNoClippedTextAtTheDefaultSize` on iPhone and iPad): the iOS 26.5 audit
  reports "Text clipped" for the Assistant Access page's scope sentence on iPhone and for "Shutter
  Sound" on the iPad's Accessibility page. The test's screen recordings show both texts whole at
  the moment of each finding (iPhone at about 207 to 232 seconds, iPad at about 326 seconds, after
  scrolling). At the default size, before iOS 27 and each on the device it was reported on, those
  two texts are now measured instead (`measuredDefaultTexts(onPad:)`): the test checks that each
  holds its whole text, as it does at the largest sizes. Test only. On iOS 27.2, on the iPhone 18
  Pro, "Send Feedback" at the foot of About and Licenses is measured too: the audit reported it in
  all three rounds of build run 51382692666 and in two of three in run 51140403445, and the
  recording of the first shows it whole on one line after each round (the maintainer's decision of
  2026-12-23). `testRateOrReviewRightToLeft` measures it too: in build run 51694004806 the
  audit reported it there in all three rounds, and the recording shows it whole on one line before
  the first (the maintainer's decision of 2026-12-24).
  On 2026-12-23 the iOS 27.2 audit (iPhone 18 Pro Simulator, default size) reported "Text clipped"
  once on the Assistant Access page's sentence "While access is on, assistants can see the names of your presets…";
  a later round didn't repeat it, so the test passed. Screenshots show the whole sentence at the
  default and at the largest text size.
  On 2026-12-25 the iOS 27.2 audit (iPhone 18 Pro Simulator, default size) reported "Text clipped" on
  the Assistant Access page's sentence "While access is on, assistants can see the names of your presets…"
  in all three rounds of one run. A picture of the page with the sentence at the same place shows all
  five lines. On iPhone on iOS 27, at the default size, the test now measures that sentence instead
  (`measuredDefaultTexts(onPad:)`). Test only.
- **Bracket Settings' footer, one test** (`testFocusNotOfferedWithoutManualFocus`): on the iPhone 17
  Pro (iOS 26.5) the audit reported "Potentially inaccessible text" with no element in three of three
  rounds of one run, and nothing in three others. The sheet's lower edge cuts the footer under Return
  Focus When Done. On iPhone that finding is set aside while the footer is cut; the test then scrolls
  the footer wholly into the window and runs the same check with nothing set aside. Test only.
- **Unplaced text on a sheet** (`isTextFindingWithoutAnElement`): on the iOS 27.2 iPhone 18 Pro, on
  GitHub and on a Mac, the audit reported "Potentially inaccessible text" with no element on the
  Interval Shooting sheet. Measured on the Mac's Simulator on 2026-12-26, in runs where the audit's
  picture checks worked: in 38 of 97 audits that also ran a check that changes the text size
  (Dynamic Type or "Text clipped"), and in none of 132 without those two, on a sheet nobody touched,
  with Astro on and off, and in 1.2.0's build 14 too. The audit doesn't say which text it means.
  By the maintainer's decision of 2026-12-26 the finding is set aside on two sheets:
  - The Interval Shooting sheet while Astro is on (`auditAstroSheet`): the finding is set aside and
    logged. The same finding on an element still fails.
  - Bracket Settings on iPhone (`auditBracketSettings`): the same rule. There the finding came in
    rounds 1 and 2 and was gone in round 3, on GitHub and in the Mac's five rounds.
  - What this loses: a text with no element on these sheets doesn't fail their tests. The audit didn't
    show that it catches one: words drawn on Interval Shooting with no element were missed by the
    check alone in 12 of 12 audits, and the full audit reported about as often without them. The
    tests check the sheets' texts by name instead (`assertTextsAreElements`). That shows each is an
    element, not that VoiceOver reads it: a text hidden from VoiceOver was still found by name on the
    Simulator. Test only.
- **Interval Shooting left open, one test** (`testTheAstroSwitchIsDisabledWhileTheFramesRun`,
  iPhone): in build run 51694004806 the swipe meant to close the sheet scrolled its list instead, so
  Stop was tapped behind the sheet and the frames went on. The test now closes the sheet with Done
  and waits until it is gone. Test only.
- **The link rows at the foot of About and Licenses on iOS 26.5, one test**
  (`testRateOrReviewIsALinkLastOnAbout`, iPhone 17 Pro): in the 1.2.0 runs of 2026-12-24 the audit
  reported "Text clipped" for "Send Feedback" and "Rate or Review" in three of three rounds and for
  "Report a Problem on GitHub" in two. The recordings show all three whole on one line. On iPhone
  before iOS 27 the test now measures those rows instead (the maintainer's decisions of 2026-12-24);
  the rest of its audit is unchanged. It passed three of three runs
  on iOS 26.5. Each row is one link with no text element inside it, so the test measures the row (370
  by 52 points; the text needs 22 points of height) and can't see words cut inside it; on iOS 27 the
  audit still checks all three. Test only.
- **A short hint on iOS 26.5, two unit tests** (`NoticeHintLayoutTests`): `ImageRenderer` leaves out
  a view with `accessibilityFocused(_:)` there, so the hint's symbol and words were missing from the
  test's drawing, though the app shows them. The tests now draw the hint in a window. Test only.
- **A row at the end of Settings, one test** (`testBuiltFromCommitAtTheLargestTextSize`, iPad): in
  on-demand run 51490850038 (139fd3b1) the search for About and Licenses turned back after 12 drags,
  because the list's position read the same after one drag; the runs that passed needed 15 and 16.
  The search now turns back only after two such drags in a row, as the search for a setting has done
  since run 51140403445. Test only.
- **The Lock Screen notice at the largest text size, one test** (issue #300,
  `testLockScreenCopyNoticeAtTheLargestTextSize`): the test turned the phone and looked for the
  Settings list at once. On iOS 26.5 the window still read 544 by 793 points right after the turn,
  the list wasn't found, and 2 seconds later the window read 874 by 402. The test now waits up to
  10 seconds for the window to match the orientation before it scrolls. Test only.
- **Command-? on iPad, one test** (issue #301, `testCommandQuestionMarkOpensHelp`; the change
  covers `testTheHelpMenuOpensNothingInTheLockScreenCamera` too, which needs the same menu): in the
  iPadOS 26.5 Simulator the simulated
  Command-? opened SpringBoard's Help menu in 5 of 6 fresh boots when a menu test was the boot's
  first test, and in 0 of 3 after another test. Waits of 10 and 20 seconds, a second Command-?, the
  key sent to SpringBoard and a tap first changed nothing. When the menu opened, choosing its
  command opened Help. The two tests are skipped before iPadOS 27, where the menu opens every time
  (both pass on 27.2). Test only. By the owner's decision of 2026-12-14, the two tests stay skipped
  before iPadOS 27 and Command-? is not checked by hand on iPadOS 26 for 1.1.0.
- **The Compare bar's Details, one test** (`testCompareBarButtonsAreReadable`, iPhone shard 6 and
  iPad shard 5): with the Hot Pink and White themes, the glass around Details measured 51.5 points
  on iPad and 51.7 on iPhone, under the 64 the test asks. The screenshots show the capsule whole
  around the word: on iOS 26.5 its fill is the bar's own white (255, 255, 255) and its edge only a
  shadow of 247 to 252, within the 8 levels the measurement needs, so it found the word's ink.
  Before iOS 27, where the glass is the bar's color, Details itself is now measured instead: at
  least 56 points, the 64 less the 8 points by which the glass measured wider than Details in
  light and dark on the same Simulators (70.0 around 62.0). It is 62.0 on iPad and 61.7 on iPhone.
  Test only.

### The fixes and the remaining shards

The fixes above are on pull request #294. iPhone shards 3 to 6 and iPad shards 3 to 5 ran on the
iOS 26.5 Simulators from the build of `0e6956dd`, which has the fixes for #299 to #301 and not the
ones found in these shards. The build was made with Xcode 27.2 (27B52). Xcode updated itself to
27.3 (27C47) at 17:40 on 2026-12-14, and these shards started during the update, at 17:42.
Everything run after that, including each rerun below, ran under Xcode 27.3. Each UI test ran
once with no retry, and up to six Simulators ran at once. A test that failed was run again alone;
the fixed tests were run alone on a build of the final code.

The installation of Xcode 27.3's Simulator support restarted the Simulator service at 18:22, and
the Install button pressed at 18:25 restarted the test runner of the three running shards. The
tests not yet run in those three shards were run afterwards on the same build. The three tests
running at 18:25 were cut off (`testLightMeterAtTheLargestTextSize`,
`testOutOfDateLiveActivityLayoutsPassAccessibilityAudits`,
`testLockScreenCopyNoticeForEachCause`); each passed when run alone.

The counts leave out the three tests cut off at 18:25, in iPhone shards 3 and 4 and iPad shard 3.

| Shard (iOS 26.5) | Passed | Skipped | Failed | Failed tests |
|---|---|---|---|---|
| iPhone 3 | 113 | 3 | 1 | `testVoiceOverReadsTakePhotoBeforeThePhotosButton` |
| iPhone 4 | 145 | 2 | 0 | |
| iPhone 5 | 141 | 3 | 1 | `testNightBarsInSettings` |
| iPhone 6 | 149 | 5 | 1 | `testCompareBarButtonsAreReadable` |
| iPad 3 | 152 | 7 | 2 | `testNightBarsInSettings`, `testTurningIPadInNightModeNeverShowsTheStatusBar` |
| iPad 4 | 154 | 12 | 0 | none (run on 5c012ada, the review fixes) |
| iPad 5 | 170 | 11 | 2 | `testCompareBarButtonsAreReadable`, `testVoiceOverReadsTakePhotoBeforeThePhotosButton` |

Each failed test failed again run alone on the build it failed on, and each passes alone on 26.5
on the build of the final code, as do the tests the fixes touch (`testBarButtonsLightAndDark`,
`testNightBarsInCameraSheets`, `testNightBarsRightToLeftAndLargestText`, the two A to Z tests,
`testSettingsPagesHaveNoClippedTextAtTheDefaultSize`, `testLockScreenCopyNoticeAtTheLargestTextSize`,
`testPhotoSheetsHelp`, `testEveryTagHelpOpensItsTopic`, `testShareStepAndSummaryLearnMore`,
`testViewerRowLayoutOnIPhone`, `testShowSteadyHintSwitch`, `testPresetNoticesAreNoteLines`).

One finding under load was not a failure of the code: while four Simulators ran,
`testSettingsPagesHaveNoClippedTextAtTheDefaultSize` on iPad 26.5 reported "Report a Problem on
GitHub" on the About page as "Text clipped" in all three audit rounds. The screen recording of
that moment shows the row whole on one line. Run alone, the audit reported it in its first round
only, and the test passed. It is recorded here and not set aside in the test.

The watch UI tests passed on watchOS 26.5 and 27.2 (48 of 48 each). On iOS 27.2 the tests that
failed on 26.5 passed on iPhone (19 of 19) and iPad (9 of 9) on the build of `0e6956dd`, and
`scripts/run-all-tests.sh --affected` ran on the final code (`5c012ada`): it chose the whole suite,
and its repository checks, unit tests (with the coverage gate), file compatibility check, UI build
and launch screen checks passed. Its UI shards ran on iOS 27.2 on that build, up to six
Simulators at once: iPhone 817 passed, 23 skipped and 1 failed of 841; iPad 808 passed, 33
skipped and 0 failed of 841. The failure was `testATapInSpotMovesTheSpotAndTheReading` in
iPhone shard 1: the Metering menu stayed open after a tap, shown in the screen recording
(issue #306); the test passed alone. The watch UI tests passed again on watchOS 27.2 on the
build of the changes below (48 of 48).

### Changes after the full runs: Switch Camera and the lens buttons (owner decision, 2026-12-15)

After the full runs of 1.1.0 build 8, the owner added two changes and decided that they get
affected-only testing, not another full run: only the tests the changes can affect run, on
iOS 26.5 and 27.2, iPhone and iPad.

- Switch Camera is drawn selected while a front camera is in use (issue #295).
- The lens buttons show the rear lenses with none selected on a single front camera and on the
  iPhone Duo again, as in build 7; build 8 had hidden them.

`scripts/affected_tests.py select` chose the whole suite for these paths, because
`CameraReadyView.swift`, `CameraSwitch.swift` and `NopeAppUITests.swift` are shared, so the set
was chosen by hand: every test in the files for the lenses, the front cameras and the camera's
shell (`FrontLensUITests`, `DuoFrontCameraUITests`, `CameraShellUITests`, `LensNoRAWUITests`,
`LensPinchUITests`, `LensWhileBusyUITests`, `ReadoutWidthUITests`, `ButtonGalleryUITests`), the
manual's (`ManualUITests`, `HelpLinksUITests`, `ManualShotsUITests`), and each other test that
uses Switch Camera (`testFullAutoShowsOnlyTheDefaultControls`, the camera spacing, clean view
swipe, disabled contrast, bracket, focus bracket and processed marker tests that tap it): 99
tests. The front lens unit tests (`FrontLensTests`) passed, 20 of 20.

| Run (99 tests, build of `3cc2a464`) | Passed | Skipped | Failed |
|---|---|---|---|
| iPhone, iOS 26.5 | 96 | 3 | 0 |
| iPhone, iOS 27.2 | 96 | 3 | 0 |
| iPad, iOS 26.5 | 89 | 10 | 0 |
| iPad, iOS 27.2 | 89 | 10 | 0 |

The skipped tests are those for the other device and the iPhone Duo Simulator. The tests changed
after review (`FrontLensUITests`, with the new `testSwitchCameraSelectedInNightMode`,
`DuoFrontCameraUITests` and `testFullAutoShowsOnlyTheDefaultControls`; 11 tests) then passed on
the build of `0fde59e2` on all four (10 passed and 1 skipped on each).

The Light Meter's Metering menu stayed open after a tap under load (issue #306): in the iOS 27.2
run of iPhone shard 1 (`testATapInSpotMovesTheSpotAndTheReading`), and in 2 of the 4 tests that
use the menu when they ran on iPad, iOS 26.5, with five other Simulators running. The screen
recordings show the menu open for about 10 seconds after the tap. The tests passed alone on
iPhone, iOS 26.5 and 27.2. A stricter check in the test was tried and withdrawn (it failed every
run); the issue holds the evidence. On 2026-12-15 the owner checked the menu on an iPhone 16 Pro
Max with iOS 27.3, on build 8 (`95726416`): it closed on every tap while the reading was live, so
the issue is about the test.

#### The merge gate of build 8 (owner decision, 2026-12-15)

Pull request #294 (build 8, `95726416` and the commit that records this) merges on the results
above. The full UI suite did not run again on its final commit, and no `ui-tests (owner Mac)`
proof was made. Its other CI checks run as usual. This is an exception for this pull request
only, recorded in AGENTS.md; the release steps in `docs/RELEASING.md` are unchanged.

#### The merge gate of build 9 (owner decision, 2026-12-15)

Build 9 adds the fixes from the 1.1.0 security audit (issues #309, #310, #311, #312 and #314),
the rebuilt C2PA library `c2pa-lib-v0.92.0-3`, and the fix of the watch chip's Debug measurement
(#316). By the owner's decision, a narrower set ran on the Mac instead of the full suite, with the
C2PA library built from source (`NOPE_C2PA_LIB_FROM_SOURCE=1`), on `67d3e066` and, for the watch
tests, `34b9327d` (the same changes as the pushed `24055e45`):

- The repository checks, the docs build, the UI test build and the unit tests with the coverage
  gate, on iOS 27.2 and 26.5: passed (2,913 tests on each).
- The watch UI tests on `67d3e066`: 47 of 48 passed on watchOS 27.2 and on 26.5; on each, one test
  failed the check that the last result's chip shows its words whole, though the recording shows
  it drawn whole. That was the Debug measurement (#316), fixed in `34b9327d`. With the fix, the
  48 watch UI tests passed on watchOS 27.2.
- The 94 UI tests that `scripts/run-all-tests.sh --affected` lists for these changes, on iOS 27.2:
  iPad Air 11-inch (M4), 91 passed and 3 skipped; iPhone 18 Pro, 91 passed and 3 skipped. None
  failed. The skipped tests are for the other device: the iPad's three are iPhone-only sideways tests, and
  the iPhone's three are iPad-only.

The owner cut testing short on 2026-12-15 to release that day: the watch UI tests with the fix on
watchOS 26.5 and the 94 UI tests on iOS 26.5 did not run. Pull request #308 merges on these
results with a one-time bypass of the `main` ruleset, removed right after the merge, as for #294.
The full UI suite did not run on its final commit, and no `ui-tests (owner Mac)` proof was made.
This is an exception for this pull request only, recorded in AGENTS.md; the release steps in
`docs/RELEASING.md` are unchanged.

#### The accessibility release pass of 1.1.0 (owner decision, 2026-12-15)

1.1.0 is released without the manual VoiceOver and Voice Control pass that AGENTS.md
("Accessibility", "Testing is part of full coverage") makes part of the release audit. The owner
chose to skip it on 2026-12-15. The UI tests' accessibility audits (`performAccessibilityAudit()`)
and VoiceOver label tests run as usual. The What's New line that rested on a VoiceOver check
("Messages: ...", `docs/RELEASING.md`) is taken out. This is an exception for 1.1.0 only,
recorded in AGENTS.md; the release audit is unchanged for later releases.

#### The merge gate of 1.2.0 (the maintainer's decisions, 2026-12-24)

The 1.2.0 release pull request was to merge into `main` without a full UI run on its final commit;
the last paragraphs here say why it has one after all. The maintainer decided on 2026-12-24 that the UI results of pull request #400 count, that the changes
after it run the tests they can affect, and that the pull request's own UI run is canceled once
its unit tests, docs and builds have passed. The full run on `main` after the merge stays, and it
must pass before the app is submitted to the App Store.

- **The base.** The full run 51382692666 on `ae20fee4`, with one on-demand run each for the tests
  that failed or didn't run; pull request #400 lists them. 52 tests passed there only with the
  earlier version of the helper `open(_:row:)`; the run on `main` covers them.
- **Help, About and Siri** (`139fd3b1`, iOS 27, runs 51490841092, 51490844031, 51490847268 and
  51490850038): 81 tests each on iPhone and iPad. 150 passed, 11 were skipped by design and one
  failed, `testBuiltFromCommitAtTheLargestTextSize` on iPad: `open(_:row:)` turned back after one
  drag that read as unmoved. It now needs two, and the test passed three of three (run
  51500997017).
- **Each file as its own photo** (`71a3c500`, iOS 27.2, on a Mac): the tests the change affects,
  136 passed and 4 skipped on iPhone, 122 passed and 3 skipped on iPad. The unit tests passed
  (2,846 of the package, 845 of the app) with 100% coverage.
- **iOS 26.5** (`f6976e8c`, on a Mac): the package's unit tests (2,851 passed) and the app's (844
  passed), the first iPhone UI shard (86 of 90 passed, 3 skipped for iPad) and the 48 watch tests.
  One UI test failed, `testRateOrReviewIsALinkLastOnAbout`; it now measures the rows the audit
  reported ("The failures, by cause", above).
- **Sheet titles at the largest text size** (`ce075fe7` on iOS 27; the same change on iOS 26.5):
  67 tests on iPhone and 70 on iPad passed on iOS 27, none skipped (runs 51560641204, 51560644373,
  51560647978 and 51560651201). The app's 845 unit tests passed with 100% coverage. On iOS 26.5, 66
  of the 67 iPhone tests passed. `testSettingsFollowTheDarkSetting` failed on the first-run screen,
  before any sheet opened: the Simulator took two seconds to change to dark, the fault described
  under the appearance tests. It passed alone after the Simulator was started again, with no change
  to the code. A pass on a second try counts as a failure, and the maintainer accepted this one.
  The Simulator had not been started again before the run, so `testBarButtonsLightAndDark`, which
  doesn't check that the app is dark, probably passed there in light only; it is no proof of the
  dark look on iOS 26.5.

After that the time zone in HEIF and JPEG files, the way a JPEG is handed to Photos, two Night Mode
layouts and the viewer's RAW-only photo changed. Night Mode's layouts are shared screens, so on
2026-12-25 the maintainer had all UI tests run once more, before the merge:

- **The full run** 51694004806 on `bd89559c` (iOS 27.2 and watchOS 27): 771 tests on iPad (34
  skipped) and the 48 watch tests ran without a failure. Of 867 tests on iPhone (25 skipped) three
  failed: `testTheAstroSwitchIsDisabledWhileTheFramesRun`, `testRateOrReviewRightToLeft` and
  `testAssistantAccessPageAtTheLargestTextSize`. All three were faults of the tests or findings the
  recordings and measurements contradict, and each test was changed (above). The first two passed
  after the change on `d3561947` (run 51765254997).
- **iOS 26.5** (`bd89559c`, on a Mac, Xcode 27.3): the package's unit tests (2,861 passed, 2 skipped,
  2 known issues) and the app's (846 passed, 1 skipped), and the first iPhone UI shard (87 of 91
  passed, 3 skipped). One UI test failed, `testFocusNotOfferedWithoutManualFocus`; it was changed
  (above) and passed on iOS 26.5 and 27.2.
- **The lens correction instructions** (`0fb28fcf`): the script names the whole suite, because the
  change is in shared files. The maintainer decided that the closest tests are enough (saving,
  bursts, brackets, the viewer, file tags and the changed texts): 227 tests each on iPhone and iPad,
  none failed (runs 51712749640, 51712760648, 51712771768, 51712783552, 51712794758 and
  51712805407). The package's 2,883 unit tests and the app's 846 passed with 100% coverage.

- **The notes in Format** (why a RAW can look brighter than its HEIF and JPEG copies): the script
  names the whole suite again, because the texts are in a shared catalog. The maintainer decided that
  the closest tests are enough: 228 tests each on iPhone and iPad (Format, the format sheet, the
  other settings pages, Help, text size, themes and Night Mode), beside the unit tests. Pull request
  #410 names the runs and their results.

On 2026-12-25 the audit helper turned out to drop a finding that lasted when its element couldn't be
looked up in a later round, so the runs above could pass with real findings. 49 pairs of test and
device in run 51694004806 had one. Run again with the corrected helper on a Mac (Simulator, iOS
27.2), they showed three faults, which the maintainer decided to fix in 1.2.0:

- the exposure meter's scale and the lens label in Night Mode, 2.85:1, now 5.25:1;
- the camera's Settings button on iPad while Q is open, an element with no name, now none. VoiceOver
  on an iPad has not been tried;
- gray text in dark iPad popovers with the Standard theme, 3.21:1, now 5.29:1.

With these fixes, at `f83f999f` on a Mac, the unit tests with the coverage gate passed, and so did 21
of 22 runs of the related UI tests (all 9 on iPhone, 12 of 13 on iPad).
`testHelpHomeShowsSearchTheGroupsAndTheAToZ` failed on iPad on a row below the Help sheet's edge. The
audit now leaves such rows out, and the test passed with that change. This rule and the measured
Assistant Access sentence ("The failures, by cause", above) are the maintainer's decisions of
2026-12-25. The maintainer then turned Lens
Correction Instructions off by default, with new texts (`c6944615`).

All UI tests ran on `c6944615` with the corrected helper (build run 51880106408): 1,625 passed, 59
were skipped and 8 failed, seven tests on iPhone or iPad. None showed a fault in the app, and only
tests and documentation changed afterward:

- **The viewer's buttons with the device sideways** (`testViewerColumnLayout`, `testViewerSideways`,
  `testViewerReleasedPreviewLayout`): the contrast was measured on a screenshot that is cut off there.
- **"+n" in Night Mode** (`testThreePillsAndMore`): measured against the picture around its pill.
- **Small meter text** (`testOverlaysOverAWhiteScene`, `testOverlaysInThemesOverTheirWorstScenes`):
  accepted at 4.5:1 in 1.2.0 only ("Contrast findings set aside by measurement", below).
- **A canceled share** (`testNothingIsLeftAfterACanceledShare`): the container scan listed the tests'
  own settings file while iOS replaced it.

An eighth test, `testSettingsPagesHaveNoClippedTextAtTheLargestSize`, passed there but failed on a Mac
once on iPad and once on iPhone, because it measured a page that was still sliding in. Each of the
eight tests passed after its fix, once without a retry, on a Mac (iOS 27.2 Simulators), on every
device where it had failed. The fixes for the settings file and for "Meter" and "This lens: …" met no
such finding in those runs. The maintainer approved the merge on 2026-12-26. The full UI suite runs
again on `main` and must pass before the App Store submission. No `ui-tests (owner Mac)` proof
was made. The release steps in `docs/RELEASING.md` are unchanged.

After the iPhone Duo fixes the UI tests ran on `934302f7` (build run 51967427486). Three failed on
iPhone, none because of the app: small meter text in `testControlsOverWhiteAndYellowFrames`, "Unplaced
text on a sheet" in `testAstroHelperIsRedOnBlackAndSetsUpTheFrames` (both described in this file), and
`testComparisonShotShowsBothPicturesAndTheirDetails`, where the test's drag took the divider to the
slider's end. The fixes change shared test helpers, so every UI test runs again on the pull request
before the merge.

Build run 52027795351 (`b9bb6110`) and build run 52073323885 (`e910a343`) found more faults in tests
and none in the app. The first run's two were a button cut off by a sheet's edge and a tap lost while
a bar was still appearing. The second run's fixes, approved by the maintainer on 2026-12-27:

- `testHelpHomeShowsSearchTheGroupsAndTheAToZ` (iPad) and `testNoRAWSwitchDrawsTheLensOnOneLine`
  (iPhone) checked contrast after a scroll. Both now follow the rule "after a scroll" ("Audit
  coverage", below). The Help rows were under the top bar, which blurs them; the gray "Off" in
  Settings measured 5.71:1. So the baseline's row of Help scrolled to its foot leaves contrast out.
- `testSettingsPagesHaveNoClippedTextAtTheDefaultSize` (iPad, iOS 27.2) reported "Shutter Sound" on the
  Accessibility page as clipped, while the recording shows it whole. On iPad the row's title is now
  measured on iOS 27 as well as before it, here and in
  `testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize`.
- `testRateOrReviewInNightModeIsAllRed` (iPhone, iOS 27.2) reported "Send Feedback" as clipped in three
  of three rounds, as earlier runs did left to right and right to left. Every audit of About and
  Licenses at the default text size on iPhone now measures the row instead (`measuredSendFeedback`).

After that run the pull request runs only the fixed tests ("A test-only fix after a failed run"), by
the maintainer's decision of 2026-12-27; the run on `main` after the merge runs every test.

#### The accessibility release pass of 1.2.0 (the maintainer's decision, 2026-12-23)

1.2.0 is released without the manual accessibility pass of issue #320 that AGENTS.md
("Accessibility", "Testing is part of full coverage") makes part of the release audit. The
maintainer waived it for 1.2.0 on 2026-12-23, and the issue moved to 1.3.0. The UI tests'
accessibility audits (`performAccessibilityAudit()`) and VoiceOver label tests run as usual. This is
an exception for 1.2.0 only; the release audit is unchanged for later releases.

### The iOS 27 APIs and their iOS 26 fallbacks (issue #287)

The app supports iOS 26.0 and later, and uses these newer APIs behind `if #available` or
`@available` checks. Each fallback is the path taken on iOS 26. Where the fallback is a decision,
it is a plain value in `OlderSystemFallbacks` (`Sources/NopeCapture/OlderSystemFallbacks.swift`),
checked by unit tests on every iOS version; the calls into AVFoundation around it need a camera
and are covered by the release's iOS 26 run (docs/RELEASING.md) and the device checks.

| Where | API (version) | Fallback on iOS 26 | Test |
|---|---|---|---|
| `CameraDisplay.display(forHingeStatus:)` | `DeviceHinge.Status` (27.1) | not called | `CameraDisplayTests` (skips before 27.1) |
| `CameraDisplayFollower.body(content:)` | `onHingeChange` (27.1) | the screen as it is, one display | the iOS 26 UI run: every camera screen |
| `SystemCaptureHardware.physicalDeviceTypes` | the iPhone Duo front camera types (27.1) | the other physical types | `MappingTests` (`discoveryTypes(includesDuoTypes: false)`) |
| `AVCaptureDevice.Format.exposureSupport(lensAperture:)`, the priority modes (photo and video formats) | `supportsExposureModeCustom(lensAperture:duration:iso:)` (27.0) | no shutter, ISO or aperture priority; manual exposure stays | `OlderSystemFallbacksTests.onIOS26ManualExposureStaysAndThePriorityModesAreUnavailable` |
| `SystemCaptureHardware` custom exposure | `setExposureModeCustom(lensAperture:duration:iso:)` (27.0) | `setExposureModeCustom(duration:iso:)` with a fixed ISO and duration, nothing otherwise | `OlderSystemFallbacksTests.aCustomExposureNeedsAFixedISOAndDuration` |
| `SystemCaptureHardware.iso(_:format:)` | `AVCaptureDevice.autoISO` (27.0) | the current ISO | `OlderSystemFallbacksTests.autoBecomesTheCurrentValueAndTheOthersStay` |
| `SystemCaptureHardware.duration(_:format:)` | `AVCaptureDevice.autoExposureDuration` (27.0) | the current duration | `OlderSystemFallbacksTests.autoBecomesTheCurrentValueAndTheOthersStay` |
| `SystemCaptureHardware.aperture(_:format:)` | `autoLensAperture`, `currentLensAperture`, the format's aperture range (27.0) | not called: only the iOS 27 custom exposure uses it | none needed |
| `AVCaptureDevice.Format.exposureSupport(lensAperture:)`, the aperture (photo and video formats) | `minLensAperture`, `maxLensAperture`, `recommendedLensApertureStops` (27.0) | the fixed `lensAperture` | `OlderSystemFallbacksTests.withoutTheIOS27RangeTheApertureIsTheLenssFixedValue` |
| `SystemCaptureHardware.findsFlicker(_:)`, `reportsFlicker(_:)` and `observeReadings` | `activeExposureSignals`, `supportedExposureSignals` (27.0) | `false`: no flicker hint and no Flicker Hint switch | `LensCatalogTests.closestFocusAndStabilizationAreWhatTheCameraReports`, `VideoSettingsRowsTests.flickerHintNeedsACameraThatReportsFlicker` |
| `SystemExternalStorage.concerns(of:)` | `AVExternalStorageDevice.reasonsNotRecommendedForCaptureUse` (27.0) | no reason: Save To says only that iOS doesn't recommend the drive | `ExternalDriveTextTests.aDriveThatIsNotRecommendedSaysWhy` (the line without a reason); `DriveConcernTests` skips before 27.0 |

The Simulator has no camera, so the capture rows run on iOS 26 only through the unit tests and
the simulated camera; a device on iOS 26 is the only place the AVFoundation calls themselves run.
Add a row here with any new `#available` check.

## File compatibility (issue #58)

Every file the app can save must open (AGENTS.md, "Every setting the device allows"). This has two
parts: an automated matrix of generated files, and a recorded table of manual checks in other
apps.

### The automated matrix

`FileCompatibilityTests` (`Tests/NopeSigningTests`) saves every format and setting the app
offers through the real save pipeline: `PhotoSaver` with `RAWDeveloper`, the system HEIF and
JPEG encoders, `ImageIOReadBack`, the metadata allowlist and `ContentCredentialsSigner` with the
Simulator's software key. Only the camera is replaced. No device files or anyone's photos are
used:

- the DNG is written by a test-only writer (`FixtureDNG`) from exactly the replacement metadata
  `MetadataPlan` builds for it, as AVFoundation does on a device, with generic camera and lens
  names;
- the RAW renderer is a stand-in that returns a flat 256 × 256, 16-bit Display P3 image with the
  DNG's own ImageIO properties, as `CoreImageRAWRenderer` does;
- the processed fallback HEIF and JPEG are written by the system encoder with the dictionary the
  capture backend gives AVFoundation.

The cases (260 files; `theMatrixCoversEveryOption` fails if an option is added without one):

| Group | Cases | Files |
|---|---|---|
| Metadata switch classes | first launch, each of the 13 items alone (with a name and copyright for "Your name and copyright", a location for "Location"), and every item on; each signed and unsigned | DNG, HEIF, JPEG |
| Lenses | ultra wide, wide, telephoto and front, every item on, signed | DNG, HEIF, JPEG |
| File options | each compression (system default, maximum, high, medium) × HEIF 8 and 10 bits × Display P3 and sRGB × Standard and Flat, signed | HEIF, JPEG |
| Processed fallback | HEIF and JPEG, first launch and every item on, signed and unsigned | HEIF or JPEG |
| Orientation | all eight orientations, as taken (wide) and mirrored (front); a mirrored fallback HEIF and JPEG | DNG, HEIF, JPEG |
| Location | on with a southern, western, below-sea-level location; on without an altitude; off with a location available | DNG, HEIF, JPEG |
| Series | bracket frames at −2, 0 and +2 EV, three burst frames, three Astro frames (10 s, ISO 3200), with exposure settings, date and sub-second time on | DNG, HEIF, JPEG |

Each saved file must:

- open in ImageIO as its own type (`com.adobe.raw-image`, `public.heic`, `public.jpeg`) with
  exactly one image;
- report the expected orientation: the system's, mirrored for a mirrored photo
  (`MetadataPlan.mirroredOrientation(_:)`), and 1 for a developed copy;
- report the expected bit depth (16 for the DNG, the chosen 8 or 10 for a developed HEIF, 10 for
  the fallback HEIF, 8 for JPEG), and for HEIF and JPEG decode at 256 × 256 in the chosen color
  space with an ICC profile (`ProfileName`);
- carry exactly its allowlisted tags: no read-back violation, and every non-empty value the plan
  wrote is in the file (compared with the project's tag reader: ImageIO doesn't report an empty
  `Make` in a DNG, or `OffsetTimeOriginal` in a DNG without `DateTimeOriginal`, though both are
  in the file; iOS 27.2 Simulator, 2026-11-14);
- when signed, validate with the C2PA library's reader: `Valid`, the hash assertion matches,
  and `signingCredential.untrusted` (the anonymous per-photo certificate) is the only failure;
  when unsigned, carry no manifest.

If a photo isn't saved at all, the test records each file's read-back violations.

Every DNG of the matrix holds a preview placed by the app's writer (`DNGPreviewWriter`, issue
#131), with a stand-in picture because ImageIO doesn't decode a hand-built DNG; HEIF and JPEG
hold none. A preview DNG's bit depth is read from IFD0's `BitsPerSample` with the project's
reader, because the iOS Simulator's ImageIO reports `Depth` 8 (the preview's) for a DNG with a
preview. What other apps do with the preview is device check 19 ("The preview inside RAW files
on a device" below).

**What it found.** With "Lens make and model" on and a HEIF or JPEG selected, no photo was
saved: ImageIO reports a DNG's `LensSpecification` and `LensModel` again under `{ExifAux}`, the
developed copy copied those keys, and ImageIO wrote them into the HEIF and JPEG as XMP
(`aux:LensInfo`, `aux:Lens`), which the read-back rejects. Fixed: a HEIF or JPEG never gets
`{ExifAux}` values (`MetadataPlan.isWritten(_:in:)`); the EXIF lens tags carry the same values.
Every other combination passed before the fix. Whether a camera DNG makes ImageIO report
`{ExifAux}` the same way is a device check below.

**What it can't show.** The DNG's layout comes from AVFoundation on a device, not from
`FixtureDNG`; ImageIO doesn't decode a hand-built DNG's pixels, so DNG colors, exposure and
editing are checked by hand; the Standard and Flat looks differ only in the rendered pixels,
which the stand-in renderer doesn't make (the looks are checked by "Developed looks" above); the lens correction opcodes and the contents of Apple's maker note come only from
the camera, so the fixtures have none (the maker note fixture is an opaque block).

### External validators

Run the tests with `TEST_RUNNER_NOPE_COMPAT_FIXTURES=<directory>` to also write every file there
with a `manifest.tsv` (name, format, signed, device-processed), then:

```sh
TEST_RUNNER_NOPE_COMPAT_FIXTURES=$PWD/compat-fixtures xcodebuild test -scheme NopeKit-Package \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' \
  -only-testing:NopeSigningTests/SavePipelineTests/FileCompatibilityTests
scripts/check-file-compat.sh compat-fixtures          # every validator that is installed
# The pinned, checksum-verified validators CI uses, in a directory of your choice:
PATH="$(scripts/install-file-validators.sh "$PWD/build/file-validators"):$PATH" \
  scripts/check-file-compat.sh --require "c2patool exiftool" compat-fixtures
```

`check-file-compat.sh` runs c2patool on every file (signed: `Valid` with
`signingCredential.untrusted` the only failure; unsigned: no manifest), `exiftool -validate` on
every file (errors fail, warnings are printed) and Adobe's `dng_validate` on every DNG when it is
installed. None of them is part of the app. c2patool and exiftool are maintainer-approved for CI
(`security/allowed-dependencies.txt`, `THIRD_PARTY.md`): `scripts/install-file-validators.sh`
downloads c2patool 0.28.4 (the project's universal macOS release asset) and exiftool 13.55 (the
latest production release, from SourceForge or CPAN), checks each against its pinned SHA-256
before unpacking it, and checks the installed versions. CI writes the fixtures in `unit-tests`,
and the `file-compat` job runs on every build with `--require "c2patool exiftool"`, so a missing
validator fails it. `dng_validate` doesn't run in CI; the maintainer approved it for local checks
(2026-12-24), built from Adobe's DNG SDK outside this repository. Updating a pin is a
reviewed change to the script, with the new checksum.
`scripts/test-check-file-compat.sh` tests the script with stand-in validators.

**Run locally on 2026-12-24** with the pinned validators, on the 268 files the 1.2.0 tests write
(72 DNG, 98 HEIF, 98 JPEG, iOS 27.2 Simulator): passed. All 68 signed files are `Valid`, with
`signingCredential.untrusted` the only failure, the 200 others hold no manifest, and exiftool
reported no errors.

**Run locally on 2026-11-16** with `scripts/install-file-validators.sh` (c2patool 0.28.4,
exiftool 13.55) on the 280 fixtures of this branch: `check-file-compat.sh --require "c2patool
exiftool"` passed. c2patool reported every signed file `Valid` with `signingCredential.untrusted`
the only failure, and no manifest in any unsigned file; exiftool `-validate` reported no errors.
It printed warnings, which don't fail the check: on 106 of the JPEGs, "Missing required JPEG"
tags `YCbCrPositioning` (0x0213), `ComponentsConfiguration` (0x9101) and on 90 of them
`ColorSpace` (0xA001), on 19 `GPSVersionID` and on 6 `ExifVersion`; on 45 DNGs, "[minor] Invalid
date/time format for EXIF:ModifyDate" (the empty `DateTime` a DNG carries with Date and Time off,
issue #65). The JPEG tags are on the allowlist where they apply but ImageIO didn't write them;
the files open. Whether to supply them is a follow-up.

**Run locally on 2026-12-24** with `dng_validate` (Adobe DNG SDK 1.7.1, build 2835) as well, on the
268 fixtures of the 1.2.0 code: `check-file-compat.sh` passed, and `dng_validate` reported no error on
the 72 DNGs. Its warnings, which don't fail the check: "Too little padding" on each edge of all 72,
because the fixtures' made-up RAW image has no spare pixels and no crop tags (whether real DNGs get it
is for the device files), and "IFD 0 DateTime has unexpected count (1)" on the two DNGs with Date and
Standard File Tags off (the empty `DateTime` of issue #65).

**Run locally on 2026-11-14** (Mac with macOS 27.2.1, iOS 27.2 Simulator), on the 260 files:
c2patool 0.29.0 (installed on the Mac by hand) reported every signed file `Valid` with
`signingCredential.untrusted` the only failure and found no manifest in any unsigned file; `sips`
on macOS opened every file as its type (62 DNG, 99 HEIC, 99 JPEG). exiftool and `dng_validate`
weren't installed, so they haven't been run on these files.

### Fixed tags and Color Space Tags

The matrix saves every case with Color Space Tags on (the default) except `standardTagsOff`:
first launch and every item on, signed and unsigned, as RAW, HEIF and JPEG and as each processed
fallback, with the minimal set (`theMatrixCoversEveryOption` requires both states, for every
format and each fallback). `StandardFileTagsEncodingTests` encodes HEIF and JPEG in each color
space and checks what ImageIO keeps: every tag, except `ColorSpace` in a Display P3 JPEG, which
ImageIO drops; the read-back passes either way.

`exiftool -validate` on the 300 fixtures (iOS 27.2 Simulator, exiftool 13.55, 2026-11-16, when one
switch, Standard File Tags, covered every fixed tag; no errors in any file). **With them on:** HEIF and DNG files report no warnings; a DNG without its date
no longer reports "Invalid date/time format for EXIF:ModifyDate" (exiftool accepts the standard's
blank form, `    :  :     :  :  `, and reports the empty text); the GPS version, `ExifVersion` and
`ComponentsConfiguration` warnings are gone. Two remain on JPEGs, because ImageIO can't write
those tags (`docs/PRIVACY.md`, "Fixed tags and Color Space Tags"): "Missing required JPEG IFD0 tag 0x0213
YCbCrPositioning" (106 JPEGs, all of them) and "Missing required JPEG ExifIFD tag 0xa001
ColorSpace" (90, the Display P3 ones). **With them off** (the `standardTagsOff` cases): the
minimal set's warnings, on JPEGs `YCbCrPositioning`, `ColorSpace`, `ComponentsConfiguration`,
`ExifVersion` (processed fallback) and `GPSVersionID` (with a location), and on DNGs the
`ModifyDate` format. Since 1.3 (maintainer's decisions of 2026-12-28) the app always writes
`ExifVersion`, `FlashpixVersion`, `GPSVersionID` with a location, and a DNG's blank `DateTime`, so
those warnings should be gone from the `standardTagsOff` cases, and `ColorSpace` and
`ComponentsConfiguration` should remain; exiftool hasn't been run on them since.

**Device checks:** with the date off, a RAW is saved on each lens and its `DateTime` is the
19-character blank date; with Location on, the HEIF, JPEG and DNG carry `GPSVersionID` 2.3.0.0;
an exiftool dump of a JPEG and a HEIF shows `ExifVersion` and `FlashpixVersion` with Color Space
Tags on and off, and `ComponentsConfiguration` and `ColorSpace` as in `docs/PRIVACY.md` with it on
only; the processed fallback keeps the system's own values where it has them.

### Manual checks in other apps

Record each result with the file it was checked on (a photo taken on a device with the release's
build), the app and its version, the date, and what was seen: opens, orientation, colors and
exposure, metadata as in `docs/PRIVACY.md`, and the signature where the app shows it. Write only
what was observed; a cell stays "not yet checked" until someone checks it.

Files: **DNG** (each lens, signed), **DNG unsigned**, **HEIF 10-bit P3**, **HEIF 8-bit sRGB**,
**JPEG**, **Fallback** (a lens without Bayer RAW), **Mirrored** (front camera, Mirror Front
Camera on), **Series** (a bracket, burst or Astro frame).

Release 0.2.0:

| App | DNG | DNG unsigned | HEIF 10-bit P3 | HEIF 8-bit sRGB | JPEG | Fallback | Mirrored | Series |
|---|---|---|---|---|---|---|---|---|
| Photos on iPhone (including editing the RAW) | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| Photos on iPad | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| Photos on Mac (including editing the RAW) | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| Preview on Mac | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| RAW editor 1 (for example Lightroom) | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| RAW editor 2 (for example darktable or RawTherapee) | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| Google Photos | — | — | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| Windows Photos | — | — | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| Upload to a sharing site (for example iNaturalist, JPEG) | — | — | — | — | not yet checked | — | — | — |
| exiftool `-validate` on the device files | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |
| `dng_validate` on the device files | not yet checked | not yet checked | — | — | — | — | — | not yet checked |
| c2patool on the device files | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked | not yet checked |

"—" means the issue's matrix doesn't ask for that combination. If a file fails in an app, open an
issue; a setting whose files don't open is fixed or stops being offered.

**Device checks for this matrix:** with "Lens make and model" on, a RAW plus HEIF plus JPEG photo
is saved on each lens (the `{ExifAux}` fix above), and its HEIF and JPEG carry EXIF `LensModel`
and no XMP `aux:` properties (exiftool `-a -G1`).

## UI tests and accessibility audits

```sh
xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeApp \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' CODE_SIGNING_ALLOWED=NO
xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeApp \
  -destination 'platform=iOS Simulator,name=iPad Air 11-inch (M4),OS=27.2' CODE_SIGNING_ALLOWED=NO
```

The `NopeApp` scheme also holds the `NopeAppIntentsUITests` bundle ("Siri and Shortcuts in the
UI tests"), which needs iOS 27 and a signed build. On an iOS 26 Simulator add
`-only-testing:NopeAppUITests` (or `-skip-testing:NopeAppIntentsUITests`): `xcodebuild test -scheme
NopeApp` loads that bundle too and fails there. The CI shards already pass `-only-testing`.

The same tests run on an iPhone and an iPad Simulator, one at a time (running both at once
stalled the test runner on the CI runner), in portrait and landscape (`XCUIDevice.orientation`).
The iPhone camera layout stays in portrait when the device turns, and its icons and text turn
upright; the tests check that the window stays portrait, the shutter stays below the picture,
and Settings rotates. On iPad the window rotates and the shutter is in the column beside the
picture. Running the iPhone tests on an iPhone SE (3rd generation) Simulator covers the
4.7-inch layout, where the lens row overlays the bottom of the picture.

The iPhone sideways tests turn the device with `turnSideways(_:to:mode:)`, which polls (every
0.2 seconds, for up to 10) until the camera shows the turned layout: the drive mode named on the
picture, turned to the new side. A turn the app never shows fails the test; it is not skipped,
so a sideways layout can't go untested while the run stays green. The one exception is the
iPhone Duo Simulator, whose outer display doesn't pass the turn to the app: the test is skipped
there, CI doesn't use it, and the turned layout is checked on a device ("iPhone Duo").
`testAWideVideoIsAsWideAsTheScreen` turns the iPhone itself and leaves its two turns out on that
Simulator, since the picture keeps its frame when the iPhone turns and so can't show whether the turn
arrived; its upright checks still run. The same exception, only when the turn didn't arrive within 10
seconds, have the sideways Settings tests, through
`skipIfTheDuoDidNotTurn(_:)`: `testSettingsSearchFieldScrollsAwaySidewaysAtTheLargestSize`,
`testSettingsPagesHaveNoClippedTextSidewaysAtTheDefaultSize` and
`testSettingsPagesHaveNoClippedTextSidewaysAtTheLargestSize`. The Duo is known by its model identifier, iPhone19,4,
not by the Simulator's name.

On the closed iPhone Duo iOS draws a page's bar buttons (Back, "?") in a strip at the right edge of the
screen, under the clock, and not in the navigation bar (iOS 27.2 Simulator, 2026-12-29). A test that goes
back uses `backButton` (`UITestSupport.swift`), which finds the button in either place, not
`navigationBars.buttons`.

The time and the signal are in that strip too, so the camera is centered beside it, not across the
window: `testVideoAtTheLargestTextSize` checks the format line against the Record button on every
device, and against the middle of the window on every device but the iPhone Duo Simulator.

A UI test that waits for something to change uses `waitUntil(timeout:poll:_:)`
(`UITestSupport.swift`, issue #124), which checks a condition every 0.2 seconds against a
deadline on the monotonic clock (`ContinuousClock`), never a `Date()` deadline: a change of the
Simulator's or device's time can't cut the wait short or stretch it. The camera probe of the
Debug tools (`CameraProbeHelpers.swift`) waits the same way.

**UI test targets hold only tests that launch the app (issue #336).** A test that needs no app is
a unit test under `Tests/`, where it doesn't wait for a Simulator on both devices.
`scripts/check-repo.sh` fails on a file in `App/*UITests` that declares an `XCTestCase` class
and never names `XCUIApplication`, unless a comment in it says why the test can't move, after
"Launches no app:" (as `HelpSheetAuditRuleTests` does: its rule takes
`XCUIAccessibilityAuditType` and belongs to this target's audit helper).

**No unexplained fixed waits (issue #334).** A UI test doesn't sleep for an animation, a turn or
a layout pass: it waits for the state it needs (`appears(timeout:)`, `waitUntil`, an element
going away), or until the layout holds still: `waitForStillLayout(_:timeout:)` reads the frames
of every element in one snapshot (`layoutFrames(_:)`) and returns once two readings 0.3 seconds
apart are equal (`waitUntilUnchanged(timeout:interval:_:)`), with the old sleep's length as its
longest wait. A wait that has to be fixed (a test that checks nothing leaves on a timer, time
away from the app, the pause inside a wait for a condition) has a comment just above it that
starts "Fixed wait:" and says why. `scripts/check-repo.sh` fails on a `Thread.sleep`,
`Task.sleep`, `sleep(`, a wait on an expectation nobody fulfills, or a run of the run loop in
`App/*Tests*` without that comment (`scripts/test-check-repo.sh` has a passing and two failing
cases).

The night mode checks (`nonRedPixels`) count every sampled pixel that isn't red or black. On
iPad they leave out the window's bottom trailing corner (`windowCorner(_:)`, 40 points), where
iPadOS draws its window resize control: it is the system's, drawn outside the app's views where
night mode's red can't reach, and `persistentSystemOverlays(.hidden)` hides it only after a
delay. Everything else on the screen must be red or black.

The top bars in Night Mode (`NightBarUITests.swift`; items 30 and 35 of the 1.1 bug list) are
checked at every point, not every fourth: each bar's frame grown by 6 points has no pixel that
isn't red or black, each of its buttons has a red mark and a target of at least 44 by 44 points
(Done's glass is measured as in `BarButtonUITests`), and on a pushed page `BackButton` is at the
bar's outer end. XCTest lists the night bar's trailing items before its back button, so tests
go back with `buttons["BackButton"]`, which the system back button answers to as well, not
with the bar's first button. The system draws a bar item's glass outside Night Mode's red, so the system back
button stayed gray (1448 to 1452 pixels on the iPad Simulator, 1451 on the iPhone Simulator);
in Night Mode each pushed page draws its own red back button (`nightBarBack()`), which keeps the
system's identifier, a tap anywhere in its 44-point target, and a swipe from the leading edge.
The walks cover every Settings page and the pages pushed from them, Help, Settings search, the
camera's sheets and their pushed pages, Burst, the viewer's share step, and Format and Light
Meter right to left and at the largest text size, and Compare and its Details page
(`testNightBarsInCompare`; `testCompareBarButtonsAreReadable` measures their contrast only). `testNightBackCommandBracket` goes back from a pushed page with
Command-[ on a hardware keyboard, which the night back button answers to; it passes on the
iPhone and iPad Simulators (iOS 27.2). The Self-Timer and Burst sheets open at the medium
height, which the system draws scaled down: their 44-point bar buttons measure 42.4 points
there, so their targets are not checked by this test (`nightBarScaledSheets`). The "?" is drawn
red on the Simulator either way; only a run of `testNightBarsInSettings` on a device shows item
30.
`testNightModeSwitchedOnAPushedPageKeepsItsState` switches Night Mode on and off with
`-NopeSimulatedNightModeSwitch` while Save Preset shows with a name typed: the page and the name
stay after each switch, the bar is all red while it is on, and the back button goes back after.
On iPad, Night Mode turned on moves Settings from its popover to a sheet, which is built anew;
the page stays because Save Preset and Rename Preset are values of Settings' navigation stack
(`PresetNamePage`), and the name because it is kept in `SettingsNavigation` too (item 42 of the
1.1 bug list: before, the sheet opened on Presets and the name was gone).
The other Night Mode checks no longer leave the back button out.

Every test runs in the system's light setting, the Simulator's default, unless it sets dark
with `useAppearance(_:)`; `tearDown` waits (up to 30 seconds) until no photo is being saved,
closes the app, then restores portrait and, only if it changed, light. Every screen is dark in
either setting (the maintainer's decision of 2026-12-29), so the audits run once, with no separate
runs for light and dark. `AppearanceUITests` samples the screenshot's light share:
`testEveryScreenIsDarkInTheLightSetting` checks first run, the camera, Settings and a page of it
(also while the setting changes under it), Presets, Camera Access Is Off and Help in the light
setting, and `testCameraSheetsStayDarkInTheLightSetting` the camera's own sheets. The rule and the
themes' appearances are unit-tested (`ScreenAppearanceTests`, `DesignTokensTests`).

Before 1.3.0 Settings, Presets, first run and the camera access screens followed the setting. The
two notes below are from that time; the tests that set the setting still need it to apply.

What we observed on the iOS 27.2 Simulator (Xcode 27.2), locally and on the runner: on a new
Simulator whose first change of the light or dark setting came from a test
(`XCUIDevice.appearance`), that change didn't apply, nor did any later one, from a test or from
`xcrun simctl ui <device> appearance`, until the Simulator booted again; the system's own
Settings app stayed light too, and the appearance tests failed on every CI shard (0.97 light
where dark was expected). On new Simulators whose first change came from simctl, every later
change applied, in each of our tries. The cause isn't known. `scripts/run-ui-test-shard.sh`
therefore switches the Simulator to dark and back with simctl before the tests, reads each
setting back and stops the shard if it didn't take, and `useAppearance(_:)` waits up to five
seconds for the device to report the new setting. On a new local Simulator, run
`xcrun simctl ui <device> appearance dark` and then `light` once before these tests (or boot it
again if a test changed the setting first).

A Simulator kept booted between runs on a Mac showed a second form of this (2026-12-05, one
iPad Simulator of seven with the same device type and runtime): the device reported each new
setting, but a running app didn't always get it, so on iPad
`testSettingsOpenInTheSettingChangedUnderTheCamera` and `testSettingsFollowTheDarkSetting`
failed there, with and without the change under test, and passed on the others. Every change of
the setting from a test took 2 seconds on that Simulator, XCTest's own limit, against under a
tenth of a second on the others, and switching it with simctl before each run didn't help.
After it was booted again the changes took a twentieth of a second and the tests passed. The
cause isn't known; neither the app nor the tests were at fault. So `scripts/run-ui-test-shard.sh`
shuts down a Simulator that is already booted and boots it again before its tests, and
`useAppearance(_:)` records a change that took XCTest's limit, which the appearance assertions
then name in their failure message.

The Apple Watch app (issue #63) has its own UI tests on the watch Simulator, with a simulated
phone (`-NopeSimulatedPhone ready|notSigned|notRunning|permissionDenied|unreachable|countdown`,
and for Video `video|videoNoSound|videoNotSigned|videoFramesMissing|videoDrive|videoNight|videoSaving|timeLapse`,
Debug builds only), because a UI test can't drive a paired iPhone:

```sh
xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeWatch \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 12 (46mm),OS=27.2' CODE_SIGNING_ALLOWED=NO
```

They run the full accessibility audit in every state (ready, a signed and an unsigned result,
the camera not running, camera access declined, the phone not reachable, the countdown and its
cancel, the delay list, and the largest text size) with no exceptions. The audit flagged the
title "nope." as a label that isn't human-readable, so the watch screen has no title. The watch
tests aren't in the iPhone shard list; CI runs them in their own job.

`audit(_:)` in `NopeAppUITests.swift` runs every audit with these documented exceptions; every
other finding fails the test:

- an element cut by the window's edge (a form row below the fold), and a contrast finding with
  no element, which comes from such a row: the audit measures the clipped edge;
- the same for a row cut by the upper or lower edge of a popover (Settings on iPad). In build
  44098207588 `testSettingsAtTheLargestTextSize` failed on iPad with "Dynamic Type font sizes
  are partially unsupported" on the Choose Details header "In Each Photo", whose frame (695.5
  to 779 points down) ran 27 points past the popover's lower edge (752); the build before it
  passed with the same code in Settings. It wasn't reproduced locally;
- on Help's pages on iPad, the same for a row that the sheet's lower edge cuts or hides
  (`NopeAppUITests.isPastTheSheetsLowerEdge`, tested in `HelpSheetAuditRuleTests`): the list keeps
  the row in the accessibility tree while the sheet doesn't draw it. On 2026-12-25
  `testHelpHomeShowsSearchTheGroupsAndTheAToZ` failed on the iPad Air 11-inch (M4) Simulator with
  "Contrast failed" on a line 922.5 points down, 1.02:1, below the sheet's edge at about 919. A row
  wholly in the sheet still fails, and iPhone is unchanged;
- in `OverlayUITests`, a finding on text that was below the fold before the audit: the audit
  scrolls such text into view itself and measures it while the scroll view moves (on iPad at the
  largest text size it reported a manual control row 1,324 points down as low contrast at the
  place it scrolled it to);
- a Dynamic Type finding on text in the bottom fifth of the window: the audit enlarges the text
  past the edge and can't measure it (the same text styles are measured higher up elsewhere);
- in `ExposureAidsUITests`, on iPad, a "Text clipped" or Dynamic Type finding on an element in
  the bottom fifth of the Settings popover (`NopeAppUITests.isEnlargedPastThePopoverLowerEdge`,
  the two rules above applied to the popover; 2026-12-09, iPad Air 11-inch (M4) Simulator, iOS
  27.2). `testSettingsRowsAndManualTools` was reported "Text clipped" on the Live Aids notes at
  the popover's foot in every run, while a screenshot taken just before the audit shows both
  notes whole. A finding higher up still fails;
- the rules added with the 1.0.0 interface, each reviewed in the release code review (issue #79):
  - a "Text clipped" finding on an element in the bottom fifth of the list or popover that
    scrolls it. The finding's full text is "Text of this element may be clipped at larger
    Dynamic Type sizes": as for the Dynamic Type check above, the audit enlarges the text where
    it is and pushes a row at the lower edge past it. On HEIF and JPEG Copies scrolled to its
    end, the audit reported Restore Defaults and the footer under it in three audits in a row,
    on iPhone and in the iPad popover and night-mode sheet, while screenshots taken with each
    finding show both rows whole. A finding higher up fails;
  - a "Text clipped" finding with no element: it can't be placed or measured. The audit
    reported it on the Accessibility page, whose last row is at the lower edge (the recording
    shows every text whole), and on Details in Each File with the location notice at the
    largest text size;
  - on iPad, "Potentially inaccessible text" with no element while a popover is open. The
    audit reads the screen's text and reports text it can't match to an element; beside a
    popover it read the camera screen's text that the popover's edge cuts ("ff" and "e. in
    the Settings app." of "Camera Access Is Off" beside the Format page, "Tint" of the live
    readout beside Viewfinder Overlays, in the failing runs' recordings). The Settings list
    with its search field passed the same check where no text was cut;
  - "Text clipped" on the Live Activity row's title or explanation in Settings
    (`isLiveActivityClippedText`; issue #153; see "The clipped-text finding in Settings").
    Matched by the finding's own text, while the Settings page that holds the row is open, not by
    which rows are on screen; the same words on any other screen, any other finding on the row,
    the Dim After row's texts and every other clipped text still fail, which
    `testTheClippedTextExceptionMatchesOnlyTheRowsTexts` checks for the texts. Since this hides
    the one automated check of the row's text, the manual accessibility pass before a release
    reads the Live Activity row at the largest text size;
  - a contrast finding on a disabled control (the RAW row while it is the only format, the
    button gallery's disabled states, a lens button while the self-timer
    counts down), only when the control, measured from a screenshot of its frame, is at or
    above the floor of a disabled control, 3:1 (issue #142, decision 51; "Contrast findings set
    aside by measurement" below). Until 1.1.0 every audit helper dropped these findings without
    measuring, at the tokens' 40% opacity; that exemption is gone, and a disabled control below
    3:1 fails the audit like an enabled one (`MeasuredContrastTests`);
  - in the scrolling camera layout, a contrast finding on a row partly under the pinned Q and
    shutter row (it runs from above the pinned row into it): the audit measures the part the
    pinned row covers. The pinned row's own buttons, and every row wholly above it, are checked;
  - in the button gallery's and the Photo Format sheet's contrast passes, a finding on a
    control cut by the window's edge, and in the sheet's pass one with no element: the same
    two rules as the first item of this list, in helpers that run the contrast check alone;
  - while the Quick Start guide is open, "Potentially inaccessible text" with no element
    (`GuideUITests.isGuidePictureText`): each page's picture is the camera's own control, shown
    as decoration and hidden from VoiceOver by design, so the audit finds text with no element.
    It is matched by the finding's description, where the other rules match the audit type,
    and only while the guide's Close button exists; every text of the page itself is an element
    and is audited (see "The Quick Start guide on a device").
  - on iPad, while a Help topic opened from a "?" or Learn More is a sheet over another screen
    (`LearnMoreUITests.auditHelpTopic`): "Potentially inaccessible text" (or element) with no
    element and a contrast finding with no element, both on the dimmed screen below that the
    sheet's edge cuts, as beside a popover and beside Bracket Settings; and "Text clipped" on the
    bar's inline title, whose whole text the topic's first row (`help.title`) holds and both
    devices check. A contrast finding on a topic row that reaches past the bottom of the topic's
    list is set aside and logged only until that row is scrolled into view and audited again:
    the sheet's edge cuts that row, and the audit measures it against the dimmed screen below
    the edge. The row is found by its label and frame; a row set aside twice, or a topic still
    cutting rows after six scrolls, fails. In Night Mode on iPad (`openHelpTopic(inNightMode:)`)
    the contrast check is left out and the red title is measured from the screenshot at 4.5:1
    or more, as `testWarningTopicInNightModeIsAllRed` does. A
    "Text clipped" finding on the title row, and every other finding on an element, contrast
    included, still fail;
  - on the Photo Format sheet after it was scrolled, every "Text clipped" finding: the audit
    reported the Show Processed Marker explanation on iPhone and the switch's title in the iPad
    popover (184.5 points wide beside the switch at the default size) as text that may be
    clipped at larger sizes, while screenshots show both whole, the title also at the largest
    text size, where it wraps onto three lines;
  - on iPad, "Dynamic Type font sizes are partially unsupported" on the heading "Only in iPad
    Version" of Compare's Details page (`isMeasuredCompareHeadingFinding`; issue #290). The page
    starts with what each photo is, and the audit enlarges that text above the heading. The
    iPad Air 11-inch (M4) Simulator (iOS 27.2) reported it in all three rounds, the iPhone 18
    Pro not at all. `testCompareDetailsHeadingGrowsWithTheTextSize` measures the heading. With
    both descriptions in one list row the audit also reported the same finding with no element, in
    all three rounds of two tests. With two rows in one section it was gone on the iPad, but the
    iPhone 18 Pro reported the second description's text. Neither is set aside: with a section for
    each photo, neither Simulator reports them. The iPhone 18 Pro then reports the heading "Only
    in Phone Version", 731 points down, which the rule for the list's bottom fifth skips;
  - in `testNightModeSettingsScreensAtTheLargestTextSize` only, on the scrolled Honesty page, a
    Dynamic Type finding on the heading "No Data Collected" (`isMeasuredHonestyHeadingFinding`;
    the maintainer's decision of 2026-12-22). GitHub's iPhone runner (Xcode 27.2) reported it in
    all three rounds of build run 51038575635; a Mac (Xcode 27.3) with the page at the same place
    did not. `testHonestyHeadingsGrowWithTheTextSize` measures the page's first six headings;
  - in the Photo Format sheet after it was scrolled, a Dynamic Type finding with no element. The
    audit steps through the text sizes; at the small ones the list goes back to its top, and at
    the largest again the text it was measuring is off the screen. An iPhone SE (3rd generation)
    Simulator (iOS 27.2) reported it at the largest text size with RAW alone and with RAW and
    HEIF chosen, while the recording shows the text at each size. A finding on an element still
    fails. Set aside by the maintainer's decision of 2026-12-23, on condition that
    `testFormatSheetTextsGrowAtEveryTextSize` passes; it is withdrawn if that test fails.
    `testFormatSheetTextsGrowAtEveryTextSize` (iPhone) measures the sheet's eleven texts
    on a lens without RAW at all nine text sizes: each can be scrolled into view, is larger than
    at the size before, stays inside the window's sides, and leaves the room around its lines
    that a one-line row or header has. On that Simulator all 99 measurements passed (2026-12-23):
    from the default size to the largest, the first text's row grew from 94.5 to 775.5 points,
    the row "HEIF" from 52 to 93.5, and the switch with its explanation from 88.5 to 548.5. The
    check can't see one lost line where the app wraps a text onto more lines than the test's
    estimate (16 of the other 90 measurements there);
  - on iPad, the Dynamic Type check of the Photo Format popover after it was scrolled, an open
    finding: at the largest text size the audit reported the Show Processed Marker switch's
    title, scrolled to the popover's top edge, as "Dynamic Type font sizes are unsupported",
    while the failing run's screenshot shows the title at the largest size. The same rows pass
    the check on iPhone (`testProcessedMarkerOnALensWithoutRAW`). At that size the popover (420
    points wide) shows about three words a line; whether the sheet should replace it at
    accessibility text sizes on iPad, as it does in night mode, is an open design question.
  Two rules of the integration were removed: clipped text of any element in the iPad popover
  after a scroll, and HEIF and JPEG Copies audited at its top only. The Restore Defaults row
  they covered was reported while it was below the fold: a row of a lazy list that isn't laid
  out yet reports a placeholder frame inside the list and reads as hittable, so the tests now
  scroll a Settings page to its end by what the screen shows
  (`scrollToTheEndOfTheSettingsPage`), and `auditSettingsScreens` audits the Copies page at its
  end too;
- the Settings screens at the default text size and right-to-left skip the Dynamic Type check:
  the iOS 27.2 Simulator reported system form section headers and footers as "partially
  unsupported" there, cause unknown; every Settings screen passes the full audit, Dynamic Type
  included, at the largest accessibility text size;
- a Dynamic Type finding on the Details in Each File footer "On: each photo keeps only what it
  needs to open. Off: choose each item below." and the header after it, "Location" (in 0.3.0,
  Choose Details and "In Each Photo"): the iPad runner's
  audit reports them although they grow at every text size, which
  `testChooseDetailsTextGrowsAtEveryTextSize` measures (see "Dynamic Type findings on the iPad
  runner");
- open iPad findings, on the manual accessibility pass: the Settings and
  format popovers' section headers are reported as low contrast against the popover's material,
  and some of their rows as clipped text with no element, so those audits skip the contrast check
  and element-less clipped-text findings on iPad (they run both on iPhone), the Viewfinder
  Overlays screen in Settings included. The popover is translucent glass whatever its
  presentation background, so in night mode Settings and the format sheet open as sheets on
  iPad too (red on black needs an opaque background), and the last photo's details and the astro
  settings are sheets on iPad always (their audits run every check on iPad). The audits that
  skip contrast on iPad also skip Dynamic Type findings with no element: in the night-mode
  Settings sheet at the largest text size the audit reported one on the long Choose Details list
  (findings tied to a row still fail);
  three more iPad contrast findings with no visible cause (white text on near-black: the manual
  dial over a white or yellow picture, and the format chip and the failure banner in the scrolling
  layout at the largest text size) are skipped on iPad in `testControlsOverWhiteAndYellowFrames`,
  `testLargestTextSize` and `testBlankPictureAtTheLargestTextSize`, which run every check on
  iPhone;
- a Help topic on iPad (`LearnMoreUITests.auditHelpTopic`): in some runs the contrast check
  reports every text of the topic, its black title on the light Settings popover's #F0F0F0
  included (measured 18.43:1 and set aside); the cause is not known. The topic's summary, the
  one text in the secondary color, measured 4.52:1 in #6D6D72, under the 7:1 that sets a finding
  aside, so `testLockScreenNoticeLearnMore` failed once in a run of the Lock Screen copy tests
  before it (iPad Air 11-inch (M4), iOS 27.2, 2026-12-09). The light secondary gray is now
  #66666B, measured 5.01:1 on #F0F0F0 from the screenshot in each of 17 iPad runs
  (2026-12-09). The audit reported the summary in 11 of them, each time together with the
  topic's other texts; in the other 6 (one single run and one batch of 5) it reported no
  contrast finding. Its message is 'Contrast failed' for the summary and for the black texts
  at 18.43:1 alike, while the screenshot taken in that pass shows the screen drawn normally,
  so the finding is judged a false positive of the audit; which picture the audit judged is
  still not known. A contrast finding on the summary is measured from the screenshot against
  4.5:1 instead, WCAG's minimum for its size, and on iPad the summary is also measured against
  4.9:1 in every run, so a lighter gray fails before it reaches the floor. A pass with contrast
  findings on 3 or more elements, counted before measurement sets any aside, logs the audit's
  message and each element's identifier and frame and attaches a screenshot. Every other
  finding still fails, and the iPhone audit checks the summary;
- the burst speeds were chosen from a menu until 1.1.0 (`testBurstSpeedMenu`, issue #151: on
  the iOS 26.5 Simulator the menu's choices held no explanation in the accessibility tree). The
  menu is gone (issue #225): the speeds are rows of the Burst sheet's list, each with its
  explanation as text, and `testBurstSpeedSheetFromTheSelectedWord` and
  `testBurstSpeedsAreChosenThroughTheCard` assert the explanations. Not yet run on iOS 26;
- two findings from the 1.0.0 integration, each set aside on one text in one test (an owner
  decision; 2026-11-18, iOS 27.2 Simulator; `isApprovedAuditException` in
  `NopeAppUITests.swift`). The recordings show both texts whole, so both are taken to be false
  findings of the audit; before each release they are checked by hand on an iPad at the
  largest text size (see "On-device checks"). Every other finding on these screens, and every
  finding on these texts in other tests, still fails:
  - `testAssistantAccessPageAtTheLargestTextSize`, on the iPad Air 11-inch (M4) only: "Dynamic
    Type font sizes are partially unsupported" and "Text clipped" on the Assistant Access
    switch's explanation ("Lets Siri, Shortcuts…", in the row `settings.assistantAccess.switch`). In the 720-point popover the
    explanation runs past the list's lower edge and is reached by scrolling. Scrolled fully into
    view, shown whole in the recording, a taller popover (1000 points) and Settings as a sheet
    were each tried: the audit reported the same two findings every time, as it does for the
    switch's title on the iPhone and the iPad Pro, which the test already sets aside. No layout
    change was kept.
    The maintainer approved a third text in this test on 2026-12-22, for the Dynamic Type check
    only: the page's first line, "Assistant Access is off, so Ask First is not used now."
    (`settings.assistantAccess.notUsedNow`). One of six iPad results on GitHub's runners reported
    it (build 51140403445), and none of 24 audits on a Mac did; what triggers it is not known.
    `testAssistantAccessTitleGrowsAtEveryTextSize` measures the line at all nine text sizes, and
    it is shown whole at the largest. Since 2026-12-25 this one check on this line is set aside on
    iPhone too, by the maintainer's decision: build run 51694004806 reported it on the iPhone 18
    Pro, and the measuring test passed on iPhone and iPad in the same run;
  - the Settings audits that walk every page, in night mode
    (`testNightModeSettingsScreensPassAccessibilityAudits`, and the same audit at the largest
    text size and right to left) and outside it
    (`testSettingsScreensPassAccessibilityAudits`): "Text clipped" on
    the Accessibility page's "Pinching to switch lenses is optional. The lens buttons do the
    same.", matched by its text. Reported on the iPad Air 11-inch (M4) in the night mode audit,
    and on the iPhone 18 Pro in all four but the largest text size; the iPhone recording shows
    it whole on two lines too.
    The recording shows the sentence whole on two lines, inside the frame the audit reports;
- a fourth finding from the 1.0.0 integration, set aside after it was measured (an owner
  decision on the third code review, 2026-11-19; `isMeasuredGridStyleFinding` in
  `OverlayUITests.swift`): in `testOverlaySettingsAtTheLargestTextSize`, on the iPhone 18 Pro
  Simulator with iOS 27.2, "Dynamic Type font sizes are partially unsupported" on the "Grid
  Style" text (`settings.overlays.gridStyle`, the inline picker's label, drawn as its section's
  title). `testGridStyleTextGrowsAtEveryTextSize` measures it at each size from Large to the
  largest: 52, 54, 56, 59, 63.7, 69.7, 78, 86.3 and 93.3 points high, 370 wide, taller at every
  step (on the iPad Air 11-inch (M4) Simulator, in the popover: 52 to 93.5 points, 440 wide),
  so the finding is taken to be a false one. Only that finding, on that text, in that test
  is skipped; the measuring test keeps checking that it grows, and a screenshot at the largest
  size is attached to its result;
- a finding from the 1.1.0 final build, set aside after it was measured
  (`isMeasuredShutterSoundRowFinding` in `NopeAppUITests.swift`; the owner accepted this
  exception on 2026-12-13): in `testTheAccessibilityPageExplainsTheFade`, on the iPad Air 11-inch
  (M4) Simulator with iOS 27.2, "Dynamic Type font sizes are partially unsupported" on the
  Accessibility page's Shutter Sound row, on its title "Shutter Sound" and its value "On", in each
  of the audit's three rounds, so the test failed every time on that Simulator; it passed on the
  iPhone 18 Pro Simulator, and on a real iPad the audit reported "On" in the first round only. The
  finding came back with the row scrolled to the middle of the popover, and the audit's frames
  for the two texts were up to 355 points from the row's. Launched at each size from Extra Small
  to the largest, the audit also reported the two texts as "unsupported" at most of the standard
  sizes. Measured in the UI tests at each size from Large to the largest (1.1.0): the title 109.5 × 20.5, 122 × 23, 131.5 × 25.5, 143 × 27.5,
  173.5 × 33.5, 203.5 × 39.5, 245 × 48, 287 × 56.5 and 322.5 × 63.5 points, the value 22.5 × 20.5,
  25 × 23, 27 × 25.5, 29.5 × 27.5, 36 × 33.5, 42.5 × 39.5, 51.5 × 48, 60 × 56.5 and 67.5 × 63.5
  (iPad popover), larger at every step. Since issue #331 the unit test
  `ShutterSoundTests.theAccessibilityRowsTitleAndValueGrowAtEveryTextSize` lays the row's title,
  value and whole row out at those nine sizes and checks that each grows, and
  `testShutterSoundAccessibilityRowAtTheLargestTextSizeOnIPad` checks both texts in the row on
  iPad at the largest size, with the screenshot. Only the Dynamic Type check, on those two texts, while the
  Accessibility page shows the row, is skipped; every other finding still fails;
- a finding from the 1.1.0 final build, set aside after it was measured
  (`isCompareBarTextFinding` in `NopeAppUITests.swift`): "Dynamic Type font sizes are partially
  unsupported" on Details in the Compare bar, the word that replaced a dim icon (issue #242). A
  navigation bar's text grows only within the bar's limit, and the button shows its name in the
  Large Content Viewer, as AGENTS.md asks of controls that can't grow. The audit reported it with
  the plain button style at the default and the largest text size on the iPhone 18 Pro and iPad
  Air 11-inch (M4) Simulators, and with the default style at the default size on the iPhone
  (iOS 27.2). `testCompareViewAtTheLargestTextSizeAndRightToLeft` measures that it grows: 61.7
  points wide at the default size and 72.7 at the largest on the iPhone (62 and 73 on the iPad),
  44 high, the word with a 4-point inset a side inside its glass (none in Night Mode, where there
  is no glass: 53.7 and 54 at the default size). The glass around it measures 69.7 to 71 points
  wide, and `testCompareBarButtonsAreReadable` holds it at 64 or more. Only that finding, on
  that button in the Compare bar, is skipped; the word's contrast and target are measured in
  `testCompareBarButtonsAreReadable`;
- a third finding from the 1.0.0 integration is fixed, not set aside:
  `testFirstStartAtTheLargestTextSizeAndRightToLeft` reported a contrast finding on the
  "Ultra Wide" lens row, which the first start's plate covered at the largest text size on iPad.
  The scrolling layout now waits to draw everything that scrolls until the first start ends
  (docs/design/LAUNCH-SCREEN.md, 13), so nothing is under the plate and the test's audit runs
  with no finding set aside;
- on an iPhone held sideways, clipped-text and contrast findings on SwiftUI nodes the audit
  can't tie to an element: it measures turned text in its unturned frame. The same views pass
  every check in portrait; the turned layout is on the manual accessibility pass below;
- on an iPhone held sideways, a contrast finding on turned text itself (an element taller than
  it is wide). The format chip turned over the Simulator's dark gray picture failed the contrast
  check although its pixels are white text on a 20% gray capsule (12.6:1, measured in the
  failing screenshot); the same chip passed turned over a black and over a white picture, and
  unturned over the same gray on iPad. Every other finding on a turned element still fails.

On a real iPhone the phone may be turned by hand while a portrait test runs (picked up to unlock
it, put down on its side). The camera follows the device's own orientation and turns its overlay,
so the audit then measured the sideways layout: on an iPhone 16 Pro Max, iOS 27.2.1, the false
color legend's "Highlights clipped", red on black at 5.25:1, turned to a 13 by 95 point strip and
failed `testFalseColorAndZebrasInNightMode` (item 52 of the 1.1 bug list). `ExposureAidsUITests`'s
audit now sets portrait again before it audits (`XCUIDevice.restore(_:)`), and audits again when
the device turned to another side during the audit; a device lying face up or face down is left
alone, and one turned during three audits fails the test. Checked on the iPhone 18 Pro Simulator
with the device set to landscape before the test; not yet on a real iPhone turned by hand.

On an iPad held sideways the format status sits on the picture (held upright it lies above the picture
since 1.3.0), and the audit measures its 44-point frame, which
takes in strips of the picture above and below the 28-point capsule. Over false color the audit
reported a contrast finding on its "RAW" (iPad Air 11-inch (M4) Simulator, iOS 27.2), and the frame measured 5.20:1 in
Night Mode (red on black reaches about 5.25:1) and 5.63:1 right to left, over the red of
Highlights clipped: neither reaches the 7:1 at which a finding is set aside. In
`ExposureAidsUITests` and `MoveOverlaysUITests` (5.35:1 on the whole frame, with false color on)
such a finding on iPad is measured on the capsule alone instead, cut from a screenshot: at least
7:1, or 4.5:1 in Night Mode (measured 19.95:1 right to left and 5.20:1 in Night Mode).

The Simulator has no camera, so `NopeAppUITests` launches Debug builds with
`-NopeSimulatedCamera <scenario>` (`App/NopeApp/DebugTools/SimulatedCameraLaunch.swift`), which
swaps in `SimulatedCaptureBackend` and simulated save steps (`SimulatedSaving.swift`; nothing
touches the Simulator's photo library). Release builds ignore the argument. The scenarios and what
each test checks, with `performAccessibilityAudit()` in every state:

| Scenario | Test |
|---|---|
| `manual` with `-NopeSimulatedVideo` | Video (issue #22, `VideoUITests.swift`): the Photo and Video button, the format line in the drive strip's place, the record button, the clock and the disabled lenses while recording, and the way back to Photo. The argument gives the simulated lenses something to record (`SimulatedVideo.swift`); without it the camera has no Video |
| `manual` with `-NopeSimulatedVideo` and `-NopeSimulatedProRes422` | The rear lenses record Apple Log in ProRes 422 alone (`VideoUITests.swift`, `testVideoDetailsAtTheLargestTextSize`) |
| `manual` with `-NopeSimulatedVideo` and `-NopeSimulatedHeldVideo` | "Keep This Video?" (`VideoUITests.swift`, `testAVideoThatHoldsADetailIsKeptOrDeleted`): every recording still holds Location, so the camera asks; the question stays through the background, Delete Video leaves no file, Keep Video saves |
| `manual` with `-NopeSimulatedVideo` and `-NopeSimulatedOpenGate` | Every lens records open gate, 4224 × 3024, instead of 4K (`VideoUITests.swift`, `testTheStatusIsShownOnceAfterATurnDuringARecording`) |
| `manual` with `-NopeSimulatedVideo` and `-NopeSimulatedDrive` | Recording to an external drive (issue #251, `VideoUITests.swift`): Save To in Settings, access allowed without a prompt, one drive, and the drive on the format line. The drive is a folder in the app's temporary directory |
| `manual` with `-NopeSimulatedVideo` and `-NopeSimulatedShortcut mode-video,record` | Set Camera Mode and Start Recording from Siri (issue #22, `VideoShortcutUITests.swift`): the camera changes to Video and records, and Siri says so |
| `allow` | First-run screen (three statements, Continue); camera ready with the format chip ("single-frame RAW, RAW") and the wide lens selected; no thumbnail before the first photo; the shutter gives the last-photo slot "Saved and signed." (a simulated signer stands in for the real one, which `NopeSigningTests` cover); the telephoto (no RAW) turns the format status into the "Processed" marker; full auto shows only the default controls (no Settings button on the stacked camera); the camera flip; the format status's sheet, read-only on a lens without RAW; Q, the quick menu (closes on the shutter and on Q; Settings opens from its foot); signing off is stated after each photo without a warning chip; landscape on iPhone (layout fixed, Settings rotates) and iPad (column); the first run at the largest text size and right-to-left |
| `allow`, `signingFails`, `noRAW` | The last photo (issues #36, #53): after a save the thumbnail is a button named "Last Photo" with a simulated picture; a tap opens the Last Photo viewer (the UI test store holds Last Photo Opens: Viewer unless `-NopeSimulatedLastPhotoInstall` is given; `LastPhotoOpensUITests.swift` covers Photos), whose Photo Details opens "What's in This Photo", which lists the files, signature (signed, or "Not signed" with the reason), processing (the fallback's "processed by the phone's camera"), the details left out with "Off in Settings", and the timings, at the default and largest text sizes and right-to-left; tapping the thumbnail opens the viewer and not another app, and its Open in Photos brings the Photos app to the front; with `manual` and a bracket, each frame is its own page of the viewer |
| `manual`, `noRAW`, `signingFails` with `-NopeSimulatedSaveSettings` and `-NopeSimulatedFileTags` | What's in This Photo in the 1.0.0 design (`PhotoDetailsUITests.swift`, `docs/design/BUILD-SPEC.md` 3.15; the summary card of issue #118): the summary's head and its four rows, each one element with exact words, in order, a warning row beginning with "Warning"; with the default settings the simulated camera's 1/60 s and ISO 100 and the lens marked "Not in the files"; the group headings in order; Files with "lossless", Display P3 and "One photo: the RAW with its HEIF"; each disclosure row opens and closes (In the Files open at first); the processed fallback's warning, distortion and "didn't change this file's picture" lines and no RAW Sensor Data; the three signature states; the location "Hidden" until Show Value, hidden again after reopening, "nothing to write" and "Off in Settings"; the Every Tag page (groups, a tag's value and setting, search, Show Hidden Values); the value hidden again after the app leaves the screen and returns; audits at the default and largest text sizes, right to left, in night mode (no non-red pixel), sideways and on iPad. `-NopeSimulatedSaveSettings <base64>` (debug builds) writes the save settings JSON, Base64-encoded so the arguments domain still reads the launch's other arguments, into the emptied UI test settings store; `-NopeSimulatedFileTags full` (or `fullNoLocation`) makes the simulated read-back return realistic tags, each only where the current settings' allowlist allows it |
| `noRAW` | A device without RAW (wide and front, no Bayer RAW): the "Processed" marker ("Processed: no RAW on this lens, HEIF" for VoiceOver) and the HEIF fallback in the viewfinder description, portrait and landscape, default and largest text sizes; Space takes a photo |
| `multitasking` | iPad Split View, Slide Over or Stage Manager: "The camera works only when Photivra Nope Camera fills the screen.", shutter disabled |
| `-NopeSimulatedViewfinder white`, `yellow` or `black` | The camera with a photo, the manual readout and an open dial over a pure white, a pure yellow and a pure black picture; white and black are the two scenes the backgrounds over the picture are measured over (`OverlayContrastUITests.swift`, issue #250) |
| `-NopeSimulatedViewfinderImage <path>` | The simulated picture is the still at that path on the Mac (HEIF, JPEG or PNG), shown whole on black, for store screenshots taken on the Simulator (`SimulatedViewfinderImage.swift`; `ViewfinderStillUITests.swift` checks a white still replaces the gray). Only the picture changes: the histogram, focus peaking and zebras still measure the simulated frame, so screenshots with those overlays on don't describe the still. Use only a photo taken with the app and saved unedited |
| `-NopeSimulatedAppStoreID <digits>` or `none` | `none` simulates an app with no App Store ID (the row and its search entry are absent; the real id is set from 1.0.0). Otherwise an App Store ID, so About shows its Rate or Review row (`RateOrReviewUITests.swift`): a link with its App Store header and footer, last on the page; found by search ("rating", "feedback"); audited at the default and largest text sizes, right to left and in night mode (no non-red pixel). Without the argument the app uses its own id (`AboutScreen.appStoreID`), so the row shows. The link is never tapped: the Simulator has no App Store |
| `-NopeSimulatedSourceCommit <hash>`, `modified` or `none` | About's first section (issue #203, `AboutBuildUITests.swift`): the Version row reads "<version> (build <number>)". A hash simulates a build from a clean tree: Built from Commit is a link (not a button) labeled "Built from Commit" with the short hash as its value, the full hash under it is one selectable text element (touch and hold offers the system's Copy), and the footer says the commit is not proof of what is installed. `modified` simulates `0123456789abcdef0123456789abcdef01234567` from a tree with uncommitted changes ("0123456, with uncommitted changes", still a link). `none` simulates a build that recorded no commit, as one started from Xcode: plain text, "Not recorded", no hash, the other footer (that an upper-case hash is not recorded either is unit-tested, `BuildInfoTests`). Audited at the default and largest text sizes, right to left and in night mode (no non-red pixel). It simulates a build and turns nothing on or off. The link is never tapped; opening the commit, VoiceOver's spelled-out hash and the hint "Opens in your browser." are device check 42 |
| `metadataRejected` | Every file carries a simulated future system tag: "Not saved: Photivra Nope Camera couldn't confirm that the photo holds only the details you chose."; also at the largest accessibility text size |
| `photosDenied` | Adding to Photos isn't allowed: the "isn't allowed to add photos" banner with Open Settings |
| `signingFails` | The signer fails: the photo is saved unsigned, the last-photo slot and the "Not Signed" chip say "Saved. Not signed: the signature couldn't be created.", shutter still enabled; also right-to-left, with the bottom row mirrored |
| `signedFileRejected` | Every signed file fails the read-back: the unsigned files are saved, the last-photo slot and the "Not Signed" chip say "Saved. Not signed: the signed file didn't pass the check.", shutter still enabled |
| `interrupted` | The "in use by another app or a call" message, shutter disabled; also at the largest accessibility text size |
| `hot` | The "cool down" message, shutter disabled |
| `captureFails` | The capture failure banner: Try Again, Dismiss |
| `slowCapture` | Each photo takes 25 seconds to take, longer than a Siri or Shortcuts request waits for it (issue #149: 15 seconds for one photo on these lenses, which report no exposure range): `ShortcutUITests.testAPhotoNotConfirmedInTimeClaimsNothing` and `testAPhotoNotConfirmedInTimeSaysSoAndFreesTheNextRequest` check that the request says it couldn't confirm the photo, claims no photo saved and frees the next request, while the camera goes on taking and saving the photo |
| `-NopeSimulatedShutterSoundRequired` | A device where iOS always plays the shutter sound (`DeviceCapabilities.allowsSilentCapture` is `false` for the scenarios' shared lenses; `SimulatedShutterSound.swift`): `testShutterSoundHasNoRowWhereTheSystemRequiresIt` checks that Settings and the Accessibility page have no Shutter Sound row, that search lists only the Honesty entry, and that the entry says iOS always plays the sound on this device. It simulates hardware and turns nothing on or off |
| `-NopeSimulatedSilenceLog` | With `allow`, the top of the camera screen shows each simulated photo request's `CaptureRequest.silent` in order ("silent: yes, no"): `testTheShutterSoundSwitchChangesTheCapture` checks that a photo taken with Shutter Sound off asks for silence and one taken with it on does not |
| `-NopeSimulatedNoPreview` | `slowSaving` and the save-failure scenarios return their photos without a preview (`SimulatedCameraPreview.swift`), as a camera does when the app asks for none: `testASinglePhotoWithoutAPreviewShowsTheNeutralTile` checks the neutral Saving tile for a single photo |
| `-NopeSimulatedSigning` | Turns signing on in the emptied settings store (signing is off by default, issue #80; `SimulatedCameraLaunch.swift`). The UI tests of the signing messages and the Siri and Shortcuts tests that expect a signed photo pass it |
| `-NopeSimulatedLocation denied` | With a camera scenario, location access starts "not asked" and is allowed when asked, with one fixed place at sea; `denied` declines it, for the Location switch's declined message (`SimulatedLocation.swift`) |
| `-NopeSimulatedPinchLabelSeconds <seconds>` | How long the lens label stays after a pinch, so `LensPinchUITests` can read and audit it (`SimulatedPinch.swift`) |
| `-NopeSimulatedSaveSeconds <seconds>` | Holds each simulated save open that long, so a photo that is still saving can be seen and audited (issue #129; `CaptureStatusUITests.swift`, `SaveQueueUITests.swift`) |
| `-NopeSimulatedShare slow`, `fails` or `readBackFails` | The share copy (issue #132; `ShareCopyUITests.swift`): `slow` keeps "Making the copy…" on screen for 6 seconds, `fails` makes the copy fail, `readBackFails` makes it fail the read-back |
| `-NopeSimulatedRAWMegapixels <n>` | Pads each simulated DNG with zero bytes to two bytes per photosite of an n-megapixel sensor (1 to 100), the size of an uncompressed DNG with 16-bit samples, an approximation (issue #284; `SimulatedRAWSize` in `SimulatedSaving.swift`). Off by default, so the other UI tests keep small files; for store pictures of What's in This Photo. `testARealisticSimulatedRAWSize` checks that 12 reads "24.2 MB" |
| `-NopeSimulatedShareName <name>` | Every share's random name is `<name>` (`SimulatedSaving.swift`, `CameraModel.makesShareName`): `testAskEachTimeOffersBothWithNeitherChosen` uses "KHDSGXUT", and `testShareFileNameIsNotHyphenatedAtTheLargestTextSize` "KHDSGXUT" and "4MBJHXCS". Until this fix the system hyphenated file names at the two largest text sizes ("KHDSGX-" / "UT.dng,"), with hyphens that are not in the name. The audit's "Text clipped" check lays the app out at every text size and reported some of those names ("KHDSGXUT", "GAMN72CA") at Accessibility XXXL only, in every audit; with random names the test failed in about one run in seven. `ShareFileNameRow` now marks the names as no language (`typesettingLanguage`, `zxx`), so they break between characters, never with a hyphen; the audit no longer reports them, and the new test checks that the names take at least 300 points at the largest size (230 points hyphenated before) |
| `-NopeSimulatedSceneInactive` | Draws the privacy cover as if the scene were not active between the test's two `notify_post` names (issue #136; `SimulatedSceneInactive.swift`; `PrivacyCoverUITests.swift`, `LightMeterUITests.swift`). The cover is the same view drawn by the same rule; the camera and the scene phase the rest of the app reads don't change |
| `-NopeSimulatedHandOff <behavior>` | Runs the Lock Screen camera's settings hand-off in a UI test, with a simulated result: `succeeds`, `fails`, `failsOnce`, `tooLarge`, `differs`, `empty`, `damaged`, `noCopy`, `tooLargeNoCopy` or `slow` (issue #134; `SimulatedHandOff.swift`; `LockScreenCopyUITests.swift`). Nothing reaches the real Lock Screen camera. The card is the first group of the Settings list and scrolls with it (issue #221); `testLockScreenCopyNoticeAtTheLargestTextSize` allows the card up to the whole window's height in landscape, not half: its stacked actions and one touch target of words are taller than half the page, and the card scrolls with the list, which is weaker than design 3.5's rule of half the page |
| `-NopeSimulatedTextSizes` | Changes the text size while the app runs, each time the UI test posts `com.photivra.nope.debug.simulatedTextSize.<size>` (`L` to `AccessibilityXXXL`) with `notify_post`, scrolls every list to its top and posts `com.photivra.nope.debug.simulatedTextSizeApplied` (`SimulatedTextSize.swift`; `TextSizeInOneLaunchUITests.swift`; "Every text size in one launch") |
| `-NopeSimulatedDriveChange` | Sets the camera's drive mode to Single each time the UI test posts `com.photivra.nope.debug.simulatedDriveChange` with `notify_post`, as Siri, Shortcuts or a preset would, while a sheet covers the camera (issue #225; `SimulatedDriveChange.swift`; `ModeOptionsUITests.swift`, `testOptionsSheetsCloseWhenTheModeChangesElsewhere`) |
| `-NopeSimulatedMailOpen <answers>` | Send Feedback's link (issue #144; `SimulatedMailOpen.swift`; `FeedbackUITests.swift`): a comma-separated list of `fail` and `open`, one per tap, the last repeated. `fail` reports that the link didn't open; `open` reports that it opened and opens nothing |
| `-NopeSimulatedPictureStyles <names>` | Starts with a picture style for each name in a comma-separated list, each with a table that changes no color (issue #362; `SimulatedPictureStyles.swift`; `testRenamingAndDeletingASwipedStyle`, `testWithOnlyRAWTheCameraHasNoStyles`, `testWithOnlyRAWASwipeChangesTheStyle`). Without it the library is empty |
| `-NopeSimulatedPhotosOpen <answers>` | The same for opening Photos (`SimulatedPhotosOpen.swift`; `PhotoDetailsPhotosNotOpenedUITests.swift`): `fail` reports that Photos didn't open |
| `-NopeSimulatedKeepSettings` | Keeps the UI test settings store as the previous launch left it instead of emptying it (`SimulatedCameraLaunch.swift`), so a test can relaunch and check what the app remembered: `testTimerAndBurstAreRememberedAfterARelaunch` (issue #265) |
| `-NopeSimulatedLastPhotoInstall new\|update` | Runs the first-launch choice of Last Photo Opens on the emptied UI test store (`SimulatedCameraLaunch.swift`; `LastPhotoOpensUITests.swift`): `new` gives Photos, `update` puts 1.0.0's marker in first and gives Viewer. Without it the store holds Viewer, so the tests that open the viewer from Last Photo keep doing so (issue #263) |
| `-NopeSimulatedZoomDuringDrag <points>`, `-NopeSimulatedDragCancel <points>` | The Last Photo viewer's swipe down (`SimulatedViewerDrag.swift`; `PhotoViewerUITests.swift`): the photo zooms to its limit once the swipe has traveled that far, as a second finger's pinch does, or the swipe is turned off at that travel until the finger lifts, as when the system takes the touch |
| `-NopeSimulatedIdlePauseSeconds <seconds>` | Changes the 3 minutes before the camera pauses for being idle: shorter, so the UI tests can reach the pause (issue #179; `CameraPausedView.swift`; `CameraPausedUITests.swift`), or longer, where a test's audits outlast 3 minutes on the CI iPad (`testMeterScaleIsNotMirroredAndNightMode`). Only the wait changes |
| `-NopeSimulatedShortcutAfter <seconds>` | With `-NopeSimulatedShortcut`, sends the simulated requests that long after launch, so one can reach a camera paused for being idle (`SimulatedShortcut.swift`; `CameraPausedUITests.swift`) |
| `-NopeSimulatedWatchBurst <seconds>` | Sends the watch's Start Burst with that delay (0, 3 or 10) each time the test posts its `notify_post` name, through a `WatchCommandServer` as the watch's message does (issue #181; `SimulatedWatchBurst.swift`; `WatchBurstCountdownUITests.swift`) |
| `-NopeSimulatedColorPick <role>:<#RRGGBB>` | Adds a row to the Appearance sheet that stores that color for `background` or `foreground` as the color picker would, which a UI test can't drive (issue #138; `AppearanceSheet.swift`; `AppearanceSheetUITests.swift`) |
| `-NopeSimulatedReduceTransparency YES` | Draws every edge fade and every material as with Reduce Transparency, which has no launch argument (`NopeMaterial.simulatesReduceTransparency` in `DesignTokens.swift`; `CameraSpacingUITests.swift`, `OverlayContrastUITests.swift`). It simulates the setting and turns nothing on or off |
| `-NopeSimulatedLuminanceReduced` | The watch app only: draws the screen as with the wrist down in Always On (`isLuminanceReduced`), which a UI test can't cause (issue #171; `NopeWatchApp.swift`; `WatchStatusUITests.swift`) |
| `-NopeButtonGallery` | Debug builds only: shows every custom button type in each of its states on the camera's black, in place of the camera, for review and the accessibility audits; `-NopeButtonGallery.night YES` draws it in Night Mode. Its words are fixed English samples (`NopeButtonGallery` in `NopeButtonStyles.swift`; `DisabledContrastUITests.swift`, `CleanViewContrastUITests.swift`) |
| `-NopeLiveActivityGallery` | Debug builds only: shows each Live Activity state in its Lock Screen layout and its compact Dynamic Island parts, then each state that can go out of date again as the system draws it once stale, in the app's own window, since XCTest can't reach the Lock Screen or the Dynamic Island (issues #64 and #150); `-NopeLiveActivityGallery.night YES` draws it in Night Mode (`LiveActivityGallery.swift`; `SystemSurfacesUITests.swift`) |
| `noRAW`, `signingFails`, `allow`, `firstSaveOnly` | The Last Photo viewer (`PhotoViewerUITests.swift`; docs/design/BUILD-SPEC.md, 3.14): a tap on Last Photo with Last Photo Opens set to Viewer opens it on the newest photo with the status and caption facts in the photo's VoiceOver value; Close, Escape and a swipe down close it; swipes and the arrow keys page, oldest first; the three status variants; double tap and pinch zoom with the preview hint (the simulated read-back reports HEIF and JPEG at 4032 × 3024, larger than the 30 × 40 simulated preview); tap hides and shows the controls; Photo Details and Open in Photos; a photo from a running interval series gives New Photo; with `firstSaveOnly` (the first photo is saved, every later save fails) the Photo Not Saved chip, which closes the viewer to the banner; after a memory warning (`simulateMemoryWarning()`, Debug builds only) it shows "Saved in Photos" with Clear, which empties Last Photo; after the background the viewer is closed and Last Photo is empty (issue #327); Space closes it and takes no photo; the largest text size, right to left, night mode (no pixel other than red or black), iPhone sideways, iPad in both orientations, and `-NopeSimulatedLockScreenCamera` (no Open in Photos and no previews, as in the Lock Screen camera, so each photo shows "No Preview" and never "has released this one"). `ViewerLayoutUITests.swift` (issues #222, #217) checks the arrangements: `testViewerColumnLayout` runs on iPhone sideways in English at the default size, XL and XXXL and in the double-length pseudo-language. Where even the compact group doesn't fit (from XL in English), the facts, Share… and Open in Photos scroll in the space above Close, which stays at Last Photo's frame. The test checks that the facts' top is in view on opening, that Close is 12 points below the scroll view, hittable and unmoved after drags up and down, that each part can be scrolled fully into view, and the reading order and the audit |
| `keepsStopping` | The camera stops with a runtime error after its first start and after each of the 3 restarts the app makes, then stays stopped: "The camera couldn't start. Tap to try again, or choose another lens."; a tap starts it and it runs (issue #402; `CameraPausedUITests.swift`) |
| `blankPicture` | Every photo is blank: after the shutter, one automatic restart and retry, then "The camera isn't sending a picture.", the blank-picture capture message, shutter disabled |
| `denied`, `noCamera` | The access-off screen with Open Settings, and the no-camera screen |
| `allow`, `denied` | Settings, opened from Q on the stacked camera and from the Settings button elsewhere: Settings, Format, HEIF and JPEG Copies (top and bottom), Details in Each File (top and bottom), Accessibility, Honesty (top and bottom), About and the license text, each audited at the default size, at the largest accessibility text size and in right-to-left layout; the format rule (the last format can't be turned off), the HEIF and JPEG Copies row ("Not Saved" with RAW only, otherwise the look) and the privacy rules (the master switch on and signing off by default, one item on makes it "Custom", locked items read "Locked"); `SettingsUITests.swift` covers the root rows, search, Show Processed Marker and the presets' More menu |

UI test launches store settings in their own `UserDefaults` suite, emptied at each launch
(`SimulatedCameraLaunch.settingsStore()`), so every test starts from the defaults and the real
settings are never touched.
| `manual` (with `-NopeSettings.showsManualControls YES`) | Manual controls: hidden without the option; the Manual Controls button ("On" or "Off"); the readout row; a dial with the lens's range, Auto, − and +; Set All Controls to Auto in Manual Tools, which the row's last button opens in one tap; exposure compensation blocked in M; the ultra wide's fixed aperture; Manual Tools (no Interval or Bracketing section) and a 3-frame bracket from the drive strip; the lock pill after AE-L, which unlocks; the Manual Controls button turns manual controls off; interval progress and Stop from the drive strip; clean view from Q; the list at the largest text size; right-to-left |
| `manual` with `-NopeSimulatedLightSteps` | Changing light: every half second the camera's automatic ISO, shutter speed, white balance and focus step between the wide lens's shortest and longest values (`SimulatedCameraLaunch.lightStepReadings`), for a minute. It simulates a condition, not a feature. `ReadoutWidthUITests` checks that no readout's frame changes (docs/design/release-1.1-final.md, section 2A) |
| `manual`, `dimManual`, `astro`, `manualFirstSaveOnly` | Bracket on the drive strip (`BracketUITests.swift`): the word in full auto and its card (no more than 0.16 of the picture), Bracket Settings (Frames, Step, Order, Start Delay, The Frames, the Honesty sentence), the order and frame count on the card and in The Frames, the limited frames in dim light (`dimManual`: ISO 3200 at 1/4 s), the start delay counting down and cancelled by Cancel and the shutter, the saving and saved cards (`astro`: half a second per save), the Bracket group of What's in This Photo, no Bracket on the front camera, a bracket that stops part-way as the first capture (`manualFirstSaveOnly`: the first save works, later ones fail) shows the frame saved on Last Photo and opens the viewer on it; audited at the default and largest text sizes, right to left, in night mode (all red; on iPad the window corner control the system draws is skipped, and Bracket Settings' audit skips the element-less "Potentially inaccessible text" finding for camera text cut by the page sheet's edge, as beside a popover), sideways and on iPad |
| `allow` (clean view) | The no-RAW chip stays visible in clean view |
| `allow` (light and flash) | The Light switch turns the light on with its pill ("25%"), which stays through a photo and in clean view, changes the brightness and turns the light off; the Flash menu and its pill; the light hides the flash pill; no Light or Flash on the ultra wide |
| `lightUnavailable` | The system refuses the light: the "Light Unavailable" warning, cleared by turning Light off |
| `manual` (Astro and night mode, `AstroNightModeUITests`) | Astro turns night mode on; leaving it for Single turns night mode off again; night mode the person turned off and on again in Q while Astro was on, night mode on before Astro (`-NopeSettings.isNightModeOn YES`), and Keep Night Mode After Astro (`-NopeSettings.keepsNightModeAfterAstro YES`) each stay on; the Keep Night Mode After Astro row right after Night Mode, off by default, found by a keyword; audited at the default and largest text sizes, right to left and in night mode. A relaunch, which keeps night mode as it was, can't be tested here (each launch empties the settings): `AstroNightModeTests` covers it |
| `burst` | Burst (docs/design/BURST.md, `BurstUITests`): each photo takes 0.4 s and each save 0.5 s, so a tap ends before a second photo. The idle card ("Fast burst", Start Burst) covers no more than a quarter of the picture; a tap saves one photo and shows no summary; holding the shutter (`press(forDuration:)`) saves three or more and leaves the summary with the measured rate; sliding off the shutter stops the burst; Start Burst, Stop Burst and the shutter; the Burst sheet (Fast, Slow), from the selected word and the card, and the shutter's value "Burst, fast." or "Burst, slow."; the summary until a lens change; at the largest text size, right to left, in night mode (no pixel that isn't red), sideways and on iPad. XCUITest can't read the screen while a press lasts, so "Release to stop" is covered by the unit tests of the card |
| `allow`, `signingFails`, `photosDenied` with `-NopeSettings.isNightModeOn YES` | Night mode from Q and at launch: the camera with a photo, a warning and the light, at the largest text size, and every Settings screen (default, largest, right-to-left); a screenshot check finds no white, green or blue pixel outside the viewfinder and the status bar; the viewfinder stays white (natural) by default and turns red with Red Viewfinder |

In right-to-left layout the viewfinder, which `CameraScreen` draws behind the interface, was
placed from the wrong edge: beside the control column (iPad) it sat a column's width to the left
of the picture's frame, under the column, and left a black strip at the picture's right edge.
The warning chips ("Location On", "Not Signed") then crossed the picture's edge, and in build
44075379089 their contrast audit failed on iPad in `testLocationWarningInRightToLeftLayout` and
`testCameraRightToLeftWithAPhotoAndWarnings` (the failing run's screen recording shows the
strip). `testViewfinderFillsThePictureRightToLeft` checks, with a yellow viewfinder, that it
covers the picture's frame to both side edges and nothing outside it.

`testPhotosAccessDeniedIsExplained` failed once on the iPad runner (build 44075379089): the
shutter was pressed and no failure banner came. The app's output in the result bundle has, at
that moment, "onChange(of: CaptureStatus) action tried to update multiple times per frame": the
simulated save fails at once, so the capture status changed several times within one frame, and
SwiftUI ran the camera view's `onChange` action once and dropped the rest, the failure with
them. A small SwiftUI program that changes an observed value three times in one frame shows the
same message, and `onChange(of:)` and `task(id:)` both missed the last value in 12 of 180
rounds, while a loop that waits for the change with `withObservationTracking` and then reads
the value missed none. The camera view now records capture results with such a loop
(`recordCaptureResults()`), so a failure or a save is shown however fast it comes.

At the largest text sizes the screen scrolls, and the audit ignores a contrast issue only for an element that runs past the screen edge (it measures the clipped edge); every other issue still fails (`auditScrollingScreen`).

`testBlankPictureAtTheLargestTextSize` failed intermittently on CI with "Contrast failed" on
the status text (issue #59). The failing runs audited right after the status text appeared,
while the blank-picture retry could still change the screen, and before the screen had stopped
scrolling. The test now waits for the final state ("isn't sending a picture"), scrolls to the
top, and audits only once the layout has stopped moving: the shutter's frame must read the same
twice in a row, half a second apart (`waitUntilStill`), instead of a fixed pause. Issues are
judged after the audit rather than inside its handler (querying the app from the handler can
make the audit time out), and an issue fails the test when two more audits of the same screen
report it again (see "Dynamic Type findings on the iPad runner" below).
It could not be made to fail locally before or after the change (10 runs, 4 of them with every
CPU core busy); after it, it passed 3 times in a row with the whole UI suite.

`CaptureReadinessTests` use a 600-second timeout: the ready answer comes on a fixed read, so the
timeout only has to be longer than any CI runner can take (with 5 seconds, `waitsUntilReady`
failed intermittently while the other tests kept every thread busy).

Right-to-left layout is tested with `-AppleTextDirection YES -NSForceRightToLeftWritingDirection YES`
(Apple's right-to-left pseudo-language: English text in a mirrored layout). Long text is tested
with `-NSDoubleLocalizedStrings YES` (Apple's double-length pseudo-language: every string is
shown twice), in `testQuickMenuLongLanguage` on the phone and `testDoubleLengthText` on the
watch, each also right to left. These stand in for long and right-to-left languages while the
app ships in English only (issue #86).
In Night Mode, Settings and the Every Tag page show the app's own red search field instead of
the system's (issues #88 and #98): iOS draws the system field as gray glass outside the app's
views, where the red filter can't reach it, and `testNightModeSettingsScreensPassAccessibilityAudits`
found 879 sampled pixels that weren't red or black with it. `NightSearchUITests.swift` checks
that the red field has no non-red pixel at rest, with results and with no result (keyboard
closed), and outside the keyboard's frame while the keyboard is open; that it finds rows by name
and keyword, clears and cancels; that a search is kept when Night Mode changes from outside
Settings (`-NopeSimulatedNightModeSwitch <seconds>[,<seconds>…]`, debug builds, switches Night
Mode as Siri or Control Center do); and the audits at the largest text size and right to left.
`testSettingsRedesignInNightMode` checks that the system field returns, with the Night Mode row
still in view, when Night Mode is turned off. `NightModeLayoutUITests.swift` compares the frame of
every Settings row in view, the navigation bar, its buttons and the search field before and after
Night Mode is switched: from its own row in the middle of the list, at the standard and the largest
text size, and from outside Settings with the list at its top. Nothing may move by more than half
a point. They run on iPhone only: on iPad the switch moves Settings from a popover to a sheet.

Keep Screen On (issue #97) is tested with shorter times and a known brightness:
`-NopeKeepScreenOnSeconds <dim>,<lowPowerDim>,<limit>` and `-NopeSimulatedBrightness <0…1>`
(debug builds, `SimulatedScreen`). `KeepScreenOnUITests.swift` checks the row, the dimming and
the Brighten Screen cover, that nothing dims under a sheet or while Battery Low shows, search,
a preset round trip, and that a series doesn't dim a screen already at 10% or darker (issue
#99). XCTest can't read the idle timer; `KeepScreenOnTests` covers it with a fake screen and
clock.
Every new screen and state adds an audit.

### Space between the camera's rows (issue #116)

`CameraSpacingUITests.swift` measures the camera's layout from the frames the accessibility tree
reports (rounded to about half a point, so each check allows 1 point):

- `testCameraRowsShareTheSpareHeight` (iPhone): in full auto, with manual controls on, right to
  left and in night mode, the picture is the window's width and 4:3 and in its place; every target in the lens row, the drive strip and the shutter row is at least
  44 points and at least 8 points from the next row's targets; the space above the lens row and
  the gap between it and the drive strip are the ones the spare height gives
  (`CameraLayout.lensRowTopGap(spareHeight:)`, `rowGap(spareHeight:)`); and on the screen sizes in
  `docs/design/finish-1.0.md`, sections 1.3 and 1.7, the picture's top edge, that space and the
  gap match the table. Sideways, both ways, every target stands as high as it stands upright, and only
  the picture moves, up into the empty status line without changing size. Each case is recorded in the result bundle with its measurements and a
  screenshot ("spacing …" attachments).
- `testCameraColumnGivesTheShutterRoom` (iPad): Q and Last Photo are 16 points from the shutter
  in a window at least 644 points tall, in portrait and landscape, right to left and in night
  mode; the picture is 4:3 and beside the column.
- `CameraShellTests` checks the rule itself for each screen size of the design, with the
  safe-area insets measured on the iOS 27.2 Simulators.

Run them on the smallest iPhone (iPhone SE, 3rd generation: the rows overlay the picture), a
6.1 to 6.3-inch iPhone (iPhone 16 or 17), the largest (iPhone 17 Pro Max) and an iPad. Within
the drive strip the targets touch, and within the lens group they are 4 points apart
(`NopeSpace.xxs`), as the design specifies; the 8-point rule is between rows.

### The 375-point overlap checks

`OverlapUITests` checks that nothing the camera draws over the picture lies on anything else
(docs/design/BUILD-SPEC.md, 3.1). Its tests that squeeze the picture run on CI's devices, the
iPhone 18 Pro and iPad Air 11-inch (M4) Simulators; on a larger screen where every aid fits,
such as a 13-inch iPad, the first one fails and needs a larger squeeze:
`testAnAidLeavesForADialAndACardAndComesBack` (the White Balance dial and the Timer card take an
aid's room, and it comes back; the iPhone 18 Pro Simulator removes the readout in portrait, with
zebras at the default text size; on the iPad Air 11-inch (M4) Simulator every aid fits, also in
landscape at the largest text size below the accessibility sizes, and none may leave) and
`testADialAndACardAtXXXLKeepTheStatusAndTheShutterOnScreen`. Three more check the 375-point
iPhone's own steps and skip on wider screens, so CI's devices never run them:
`testAnAidThatDoesNotFitIsRemovedAndComesBack`, `testADialAndACardKeepTheShutterOnScreen` and
`testABurstSummaryStaysWhileADialOpensAndCloses`.
Before the dials became lower (#442) the bottom stack was taller than its room there and scrolled
(`ScrollingWhenTaller`). Below the accessibility text sizes it no longer does: measured at the
largest of them with Battery Low, for the ISO, Focus and White Balance dials with each of the
Timer, Burst, Bracket and Interval cards (iPhone 13 mini Simulator and a 4.7-inch one, iOS 27.2,
2026-12-31). The readout row is wider than an iPhone, so these tests slide it to White Balance
before they tap, and check that the dial opened. Run them on
the iPhone 13 mini Simulator (iOS 27.2) before a release and after a change to the camera's
layout:

```sh
xcodebuild test-without-building -project App/NopeCamera.xcodeproj -scheme NopeApp \
  -destination 'platform=iOS Simulator,name=iPhone 13 mini,OS=27.2' -derivedDataPath <the ui-build's derived data> \
  -only-testing:NopeAppUITests/OverlapUITests
```

The matrix presses Lock near the picture's corners (`pressLockNearTheCorners`) in portrait and
landscapeLeft only; Lock on its side in landscapeRight is covered by the unit tests of its
position and of the turned middle (`PictureOverlayTests`), not by a UI test. Each press must lock
(Lock reads Unlock after it); on iPad the press lasts 2 seconds, since a 1.2-second one arrives as
a tap on the iPad Simulator (#146).

While Lock shows, the middle keeps Lock's 44-point height, as it keeps the countdown's, so the
aids and the bottom stack make room for it; an aid that no longer fits steps aside until Lock
fades or the lock is released. Without it, `testMatrixLandscapeLeft` failed in its "manual, Timer
card" step (every overlay, the readout row and the Timer card): the middle was less than 44
points high in the rows' upright space, and Lock lay 12 points on the card and the false-color
legend (iPhone 18 Pro Simulator, iOS 27.2).

`testThePictureBesideTheBottomStackKeepsItsTaps` taps the picture beside the Quick Start card and
expects Lock; it skips where the stack is as wide as the picture (an iPhone in portrait), so the
iPad runs it. `ScrollingWhenTaller` still puts the stack into a scroll view only when it is
taller than its room, so the stack is rebuilt as it starts or stops scrolling: a scroll view kept
for both cases (with scrolling turned off, or with no scroll axis, while the stack fits) took the
taps on the picture between the status chips, and without an axis it didn't size to its content
(iPhone 18 Pro Simulator, iOS 27.2, `testMatrixPortrait` and `testFailureBannerOnThePicture`).
The views' own state is lost at that point, so what a card or a hint must keep is held by the camera
screen: a mode card's end message (`EndedRunsPresence`, `EndedRunsTests`) and which hints VoiceOver
has heard (`NoticeArrivals`, `NoticeArrivalsTests`; issue #275).
`testABurstSummaryStaysWhileADialOpensAndCloses` opens and closes a dial under a burst's
summary on the iPhone 13 mini Simulator and expects the summary to stay, and the stack not to
scroll. The other UI tests of `OverlapUITests` show that the layout is unchanged.

Run on 2026-12-23 on the iPhone 13 mini Simulator (iOS 27.2), while the dial still made the stack
scroll: the test passed, and it failed at "the summary stays" when the card kept its end message in
its own state, as before the change. The other
`OverlapUITests` passed there, on the iPhone 18 Pro and on the iPad Air 11-inch (M4) Simulators, apart
from the tests that skip on that screen.

Whether a warning chip's open explanation stays when the top rows start to scroll isn't known. On the
same Simulator and day, 7 tries opened it and then brought a failure banner: upright at the default
and at the largest text size, with flash, Fast Shutter and the manual controls on, and sideways at
the largest text size after a failed capture, without access to Photos and after rejected metadata.
The top rows never scrolled, and the explanation stayed open each time.

### The audit finding on the iPhone 13 mini Simulator (issue #290)

On the iPhone 13 mini Simulator the audits of the camera and of Compare fail with "Potentially
inaccessible text" with no element, in every round. No CI device is a 13 mini, and no rule sets
the finding aside. Its cause isn't proven. Measured on 2026-12-22, and on 2026-12-23 for the iPhone
12 mini, with the element detection check alone, each count the same in two rounds unless two are
given:

| Simulator | Camera, Single | Compare | The app's Settings | Safari |
|---|---|---|---|---|
| iPhone 13 mini (375 points wide), iOS 27.2 and 26.5 | 1 | 2 | 0 | 3 |
| iPhone 12 mini (375 points wide), iOS 27.2 | 1 | 2 | 0, then 1 | 3 |
| iPhone SE (3rd generation, 375 points wide), iOS 27.2 | 0 | 0 | 0 | 0 |
| iPhone 18 Pro (402 points wide), iOS 27.2 | 0 | 0 | 0 | 0 |

- It isn't the bottom stack scrolling (`ScrollingWhenTaller`): it is reported with no card open
  and without the Dynamic Type check, which is what enlarges the text.
- With one control at a time painted over, the camera's finding goes away when either Manual
  Controls or the Wide lens button beside it is covered, and stays with any of the other ten
  controls covered. With everything but one control covered, it is never reported.
- Repeated on the iPhone 13 mini on 2026-12-23, the counts were the same, except 1 for the app's
  Settings in both rounds. The camera gave 1 on both minis in the `noRAW`, `burst` and `allow`
  scenarios, and 0 on both in the `manual` one, which has two rear lens buttons.
- On the iPhone 12 mini, every text visible on the camera (`allow` and `burst`) and on Compare is in
  the accessibility tree, as an element's label or, for the lens numbers and the zoom factor, as the
  button's value; the button that shows "Q" has the label "Quick Menu". This was compared by eye, a
  screenshot against the tree. Settings wasn't compared.

So it follows from neighboring controls being visible together on those Simulators, not from one
unlabeled or cut text, and for the camera and Compare it is taken to be the audit tool's. That the
two Simulators' scaled drawing causes it is still an assumption. Not checked: VoiceOver on an
iPhone 12 mini or 13 mini.

### Windows on iPad

`WindowResizeUITests.swift` makes an iPad window shorter, taller, low and wide, upright and sideways, in
Photo and in Video, and checks that every button and the format line stay inside the window and that
nothing moves or changes its layout for three seconds afterwards. The Simulator shows apps in full screen,
so the tests choose Windowed Apps in iPadOS's own Settings (Multitasking & Gestures) and Full Screen Apps
again at the end. Without the fix of 2027-01-01 the upright test fails after quick drags from about 885 to
720 points: the camera stood 16 points too high there and its shutter was cut off (iPad Pro 11-inch
Simulator, iOS 27.2).

`testTheFirstLineOfTheListIsBesideTheWindowButtons` opens narrow windows at the largest text size, in Photo
and in Video, and checks that the window's buttons cover neither the format nor the warning under it, that
neither moves sideways while the list scrolls, and that messages that aren't shown take no space.

`testAWideLowWindowAnswersInVideo` makes wide windows 506 to 560 points high in Video, with the iPad
sideways, and checks that the app answers within five seconds and that each window can be made narrow
again. Without `isRealChange(from:)` (`MeasuredLength.swift`) the app hung there: two measurements that
differed only in their last digits drew the camera again without end.

### The main thread's stack

An iPhone's main thread has 1,008 KB of stack, and an app that needs more ends. SwiftUI's modifiers wrap
the view before them as a value, so a long chain of modifiers in one `body` holds a copy of its content for
each of them on the stack. `CameraReadyView` is such a chain, and its controls now come one level later, in
`OwnBody`. Measured on the iPhone SE Simulator (iOS 27.2, 2026-12-29) with the simulated camera in Photo:

| Version | Deepest point | At the largest text size |
| --- | --- | --- |
| 1.2.0 | 578 KB | 574 KB |
| 1.3.0 before `OwnBody` | 954 KB | 938 KB |
| 1.3.0 with `OwnBody` | 341 KB | 340 KB |

Before it, `CameraReadyView.body` alone took 638 KB and `arrangedControls` 130 KB; in 1.2.0 the body took
415 KB. These are a Simulator's numbers. **Not measured yet:** an iPhone's.

How to measure it again:

1. Build the app for the Simulator in the Debug configuration, optimized: `SWIFT_OPTIMIZATION_LEVEL=-O`,
   `SWIFT_COMPILATION_MODE=wholemodule` and `GCC_OPTIMIZATION_LEVEL=s`. Without optimization it goes
   deeper: 1,115 KB before `OwnBody`. A Simulator's main thread has 8 MB, so nothing ends there.
2. Start it with `xcrun simctl launch --wait-for-debugger` and `-NopeSimulatedCamera manual`, attach LLDB and
   stop in `main`.
3. Fill the 3 MB below the stack pointer with a pattern, let the app run for 12 seconds and stop it. The
   lowest address that changed is the deepest point.
4. To see which functions take the space, start again, take the write permission (`mprotect`) from the page a
   little above that point, and let the app run into it. The frame pointers from there to the top give each
   function's bytes.

### The watch tests at the largest text size (issue #198)

Every watch UI test that claims the largest text size sets it with one launch argument,
`-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`
(`NopeWatchUITests.largestTextSize`), the first of the three ways in
`docs/design/release-1.1.md`, 26.8. On 2026-11-29 it was applied on the watchOS 27.2 Simulator
(Apple Watch SE 3, 40 mm): the app reported `accessibility5`, the largest size, and the status
line was taller than at the default size. The Simulator's own setting and a debug argument of the
app are not used.

Each such test first proves the size (`launchAtTheLargestTextSize`): it launches at the default
size, measures the status line, launches again at the largest size, and fails unless the status
line is taller and the app reports `accessibility5` (in Debug builds the screen's accessibility
value names the text size in use; identifier `WatchScreen`). A run in which the size isn't
applied fails with that message instead of passing.

Debug builds of the watch app differ from Release in what accessibility reports, for these tests
only: the `WatchScreen` element's value is the text size and whether the column fits without
scrolling ("large, fits"), and the last result's chip has the value "whole" or "cut" (whether
its words are cut short), or "measuring" until its widths are measured for the words it shows;
the tests wait for the measurement, then require "whole" (issue #316), and keep a screenshot of
the chip when it isn't. The chip measures the width its drawn words take and each option's width
on one line, and `ChipFit` (`App/NopeUI/Logic/ChipFit.swift`, unit-tested in `ChipFitTests`)
decides: whole when some option fits, cut when none does. The chip sets the value itself rather
than through a preference, because in the watch's bottom bar a preference's later changes didn't
reach the button: the bar's first layout gives the chip about 3.5 points, and the "cut" measured
then stayed after the chip was drawn whole (CI run 50742325904). Since the watch rows (#226) the `WatchScreen` value ends with
", rows" and each row drawn, with its measured size and the frames of its parts in the row's own
coordinates: `rows WatchDelay{size 150.0x52.0 icon 12.0 10.0 22.0 18.0 …}`
(`WatchRowLayout` and `WatchRowReport` in `App/NopeWatch/WatchRow.swift`), which
`WatchRowUITests` reads to check each part inside the row's inset, every line at the title's
text edge and the row on the main button's edges. VoiceOver reads these values in a Debug
build; a Release build has none of them. The state tests assert at the default text size, on
each watch, that the column fits and the chip's words are whole.

`WatchRowUITests` passed on the Apple Watch SE 3 (40 mm) Simulator, watchOS 27.2, at WR's
`fd6cb295` (plan section 8; group WR's run), and on the Series 12 (46 mm) at integration. Any
watch UI test that stays in the connecting or unreachable state for more than about 27 seconds
meets the Try Again row (the watch stops asking after about 30): at the default sizes the column
then scrolls to its end and the "fits" report changes, so such tests stay short or expect the
row. `testTheTryAgainRow` alone takes about 88 seconds, since it waits for the real state.

`scroll(to:in:)` counts a control as reached only when it exists and its frame lies inside the
app's window; `isHittable` alone isn't trusted, because in the CI run of pull request 89 it was
true for controls the screen didn't show, and the helper never swiped. It scrolls with the Digital Crown by about what is left of the control (a swipe can fling past a
row taller than half the screen), with a slow swipe where the crown doesn't move the view, fails
after ten tries, and returns its count. `testTheLargestTextSizeScrollsToEveryControl`,
`testTheDelayListAtTheLargestTextSize` and `testARunningBurstAtTheLargestTextSize` assert on the
40 mm watch at least one scroll to the last control (Delay, or the last option of the Delay list),
so a layout that stops scrolling, or a size that stops being applied, fails. On 49 mm the last
control can fit on the first screen, so the count isn't asserted there.

### The clipped-text finding in Settings (issues #141, #153)

**Since the choice rows (#220, integrated 2026-12-09):** the Dim After row is a choice row
(`SettingsChoiceRow`, a drawn row under the system menu button), and its texts are no longer set
aside: the plan (3.4) removes #141's exception. With the whole exception turned off, on the
iPhone 18 Pro Simulator (iOS 27.2), `testDimAfterRow`, `testDimAfterRowAtTheLargestTextSizeAndRightToLeft`
and the clipped-text sweeps reported no Dim After text, but `testDimAfterRow` and
`testKeepScreenOnRow` reported "Text clipped" on the Live Activity row's title ("Live Activity",
91.7 × 20.3 points), a switch row #220 doesn't change. So the exception now covers the Live
Activity row's two texts only (`isLiveActivityClippedText`). What follows is the history.

The accessibility audit reports "Text clipped" ("may be clipped at larger Dynamic Type sizes")
on the Dim After row's title and notes, and in 1.0.0 on the Live Activity row below it, while the
screen recordings show the texts whole. Measured on 2026-12-05 on `int-1.1.0` with the exception
turned off:

- iPhone 17 Pro, iOS 26.5: reported in `testDimAfterRow` (the title, 72 × 20 points, and the
  note) and in `testDimAfterRowAtTheLargestTextSizeAndRightToLeft` (the note and the Never note,
  right to left). An audit of only the clipped-text check with the row elsewhere on the page
  reported none of these texts.
- iPhone 18 Pro, iOS 27.2: reported in `testDimAfterRow` in some audits but not in each of the
  three audits a finding must survive, so the test passed; an audit of only the clipped-text
  check reported the title and the note every time.
- iPad Air 11-inch (M4), iOS 27.2: not reported in nine Settings and Keep Screen On tests.

Four other layouts of the row were tried with the clipped-text audit alone on both iPhones: the
row without `Group` and without `fixedSize`, a `LabeledContent` with the menu's label hidden, the
menu with its title only and the note as a separate text under it, and the row with a plain
identifier instead of a container. Each was reported where the row as built was, and none where
it wasn't. Since the same row is reported at one scroll position and not at another, and no
layout changes that, the cause is taken to be the audit's measurement of this row, not the row:
the row is unchanged and the exception stays, scoped by the finding's own text while Settings is
open (`isDimAfterOrLiveActivityClippedText`; see "UI tests and accessibility audits"). Before,
it applied only while one of the two rows was in the lazy list's hierarchy, so a note left on
screen with both rows scrolled out wasn't matched (#153).

### UI test repairs of 1.1.0 (issues #146, #147, #151, #158, #164, #211)

Measured on 2026-12-05 on `int-1.1.0`, on a Mac running five groups' Simulators at once:

- **Press and hold on the iPad Simulator (#146).** A synthesized press on the viewfinder locked
  focus with 1.6, 2, 2.5 and 3 seconds and ended as a tap with 1.2 seconds, on the element, on a
  coordinate of it and as a press and drag to the same point; on the iPhone every 1.2-second
  form locked. The hold starts its half second only some time after the press begins on the
  iPad Simulator, for a reason not found. The step now runs on iPad with a 2-second press; press
  and hold on an iPad stays a device check.
- **The source code link on iPad (#147).** With group M's About screen the test passed on the
  iPad as it was; it now scrolls inside the list (`scrollSettings`), as the other Settings tests
  do, instead of swiping over the window, which on the iPad can land outside the popover. The
  iPad skip is gone from `build.yml`.
- **The two iOS 26.5 tests of #164.** `testFastShutterPageWithManualControlsOn` and
  `testKeepScreenOnPresetRoundTrip` pass on the iPhone 17 Pro Simulator with iOS 26.5. The
  result bundle of the 1.0.0 release run was not kept, so the assertion that failed there isn't
  known; the Settings helpers the timing fixes changed (rows tapped only below the navigation
  bar) are the likely cause, an assumption.
- **#211.** `testTooCloseSuggestsTheUltraWideAndNeverSwitchesByItself` fails on `main` for the
  cause already recorded under "Timed readings and controls that end on their own" (12 readings);
  `int-1.1.0` sends 120, and the test passes on the iPad. A Settings menu row's test failed on
  `main` in `chooseCopiesOption` (the menu's choice not found); on `int-1.1.0`, with Settings rows
  tapped only below the navigation bar, it passes on the iPhone, the iPad and iOS 26.5. That test
  was removed with its setting (#180).
- **`testPinnedReadoutStaysInCleanView` (#158; removed in 1.2.0 with its setting).** It read the readout at once after Show Controls
  appeared; clean view lays the camera out again, and the new copy of the overlays shows the
  readout once its first reading arrives. It now waits for the readout. Not reproduced: the
  release run's result bundle was not kept.
- **The repeats of #158 and #182** (20 of 20 on the Mac): not run, because the Mac was not idle;
  they are left to the final local run (plan 1.1.0, 5.6).

### UI test repairs from the 1.1.0 Mac proof

The Mac proof of 2026-12-13 (`scripts/owner-mac-ui-proof.sh`, iPhone 18 Pro and iPad Air 11-inch
(M4) Simulators, iOS 27.2, no retry) failed six tests. Each was run again on Simulators of the
same types, and its cause found there or in the proof's recording. By the owner's decision of
2026-12-13 the proof wasn't run in full again: the `ui-tests (owner Mac)` status for 1.1.0 was
posted by hand on the strength of that full run and a targeted rerun with no retry, which passed:
the six tests on both Simulators, the 45 tests that use Settings search or the changed code, the
watch UI tests (the proof's watch step had found no watch Simulator), the unit tests, repo-checks
and docs. This is a one-time exception (AGENTS.md):

- **Settings search on iPad: a result not drawn (app).**
  `testSettingsSearchFindsTheFeedbackRows` searches for "feedback", "email" and then "mail". On
  the iPad, after "mail" the results showed an empty space where Send Feedback belongs, above
  Help, and the row was not in the accessibility tree: 9 searches for "mail" of 10 in a run
  that repeated the test's searches. The results list was one `Form`, changed in place from one
  set of results to the next. It now takes its identity from its results
  (`SettingsSearchResults.listIdentity(pointers:settings:topics:)`), so each set of results gets
  a list of its own; with that, "mail" found the row in the same run, and the test passes. Why
  the list changed in place left the row out isn't known. The iPhone showed the row either way.
- **Start Delay while a series runs, on iPad (test).**
  `testStartDelayRowMeetsTheDisabledFloorWhileASeriesRuns` opened Interval Shooting again from
  the drive strip's Interval word after starting the series. On iPad the drive strip is set
  aside while a series runs and the running card stands in its place (decision 107 (a)), so
  there was no word to tap. On iPad the test now starts the series with a hardware shutter
  press, simulated (`-NopeSimulatedHardwareButton`), while Interval Shooting is open; the sheet
  stays open and its Start becomes Stop. The iPhone steps are unchanged, and the row's checks
  are the same on both.
- **The aperture dial's audit on iPad (test).** `testManualDialForEachControl` audited the
  aperture dial with a rule of its own, for the f-numbers, and the other four dials with
  `audit(_:)`. On iPad the audit reports "Contrast failed" with no element on every open dial,
  in every audit of four in a row (ISO three findings, Focus two, Aperture two), which
  `audit(_:)` sets aside as it does everywhere (above: a contrast finding with no element can't
  be placed or measured; the dials' contrast is measured by `OverlayContrastUITests`). The
  aperture dial's audit didn't, and failed. It now goes through `audit(_:)` too, which takes
  the f-number rule as one more finding to set aside (`alsoIgnoring:`); no other audit passes
  one.
- **Keep Readout in Clean View's text sizes on iPad (test; removed in 1.2.0 with its setting).**
  `testKeepReadoutTextGrowsAtEveryTextSize` scrolled until both of the row's texts were
  hittable. Since the switch rows became one accessibility element (issue #261), a text inside
  one is never hittable by itself, so the test made all twelve of its drags at every text size
  and measured the row wherever the list had stopped. At the largest size the list had removed
  the row by then, and the test failed, in the proof and when run again. The test now places
  the texts by their frames, wholly inside the list below the navigation bar, moves a row that
  is partly in view to the middle with a slow drag that ends held, and fails if the texts don't
  come into view.
  The heights it measures are unchanged (125.5 and 157 points at the largest size).
- **Show Processed Marker after its audit, on iPhone (test).**
  `testProcessedMarkerSwitchHidesOnlyTheMarker` audits Settings scrolled to the switch, then
  taps the switch. The audit changes the text size and back, which can leave the list scrolled
  to other rows ("an audit's text size changes can leave it scrolled anywhere",
  `settingsElement(_:_:)`): in the proof's recording the list stands two rows further down after
  the audit, the switch's row is gone, and the tap found no switch. In three more runs on the
  iPhone the list kept its place and the test passed. The test now scrolls to the switch again
  after the audit, as `testFastShutterNoteLargestTextAndRightToLeft` does for its row.
- **The largest Live Activity row on iPhone (limit changed by decision).**
  `testTheLargestLiveActivityRowIsNoTallerThanBefore` measured 780 points where the limit was
  722, every time on the iPhone 18 Pro Simulator; on the iPad the row is wider and passed. The
  paused line reads "Paused: 42 of 120 photos taken. Open the app to continue." since the Live
  Activity lines say "the app" (decision 109); before, it ended "Open nope. to continue." At
  the largest text size the line's column is 180 points wide, where "nope. to" fit on one line
  and "the app to" takes two: ten lines instead of nine, 58 points more. The owner accepted the
  taller row on 2026-12-13: the wording and the layout stay, and the test's limit is 780 points,
  the height measured, so a row that grows again still fails.

### Audit coverage

Every accessibility audit the UI tests run is one row of the table below: the screen or sheet,
what is on it, the text size, the layout, the appearance, the device, the checks, and the one
test that audits it (issue #157; docs/design/release-1.1.md, 22.1). The table shows that cutting
an audit from a test keeps the coverage: each state is audited once, by the test named, and a
test that only passes through a screen doesn't audit it again.

`scripts/check-audit-coverage.sh`, in `repo-checks` and `scripts/run-all-tests.sh`, reads the
table between its two markers and fails when:

1. a test the table names isn't in `App/NopeAppUITests/` or `App/NopeWatchUITests/`, or doesn't
   call an audit helper (a function of the same folder that calls `performAccessibilityAudit` or
   `performCompleteAccessibilityAudit`, or another such helper);
2. a test that calls an audit helper is in no row;
3. two rows are the same state (all columns but the test);
4. a row of `scripts/audit-coverage-baseline.txt` is no longer in the table. The baseline is the
   table as first written, before any audit was moved or removed, without the tests' names:
   "the same audit coverage" means that each state audited then is still audited, with the same
   checks, by some test. A row leaves the baseline only in a commit that says why;
5. the checks column doesn't start with "all" and isn't "contrast only", or claims a check the
   test never runs: when every audit call in the test passes `checksContrast: false` (or
   `checksDynamicType: false`), each of its rows must set aside contrast (or Dynamic Type), and
   when every call passes `false` or `!isPad`, each of its iPad and "both" rows must (issue #236);
6. a test that runs on iPhone only (its iPad shard in `scripts/ui-test-shards.txt` is `-`, issue
   #332) calls an audit helper, or its own body checks the device idiom or size class (`isPad`,
   `userInterfaceIdiom`, a size class) or turns the device (`XCUIDevice.shared.orientation`).
   Shared helpers that adapt to the device, such as opening Settings as a popover on iPad, don't
   count, because nearly every test calls one.

`scripts/test-check-audit-coverage.sh` tests the check. A new audit adds a row; a test that
audits a new state adds a row; a removed screen takes its rows out of the table and the baseline
in the same commit.

The columns: the text size is `default`, `largest` (AccessibilityXXXL) or the size named; the
layout `left to right` or `right to left`; the appearance `dark`, `Night Mode` or a
theme's name (every screen is dark in either system setting since 1.3.0, so `light` is no longer
used); the device `iPhone`, `iPad`, `both` or
`watch`. The checks are `all`, or the audit types left out with the reason:

- "after a scroll": a `Form` reports stale frames for rows it moved, so the contrast check is
  skipped after a scroll; each row style is contrast-checked before scrolling ("Audits that
  don't finish");
- "iPad": contrast findings on the iPad Settings popover and sheets with no visible cause ("UI
  tests and accessibility audits");
- "default size": the Simulator reports system form headers and footers as "partially
  unsupported" Dynamic Type at the default size; the Dynamic Type check runs at the largest size
  ("UI tests and accessibility audits");
- "test choice": the test leaves the check out and its comment says why (usually because another
  test runs it, or the text is measured instead);
- "sideways": text drawn a quarter turn is measured unturned by the audit ("UI tests and
  accessibility audits");
- the other notes name findings the test sets aside, as its comment explains.

<!-- audit-coverage:start -->
| Screen | State | Text size | Layout | Appearance | Device | Checks | Test |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Appearance | Camera Body Look on | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testCameraBodyLookIsTurnedOffInAppearance` |
| Appearance | after choosing each theme in turn | default | left to right | Gray | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceTileOpensTheSheetAndEveryThemeCanBeChosen` |
| Appearance | Custom picked after Green with the sheet open, scrolled to the color rows | default | left to right | Custom | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceColorRowsFollowACustomColorPickedInTheSheet` |
| Appearance | Standard chosen after Green with the sheet open, scrolled to the color rows | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceColorRowsFollowAThemeChosenInTheSheet` |
| Appearance | White chosen after Green with the sheet open, scrolled to the color rows | default | left to right | White | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceColorRowsFollowAThemeChosenInTheSheet` |
| Appearance | White chosen after Standard in a sheet opened under Green, scrolled to the color rows | default | left to right | White | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceColorRowsFollowWhiteAfterStandardInASheetOpenedUnderGreen` |
| Appearance | color rows disabled, scrolled to the color rows | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceInNightMode` |
| Appearance | custom colors picked | default | left to right | Custom | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceCustomColorsAndClosing` |
| Appearance | default | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceTileOpensTheSheetAndEveryThemeCanBeChosen` |
| Appearance | default | default | right to left | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAppearanceInRightToLeftLayout` |
| Appearance | default | largest | left to right | dark | both | all | `NopeAppUITests/testAppearanceAtTheLargestTextSize` |
| Appearance | scrolled to Purple and Yellow, chosen | largest | left to right | Purple and Yellow | both | all but contrast (after a scroll) | `NopeAppUITests/testAppearanceAtTheLargestTextSize` |
| Bracket Settings | exposure bracket, 7 frames at 2 EV, scrolled to the limited frame (dim lens) | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testBracketLimitedFrameIsMarked` |
| Bracket Settings | exposure bracket, default | default | left to right | Night Mode | both | all but Dynamic Type (default size) | `NopeAppUITests/testBracketNightMode` |
| Bracket Settings | exposure bracket, default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testBracketCardOpensSettings` |
| Bracket Settings | exposure bracket, default | default | left to right | dark | iPad | all but Dynamic Type (default size) | `NopeAppUITests/testBracketOnIPad` |
| Bracket Settings | exposure bracket, default | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testBracketRightToLeft` |
| Bracket Settings | exposure bracket, default | largest | left to right | dark | both | all | `NopeAppUITests/testBracketAtTheLargestTextSize` |
| Bracket Settings | exposure bracket, Metered First, 5 frames | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testBracketSettingsOrderAndFrames` |
| Bracket Settings | exposure bracket, scrolled to the flash note | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testBracketCardOpensSettings` |
| Bracket Settings | focus bracket on an aid lens (Type dimmed) | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testFocusNotOfferedWithoutManualFocus` |
| Bracket Settings | focus bracket, default | default | left to right | Night Mode | both | all but Dynamic Type (default size) | `NopeAppUITests/testFocusBracketNightMode` |
| Bracket Settings | focus bracket, default | default | left to right | dark | iPad | all but Dynamic Type (default size) | `NopeAppUITests/testFocusBracketOnIPad` |
| Bracket Settings | focus bracket, default | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testFocusBracketRightToLeft` |
| Bracket Settings | focus bracket, default | largest | left to right | dark | both | all | `NopeAppUITests/testFocusBracketAtTheLargestTextSize` |
| Bracket Settings | focus bracket, scrolled to the honesty note | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testBracketTypeFocus` |
| Bracket Settings | focus bracket, scrolled to Use the Whole Range (in use) | default | left to right | Night Mode | both | all but Dynamic Type (test choice); findings on Use the Whole Range only | `NopeAppUITests/testUseTheWholeRangePassesTheAuditInEveryForm` |
| Bracket Settings | focus bracket, scrolled to Use the Whole Range (in use) | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testUseTheWholeRangeIsSelectedNotDimmed` |
| Bracket Settings | focus bracket, scrolled to Use the Whole Range (in use) | default | right to left | dark | both | all but Dynamic Type (test choice); findings on Use the Whole Range only | `NopeAppUITests/testUseTheWholeRangePassesTheAuditInEveryForm` |
| Bracket Settings | focus bracket, scrolled to Use the Whole Range (in use) | largest | left to right | dark | both | all but Dynamic Type (test choice); findings on Use the Whole Range only | `NopeAppUITests/testUseTheWholeRangePassesTheAuditInEveryForm` |
| Burst sheet | opened from the Burst card | default | left to right | dark | both | all but Text clipped on the sheet's texts (measured instead) | `NopeAppUITests/testBurstSpeedsAreChosenThroughTheCard` |
| Burst sheet | opened from the Burst card | largest | left to right | dark | both | all but Text clipped on the sheet's texts (measured instead) | `NopeAppUITests/testModeOptionsAtTheLargestTextSize` |
| Burst sheet | opened from the selected Burst word | default | left to right | dark | both | all but Text clipped on the sheet's texts (measured instead) | `NopeAppUITests/testBurstSpeedSheetFromTheSelectedWord` |
| Button Gallery | scrolled to the end | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | scrolled to the end | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | scrolled to the end | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | scrolled to the end | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | top | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (contrast-only audit follows) | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | top | default | left to right | Night Mode | both | contrast only | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | top | default | left to right | dark | both | all but contrast (contrast-only audit follows) | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | top | default | left to right | dark | both | contrast only | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | top | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (contrast-only audit follows) | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | top | default | right to left | dark | both | contrast only | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | top | largest | left to right | dark | both | all but contrast (contrast-only audit follows) | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Button Gallery | top | largest | left to right | dark | both | contrast only | `NopeAppUITests/testButtonTypesPassAccessibilityAudits` |
| Camera | Camera Body Look, held sideways | default | left to right | dark | both | all | `NopeAppUITests/testCameraBodyLookSideways` |
| Camera | Camera Body Look, Video | default | left to right | dark | both | all | `NopeAppUITests/testCameraBodyLookInVideo` |
| Camera | Camera Body Look | largest | left to right | dark | both | all | `NopeAppUITests/testCameraBodyLookAtTheLargestTextSize` |
| Camera | Camera Body Look | default | left to right | Blue | both | all | `NopeAppUITests/testCameraBodyLookInAColor` |
| Camera | Camera Body Look | default | left to right | Dark Purple | both | all | `NopeAppUITests/testCameraBodyLookInADarkColor` |
| Camera | Camera Body Look | default | left to right | White | both | all | `NopeAppUITests/testCameraBodyLookInWhite` |
| Camera | Camera Body Look | default | left to right | dark | both | all | `NopeAppUITests/testCameraBodyLookInStandard` |
| Camera | Camera Body Look off | default | left to right | dark | both | all | `NopeAppUITests/testCameraBodyLookIsTurnedOffInAppearance` |
| Camera | after a photo | default | left to right | dark | iPhone | all | `NopeAppUITests/testStackedLayoutRowOrder` |
| Camera | after a photo, not signed (signing off) | default | left to right | dark | both | all | `NopeAppUITests/testNotSignedOnlyWhenSigningFailed` |
| Camera | after a photo, saved, Last Photo shown | default | left to right | dark | both | all | `NopeAppUITests/testOpenPhotosBeforeTheFirstPhoto` |
| Camera | after leaving Astro | default | left to right | dark | both | all | `NopeAppUITests/testLeavingAstroTurnsNightModeBackOff` |
| Camera | after leaving Astro | default | right to left | dark | both | all | `NopeAppUITests/testLeavingAstroAtTheLargestTextSizeAndRightToLeft` |
| Camera | after leaving Astro | largest | left to right | dark | both | all | `NopeAppUITests/testLeavingAstroAtTheLargestTextSizeAndRightToLeft` |
| Camera | after leaving Astro, Keep Night Mode After Astro on | default | left to right | Night Mode | both | all | `NopeAppUITests/testLeavingAstroTurnsNightModeBackOff` |
| Camera | assistant notice (action ran) | default | left to right | dark | both | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testAnActionThatRanIsShownOnTheCameraAndListed` |
| Camera | assistant refusal card (1 request refused) | default | left to right | Night Mode | both | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testTheCardInNightModeAndAtTheLargestTextSize` |
| Camera | assistant refusal card (1 request refused) | largest | left to right | dark | both | all | `NopeAppUITests/testTheCardInNightModeAndAtTheLargestTextSize` |
| Camera | assistant refusal card (6 requests refused) | default | left to right | dark | both | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testEveryActionIsRefusedWhileAccessIsOff` |
| Camera | assistant tip after five confirmations | default | left to right | dark | both | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testTheTipShowsOnceAfterFiveConfirmations` |
| Camera | Astro | default | left to right | Night Mode | both | all | `NopeAppUITests/testLeavingAstroTurnsNightModeBackOff` |
| Camera | Astro | default | right to left | Night Mode | both | all | `NopeAppUITests/testAstroAtTheLargestTextSizeAndRightToLeft` |
| Camera | Astro | largest | left to right | Night Mode | both | all | `NopeAppUITests/testAstroAtTheLargestTextSizeAndRightToLeft` |
| Camera | Astro frames running | default | left to right | Night Mode | both | all | `NopeAppUITests/testAstroFramesShowProgressAndStop` |
| Camera | Astro frames running after leaving and returning to the app | default | left to right | Night Mode | both | all | `NopeAppUITests/testAstroFramesPauseWhenLeavingAndContinueOnReturn` |
| Camera | Astro frames running, running card with Stop | default | left to right | dark | both | all | `NopeAppUITests/testStopIsTheSameAndStopsEveryMode` |
| Camera | Astro frames running, screen dimmed | default | left to right | Night Mode | both | all | `NopeAppUITests/testAstroFramesShowProgressAndStop` |
| Camera | Astro on (Interval selected, manual controls on) | default | left to right | dark | both | all | `NopeAppUITests/testAstroFromStrip` |
| Camera | Astro on, manual controls open | default | left to right | dark | both | all | `NopeAppUITests/testNoPillRepeatsManualControlsOrTheDriveStrip` |
| Camera | Astro ready card | default | left to right | Night Mode | both | all | `NopeAppUITests/testAstroCardsCoverage` |
| Camera | Astro running | default | left to right | Night Mode | both | all | `NopeAppUITests/testAstroCardsCoverage` |
| Camera | Astro with the manual bar open, ISO 12,096 | default | left to right | Night Mode | both | all | `NopeAppUITests/testCameraRowsKeepTheirGapsAndInsets` |
| Camera | Astro with the manual bar open, ISO 12,096 | default | left to right | dark | both | all | `NopeAppUITests/testCameraRowsKeepTheirGapsAndInsets` |
| Camera | Astro with the manual bar open, ISO 12,096 | default | right to left | dark | both | all | `NopeAppUITests/testCameraRowsKeepTheirGapsAndInsets` |
| Camera | Astro with the manual bar open, ISO 12,096 | largest | left to right | dark | both | all | `NopeAppUITests/testCameraRowsKeepTheirGapsAndInsets` |
| Camera | Astro, 5 photos saved, signing on | default | left to right | Night Mode | both | all | `NopeAppUITests/testAstroHelperIsRedOnBlackAndSetsUpTheFrames` |
| Camera | Astro, signing on | default | left to right | Night Mode | both | all | `NopeAppUITests/testAstroHelperIsRedOnBlackAndSetsUpTheFrames` |
| Camera | Battery Low and Light Unavailable warnings | default | left to right | Night Mode | both | all | `NopeAppUITests/testWarningChips` |
| Camera | Battery Low and Light Unavailable warnings | default | left to right | dark | both | all | `NopeAppUITests/testWarningChips` |
| Camera | Battery Low and Light Unavailable warnings | default | right to left | dark | both | all | `NopeAppUITests/testWarningChips` |
| Camera | Battery Low warning | default | left to right | dark | both | all | `NopeAppUITests/testStorageAndBatteryWarnings` |
| Camera | Battery Low warning, Keep Screen On not used (no RAW) | default | left to right | dark | both | all | `NopeAppUITests/testKeepScreenOnNotUsedWhileBatteryLowShows` |
| Camera | Battery Low warning, Low Power Mode | default | left to right | dark | both | all | `NopeAppUITests/testStorageAndBatteryWarnings` |
| Camera | before the first photo, Open Photos shown | default | left to right | Night Mode | both | all | `NopeAppUITests/testOpenPhotosAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Camera | before the first photo, Open Photos shown | default | left to right | dark | both | all | `NopeAppUITests/testOpenPhotosBeforeTheFirstPhoto` |
| Camera | before the first photo, Open Photos shown | default | right to left | dark | both | all | `NopeAppUITests/testOpenPhotosAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Camera | before the first photo, Open Photos shown | largest | left to right | dark | both | all | `NopeAppUITests/testOpenPhotosAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Camera | blank picture, restart the device explained | default | left to right | dark | both | all | `NopeAppUITests/testBlankPictureExplainsRestartingTheDevice` |
| Camera | blank picture, restart the device explained | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testBlankPictureAtTheLargestTextSize` |
| Camera | blank picture, restart the device explained | largest | left to right | dark | iPhone | all | `NopeAppUITests/testBlankPictureAtTheLargestTextSize` |
| Camera | bracket saved card (3 photos saved) | default | left to right | dark | both | all | `NopeAppUITests/testBracketSavedCardAndViewerChip` |
| Camera | Bracket selected, idle bracket card | default | left to right | Night Mode | both | all | `NopeAppUITests/testBracketNightMode` |
| Camera | Bracket selected, idle bracket card | default | left to right | dark | iPad | all | `NopeAppUITests/testBracketOnIPad` |
| Camera | Bracket selected, idle bracket card | default | right to left | dark | both | all | `NopeAppUITests/testBracketRightToLeft` |
| Camera | Bracket selected, idle bracket card | largest | left to right | dark | both | all | `NopeAppUITests/testBracketAtTheLargestTextSize` |
| Camera | Bracket selected, idle bracket card (full auto) | default | left to right | dark | both | all | `NopeAppUITests/testBracketFromStripInFullAuto` |
| Camera | Bracket selected, idle focus bracket card | default | left to right | Night Mode | both | all | `NopeAppUITests/testFocusBracketNightMode` |
| Camera | Bracket selected, idle focus bracket card | default | left to right | dark | both | all | `NopeAppUITests/testBracketTypeFocus` |
| Camera | Bracket selected, idle focus bracket card | default | left to right | dark | iPad | all | `NopeAppUITests/testFocusBracketOnIPad` |
| Camera | Bracket selected, idle focus bracket card | default | right to left | dark | both | all | `NopeAppUITests/testFocusBracketRightToLeft` |
| Camera | Bracket selected, idle focus bracket card | largest | left to right | dark | both | all | `NopeAppUITests/testFocusBracketAtTheLargestTextSize` |
| Camera | bracket start delay counting down | default | left to right | dark | both | all | `NopeAppUITests/testBracketStartDelayCountsDownAndCancels` |
| Camera | burst ended card | largest | left to right | dark | both | all | `NopeAppUITests/testBurstLargestText` |
| Camera | Burst hidden from the shooting-mode row, system set to dark | default | left to right | dark | both | all | `NopeAppUITests/testShootingModesHidesAModeFromTheRow` |
| Camera | Burst hidden from the shooting-mode row, system set to light | default | left to right | dark | both | all | `NopeAppUITests/testShootingModesHidesAModeFromTheRow` |
| Camera | Burst running | default | left to right | Night Mode | both | all | `NopeAppUITests/testBurstNightModeIsAllRed` |
| Camera | Burst running | default | left to right | dark | both | all | `NopeAppUITests/testBurstRunsUntilStoppedAndSavesEachFrame` |
| Camera | Burst running | default | right to left | dark | both | all | `NopeAppUITests/testBurstRightToLeft` |
| Camera | Burst running | largest | left to right | dark | both | all | `NopeAppUITests/testBurstLargestText` |
| Camera | Burst selected after a Timer choice, idle burst card | largest | left to right | dark | both | all | `NopeAppUITests/testModeOptionsAtTheLargestTextSize` |
| Camera | Burst selected, after a single photo (signed) | default | left to right | dark | both | all | `NopeAppUITests/testBurstTapTakesOnePhoto` |
| Camera | Burst selected, after a single photo (signed, an old stored limit ignored) | default | left to right | dark | both | all | `NopeAppUITests/testAStoredBurstLimitChangesNothing` |
| Camera | Burst selected, flash stored on | default | left to right | Night Mode | both | all | `NopeAppUITests/testFlashLeavesInBurst` |
| Camera | Burst selected, flash stored on | default | left to right | dark | both | all | `NopeAppUITests/testFlashLeavesInBurst` |
| Camera | Burst selected, flash stored on | default | right to left | dark | both | all | `NopeAppUITests/testFlashLeavesInBurst` |
| Camera | Burst selected, flash stored on | largest | left to right | dark | both | all | `NopeAppUITests/testFlashLeavesInBurstAtTheLargestTextSize` |
| Camera | Burst selected, idle burst card | default | left to right | Night Mode | both | all | `NopeAppUITests/testBurstNightModeIsAllRed` |
| Camera | Burst selected, idle burst card | default | left to right | dark | both | all | `NopeAppUITests/testBurstIdleCardShowsSpeedAndStart` |
| Camera | Burst selected, idle burst card | default | left to right | dark | iPad | all | `NopeAppUITests/testBurstOnIPad` |
| Camera | Burst selected, idle burst card | default | right to left | dark | both | all | `NopeAppUITests/testBurstRightToLeft` |
| Camera | Burst selected, idle burst card | largest | left to right | dark | both | all | `NopeAppUITests/testBurstLargestText` |
| Camera | Burst selected, idle burst card (slow) | default | left to right | dark | both | all | `NopeAppUITests/testBurstSpeedSheetFromTheSelectedWord` |
| Camera | Burst selected, idle burst card as the button that opens the Burst sheet | default | left to right | dark | both | all | `NopeAppUITests/testBurstSpeedsAreChosenThroughTheCard` |
| Camera | burst summary after a held burst (signed) | default | left to right | dark | both | all | `NopeAppUITests/testBurstHoldTakesPhotosUntilRelease` |
| Camera | burst summary after a held burst (signed) | default | left to right | dark | iPad | all | `NopeAppUITests/testBurstOnIPad` |
| Camera | camera couldn't start message, after its restarts | default | left to right | dark | both | all | `NopeAppUITests/testTheCameraThatKeepsStoppingIsStartedAgainFromItsMessage` |
| Camera | camera paused message | default | left to right | Night Mode | both | all but Dynamic Type (default size) | `NopeAppUITests/testTheCameraPausedMessageAtTheLargestTextSizeInNightModeAndRightToLeft` |
| Camera | camera paused message | default | left to right | dark | both | all | `NopeAppUITests/testTheCameraPausesAndATouchResumesWithoutAPhoto` |
| Camera | camera paused message | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testTheCameraPausedMessageAtTheLargestTextSizeInNightModeAndRightToLeft` |
| Camera | camera paused message | largest | left to right | dark | both | all | `NopeAppUITests/testTheCameraPausedMessageAtTheLargestTextSizeInNightModeAndRightToLeft` |
| Camera | capture failed, Try Again banner | default | left to right | dark | both | all | `NopeAppUITests/testCaptureFailureIsExplained` |
| Camera | clean view | default | left to right | Night Mode | both | all | `NopeAppUITests/testShowControlsIsFilledRedInNightMode` |
| Camera | clean view | default | left to right | dark | both | all | `NopeAppUITests/testShowControlsIsFilledInCleanView` |
| Camera | clean view (controls hidden) | default | left to right | dark | both | all | `NopeAppUITests/testCleanViewHidesManualControlsButton` |
| Camera | clean view after a photo, Light pill at 50% | default | left to right | dark | both | all | `NopeAppUITests/testLightStaysOnWhileTakingPhotosAndTurnsOffFromItsPill` |
| Camera | clean view, after a swipe down below the picture | default | left to right | dark | both | all | `NopeAppUITests/testSwipeBelowThePictureHidesAndShowsTheControls` |
| Camera | clean view, manual controls on | default | left to right | dark | both | all | `NopeAppUITests/testCleanViewHidesControlsButKeepsTheShutter` |
| Camera | clean view, Night Mode status (time, battery 45 percent) | default | left to right | Night Mode | both | all | `NopeAppUITests/testNightStatusStaysInCleanViewAndUnderSettings` |
| Camera | clean view, status bar hidden | default | left to right | dark | both | all | `NopeAppUITests/testCleanViewHidesTheStatusBarAndThePictureStays` |
| Camera | clean view, Telephoto without RAW | default | left to right | dark | both | all | `NopeAppUITests/testCleanViewKeepsTheNoRAWWarning` |
| Camera | clean view, the Controls button | largest | left to right | dark | both | all | `NopeAppUITests/testShowControlsFitsAtEveryTextSize` |
| Camera | close-up hint (About Close-Up Focus, Dismiss, Switch to Ultra Wide) | default | left to right | dark | both | all | `NopeAppUITests/testAboutCloseUpFocusOpensTheHonestyEntry` |
| Camera | close-up hint (About Close-Up Focus, Dismiss, Switch to Ultra Wide) | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testTheCloseUpHintAtTheLargestTextSize` |
| Camera | close-up hint (About Close-Up Focus, Dismiss, Switch to Ultra Wide) | largest | left to right | dark | iPhone | all | `NopeAppUITests/testTheCloseUpHintAtTheLargestTextSize` |
| Camera | Close-Up on, focus set by hand (manual controls) | default | left to right | Night Mode | both | all | `NopeAppUITests/testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` |
| Camera | Close-Up on, focus set by hand (manual controls) | default | left to right | dark | both | all | `NopeAppUITests/testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` |
| Camera | Close-Up on, focus set by hand (manual controls) | default | right to left | dark | both | all | `NopeAppUITests/testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` |
| Camera | Close-Up on, focus set by hand (manual controls) | largest | left to right | dark | both | all | `NopeAppUITests/testCloseUpLeavesWhileFocusIsSetByHandAtTheLargestTextSize` |
| Camera | Close-Up, Magnify and Fast Shutter pills | default | left to right | dark | both | all | `NopeAppUITests/testCloseUpMagnifierAndFastShutterPills` |
| Camera | default | default | left to right | Hot Pink | both | all | `NopeAppUITests/testHotPinkThemePassesTheAudits` |
| Camera | default | default | left to right | Dark Orange | both | all | `NopeAppUITests/testDarkOrangeThemePassesTheAudits` |
| Camera | default | default | left to right | Night Mode | both | all | `NopeAppUITests/testCameraShellNightMode` |
| Camera | default | default | left to right | White | both | all | `NopeAppUITests/testWhiteThemePassesTheAudits` |
| Camera | default | default | left to right | dark | both | all | `NopeAppUITests/testPermissionCaptureAndFallbackPassAccessibilityAudits` |
| Camera | default | default | right to left | dark | both | all | `NopeAppUITests/testRightToLeftLayout` |
| Camera | default | largest | left to right | dark | both | all but contrast (checked separately) | `NopeAppUITests/testCameraShellAtTheLargestTextSize` |
| Camera | default | largest | left to right | dark | both | contrast only (elements under the pinned top or off screen skipped) | `NopeAppUITests/testCameraShellAtTheLargestTextSize` |
| Camera | default, after first run | default | left to right | dark | iPad | all | `NopeAppUITests/testColumnLayoutOrder` |
| Camera | default, after first run | default | left to right | dark | iPhone | all | `NopeAppUITests/testStackedLayoutRowOrder` |
| Camera | default, after first run, landscape | default | left to right | dark | iPad | all | `NopeAppUITests/testColumnLayoutOrder` |
| Camera | dim light, after leaving Astro (no hint) | default | left to right | dark | both | all | `NopeAppUITests/testSteadyHintGivesWayToAstroAndDoesNotLinger` |
| Camera | dim light, Astro (hint hidden) | default | left to right | Night Mode | both | all | `NopeAppUITests/testSteadyHintGivesWayToAstroAndDoesNotLinger` |
| Camera | dim light, steady hint with Close Hint | default | left to right | dark | both | all | `NopeAppUITests/testClosingTheSteadyHint` |
| Camera | dim light, focus square with Lock held (assistive technology) | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testFocusAidsAtTheLargestTextSize` |
| Camera | dim light, focus square with Lock held (assistive technology) | largest | left to right | dark | iPhone | all | `NopeAppUITests/testFocusAidsAtTheLargestTextSize` |
| Camera | dim light, focus square with Lock held (assistive technology), exposure dial open | default | right to left | dark | both | all | `NopeAppUITests/testFocusAidsRightToLeft` |
| Camera | dim light, hold it steady | default | left to right | dark | both | all | `NopeAppUITests/testDimLightSaysHoldItSteady` |
| Camera | dim light, steady hint off | default | left to right | dark | both | all | `NopeAppUITests/testSteadyHintOffNeverShowsTheHint` |
| Camera | dim light, steady hint shown | default | left to right | dark | both | all | `NopeAppUITests/testSteadyHintGivesWayToAstroAndDoesNotLinger` |
| Camera | drive strip scrolled to its last word (only on an iPhone whose strip scrolls) | default | left to right | dark | iPhone | all | `NopeAppUITests/testDriveStripFadesTowardHiddenWords` |
| Camera | drive strip scrolled to its last word (only on an iPhone whose strip scrolls) | default | right to left | dark | iPhone | all | `NopeAppUITests/testDriveStripFadesTowardHiddenWords` |
| Camera | exposure dial open at +0.3 | default | left to right | dark | both | all | `NopeAppUITests/testExposureCompensationInFullAuto` |
| Camera | Far Focus pill, manual controls on | default | left to right | dark | both | all | `NopeAppUITests/testFarFocusNeedsManualControlsAndShowsAPill` |
| Camera | Fast Shutter pill, low battery warning | default | left to right | dark | both | all | `NopeAppUITests/testStatusLineFormatLeadingPillsTrailing` |
| Camera | false color on, legend | default | left to right | Night Mode | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testFalseColorAndZebrasInNightMode` |
| Camera | false color on, legend | default | left to right | dark | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testFalseColor` |
| Camera | false color on, legend under the picture | largest | left to right | dark | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testLegendUnderThePictureAtTheLargestTextSize` |
| Camera | front camera in use, one front camera (rear lenses, none selected; Switch Camera selected) | default | left to right | dark | both | all | `NopeAppUITests/testOneFrontCameraShowsTheRearLensButtons` |
| Camera | front camera in use, one front camera (rear lenses, none selected; Switch Camera selected), iPhone sideways | default | left to right | dark | iPhone | all | `NopeAppUITests/testOneFrontCameraShowsTheRearLensButtons` |
| Camera | front camera in use, one front camera (Switch Camera selected) | default | left to right | Night Mode | both | all | `NopeAppUITests/testSwitchCameraSelectedInNightMode` |
| Camera | front lens in use, two front views, only the uncropped one offered (rear lenses, none selected; Switch Camera selected) | default | left to right | dark | both | all | `NopeAppUITests/testTwoFrontDeviceOffersOneFrontView` |
| Camera | one rear lens in use, no lens group (no RAW) | default | left to right | dark | both | all | `NopeAppUITests/testOneRearLensShowsNoLensGroup` |
| Camera | one rear lens in use, no lens group (no RAW), iPhone sideways | default | left to right | dark | iPhone | all | `NopeAppUITests/testOneRearLensShowsNoLensGroup` |
| Camera | front camera in use, one rear lens (no lens group; Switch Camera selected) | default | left to right | dark | both | all | `NopeAppUITests/testOneRearLensShowsNoLensGroup` |
| Camera | one rear lens in use, no lens group (no RAW) | default | left to right | Night Mode | both | all | `NopeAppUITests/testOneRearLensInNightModeAndRightToLeft` |
| Camera | one rear lens in use, no lens group (no RAW) | default | right to left | dark | both | all | `NopeAppUITests/testOneRearLensInNightModeAndRightToLeft` |
| Camera | front camera in use during an interval series (Switch Camera selected and disabled, rear lenses disabled) | default | left to right | dark | both | all | `NopeAppUITests/testSwitchCameraKeepsItsLookOnTheFrontCameraDuringASeries` |
| Camera | inner front camera in use after a change of display, iPhone Duo cameras (simulated) | default | left to right | dark | both | all | `NopeAppUITests/testTheFrontCameraFollowsTheDisplay` |
| Camera | front lens in use, two front views, only the uncropped one offered (lens rows) | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testTwoFrontDeviceListsOneFrontLensAtTheLargestTextSize` |
| Camera | front lens in use, two front views, only the uncropped one offered (lens rows) | largest | left to right | dark | iPhone | all | `NopeAppUITests/testTwoFrontDeviceListsOneFrontLensAtTheLargestTextSize` |
| Camera | false color on, legend, manual controls with histogram | default | left to right | dark | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testLegendOppositeTheHistogramRightToLeft` |
| Camera | false color on, legend, manual controls with histogram | default | right to left | dark | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testLegendOppositeTheHistogramRightToLeft` |
| Camera | first start (starting the camera) | default | left to right | Night Mode | both | all | `NopeAppUITests/testFirstStartIsRedInNightMode` |
| Camera | first start (starting the camera) | largest | left to right | dark | both | all | `NopeAppUITests/testFirstStartAtTheLargestTextSizeAndRightToLeft` |
| Camera | first start (starting the camera), system set to dark | default | right to left | dark | both | all | `NopeAppUITests/testFirstStartAtTheLargestTextSizeAndRightToLeft` |
| Camera | first start (starting the camera), system set to light | default | left to right | dark | both | all | `NopeAppUITests/testFirstStartIsBlackWithTheMarkInTheLightAppearance` |
| Camera | Flash set to On from Q, Flash On pill | default | left to right | dark | both | all | `NopeAppUITests/testFlashMenuPillAndLensesWithoutALight` |
| Camera | focus and exposure locked (AE/AF), assistive technology on | default | left to right | Night Mode | both | all | `NopeAppUITests/testTheFocusSquareStaysWithAssistiveTechnology` |
| Camera | focus and exposure locked by touch and hold (AE/AF) | default | left to right | dark | iPhone | all | `NopeAppUITests/testTheFocusSquareAndLockFadeAfterATap` |
| Camera | focus and exposure locked, lock pill | default | left to right | dark | both | all | `NopeAppUITests/testTapToFocusLocksWithTheButtonAndUnlocksWithThePill` |
| Camera | focus bracket end card (frames not at planned focus) | default | left to right | dark | both | all | `NopeAppUITests/testFocusBracketEndCards` |
| Camera | focus bracket running | default | left to right | dark | both | all but contrast (test choice) | `NopeAppUITests/testFocusBracketRunsAndStops` |
| Camera | focus range dial, setting farthest focus | default | right to left | dark | both | all | `NopeAppUITests/testFocusBracketRightToLeft` |
| Camera | focus range dial, setting nearest focus | default | left to right | dark | both | all | `NopeAppUITests/testFocusRangeSetOnThePicture` |
| Camera | focus square with Lock after a tap, assistive technology on | default | left to right | Night Mode | both | all | `NopeAppUITests/testTheFocusSquareStaysWithAssistiveTechnology` |
| Camera | front camera, Bracket not offered | default | left to right | dark | both | all | `NopeAppUITests/testBracketNotOfferedOnALensWithout` |
| Camera | full auto | default | left to right | Night Mode | iPhone | all | `NopeAppUITests/testCameraRowsShareTheSpareHeight` |
| Camera | full auto | default | left to right | dark | iPhone | all | `NopeAppUITests/testCameraSpacingPortrait` |
| Camera | full auto | default | right to left | dark | iPhone | all | `NopeAppUITests/testCameraRowsShareTheSpareHeight` |
| Camera | full auto, column layout | default | left to right | Night Mode | iPad | all | `NopeAppUITests/testCameraColumnGivesTheShutterRoom` |
| Camera | full auto, column layout | default | left to right | dark | iPad | all | `NopeAppUITests/testCameraColumnGivesTheShutterRoom` |
| Camera | full auto, column layout | default | right to left | dark | iPad | all | `NopeAppUITests/testCameraColumnGivesTheShutterRoom` |
| Camera | full auto, column layout, landscape | default | left to right | Night Mode | iPad | all | `NopeAppUITests/testCameraColumnGivesTheShutterRoom` |
| Camera | full auto, column layout, landscape | default | left to right | dark | iPad | all | `NopeAppUITests/testCameraColumnGivesTheShutterRoom` |
| Camera | full auto, column layout, landscape | default | right to left | dark | iPad | all | `NopeAppUITests/testCameraColumnGivesTheShutterRoom` |
| Camera | grid 4 × 4 and level on from Q, Q closed | default | left to right | dark | both | all | `OverlayUITests/testGridAndLevelFromTheQuickControls` |
| Camera | grid and level on at launch, white viewfinder | default | left to right | dark | both | all | `OverlayUITests/testGridAndLevelFromTheQuickControls` |
| Camera | grid on | default | left to right | dark | both | all | `OverlayUITests/testGridOnlyAndLevelOnly` |
| Camera | guide invitation card | default | left to right | Night Mode | both | all | `NopeAppUITests/testGuideInNightModeIsAllRed` |
| Camera | guide invitation card | default | left to right | dark | both | all | `NopeAppUITests/testGuideCardShowsOnTheCameraWithoutBlockingTheShutter` |
| Camera | guide invitation card | default | right to left | dark | both | all | `NopeAppUITests/testGuideRightToLeft` |
| Camera | guide invitation card | largest | left to right | dark | both | all | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Camera | histogram, readout and false color on, the histogram moved by a drag (issue #259) | default | left to right | dark | both | all | `MoveOverlaysUITests/testDragMovesTheHistogram` |
| Camera | histogram, readout and false color on, the histogram at a stored place near the leading edge (issue #259) | default | right to left | dark | both | all | `MoveOverlaysUITests/testPlacesMirrorRightToLeft` |
| Camera | interrupted by another app or a call | default | left to right | dark | both | all | `NopeAppUITests/testInterruptionIsExplained` |
| Camera | interrupted by another app or a call | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testLargestTextSize` |
| Camera | interrupted by another app or a call | largest | left to right | dark | iPhone | all | `NopeAppUITests/testLargestTextSize` |
| Camera | Interval card, every 1 hour for 2 hours | default | left to right | dark | both | all | `NopeAppUITests/testIntervalStopAfterTimeSettings` |
| Camera | Interval card, interval too long, shutter disabled | default | left to right | dark | both | all | `NopeAppUITests/testIntervalStopAfterTimeSettings` |
| Camera | Interval idle card | default | left to right | Night Mode | both | all | `NopeAppUITests/testDriveCardsNightMode` |
| Camera | Interval idle card | default | left to right | dark | both | all | `NopeAppUITests/testIntervalCardOpensSettings` |
| Camera | Interval idle card | default | right to left | dark | both | all | `NopeAppUITests/testDriveCardsRightToLeft` |
| Camera | Interval idle card | largest | left to right | dark | both | all | `NopeAppUITests/testDriveCardsAtTheLargestTextSize` |
| Camera | Interval running in full auto, brightened | default | left to right | dark | both | all | `NopeAppUITests/testIntervalShootingFromTheDriveMenuInFullAuto` |
| Camera | Interval running, next photo countdown and Stop | default | left to right | Night Mode | both | all | `NopeAppUITests/testDriveCardsNightMode` |
| Camera | Interval running, next photo countdown and Stop | default | left to right | dark | both | all | `NopeAppUITests/testIntervalCardRunsAndStops` |
| Camera | Interval running, next photo countdown and Stop | default | right to left | dark | both | all | `NopeAppUITests/testDriveCardsRightToLeft` |
| Camera | Interval running, screen dimmed (Brighten Screen cover) | default | left to right | dark | both | all | `NopeAppUITests/testIntervalCardRunsAndStops` |
| Camera | Interval selected in the drive strip (no RAW lens) | default | left to right | dark | both | all | `NopeAppUITests/testDriveStripSelectsEachMode` |
| Camera | interval series running with a start delay, after the first photo | default | left to right | dark | both | all | `NopeAppUITests/testIntervalStartDelayCountsDownBeforeTheFirstPhoto` |
| Camera | interval series running, lens controls disabled | default | left to right | Night Mode | both | all | `NopeAppUITests/testLensControlsAreDisabledDuringAnIntervalSeries` |
| Camera | interval series running, lens controls disabled | default | left to right | dark | both | all | `NopeAppUITests/testLensControlsAreDisabledDuringAnIntervalSeries` |
| Camera | interval series running, lens controls disabled | default | right to left | dark | both | all | `NopeAppUITests/testLensControlsAreDisabledDuringAnIntervalSeries` |
| Camera | interval series running, lens controls disabled | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testLensRowsAreDisabledDuringAnIntervalSeriesAtTheLargestTextSize` |
| Camera | interval series running, lens controls disabled | largest | left to right | dark | iPhone | all | `NopeAppUITests/testLensRowsAreDisabledDuringAnIntervalSeriesAtTheLargestTextSize` |
| Camera | interval series running, running card (the switch set aside on iPad, its words disabled on iPhone) | default | left to right | dark | both | all | `NopeAppUITests/testModeCardSharesTheSwitchsEdges` |
| Camera | interval series running, running card with a full-width Stop | largest | left to right | dark | both | all | `NopeAppUITests/testRunningCardAtTheLargestTextSize` |
| Camera | interval series running, running card with Stop, waiting for the next photo | default | left to right | dark | both | all | `NopeAppUITests/testStopIsTheSameAndStopsEveryMode` |
| Camera | interval series running, running card, sideways | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testRunningCardSideways` |
| Camera | landscape left | default | left to right | dark | both | all | `NopeAppUITests/testLandscapeKeepsTheLayoutAndTurnsTheIcons` |
| Camera | landscape left | largest | left to right | dark | both | all | `NopeAppUITests/testLandscapeAtTheLargestTextSize` |
| Camera | landscape left, manual controls | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testCameraShellSideways` |
| Camera | landscape left, manual controls on (spacing) | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testCameraSpacingSideways` |
| Camera | landscape right | default | left to right | dark | both | all | `NopeAppUITests/testLandscapeKeepsTheLayoutAndTurnsTheIcons` |
| Camera | landscape right, manual controls | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testCameraShellSideways` |
| Camera | landscape right, manual controls on (spacing) | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testCameraSpacingSideways` |
| Camera | landscape right, signing on, photo saved, Telephoto without RAW | default | left to right | dark | both | all | `NopeAppUITests/testLandscapeKeepsTheLayoutAndTurnsTheIcons` |
| Camera | landscape, Bracket chosen | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testBracketSideways` |
| Camera | landscape, Burst chosen | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testBurstSideways` |
| Camera | landscape, Fast Shutter pill, no RAW | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testStatusOnThePictureSideways` |
| Camera | landscape, Interval chosen, no RAW | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testDriveCardsSideways` |
| Camera | landscape, manual control ISO chosen | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testManualControlsSideways` |
| Camera | last photo not saved (details check failed), no preview, message shown | default | left to right | dark | both | all | `NopeAppUITests/testAMetadataFailureKeepsNoPreview` |
| Camera | last photo not saved, message shown | default | left to right | Night Mode | both | all | `NopeAppUITests/testTheNotSavedSpotInNightModeIsAllRed` |
| Camera | last photo not saved, message shown | default | left to right | dark | both | all | `NopeAppUITests/testAFailedSaveIsMarkedUntilTheMessageIsDismissed` |
| Camera | last photo saved | default | left to right | dark | both | all | `NopeAppUITests/testTheSpotSaysSavedOnlyAfterTheSave` |
| Camera | last photo saving | default | left to right | Night Mode | both | all | `NopeAppUITests/testTheSavingSpotInNightModeIsAllRed` |
| Camera | last photo saving | default | left to right | dark | both | all | `NopeAppUITests/testTheSpotSaysSavedOnlyAfterTheSave` |
| Camera | last photo saving | default | right to left | dark | both | all | `NopeAppUITests/testTheSavingSpotRightToLeft` |
| Camera | last photo saving | largest | left to right | dark | both | all | `NopeAppUITests/testTheSavingSpotAtTheLargestTextSize` |
| Camera | lens pinch label shown (Telephoto) | default | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testPinchLabelPassesAccessibilityAudits` |
| Camera | lens pinch label shown (Telephoto) | default | left to right | Night Mode | iPhone | all | `NopeAppUITests/testPinchLabelPassesAccessibilityAudits` |
| Camera | lens pinch label shown (Telephoto) | default | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPinchLabelPassesAccessibilityAudits` |
| Camera | lens pinch label shown (Telephoto) | default | left to right | dark | iPhone | all | `NopeAppUITests/testPinchLabelPassesAccessibilityAudits` |
| Camera | lens pinch label shown (Telephoto) | default | right to left | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPinchLabelPassesAccessibilityAudits` |
| Camera | lens pinch label shown (Telephoto) | default | right to left | dark | iPhone | all | `NopeAppUITests/testPinchLabelPassesAccessibilityAudits` |
| Camera | lens without RAW selected (lens rows) | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testLensWithoutRAWAtTheLargestTextSize` |
| Camera | lens without RAW selected (lens rows) | largest | left to right | dark | iPhone | all | `NopeAppUITests/testLensWithoutRAWAtTheLargestTextSize` |
| Camera | lens without RAW selected (lens buttons) | default | left to right | dark | both | all | `NopeAppUITests/testLensWithoutRAWUprightAndSideways` |
| Camera | lens without RAW selected (lens buttons) | XXXL | left to right | dark | both | all | `NopeAppUITests/testLensWithoutRAWAtTheLargestButtonTextSize` |
| Camera | lens without RAW selected (lens buttons), iPhone sideways | default | left to right | dark | iPhone | all | `NopeAppUITests/testLensWithoutRAWUprightAndSideways` |
| Camera | lens without RAW selected (lens buttons), iPhone sideways | XXXL | left to right | dark | iPhone | all | `NopeAppUITests/testLensWithoutRAWAtTheLargestButtonTextSize` |
| Camera | lens row with the slide outline on its first lens (simulated) | default | left to right | dark | both | all | `NopeAppUITests/testTheSlideOutlinePassesTheAudit` |
| Camera | mode row with the slide outline on its third mode (simulated) | default | left to right | dark | both | all | `NopeAppUITests/testTheSlideOutlinePassesTheAudit` |
| Camera | level on | default | left to right | dark | both | all | `OverlayUITests/testGridOnlyAndLevelOnly` |
| Camera | level shown, level | default | left to right | dark | both | all | `NopeAppUITests/testLevelBecomesLevel` |
| Camera | level shown, pointing down, not level | default | left to right | dark | both | all | `NopeAppUITests/testFlatLevelBecomesLevel` |
| Camera | level shown, pointing straight down, level | default | left to right | dark | both | all | `NopeAppUITests/testFlatLevelBecomesLevel` |
| Camera | level shown, pointing straight up, level | default | left to right | dark | both | all | `NopeAppUITests/testUpLevelBecomesLevel` |
| Camera | level shown, pointing straight up, level, red viewfinder | default | left to right | Night Mode | both | all | `NopeAppUITests/testUpLevelIsRedInNightMode` |
| Camera | level shown, pointing up, not level | default | left to right | dark | both | all | `NopeAppUITests/testUpLevelBecomesLevel` |
| Camera | level shown, tilted 5° clockwise | default | left to right | dark | both | all | `NopeAppUITests/testLevelBecomesLevel` |
| Camera | Light on at 25%, Q closed | default | left to right | dark | both | all | `NopeAppUITests/testLightStaysOnWhileTakingPhotosAndTurnsOffFromItsPill` |
| Camera | Light Unavailable warning (light refused) | default | left to right | dark | both | all | `NopeAppUITests/testRefusedLightIsExplainedAndCanBeCleared` |
| Camera | Location On warning | default | left to right | dark | both | all | `NopeAppUITests/testLocationAsksThenShowsAPersistentWarning` |
| Camera | Location On warning | default | right to left | dark | both | all | `NopeAppUITests/testLocationWarningInRightToLeftLayout` |
| Camera | Lock Screen camera | default | left to right | White | both | all | `NopeAppUITests/testLockScreenCameraTakesTheTheme` |
| Camera | Lock Screen camera, after leaving Astro | default | left to right | dark | both | all | `NopeAppUITests/testOnlyTheAppForgetsThatAstroTurnedNightModeOn` |
| Camera | magnifier on | default | left to right | Night Mode | both | all | `NopeAppUITests/testMagnifierEnlargesTheNaturalAndTheRedNightViewfinder` |
| Camera | magnifier on, red viewfinder | default | left to right | Night Mode | both | all | `NopeAppUITests/testMagnifierEnlargesTheNaturalAndTheRedNightViewfinder` |
| Camera | manual controls list | largest | left to right | dark | both | all (elements past the window edge left out) | `NopeAppUITests/testManualControlsListAtTheLargestTextSize` |
| Camera | Manual Controls list with the Meter row (manual ISO) | largest | left to right | dark | both | all | `NopeAppUITests/testLightMeterAtTheLargestTextSize` |
| Camera | manual controls off | default | left to right | dark | both | all | `NopeAppUITests/testManualControlsAreHiddenByDefault` |
| Camera | manual controls on | default | left to right | dark | both | all | `NopeAppUITests/testCameraShellOnTheSmallestScreen` |
| Camera | manual controls on, ISO set by hand, shutter dial open, black scene (issue #250) | default | left to right | dark | both | all | `NopeAppUITests/testOverlaysOverABlackScene` |
| Camera | manual controls on, ISO set by hand, shutter dial open, black scene (issue #250) | default | left to right | Hot Pink | both | all | `NopeAppUITests/testOverlaysInThemesOverTheirWorstScenes` |
| Camera | manual controls on, ISO set by hand, shutter dial open, black scene (issue #250) | default | left to right | White | both | all | `NopeAppUITests/testOverlaysInThemesOverTheirWorstScenes` |
| Camera | manual controls on, ISO set by hand, shutter dial open, white scene (issue #250) | default | left to right | Blue | both | all | `NopeAppUITests/testOverlaysInThemesOverTheirWorstScenes` |
| Camera | manual controls on, ISO set by hand, shutter dial open, white scene (issue #250) | default | left to right | dark | both | all | `NopeAppUITests/testOverlaysOverAWhiteScene` |
| Camera | manual controls on, ISO set by hand, shutter dial open, white scene (issue #250) | default | left to right | Night Mode | both | all | `NopeAppUITests/testOverlaysAreSolidInNightMode` |
| Camera | manual controls on, ISO set by hand, shutter dial open, white scene (issue #250) | default | left to right | Purple and Yellow | both | all | `NopeAppUITests/testOverlaysInThemesOverTheirWorstScenes` |
| Camera | manual controls on | default | left to right | dark | iPhone | all | `NopeAppUITests/testCameraRowsShareTheSpareHeight` |
| Camera | manual controls on | default | right to left | dark | both | all | `NopeAppUITests/testManualControlsRightToLeft` |
| Camera | manual controls on | largest | left to right | dark | both | all but contrast (checked separately) | `NopeAppUITests/testCameraShellAtTheLargestTextSize` |
| Camera | manual controls on | largest | left to right | dark | both | contrast only (elements under the pinned top or off screen skipped) | `NopeAppUITests/testCameraShellAtTheLargestTextSize` |
| Camera | manual controls on (turned off and on again) | default | left to right | dark | both | all | `NopeAppUITests/testManualControlsButtonInManual` |
| Camera | manual controls on after Exposure +0.3 in full auto, every readout Auto | default | left to right | dark | both | all | `NopeAppUITests/testManualControlsStartOnAuto` |
| Camera | Manual Controls on, 1 s shutter, steady hint gone | default | left to right | dark | both | all | `NopeAppUITests/testTheSteadyHintLeavesWithManualControls` |
| Camera | manual controls on, after All Auto | default | left to right | dark | both | all | `NopeAppUITests/testControlGridPanelAndAllAuto` |
| Camera | manual controls on, column layout | default | left to right | dark | iPad | all | `NopeAppUITests/testCameraSpacingOnIPad` |
| Camera | manual controls on, column layout, landscape | default | left to right | dark | iPad | all | `NopeAppUITests/testCameraSpacingOnIPad` |
| Camera | manual controls on, exposure and focus lock pill | default | left to right | dark | both | all | `NopeAppUITests/testStatePillsChangeOrReset` |
| Camera | manual controls on, Interval running, brightened, photo saved | default | left to right | dark | both | all | `NopeAppUITests/testIntervalShootingShowsProgressAndStops` |
| Camera | manual controls on, Interval running, screen dimmed | default | left to right | dark | both | all | `NopeAppUITests/testIntervalShootingShowsProgressAndStops` |
| Camera | manual controls on, ISO and shutter manual, exposure compensation dial unavailable | default | left to right | dark | both | all | `NopeAppUITests/testExposureModesAndFixedAperture` |
| Camera | manual controls on, ISO dial open, ISO manual | default | left to right | dark | both | all | `NopeAppUITests/testControlGridPanelAndAllAuto` |
| Camera | Manual Controls on, manual ISO, meter scale shown | default | left to right | Night Mode | both | all | `NopeAppUITests/testMeterScaleIsNotMirroredAndNightMode` |
| Camera | Manual Controls on, manual ISO, meter scale shown | default | left to right | dark | both | all | `NopeAppUITests/testMeterScaleShowsOnlyWithAManualShutterOrISO` |
| Camera | Manual Controls on, manual ISO, meter scale shown | default | right to left | dark | both | all | `NopeAppUITests/testMeterScaleIsNotMirroredAndNightMode` |
| Camera | manual controls on, scrolling layout | largest | left to right | dark | both | all but contrast (test choice) | `NopeAppUITests/testCameraSpacingAtTheLargestTextSize` |
| Camera | manual controls on, signing on, Bracket, bracket saved | default | left to right | dark | both | all | `NopeAppUITests/testManualToolsHasNoBracketing` |
| Camera | manual controls on, Timer selected | default | left to right | Night Mode | both | all | `NopeAppUITests/testCameraShellNightMode` |
| Camera | manual controls on, Ultra Wide, aperture dial fixed | default | left to right | dark | both | all | `NopeAppUITests/testExposureModesAndFixedAperture` |
| Camera | manual controls readout list | largest | left to right | dark | both | all | `NopeAppUITests/testManualReadoutListAtTheLargestTextSize` |
| Camera | manual controls readout row | default | left to right | dark | both | all | `NopeAppUITests/testManualReadoutRow` |
| Camera | manual controls readout row, slid to its end | default | left to right | dark | both | all | `NopeAppUITests/testTheRowSlidesToAnOpenedControl` |
| Camera | manual controls readout list, light stepping | largest | left to right | dark | both | all | `NopeAppUITests/testReadoutListAtTheLargestTextSizeInChangingLight` |
| Camera | manual controls readout row in landscape, light stepping | default | left to right | dark | iPad | all | `NopeAppUITests/testReadoutWidthsHoldSidewaysOrInLandscape` |
| Camera | manual controls readout row sideways, light stepping | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testReadoutWidthsHoldSidewaysOrInLandscape` |
| Camera | manual controls readout row, ISO set manually, light stepping | default | left to right | dark | both | all | `NopeAppUITests/testReadoutWidthsHoldWhenAControlMovesAndTheLensChanges` |
| Camera | manual controls readout row, light stepping | default | left to right | Night Mode | both | all | `NopeAppUITests/testReadoutWidthsHoldInNightMode` |
| Camera | manual controls readout row, light stepping | default | left to right | dark | both | all | `NopeAppUITests/testReadoutWidthsHoldInChangingLight` |
| Camera | manual controls readout row, ultra wide lens, light stepping | default | left to right | dark | both | all | `NopeAppUITests/testReadoutWidthsHoldWhenAControlMovesAndTheLensChanges` |
| Camera | manual controls with histogram, live readout and focus peaking | default | left to right | dark | both | all | `OverlayUITests/testHistogramAndReadoutShowWithTheManualControls` |
| Camera | photos saved to a drive | default | left to right | dark | both | all | `NopeAppUITests/testPhotosAreSavedToADrive` |
| Camera | waveform on, Brightness style | default | left to right | dark | both | all | `OverlayUITests/testWaveformAndVectorscopeShow` |
| Camera | waveform on, RGB style | default | left to right | dark | both | all | `OverlayUITests/testWaveformAndVectorscopeShow` |
| Camera | vectorscope on | default | left to right | dark | both | all | `OverlayUITests/testWaveformAndVectorscopeShow` |
| Camera | manual controls with histogram, live readout and focus peaking | default | right to left | dark | both | all | `OverlayUITests/testLiveAidsAtTheLargestTextSizeAndRightToLeft` |
| Camera | manual controls with histogram, live readout and focus peaking | largest | left to right | dark | both | all | `OverlayUITests/testLiveAidsAtTheLargestTextSizeAndRightToLeft` |
| Camera | manual controls, Aperture dial open | default | left to right | dark | both | all (f-number element description findings ignored) | `NopeAppUITests/testManualDialForEachControl` |
| Camera | manual controls, Focus dial open | default | left to right | dark | both | all | `NopeAppUITests/testManualDialForEachControl` |
| Camera | manual controls, ISO dial open | default | left to right | dark | both | all | `NopeAppUITests/testManualDialForEachControl` |
| Camera | manual controls, ISO dial open | default | right to left | dark | both | all | `NopeAppUITests/testManualControlsDialRightToLeft` |
| Camera | manual controls, ISO dial open, ISO set manually | default | left to right | Night Mode | both | all | `NopeAppUITests/testManualControlsNightMode` |
| Camera | manual controls, Shutter dial open | default | left to right | dark | both | all | `NopeAppUITests/testManualDialForEachControl` |
| Camera | manual controls, Ultra Wide, fixed aperture | default | left to right | dark | both | all | `NopeAppUITests/testManualFixedAperture` |
| Camera | manual controls, only ISO, shutter and white balance shown | default | left to right | dark | both | all | `NopeAppUITests/testTheRowWithThreeManualControls` |
| Camera | controls hidden, histogram, readout, grid and level kept in Photo | default | left to right | dark | both | all | `NopeAppUITests/testToolsKeptInPhotoStayWithTheControlsHidden` |
| Camera | controls hidden, histogram, sound meter and format line kept in Video | default | left to right | dark | both | all | `NopeAppUITests/testToolsKeptInVideoStayWithTheControlsHidden` |
| Settings | All Photo Settings, When controls are hidden | default | left to right | dark | both | all but contrast on iPad (the popover's rule) | `NopeAppUITests/testTheKeepSwitchesInSettings` |
| Settings | Video, When controls are hidden | default | left to right | dark | both | all but contrast on iPad (the popover's rule) | `NopeAppUITests/testTheKeepSwitchesInSettings` |
| Camera | manual controls, the control under the fade slid into view | default | left to right | Night Mode | iPhone | all | `NopeAppUITests/testAControlSlidOutOfTheFadeIsAudited` |
| Camera | manual controls, the control under the fade slid into view | default | left to right | dark | iPhone | all | `NopeAppUITests/testAControlSlidOutOfTheFadeIsAudited` |
| Camera | manual controls, White Balance dial open | default | left to right | Night Mode | both | all | `NopeAppUITests/testManualControlsNightMode` |
| Camera | manual controls, White Balance dial open | default | left to right | dark | both | all | `NopeAppUITests/testManualDialForEachControl` |
| Camera | manual controls sideways, White Balance presets open | default | left to right | dark | iPhone | all but turned text (sideways: quarter-turned text measured unturned) | `NopeAppUITests/testWhiteBalancePresetsReadUprightSideways` |
| Camera | manual controls, White Balance dial, gray card box shown | default | left to right | dark | both | all | `NopeAppUITests/testWhiteBalanceIsMeasuredFromAGrayCard` |
| Camera | manual controls, White Balance dial, measured from a gray card | default | left to right | dark | both | all | `NopeAppUITests/testWhiteBalanceIsMeasuredFromAGrayCard` |
| Camera | manual-capable camera, manual controls off | default | right to left | dark | both | all | `NopeAppUITests/testCameraShellRightToLeft` |
| Camera | metadata check failed, nothing saved | default | left to right | dark | both | all | `NopeAppUITests/testMetadataRejectionSavesNothingAndSaysSo` |
| Camera | metadata check failed, nothing saved | largest | left to right | dark | both | all | `NopeAppUITests/testSaveStatesAtTheLargestTextSize` |
| Camera | Night Mode status (time only, battery unknown) | default | right to left | Night Mode | both | all | `NopeAppUITests/testNightStatusRightToLeft` |
| Camera | Night Mode status (time, battery 5 percent), low battery warning | default | left to right | Night Mode | both | all | `NopeAppUITests/testNightModeShowsItsOwnTimeAndBattery` |
| Camera | Night Mode status (time, battery 80 percent, charging) | largest | left to right | Night Mode | both | all | `NopeAppUITests/testNightStatusAtTheLargestTextSize` |
| Camera | Night Mode turned on from Q, white picture | default | left to right | Night Mode | both | all | `NopeAppUITests/testNightModeFromTheTrayIsRedOnBlack` |
| Camera | no RAW on any lens, HEIF fallback | default | left to right | dark | both | all | `NopeAppUITests/testDeviceWithoutRAWShowsTheFallbackChip` |
| Camera | no RAW on any lens, HEIF fallback, landscape left | default | left to right | dark | both | all | `NopeAppUITests/testDeviceWithoutRAWShowsTheFallbackChip` |
| Camera | no RAW, fallback chip | largest | left to right | dark | both | all (elements past the window edge left out) | `NopeAppUITests/testDeviceWithoutRAWAtTheLargestTextSize` |
| Camera | no picture style turned on, hint shown after a sideways swipe | default | left to right | dark | both | all | `NopeAppUITests/testSidewaysSwipeWithNoStylesShowsTheHint` |
| Camera | Not Signed chip after a photo (signing failed) | default | left to right | dark | both | all | `NopeAppUITests/testNotSignedOnlyWhenSigningFailed` |
| Camera | Not Signed warning after a photo, Light on | default | left to right | Night Mode | both | all | `NopeAppUITests/testNightModeCameraWithPhotoWarningAndLight` |
| Camera | one shooting mode (Single) in the row | default | left to right | dark | both | all | `NopeAppUITests/testShootingModesRowWithOneAndThreeModes` |
| Camera | paused for multitasking | default | left to right | dark | both | all | `NopeAppUITests/testMultitaskingPauseIsExplained` |
| Camera | paused to cool down | default | left to right | dark | both | all | `NopeAppUITests/testHeatPauseIsExplained` |
| Camera | photo not taken banner | default | left to right | dark | both | all | `NopeAppUITests/testFailureBannerOnThePicture` |
| Camera | photo not taken banner | largest | left to right | dark | both | all (elements past the window edge left out) | `NopeAppUITests/testFailureBannerOnThePicture` |
| Camera | photo saving, no preview (neutral tile) | default | left to right | dark | both | all | `NopeAppUITests/testASinglePhotoWithoutAPreviewShowsTheNeutralTile` |
| Camera | Photos access denied banner, Open Settings wrapped | largest | left to right | dark | iPhone | all | `NopeAppUITests/testPhotosAccessDeniedAtTheLargestTextSize` |
| Camera | Photos access denied banner, Open Settings wrapped | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPhotosAccessDeniedAtTheLargestTextSize` |
| Camera | Photos access denied, nothing saved | default | left to right | dark | both | all | `NopeAppUITests/testPhotosAccessDeniedIsExplained` |
| Camera | Photos couldn't be opened message, before the first photo | default | left to right | dark | both | all | `NopeAppUITests/testPhotosCouldNotBeOpenedInTheViewerAndOnTheCamera` |
| Camera | Photos couldn't be opened message, after a tap on Last Photo with Last Photo Opens set to Photos | default | left to right | dark | both | all | `NopeAppUITests/testLastPhotoOpensPhotosOnANewInstall` |
| Camera | Photos couldn't be opened message, after a tap on Last Photo with Last Photo Opens set to Photos | largest | left to right | dark | both | all | `NopeAppUITests/testLastPhotoOpensAtTheLargestTextSize` |
| Camera | processed HEIF lens (no RAW), processed marker hidden | default | left to right | dark | both | all | `NopeAppUITests/testProcessedMarkerSwitchHidesOnlyTheMarker` |
| Camera | processed HEIF lens (no RAW), processed marker shown | default | left to right | Night Mode | both | all | `NopeAppUITests/testProcessedMarkerAndNoteInNightMode` |
| Camera | processed HEIF lens (no RAW), processed marker shown | default | right to left | dark | both | all | `NopeAppUITests/testProcessedMarkerAndNoteRightToLeft` |
| Camera | processed HEIF lens (no RAW), processed marker shown | largest | left to right | dark | both | all (findings on elements outside the window skipped) | `NopeAppUITests/testProcessedMarkerAndNoteAtTheLargestTextSize` |
| Camera | processed marker (lens without RAW) | default | left to right | dark | both | all | `NopeAppUITests/testProcessedMarkerAndNote` |
| Camera | processed marker (lens without RAW) | largest | left to right | dark | both | all (elements past the window edge left out) | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Camera | processed marker (lens without RAW), controls hidden | default | left to right | dark | both | all | `NopeAppUITests/testProcessedMarkerAndNote` |
| Camera | processed marker (lens without RAW), Fast Shutter pill | default | left to right | Night Mode | both | all | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Camera | processed marker (lens without RAW), Fast Shutter pill | default | right to left | dark | both | all | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Camera | processed marker off, controls hidden | default | left to right | dark | both | all | `NopeAppUITests/testProcessedMarkerSwitch` |
| Camera | processed marker off, No RAW named | default | left to right | dark | both | all | `NopeAppUITests/testProcessedMarkerSwitch` |
| Camera | processed marker, Fast Shutter pill, low battery warning | default | left to right | Night Mode | iPad | all | `NopeAppUITests/testStatusOnThePictureInTheColumn` |
| Camera | processed marker, Fast Shutter pill, low battery warning | default | left to right | dark | iPad | all | `NopeAppUITests/testStatusOnThePictureInTheColumn` |
| Camera | processed marker, Fast Shutter pill, low battery warning | default | right to left | dark | iPad | all | `NopeAppUITests/testStatusOnThePictureInTheColumn` |
| Camera | screen dimmed, Brighten Screen cover | default | left to right | Night Mode | both | all | `NopeAppUITests/testKeepScreenOnInNightMode` |
| Camera | screen dimmed, Brighten Screen cover | default | left to right | dark | both | all | `NopeAppUITests/testKeepScreenOnDimsAndBrightens` |
| Camera | self-timer counting down | default | left to right | dark | both | all | `NopeAppUITests/testSelfTimerCountsDownAndCanBeCancelled` |
| Camera | self-timer counting down | default | right to left | dark | both | all | `NopeAppUITests/testSelfTimerAtTheLargestTextSizeAndRightToLeft` |
| Camera | self-timer counting down | largest | left to right | dark | both | all | `NopeAppUITests/testSelfTimerAtTheLargestTextSizeAndRightToLeft` |
| Camera | self-timer counting down (10 s) | default | left to right | dark | both | all | `NopeAppUITests/testTimerCardCountsDown` |
| Camera | self-timer counting down (10 s) | largest | left to right | dark | both | all | `NopeAppUITests/testDriveCardsAtTheLargestTextSize` |
| Camera | self-timer counting down (10 seconds) | default | left to right | dark | both | all | `NopeAppUITests/testTimerDelayMenu` |
| Camera | self-timer counting down (60 s, from a shortcut), lens controls disabled | default | left to right | dark | both | all | `NopeAppUITests/testLensControlsAreDisabledInPlaceDuringTheCountdown` |
| Camera | self-timer counting down, subject too close, close-up switch disabled | default | left to right | dark | both | all | `NopeAppUITests/testTheCloseUpSwitchIsDisabledDuringTheCountdown` |
| Camera | signing off, photo saved | default | left to right | dark | both | all | `NopeAppUITests/testSigningOffIsStatedAfterEachPhotoWithoutAWarning` |
| Camera | signing on, before a photo | largest | left to right | Night Mode | both | all | `NopeAppUITests/testNightModeCameraWithPhotoWarningAndLight` |
| Camera | signing on, photo saved | default | left to right | dark | both | all | `NopeAppUITests/testPermissionCaptureAndFallbackPassAccessibilityAudits` |
| Camera | signing on, photo saved, Telephoto without RAW | default | left to right | dark | both | all | `NopeAppUITests/testPermissionCaptureAndFallbackPassAccessibilityAudits` |
| Camera | signing on, signed file failed the check, saved unsigned | default | left to right | dark | both | all | `NopeAppUITests/testSignedFileThatFailsTheCheckSavesUnsignedAndSaysSo` |
| Camera | signing on, signing failed, saved unsigned | default | left to right | dark | both | all | `NopeAppUITests/testSigningFailureSavesUnsignedAndSaysSo` |
| Camera | signing on, signing failed, saved unsigned | default | right to left | dark | both | all | `NopeAppUITests/testCameraRightToLeftWithAPhotoAndWarnings` |
| Camera | Single, after the Self-Timer and Burst sheets closed for a mode set elsewhere | default | left to right | dark | both | all | `NopeAppUITests/testOptionsSheetsCloseWhenTheModeChangesElsewhere` |
| Camera | Storage Full warning | default | left to right | dark | both | all | `NopeAppUITests/testStorageAndBatteryWarnings` |
| Camera | Storage Low warning | default | left to right | dark | both | all | `NopeAppUITests/testStorageAndBatteryWarnings` |
| Camera | Storage Low warning | default | right to left | dark | both | all | `NopeAppUITests/testWarningsAtTheLargestTextSizeAndRightToLeft` |
| Camera | Storage Low warning | largest | left to right | dark | both | all | `NopeAppUITests/testWarningsAtTheLargestTextSizeAndRightToLeft` |
| Camera | three pills and +1 more | default | left to right | Night Mode | both | all | `NopeAppUITests/testThreePillsAndMore` |
| Camera | three pills and +1 more | default | left to right | dark | both | all | `NopeAppUITests/testThreePillsAndMore` |
| Camera | three pills and +1 more | default | right to left | dark | both | all | `NopeAppUITests/testThreePillsAndMore` |
| Camera | three shooting modes in the row | default | left to right | dark | both | all | `NopeAppUITests/testShootingModesRowWithOneAndThreeModes` |
| Camera | timed interval series running | default | left to right | Night Mode | both | all | `NopeAppUITests/testIntervalTimeAtTheLargestTextSizeRightToLeftAndNightMode` |
| Camera | timed interval series running | default | left to right | dark | both | all | `NopeAppUITests/testIntervalTimeCardRunsAndStops` |
| Camera | timed interval series running | default | right to left | dark | both | all | `NopeAppUITests/testIntervalTimeAtTheLargestTextSizeRightToLeftAndNightMode` |
| Camera | timed interval series running | largest | left to right | dark | both | all but contrast (screen dims during a series) | `NopeAppUITests/testIntervalTimeAtTheLargestTextSizeRightToLeftAndNightMode` |
| Camera | Timer selected at launch after a relaunch on Timer, idle Timer card (10 seconds; issue #265) | default | left to right | dark | both | all | `NopeAppUITests/testTimerAndBurstAreRememberedAfterARelaunch` |
| Camera | Timer selected, idle Timer card | largest | left to right | dark | both | all | `NopeAppUITests/testModeOptionsAtTheLargestTextSize` |
| Camera | Timer selected, idle Timer card, black scene, ISO set by hand (issue #250) | default | left to right | dark | both | all | `NopeAppUITests/testOverlaysOverABlackScene` |
| Camera | Timer selected, idle Timer card, white scene (issue #250) | largest | left to right | dark | both | all | `NopeAppUITests/testOverlaysAtTheLargestTextSizeOverAWhiteScene` |
| Camera | Timer selected, idle Timer card, white scene, ISO set by hand (issue #250) | default | left to right | dark | both | all | `NopeAppUITests/testOverlaysOverAWhiteScene` |
| Camera | too close, Ultra Wide suggested | default | left to right | dark | both | all | `NopeAppUITests/testTooCloseSuggestsTheUltraWideAndNeverSwitchesByItself` |
| Camera | two photos not saved, one message shown | default | left to right | dark | both | all | `NopeAppUITests/testSeveralPhotosNotSavedAreReportedOnce` |
| Camera | two photos saved | default | left to right | dark | both | all | `NopeAppUITests/testTheNextPhotoIsTakenWhileTheLastSaves` |
| Camera | two photos saving, counted spot | default | left to right | Night Mode | both | all | `NopeAppUITests/testTheCountedSpotInNightModeIsAllRed` |
| Camera | two photos saving, counted spot | default | left to right | dark | both | all | `NopeAppUITests/testTheNextPhotoIsTakenWhileTheLastSaves` |
| Camera | two photos saving, counted spot | default | right to left | dark | both | all | `NopeAppUITests/testTheCountedSpotRightToLeft` |
| Camera | two photos saving, counted spot | largest | left to right | dark | both | all | `NopeAppUITests/testTheCountedSpotAtTheLargestTextSize` |
| Camera | watch burst countdown on the phone | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testAWatchBurstsDelayNamesTheBurstOnThePhone` |
| Camera | white picture, manual controls on, photo saved, ISO dial open | default | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testControlsOverWhiteAndYellowFrames` |
| Camera | white picture, manual controls on, photo saved, ISO dial open | default | left to right | dark | iPhone | all | `NopeAppUITests/testControlsOverWhiteAndYellowFrames` |
| Camera | yellow picture, manual controls on, photo saved, ISO dial open | default | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testControlsOverWhiteAndYellowFrames` |
| Camera | yellow picture, manual controls on, photo saved, ISO dial open | default | left to right | dark | iPhone | all | `NopeAppUITests/testControlsOverWhiteAndYellowFrames` |
| Camera | Astro card after a run that took all its frames | default | left to right | Night Mode | both | all | `NopeAppUITests/testTheAstroCardSaysWhenTheFramesFinished` |
| Camera | Astro card after a run the low battery stopped | default | left to right | Night Mode | both | all | `NopeAppUITests/testTheAstroCardSaysWhyTheFramesStopped` |
| Camera | zebras and false color on, false color drawn | default | left to right | dark | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testBothOnDrawFalseColorOnly` |
| Camera | zebras on at 70% | default | left to right | dark | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testEachZebraLevel` |
| Camera | zebras on at Clipping | default | left to right | Night Mode | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testFalseColorAndZebrasInNightMode` |
| Camera | zebras on at Clipping | default | left to right | dark | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testZebrasAtClipping` |
| Camera | zebras on at Clipping, line under the picture | largest | left to right | dark | both | all (iPad: the format status's contrast measured on its capsule) | `ExposureAidsUITests/testLegendUnderThePictureAtTheLargestTextSize` |
| Camera | Video, flicker hint | default | left to right | dark | both | all | `NopeAppUITests/testClosingTheFlickerHint` |
| Camera | Video, too bright hint | default | left to right | dark | both | all | `NopeAppUITests/testClosingTheTooBrightHint` |
| Camera | Video, controls locked | default | left to right | dark | both | all | `NopeAppUITests/testLockedControlsDoNothingUntilThePillIsHeld` |
| Camera | Video, controls locked, recording | default | left to right | dark | both | all | `NopeAppUITests/testLockedControlsDoNothingUntilThePillIsHeld` |
| Camera | controls locked | largest | left to right | dark | both | all | `NopeAppUITests/testTheControlsLockAtTheLargestTextSize` |
| Camera | Video, ready to record | default | left to right | dark | both | all | `NopeAppUITests/testVideoRecordsAndReturnsToPhoto` |
| Camera | Video, recording, with the photo button | default | left to right | dark | both | all | `NopeAppUITests/testVideoRecordsAndReturnsToPhoto` |
| Camera | Video, ready to record, a 16:9 picture as wide as the screen, with the manual controls | default | left to right | dark | iPhone | all | `NopeAppUITests/testAWideVideoIsAsWideAsTheScreen` |
| Camera | Video, a recording paused | default | left to right | dark | both | all | `NopeAppUITests/testARecordingPausesAndGoesOn` |
| Camera | Video, a recording paused | largest | left to right | dark | both | all | `NopeAppUITests/testARecordingPausesAndGoesOn` |
| Camera | Video, asking whether to keep a video that holds a detail | default | left to right | dark | both | all | `NopeAppUITests/testAVideoThatHoldsADetailIsKeptOrDeleted` |
| Camera | Video, recording to a drive | default | left to right | dark | both | all | `NopeAppUITests/testVideoRecordsToADrive` |
| Camera | Video, a good take offered | default | left to right | dark | both | all | `NopeAppUITests/testAGoodTakeIsMarkedOnADrive` |
| Camera | Video, a recording in Last Photo | default | left to right | dark | both | all | `NopeAppUITests/testVideoInLastPhotoAndItsDetails` |
| Camera | Video, ready to record | largest | left to right | dark | both | all | `NopeAppUITests/testVideoAtTheLargestTextSize` |
| Camera | Video, Sound off, ready to record | default | left to right | dark | both | all | `NopeAppUITests/testVideoWithNoSoundPassesTheAudit` |
| Camera | Video, Sound off, recording | default | left to right | dark | both | all | `NopeAppUITests/testVideoWithNoSoundPassesTheAudit` |
| Camera | Video, manual controls, Shutter dial open at 180° | default | left to right | dark | both | all | `NopeAppUITests/testTheMatchingShutterInVideoPassesTheAudit` |
| Camera | Video, Time-lapse on, ready to record | default | left to right | dark | both | all | `NopeAppUITests/testTimeLapseOnTheCameraPassesTheAudit` |
| Camera | Video, Time-lapse on, recording | default | left to right | dark | both | all | `NopeAppUITests/testTimeLapseOnTheCameraPassesTheAudit` |
| Camera | Video, Time-lapse on, recording, the screen dimmed | default | left to right | dark | both | all | `NopeAppUITests/testTimeLapseOnTheCameraPassesTheAudit` |
| Camera | Video, a timer set, ready to record | default | left to right | dark | both | all | `NopeAppUITests/testTheTimerAndTheLowBatteryBannerPassTheAudit` |
| Camera | Video, the battery low, recording | default | left to right | dark | both | all | `NopeAppUITests/testTheTimerAndTheLowBatteryBannerPassTheAudit` |
| Camera | Video, ready to record | default | left to right | Night Mode | both | all | `NopeAppUITests/testVideoInNightModeAndRightToLeft` |
| Camera | Video, ready to record | default | right to left | dark | both | all | `NopeAppUITests/testVideoInNightModeAndRightToLeft` |
| Camera | Video, recording | largest | left to right | dark | both | all | `NopeAppUITests/testVideoAtTheLargestTextSize` |
| Camera | Video, recording | default | left to right | Night Mode | both | all | `NopeAppUITests/testVideoInNightModeAndRightToLeft` |
| Camera | Video, recording | default | right to left | dark | both | all | `NopeAppUITests/testVideoInNightModeAndRightToLeft` |
| Camera Access Is Off | default | default | left to right | dark | both | all | `NopeAppUITests/testDeniedAndUnavailableScreens` |
| Camera Access Is Off | default | default | right to left | dark | both | all | `NopeAppUITests/testDeniedAndUnavailableScreens` |
| Camera Access Is Off | default | largest | left to right | dark | both | all (elements past the window edge left out) | `NopeAppUITests/testDeniedAndUnavailableScreens` |
| Camera Access Is Off | default | largest | left to right | dark | both | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Comparison | Nothing to Compare (second photo failed), nope. photo saved | default | left to right | Night Mode | both | all | `NopeAppUITests/testFailedSecondPhotoIsExplainedAndNopesPhotoIsSaved` |
| Comparison | phone (iPad) picture only, zoomed in 2× | default | left to right | dark | both | all | `NopeAppUITests/testComparisonShotShowsBothPicturesAndTheirDetails` |
| Comparison | RAW-only photo, split view | default | left to right | dark | both | all | `NopeAppUITests/testComparisonOfARAWOnlyPhotoPassesTheAudit` |
| Comparison | split view | default | left to right | dark | both | all | `NopeAppUITests/testComparisonShotShowsBothPicturesAndTheirDetails` |
| Comparison | split view, on its side | default | left to right | dark | iPhone | all | `NopeAppUITests/testCompareSidewaysPutsTheControlsBesideThePictures` |
| Comparison | split view | default | right to left | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testCompareViewAtTheLargestTextSizeAndRightToLeft` |
| Comparison | split view | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testCompareViewAtTheLargestTextSizeAndRightToLeft` |
| Comparison › Details | default | default | left to right | dark | both | all | `NopeAppUITests/testComparisonShotShowsBothPicturesAndTheirDetails` |
| Comparison › Details | default | default | right to left | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testCompareViewAtTheLargestTextSizeAndRightToLeft` |
| Comparison › Details | default | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testCompareViewAtTheLargestTextSizeAndRightToLeft` |
| Comparison › Details | RAW-only photo | default | left to right | dark | both | all | `NopeAppUITests/testComparisonOfARAWOnlyPhotoPassesTheAudit` |
| Comparison › Details | scrolled to Show Value (ImageUniqueID hidden) | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testComparisonShotShowsBothPicturesAndTheirDetails` |
| First run | default | default | left to right | dark | both | all | `NopeAppUITests/testFirstRunHasContinueAtTheBottom` |
| First run | default | default | right to left | dark | both | all | `NopeAppUITests/testFirstRunAtTheLargestTextSizeAndRightToLeft` |
| First run | default | largest | left to right | dark | both | all (issues outside the window skipped) | `NopeAppUITests/testFirstRunAtTheLargestTextSizeAndRightToLeft` |
| First run | default | largest | left to right | dark | both | all (elements past the window edge left out) | `NopeAppUITests/testFirstRunLargestTextAndRightToLeft` |
| Format | opened from the format chip | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testFormatChipExplainsTheFormat` |
| Format | opened from the format chip | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testFormatChipExplainsTheFormat` |
| Format (format sheet) | lens with RAW, HEIF ticked | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testFormatSheetOpensSettings` |
| Format (format sheet) | lens with RAW, HEIF ticked | default | left to right | dark | iPhone | all but Dynamic Type (default size); contrast in a second audit | `NopeAppUITests/testFormatSheetOpensSettings` |
| Format (format sheet) | lens without RAW, processing note | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Format (format sheet) | lens without RAW, processing note | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size); contrast in a second audit | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Format (format sheet) | lens without RAW, processing note | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerAndNote` |
| Format (format sheet) | lens without RAW, processing note | default | left to right | dark | iPhone | all but Dynamic Type (default size); contrast in a second audit | `NopeAppUITests/testProcessedMarkerAndNote` |
| Format (format sheet) | lens without RAW, processing note | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Format (format sheet) | lens without RAW, processing note | default | right to left | dark | iPhone | all but Dynamic Type (default size); contrast in a second audit | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Format (format sheet) | lens without RAW, processing note | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Format (format sheet) | lens without RAW, processing note | largest | left to right | dark | iPhone | all (contrast in a second audit) | `NopeAppUITests/testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode` |
| Format (format sheet) | lens without RAW, scrolled to Choose Formats | default | left to right | dark | both | all but contrast, text clipped (after a scroll), Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerAndNote` |
| Format (format sheet) | processed HEIF lens (no RAW), Front, scrolled to the lens processing note | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerOpensTheLensProcessingNote` |
| Format (format sheet) | processed HEIF lens (no RAW), Front, scrolled to the lens processing note | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerOpensTheLensProcessingNote` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the lens processing note | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerAndNoteInNightMode` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the lens processing note | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerAndNoteInNightMode` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the lens processing note | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerOpensTheLensProcessingNote` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the lens processing note | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerOpensTheLensProcessingNote` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the lens processing note | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerAndNoteRightToLeft` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the lens processing note | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerAndNoteRightToLeft` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the lens processing note | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testProcessedMarkerAndNoteAtTheLargestTextSize` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the lens processing note | largest | left to right | dark | iPhone | all | `NopeAppUITests/testProcessedMarkerAndNoteAtTheLargestTextSize` |
| Format (format sheet) | processed HEIF lens (no RAW), Wide, scrolled to the note's last line | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testProcessedMarkerAndNoteAtTheLargestTextSize` |
| Format (format sheet) | telephoto without RAW, scrolled to Choose Formats | default | left to right | Night Mode | both | all but contrast, text clipped (after a scroll), Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to Choose Formats | default | left to right | dark | both | all but contrast, text clipped (after a scroll), Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to Choose Formats | default | right to left | dark | both | all but contrast, text clipped (after a scroll), Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to Choose Formats | largest | left to right | dark | iPad | all but contrast, text clipped (after a scroll), Dynamic Type (iPad) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to Choose Formats | largest | left to right | dark | iPhone | all but contrast, text clipped (after a scroll) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to its file and the footer | default | left to right | Night Mode | both | all but contrast, text clipped (after a scroll), Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to its file and the footer | default | left to right | dark | both | all but contrast, text clipped (after a scroll), Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to its file and the footer | default | right to left | dark | both | all but contrast, text clipped (after a scroll), Dynamic Type (default size) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to its file and the footer | largest | left to right | dark | iPad | all but contrast, text clipped (after a scroll), Dynamic Type (iPad) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Format (format sheet) | telephoto without RAW, scrolled to its file and the footer | largest | left to right | dark | iPhone | all but contrast, text clipped (after a scroll) | `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` |
| Guide | page 1 of 9, Take a photo | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 1 of 9, Take a photo, opened from Settings | default | left to right | dark | both | all | `NopeAppUITests/testGuideOpensFromSettingsAndNotFromAbout` |
| Guide | page 1 of 9, Take a photo | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 2 of 9, Photos as the camera took them | default | left to right | Night Mode | both | all | `NopeAppUITests/testGuideInNightModeIsAllRed` |
| Guide | page 2 of 9, Photos as the camera took them | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 2 of 9, Photos as the camera took them | default | right to left | dark | both | all | `NopeAppUITests/testGuideRightToLeft` |
| Guide | page 2 of 9, Photos as the camera took them | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 3 of 9, Private by design | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 3 of 9, Private by design | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 4 of 9, Lenses | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 4 of 9, Lenses | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 4 of 9, Lenses, two front views, only the uncropped one offered | default | left to right | dark | both | all | `NopeAppUITests/testQuickStartOffersNoFrontChoiceOnTwoFront` |
| Guide | page 5 of 9, Hide the Controls | default | left to right | Night Mode | both | all | `NopeAppUITests/testHideTheControlsPageInNightMode` |
| Guide | page 5 of 9, Hide the Controls | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 5 of 9, Hide the Controls | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 6 of 9, Auto and manual | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 6 of 9, Auto and manual | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 7 of 9, One photo or a series | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 7 of 9, One photo or a series | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 8 of 9, LUTs | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 8 of 9, LUTs | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 8 of 9, LUTs | default | right to left | Night Mode | both | all | `NopeAppUITests/testQuickStartLastPageInNightModeRightToLeft` |
| Guide | page 9 of 9, Q and Settings | default | left to right | dark | both | all | `NopeAppUITests/testGuideHasNinePagesAndOpenAnswersTheCard` |
| Guide | page 9 of 9, Q and Settings | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testGuideAtTheLargestTextSize` |
| Guide | page 9 of 9, Q and Settings | default | right to left | Night Mode | both | all | `NopeAppUITests/testQuickStartLastPageInNightModeRightToLeft` |
| Guide | page 8 of 10, Record a video, on a device with Video | default | left to right | dark | both | all | `NopeAppUITests/testQuickStartHasAPageAboutVideo` |
| Help | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpHomeShowsSearchTheGroupsAndTheAToZ` |
| Help | default | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpRightToLeft` |
| Help | default | largest | left to right | dark | both | all | `NopeAppUITests/testHelpAtTheLargestTextSize` |
| Help | from the Help menu's command, in Settings | default | left to right | dark | iPad | all | `NopeAppUITests/testCommandQuestionMarkOpensHelp` |
| Help | Help file can't be read | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpFileThatCantBeRead` |
| Help | pictures fixture file | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testHelpInNightModeIsAllRed` |
| Help | pictures fixture file | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testHelpInNightModeIsAllRed` |
| Help | scrolled to the A to Z, the guide and the foot | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testHelpHomeShowsSearchTheGroupsAndTheAToZ` |
| Help | searched for "raw" | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpSearchFindsTopicsAndSettings` |
| Help | searched for "raw" | largest | left to right | dark | both | all | `NopeAppUITests/testHelpSearchAtTheLargestTextSize` |
| Help | searched for "paired raw" | largest | left to right | dark | both | all | `NopeAppUITests/testHelpSearchAtTheLargestTextSize` |
| Help | searched for "raw", scrolled to the In Settings results | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testHelpSearchFindsTopicsAndSettings` |
| Help | searched for "zqxj", no results | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpSearchWithNoResult` |
| Help › A photo was not saved | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpReferenceAndProblemTopics` |
| Help › A photo was not saved | default | largest | left to right | dark | both | all | `NopeAppUITests/testHelpTopicsAtTheLargestTextSize` |
| Help › A to Z | default | default | left to right | Night Mode | iPad | all but (section index findings set aside), Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testHelpAToZAndTopicInNightMode` |
| Help › A to Z | default | default | left to right | Night Mode | iPhone | all but (section index findings set aside), Dynamic Type (test choice) | `NopeAppUITests/testHelpAToZAndTopicInNightMode` |
| Help › A to Z | default | default | left to right | dark | both | all (section index findings set aside) | `NopeAppUITests/testHelpAToZListsEveryEntryWithItsPlace` |
| Help › A to Z | default | default | right to left | dark | both | all (section index findings set aside) | `NopeAppUITests/testHelpRightToLeft` |
| Help › A to Z | default | largest | left to right | dark | both | all (section index findings set aside) | `NopeAppUITests/testHelpAtTheLargestTextSize` |
| Help › Appearance | opened from the Appearance sheet's "?" | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSheetHelpOpensASheetAndDoneReturnsToTheSheet` |
| Help › Astro | opened from the Interval Shooting sheet's "?" with Astro on | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice); text of the screen below cut by the sheet's edge set aside | `NopeAppUITests/testPhotoSheetsHelp` |
| Help › Astro | opened from the Interval Shooting sheet's "?" with Astro on | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testPhotoSheetsHelp` |
| Help › Choose what gets saved | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpGroupListsItsTopicsWithTheirSummaries` |
| Help › Fast Shutter | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpReferenceAndProblemTopics` |
| Help › Fast Shutter | opened as from a help button, scrolled to All Help Topics | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testHelpTopicOpenedAsFromAHelpButton` |
| Help › Pictures in Help | picture opened full screen | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpPicturesShowOpenAndFallBackToTheirText` |
| Help › Pictures in Help | pictures fixture, one picture shown, one missing | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpPicturesShowOpenAndFallBackToTheirText` |
| Help › Manual Tools | opened from the Manual Tools sheet's "?" | default | left to right | dark | iPad | all but Dynamic Type (test choice); text of the screen below cut by the sheet's edge set aside | `NopeAppUITests/testSheetHelpOpensASheetAndDoneReturnsToTheSheet` |
| Help › Manual Tools | opened from the Manual Tools sheet's "?" | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSheetHelpOpensASheetAndDoneReturnsToTheSheet` |
| Help › Share a copy | opened from the share step's Learn more | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testShareStepAndSummaryLearnMore` |
| Help › Share a copy | opened from the share step's Learn more | default | left to right | dark | iPad | all but Dynamic Type (test choice); text of the screen below cut by the sheet's edge set aside | `NopeAppUITests/testShareStepAndSummaryLearnMore` |
| Help › Shoot RAW | default | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testHelpAToZAndTopicInNightMode` |
| Help › Shoot RAW | default | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testHelpAToZAndTopicInNightMode` |
| Help › Shoot RAW | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpTaskTopicHasStepsRelatedAndOpenInSettings` |
| Help › Shoot RAW | default | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpRightToLeft` |
| Help › Shoot RAW | default | largest | left to right | dark | both | all | `NopeAppUITests/testHelpTopicsAtTheLargestTextSize` |
| Help › Shoot RAW | scrolled to Related and Open Format in Settings | default | left to right | dark | both | all but contrast, Dynamic Type (test choice); Open Format in Settings and Related header clipped-text findings set aside (measured at largest) | `NopeAppUITests/testHelpTaskTopicHasStepsRelatedAndOpenInSettings` |
| Help › The camera asks for access | opened from Camera Access Is Off's Learn more | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testCameraAccessScreensLearnMore` |
| Help › The camera asks for access | opened from Camera Access Is Off's Learn more | default | left to right | dark | iPad | all but Dynamic Type (test choice); text of the screen below cut by the sheet's edge set aside | `NopeAppUITests/testCameraAccessScreensLearnMore` |
| Help › What a warning means | opened from the Storage Low warning's Learn more | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testWarningExplanationLearnMore` |
| Help › What a warning means | opened from the Storage Low warning's Learn more | default | left to right | dark | iPad | all but Dynamic Type (test choice); text of the screen below cut by the sheet's edge set aside | `NopeAppUITests/testWarningExplanationLearnMore` |
| Help › What a warning means | opened from the Storage Low warning's Learn more | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (iPad; the red title is measured at 4.5:1 instead) | `NopeAppUITests/testWarningTopicInNightModeIsAllRed` |
| Help › What's in This Photo | opened from the Every Tag page's Help button | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testEveryTagHelpOpensItsTopic` |
| Help › What's in This Photo | opened from the Every Tag page's Help button | default | left to right | dark | iPad | all but Dynamic Type (test choice); text of the screen below cut by the sheet's edge set aside | `NopeAppUITests/testEveryTagHelpOpensItsTopic` |
| Help › When a lens says Processed | feature the device lacks (no camera access, no lenses) | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHelpTopicOfAFeatureTheDeviceLacks` |
| Help › When the Lock Screen camera hasn't received a changed setting | opened from the Settings notice's Learn more | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testLockScreenNoticeLearnMore` |
| Help › When the Lock Screen camera hasn't received a changed setting | opened from the Settings notice's Learn more | default | left to right | dark | iPad | all but Dynamic Type (test choice); text of the screen below cut by the sheet's edge set aside | `NopeAppUITests/testLockScreenNoticeLearnMore` |
| Interval Shooting | Astro on | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAstroHelperIsRedOnBlackAndSetsUpTheFrames` |
| Interval Shooting | Astro on | default | right to left | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAstroAtTheLargestTextSizeAndRightToLeft` |
| Interval Shooting | Astro on, 5 frames chosen | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAstroHelperIsRedOnBlackAndSetsUpTheFrames` |
| Interval Shooting | Astro running, switch disabled | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testTheAstroSwitchIsDisabledWhileTheFramesRun` |
| Interval Shooting | Astro switch off, interval rows | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testTheAstroSwitchReplacesTheIntervalRows` |
| Interval Shooting | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft` |
| Interval Shooting | default | default | right to left | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft` |
| Interval Shooting | default | largest | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft` |
| Interval Shooting | full auto | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testIntervalShootingFromTheDriveMenuInFullAuto` |
| Interval Shooting | full auto | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testIntervalSheetAtTheLargestTextSizeAndRightToLeft` |
| Interval Shooting | full auto | largest | left to right | dark | both | all | `NopeAppUITests/testIntervalSheetAtTheLargestTextSizeAndRightToLeft` |
| Interval Shooting | schedule sentence in view | default | left to right | Night Mode | both | all but Dynamic Type (default size) | `NopeAppUITests/testIntervalSettingsSayEachPhotoStartsOneIntervalAfterTheLast` |
| Interval Shooting | schedule sentence in view | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testIntervalSettingsSayEachPhotoStartsOneIntervalAfterTheLast` |
| Interval Shooting | schedule sentence in view | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testIntervalSettingsSayEachPhotoStartsOneIntervalAfterTheLast` |
| Interval Shooting | scrolled to Show Estimate | largest | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft` |
| Interval Shooting | scrolled to the end | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft` |
| Interval Shooting | scrolled to the end | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testIntervalOptionsRowsAndEstimate` |
| Interval Shooting | scrolled to the end | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testIntervalOptionsAtTheLargestTextSizeNightModeAndRightToLeft` |
| Interval Shooting | scrolled to the estimate | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testIntervalOptionsRowsAndEstimate` |
| Interval Shooting | scrolled to the schedule sentence | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testIntervalSettingsSayEachPhotoStartsOneIntervalAfterTheLast` |
| Interval Shooting | stop after time (1 hour, every 10 seconds) | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testIntervalTimeAtTheLargestTextSizeRightToLeftAndNightMode` |
| Interval Shooting | stop after time (1 hour, every 10 seconds) | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testIntervalStopAfterTimeSettings` |
| Interval Shooting | stop after time (1 hour, every 10 seconds) | default | right to left | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testIntervalTimeAtTheLargestTextSizeRightToLeftAndNightMode` |
| Interval Shooting | stop after time (1 hour, every 10 seconds) | largest | left to right | dark | both | all | `NopeAppUITests/testIntervalTimeAtTheLargestTextSizeRightToLeftAndNightMode` |
| Interval Shooting | stop after time, interval as long as the time, Start disabled | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testIntervalStopAfterTimeSettings` |
| Interval Shooting | stop after time, scrolled to the estimate | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testIntervalTimeAtTheLargestTextSizeRightToLeftAndNightMode` |
| Live Activity Gallery | default | default | left to right | Night Mode | both | all | `NopeAppUITests/testTheLiveActivityStopButtonIsACapsuleTarget` |
| Live Activity Gallery | default | default | left to right | dark | both | all | `NopeAppUITests/testTheLiveActivityStopButtonIsACapsuleTarget` |
| Live Activity gallery | default (top: countdown, interval, Astro cards) | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | default (top: countdown, interval, Astro cards) | default | left to right | dark | both | all | `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | default (top: countdown, interval, Astro cards) | default | right to left | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | default (top: countdown, interval, Astro cards) | largest | left to right | dark | both | all | `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled past every out-of-date card | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled past every out-of-date card | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled past every out-of-date card | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled past every out-of-date card | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the end (photo not saved, not signed cards) | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the end (photo not saved, not signed cards) | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the end (photo not saved, not signed cards) | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the end (photo not saved, not signed cards) | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the first out-of-date card | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the first out-of-date card | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the first out-of-date card | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the first out-of-date card | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testOutOfDateLiveActivityLayoutsPassAccessibilityAudits` |
| Live Activity gallery | scrolled to the paused timed series with a photo missed | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` |
| Live Activity gallery | scrolled to the paused timed series with a photo missed | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` |
| Live Activity gallery | scrolled to the paused timed series with a photo missed | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` |
| Live Activity gallery | scrolled to the series stopped because storage is full | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` |
| Live Activity gallery | scrolled to the series stopped because storage is full | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` |
| Live Activity gallery | scrolled to the series stopped because storage is full | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testLiveActivityLinesForMissedPhotosAndSeriesThatStopped` |
| No Camera Available | default | default | left to right | dark | both | all | `NopeAppUITests/testDeniedAndUnavailableScreens` |
| Notice Gallery | camera page, scrolled to the end (camera access off) | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the end (camera access off) | default | left to right | Hot Pink | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the end (camera access off) | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the end (camera access off) | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the end (camera access off) | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the Increase Contrast samples | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the Increase Contrast samples | default | left to right | Hot Pink | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the Increase Contrast samples | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the Increase Contrast samples | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, scrolled to the Increase Contrast samples | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, top (the marks and chips) | default | left to right | dark | both | all | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, top (the marks and chips) | default | left to right | Hot Pink | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, top (the marks and chips) | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, top (the marks and chips) | default | right to left | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | camera page, top (the marks and chips) | largest | left to right | dark | both | all | `NopeAppUITests/testNoticeFormsOnTheCameraPassAudits` |
| Notice Gallery | Settings page, scrolled to the failure note line | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testNoticeFormsInSettingsPassAudits` |
| Notice Gallery | Settings page, scrolled to the failure note line | default | left to right | Hot Pink | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNoticeFormsInSettingsPassAudits` |
| Notice Gallery | Settings page, scrolled to the failure note line | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNoticeFormsInSettingsPassAudits` |
| Notice Gallery | Settings page, scrolled to the failure note line | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testNoticeFormsInSettingsPassAudits` |
| Notice Gallery | Settings page, top (the card) | default | left to right | dark | both | all | `NopeAppUITests/testNoticeFormsInSettingsPassAudits` |
| Notice Gallery | Settings page, top (the card) | default | left to right | Hot Pink | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNoticeFormsInSettingsPassAudits` |
| Notice Gallery | Settings page, top (the card) | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNoticeFormsInSettingsPassAudits` |
| Notice Gallery | Settings page, top (the card) | largest | left to right | dark | both | all | `NopeAppUITests/testNoticeFormsInSettingsPassAudits` |
| Photo Details | after a photo | default | left to right | Hot Pink | both | all but Dynamic Type (test choice) | `NopeAppUITests/testHotPinkThemePassesTheAudits` |
| Photo Details | after a photo | default | left to right | Dark Orange | both | all but Dynamic Type (test choice) | `NopeAppUITests/testDarkOrangeThemePassesTheAudits` |
| Photo Details | after a photo | default | left to right | White | both | all but Dynamic Type (test choice) | `NopeAppUITests/testWhiteThemePassesTheAudits` |
| Photo Details | beside the viewer, landscape | default | left to right | dark | iPad | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testIPadDetailsHidesTheViewersFactsAndButtons` |
| Photo Details | beside the viewer, new photo arrived under it, interval series running | default | left to right | dark | iPad | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testIPadDetailsHidesNewPhotoUntilItCloses` |
| Photo Details | beside the viewer, portrait | default | left to right | dark | iPad | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testIPadDetailsHidesTheViewersFactsAndButtons` |
| Photo Details | bracket, frame 2 of 3 | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testBracketDetailsChooseEachFrame` |
| Photo Details | bracket, frame 2 of 3 | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testBracketDetailsChooseEachFrame` |
| Photo Details | default photo (RAW, signing off, no optional details) | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testDetailsSummaryForDefaultPhoto` |
| Photo Details | default photo, scrolled to the Lens row | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsSummaryForDefaultPhoto` |
| Photo Details | exposure bracket frame, Brightest First | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testBracketDetailsGroup` |
| Photo Details | exposure bracket frame, Brightest First | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testBracketDetailsGroup` |
| Photo Details | focus bracket frame | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testFocusBracketViewerAndDetails` |
| Photo Details | focus bracket frame | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testFocusBracketViewerAndDetails` |
| Photo Details | HEIF photo, scrolled to Processing, no preview row | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testNoPreviewRowForAHEIF` |
| Photo Details | location kept, scrolled to the hidden location value | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsLocationHiddenUntilShown` |
| Photo Details | opened from the viewer, photo not signed (signing failed) | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testViewerActions` |
| Photo Details | Photos couldn't be opened, scrolled to Open in Photos, signing on | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testPhotosCouldNotBeOpenedInsidePhotoDetailsInNightModeIsRed` |
| Photo Details | Photos couldn't be opened, scrolled to Open in Photos, signing on | default | left to right | White | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testPhotosCouldNotBeOpenedInsidePhotoDetailsInAThemeIsAFilledMark` |
| Photo Details | Photos couldn't be opened, scrolled to Open in Photos, signing on | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testPhotosCouldNotBeOpenedInsidePhotoDetails` |
| Photo Details | Photos couldn't be opened, scrolled to Open in Photos, signing on | largest | right to left | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testPhotosCouldNotBeOpenedInsidePhotoDetailsAtTheLargestTextSizeRightToLeft` |
| Photo Details | processed photo (no RAW on this lens) | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testDetailsProcessedPhoto` |
| Photo Details | processed photo (no RAW on this lens) | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testDetailsProcessedPhoto` |
| Photo Details | processed photo (no RAW on this lens) | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testDetailsRightToLeft` |
| Photo Details | processed photo (no RAW on this lens) | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testDetailsRightToLeft` |
| Photo Details | processed photo, scrolled to the processing explanation | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsProcessedPhoto` |
| Photo Details | processed photo, scrolled to the processing explanation | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsRightToLeft` |
| Photo Details | RAW and HEIF pair, scrolled to the preview explanation | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testPreviewRowForARAWPairBelongsToTheRAW` |
| Photo Details | RAW and HEIF, More Exposure Details open, scrolled to Pattern | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsDisclosureRows` |
| Photo Details | RAW and HEIF, More Sensor Details, Left Out, Always Saved and Timing open, scrolled to Taking the Photo | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsDisclosureRows` |
| Photo Details | RAW and HEIF, signed, 5 details kept | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testDetailsGroupsInOrder` |
| Photo Details | RAW and HEIF, signed, 5 details kept | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testDetailsGroupsInOrder` |
| Photo Details | RAW and HEIF, signed, 5 details kept | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testDetailsRightToLeft` |
| Photo Details | RAW and HEIF, signed, 5 details kept | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testDetailsRightToLeft` |
| Photo Details | RAW and HEIF, signed, centered sheet | default | left to right | dark | iPad | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testDetailsOnIPad` |
| Photo Details | RAW and HEIF, signed, landscape | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testDetailsSideways` |
| Photo Details | RAW and HEIF, signed, landscape | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testDetailsSideways` |
| Photo Details | RAW and HEIF, signed, scrolled back to the Files group | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsGroupsInOrder` |
| Photo Details | RAW and HEIF, signed, scrolled to In the Files | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsRightToLeft` |
| Photo Details | RAW and HEIF, signing failed | largest | left to right | dark | both | all | `NopeAppUITests/testDetailsLargestText` |
| Photo Details | RAW and HEIF, signing failed, scrolled to Open in Photos | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testDetailsLargestText` |
| Photo Details | RAW and HEIF, signing failed, scrolled to Color Space Tags | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testDetailsLargestText` |
| Photo Details | RAW photo, scrolled to the preview explanation | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testPreviewRowForARAW` |
| Photo Details | RAW photo, scrolled to the preview explanation | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testPreviewRowRightToLeft` |
| Photo Details | RAW photo, scrolled to the preview row | default | left to right | Night Mode | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testPreviewRowInNightModeIsAllRed` |
| Photo Details | RAW photo, scrolled to the preview row | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testPreviewRowAtTheLargestTextSize` |
| Photo Details | signed, scrolled to the signature explanation | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsSignatureStates` |
| Photo Details | signing failed | default | left to right | Night Mode | both | all but Dynamic Type (default size) | `NopeAppUITests/testDetailsNightModeIsAllRed` |
| Photo Details | signing failed, scrolled to the signature explanation | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsSignatureStates` |
| Photo Details | signing off, scrolled to the signature explanation | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsSignatureStates` |
| Photo Details | signing on, scrolled to Files | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testLastPhotoDetailsListWhatWasSaved` |
| Photo Details | signing on, scrolled to the left-out details (Off in Settings) | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testLastPhotoDetailsListWhatWasSaved` |
| Photo Details | manual camera photo, large sheet title | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testWhatsInThisPhotoTitleIsTheLargeTitle` |
| Photo Details | manual camera photo, large sheet title | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testWhatsInThisPhotoTitleIsTheLargeTitle` |
| Photo Details | manual camera photo, large sheet title | largest | left to right | dark | both | all | `NopeAppUITests/testWhatsInThisPhotoLargeTitleAtTheLargestTextSize` |
| Photo Details › RAW (DNG) | every tag of the RAW, groups closed | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testDetailsEveryTagPage` |
| Photo Details › RAW (DNG) | every tag of the RAW, groups closed | default | left to right | dark | iPad | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testDetailsOnIPad` |
| Photo Details › RAW (DNG) | every tag of the RAW, groups closed | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testDetailsEveryTagPage` |
| Photo Details › RAW (DNG) | location kept, GPS group open, scrolled to Show Hidden Values | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDetailsEveryTagShowsHiddenValues` |
| Photo Details › RAW (DNG) (Every Tag) | red search field at rest | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testEveryTagNightSearchField` |
| Photo Details › RAW (DNG) (Every Tag) | red search field at rest | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testEveryTagNightSearchField` |
| Photo Details › RAW (DNG) (Every Tag) | searched for "DNGVersion" | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testEveryTagNightSearchField` |
| Photo Details › RAW (DNG) (Every Tag) | searched for "DNGVersion" | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testEveryTagNightSearchField` |
| Photo Viewer | after a photo | default | left to right | Hot Pink | both | all | `NopeAppUITests/testHotPinkThemePassesTheAudits` |
| Photo Viewer | after a photo | default | left to right | Dark Orange | both | all | `NopeAppUITests/testDarkOrangeThemePassesTheAudits` |
| Photo Viewer | after a photo | default | left to right | White | both | all | `NopeAppUITests/testWhiteThemePassesTheAudits` |
| Photo Viewer | after a photo, Share… available | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Photo Viewer | after a photo, Share… available | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Photo Viewer | after a photo, Share… available | default | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testShareAsSavedSharesTheSavedFilesUnderARandomName` |
| Photo Viewer | after a photo, Share… available | default | left to right | dark | iPhone | all | `NopeAppUITests/testShareAsSavedSharesTheSavedFilesUnderARandomName` |
| Photo Viewer | after a photo, Share… available | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Photo Viewer | after a photo, Share… available | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Photo Viewer | after a photo, Share… available | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Photo Viewer | after a photo, Share… available | largest | left to right | dark | iPhone | all | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Photo Viewer | bracket frame 3 of 3 with bracket chip | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testBracketSavedCardAndViewerChip` |
| Photo Viewer | bracket frame 3 of 3 with bracket chip | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testBracketSavedCardAndViewerChip` |
| Photo Viewer | bracket stopped part way, frame 1 of 3 saved | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testBracketStoppedPartWayShowsTheSavedFrame` |
| Photo Viewer | bracket stopped part way, frame 1 of 3 saved | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testBracketStoppedPartWayShowsTheSavedFrame` |
| Photo Viewer | column layout, landscape and portrait | default | left to right | dark | iPad | all | `NopeAppUITests/testViewerColumnLayout` |
| Photo Viewer | column layout, landscape and portrait, double-length pseudo-language | default | left to right | dark | iPad | all | `NopeAppUITests/testViewerColumnLayout` |
| Photo Viewer | column layout, sideways | default | left to right | dark | iPhone | all | `NopeAppUITests/testViewerColumnLayout` |
| Photo Viewer | column layout, sideways, double-length pseudo-language | default | left to right | dark | iPhone | all | `NopeAppUITests/testViewerColumnLayout` |
| Photo Viewer | column layout, sideways, the facts, Share… and Open in Photos scrolling above Close, which stays at Last Photo's frame | XL | left to right | dark | iPhone | all | `NopeAppUITests/testViewerColumnLayout` |
| Photo Viewer | column layout, sideways, the facts, Share… and Open in Photos scrolling above Close, which stays at Last Photo's frame | XXXL | left to right | dark | iPhone | all | `NopeAppUITests/testViewerColumnLayout` |
| Photo Viewer | controls hidden | default | left to right | dark | both | all | `NopeAppUITests/testViewerHidesAndShowsControls` |
| Photo Viewer | controls shown again after hiding | default | left to right | dark | both | all | `NopeAppUITests/testViewerHidesAndShowsControls` |
| Photo Viewer | Lock Screen camera, no preview, no Open in Photos | default | left to right | dark | both | all | `NopeAppUITests/testLockScreenViewerHasNoOpenInPhotos` |
| Photo Viewer | New Photo button, interval series running | default | left to right | dark | both | all | `NopeAppUITests/testViewerNewPhotoWhileOpen` |
| Photo Viewer | one photo, not signed (signing failed) | default | left to right | dark | both | all | `NopeAppUITests/testViewerStatusForProcessedAndUnsigned` |
| Photo Viewer | one photo, not signed (signing off) | default | left to right | dark | both | all | `NopeAppUITests/testViewerStatusForProcessedAndUnsigned` |
| Photo Viewer | one photo, processed, signed | default | left to right | dark | both | all | `NopeAppUITests/testViewerStatusForProcessedAndUnsigned` |
| Photo Viewer | one photo, processed, signed | default | left to right | dark | iPad | all | `NopeAppUITests/testViewerOnIPad` |
| Photo Viewer | one photo, processed, signed, landscape | default | left to right | dark | iPad | all | `NopeAppUITests/testViewerOnIPad` |
| Photo Viewer | one photo, processed, signed, landscape | default | left to right | dark | iPhone | all | `NopeAppUITests/testViewerSideways` |
| Photo Viewer | one photo, processed, signed, night status in place of the status bar | default | left to right | Night Mode | both | all | `NopeAppUITests/testViewerNightModeHidesTheStatusBarAndShowsTheNightStatus` |
| Photo Viewer | one photo, processed, signed, three actions | XXXL | left to right | dark | iPhone | all | `NopeAppUITests/testViewerActionsAtTheLargestRowTextSizeLeaveCloseInPlace` |
| Photo Viewer | one photo, processed, signed, three actions | default | left to right | dark | both | all | `NopeAppUITests/testViewerCloseIsWhereLastPhotoWas` |
| Photo Viewer | one photo, RAW, signed | default | left to right | dark | both | all | `NopeAppUITests/testViewerOpensFromLastPhoto` |
| Photo Viewer | one video | default | left to right | dark | both | all | `NopeAppUITests/testVideoInLastPhotoAndItsDetails` |
| Photo Viewer | photo 2 of 2 | largest | left to right | dark | both | all | `NopeAppUITests/testViewerLargestText` |
| Photo Viewer | photo 2 of 2 after hardware shutter presses | default | left to right | dark | both | all | `NopeAppUITests/testHardwareShutterClosesPhotoDetailsAndTheViewer` |
| Photo Viewer | photo 2 of 2, not signed (signing failed) | default | left to right | Night Mode | both | all | `NopeAppUITests/testViewerNightModeIsAllRed` |
| Photo Viewer | photo 2 of 2, not signed (signing failed) | default | right to left | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testViewerRightToLeft` |
| Photo Viewer | photo 2 of 2, not signed (signing failed) | default | right to left | dark | iPhone | all | `NopeAppUITests/testViewerRightToLeft` |
| Photo Viewer | photo 2 of 2, zoomed in with the preview hint | default | left to right | dark | both | all | `NopeAppUITests/testViewerZoomShowsPreviewHint` |
| Photo Viewer | photo 2 of 3, paged back | default | left to right | dark | both | all | `NopeAppUITests/testViewerPagesThroughSessionPhotos` |
| Photo Viewer | Photo Not Saved chip, interval series running | default | left to right | dark | both | all | `NopeAppUITests/testViewerFailureWhileOpen` |
| Photo Viewer | Photos couldn't be opened message | default | left to right | dark | both | all | `NopeAppUITests/testPhotosCouldNotBeOpenedInTheViewerAndOnTheCamera` |
| Photo Viewer | Saved in Photos fallback after a memory warning | default | left to right | dark | both | all | `NopeAppUITests/testViewerFallbackWhenPreviewReleased` |
| Photo Viewer | Saved in Photos fallback after a memory warning | default | left to right | dark | iPad | all | `NopeAppUITests/testViewerOnIPad` |
| Photo Viewer | Saved in Photos fallback with Clear | default | left to right | dark | both | all | `NopeAppUITests/testClearingSavedInPhotos` |
| Photo Viewer | preview released, the note in the photo area, landscape and portrait | default | left to right | dark | iPad | all | `NopeAppUITests/testViewerReleasedPreviewLayout` |
| Photo Viewer | preview released, the note in the photo area, upright and sideways | default | left to right | dark | iPhone | all | `NopeAppUITests/testViewerReleasedPreviewLayout` |
| Photo Viewer | row layout, upright | default | left to right | dark | iPhone | all | `NopeAppUITests/testViewerRowLayoutOnIPhone` |
| Photo Viewer | row layout, upright | XXXL | left to right | dark | iPhone | all | `NopeAppUITests/testViewerRowLayoutOnIPhone` |
| Photo Viewer | row layout, upright, double-length pseudo-language | default | left to right | dark | iPhone | all | `NopeAppUITests/testViewerRowLayoutOnIPhone` |
| Photo Viewer | row layout, upright, double-length pseudo-language | XXXL | left to right | dark | iPhone | all | `NopeAppUITests/testViewerRowLayoutOnIPhone` |
| Photo Viewer | scrolling layout, preview released, with its note | largest | left to right | dark | both | all | `NopeAppUITests/testViewerScrollingLayoutAtTheLargestTextSize` |
| Photo Viewer | scrolling layout: the photo, Photo Details and full-width actions | largest | left to right | dark | both | all | `NopeAppUITests/testViewerScrollingLayoutAtTheLargestTextSize` |
| Photo Viewer | Share… unavailable after a memory warning | default | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testShareIsUnavailableOnceTheFilesAreReleased` |
| Photo Viewer | Share… unavailable after a memory warning | default | left to right | dark | iPhone | all | `NopeAppUITests/testShareIsUnavailableOnceTheFilesAreReleased` |
| What's in This Video | the top | default | left to right | dark | both | all | `NopeAppUITests/testVideoInLastPhotoAndItsDetails` |
| What's in This Video | scrolled to Every Tag | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testVideoInLastPhotoAndItsDetails` |
| What's in This Video | Every Tag | default | left to right | dark | both | all | `NopeAppUITests/testVideoInLastPhotoAndItsDetails` |
| What's in This Video | from the top to the end, a part at a time, every text in view whole | largest | left to right | dark | iPhone | all | `NopeAppUITests/testVideoDetailsAtTheLargestTextSize` |
| What's in This Video | from the top to the end, a part at a time, every text in view whole | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testVideoDetailsAtTheLargestTextSize` |
| Presets | opened from Q | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetsFromTheTrayInNightMode` |
| Presets | opened from Q | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPresetsAtTheLargestTextSize` |
| Presets | opened from Q | largest | left to right | dark | iPhone | all | `NopeAppUITests/testPresetsAtTheLargestTextSize` |
| Presets | opened from Q, preset saved and applied | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPresetsAtTheLargestTextSize` |
| Presets | opened from Q, preset saved and applied | largest | left to right | dark | iPhone | all | `NopeAppUITests/testPresetsAtTheLargestTextSize` |
| Manual Tools | Set All Controls to Auto disabled, every control on Auto | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testSetAllControlsToAuto` |
| Manual Tools | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testManualToolsLargestTextSizeAndNightMode` |
| Manual Tools | default | largest | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testManualToolsLargestTextSizeAndNightMode` |
| Manual Tools | opened with one tap while the ISO dial was open | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testManualToolsOpensInOneTap` |
| Manual Tools | default | default | left to right | dark | both | all but Dynamic Type (test choice: rows pushed out of the window); issues outside the window skipped | `NopeAppUITests/testManualToolsHasNoBracketing` |
| Manual Tools | scrolled to Live Aids | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testManualToolsHasNoIntervalSection` |
| Manual Tools › Light Meter | camera in use by another app, no reading | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testLightMeterWithTheCameraNotRunning` |
| Manual Tools › Light Meter | live reading, full auto | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testLightMeterPageFollowsTheReading` |
| Manual Tools › Light Meter | live reading, manual ISO | default | left to right | Night Mode | both | all but Dynamic Type (default size) | `NopeAppUITests/testMeterScaleIsNotMirroredAndNightMode` |
| Manual Tools › Light Meter | live reading, manual ISO | largest | left to right | dark | both | all | `NopeAppUITests/testLightMeterAtTheLargestTextSize` |
| Manual Tools › Light Meter | manual shutter, For This Photo with Use | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testUseSetsTheManualValue` |
| Manual Tools › Light Meter | reading held | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testHoldKeepsTheReading` |
| Manual Tools › Light Meter | reading held, Calculate Aperture, result outside the range | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testCalculateAndAResultOutsideTheRange` |
| Manual Tools › Light Meter | reading held, Calculate ISO, nearest third | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testCalculateTheISO` |
| Manual Tools › Light Meter | landscape, reading held, picture beside the rest | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testLightMeterSideBySideInLandscape` |
| Manual Tools › Light Meter | reading held, Calculate ISO as a menu row | largest | right to left | Night Mode | both | all but contrast (after a scroll) | `NopeAppUITests/testCalculateTheISOAtTheLargestTextSizeNightModeAndRightToLeft` |
| Manual Tools › Light Meter | scrolled to the end (Readings are approximate) | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testLightMeterPageFollowsTheReading` |
| Manual Tools › Light Meter | scrolled to the end (Readings are approximate) | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLightMeterAtTheLargestTextSize` |
| Manual Tools › Light Meter | scrolled to the result | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLightMeterAtTheLargestTextSize` |
| Manual Tools › Light Meter | Spot, reading held (no line under the picture) | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testAHeldReadingTakesNoTaps` |
| Manual Tools › Light Meter | Spot, spot moved to the top | default | left to right | Night Mode | both | all but Dynamic Type (default size) | `NopeAppUITests/testSpotInNightModeAndAtTheLargestTextSize` |
| Manual Tools › Light Meter | Spot, spot moved to the top left | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testATapInSpotMovesTheSpotAndTheReading` |
| Manual Tools › Light Meter | Spot, spot moved to the top, scrolled to the line under the picture | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testSpotInNightModeAndAtTheLargestTextSize` |
| Manual Tools › Light Meter | too dark to meter | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testTooDarkToMeter` |
| Q › Light Meter | full auto | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testLightMeterFromQuickMenuInFullAuto` |
| Q › Light Meter | full auto, Metering (no note under it) | default | left to right | Night Mode | both | all but Dynamic Type (default size) | `NopeAppUITests/testFullAutoMeteringAtTheLargestTextSizeNightModeAndRightToLeft` |
| Q › Light Meter | full auto, Metering (no note under it) | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testFullAutoMeteringAtTheLargestTextSizeNightModeAndRightToLeft` |
| Q › Light Meter | full auto, Metering (no note under it) | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testFullAutoMeteringAtTheLargestTextSizeNightModeAndRightToLeft` |
| Q › Light Meter | full auto, Spot, spot moved to the top left | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSpotInFullAutoFromQuickMenu` |
| Q › Light Meter | full auto, Calibration at +1/3 stop, "Calibration: +1/3 stop" under the reading | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testMatchYourMeterIsKeptAndShownOnTheLightMeter` |
| Notices and Trademarks | top of the text | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testNoticesAndTrademarksOpenScrollAndPassTheAudit` |
| Notices and Trademarks | top of the text | largest | left to right | dark | both | all | `NopeAppUITests/testNoticesAndTrademarksOpenScrollAndPassTheAudit` |
| Notices and Trademarks | after ten swipes up | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testNoticesAndTrademarksOpenScrollAndPassTheAudit` |
| Notices and Trademarks | after ten swipes up | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testNoticesAndTrademarksOpenScrollAndPassTheAudit` |
| Q | Burst selected, flash stored on | default | left to right | Night Mode | both | all | `NopeAppUITests/testFlashLeavesInBurst` |
| Q | Burst selected, flash stored on | default | left to right | dark | both | all | `NopeAppUITests/testFlashLeavesInBurst` |
| Q | Burst selected, flash stored on | default | right to left | dark | both | all | `NopeAppUITests/testFlashLeavesInBurst` |
| Q | Burst selected, flash stored on | largest | left to right | dark | both | all | `NopeAppUITests/testFlashLeavesInBurstAtTheLargestTextSize` |
| Q | Close-Up on, focus set by hand (manual controls) | default | left to right | Night Mode | both | all | `NopeAppUITests/testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` |
| Q | Close-Up on, focus set by hand (manual controls) | default | left to right | dark | both | all | `NopeAppUITests/testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` |
| Q | Close-Up on, focus set by hand (manual controls) | default | right to left | dark | both | all | `NopeAppUITests/testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` |
| Q | Close-Up on, focus set by hand (manual controls) | largest | left to right | dark | both | all | `NopeAppUITests/testCloseUpLeavesWhileFocusIsSetByHandAtTheLargestTextSize` |
| Q | default | default | left to right | Gray | both | all | `NopeAppUITests/testAppearanceTileOpensTheSheetAndEveryThemeCanBeChosen` |
| Q | default | default | left to right | Hot Pink | both | all | `NopeAppUITests/testHotPinkThemePassesTheAudits` |
| Q | default | default | left to right | Dark Orange | both | all | `NopeAppUITests/testDarkOrangeThemePassesTheAudits` |
| Q | default | default | left to right | White | both | all | `NopeAppUITests/testWhiteThemePassesTheAudits` |
| Q | default | default | left to right | dark | both | all | `NopeAppUITests/testQuickControlsTrayOpensAndCloses` |
| Q | default (White theme chosen) | default | left to right | Night Mode | both | all | `NopeAppUITests/testNightModeStaysRedInTheWhiteTheme` |
| Q | double-length text | XXXL | left to right | dark | both | all | `NopeAppUITests/testQuickMenuLongLanguage` |
| Q | double-length text | XXXL | right to left | dark | both | all | `NopeAppUITests/testQuickMenuLongLanguage` |
| Q | Fast Shutter 1/500, manual controls off, Fast Shutter tile shown | default | left to right | dark | both | all | `NopeAppUITests/testFastShutterLeavesCameraWithManualControlsOn` |
| Q | Fast Shutter set, manual controls on, no Fast Shutter tile | default | left to right | dark | both | all | `NopeAppUITests/testFastShutterLeavesCameraWithManualControlsOn` |
| Q | first start (starting the camera), mark alone | largest | left to right | dark | both | all | `NopeAppUITests/testQuickMenuDuringTheFirstStartShowsTheMarkAlone` |
| Q | full auto, default tiles | default | left to right | Purple and Yellow | both | contrast only | `NopeAppUITests/testPresetsAndAppearanceTilesAddNoHeight` |
| Q | full auto, default tiles | default | left to right | dark | both | contrast only | `NopeAppUITests/testPresetsAndAppearanceTilesAddNoHeight` |
| Q | full auto, default tiles | default | left to right | dark | both | all | `NopeAppUITests/testQuickMenuTiles` |
| Q | full auto, default tiles | default | right to left | dark | both | all | `NopeAppUITests/testQuickMenuRightToLeft` |
| Q | full auto, Night Mode tile on | default | left to right | Night Mode | both | all | `NopeAppUITests/testQuickMenuNightMode` |
| Q | Grid set to Thirds, Fast Shutter set to 1/500 | default | left to right | dark | both | all | `NopeAppUITests/testQuickMenuMenuTile` |
| Q | Level and Focus Peaking turned on | default | left to right | dark | both | all | `NopeAppUITests/testQuickMenuTogglesStayOpen` |
| Q | list layout with Done (scrolling camera) | largest | left to right | dark | both | all | `NopeAppUITests/testQuickMenuLargestText` |
| Q | list layout scrolled to Hide Controls and Settings, the foot's own group | largest | left to right | dark | both | all | `NopeAppUITests/testQuickMenuListFootIsAGroupOfItsOwn` |
| Q | Light Meter tile shown, Manual Controls off | default | left to right | dark | both | all | `NopeAppUITests/testLightMeterTileOpensTheLightMeter` |
| Q | Light Meter tile shown, Manual Controls on | default | left to right | dark | both | all | `NopeAppUITests/testLightMeterTileOpensTheLightMeter` |
| Q | Manual Controls on | default | left to right | dark | both | all | `NopeAppUITests/testQuickMenuWithManualControls` |
| Q | manual controls on, column layout, Q open | default | left to right | dark | iPad | all | `NopeAppUITests/testCameraSpacingOnIPad` |
| Q | manual controls on, column layout, Q open, landscape | default | left to right | dark | iPad | all | `NopeAppUITests/testCameraSpacingOnIPad` |
| Q | manual controls on, Q open | default | left to right | dark | iPhone | all | `NopeAppUITests/testCameraSpacingPortrait` |
| Q | Night Mode turned off from its tile | default | left to right | dark | both | all | `NopeAppUITests/testQuickMenuNightMode` |
| Q | Q open, after first run | default | left to right | dark | both | all | `NopeAppUITests/testQuickButtonOpensMenuAndSettings` |
| Q | Q open, after first run | default | left to right | dark | iPad | all | `NopeAppUITests/testColumnLayoutOrder` |
| Q | Q open, after first run, landscape | default | left to right | dark | iPad | all | `NopeAppUITests/testColumnLayoutOrder` |
| Self-Timer sheet | opened from the Timer card | default | left to right | dark | both | all but Text clipped on the sheet's texts (measured instead) | `NopeAppUITests/testSelfTimerDelaysAreChosenThroughTheCard` |
| Self-Timer sheet | opened from the Timer card | largest | left to right | dark | both | all but Text clipped on the sheet's texts (measured instead) | `NopeAppUITests/testModeOptionsAtTheLargestTextSize` |
| Settings and each page it opens, and the guide | clipped-text sweep sideways, each page at its top and foot (lens without RAW) | default | left to right | dark | iPhone | all but Dynamic Type (test choice), contrast (after a scroll); Text clipped on the Accessibility keyboard sentence (measured instead) | `NopeAppUITests/testSettingsPagesHaveNoClippedTextSidewaysAtTheDefaultSize` |
| Settings and each page it opens, and the guide | clipped-text sweep sideways, each page at its top and foot (lens without RAW) | largest | left to right | dark | iPhone | all but Dynamic Type (test choice), contrast (after a scroll); Text clipped on the measured texts and the search placeholder (measured instead) | `NopeAppUITests/testSettingsPagesHaveNoClippedTextSidewaysAtTheLargestSize` |
| Settings and each page it opens, and the guide | clipped-text sweep: the tops of the Settings list, Format and Shooting Modes (the others' tops are audited by their own tests, issue #331), each page's foot, the guide's first page (lens without RAW) | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (iPad, after a scroll) | `NopeAppUITests/testSettingsPagesHaveNoClippedTextAtTheDefaultSize` |
| Settings and each page it opens, and the guide | clipped-text sweep: the tops of the Settings list, Format, Presets, When Sharing and Shooting Modes (the others' tops are audited by their own tests, issue #331), each page's foot, the guide's first page (lens without RAW) | largest | left to right | dark | both | all but Dynamic Type (test choice), contrast (iPad, after a scroll); Text clipped on Assistant Access's switch title and explanation (measured instead) | `NopeAppUITests/testSettingsPagesHaveNoClippedTextAtTheLargestSize` |
| Settings | default | default | left to right | Hot Pink | both | all but Dynamic Type (test choice) | `NopeAppUITests/testHotPinkThemePassesTheAudits` |
| Settings | default | default | left to right | Dark Orange | both | all but Dynamic Type (test choice) | `NopeAppUITests/testDarkOrangeThemePassesTheAudits` |
| Settings | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings | default | default | left to right | White | both | all but Dynamic Type (test choice) | `NopeAppUITests/testWhiteThemePassesTheAudits` |
| Settings | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings | default | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings | default | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings | default | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings | default | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings | default | default | right to left | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsRedesignRightToLeft` |
| Settings | default | default | right to left | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsRedesignRightToLeft` |
| Settings | default | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings | default | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings | default | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings | default | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings | Camera Modes row in view, Photo Only | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testCameraModesPhotoOnlyRemovesTheVideoButton` |
| Settings | Dim After row in view, 2 Minutes | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testDimAfterRow` |
| Settings | Dim After row in view, Never with its note | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testDimAfterRow` |
| Settings | Dim After row in view, Never with its note | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testDimAfterRow` |
| Settings | Dim After row in view, Never with its note | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testDimAfterRowAtTheLargestTextSizeAndRightToLeft` |
| Settings | Dim After row in view, Never with its note | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testDimAfterRowAtTheLargestTextSizeAndRightToLeft` |
| Settings | subject too close, Too Close Hint row in view | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testTheTooCloseHintSwitch` |
| Settings | Overlay Opacity, at the default | default | left to right | dark | both | all but contrast on iPad (the popover's rule) | `NopeAppUITests/testOverlayOpacityPage` |
| Settings | Overlay Opacity at 40% | default | left to right | dark | both | all but Dynamic Type (default size), contrast on iPad (the popover's rule) | `NopeAppUITests/testOverlayOpacityPage` |
| Settings | Overlay Opacity at 40% | largest | right to left | dark | both | all but contrast on iPad (the popover's rule) | `NopeAppUITests/testOverlayOpacityPageAtTheLargestTextSize` |
| Settings | Manual Controls, ISO just hidden | default | left to right | dark | both | all but contrast on iPad (the popover's rule) | `NopeAppUITests/testHidingAManualControlTakesItOutOfTheRow` |
| Settings | Manual Controls with one control left | default | left to right | dark | both | all but contrast on iPad (the popover's rule) | `NopeAppUITests/testTheLastManualControlStaysOn` |
| Settings | Manual Controls with one control left | largest | right to left | dark | both | all but contrast on iPad (the popover's rule) | `NopeAppUITests/testTheLastManualControlStaysOn` |
| Settings | subject too close, Lens Buttons in mm row in view | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testTheLensButtonsInMillimetersSwitch` |
| Settings › All Photo Settings | dim light, Show Steady Hint row in view | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShowSteadyHintSwitch` |
| Settings › All Photo Settings | Fast Shutter set to Freeze Fast Motion, manual controls off | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFastShutterRowSaysWhereItIsUsed` |
| Settings › All Photo Settings | Fast Shutter set to Freeze Fast Motion, manual controls on | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFastShutterRowSaysWhereItIsUsed` |
| Settings | Quick Start row in view (from Camera Access Is Off) | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testGuideOpensFromSettingsAndNotFromAbout` |
| Settings | Keep Screen On row in view, off | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testKeepScreenOnRow` |
| Settings | Keep Screen On row in view, off | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testKeepScreenOnRow` |
| Settings | Keep Screen On row in view, off | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testKeepScreenOnRowAtTheLargestTextSizeAndRightToLeft` |
| Settings | Keep Screen On row in view, off | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testKeepScreenOnRowAtTheLargestTextSizeAndRightToLeft` |
| Settings | Last Photo Opens row in view, Photos | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testLastPhotoOpensRowChangesTheTapAtOnce` |
| Settings | Last Photo Opens row in view, Photos | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLastPhotoOpensAtTheLargestTextSize` |
| Settings | landscape | default | left to right | dark | both | all but Dynamic Type, text clipped (landscape time limit), contrast (popover and rotated-sheet finding) | `NopeAppUITests/testLandscapeKeepsTheLayoutAndTurnsTheIcons` |
| Settings › All Photo Settings | lens without RAW, Show Processed Marker switched, scrolled to Photo Size | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShowProcessedMarkerSwitch` |
| Settings | lock screen camera, scrolled to the read-only Assistant Access row | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testAssistantAccessIsReadOnlyInTheLockScreenCamera` |
| Settings | Lock Screen copy notice, Try Again showing "Trying…" | default | left to right | dark | both | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testLockScreenCopyTryAgainShowsTryingWhileItRuns` |
| Settings | Lock Screen copy notice: change not received (copy differs) | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testLockScreenCopyNoticeForEachCause` |
| Settings | Lock Screen copy notice: change not received (copy differs) | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testLockScreenCopyNoticeForEachCause` |
| Settings | Lock Screen copy notice: change not received (hand-off failed) | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testLockScreenCopyNoticeInNightModeAndRightToLeft` |
| Settings | Lock Screen copy notice: change not received (hand-off failed) | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testLockScreenCopyNoticeInNightModeAndRightToLeft` |
| Settings | Lock Screen copy notice: change not received (hand-off failed) | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testLockScreenCopyNoticeForEachCause` |
| Settings | Lock Screen copy notice: change not received (hand-off failed) | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testLockScreenCopyNoticeForEachCause` |
| Settings | Lock Screen copy notice: change not received (hand-off failed) | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testLockScreenCopyNoticeInNightModeAndRightToLeft` |
| Settings | Lock Screen copy notice: change not received (hand-off failed) | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testLockScreenCopyNoticeInNightModeAndRightToLeft` |
| Settings | Lock Screen copy notice: no copy, first-launch settings | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testLockScreenCopyNoticeWhenTheLockScreenCameraHasNoUsableCopy` |
| Settings | Lock Screen copy notice: no copy, first-launch settings | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testLockScreenCopyNoticeWhenTheLockScreenCameraHasNoUsableCopy` |
| Settings | Lock Screen copy notice: settings too large | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testLockScreenCopyNoticeForEachCause` |
| Settings | Lock Screen copy notice: settings too large | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testLockScreenCopyNoticeForEachCause` |
| Settings | Lock Screen copy notice: settings too large | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLockScreenCopyNoticeAtTheLargestTextSize` |
| Settings | Lock Screen copy notice: settings too large, landscape | largest | left to right | dark | iPhone | all but contrast (after a scroll) | `NopeAppUITests/testLockScreenCopyNoticeAtTheLargestTextSize` |
| Settings › All Photo Settings | manual controls on, Fast Shutter row note | default | left to right | Night Mode | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFastShutterNoteNightModeIsAllRed` |
| Settings › All Photo Settings | manual controls on, Fast Shutter row note | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` |
| Settings › All Photo Settings | manual controls on, Fast Shutter row note | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` |
| Settings | moved from the popover to the Night Mode sheet, scrolled to Night Mode | default | left to right | Night Mode | iPad | all but contrast, Dynamic Type (test choice) | `NopeAppUITests/testNightModeInTheSettingsPopoverSwitchesToTheSheet` |
| Settings › All Photo Settings | popover over the camera, scrolled to Show Processed Marker | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testAuditBehindIPadSettingsLeavesTheCameraInPlace` |
| Settings | red search field at rest | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightSearchFieldIsRed` |
| Settings | red search field at rest | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightSearchFieldIsRed` |
| Settings | red search field at rest | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightSearchAtLargestTextSize` |
| Settings | red search field at rest | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightSearchAtLargestTextSize` |
| Settings | rows scrolled into view for measuring | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testSettingsRowsAlignAtTheLargestTextSize` |
| Settings | scrolled to Focus on Faces, turned on | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testFaceDetectionIsOffByDefaultAndCanBeTurnedOn` |
| Settings | scrolled to Keep Night Mode After Astro | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testKeepNightModeAfterAstroSetting` |
| Settings | scrolled to Keep Night Mode After Astro | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testKeepNightModeAfterAstroSetting` |
| Settings | scrolled to Keep Night Mode After Astro | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testKeepNightModeAfterAstroSettingAtTheLargestTextSizeAndRightToLeft` |
| Settings | scrolled to Keep Night Mode After Astro | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testKeepNightModeAfterAstroSettingAtTheLargestTextSizeAndRightToLeft` |
| Settings › All Photo Settings | scrolled to Live Activity, turned on | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testLiveActivitySwitchIsOffByDefaultAndTurnsOn` |
| Settings › All Photo Settings | scrolled to Live Activity, turned on | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLiveActivitySwitchAtTheLargestTextSize` |
| Settings › All Photo Settings | Mirror Front Camera turned on | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testMirrorFrontCameraIsOffByDefault` |
| Settings › All Photo Settings | Mirror Front Camera turned on | default | left to right | dark | iPhone | all but Dynamic Type (default size), contrast (after a scroll, when the row was below the fold) | `NopeAppUITests/testMirrorFrontCameraIsOffByDefault` |
| Settings | scrolled to Red Viewfinder | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testRedViewfinderAlwaysShown` |
| Settings | scrolled to Red Viewfinder | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testSettingsRedesignAtTheLargestTextSize` |
| Settings › All Photo Settings | scrolled to Show Processed Marker, on | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerAndNoteInNightMode` |
| Settings › All Photo Settings | scrolled to Show Processed Marker, on | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size), and contrast if the list scrolled to the switch (after a scroll) | `NopeAppUITests/testProcessedMarkerAndNoteInNightMode` |
| Settings › All Photo Settings | scrolled to Show Processed Marker, on | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerSwitchHidesOnlyTheMarker` |
| Settings › All Photo Settings | scrolled to Show Processed Marker, on | default | left to right | dark | iPhone | all but Dynamic Type (default size), and contrast if the list scrolled to the switch (after a scroll) | `NopeAppUITests/testProcessedMarkerSwitchHidesOnlyTheMarker` |
| Settings › All Photo Settings | scrolled to Show Processed Marker, on | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testProcessedMarkerAndNoteRightToLeft` |
| Settings › All Photo Settings | scrolled to Show Processed Marker, on | default | right to left | dark | iPhone | all but Dynamic Type (default size), and contrast if the list scrolled to the switch (after a scroll) | `NopeAppUITests/testProcessedMarkerAndNoteRightToLeft` |
| Settings › All Photo Settings | scrolled to Show Processed Marker, on | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testProcessedMarkerAndNoteAtTheLargestTextSize` |
| Settings | scrolled to Sign Each File | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testSignEachPhotoExplanationSaysCryptographic` |
| Settings | scrolled to Sign Each File | largest | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testSignEachPhotoExplanationSaysCryptographic` |
| Settings | scrolled to Switch Lenses (pinch) | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testPinchSettingRowMenuAndSearch` |
| Settings | scrolled to Switch Lenses (pinch) from search | default | right to left | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testPinchSettingPassesAccessibilityAudits` |
| Settings | scrolled to Switch Lenses (pinch) from search | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testPinchSettingPassesAccessibilityAudits` |
| Settings | scrolled to the Assistant Access row | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testAssistantAccessRowAndNote` |
| Settings | searched for "Dim After" (after "dim", "brightness", "never") | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsSearchFindsDimAfter` |
| Settings | searched for "machine learning" (Honesty found) | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsSearchFindsHonestyByItsNewWords` |
| Settings | searched for "machine learning" (Honesty found) | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsSearchFindsHonestyByItsNewWords` |
| Settings | searched for "flash" | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsRedesignAtTheLargestTextSize` |
| Settings | searched for "flash" | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsRedesignAtTheLargestTextSize` |
| Settings | searched for "gps" | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightSearchFieldIsRed` |
| Settings | searched for "gps" | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightSearchFieldIsRed` |
| Settings | searched for "gps" | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsSearchFindsLocationByKeyword` |
| Settings | searched for "gps" | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsSearchFindsLocationByKeyword` |
| Settings | searched for "gps" | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightSearchRightToLeft` |
| Settings | searched for "gps" | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightSearchRightToLeft` |
| Settings | searched for "gps" | default | right to left | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsRedesignRightToLeft` |
| Settings | searched for "gps" | default | right to left | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsRedesignRightToLeft` |
| Settings | searched for "gps" | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightSearchAtLargestTextSize` |
| Settings | searched for "gps" | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightSearchAtLargestTextSize` |
| Settings | searched for "manual", camera pointer | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsSearchPointsToCamera` |
| Settings | searched for "manual", camera pointer | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsSearchPointsToCamera` |
| Settings | searched for "night", Lock Screen copy notice above the results | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testLockScreenCopyNoticeStaysWhenSettingsIsOpenedAgainAndAboveSearch` |
| Settings | searched for "rename" | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsSearchFindsWhenSharingAndNeutralFileNames` |
| Settings | searched for "rename" | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsSearchFindsWhenSharingAndNeutralFileNames` |
| Settings | searched for "Shutter Sound" (after "sound", "silent", "mute") | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsSearchFindsShutterSoundAndItsHonestyEntry` |
| Settings | searched for "Shutter Sound" (after "sound", "silent", "mute") | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsSearchFindsShutterSoundAndItsHonestyEntry` |
| Settings | searched for "Shutter Sound", no Shutter Sound row (sound required by the system) | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testShutterSoundHasNoRowWhereTheSystemRequiresIt` |
| Settings | searched for "Shutter Sound", no Shutter Sound row (sound required by the system) | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testShutterSoundHasNoRowWhereTheSystemRequiresIt` |
| Settings | searched for "stars" | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testKeepNightModeAfterAstroSetting` |
| Settings | searched for "stars" | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testKeepNightModeAfterAstroSetting` |
| Settings | searched for "zqxj", no results | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsSearchNoResults` |
| Settings | searched for "zqxj", no results | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsSearchNoResults` |
| Settings › All Photo Settings | no Shutter Sound row (sound required by the system) | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShutterSoundHasNoRowWhereTheSystemRequiresIt` |
| Settings › All Photo Settings | Shutter Sound row in view, on (the default) | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShutterSoundRowIsOnByDefaultAndExplainsEachState` |
| Settings › All Photo Settings | Shutter Sound row in view, on (the default) | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testShutterSoundRowAtTheLargestTextSizeAndRightToLeft` |
| Settings › All Photo Settings | Shutter Sound row in view, on (the default) | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testShutterSoundRowAtTheLargestTextSizeAndRightToLeft` |
| Settings › All Photo Settings | Shutter Sound row in view, on | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShutterSoundRowInNightMode` |
| Settings › About and Licenses | built from a commit | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testBuiltFromCommitRightToLeft` |
| Settings › About and Licenses | built from a commit with uncommitted changes | default | left to right | Night Mode | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testBuiltFromCommitInNightModeIsAllRed` |
| Settings › About and Licenses | built from a commit with uncommitted changes, scrolled to the commit footer | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testBuiltFromCommitAtTheLargestTextSize` |
| Settings › About and Licenses | clean commit, scrolled to Built from Commit | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testBuiltFromCommitLinksTheCommit` |
| Settings › About and Licenses | clean commit, scrolled to the copyright line | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testTheCopyrightLineEndsTheFirstSection` |
| Settings › About and Licenses | commit not recorded | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testBuiltFromCommitNotRecorded` |
| Settings › About and Licenses | commit with uncommitted changes, scrolled to Built from Commit | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testBuiltFromCommitWithUncommittedChanges` |
| Settings › About and Licenses | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › About and Licenses | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › About and Licenses | default | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testGuideOpensFromSettingsAndNotFromAbout` |
| Settings › About and Licenses | default | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testGuideOpensFromSettingsAndNotFromAbout` |
| Settings › About and Licenses | default | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › About and Licenses | default | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › About and Licenses | default | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › About and Licenses | default | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › About and Licenses | default | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › About and Licenses | default | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › About and Licenses | default | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › About and Licenses | default | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › About and Licenses | Feedback section | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFeedbackSectionHasBothLinksBetweenSourceCodeAndAppStore` |
| Settings › About and Licenses | Feedback section | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFeedbackRightToLeft` |
| Settings › About and Licenses | Feedback section | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testFeedbackAtTheLargestTextSize` |
| Settings › About and Licenses | Mail didn't open, feedback address shown | default | left to right | Night Mode | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFeedbackInNightModeIsAllRed` |
| Settings › About and Licenses | Mail didn't open, feedback address shown | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testWhenMailDoesNotOpenTheAddressShowsUntilALaterTapOpensIt` |
| Settings › About and Licenses | Mail didn't open, feedback address shown | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFeedbackRightToLeft` |
| Settings › About and Licenses | Mail didn't open, feedback address shown | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testFeedbackAtTheLargestTextSize` |
| Settings › About and Licenses | scrolled to Rate or Review | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testRateOrReviewInNightModeIsAllRed` |
| Settings › About and Licenses | scrolled to Rate or Review | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testRateOrReviewIsALinkLastOnAbout` |
| Settings › About and Licenses | scrolled to Rate or Review | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testRateOrReviewRightToLeft` |
| Settings › About and Licenses | scrolled to Report a Problem on GitHub | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testFeedbackAtTheLargestTextSize` |
| Settings › About and Licenses | scrolled to the end (Rate or Review) | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testRateOrReviewAtTheLargestTextSize` |
| Settings › About and Licenses | scrolled to the source code address above Feedback | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFeedbackSectionHasBothLinksBetweenSourceCodeAndAppStore` |
| Settings › About and Licenses › GNU General Public License | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › About and Licenses › GNU General Public License | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › About and Licenses › GNU General Public License | default | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › About and Licenses › GNU General Public License | default | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › About and Licenses › GNU General Public License | default | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › About and Licenses › GNU General Public License | default | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › About and Licenses › GNU General Public License | default | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › About and Licenses › GNU General Public License | default | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › About and Licenses › GNU General Public License | default | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › About and Licenses › GNU General Public License | default | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Accessibility | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › Accessibility | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › Accessibility | default | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Accessibility | default | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Accessibility | default | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Accessibility | default | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Accessibility | default | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Accessibility | default | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Accessibility | default | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Accessibility | default | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Accessibility | no Shutter Sound row (sound required by the system), scrolled to Feedback | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShutterSoundHasNoRowWhereTheSystemRequiresIt` |
| Settings › Accessibility | scrolled to the Feedback row | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testAccessibilityFeedbackMentionsTheLevel` |
| Settings › Accessibility | scrolled to the Feedback row | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testAccessibilityFeedbackMentionsTheLevel` |
| Settings › Accessibility | scrolled to the Feedback row | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testAccessibilityFeedbackMentionsTheLevel` |
| Settings › Accessibility | scrolled to the Feedback row | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testAccessibilityFeedbackMentionsTheLevel` |
| Settings › Accessibility | scrolled to the focus square and Lock text | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testTheAccessibilityPageExplainsTheFade` |
| Settings › Accessibility | scrolled to the Shutter Sound row, On | default | left to right | Night Mode | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize` |
| Settings › Accessibility | scrolled to the Shutter Sound row, Off (stored Off) | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShutterSoundAccessibilityRowShowsTheValueAndOpensTheSwitch` |
| Settings › Accessibility | scrolled to the Shutter Sound row, On | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testShutterSoundAccessibilityRowInNightModeAndAtTheLargestTextSize` |
| Settings › Accessibility | scrolled to the Shutter Sound row, On | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShutterSoundAccessibilityRowShowsTheValueAndOpensTheSwitch` |
| Settings › Assistant Access | access on, Ask Every Action | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testAssistantAccessPageOn` |
| Settings › Assistant Access | default (access off) | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testAssistantAccessPageInNightModeIsAllRed` |
| Settings › Assistant Access | default (access off) | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testAssistantAccessPageInNightModeIsAllRed` |
| Settings › Assistant Access | default (access off) | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testAssistantAccessPageDefault` |
| Settings › Assistant Access | default (access off) | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testAssistantAccessPageDefault` |
| Settings › Assistant Access | default (access off) | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testAssistantAccessPageRightToLeft` |
| Settings › Assistant Access | default (access off) | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testAssistantAccessPageRightToLeft` |
| Settings › Assistant Access | default (access off) | largest | left to right | dark | iPad | all but (title's Dynamic Type and clipped-text findings and the first line's Dynamic Type finding set aside), contrast (iPad) | `NopeAppUITests/testAssistantAccessPageAtTheLargestTextSize` |
| Settings › Assistant Access | default (access off) | largest | left to right | dark | iPhone | all (title's Dynamic Type and clipped-text findings set aside) | `NopeAppUITests/testAssistantAccessPageAtTheLargestTextSize` |
| Settings › Assistant Access | default (access off), scrolled to the empty request list | largest | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testAssistantAccessPageAtTheLargestTextSize` |
| Settings › Camera Control | the page | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testCameraControlListsItsSettingsOffAndCountsThoseOn` |
| Settings › Camera Control | the page | default | right to left | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testCameraControlAtTheLargestTextSizeAndRightToLeft` |
| Settings › Camera Control | the page | largest | left to right | dark | both | all | `NopeAppUITests/testCameraControlAtTheLargestTextSizeAndRightToLeft` |
| Settings › Camera Control | scrolled to Shutter | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testCameraControlAtTheLargestTextSizeAndRightToLeft` |
| Settings › Details in Each File | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › Details in Each File | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › Details in Each File | default | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testDetailsInEachPhotoPage` |
| Settings › Details in Each File | default | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testDetailsInEachPhotoPage` |
| Settings › Details in Each File | default | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Details in Each File | default | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Details in Each File | default | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Details in Each File | default | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Details in Each File | default | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Details in Each File | default | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Details in Each File | default | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Details in Each File | default | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Details in Each File | Location declined, access-off note | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testDeclinedLocationStaysOffAndSaysHowToAllowIt` |
| Settings › Details in Each File | Location declined, access-off note | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testDeclinedLocationStaysOffAndSaysHowToAllowIt` |
| Settings › Details in Each File | Location declined, access-off note | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testLocationStatesAtTheLargestTextSize` |
| Settings › Details in Each File | Location declined, access-off note | largest | left to right | dark | iPhone | all | `NopeAppUITests/testLocationStatesAtTheLargestTextSize` |
| Settings › Details in Each File | Location turned on | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testLocationAsksThenShowsAPersistentWarning` |
| Settings › Details in Each File | Location turned on | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testLocationAsksThenShowsAPersistentWarning` |
| Settings › Details in Each File | Neutral File Names off | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testNeutralFileNamesIsOffAndStaysWithRemoveAllOptionalDetails` |
| Settings › Details in Each File | Neutral File Names on | default | left to right | Night Mode | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testNeutralFileNamesInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Settings › Details in Each File | Neutral File Names on | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testNeutralFileNamesInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Settings › Details in Each File | Neutral File Names on | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testNeutralFileNamesInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Settings › Details in Each File | opened from a search result | default | right to left | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsRedesignRightToLeft` |
| Settings › Details in Each File | opened from a search result | default | right to left | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsRedesignRightToLeft` |
| Settings › Details in Each File | scrolled down | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › Details in Each File | scrolled down | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › Details in Each File | scrolled down | default | right to left | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Details in Each File | scrolled down | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Details in Each File | scrolled down | largest | left to right | Night Mode | both | all but contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Details in Each File | scrolled down | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Details in Each File | Copyright Line on, scrolled to its empty text field | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testTheCopyrightLineIsTypedAndKept` |
| Settings › Details in Each File | scrolled to Color Space Tags | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testDetailsInEachPhotoAtTheLargestTextSize` |
| Settings › Details in Each File | Noise Data and Preview in RAW Files turned off | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testNoiseDataAndRAWPreviewCanBeTurnedOff` |
| Settings › Details in Each File | scrolled to Color Space Tags, turned off | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testColorSpaceTagsAreOnByDefaultAndCanBeTurnedOff` |
| Settings › Details in Each File | with its "?" and Learn More (Help controls) | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | with its "?" and Learn More (Help controls) | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | scrolled to Location's Learn More (Help controls) | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | with its "?" and Learn More (Help controls) | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | with its "?" and Learn More (Help controls) | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | scrolled to Location's Learn More (Help controls) | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | with its "?" and Learn More (Help controls) | default | right to left | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | with its "?" and Learn More (Help controls) | default | right to left | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | scrolled to Location's Learn More (Help controls) | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | with its "?" and Learn More (Help controls) | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | with its "?" and Learn More (Help controls) | largest | left to right | dark | iPhone | all | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Details in Each File | scrolled to Location's Learn More (Help controls) | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testHelpControlsPassAudits` |
| Settings › Fast Shutter | default | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testFastShutterSettingPassesAudits` |
| Settings › Fast Shutter | default | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testFastShutterSettingPassesAudits` |
| Settings › Fast Shutter | default | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testFastShutterSettingPassesAudits` |
| Settings › Fast Shutter | default | largest | left to right | dark | iPhone | all | `NopeAppUITests/testFastShutterSettingPassesAudits` |
| Settings › Fast Shutter | manual controls off | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testFastShutterPageExplainsWhereItIsUsed` |
| Settings › Fast Shutter | manual controls off | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testFastShutterPageExplainsWhereItIsUsed` |
| Settings › Fast Shutter | manual controls on, "not used now" line | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testFastShutterNoteNightModeIsAllRed` |
| Settings › Fast Shutter | manual controls on, "not used now" line | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testFastShutterNoteNightModeIsAllRed` |
| Settings › Fast Shutter | manual controls on, "not used now" line | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testFastShutterPageWithManualControlsOn` |
| Settings › Fast Shutter | manual controls on, "not used now" line | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testFastShutterPageWithManualControlsOn` |
| Settings › Fast Shutter | manual controls on, "not used now" line | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` |
| Settings › Fast Shutter | manual controls on, "not used now" line | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` |
| Settings › Fast Shutter | manual controls on, "not used now" line | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` |
| Settings › Fast Shutter | manual controls on, "not used now" line | largest | left to right | dark | iPhone | all | `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` |
| Settings › Fast Shutter | manual controls on, scrolled to the end | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` |
| Settings › Fast Shutter | manual controls on, scrolled to the end | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` |
| Settings › Format | all three formats, Paired with RAW shown | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testPairedWithRAWAppearsWithRAWAndACopy` |
| Settings › Format | all three formats, Paired with RAW shown | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testPairedWithRAWAppearsWithRAWAndACopy` |
| Settings › Format | all three formats, Paired with RAW shown | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPairedWithRAWAtTheLargestTextSize` |
| Settings › Format | all three formats, Paired with RAW shown | largest | left to right | dark | iPhone | all but contrast (after a scroll, when the picker was below the fold) | `NopeAppUITests/testPairedWithRAWAtTheLargestTextSize` |
| Settings › Format | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › Format | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › Format | default | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Format | default | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Format | default | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Format | default | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Format | default | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Format | default | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Format | default | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Format | default | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Format | opened from Choose Formats on a lens without RAW | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testFormatSheetOpensSettings` |
| Settings › Format | opened from Choose Formats on a lens without RAW | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testFormatSheetOpensSettings` |
| Settings › Format › Paired with RAW | the choices, None chosen | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testPairedWithRAWRowAlignsAndOpensItsPage` |
| Settings › HEIF and JPEG Copies | all three formats, sRGB chosen, scrolled to the end | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testFileOptionsChangeAndRestore` |
| Settings › HEIF and JPEG Copies | default | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testSettingsRedesignInNightMode` |
| Settings › HEIF and JPEG Copies | default | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testSettingsRedesignInNightMode` |
| Settings › HEIF and JPEG Copies | default | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testCopiesPageWithRAWOnly` |
| Settings › HEIF and JPEG Copies | default | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testCopiesPageWithRAWOnly` |
| Settings › HEIF and JPEG Copies | HEIF on | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › HEIF and JPEG Copies | HEIF on | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › HEIF and JPEG Copies | HEIF on | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › HEIF and JPEG Copies | HEIF on | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › HEIF and JPEG Copies | HEIF on | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › HEIF and JPEG Copies | HEIF on, scrolled to the end | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › HEIF and JPEG Copies | HEIF on, scrolled to the end | default | right to left | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › HEIF and JPEG Copies | HEIF on, scrolled to the end | largest | left to right | Night Mode | both | all but contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › HEIF and JPEG Copies | HEIF selected | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › HEIF and JPEG Copies | HEIF selected | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › HEIF and JPEG Copies | HEIF selected | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › HEIF and JPEG Copies | HEIF selected | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › HEIF and JPEG Copies | HEIF selected | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › HEIF and JPEG Copies | HEIF selected, scrolled to the end | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › HEIF and JPEG Copies | HEIF selected, scrolled to the end | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › HEIF and JPEG Copies | HEIF selected, scrolled to the end | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › HEIF and JPEG Copies | scrolled to Color Space | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testCopiesPageAtTheLargestTextSize` |
| Settings › Honesty | Lock Screen copy card above the page (no list) | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testLockScreenCopyCardScrollsWithTheList` |
| Settings › Honesty | Lock Screen copy card above the page (no list) | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testLockScreenCopyCardScrollsWithTheList` |
| Settings › Honesty | scrolled to The Shutter Sound entry, sound required by the system (from search) | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShutterSoundHasNoRowWhereTheSystemRequiresIt` |
| Settings › Honesty | scrolled to Updates to the App | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testHonestyLimitsEntriesAreThereInOrder` |
| Settings › Honesty | scrolled through each 1.1.0 entry to the last | default | left to right | Night Mode | both | all but contrast (after a scroll) | `NopeAppUITests/testHonestyLimitsAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Settings › Honesty | scrolled through each 1.1.0 entry to the last | default | right to left | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testHonestyLimitsAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Settings › Honesty | scrolled through each 1.1.0 entry to the last | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testHonestyLimitsAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Settings › Honesty | default | default | left to right | Night Mode | both | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › Honesty | default | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › Honesty | default | default | right to left | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Honesty | default | default | right to left | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Honesty | default | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Honesty | default | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Honesty | default | largest | left to right | Night Mode | iPad | all but contrast (iPad) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Honesty | default | largest | left to right | Night Mode | iPhone | all | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Honesty | default | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Honesty | default | largest | left to right | dark | iPhone | all | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Honesty | scrolled down | default | left to right | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` |
| Settings › Honesty | scrolled down | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` |
| Settings › Honesty | scrolled down | default | right to left | Night Mode | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensRightToLeft` |
| Settings › Honesty | scrolled down | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testSettingsInRightToLeftLayout` |
| Settings › Honesty | scrolled down | largest | left to right | Night Mode | both | all but contrast (after a scroll) | `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` |
| Settings › Honesty | scrolled down | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testSettingsAtTheLargestTextSize` |
| Settings › Honesty | scrolled to Lenses Never Switch on Their Own (from search for "macro") | default | left to right | Night Mode | both | all but contrast (after a scroll) | `NopeAppUITests/testHonestyEntriesAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Settings › Honesty | scrolled to Lenses Never Switch on Their Own (from search for "macro") | default | right to left | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testHonestyEntriesAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Settings › Honesty | scrolled to Lenses Never Switch on Their Own (from search for "macro") | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testHonestyEntriesAtTheLargestTextSizeRightToLeftAndInNightMode` |
| Settings › Honesty | scrolled to Lenses Never Switch on Their Own (from the close-up hint) | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testAboutCloseUpFocusOpensTheHonestyEntry` |
| Settings › Honesty | scrolled to The Shutter Sound entry (from search for "silent") | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testSettingsSearchFindsShutterSoundAndItsHonestyEntry` |
| Settings › Honesty | scrolled to What No App Can Remove, below The Shutter Sound entry | default | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testShutterSoundHonestyEntryIsLastInWhatIOSMayStillDo` |
| Settings › Photo Size | dimmed during a countdown | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown` |
| Settings › Photo Size | dimmed during a countdown | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown` |
| Settings › Photo Size | dimmed during a countdown | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown` |
| Settings › Photo Size | dimmed during a countdown | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown` |
| Settings › Photo Size | dimmed during a countdown | default | right to left | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown` |
| Settings › Photo Size | dimmed during a countdown | default | right to left | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown` |
| Settings › Photo Size | dimmed during a countdown | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown` |
| Settings › Photo Size | dimmed during a countdown | largest | left to right | dark | iPhone | all | `NopeAppUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown` |
| Settings › Photo Size | lenses without RAW | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testPhotoSizeOfALensWithoutRAW` |
| Settings › Photo Size | lenses without RAW | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testPhotoSizeOfALensWithoutRAW` |
| Settings › Photo Size | lenses without RAW | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPhotoSizeAtTheLargestTextSize` |
| Settings › Photo Size | lenses without RAW | largest | left to right | dark | iPhone | all | `NopeAppUITests/testPhotoSizeAtTheLargestTextSize` |
| Settings › LUTs | no styles | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testPictureStylesPageWithNoStyles` |
| Settings › LUTs | no styles | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testPictureStylesPageWithNoStyles` |
| Settings › LUTs | no styles | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testPictureStylesPageAtTheLargestTextSizeAndRightToLeft` |
| Settings › LUTs | no styles | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testPictureStylesPageAtTheLargestTextSizeAndRightToLeft` |
| Settings › LUTs | no styles | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testPictureStylesPageAtTheLargestTextSizeAndRightToLeft` |
| Settings › LUTs | no styles | largest | left to right | dark | iPhone | all | `NopeAppUITests/testPictureStylesPageAtTheLargestTextSizeAndRightToLeft` |
| Settings › LUTs | no styles, scrolled to the switches | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testPictureStylesPageWithNoStyles` |
| Settings › LUTs | no styles, scrolled to the switches | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testPictureStylesPageAtTheLargestTextSizeAndRightToLeft` |
| Settings › LUTs | no styles, scrolled to the switches | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testPictureStylesPageAtTheLargestTextSizeAndRightToLeft` |
| Settings › Presets | Factory Defaults applied with the camera off, a note line with the warning mark | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetNoticesAreNoteLines` |
| Settings › Presets | Factory Defaults applied with the camera off, a note line with the warning mark | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testPresetNoticesAreNoteLines` |
| Settings › Presets | Factory Defaults applied, Undo offered, one preset saved | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetsSaveApplyUndoRenameAndDelete` |
| Settings › Presets | no saved presets | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetsSaveApplyUndoRenameAndDelete` |
| Settings › Presets | one saved preset (Street) | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testDeletePresetAsksFirst` |
| Settings › Presets | one saved preset (Street) | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testDeletePresetAsksFirst` |
| Settings › Presets | preset renamed | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetsSaveApplyUndoRenameAndDelete` |
| Settings › Presets | preset saved and applied | default | right to left | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testPresetsInRightToLeftLayout` |
| Settings › Presets | preset saved and applied | default | right to left | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetsInRightToLeftLayout` |
| Settings › Presets › Rename Preset | default | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetsSaveApplyUndoRenameAndDelete` |
| Settings › Presets › Save Preset | a name already in use, a note line under the field | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetNoticesAreNoteLines` |
| Settings › Presets › Save Preset | a name already in use, a note line under the field | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testPresetNoticesAreNoteLines` |
| Settings › Presets › Save Preset | default | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testPresetsSaveApplyUndoRenameAndDelete` |
| Settings › Save To | a drive chosen | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testPhotosAreSavedToADrive` |
| Settings › Shooting Modes | no lens known (four basic modes), scrolled to Interval | default | right to left | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShootingModesAtTheLargestTextSizeAndRightToLeft` |
| Settings › Shooting Modes | no lens known (four basic modes), scrolled to Interval | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testShootingModesAtTheLargestTextSizeAndRightToLeft` |
| Settings › Shooting Modes | scrolled to Interval | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testShootingModesHidesAModeFromTheRow` |
| Settings › Shooting Modes | Timer hidden (3 of 4) | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testShootingModesInNightModeIsAllRed` |
| Settings › Shooting Modes | Timer hidden (3 of 4) | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testShootingModesInNightModeIsAllRed` |
| Settings › Viewfinder Overlays | grid 4 × 4 and live readout on | largest | left to right | dark | iPad | all but contrast (iPad) | `OverlayUITests/testOverlaySettingsAtTheLargestTextSize` |
| Settings › Viewfinder Overlays | grid 4 × 4 and live readout on | largest | left to right | dark | iPhone | all | `OverlayUITests/testOverlaySettingsAtTheLargestTextSize` |
| Settings › Viewfinder Overlays | grid 4 × 4 and live readout on, scrolled down two swipes | largest | left to right | dark | iPad | all but contrast (iPad) | `OverlayUITests/testOverlaySettingsAtTheLargestTextSize` |
| Settings › Viewfinder Overlays | grid 4 × 4 and live readout on, scrolled down two swipes | largest | left to right | dark | iPhone | all | `OverlayUITests/testOverlaySettingsAtTheLargestTextSize` |
| Settings › Viewfinder Overlays | grid on, 4 × 4 style chosen, scrolled to the styles | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `OverlayUITests/testOverlaySettingsAndManualTools` |
| Settings › Viewfinder Overlays | grid on, 4 × 4 style chosen, scrolled to the styles | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `OverlayUITests/testOverlaySettingsAndManualTools` |
| Settings › Viewfinder Overlays | manual controls and live readout on | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `OverlayUITests/testOverlaySettingsAndManualTools` |
| Settings › Viewfinder Overlays | manual controls and live readout on | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `OverlayUITests/testOverlaySettingsAndManualTools` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | default | left to right | Night Mode | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testLevelExplanationSaysItTaps` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | default | left to right | Night Mode | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testLevelExplanationSaysItTaps` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | default | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testLevelExplanationNamesStraightUp` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testLevelExplanationSaysItTaps` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | default | left to right | dark | iPhone | all | `NopeAppUITests/testLevelExplanationNamesStraightUp` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testLevelExplanationSaysItTaps` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | default | right to left | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testLevelExplanationSaysItTaps` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | default | right to left | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testLevelExplanationSaysItTaps` |
| Settings › Viewfinder Overlays | scrolled to the Level explanation | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testLevelExplanationSaysItTaps` |
| Settings › Viewfinder Overlays | zebras on, 90% chosen | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `ExposureAidsUITests/testSettingsRowsAndManualTools` |
| Settings › Viewfinder Overlays | zebras on, 90% chosen | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `ExposureAidsUITests/testSettingsRowsAndManualTools` |
| Settings › Viewfinder Overlays | zebras on, scrolled to Zebra Level | largest | left to right | dark | iPad | all but contrast (iPad) | `ExposureAidsUITests/testSettingsRowsAtTheLargestTextSize` |
| Settings › Viewfinder Overlays | zebras on, scrolled to Zebra Level | largest | left to right | dark | iPhone | all | `ExposureAidsUITests/testSettingsRowsAtTheLargestTextSize` |
| Settings › Viewfinder Overlays › Zebra Level | Clipping chosen | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `ExposureAidsUITests/testSettingsRowsAndManualTools` |
| Settings › Viewfinder Overlays › Zebra Level | Clipping chosen | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `ExposureAidsUITests/testSettingsRowsAndManualTools` |
| Settings › When Sharing | As Saved chosen | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testWhenSharingRowAndPageOfferThreeChoices` |
| Settings › When Sharing | As Saved chosen | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testWhenSharingRowAndPageOfferThreeChoices` |
| Settings › When Sharing | Without Optional Details chosen | default | left to right | Night Mode | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testWhenSharingInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Settings › When Sharing | Without Optional Details chosen | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testWhenSharingInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Settings › When Sharing | Without Optional Details chosen | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testWhenSharingInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Settings › Video | the page | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testVideoRecordsAndReturnsToPhoto` |
| Settings › Video | the page | largest | left to right | dark | both | all | `NopeAppUITests/testVideoSettingsAtTheLargestTextSize` |
| Settings › Video | the Timecode and Sound rows, each in view | largest | left to right | dark | both | all | `NopeAppUITests/testVideoSettingsAtTheLargestTextSize` |
| Settings › Video | Record Run chosen, scrolled to Reset Record Run | default | left to right | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testRecordRunGoesOnFromTheLastVideo` |
| Settings › Video | Record Run chosen, scrolled to the note under it | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testRecordRunNoteGrowsAtEveryTextSize` |
| Settings › Video | Record Run chosen, scrolled to the heading after it | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testRecordRunRowsGrowAtEveryTextSize` |
| Settings › Video | the format choices | default | left to right | dark | both | all but Dynamic Type (default size) | `NopeAppUITests/testVideoRecordsAndReturnsToPhoto` |
| Settings › Video › Format | the page | largest | left to right | dark | iPhone | all | `NopeAppUITests/testVideoFormatPageAtTheLargestTextSize` |
| Settings › Video › Format | the page | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testVideoFormatPageAtTheLargestTextSize` |
| Settings › Video › Format | scrolled to Frame Rate | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testVideoFormatPageAtTheLargestTextSize` |
| Settings › Video › Save To | a drive chosen | default | left to right | dark | both | all | `NopeAppUITests/testVideoRecordsToADrive` |
| Settings › Video › Microphone | the page | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testVideoSettingsPagesPassAccessibilityAudits` |
| Settings › Video › Microphone | the page | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testVideoSettingsPagesPassAccessibilityAudits` |
| Settings › Video › Microphone | the page | largest | left to right | dark | iPhone | all | `NopeAppUITests/testVideoSettingsPagesAtTheLargestTextSize` |
| Settings › Video › Microphone | the page | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testVideoSettingsPagesAtTheLargestTextSize` |
| Settings › Video › Headphone Monitoring | the page | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testVideoSettingsPagesPassAccessibilityAudits` |
| Settings › Video › Headphone Monitoring | the page | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testVideoSettingsPagesPassAccessibilityAudits` |
| Settings › Video › Headphone Monitoring | the page | largest | left to right | dark | iPhone | all | `NopeAppUITests/testVideoSettingsPagesAtTheLargestTextSize` |
| Settings › Video › Headphone Monitoring | the page | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testVideoSettingsPagesAtTheLargestTextSize` |
| Settings › Video › Time-lapse | the page | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testVideoSettingsPagesPassAccessibilityAudits` |
| Settings › Video › Time-lapse | the page | default | left to right | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testVideoSettingsPagesPassAccessibilityAudits` |
| Settings › Video › Time-lapse | the page | largest | left to right | dark | iPhone | all | `NopeAppUITests/testVideoSettingsPagesAtTheLargestTextSize` |
| Settings › Video › Time-lapse | the page | largest | left to right | dark | iPad | all but contrast (iPad) | `NopeAppUITests/testVideoSettingsPagesAtTheLargestTextSize` |
| Settings › Video › Watch Haptics | the page | default | left to right | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testVideoSettingsPagesPassAccessibilityAudits` |
| Settings › Video › Watch Haptics | the page | largest | left to right | dark | iPhone | all | `NopeAppUITests/testVideoSettingsPagesAtTheLargestTextSize` |
| Share a Copy | neither option chosen, Continue unavailable | default | left to right | Night Mode | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Share a Copy | neither option chosen, Continue unavailable | default | left to right | Night Mode | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Share a Copy | neither option chosen, Continue unavailable | default | left to right | dark | both | all but Dynamic Type (test choice) | `NopeAppUITests/testAskEachTimeOffersBothWithNeitherChosen` |
| Share a Copy | neither option chosen, Continue unavailable | default | right to left | dark | iPad | all but Dynamic Type (default size), contrast (iPad) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Share a Copy | neither option chosen, Continue unavailable | default | right to left | dark | iPhone | all but Dynamic Type (default size) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Share a Copy | neither option chosen, Continue unavailable | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Share a Copy | Without Optional Details chosen, random file name | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testAskEachTimeOffersBothWithNeitherChosen` |
| Watch › Remote Shutter | camera ready, a bracket saved in part (3 of 5), scrolled to the Last photo row with its second line | largest | left to right | dark | watch | all | `NopeWatchUITests/testAPartSavedBracketsRowAtTheLargestTextSize` |
| Watch › Remote Shutter | camera ready, photo saved and signed, scrolled to the Delay row under Last photo | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheRowsAfterAPhotoAtTheLargestTextSize` |
| Watch › Remote Shutter | camera ready, photo saved and signed, scrolled to the Last photo row | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheRowsAfterAPhotoAtTheLargestTextSize` |
| Watch › Remote Shutter | can't reach your phone, Try Again after the watch stopped asking | default | left to right | dark | watch | all | `NopeWatchUITests/testTheTryAgainRow` |
| Watch › Remote Shutter | can't reach your phone, Try Again after the watch stopped asking, scrolled to it | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheTryAgainRow` |
| Watch › Remote Shutter | connecting, scrolled to the Delay row | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheDelayRowWhileConnectingAtTheLargestTextSize` |
| Without Optional Details | Making the copy…, Continue unavailable | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testMakingTheCopyShowsProgressWithContinueUnavailable` |
| Without Optional Details | Making the copy…, Continue unavailable | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testMakingTheCopyShowsProgressWithContinueUnavailable` |
| Without Optional Details | not shared: the copy couldn't be checked | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testACopyThatCantBeMadeOrCheckedSharesNothing` |
| Without Optional Details | not shared: the copy couldn't be checked | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testACopyThatCantBeMadeOrCheckedSharesNothing` |
| Without Optional Details | not shared: the copy couldn't be made | default | left to right | dark | iPad | all but Dynamic Type (test choice), contrast (iPad) | `NopeAppUITests/testACopyThatCantBeMadeOrCheckedSharesNothing` |
| Without Optional Details | not shared: the copy couldn't be made | default | left to right | dark | iPhone | all but Dynamic Type (test choice) | `NopeAppUITests/testACopyThatCantBeMadeOrCheckedSharesNothing` |
| Without Optional Details | summary scrolled to What Stays | default | left to right | Night Mode | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Without Optional Details | summary scrolled to What Stays | default | left to right | dark | both | all but Dynamic Type (test choice), contrast (after a scroll) | `NopeAppUITests/testWithoutOptionalDetailsShowsTheSummaryAndSharesTheCopy` |
| Without Optional Details | summary scrolled to What Stays | default | right to left | dark | both | all but Dynamic Type (default size), contrast (after a scroll) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Without Optional Details | summary scrolled to What Stays | largest | left to right | dark | both | all but contrast (after a scroll) | `NopeAppUITests/testShareScreensInNightModeAtTheLargestTextSizeAndRightToLeft` |
| Watch › Delay | default | default | left to right | dark | watch | all | `NopeWatchUITests/testTheDelayIsAPushedList` |
| Watch › Delay | default | default | right to left | dark | watch | all | `NopeWatchUITests/testRightToLeft` |
| Watch › Delay | default | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheDelayListAtTheLargestTextSize` |
| Watch › Delay | double-length text | default | left to right | dark | watch | all | `NopeWatchUITests/testDoubleLengthText` |
| Watch › Delay | scrolled to 10 seconds | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheDelayListAtTheLargestTextSize` |
| Watch › Last Burst | burst ended by the lost link | default | left to right | dark | watch | all | `NopeWatchUITests/testABurstEndedByTheLostLinkSaysWhyInTheSheet` |
| Watch › Last Burst | burst saved and signed | default | left to right | dark | watch | all | `NopeWatchUITests/testStartBurstAndStop` |
| Watch › Last Burst | burst saved, not all signed (signing failed) | default | left to right | dark | watch | all | `NopeWatchUITests/testABurstNotAllSignedSaysWhy` |
| Watch › Last Burst | burst saved, not all signed (signing off) | default | left to right | dark | watch | all | `NopeWatchUITests/testABurstNotAllSignedSaysWhy` |
| Watch › Last Photo | camera busy, no photo taken | default | left to right | dark | watch | all | `NopeWatchUITests/testTheSheetNamesTheReasonForEachUnsignedCase` |
| Watch › Last Photo | photo not confirmed | default | left to right | dark | watch | all | `NopeWatchUITests/testAPhotoNotConfirmedPointsToThePhone` |
| Watch › Last Photo | photo not saved | default | left to right | dark | watch | all | `NopeWatchUITests/testTheSheetNamesTheReasonForEachUnsignedCase` |
| Watch › Last Photo | photo saved and signed | default | left to right | dark | watch | all | `NopeWatchUITests/testTheSheetNamesTheReasonForEachUnsignedCase` |
| Watch › Last Photo | photo saved and signed, scrolled to the result | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheLargestTextSizeHasNoBottomBar` |
| Watch › Last Photo | photo saved, not signed (no reason) | default | left to right | dark | watch | all | `NopeWatchUITests/testTheSheetNamesTheReasonForEachUnsignedCase` |
| Watch › Last Photo | photo saved, not signed (signing failed) | default | left to right | dark | watch | all | `NopeWatchUITests/testTheSheetNamesTheReasonForEachUnsignedCase` |
| Watch › Last Photo | photo saved, not signed (signing off) | default | left to right | dark | watch | all | `NopeWatchUITests/testTheSheetNamesTheReasonForEachUnsignedCase` |
| Watch › Last Photo | recording stopped | default | left to right | dark | watch | all | `NopeWatchUITests/testARecordingThatStoppedWarnsUntilItIsSeen` |
| Watch › Last Photo | several photos saved, not all signed (signing failed) | default | left to right | dark | watch | all | `NopeWatchUITests/testTheSheetNamesTheReasonForEachUnsignedCase` |
| Watch › Last Photo | video not signed (signing failed) | default | left to right | dark | watch | all | `NopeWatchUITests/testAVideoNotSignedSaysWhy` |
| Watch › Last Photo | video with missing frames | default | left to right | dark | watch | all | `NopeWatchUITests/testMissingFramesAreSaid` |
| Watch › Last Photo | video saved and signed | default | left to right | dark | watch | all | `NopeWatchUITests/testStartRecordingAndStop` |
| Watch › Remote Shutter | burst countdown | default | left to right | dark | watch | all | `NopeWatchUITests/testADelayedBurstCountsDownAndCanBeCancelled` |
| Watch › Remote Shutter | burst ready | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | burst ready | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | burst ready, 10-second delay chosen | default | left to right | dark | watch | all | `NopeWatchUITests/testADelayedBurstCountsDownAndCanBeCancelled` |
| Watch › Remote Shutter | burst ready, burst saved and signed | default | left to right | dark | watch | all | `NopeWatchUITests/testStartBurstAndStop` |
| Watch › Remote Shutter | burst running | default | left to right | dark | watch | all | `NopeWatchUITests/testStartBurstAndStop` |
| Watch › Remote Shutter | burst running | largest | left to right | dark | watch | all | `NopeWatchUITests/testARunningBurstAtTheLargestTextSize` |
| Watch › Remote Shutter | burst running, can't reach your phone | default | left to right | dark | watch | all | `NopeWatchUITests/testALostLinkDuringABurstSaysThePhoneEndsIt` |
| Watch › Remote Shutter | burst running, scrolled to Delay | largest | left to right | dark | watch | all | `NopeWatchUITests/testARunningBurstAtTheLargestTextSize` |
| Watch › Remote Shutter | burst stopped, saving | default | left to right | dark | watch | all | `NopeWatchUITests/testAStoppedBurstSavingKeepsStartBurstUnavailable` |
| Watch › Remote Shutter | camera access is off | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | camera access is off | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | camera access needed | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | camera access needed | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | camera busy, no photo taken | default | left to right | dark | watch | all | `NopeWatchUITests/testABusyPhoneTakesNothing` |
| Watch › Remote Shutter | camera not available | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | camera not available | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | camera not available after a photo, no photo taken | default | left to right | dark | watch | all | `NopeWatchUITests/testAWarningAfterAPhotoKeepsTheResultAsTheChip` |
| Watch › Remote Shutter | camera ready | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | camera ready | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | camera ready, double-length text | default | left to right | dark | watch | all | `NopeWatchUITests/testDoubleLengthText` |
| Watch › Remote Shutter | camera ready, double-length text | default | right to left | dark | watch | all | `NopeWatchUITests/testDoubleLengthText` |
| Watch › Remote Shutter | camera ready, photo saved and signed | default | left to right | dark | watch | all | `NopeWatchUITests/testTheShutterTakesASignedPhoto` |
| Watch › Remote Shutter | camera ready, photo saved and signed | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheLargestTextSizePassesTheAudit` |
| Watch › Remote Shutter | camera ready, photo saved and signed, scrolled to the last result | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheLargestTextSizeHasNoBottomBar` |
| Watch › Remote Shutter | can't reach your phone | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | can't reach your phone | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | can't reach your phone, double-length text | default | left to right | dark | watch | all | `NopeWatchUITests/testDoubleLengthText` |
| Watch › Remote Shutter | can't reach your phone, scrolled to Delay | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheLargestTextSizeScrollsToEveryControl` |
| Watch › Remote Shutter | connecting | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | connecting | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | different versions | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | different versions | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | different versions, after a tap on the shutter | default | left to right | dark | watch | all | `NopeWatchUITests/testDifferentVersionsAskForAnUpdate` |
| Watch › Remote Shutter | no camera to use | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | no camera to use | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | part of a bracket saved (3 of 5) | default | left to right | dark | watch | all | `NopeWatchUITests/testAPartSavedBracketSaysHowManyWereSaved` |
| Watch › Remote Shutter | photo countdown | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | photo countdown | largest | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateAtTheLargestTextSize` |
| Watch › Remote Shutter | photo countdown, scrolled to Delay | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheLargestTextSizeScrollsToEveryControl` |
| Watch › Remote Shutter | photo not confirmed | default | left to right | dark | watch | all | `NopeWatchUITests/testAPhotoNotConfirmedPointsToThePhone` |
| Watch › Remote Shutter | photo not saved | default | left to right | dark | watch | all | `NopeWatchUITests/testAPhotoNotSavedPointsToThePhone` |
| Watch › Remote Shutter | photo saved, not signed (no reason) | default | left to right | dark | watch | all | `NopeWatchUITests/testSavedNotSignedWithoutAReasonKeepsTheWarning` |
| Watch › Remote Shutter | photo saved, not signed (signing failed) | default | left to right | dark | watch | all | `NopeWatchUITests/testAnUnsignedPhotoIsAWarning` |
| Watch › Remote Shutter | photo saved, not signed (signing off) | default | left to right | dark | watch | all | `NopeWatchUITests/testSavedNotSignedWithSigningOffIsPlainStatus` |
| Watch › Remote Shutter | photo saved, not signed (signing off) | default | right to left | dark | watch | all | `NopeWatchUITests/testRightToLeft` |
| Watch › Remote Shutter | recording stopped | default | left to right | dark | watch | all | `NopeWatchUITests/testARecordingThatStoppedWarnsUntilItIsSeen` |
| Watch › Remote Shutter | recording | default | left to right | dark | watch | all | `NopeWatchUITests/testStartRecordingAndStop` |
| Watch › Remote Shutter | recording | largest | left to right | dark | watch | all | `NopeWatchUITests/testTheRecordingScreenInNightModeAndAtTheLargestTextSize` |
| Watch › Remote Shutter | recording paused on the phone | default | left to right | dark | watch | all | `NopeWatchUITests/testAPausedRecordingSaysSo` |
| Watch › Remote Shutter | recording, the phone in Night Mode | default | left to right | dark | watch | all | `NopeWatchUITests/testTheRecordingScreenInNightModeAndAtTheLargestTextSize` |
| Watch › Remote Shutter | saving a video | default | left to right | dark | watch | all | `NopeWatchUITests/testSavingAVideoKeepsStartRecordingUnavailable` |
| Watch › Remote Shutter | several photos saved and signed | default | left to right | dark | watch | all | `NopeWatchUITests/testSeveralPhotosSavedAndSigned` |
| Watch › Remote Shutter | several photos saved, not all signed (signing failed) | default | left to right | dark | watch | all | `NopeWatchUITests/testSeveralPhotosSavedNotAllSigned` |
| Watch › Remote Shutter | several photos saved, not all signed (signing off) | default | left to right | dark | watch | all | `NopeWatchUITests/testSeveralPhotosSavedNotAllSigned` |
| Watch › Remote Shutter | taking photo | default | left to right | dark | watch | all | `NopeWatchUITests/testEveryStateShowsOneStatusAndNothingIsCut` |
| Watch › Remote Shutter | time-lapse ready | default | left to right | dark | watch | all | `NopeWatchUITests/testVideoReadyStates` |
| Watch › Remote Shutter | video ready | default | left to right | dark | watch | all | `NopeWatchUITests/testVideoReadyStates` |
| Watch › Remote Shutter | video ready, no sound | default | left to right | dark | watch | all | `NopeWatchUITests/testVideoReadyStates` |
<!-- audit-coverage:end -->

## Documentation

```sh
scripts/check-docs.sh DerivedData          # check
scripts/check-docs.sh DerivedData --write  # update docs/api/ after changing a doc comment
```

It builds the DocC documentation with warnings as errors, fails if a public or internal symbol
has no DocC comment of its own, and fails if `docs/api/` doesn't match the code.

## Continuous integration

`.github/workflows/build.yml` runs on GitHub-hosted runners with the `xcode-27` image and Xcode
27.2 (the image's default is 27.1; the workflow selects 27.2 through `DEVELOPER_DIR` to match
the local toolchain). Its first job, `scope`, decides whether the change needs the jobs on macOS
runners at all ("Which changes run which jobs", below). Jobs:

| Job | What it runs |
|---|---|
| `scope` | `scripts/ci-scope.sh` on an Ubuntu runner: classifies the changed paths and decides a full run or a light run |
| `unit-tests-run` | Coverage gate tests, the tag dumper's TIFF walker test, NopeKit unit tests on the iOS 27.2 Simulator (they also write and upload the file compatibility fixtures), the coverage gate, the store page tool's tests (`Tools/StorePage`, recorded responses only) |
| `release-checks` | The Release builds of `Tools/NopeSigningLinkCheck` and the app for a device, checked for networking code, Debug-only tools and the bundled notices, and the normal build that fetches the published C2PA library; beside the tests, not before them (issue #280) |
| `unit-tests` | Passes when `unit-tests-run` and `release-checks` passed, or when the scope said the change doesn't need them; a required status check |
| `ui-build` | Builds the app and the UI tests once (`build-for-testing`) and uploads the test run and the apps |
| `ui-tests 1/8` … `8/8` | The UI tests with accessibility audits on the iPhone 18 Pro Simulator, one shard per job (`test-without-building`) |
| `ui-tests-ipad 1/7` … `7/7` | The same tests in seven shards on the iPad Air 11-inch (M4) Simulator |
| `ui-tests planned <device> <part>` | On a draft, or when some UI tests already passed on the same app and tests, in place of the shards: the tests that are left, in parts of at most about a shard ("Draft pull requests and tests that already passed") |
| `ui-tests hot <device> <part>` | Only for a hot release, in place of the shards: the smoke tests and the tests the change can affect, in parts of about an hour ("Hot release runs", issue #384) |
| `ui-tests`, `ui-tests-ipad` | Pass when every iPhone (iPad) shard passed, when the scope said the change doesn't need them, or else with a valid proof from the owner's Mac (below); both are required status checks |
| `file-compat` | The pinned c2patool and exiftool (`scripts/install-file-validators.sh`) on the fixtures from `unit-tests-run`; both are required (see "File compatibility") |
| `ui-build-watch` | Builds the watch app and its UI tests once (`NopeWatch` scheme, `build-for-testing` for a generic watchOS Simulator) for the watch shards |
| `ui-tests-watch 1/2`, `2/2` | The Apple Watch app's UI tests with accessibility audits on the Apple Watch Series 12 (46mm) Simulator, one shard per job (`test-without-building`; "The watch UI test shards") |
| `ui-tests-watch 1/2 (second runner)`, `2/2 (second runner)` | A shard again, only when its first job's runner was lost before the job ended |
| `ui-tests-watch` | Passes when every watch shard passed, on its runner or on a second one, when the scope said the change doesn't need them, or else with a valid proof from the owner's Mac (below); a required status check |
| `docs-run` | `scripts/check-docs.sh` |
| `docs` | Passes when `docs-run` passed, or when the scope said the change doesn't need it; a required status check |
| `package-consumer` | `Tools/PackageConsumer` built for a generic iOS device (`xcodebuild build -scheme PackageConsumer` in that folder), against the published C2PA library: an outside project with plain imports of the six products, which fails to build when the stable tier loses something it uses (`docs/PACKAGE.md`; issue #202). No Simulator. Not a required check yet |
| `example-app` | `Examples/ExampleCamera` built for a generic iOS device against the published C2PA library, then `scripts/check-brand.sh --products` on the built `ExampleCamera.app`: no "Photivra" or "Nope Camera" in any file of the product (issue #206). No Simulator. Not a required check yet |

`.github/workflows/repo-checks.yml` (`repo-checks`) runs the quick checks above on every pull
request and push to `main`, whatever the scope.

The ruleset on `main` requires `repo-checks`, `unit-tests`, `ui-tests`, `ui-tests-ipad`,
`ui-tests-watch` and `docs` (since 2026-11-22; before, only `repo-checks`, `unit-tests`,
`ui-tests` and `docs`). `file-compat` is not required. Read them before merging a
release.

`package-consumer` and `example-app` (1.2.0, issues #202 and #206) are not required checks yet.
They are work jobs: they run on every full run and are skipped on a light one, and no reporting
job needs them, so neither can fail a required check. Making them required is the maintainer's
step in the 1.2.0 release pull request (`docs/plans/1.2.0-developer-base.md`, section 7); the
ruleset then lists them by these names. `scripts/test-workflows.sh` checks that no reporting job
needs them until then.

Four steps added after the last `build` run on GitHub were run locally first, on 2026-11-22 on
`int-1.0.0` with the final review's fixes: the Release build's `strings` check for Debug-only
tools (all four binaries clean) and its networking check; `scripts/check-launch-screen.sh` on the
built Debug and Release apps; `scripts/check-docs.sh` with its DocC build (100% documented,
`docs/api/` matching); and the `site` workflow's steps, `npm ci --ignore-scripts`,
`scripts/test-check-site.sh` (90 passed) and `scripts/check-site.sh --preview`, whose site checks,
browser and axe checks and Lighthouse floors passed in a copy with
`site/content/accessibility.json`'s "Last updated" set to the day its text changed (the branch
keeps the earlier date until the release pull request's last push, `docs/RELEASING.md`, so the
build stops at that date rule until then). The Nu HTML Checker step wasn't run locally
(it needs Java, which that Mac doesn't have); it runs in the workflow.

The jobs use the iOS 27.2 and watchOS 27.2 Simulators. CI has no iOS 26 or watchOS 26 job since
issue #280 (the maintainer's decision of 2026-12-16): from 2026-11-29 every run of
`unit-tests (iOS 26)` failed before a test ran, with "iPhone 17 Pro's iOS Simulator (null)
doesn't match NopeUITests's iOS Simulator 26.0 deployment target" for each test target, although
the runtime had been downloaded, was ready and the Simulator was listed as available (for example
runs 49577634328, 49658178288 and 49724539645); the same tests ran on iOS 26.5 on the
maintainer's Mac. The four jobs (`unit-tests (iOS 26)`, `ui-tests 1/6 (iOS 26)`,
`ui-tests-watch (watchOS 26)` and `oldest-os`, none of them required) took up to four runner hours
a run and tested nothing. Each release now runs the iOS 26 tests on the Mac (docs/RELEASING.md;
"The iOS 27 APIs and their iOS 26 fallbacks"). The rest of this section and "A runner problem on
the oldest-OS jobs" below describe the removed jobs as they were; the scripts stay, since
`scripts/run-all-tests.sh --oldest-os` uses them on the Mac. The app
supports iOS, iPadOS and watchOS 26 and 27 (issue #78). The `xcode-27` image has no iOS 26 or
watchOS 26 Simulator runtime, and the `macos-26` image, which has them, has no Xcode 27, which
the app needs (it uses iOS 27 APIs behind `#available(iOS 27, *)` checks). So the three iOS
and watchOS 26 jobs run on the `xcode-27` image and first add the runtime they need with
`scripts/add-simulator-runtime.sh <iOS|watchOS> 26.5 <device type> <name>`: when the runtime
isn't installed it downloads Apple's with `xcodebuild -downloadPlatform <platform>
-buildVersion 26.5 -architectureVariant arm64` (once more if that fails), waits until the
runtime is ready (its disk image Ready and the runtime available, up to 300 seconds), then
creates the Simulator when it isn't there, confirms that simctl lists it as available, and prints
its identifier. Its simctl calls each have a
two-minute limit and are tried once more; when both tries fail it says so and fails the step. 26.5 (iOS 23F77, watchOS 23T570) is
the newest 26.x runtime in Apple's Simulator runtime index as of 2026-11-18; the version is
`OLDEST_OS` in `build.yml`. The runtimes (8.5 GB for iOS, 4 GB for watchOS) aren't cached:
they don't fit the repository's cache, so each of those jobs downloads one (about 10 minutes,
counted in their time limits). The iPhone 17 Pro and Apple Watch Series 11 are used because
the iPhone 18 Pro and Apple Watch Series 12 Simulators need the 27 runtimes; the watch app runs
with a simulated phone, so the watch needs no paired iPhone. Checked locally on 2026-11-19
with the 26.5 runtimes: the watch UI tests passed on an Apple Watch Series 11 (46mm) with
watchOS 26.5, and on an iPhone 17 Pro with iOS 26.5 the first start, Honesty and focus fade
tests passed. On iOS 26.5 the Simulator reports a SwiftUI `Link` in the About form as a button,
not a link (on iOS 27.2 the same build reports a link), so `app.links[…]` didn't find the
privacy policy or source code link and `testSourceCodeIsAnHTTPSLink` and
`testPrivacyPolicyIsAnHTTPSLink` failed there. Each of the three About links now adds the link
trait and removes the button trait (`.accessibilityAddTraits(.isLink)` and
`.accessibilityRemoveTraits(.isButton)`; adding the link trait alone leaves a button on 26.5),
and both tests, with the Rate or Review link tests, pass on iOS 26.5 and 27.2 (checked locally
on 2026-11-19). Whether VoiceOver on an iOS 26 device says "link" is a device check below. With
the deployment target at
26.0, the compiler also rejects any API newer than iOS or watchOS 26 that isn't behind an
`#available` check. Running on a version 26 device is part of the on-device checks below.

### Which changes run which jobs

A pull request that changes only documents, store text or the site doesn't need the build, the
unit tests, the UI tests or the DocC build, so `build.yml` skips them for it (issue #85). The
`scope` job decides this in seconds on an Ubuntu runner with `scripts/ci-scope.sh <base> <head>`.
It lists the paths the pull request changes (`git diff --name-only -z --no-renames
<base>...<head>`, so a moved file counts at its old and its new path), gives each the group of the
first matching rule in the base commit's `scripts/ci-scope-rules.txt` (a pull request that changes the
rules is judged by the merged ones), and sets its one output, `app`, to `true` (a
full run) or `false` (a light run). Its job summary lists each path with its group (escaped, in a
code block, at most 200) and the reason for the result.

| Group | Paths | Run |
|---|---|---|
| app | `Sources/`, `App/`, `Tests/`, `Tools/`, `Examples/` (with its Markdown files), `Vendor/`, `Config/`, `security/`, `Package.swift`, `Package.resolved`, any `*.xcodeproj`, `*.xcstrings`, `*.xcassets` or `*.docc`, `docs/api/`, and the files the unit tests read: `LICENSE`, `NOTICE`, `docs/design/tokens.md`, `manual/` | full |
| ci | `.github/`, `scripts/` (except the site and store scripts below) | full |
| docs | the rest of `docs/`, any other `*.md`, `llms.txt` | light |
| store | `store/`, `scripts/check-store.sh` and `scripts/test-check-store.sh` (the repository checks run them on every pull request) | light |
| site | `site/` (the `site` workflow has its own checks), `scripts/preview-site.sh` (it serves the built site locally and changes no build), and the scripts that only the website uses: `build-site.py`, `check-site.sh`, `site_checks.py`, `site_manual.py`, `site_api.py`, `site_release_guard.py`, `site_style_chart.py`, `test-check-site.sh`, `test_check_site.py`, `test_site_api.py`, `test_site_style_chart.py`, `site_file_data.py`, `test_site_file_data.py` (issue #280; the pages workflow runs them) | light |
| none | anything else | full |

The run is light only when every changed path is in a light group. It is always full:

- on a push to `main`;
- on the release pull request: a pull request to `main` from a branch named `release-*`,
  `release/*` or `int-*`, so a release is never merged on a light run;
- when the pull request has the label `ci:full`;
- when the base or head commit is missing, the diff fails or is empty, the rules or the labels
  can't be read, or the scope job fails or is canceled: every job then runs.

On a light run the jobs that do the work are skipped, and the required checks keep their names
and report: `unit-tests`, `docs`, `ui-tests`, `ui-tests-ipad` and `ui-tests-watch` each
run `scripts/ci-required.sh`, which writes one line in the job summary, "Ran and passed" or "Not
needed for this change: only documents, store text or the site changed". A work job that failed
or was canceled always fails its check, and so does work that was skipped on a full run (for
example after `scope` failed). The three UI checks still accept a proof from the owner's Mac
when their shards didn't pass (below). The DocC build follows the same rule: documents alone
can't change its result, and a change to Swift sources, a `.docc` catalog or `docs/api/` is a
full run. The workflow has no `paths` filter, because a workflow that doesn't run leaves its
required checks waiting.

To force a full run, add the label `ci:full` to the pull request and push a commit or re-run all
jobs of the `build` workflow: the scope job reads the labels again when it runs. To see what a
branch would run before pushing it:

```sh
NOPE_CI_EVENT=pull_request NOPE_CI_BASE_REF=main NOPE_CI_HEAD_REF=my-branch \
  scripts/ci-scope.sh origin/main HEAD    # prints app=true or app=false; the summary goes to standard error
```

`scripts/test-ci-scope.sh` (in `repo-checks`) tests the rules, the full-run cases, untrusted path
names and the reporting script, and fails when a job of `build.yml` doesn't need `scope`, or is
neither a job that is skipped on a light run nor a reporting job that runs `ci-required.sh`. A new
job in `build.yml` follows one of the two patterns. A unit test that starts reading another file
outside the app folders adds that file to the app group of the rules. `package-consumer` and `example-app` run
on every full run; what they read (`Sources/`, `Package.swift`, `Tools/PackageConsumer/`,
`Examples/`, and `scripts/check-brand.sh` and `scripts/third_party_notices.py`) is all in a
full-run group, and the test has a case for each (issues #202, #206).

**Not yet shown on GitHub.** The job conditions, outputs and reporting jobs can only be proven
in a real run, and `scripts/test-ci-scope.sh` has run only with macOS's bash 3.2 so far
(`repo-checks` runs it with the Ubuntu runner's bash 5). On the first pull requests after this
reached `main`, check: the scope job's summary; on a documents-only pull request, that the macOS
jobs are skipped and the five reporting jobs (`unit-tests`, `ui-tests`, `ui-tests-ipad`,
`ui-tests-watch`, `docs`) pass with "Not needed for this change"; on a full
run, that each says "Ran and passed"; and that the `main` ruleset still sees `unit-tests` and
`docs`, which now run on Ubuntu, as the same required checks. Record the runs here.

#### What each job reads and how long it takes (issue #280)

Times are from run 49724539645 (`main`, 2026-12-16, the C2PA library reused from the cache) and
run 49658178288 (2026-12-15, the library built). Before issue #280 every job but `scope` waited
for `c2pa-lib`, which took 14 to 18 minutes even with the library reused, because its Release builds
of the app read the app's sources; those builds are now `release-checks`, beside the tests.

| Job | Reads | Time |
|---|---|---|
| `scope` | the changed paths, the Mac proof status, the previous head's run | under 1 minute |
| `release-checks` | the app, the package, `Tools/NopeSigningLinkCheck`, `Config/`, `Vendor/` | about 15 (the moved steps took 14.5 in run 49658178288) |
| `unit-tests-run` | `Sources/`, `Tests/`, the package, `Vendor/`, `Tools/StorePage`, the coverage scripts | 20 to 23 |
| `ui-build` | the app, the package, `Config/`, `Vendor/` | 7 to 8 |
| `ui-tests 1/8` … `8/8`, `ui-tests-ipad 1/7` … `7/7` | the build and `App/NopeAppUITests` | 119 to 136 each in nine and seven shards (listed times); eight and seven since 1.3.0 |
| `ui-build-watch` | the watch app and its tests | 11 to 18 (the build step in runs 49959345634 and 49976211729) |
| `ui-tests-watch 1/2`, `2/2` | the watch build and `App/NopeWatchUITests` | about 11 minutes of tests each (listed times) and setup |
| `docs-run` | `Sources/`, `App/NopeUI`, the `.docc` catalogs, `docs/api/` | 9 (2026-12-24, since `check-docs.sh` leaves out inherited members; 36 to 45 before) |
| `package-consumer` | the package, `Vendor/`, `Tools/PackageConsumer/` | 3 (run 51633150179); 26 seconds on the Mac (2026-12-20, new derived data, Xcode 27.3) |
| `example-app` | the package, `Vendor/`, `Examples/ExampleCamera/`, `scripts/check-brand.sh`, `scripts/third_party_notices.py` | 4 (run 51633150179); 43 seconds for the build on the Mac (2026-12-20) |
| `file-compat` | the fixtures from `unit-tests-run` | 1 to 2 |
| reporting jobs | the results above | under 1 minute each |

A change of documents, store text or the site alone is a light run: `scope` and the reporting
jobs, about 1 minute of runner time (run 49928456321). A UI test that already passed on the
same app and tests isn't repeated ("Draft pull requests and tests that already passed"). Every other change to an app input runs every
job above; skipping `unit-tests-run` or `docs-run` when their own inputs are unchanged is still
open in issue #280.

### The Mac proof and the smoke tests

The full UI suite runs once on a release's final commit, on the owner's Mac, and GitHub doesn't run
it again on the same inputs. `scripts/owner-mac-ui-proof.sh` runs every iPhone and iPad shard and
the watch tests in a clean checkout of the pushed commit, and posts the `ui-tests (owner Mac)`
status only when all of them passed (how to run it is in the next section). The iPhone and iPad
shards run at the same time, on two Simulators; a failing shard doesn't stop the run, so its end
lists every failed shard at once.

When a pull request's CI run starts, the `scope` job runs `scripts/mac-proof-probe.sh`. It looks
for a valid proof (the same check as below) on the pull request's head, then on its earlier
commits, newest first: the content key is always the checked-out commit's, so a later commit that
changed only documents or workflows keeps the proof. With a valid proof, on a run that needs the
macOS jobs:

- the iPhone and iPad shards and the watch jobs are skipped;
- `ui-tests smoke` runs the tests in `scripts/ui-smoke-tests.txt` on GitHub's iPhone Simulator: one
  quick test of each main area (the camera, a saved photo, Settings, the viewer, Q, Help, sharing,
  the Light Meter, presets, Burst, Night Mode, the overlays, zebras and a Shortcut), so a clean
  runner still builds, launches and saves;
- `ui-tests` fails unless the smoke tests passed (`scripts/ui-smoke-tests.sh require`; a light
  run of documents, store text or the site needs none), and the three UI checks pass on the proof;
- everything else runs as usual: `repo-checks`, the unit tests with coverage, `docs`,
  `release-checks`, `ui-build` and `file-compat`.

On the push to `main` after a squash merge, the probe looks up the merged pull request's head and
uses its proof when the content key still matches, so the merge doesn't run the shards again.
Without a valid proof, or on any error, the probe answers no and the shards run as before. The
smoke list is checked in `repo-checks` (`scripts/ui-smoke-tests.sh check`: every test is in the
shard list, none twice, at most 20). The probe, the smoke list and the affected-tests files are not
content-key inputs, so changing them keeps a proof valid.

### A test-only fix after a failed run (issue #329)

When the full proof of a commit fails on a test bug, not an app bug, and the next commit fixes only
tests, the Mac runs only the fixed tests and its proof counts in full for the new commit:

```sh
scripts/owner-mac-ui-proof.sh                  # on commit A: fails, and keeps a record of the run
# fix the tests, commit B, push it
scripts/owner-mac-ui-proof.sh --after <A> --dry-run
scripts/owner-mac-ui-proof.sh --after <A>     # runs the chosen tests; posts on B when they pass
```

- **The record.** Each full run that reaches the watch tests writes
  `~/.nope-proof-records/<commit>` (`NOPE_PROOF_RECORDS`; outside the repository): the content key,
  `complete yes` only when every shard and the watch tests left per-test results, every failed
  shard names a failed test and no test was cut short, and each test that failed or passed only on
  a second try (`scripts/test_only_fix.py failed`).
- **When B qualifies** (`scripts/test_only_fix.py decide`): A's record is complete with at least
  one failed test; A and B have the same content key without the test sources
  (`scripts/ui-content-key.sh --without-tests`; `Tests/`, the four test folders of `App/`,
  `scripts/ui-test-shards.txt` and `scripts/audit-coverage-baseline.txt` are left out), so they build
  the same app, while documents may change too; B changes every failed test, in its own function or in
  something it uses, and the test runs again on B (a failed test of a UI test target that a targeted
  run leaves out needs the full run); and the change is inside named declarations. Anything else stops
  before a build: run the full proof.
- **What runs.** Each failed UI test and each one whose own code B changes, helpers that only its own
  file uses included (`scripts/changed_tests.py`), once, without retry, on the iPhone and then the
  iPad Simulator, and all watch tests when B changes one of them. Their accessibility audits run with
  them. A failure posts nothing. Every other result of A is kept, also when B changed a helper that
  several test files share.
- **The proof.** On success it posts `ui-tests (owner Mac)` on B with B's own content key
  ("Targeted after <A>: <n> UI tests passed; key <key>"), so `scripts/check-owner-mac-proof.sh`,
  the probe and the squash merge's run on `main` accept it as they accept a full proof. Only the
  script posts it, after its run passed. When a kept result used a shared helper that B changed, the
  description starts "Test fix after" instead: the proof counts on the pull request, and the run on
  `main` after the merge runs the full suite.
- **Unit tests and coverage** are unchanged: CI's `unit-tests` runs them all on B, with the
  coverage gate.

On GitHub's runners the next section's rules apply instead.
`scripts/test-test-only-fix.sh` (in `repo-checks`) and `scripts/test-owner-mac-proof.sh` cover each
rule with a passing and a failing case.

A run's per-test results name a UI test `Class/testName`, and `-only-testing` needs
`Target/Class/testName`. `decide` adds the target from the `App/<Target>/` folder of the changed
file that defines the failed test. Before this, a failed test of the class `NopeAppUITests` was
listed a second time without its target (an id that selects nothing), and the watch tests were
chosen only when the failed test's class had the watch target's name.

**Measured, 2026-12-17 (the 1.2.0 testing fixes).** Base c522abe4, where
`testTheAstroSwitchIsDisabledWhileTheFramesRun` failed on iOS 26.5; head 3489455e, which changes
only `App/NopeAppUITests/AstroUITests.swift`. `decide` chose 9 tests (that file's), without the
watch tests. On the maintainer's Mac (Xcode 27.3, iOS 27.2 Simulators), run by hand as the proof
runs them, with a clean build:

| Step | Time |
|---|---|
| `build-for-testing` of `NopeApp` | 70 s |
| 9 tests on iPhone 18 Pro | 276 s (xcodebuild: 9 executed, 0 failures) |
| 9 tests on iPad Air 11-inch (M4) | 273 s (9 executed, 0 failures) |
| Total | 619 s, about 10 minutes |

For comparison, measured full runs: on the same Mac, the first iPhone shard alone (147 tests on
iOS 26.5) took 85 min 15 s. On GitHub's runners, build run 49724693633 (710e7a1c, 2026-12-16)
ran `ui-build` from 12:07 UTC and its last UI shard ended at 03:40 UTC the next day, 15 h 33 min
in all; its two iPad shards that passed took 2 h 53 min and 2 h 59 min each, and the six iPhone
shards were canceled after about 2 h 30 min each. The proof (`scripts/owner-mac-ui-proof.sh
--after`) itself was not run: it requires Xcode 27.2, and the Mac had 27.3.

### Draft pull requests and tests that already passed

Two rules keep GitHub's runners from repeating the UI suite (the maintainer's decision of
2026-12-25). `scripts/ui_test_plan.py plan`, in the scope job, applies both. The unit tests with the
coverage gate, `docs`, the C2PA library, `release-checks`, `ui-build` and `file-compat` aren't
reduced by either.

**A draft runs what its change can affect.** Open a pull request as a draft while commits are still
coming, and mark it ready for review on its final commit.

- A push to a draft runs the smoke tests and the tests `scripts/affected_tests.py` chooses, on each
  device. When the change can affect every screen, only the smoke tests run. A changed text counts as
  a change to its screens ("When only texts change").
- Marking it ready starts a run of the full suite, less what already passed. So does every later push
  to a pull request that is ready, until a full run has finished ("A fix of the app after the full
  run", below). The label `ci:full` gives a draft the full suite too.
- A draft's checks are named `ui-tests (draft)`, `ui-tests-ipad (draft)` and `ui-tests-watch (draft)`.
  The ruleset's `ui-tests`, `ui-tests-ipad` and `ui-tests-watch` aren't reported until the pull
  request is ready, so a reduced run can't let it merge.

**A test that passed isn't repeated on the same app and tests.** Every run records what its UI tests
build from and run with, in the artifact `ui-tests-inputs-<key>`: the content key without the test
sources (`scripts/ui-content-key.sh --without-tests`), with the parts of `build.yml` that choose
Xcode, the Simulators and how the app and its tests are built; and each test source's git blob id. A
later run finds the runs with the same key and reads their per-test results (`test-results-…`).

- A result counts only from a `build.yml` run of this repository's own branches in the last 7 days.
  GitHub updates its runner images about weekly, and the key doesn't hold the image's version.
- Any change to the app, the package, the configuration or a script the tests may use gives a new
  key, so no earlier result counts.
- When only test sources changed, a test whose own function and everything it uses are as they were
  keeps its result (`scripts/changed_tests.py` compares them declaration by declaration, and finds
  uses by name; a changed comment is no change).
- **A fix of tests runs the fixed tests** (the maintainer's decisions of 2026-12-20 and 2026-12-26). On a
  pull request that is ready, a pass also counts when only a helper that several test files share
  changed since, unless the test failed in that run or a later one. So after a failed run the next push
  runs the fixed tests, the tests whose own code changed and those without a result, and the required
  checks pass on them with the kept results; nobody changes the ruleset. The check's summary counts the
  results from before the helper changed. **The run on `main` after the merge doesn't count them:** it
  runs every test the changed helper can affect, and must pass before the App Store submission. A
  draft and a pull request with the label `ci:full` don't count them either.
- A change outside a test file's named declarations (its imports, a compiler condition, an operator, a
  subscript, an enumeration's case) or to a file that isn't Swift runs everything.
- **A failed test needs a fix.** A test that failed on the same app and tests fails its check, even if
  it passed in another run or attempt. The tests that have no result yet still run, so the next fix
  runs only its own tests. When the fault is the runner's, a proof from the owner's Mac still passes
  the check.
- A test that was cut short, or whose job was canceled before it reported, has no result and runs.
- The watch tests run together, unless every one has passed.
- When nothing can be reused, or an earlier result can't be read, the full suite runs in its shards.

#### A fix of the app after the full run

Once a pull request's full UI run has finished, a later change of the app runs the tests closest to it
instead of the whole suite again, and the required checks pass on them (the maintainer's decision of
2026-12-26; before, 1.2.0's last fixes needed the ruleset changed by hand). It holds for any change
between that run and the pull request's head, a changed text and a new build number included.

- **What counts as a full run:** the newest earlier commit of the pull request on which every UI test
  passed, failed or was skipped by its own condition, with all GitHub runs of the same app together.
  Without one, a commit with a valid proof from the owner's Mac. A full run on the Mac that failed leaves
  no proof, so it doesn't count until a fix of its tests has one.
- **What runs:** the smoke tests, the tests `scripts/affected_tests.py` chooses for everything that
  changed since, every test that failed in the full run, and every test that is new or whose own code
  changed. The watch tests all run when the watch app or a shared file changed. The unit tests and all
  other jobs run as always.
- **A shared Swift file** of the app or the package, such as the camera screen, leads to no test of its
  own: the smoke tests stand for it. This is the rule's weak spot: a fault that such a change causes on
  a screen no chosen test opens is found only on `main`.
- **What still runs everything:** a change to the project file, a dependency, the configuration (but
  for the version and build number), `build.yml`, the scripts that run the tests or the simulated
  camera; a text that can't be traced; the label `ci:full`; and an earlier run that can't be read.
- **The run on `main` after the merge** needs every UI test, less those that passed on the same app. It
  must pass before the App Store submission: `python3 -I scripts/main_passed.py <commit>` says so, or
  says why not (docs/RELEASING.md, "Before submitting"). Nothing stops a submission by itself, because
  it is made by hand in App Store Connect.

**Worked out, not measured.** For 1.2.0, the changes between its full run (c6944615) and 934302f7 would
have run 326 of 874 iPhone tests, 291 of 778 iPad tests and all 48 watch tests, 42% of the listed test
time, with the tests that failed in that run on top. No such run has happened on GitHub yet: record the
first one's jobs and elapsed time here.

#### What both rules cover

This covers the push to `main` after a squash merge, a change of workflows or documents, a fix that
changes only tests, and a run that was canceled part way. The three UI checks' summaries say how many
tests ran, how many had passed and in which runs. A valid proof from the owner's Mac and a hot release
come first; neither uses a plan.

`scripts/test_ui_test_plan.py` (in `repo-checks`) covers all of these rules, and evaluates `build.yml`'s
conditions for each result.

**First run of a test fix on GitHub, 2026-12-27.** 1.2.0's full run 52073323885 (e910a343) took 8 h 31 min
and failed 4 tests, all for faults of the tests. The run of their fix, 52132046899 (de2f5126), took 50 min:
11 tests on each device, the 4 failed ones and 7 whose code the fix changed (iPhone 42 min, iPad 30 min).
The required checks passed without a change to the ruleset. 1.2.0 still used the targeted run of its own
`build.yml`, not this plan; both compare the test sources with `scripts/changed_tests.py`.

**Checked on real results, 2026-12-25.** With the logs of run 51140403445 (commit bdb2eccc, two
attempts), a second run of that commit would run none of its 858 iPhone, 762 iPad and 48 watch tests.
It would fail for the two iPad tests and the one watch test that failed. The watch test passed in the
second attempt and still counts as failed.

**Checked on 1.2.0's fix, 2026-12-26.** Run 51880106408 (commit c6944615) failed 5 iPhone and 3 iPad tests,
all for faults of the tests. For the fix (a0405867: five UI test files, one of them a shared helper, and two
documents) the plan runs 14 iPhone and 10 iPad tests and no watch test. The run on `main` would run 570
iPhone and 567 iPad tests, which the shared helper can affect. This was worked out from the failed tests'
names and the two commits, not on GitHub. No run on GitHub has used a plan yet: record the first
one's jobs and elapsed time here.

### Hot release runs (issue #384)

A pull request to `main` with the label `hot-release` gets a reduced UI run when its change
qualifies (`docs/RELEASING.md`, "A hot release", has the limits and the steps). The scope job's
`scripts/hot-release-probe.sh` reads the labels from GitHub and asks `scripts/hot_release.py decide`.
The paths a hot release may change are those of the base commit's `scripts/hot-release-rules.txt`.
When the run is hot:

- the iPhone and iPad shards are skipped, and `ui-tests hot` runs the smoke tests
  (`scripts/ui-smoke-tests.txt`) and the tests `scripts/affected_tests.py` chooses for the change,
  each on the devices `scripts/ui-test-shards.txt` gives it. They are split into jobs of about an
  hour by the times in that list. Their accessibility audits run with them;
- the watch tests all run when the change can affect the watch app, and otherwise none do;
- everything else runs in full: `repo-checks`, the unit tests with the coverage gate, `docs`, the
  C2PA library, `release-checks`, `ui-build` and `file-compat`.

`ui-tests`, `ui-tests-ipad` and `ui-tests-watch` then pass with "passed, reduced for a hot release"
and how many tests ran and were skipped. A hot run is never taken for a full pass: it posts no
status, so there is no proof from the owner's Mac. The tests that passed in it
count for a later run of the same app and tests, as any run's do. The push to `main` after the merge isn't a pull request, so it
runs the full suite.

A valid proof from the owner's Mac comes first (the full suite has then passed), and the label
`ci:full` wins over `hot-release`. A change that doesn't qualify, labels that can't be read, or any
error gives the full run, with the reason in the scope job's summary. Test it with
`scripts/test-hot-release.sh` (in `repo-checks`), which also holds the rules to their limits.

**Estimated, not yet measured.** By the times in `scripts/ui-test-shards.txt`, a change to one
interface file that qualifies selects 6 to 197 minutes of iPhone tests and 7 to 158 of iPad tests,
in 2 to 7 jobs; the full suite is 16 jobs of about two hours. A Settings screen is the longest. No hot run has
happened on GitHub yet: record the first one's jobs and elapsed time here and in issue #384.

### When the GitHub UI runners are failing: a proof from the owner's Mac

The same proof also stands in when GitHub's macOS runners fail the UI shards for reasons outside
the tests (Simulator setup failures, lost runners) run after run, after the shards ran. The
ruleset and its required checks don't change. The proof stands in only for the UI jobs:
`repo-checks`, `unit-tests` and `docs` must still pass on GitHub.

`ui-tests`, `ui-tests-ipad` and `ui-tests-watch` pass when their shards pass. When they don't,
each passes only with a valid proof (`scripts/check-owner-mac-proof.sh`): the newest commit
status with the context `ui-tests (owner Mac)` on the pull request's head commit (on a push, the
pushed commit) is a success, was created by a login listed in
`.github/owner-mac-proof-allowed.txt` (for a pull request, the list of its base commit), and its
description ends with the content key of the commit the job checked out. A cancelled, skipped or failed shard never passes without one. The
job summary says which path passed, or why the check failed.

The content key (`scripts/ui-content-key.sh`; `--inputs` prints what it hashes) is the SHA-256 of
the git tree ids of `App`, `Sources`, `Tests`, `Config`, `Vendor`, `Tools` and `c2pa-lib`, of
`Package.swift` and `Package.resolved`, and of every file under `scripts/` except the proof
scripts (`owner-mac-ui-proof.sh`, `check-owner-mac-proof.sh`, `test-owner-mac-proof.sh`,
`mac-proof-probe.sh`, `test-mac-proof-probe.sh` and `ui-content-key.sh`), the smoke list and its
script, the affected-tests files, and the scripts that only the website and the store text use
(the site and store scripts of "Which changes run which jobs"). The workflow files, the documentation and these scripts are
not inputs, so a later commit that changes only them keeps the key, but the status must still be on
that commit. For a pull request the job checks out the merge with the base branch, so a proof
stops matching when the base branch changes a UI test input: update the branch and make a new
proof.

To make a proof, on the owner's Mac with the newest Xcode installed there (27.2, the version CI uses, or later; an older Xcode is never kept just for the proof) and the iOS and watchOS 27.2 Simulators
named in `build.yml`, in a clean checkout of the pull request's head commit, pushed:

```sh
gh auth status                            # signed in as a login in .github/owner-mac-proof-allowed.txt
scripts/owner-mac-ui-proof.sh --dry-run   # the checks, the steps and the status it would post
scripts/owner-mac-ui-proof.sh             # several hours; posts the status only when all passed
```

In a new worktree of the commit (so ignored local files such as `Config/Local.xcconfig` take no
part) it builds the app and its UI tests, then runs two lanes at the same time: every iPhone shard
on the iPhone 18 Pro Simulator and every iPad shard on the iPad Air 11-inch (M4) Simulator
(`scripts/run-ui-test-shard.sh`), the iPad lane starting 60 seconds after the iPhone lane
(`NOPE_PROOF_LANE_STAGGER` changes the wait). Each lane writes its output to
`results/lane-iphone.log` or `results/lane-ipad.log` and records each shard it ran in
`results/passed-<lane>.txt` or `results/failed-<lane>.txt`. When both lanes have finished, it
builds the watch app and runs its UI tests (`scripts/run-watch-ui-tests.sh`). It refuses a tree
with changes or untracked files, a gh login that isn't listed and a commit GitHub doesn't have.
A failure in the checks or the app build stops it. A failing shard doesn't: both lanes run every
shard and the watch tests still run, and the end lists every failure at once: each failed shard,
a lane that stopped early, a shard with no recorded result and the watch tests. It posts the
status only when every shard of both lanes is recorded as passed and the watch tests passed;
otherwise it posts nothing and leaves the worktree, the lane logs and the result bundles. If the
script stops early or gets Ctrl-C, Ctrl-\, TERM or HUP, it stops both lanes with every process
they started and posts nothing (only `kill -9` can't be handled this way). A signal sent to the
script alone during a build or the watch tests takes effect when that command ends.

Two differences from the GitHub shards:

- The proof, like every CI job, builds against the published C2PA library that `Package.swift`
  pins by checksum (c2pa-swift-offline's CI checks that it equals its build from source).
- The check can't tell why the GitHub shards didn't pass: a valid proof stands in whether they
  failed on the runner or on a test. Before making a proof, read the failed shards' summaries
  (each says whether it was a test failure or an infrastructure failure); when a shard reports a
  test failure, run that test on the Mac first, and fix it or open an issue.

When the status is posted after the run's UI checks failed, re-run each failed check's job
(`ui-tests`, `ui-tests-ipad` or `ui-tests-watch`) with "Re-run job" on the run's page; "Re-run
failed jobs" would run the shards again too. "Re-run job" checks the merge with the base branch
as it was when the run started. While the shards are still running, the checks read the status
when the shards end. To withdraw a proof, post a newer status with the same context
and another state:

```sh
gh api repos/Photivra/nope-camera/statuses/<commit> -f state=failure \
  -f context="ui-tests (owner Mac)" -f description="withdrawn"
```

### UI test shards

By the listed times the UI suite takes about 895 minutes of test time on the iPhone Simulator
and 837 on the iPad Simulator on the GitHub macOS runner (about twice as long as on a recent
Mac, so CI limits are sized from runner times, never from local ones). The times are the ones
build run 49976211729 (2026-12-17) measured on the runner; a test that failed there, or passed
only on its second try, keeps an estimate (`e`): twice its local time, or, for
`testMeterScaleIsNotMirroredAndNightMode` on iPad, its time per try in that run. The setup
before the first test took 8 to 26 minutes in that run, so the table counts 26. Until 1.3.0 CI ran it in nine iPhone shards and seven
iPad shards, each its own job; since 1.3.0 in eight and seven ("Fifteen jobs for five runners",
below, which has the current times and limits):

| Job | Tests (listed times) | With up to 26 minutes of setup | Limit |
|---|---|---|---|
| `ui-tests 1/9` … `9/9` | 99 minutes each | 125 minutes | 150 minutes |
| `ui-tests-ipad 1/7` … `7/7` | 120 minutes each | 146 minutes | 180 minutes |
| `ui-tests-watch 1/2`, `2/2` | 11 minutes each (measured) | about 18 minutes | 45 minutes |

The 1.2.0 test-time changes then took tests out of the list or off iPad: the contrast
measurement's ten tests became unit tests (issue #336), 97 tests run on iPhone only (issue #332),
and the Shutter Sound row's nine launches became one iPad launch (issue #331, S3, estimated at
100 s). `scripts/shard_times.py balance` put the rest into the same nine and seven shards
(5,967 to 5,968 s per iPhone shard, 7,175 to 7,180 s per iPad shard). The times of the sweeps
that issue #331 shortened (S1 and S2) are still the ones measured before the change, so the
listed times are high for them; the limits are left as they are until the next full run has
measured the new code (issue #335).

That run, build run 50552561171 (2026-12-20, pull request #368), measured 811 iPhone and 703
iPad tests. Its shards were less even than the listed times said: the iPhone shards' tests took
85 to 101 minutes (the longest 1.19 times the shortest) and the iPad shards' 96 to 116 minutes
(1.21 times), while the list had them within a second of each other. The tests' own times differ
between runs on GitHub's runners, so a list balanced on one run is uneven on the next by about
as much. `scripts/shard_times.py measure` wrote that run's times into the list (a test that
didn't pass on its single run kept its time from run 49976211729), and `balance` put them into
the same nine and seven shards: 5,549 to 5,550 s (92 minutes) per iPhone shard and 6,465 to
6,466 s (108 minutes) per iPad shard. The limits are unchanged.

The first rebalance of 2026-12-17 (below) used estimates, and in build run 49976211729 the iPad
times came out uneven: `ui-tests-ipad 4/7` measured 154 minutes of tests and was canceled at its
180-minute limit. Its overlay contrast tests took 1,060 and 254 seconds against estimates of 125
and 43; the same two tests took 791 and 174 seconds on a Mac with Xcode 27.3, also on the commit
that build run 49724693633 had measured at 92 and 31 seconds, so the change is in the runner and
Simulator, not in the app. The shards were balanced again, from that run's measured times, into
the same nine and seven shards; the limits are unchanged.

Before the rebalance of 2026-12-17 the tests added since issue #157 had brought the listed times
to 163 to 186 minutes per iPhone shard and 176 to 190 per iPad shard, past the limits. In build
run 49724693633 (2026-12-16) every iPhone shard was canceled at its 150-minute limit, and the two
iPad shards that finished took 2 h 53 min and 2 h 59 min. The tests were balanced again from the
same listed times, longest first into the shard with the least time
(`scripts/ui-test-shards.sh times`: 6,709 to 6,714 s per iPhone shard, 7,749 to 7,750 s per iPad
shard), into nine and seven shards so that each keeps the room the limits were sized for. The
limits are unchanged.

Before that rebalance (issue #157, X6) the 1.1.0 tests had brought the listed times to 147 to
152 minutes per iPhone shard and 179 to 192 per iPad shard, past the limits; the shards are
now balanced from the local run's times, and the limits are unchanged.

The 1.0.0 merges (device feedback, Honesty, the first start's plate) brought the listed times
to 122 minutes for each of four iPhone shards and 171 for each of three iPad shards, past the
limits, so 1.0.0 runs six iPhone and five iPad shards, rebalanced from the listed times, with
the limits raised to fit them. Later 1.0.0 tests brought the listed times to 93 to 102 minutes
(iPhone) and 117 to 124 (iPad) per shard (`scripts/ui-test-shards.sh times`, 2026-11-22), so the
limits went from 130 to 150 and from 160 to 180 minutes: the worst case, with setup and the
remount wait, is about 122 of 150 and 144 of 180, which leaves room for a second run of
unfinished tests.

Before that, the 1.0.0 interface had added about 75 UI tests, listed with estimates, and with
three iPhone and two iPad shards an iPad shard came to 124 of its 130 minutes with setup, so a
fourth iPhone shard and a third iPad shard were added. The limits leave room for the wait for a runtime remount (up to 12.5 minutes, see "Simulator
runtime disk images on the runner") and for one second run of unfinished tests after an
infrastructure failure. Until build 44149517211 there were eight shards per device; with fewer,
larger jobs, fewer jobs per build boot a Simulator (12 with the iOS 26 shard, against 17), and the runner's Simulator
failures start in the minutes after a job's first use of the Simulator.

`scripts/ui-test-shards.txt` lists every UI test as `<iPhone shard 1-9> <iPad shard 1-7>
Class/test <seconds>e <seconds>e`: its iPhone shard, its iPad shard and its time in seconds on
the runner on each device, or, with an `e`, an earlier or estimated time
(twice the local time for a new test) until the runner has measured it.

**Tests on iPhone only (issue #332).** A test whose iPad shard and iPad time are both `-` runs on
the iPhone Simulator only: in CI, in the Mac proof and in `scripts/run-all-tests.sh --affected`
(`scripts/ui-test-shards.sh ipad-ids` leaves it out of the iPad run). The maintainer chose
option A of `docs/plans/notes-1.2/ipad-subset.md` on 2026-12-17: 97 tests that neither audit,
check the device idiom or size class, turn the device, are smoke tests, nor measure the layout
(overlaps, contrast, pixels or frames). Two checks keep the rule: `scripts/ui-test-shards.sh
check` refuses a smoke test on iPhone only, and `scripts/check-audit-coverage.sh` (rule 6) one
that audits or whose own steps depend on the device. A new test runs on both devices unless it
is chosen the same way; the on-demand workflow still runs any test on the device it is given. Each device's shards
are balanced by its own times (longest test first, into the shard with the least time so
far). `scripts/ui-test-shards.sh times` prints each shard's total.

**Measured times (issue #335).** `scripts/shard_times.py measure scripts/ui-test-shards.txt
<results.jsonl>…` writes the runner's times into the list from the per-test result files of one
full GitHub run (the `test-results-…` artifacts of every iPhone and iPad shard; see "Flaky
tests"). It refuses files from two runs, so the list names one run in its header comment, which
is updated by hand. Only a test that passed in a single run counts: a failed, flaky, skipped or
repeated test keeps its listed time. A time is rounded up to whole seconds and loses its `e`.
`scripts/shard_times.py balance scripts/ui-test-shards.txt` then puts the tests into shards again
by the rule above, keeping the number of shards and every time; it prints each shard's total and
how many times the shortest the longest is. Each job's `timeout-minutes` in `build.yml` is then
set from its measured shard time, with the setup and margin stated in the table above; a limit is
never raised to pass a run. `scripts/test-shard-times.sh`, in `repo-checks`, tests both commands.

`scripts/ui-test-shards.sh args <iphone|ipad> <n>` prints the `-only-testing` arguments of that
device's shard n, and `count <iphone|ipad>` the number of its shards.
`scripts/ui-test-shards.sh check`, in `repo-checks`, fails when a test in `App/NopeAppUITests` is
listed for no shard or twice, when a listed test doesn't exist, or when the shard matrices or
job names in `build.yml` don't match either device's shards, so a new test can't be skipped
silently: add it to the shard with the least time on each device, with twice its local time
and an `e`.

Each shard job runs `scripts/run-ui-test-shard.sh`: it boots the Simulator and waits until it
has booted (`simctl bootstatus -b`), switches it to dark and back with simctl (so the tests'
changes of the light or dark setting apply, see "UI tests and accessibility audits"), installs the
app and launches it once, then runs the shard. After the boot it also writes
`HardwareKeyboardLastSeen` false in the device's `com.apple.keyboard.preferences` domain: the
band check in `testPresetsFromTheTrayInNightMode` and `NightSearchUITests` need the software
keyboard, and a Simulator that has seen a hardware keyboard can keep it minimized (the test then
fails with a message that says so). On the Mac, `xcrun simctl spawn <device> defaults write
com.apple.keyboard.preferences HardwareKeyboardLastSeen -bool false` brought it back once, but it
doesn't clear every such state. On 2026-12-29 the test failed on an iPhone and an iPad Simulator
(iOS 27.2) that had run many tests, on the iPhone with that value written after the boot. Setting
each back to new (`xcrun simctl erase <device>`, which deletes everything on that Simulator) brought
the keyboard back: the test then passed on both, on the same build. A hardware keyboard was attached
at every boot looked at, also after that, so its presence alone isn't the cause. Before, both had a saved list
of hardware keyboards seen (`KeyboardHardwareKeyboardsSeen` in the same domain), which the written
value leaves in place; that list is a likely cause, not a proven one. Both scripts first stop the Simulator's
background task scheduler (`scripts/stop-simulator-background-tasks.sh`, see "The Simulator's
background tasks on the runner" below) and its push service (`scripts/stop-simulator-push.sh`,
see "The Simulator's push service on the runner" below). The watch job does the same with `scripts/prepare-simulator.sh` before
`test-without-building`, and names the watch Simulator by the identifier the script prints: on
the runner its name also matches the iPhone it is paired with, and `build-for-testing` stopped
with "multiple devices matched" (`xcodebuild test` had accepted the name). in the 0.3.0 run its first test failed to launch the watch app within
XCTest's limit (301 s) and the next failed to terminate that launch; the watch app hadn't
changed since its last passing run. In build 44075379089 the first watch test again failed to
launch the app ("Timed out while launching application via Xcode", 170 s) and the other seven
passed: the watch's system app answered the test runner at once, but `xcodebuild` started the
launch two minutes later, while it was booting the iPhone Simulator paired with the watch (it
boots that iPhone for a watch test run). `scripts/prepare-simulator.sh` now boots the paired
iPhone too, beside the watch, and waits for both, and it fails if the app can't be launched
once (it ignored a failed launch before). The boots are started before the build
(`--start`, which waits for nothing) and waited for in the test step (see "Preparing the
Simulator has a time limit" below).
In the first sharded CI run, two shards failed before any test started ("The test runner crashed
while preparing to run tests", after 7 to 9 minutes of "Testing started"), and the first test of
two others failed to launch the app within its time limit; both happened on a Simulator the test
runner had to boot itself. Such a run, in which the test runner failed before any test started (any "… while preparing to
run tests" error, including "Test crashed with signal term while preparing to run tests", which
ended an iPad shard of build 43786103024 after its Simulator took five minutes to boot), is an
infrastructure failure and is run again once; a test that fails fails the shard, with no retry
(see "Flaky tests" below). `scripts/test-ui-test-shards.sh` tests the scripts.

On the runner the tests wait for state rather than assume speed: a new launch waits until the
previous run of the app has exited (`launchAfterThePreviousRunExits()`; a launch right after
`terminate()` sometimes waited out XCTest's minute for a process ID), a tap on the viewfinder
waits until the camera runs, and a value is awaited with a predicate instead of read once. When
an accessibility audit can't finish within XCTest's fixed time ("Audit failed to complete in
time", error -56; XCTest has no setting for it), `performCompleteAccessibilityAudit` runs the same
checks again as one smaller audit per type, so every check still runs. The types are the ones
XCTest defines for iOS (`singleAuditTypes`), not the bits of `.all`, which is every bit set: until
issue #337 the audits per type ran for undefined bits too, and in build run 49976211729 the audit of
bit 4, which names no type, ran past the time limit after the four defined types before it had
passed. In the second sharded run
the app showed no crash report, and the spindump XCTest took at a failed launch shows the app's
main thread idle in its run loop with 0.014 s of CPU in 75 s while its threads waited to run: the
runner, not the app, was stalled.

#### Fifteen jobs for five runners

GitHub starts at most five macOS jobs of the organization at once. With nine iPhone and seven iPad
shards, sixteen jobs, the sixteenth ran while four runners stood idle: in build run 52073323885
(1.2.0, `e910a343`, 2026-12-26 to 27) `ui-tests 6/9` started 6 h 23 min after the run began and ran
alone for its last 66 minutes, the sixteen jobs took 94 to 157 minutes each (34.4 hours in all), and
the run ended after 8 h 31 min. Since 1.3.0 the list is balanced into eight iPhone and seven iPad
shards, fifteen jobs, which fill three rounds of five:

```sh
scripts/shard_times.py balance scripts/ui-test-shards.txt 8 7
```

| Job | Tests (listed times at `ac9aab41`) | With up to 26 minutes of setup | Limit |
|---|---|---|---|
| `ui-tests 1/8` … `8/8` | 125 minutes each | 151 minutes | 210 minutes |
| `ui-tests-ipad 1/7` … `7/7` | 130 minutes each | 156 minutes | 210 minutes |

The limits are sized for these longer shards, not raised over a failure: the listed time, the
longest setup seen, and a fifth more, because a run's shards have measured up to 1.21 times apart
on a list that had them equal (build run 50552561171), and 18% of the listed time at `ac9aab41` is
estimates.

**Calculated, not yet measured.** By the job times of run 52073323885, fifteen equal jobs would
have ended that run about an hour sooner; for the longer list of 1.3.0, about an hour and a half
sooner than sixteen. The first full run with fifteen jobs gives the real figure, to be recorded
here. No test changed: each runs as before, in a job with other neighbors. A test that passes or
fails only because of the test before it would show up as a new failure, and is fixed as a fault
in that test.

Whenever tests are added or removed, balance again with the same two numbers; `build.yml`'s two
shard jobs name them, and `scripts/ui-test-shards.sh check` fails when they differ.

#### A failure is announced when it happens

A shard job takes about two hours, and until 1.3.0 its failed tests were named only when it
ended. `announce_failures` (`scripts/ui-test-run-lib.sh`) now copies `xcodebuild`'s output to the
job's log as before and, on GitHub Actions, adds an error annotation after each
`Test Case … failed` line, with the test, its time and the job, such as "UI test failed in
ui-tests 3/8: OverlayUITests/testThree failed after 12.25 seconds". The job goes on and its
result, the summary and the per-test results are unchanged; no test is stopped, skipped or run
again. On a Mac the log is copied unchanged. `scripts/test-ui-test-shards.sh` tests it with a log
that has two failed tests, a passed one and a line that only quotes a failure.

**Not yet seen in a real run:** that GitHub shows the annotation on the run's page while the job
is still running, and that the runner's `awk` reads the pattern as the tests' `awk` does. The
first failed test in a run on GitHub answers both; record it here.

#### Where the UI test time went in 1.0.0 (R14)

Measured for issue #157 from the job logs of the 1.0.0 release run, `build` run 45682177201
(pull request #89, first attempt): the jobs' start and end times, and each `Test Case … (n
seconds)` line. Nothing was built or run for it. The 14 UI test jobs used 1,068 runner-minutes:
iPhone 469 (six shards), iPhone on iOS 26.5 81 (one shard), iPad 473 (five shards), watch 44
(two jobs); 971 test runs, retries included. "Test minutes" is the sum of the test times in the
job; the rest of a job is preparing the Simulator (7 to 11 minutes before the first test on
each iPhone and iPad shard: the boot about 3 minutes, the wait for its background services
about 2.5, the first install and launch, and the start of the test runner) and, for the watch,
building (6 to 11 minutes). That preparation is outside #157.

| Job | Result | Runner minutes | Test runs | Test minutes |
| --- | --- | ---: | ---: | ---: |
| `ui-tests 1/6` | success | 81 | 73 | 71 |
| `ui-tests 2/6` | failure | 71 | 81 | 66 |
| `ui-tests 3/6` | success | 81 | 66 | 73 |
| `ui-tests 4/6` | success | 72 | 72 | 63 |
| `ui-tests 5/6` | success | 88 | 74 | 80 |
| `ui-tests 6/6` | success | 76 | 72 | 68 |
| `ui-tests 1/6 (iOS 26)` | failure | 81 | 73 | 64 |
| `ui-tests-ipad 1/5` | failure | 97 | 96 | 88 |
| `ui-tests-ipad 2/5` | success | 95 | 84 | 85 |
| `ui-tests-ipad 3/5` | success | 94 | 89 | 86 |
| `ui-tests-ipad 4/5` | success | 87 | 84 | 79 |
| `ui-tests-ipad 5/5` | failure | 100 | 84 | 88 |
| `ui-tests-watch 1/1` | success | 22 | 24 | 4 |
| `ui-tests-watch (watchOS 26)` | success | 23 | 24 | 5 |

Where the test time went on iOS 27.2 (420 test-minutes on iPhone, 425 on iPad), read from the
test logs:

| Kind | Share of test time |
| --- | --- |
| Launching and ending the app (1,159 launches at about 10 to 11 s; 327 of them a second or later launch inside one test) | 23 to 25% |
| Accessibility audits (1,307 audit calls at about 7 s) | 17 to 19% |
| The fixed 3-second settle before each audit | about 7% |
| Waits (96% of 5,861 `waitForExistence` calls succeed at XCTest's first check, about 1.0 s after the wait starts) | 13 to 14% |
| Queries | 10 to 14% |
| Scrolling (mostly the Settings helpers, worst at the largest text size) | 11 to 12% |
| Taps and other steps | 10% |
| Teardown | 4% |

The 20 slowest tests on the iPhone shards (iOS 27.2), with retries added in:

| Test | Seconds |
| --- | ---: |
| `NopeAppUITests/testSettingsAtTheLargestTextSizeInTheLightSetting` | 477 |
| `NopeAppUITests/testSettingsAtTheLargestTextSize` | 425 |
| `NopeAppUITests/testAssistantAccessTitleGrowsAtEveryTextSize` | 386 |
| `OverlayUITests/testGridStyleTextGrowsAtEveryTextSize` | 379 |
| `NopeAppUITests/testBurstLimitRow` | 367 |
| `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` | 362 |
| `NopeAppUITests/testDimAfterRow` | 351 |
| `NopeAppUITests/testDimAfterRowAtTheLargestTextSizeAndRightToLeft` | 325 |
| `NopeAppUITests/testAccessibilityFeedbackMentionsTheLevel` | 311 |
| `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` | 306 |
| `NopeAppUITests/testSettingsRootRowsDoNotChange` | 293 |
| `NopeAppUITests/testDetailsInEachPhotoAtTheLargestTextSize` | 266 |
| `NopeAppUITests/testChooseDetailsTextGrowsAtEveryTextSize` | 259 |
| `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` | 236 |
| `NopeAppUITests/testSettingsScreensPassAccessibilityAuditsInTheLightSetting` | 226 |
| `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` | 226 |
| `NopeAppUITests/testKeepNightModeAfterAstroSettingAtTheLargestTextSizeAndRightToLeft` | 214 |
| `NopeAppUITests/testSettingsInRightToLeftLayout` | 214 |
| `NopeAppUITests/testLiveActivityLayoutsPassAccessibilityAudits` | 208 |
| `NopeAppUITests/testNightModeSettingsScreensRightToLeft` | 200 |

The 20 slowest tests on the iPad shards:

| Test | Seconds |
| --- | ---: |
| `NopeAppUITests/testAssistantAccessTitleGrowsAtEveryTextSize` | 417 |
| `NopeAppUITests/testAccessibilityFeedbackMentionsTheLevel` | 374 |
| `OverlayUITests/testGridStyleTextGrowsAtEveryTextSize` | 371 |
| `NopeAppUITests/testSettingsAtTheLargestTextSizeInTheLightSetting` | 362 |
| `NopeAppUITests/testSettingsAtTheLargestTextSize` | 348 |
| `NopeAppUITests/testDimAfterRowAtTheLargestTextSizeAndRightToLeft` | 341 |
| `NopeAppUITests/testDimAfterRow` | 338 |
| `NopeAppUITests/testNightModeSettingsScreensAtTheLargestTextSize` | 308 |
| `NopeAppUITests/testSettingsRootRowsDoNotChange` | 286 |
| `NopeAppUITests/testChooseDetailsTextGrowsAtEveryTextSize` | 277 |
| `NopeAppUITests/testFastShutterNoteLargestTextAndRightToLeft` | 263 |
| `NopeAppUITests/testBurstLimitRow` | 247 |
| `NopeAppUITests/testProcessedMarkerOnALensWithoutRAW` | 230 |
| `NopeAppUITests/testSettingsScreensPassAccessibilityAuditsInTheLightSetting` | 223 |
| `NopeAppUITests/testNightModeSettingsScreensPassAccessibilityAudits` | 209 |
| `NopeAppUITests/testKeepNightModeAfterAstroSettingAtTheLargestTextSizeAndRightToLeft` | 207 |
| `NopeAppUITests/testSettingsScreensPassAccessibilityAudits` | 204 |
| `NopeAppUITests/testSettingsInRightToLeftLayout` | 201 |
| `NopeAppUITests/testCloseUpAndFarFocusLeaveWhileFocusIsSetByHand` | 198 |
| `NopeAppUITests/testNightModeSettingsScreensRightToLeft` | 196 |

The slowest are the tests that walk every Settings screen with an audit, the three tests that
relaunch at each of nine text sizes, and the Settings row tests that audit in light, dark and
Night Mode.

#### Shorter UI test shards (issue #157)

The cuts made from R14's measurements, each its own commit so that one that makes a test
unreliable can be taken back alone. The timeouts, and the timing rules of "Timed readings and
controls that end on their own", are unchanged.

- **Waits.** `appears(timeout:)` (`UITestSupport.swift`) replaces `waitForExistence(timeout:)`:
  it checks `exists` at once and then polls every 0.2 seconds against a deadline on the monotonic
  clock, with the same timeout. Waits for an element to go away keep
  `waitForNonExistence(timeout:)`, and an element that can go away by itself is still tapped
  with `tapIfStillThere(_:)`. `waitForExistence(timeout:)` made its first check about a second
  after the call even when the element was there (R14's logs), and that second had hidden
  animations that were still running: a measurement or a tap that must wait for a transition to
  end now calls `settle()` or waits for the state it needs (the theme contrast measurements, Try
  Again's height, Clear Text in the red search, the viewer opened after a return or a turn, a lens tapped after
  a return, Space just after the viewer closed). A tap on the camera just after the viewer's
  Close found the closing viewer as an interrupting alert; `closeTheViewer(_:)` taps Close and
  waits until the viewer's photo is gone.
  A row's own identifier in `-NopeSimulatedSettingsRow` opens the page that row leads to, not
  the list (Fast Shutter's note test opens the list alone).
- **The settle before an audit.** `settle()` waits until two pictures of the screen half a second
  apart are the same, with the three seconds it used to wait as its upper bound.
- **Each state audited once.** The audit coverage table ("Audit coverage") lists every audit;
  states that more than one test audited the same way are now audited by one.
- **Settings opened at launch.** The Debug launch argument `-NopeSimulatedSettingsPage <page>`
  opens Settings when the camera screen appears, on the list (`settings`) or on a page named by
  the identifier of the row that opens it (`settings.formats`, `settings.details`, and so on);
  `-NopeSimulatedSettingsRow <row identifier>` also scrolls to a row, as opening a search result
  does (`settings.dimAfter` on the list, `settings.overlays.gridStyle` on Viewfinder Overlays).
  An unknown value opens the camera and logs nothing (`SimulatedSettingsPage`,
  `SettingsAtLaunch`). `launchOnSettingsPage(_:page:row:title:extraArguments:)` and
  `settingsPageArguments(_:row:)` use them. The three tests that measure a text at each of nine
  text sizes still relaunch at each size but no longer navigate to the page, and the Dim After,
  Fast Shutter and Keep Night Mode After Astro row tests open on their row. Each page is still
  opened by tapping in at least one test: Format, HEIF and JPEG Copies, Details in Each File,
  Accessibility, Honesty and About in the Settings audit tests (`auditSettingsScreens`),
  Assistant Access in `AssistantAccessUITests`, Viewfinder Overlays in `OverlayUITests`, Fast
  Shutter in `FastShutterScopeUITests`, and the other pages in their own tests, which don't use
  the argument; the Settings list in every test that calls `openSettings` or
  `openSettingsScreen`.
- **No light and dark loops.** Every screen is dark in either system setting since 1.3.0, so the
  Settings tests that ran once in each setting run once.

#### The Simulator's push service on the runner

In build 44075379089 UI tests failed on six jobs with a different timeout each ("Failed to
terminate", "Timed out while evaluating UI query", "Audit failed to complete in time", "Timed out
while launching application via Xcode"), as in the builds before it. The Simulator system logs in
the failed jobs' result bundles (`xcrun xcresulttool export diagnostics`, then `log show
--archive …/system.logarchive`) show the same thing on every one, iPhone, iPad and watch: the
Simulator's push service (`apsd`) connects to Apple's push server, can't get its device
certificate ("Could not get certificate from simulator with error … Client is not supported"),
closes the connection and connects again at once, without a pause, from boot to the end of the
job: about 500 connections a minute, each with a TLS handshake and a certificate check in
`trustd`, and 1,200 to 1,800 log lines a second (1.77 million lines from `apsd` in the 25 minutes
of one iPhone shard; 312,000 of the 408,000 lines the watch Simulator logged during its failed
launch). On a developer's Mac the same Simulator's `apsd` logged 97 lines in two minutes and
no such error. How much of the runner's three cores this takes wasn't measured.

The timeouts themselves were the whole Simulator standing still, not the app: in the iPhone
shard whose `testPresetsInRightToLeftLayout` timed out on a query, the app answered the test
runner's accessibility requests the whole time, about 17 log lines a second instead of the
usual 230, and in the same two minutes the push service's own reconnects fell from about 700 a
minute to 50. The app showed no crash report or hang in any failed job.

The app has no push notifications and makes no network request, so `scripts/stop-simulator-push.sh`
removes the service from the Simulator's launchd (`launchctl bootout`) after boot; it comes back
when the Simulator boots again. The script first prints how often the service gave up its
connection in the last minute, so each job's log shows whether its runner was affected. No test,
audit or limit changed.

#### The Simulator's background tasks on the runner

In build 44098207588, with the push service stopped, one test timed out in each of six shards
(iPad 1, 3, 5 and 7, iPhone 4 and 5): "Failed to terminate", "does not have a process ID"
after a launch, and a query that took 283 seconds. Two of them ran on Simulators whose push
service had reported no dropped connection. Each failed test ran within ten minutes of its
Simulator's boot, and the Simulator system logs show what ran then: the Simulator's background
task scheduler (`dasd`) started `com.apple.springboard.posterboardupdate.prewarm`, PosterBoard's
prewarm of the wallpaper gallery, which took 127 to 158 seconds, and then the other first-boot
tasks (Spotlight indexing, Health, Siri, Mail and Maps migrations, about 100 in all). Prewarm
and failed test, by the logs' times (UTC):

| Shard | Prewarm | Failed test |
|---|---|---|
| iPad 1 | 14:51:26 to 14:53:48 | 14:50:27 to 14:53:53, terminate failed at 14:53:51 |
| iPad 3 | 14:17:10 to 14:19:48 | 14:16:38 to 14:22:22, stalled from 14:17:29 |
| iPad 5 | 15:15:46 to 15:17:53 | 15:15:59 to 15:19:49 |
| iPad 7 | 14:24:38 to 14:26:55 | 14:24:44 to 14:26:59 |
| iPhone 4 | 15:39:01 to 15:41:16 | 15:39:05 to 15:41:17 |
| iPhone 5 | 14:27:31 to 14:29:39 | 14:27:57 to 14:32:40 |

The spindump XCTest took during the failed launch on iPhone shard 5 (14:29:15) shows the runner
(3 cores, 7 GB) with all three cores busy and short of memory: 25 wallpaper extension processes
and 23 Metal compiler processes of the prewarm, 958 processes in all, and 3.1 of the 7.1 CPU
seconds sampled spent in the kernel, 1.4 of them in its memory compressor and 1.4 reading the
Simulator's disk image. The app had launched (the Simulator reported its process ID six seconds
after the request), and the test runner didn't learn of it for four minutes.

The app has no background modes and schedules no background task, so
`scripts/stop-simulator-background-tasks.sh` removes the scheduler from the Simulator's launchd
(`launchctl bootout`) right after boot, before it starts the tasks; it comes back when the
Simulator boots again. Checked on two new iPad Simulators on a Mac: the one left alone ran the
prewarm (14 seconds there) and about 100 tasks in its first seven minutes, the one with the
scheduler stopped ran none, and services that asked for a task were refused without retrying
in a loop (about 240 log lines in six minutes). No test, audit or limit changed.

#### Simulator runtime disk images on the runner

The failures that ended a Simulator in builds 44124454610 and 44149517211 have one cause, shown
by the disk image service's log (`simdiskimaged.log`) in the 14 result bundles we have from
builds 44098207588, 44124454610 and 44149517211, all on runner image `xcode-27-arm64`
20261104.0337.1. When a job first uses the Simulator, the
service mounts each runtime's disk image. On every runner two of them (watchOS 27.0 and tvOS
27.0) fail to mount the usual way ("Cryptex mount failed … Code=2") and are mounted from a plain
disk image under `/Library/Developer/CoreSimulator/Volumes`; from 147 to 716 seconds after its
start the service tries to mount them again and unmount the first mount, which mostly fails and
leaves things as they were. On two of the 14 runners another runtime failed too at the start
("Disk image operation failed with error code 153"), and those are the two jobs whose Simulator
host process (`SimLaunchHost`) crashed:

| Job | Mount that failed at the start | What followed |
|---|---|---|
| 44124454610, iPad shard 1 | xrOS 27.0 | remounted at +427 s; host process crashed at about +432 s; the first test was cut short |
| 44149517211, iPhone shard 8 | xrOS 27.0 and iOS 27.2, the runtime under test | iOS 27.2 unmounted and remounted at +535 to +550 s; host process crashed three times from +543 s; then "The iOS 27.2 simulator runtime is not available" |

In the 12 other bundles only the two usual runtimes were on plain disk images and the host
process didn't crash. Two more jobs without a result bundle fit the times: iPad shard 8 of
44124454610 ("server died" at about +320 s) and iPad shard 4 of 44149517211, where stopping the
background task scheduler took 9.6 minutes and the install ended with "server died" at about
+707 s; its retry ran into a second loss of the Simulator in the first test and the job's
35-minute limit. Their cause is assumed, not shown.

`scripts/wait-for-simulator-runtimes.sh` runs before a Simulator is booted in the shard and
watch jobs and, before its tests, in `unit-tests (iOS 26)`. It counts from the job's first use
of simctl, which it notes in a file (`SIMULATOR_FIRST_USE_FILE`) when it is the first; in the
three iOS and watchOS 26 jobs that first use is `scripts/add-simulator-runtime.sh`, which notes
the time before its own first simctl call, ten minutes of download earlier, so the later wait
counts from when the disk image service started. It reads `xcrun simctl runtime list -j`. When a runtime other than the usual ones
(`SIMULATOR_RUNTIMES_ON_DISK_IMAGES` in `build.yml`) is mounted under
`/Library/Developer/CoreSimulator/Volumes`, it waits until 750 seconds have passed, with nothing
booted, so the remounting is over before a Simulator runs: in the bundles the last unmount came
716 seconds after the service started, with nothing later in logs that run to 1,772 seconds.
On other runners it returns at once. The job limits leave room for the wait; no test's time
limit changed. That the wait is enough rests on
those logs: a runner whose runtime under test never mounts the usual way hasn't been seen
through a whole job. Open: a runtime the 26 jobs download is itself mounted from a disk image;
if the runner mounts it under `/Library/Developer/CoreSimulator/Volumes` by design, the wait
would take its full 12.5 minutes in each of those jobs (not seen yet; the job limits allow for
it). After the first run on the runner, add the 26.5 runtime identifiers to
`SIMULATOR_RUNTIMES_ON_DISK_IMAGES` if they are mounted that way in every job.

Since runner image `xcode-27-arm64` 20261216.0451.1, iOS 27.0 and xrOS 27.0 are mounted from plain
disk images in every job too: in all 12 unit and UI test jobs of build 51038575635 whose logs
were read, and in the unit test and both watch jobs of build 51121976257. No job tests on either. None was
mounted the usual way during the 750 seconds, so each of those jobs waited in full for nothing, and
`unit-tests-run` reached its 30-minute limit in both builds with no failed test (the Simulator took
16 minutes to start, 12.5 of them this wait). Both are in `SIMULATOR_RUNTIMES_ON_DISK_IMAGES` since
then; a runtime under test, iOS 27.2 or watchOS 27.2, still makes the job wait. An xrOS 27.0 that is
remounted, as in 44124454610, no longer does.

The wait also covers a runtime the job downloaded. `scripts/add-simulator-runtime.sh` records
what it added (platform, version, device type, name, runtime, and whether it downloaded the
runtime) in a file, `SIMULATOR_ADDED_RUNTIMES_FILE` (by default in the runner's temporary
folder), and `scripts/wait-for-simulator-runtimes.sh` waits, up to 300 seconds
(`SIMULATOR_RUNTIME_READY_SECONDS`), until `simctl runtime list` shows that runtime's disk image
as Ready and `simctl list runtimes` as available. When it isn't ready by then, the script logs
its state and returns; preparing then fails, and the next try adds the runtime again (issue
#163). The shard and watch scripts read the same record to add a runtime and device back before
they prepare a Simulator once more.

#### A runner problem on the oldest-OS jobs (issue #211)

The 1.0.0 release run and the runs on `main` after it failed in the iOS and watchOS 26 jobs
before any test ran: in run 46260866839 the watchOS 26 job downloaded its runtime in 90 seconds,
created the watch one second later, failed to install the app ten minutes later and found no
Simulator on its second try, and the `unit-tests (iOS 26)` job reported "iOS Simulator (null)
doesn't match" for its Simulator. In build 46229564115 the runner unmounted the iOS 26.5 runtime
under the running unit tests ("The unit-test run on iOS 26 that stopped", above). So the setup
is checked and retried; the tests are not.

- **Ready before a device is made.** `scripts/add-simulator-runtime.sh` waits until the runtime
  is ready before `simctl create`: a runtime that has just been downloaded is often listed but
  not yet available. After creating the device it confirms that `simctl list devices` shows it
  available with no availability error, and otherwise deletes that device and creates it once
  more. The readiness test is one function, `scripts/wait-for-simulator-runtimes.sh --not-ready`
  (and `--until-ready`, which waits), used by both scripts.
- **The unit tests on iOS 26** (`scripts/run-unit-tests-oldest-os.sh`, also the
  `unit-tests-ios26` step of `scripts/run-all-tests.sh`) check before the tests that the runtime
  is ready and the Simulator listed, and add both again when not. The tests run on the
  Simulator's identifier, never its name and OS. When `xcodebuild` fails before any test started
  because it couldn't use the Simulator (no matching destination, the Simulator or runtime not
  available), the runtime and Simulator are added again and the tests run once more. A run in
  which a test started is never run again (unit tests have no retry); after such a failure the
  log says whether the runtime is still ready, so an unmount under the tests shows.
  A Simulator that `xcodebuild` lists as ineligible because its OS is lower than the deployment
  target is a failure of the change, not of the runner: it isn't run again and isn't "setup
  failed".
- **The UI shard and the watch tests on 26** keep their own recovery: a preparation that fails
  adds the runtime and device again and prepares once more (`scripts/ui-test-run-lib.sh`).
- **"Setup failed" and decision 86** (the `oldest-os` check passing with a warning on an
  ordinary pull request when only the Simulator setup failed) went with the jobs in issue #280:
  `scripts/ci-required.sh` no longer has `--setup-outcome` or `--runner-setup`. The scripts still
  write the output `setup`, which nothing reads now.

On the GitHub runner it never got past the "(null)" Simulator, so the jobs were removed (issue #280).

#### A Simulator that dies on the runner

In build 44124454610 two iPad shards lost their Simulator. In shard 1 the first test stopped at
"Setting up automation session", the test runner was ended ("Test crashed with signal term"),
`xcodebuild` started it again and the other 12 tests passed, but the shard failed on the test
that was cut short. In shard 8 `simctl install` ended with "Mach error -308 (ipc/mig) server
died" before any test ran. Shard 1's result bundle shows the cause: the runner image mounts
some Simulator runtime disk images twice, and a few minutes into the job the Simulator's disk
image service (`simdiskimaged.log`) unmounted the duplicates (tvOS 27.0 at 17:39:46, watchOS
27.0 at 17:39:58; "Image is a duplicate of existing image … preferring cryptex variant").
A minute later the Simulator's host process, under which every booted Simulator runs, crashed
while unloading a library from an unmounted image (`SimLaunchHost.arm64`, 17:41:07,
`EXC_BAD_ACCESS`, `KERN_MEMORY_ERROR` in `dlclose`), and the Simulator's own processes ended
with it (17:41:07 to 17:41:15). "Simulator runtime disk images on
the runner" above has what the two crashes share. Shard 8 uploaded no result bundle, so its
cause is assumed, not shown, to be the same.

This is outside the app and the tests, so such a run is an infrastructure failure and its
unfinished tests are run again once (next section). The first version of that second run,
used in build 44149517211, ran only the tests that had started and had no result: in iPhone
shard 4 the host process crashed in the first test, `xcodebuild` ended the whole run, the one
test cut short ran again and passed, and the job passed although 17 of its 18 tests had never
run. The second run now takes every test without a result, and
`scripts/test-ui-test-shards.sh` has that case.

#### Preparing the Simulator has a time limit

In build 44222358365 the watch job stopped in its step "Find and boot the watch Simulator and
its paired iPhone", which ran `scripts/prepare-simulator.sh`: the step started at 02:35:01 and
never ended, the job was cancelled 55 minutes after it started (its limit was 45), the later
steps stayed pending, and no log exists for the job. That is how a job looks whose runner
stopped answering; which command was running isn't known. That step booted two Simulators
with nothing limiting how long a `simctl` call may take, and it was outside the
infrastructure classification. (In build 44149517211 one `simctl` step of an iPad shard had
taken 9.6 minutes.)

Now every `simctl` call that prepares a Simulator runs under `scripts/with-timeout.sh`, in the
shard jobs and the watch job: 180 seconds to start a boot, 600 to finish it, 180 and 300 to
stop the scheduler and the push service, 300 to install the app, 120 to launch it. A call that
runs out of time fails the preparation, which is an infrastructure failure and is done once
more (next section). A watch shard job starts both boots before it unpacks the build, without waiting for them
(`prepare-simulator.sh --start`) and waits for them, with those limits, in its test step
(`scripts/run-watch-ui-tests.sh`), so a boot that fails or never finishes is classified and
tried again like any other. Installing the watch app is tried up to three times: on a Mac,
right after the watch and its iPhone had booted, the pairing service removed the app while it
was being installed ("Client appconduitd … requested uninstall") and the next install went
through.

The watch app is a companion app (`WKRunsIndependentlyOfCompanionApp` is `NO`), and on a newly
paired watch and iPhone with no iOS app on the phone, the pairing service removed the installed
watch app about 42 seconds after its install. The watch's log read "Not enabling launch …
because its counterpart is not installed on phone", then "Uninstalling
com.photivra.nope.dev.watchkitapp" (appconduitd), reproduced on a Mac (Xcode 27.3) on
2026-12-20 (issue #373). When that came after the tests had started, the test running then
lost the app ("Application … is not running") and the next test's launch found it missing
(build runs 50530833441 and 50552561171). A failed test used to be run again, which hid this.
The watch jobs now also get the iOS app from `ui-build`, and `prepare-simulator.sh --companion`
installs it on the paired iPhone first. It then waits, by polling, up to 120 seconds for the
companion's own watch app to reach the watch, and installs the watch app after it, as before.
`scripts/run-all-tests.sh` passes the iOS app it built the same way.

#### The watch UI test shards

The watch app is built once, by `ui-build-watch` (`build-for-testing` for the generic destination
`generic/platform=watchOS Simulator`, so no Simulator is needed and no name matches two devices),
and its UI tests run in two shards, `ui-tests-watch 1/2` and `2/2`, with `test-without-building`
on the packed products (`scripts/run-watch-ui-tests.sh --shard <n>`).
`scripts/watch-ui-test-shards.txt` lists every test in `App/NopeWatchUITests` as
`<shard> Class/test <seconds>`, the seconds being the test's time on the runner in build run
49959345634; the tests are balanced longest first into the shard with the least time (660 s
each). `scripts/watch_ui_test_shards.py check` (in `repo-checks`, with
`scripts/test-watch-ui-test-shards.sh`) fails when a watch test is in no shard or in two, a listed
test doesn't exist, or `build.yml`'s two watch shard jobs don't run every shard. A new watch test
goes in the shard with the least time, with twice its local time.

Why: until 2026-12-17 one job built the watch app and ran all 48 tests in its 45 minutes. On
c522abe4 (run 49959345634) it took 39 of them: 2 minutes to find and start the Simulator, 11 to
build and 26 for the tests. On a6e92389 (run 49976211729) the Simulator step took 14.5 minutes and
the build 18, and the job ran out of time after 23 of the 48 tests, none of which failed. Built
once and split in two, a shard's work is its 11 minutes of tests and the Simulator's start, with
room for the remount wait. Measured on the maintainer's Mac on 2026-12-17: a `generic/platform=watchOS
Simulator` build, packed (`*.xctestrun` and `Debug-watchsimulator`, 16 MB) and unpacked into a
new folder, ran both shards with `scripts/run-watch-ui-tests.sh --shard` on the watchOS 27.2
Simulator: shard 1, 24 tests in 463 s, and shard 2, 24 tests in 515 s, all 48 passing on their
first run. The time limit is unchanged.

#### A runner that is lost

A time limit inside the job doesn't help when the runner itself is lost, as it may have been
in build 44222358365: nothing in the job runs any more. For the watch tests there is
therefore a second job, `ui-tests-watch <n>/2 (second runner)`, one per shard. Each shard job
notes that it passed (`passed_<n>`) and, in its last step, that it ended on its runner
(`ended_<n>`, whatever its result); a matrix job's outputs are combined from its jobs, so each
shard has its own names. The second job's shard passes at once when its shard passed, fails
when its shard ended on its runner without passing (a test failure or an infrastructure
failure is not run again this way), and runs the shard only when that note is missing. The
required check `ui-tests-watch` passes when every shard passed on one runner or the other. The iPhone and iPad shard jobs have no such
second job yet; a lost runner there fails the build.

#### Infrastructure and test failures

`scripts/ui-test-run-lib.sh`, used by the shard jobs and the watch job, classifies a failed
run from its `xcodebuild` log:

- **Test failure:** a test's result is failed or flaky: it failed (`Test Case '…' failed`), or
  it both failed and passed in one run ("Flaky tests" below). It isn't run again, whatever else
  happened in the run. A test that was cut short with no sign that the Simulator died (the test
  runner crashed or was ended) counts as a test failure too.
- **Infrastructure failure:** no test failed, and no test started, or the Simulator's host
  process left a new crash report (`SimLaunchHost*.ips` in `~/Library/Logs/DiagnosticReports`),
  or the log has "simulator runtime is not available" or "(ipc/mig) server died". Failing to boot
  the Simulator or install the app counts as one.

When preparing fails, or the run ends with an infrastructure failure, the job logs
`xcrun simctl runtime list` and `xcrun simctl list devices`; a runtime and device that the job
added (`scripts/add-simulator-runtime.sh`) are added again before the next preparation (issues
#163, #164).

After an infrastructure failure the job reboots the Simulator and runs once more, in the same
job, the tests that have no result yet (the finished ones are passed to `xcodebuild` as
`-skip-testing`); a second infrastructure failure fails the job as one. There is one second
run per job at most, and no workflow-level rerun, so no passed job or test is repeated. The
first run's result bundle is kept and uploaded as `…-interrupted.xcresult`.

The job summary on GitHub names the classification ("ui-tests 2/4: Passed", "Test failure" or
"Infrastructure failure"), says whether a second run happened, and lists the tests that failed
or were cut short.

#### Flaky tests

**No retry (issue #333).** Each UI test runs once, on GitHub Actions and on a Mac alike; a test
that fails fails its job. Until 1.2.0 the UI test jobs retried a failed test once in the same
`xcodebuild` run (`-retry-tests-on-failure -test-iterations 2`, issue #159) and passed the job when
the retry passed. That hid flaky tests and added the failed test's whole time again, and it went
against the rule that a test that passes only on a second try counts as a failure, so it was
removed. Unit tests never retried. A test that both failed and passed in one log (`flaky`: with
`NOPE_UI_TEST_REPEAT`, or if `xcodebuild` ran it twice) fails the run.

The second run after an infrastructure failure ("Infrastructure and test failures") stays: it
runs only tests that have no result because the Simulator died under them, so it isn't a retry of
a test. A test cut short in the first run counts its first run in the second run, and a later run
of it there isn't counted (`retry_not_counted`); a test cut short twice in the first run isn't
run a third time. When `xcodebuild` ends with a failure status, the job fails even when every test
passed.

An expected failure (`XCTExpectFailure`, as in `tapIfStillThere(_:)`, "Timed readings and
controls that end on their own") doesn't fail its test and is never taken as a test's first
failure: a failure message that starts with "Expected failure:" is skipped, and any other
message, even one that mentions an expected failure, counts.

**Not yet seen in a real run.** Still to confirm on the Mac: that `xcrun simctl runtime list -j`
gives a downloaded runtime `"state": "Ready"`, the key the runtime wait reads; and how
`xcodebuild` prints an expected failure.

**Issues.** A test that was flaky in two or more runs gets an issue. `scripts/flaky-tests.sh`
marks it ("flaky in 2 or more runs: open an issue"), and whoever reads the list opens the issue,
with the test, the runs and their first failures. CI opens no issue and keeps read-only
permissions.

**Result files.** Each shard job and the watch job uploads its per-test results as an artifact
(`test-results-ui-tests-<n>`, `test-results-ui-tests-ipad-<n>`, `test-results-ui-tests-watch-<n>`,
kept 30 days): a JSON Lines file with one line per test and `xcodebuild` run, holding `test`
(Class/test); `result` (`passed`, `failed`, `skipped`, `flaky` for a test that both failed and
passed, or `interrupted` for a test that started and has no result); `iterations`, each run's
outcome in order; `seconds`, for all of them; `attempt` (2 for the second run after an
infrastructure failure); `mode` (`once`, or `repeat` in the on-demand workflow; `retry` in files
from before issue #333); `first_failure`, the first failure
message, for a test that failed or was cut short; `retry_not_counted`, as above; and `job`,
`device`, `shard`, `runner_image`, `run_id`, `run_attempt` and `sha` (the pull request's head
commit). The test step also gives the number of flaky tests as its output `flaky`.

```sh
scripts/flaky-tests.sh                 # the last 20 runs of the build workflow, with gh
scripts/flaky-tests.sh -n 50 -b main   # more runs, one branch
scripts/flaky-tests.sh --from results  # result files already downloaded
```

It lists, with counts, the flaky tests and the runs they were flaky in; the tests that passed and
failed on the same commit; the tests that passed and failed across the commits looked at; and the
tests that passed only in the second run after an infrastructure failure. It reads the build
workflow's runs only, so the on-demand workflow's repeated runs aren't counted.

#### Dynamic Type findings on the iPad runner

In build 44124454610 two iPad tests failed with "Dynamic Type font sizes are partially
unsupported" on text that the failing runs' screen recordings show whole, wrapped and not cut,
at the largest size, and smaller at the smaller sizes the audit switches through:
`testSettingsAtTheLargestTextSize` on the Choose Details footer "On: each photo keeps only what
it needs to open. Off: choose each item below." (frame 30, 428.5, 440 × 267, inside the Settings
popover), and `testLastPhotoDetailsAtTheLargestTextSize` on the Files row title "HEIF" (frame
40, 355.5, 111.5 × 63.5). On a Mac the audit reports no Dynamic Type finding on either screen,
also with every core busy.

`audit(_:)` writes each Dynamic Type issue, and each issue no rule ignores, to the test log
("Audit round n: …", with the type, the element's label and frame, the window's frame and
whether a rule ignored it). In build 44149517211 those lines show what the iPad runner's audit
does: its first pass over a screen at the largest text size reported findings no rule ignores
in five tests (ten findings, nine of them Dynamic Type: the same Choose Details footer in both
Settings tests, five Files rows of the last photo's details, two texts of the compare view),
and the second audit of the same screen three seconds later reported none of them, so all five
tests passed. No iPhone shard had such a finding. The two failures of build 44124454610 were
runs where the second audit still reported one row; in the details test it was a row the first
audit hadn't reported.

The audit's findings on these screens therefore change from one audit to the next while the
screen doesn't. An issue now fails the test when the audit reports it three times in a row: in
the first audit and again in each of two more audits of the same screen (the same type on an
element with the same label). A finding that is real is reported every time and still fails.
Why the runner's first audit reports them isn't known.

In build 44209365138 one finding did pass that rule: in `testNightModeSettingsScreensAtTheLargestTextSize`
on iPad, where Settings is a sheet, all three audits of Choose Details reported the master
switch's footer ("On: each photo and video keeps only what it needs to open. Off: choose each item
below.", 548 × 167 points) and the header after it ("In Each Photo", 548 × 83.5) as "Dynamic
Type font sizes are partially unsupported"; these are the two texts of the earlier popover
failures. Both are a system `Form` section's footer and header with no font, size limit or line
limit of the app's own. Measured on the iPad Simulator in night mode at each of the nine text
sizes from the default to the largest, each grows at every step (footer height 30, 50, 54.5,
59, 68.5, 77.5, 129.5, 147.5, 167 points; header 40.5, 43, 45.5, 47.5, 53.5, 59.5, 68, 76.5,
83.5), and at the largest size they measure what the runner's audit reported. So the finding
is the audit's, not the layout's. The audit no longer fails on a Dynamic Type finding on these
two texts (by label, `measuredDynamicTypeLabels`), and `testChooseDetailsTextGrowsAtEveryTextSize`
checks what the audit was asked instead, on iPhone and iPad: both texts and the master switch's
title are larger at every text size than at the size before.

Issue #340 (maintainer's decision of 2026-12-18) added two more texts of the same page. In build run
49976211729, in `testSettingsAtTheLargestTextSizeInTheLightSetting` on GitHub's iPad runner (Xcode
27.2), all three audits of Details in Each File reported the master switch's title ("Remove All
Optional Details") and the Location switch's explanation ("Latitude, longitude and altitude, while
the camera is open. Off: nothing is lost.") as "Dynamic Type font sizes are partially
unsupported", while the run's recording shows both at the largest size; the test passed on its
second try, and the audit on a Mac (Xcode 27.3) reported nothing in two runs. The audit no longer
fails on a Dynamic Type finding on these two texts (`measuredLightDetailsLabels`), and
`testDetailsSwitchTextsGrowAtEveryTextSize` measures them instead, outside Night Mode, where the
audit reported them (in night mode the master switch's title has no element of its own): each is
larger at every one of the nine text sizes than at the size before. `TextSizeGrowthTests` checks
that rule fails a text that keeps its size, shrinks or doesn't scale.

Issue #375 (maintainer's decision of 2026-12-20) set aside one more text the same way, by its
identifier because its label is only "Page": the guide's page number (`guide.pageNumber`). In
build run 50552561171, the first with no second try (issue #333), the guide's audit at the largest
text size on GitHub's iPad runner (Xcode 27.2) reported it as "Dynamic Type font sizes are
partially unsupported"; the same test passed three times on a Mac's iPad Air 11-inch (M4)
Simulator (Xcode 27.3), where the page number measured 38 × 18 points. The audit no longer fails
on a Dynamic Type finding on it (`measuredDynamicTypeIdentifiers`), and
`testGuidePageNumberGrowsAtEveryTextSize` measures it instead, on iPhone and iPad: it is larger at
every one of the nine text sizes than at the size before.

#### The Video page's text size

At the default text size the audit reported texts of Settings › Video as "Dynamic Type font sizes
are partially unsupported" (iPhone 18 Pro Simulator, iOS 27.2, Xcode 27.3): Resolution, 4K, Frame
Rate, 30 fps, Timecode, Time of Day and the explanation under it, Sound and the explanation under
it. It named nine in one run that listed every finding. The cause wasn't found. By the
maintainer's decision of 2026-12-23 the Dynamic Type check alone is left out of this page's audit
at the default size, in `testVideoRecordsAndReturnsToPhoto`, on two conditions, each kept by a test:

- `testVideoSettingsTextsGrowAtEveryTextSize` measures the nine texts at each of the nine text
  sizes: each is larger than at the size before, and inside its row. Their heights in points, from
  the default size (Large) to AccessibilityXXXL:

  | Text | L | XL | XXL | XXXL | AX M | AX L | AX XL | AX XXL | AX XXXL |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | the seven titles and values | 20.3 | 23 | 25.3 | 27.7 | 33.7 | 39.7 | 48 | 56.3 | 63.3 |
  | the Timecode explanation | 51.7 | 58 | 64.3 | 95 | 114.7 | 164.3 | 239.7 | 321.7 | 416.7 |
  | the Sound explanation | 33.7 | 58 | 64.3 | 71 | 85.7 | 98.3 | 159.7 | 183.7 | 312.7 |

- `testVideoSettingsAtTheLargestTextSize` audits the page in full at the largest text size, where
  it opens and with each row that holds one of the nine texts in view.

With the Frame Rate and Timecode rows in view, the first audit at the largest size reported
"Dynamic Type font sizes are unsupported" with no element; the second didn't, so the test passes
under the rule above. If either test fails, the exception is withdrawn.

#### The Overlay Opacity page's text size

At the default text size the audit reported "Use the Default (90%)", the button Settings › Manual
Controls › Overlay Opacity shows while another opacity is chosen, as "Dynamic Type font sizes are
partially unsupported" (iPhone 18 Pro Simulator, iOS 27.2, Xcode 27.3; issue #446). The cause wasn't
found. By the maintainer's decision of 2026-12-30 the Dynamic Type check alone is left out of
`testOverlayOpacityPage` where the page is at 40%; every other check stays there, and the page at the
default opacity, without the button, is audited in full. The condition is
`testOverlayOpacityDefaultButtonGrowsAtEveryTextSize`: at each of the nine text sizes the button is
higher than at the size before, holds every line of its text and stays inside the window. Heights in
points, on that Simulator:

| | L | XL | XXL | XXXL | AX M | AX L | AX XL | AX XXL | AX XXXL |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| the button's row | 52 | 54 | 56 | 59 | 63.7 | 69.7 | 126 | 142.3 | 155.3 |
| its text | 22 | 24 | 26 | 29 | 34 | 40 | 96 | 112.1 | 125.2 |

If that test fails, the exception is withdrawn.

#### The hidden controls switches, the Manual Controls notes and the Video page on iPad

By the maintainer's decision of 2026-12-31 the Dynamic Type check alone is set aside on these texts, in
these tests; every other check on them stays (iOS 27.2 Simulators on GitHub's runners).

By a second decision of the same day "Text clipped" is set aside on the heading "When controls are
hidden" alone, on iPhone, in `testSettingsPagesHaveNoClippedTextAtTheDefaultSize`
(`measuredDefaultTexts(onPad:)`): the audit reported it there at the default size in all three rounds.
`testTheHiddenControlsHeadingIsWholeAtEveryTextSize` measures it.

| Text | Reported on | Set aside in | Measured at all nine text sizes by |
| --- | --- | --- | --- |
| "When controls are hidden" | iPad, default size | `testTheKeepSwitchesInSettings` | `testTheHiddenControlsHeadingIsWholeAtEveryTextSize` |
| "Keep Guides and Exposure Aids" | iPad, default size | `testTheKeepSwitchesInSettings` | `testTheKeepSwitchNamesGrowAtEveryTextSize` |
| "Keep Scopes and Readout" | iPad, default size | `testTheKeepSwitchesInSettings`, on iPad | `testTheKeepSwitchNamesGrowAtEveryTextSize` |
| the two notes on the Manual Controls page | iPhone, default size | `testHidingAManualControlTakesItOutOfTheRow`, `testTheLastManualControlStaysOn` | `testManualControlsNotesGrowAtEveryTextSize` |
| Settings › Video, a finding that names no element | iPad, largest size | `testVideoSettingsAtTheLargestTextSize`, on iPad | `testVideoSettingsTextsGrowAtEveryTextSize`, `testVideoSwitchTextsGrowAtEveryTextSize` |

The first four are matched by the text the finding names. The last names none, so on that page on an iPad a text size fault the audit reports without an element would be missed; one on a named text still
fails. `MeasuredTextSizeFindingsTests` tests the rules. If a measuring test fails, its exception is withdrawn.

On iPad the likely cause for the switches is known: the audit's larger text turns the Settings popover
into a sheet, as the largest text sizes do, and the list moves while the audit measures it. In the
failing runs the audit found the rows in the popover and reported them in the sheet. Moving the group to
the middle of the popover first didn't settle it: 4 of 7 audits then reported nothing, 3 reported it
(iPad Air 11-inch (M4) Simulator, iOS 27.2, 2026-12-31).

The heading "When controls are hidden" is set aside the same way on an open iPhone Duo (the maintainer's
decision of 2026-12-31): the audit reported it there at the default size in all three rounds (iOS 27.2).

#### Contrast findings set aside on 2026-12-31

The maintainer's decisions of 2026-12-31. Each covers the contrast check alone, on one element in one
state; every other check on it, and the contrast check everywhere else, stays
(`ApprovedContrastFindings.swift`; `ApprovedContrastFindingsTests` tests the rules).

| Element | Where | Condition |
| --- | --- | --- |
| a manual control (ISO, Shutter, Aperture, Exposure Compensation, Focus, White Balance) | the manual row, in every theme and Night Mode | more controls follow, and its frame reaches into the fade beside Manual Tools (`ManualControlRow.fade`) or is under it. `testAControlSlidOutOfTheFadeIsAudited` slides the same control whole into view and audits it, in the system appearance and in Night Mode |
| "Save Current Settings" | Settings › Presets, open iPhone Duo | the test measures the text at 4.5:1 or more on the display that shows it (13.9:1 at the largest text size). The audit's general measurement reads the outer display there, which is dark |
| the placeholder "Search" | the system search field in Settings, closed iPhone Duo | the field is empty. iOS draws the text (4.98:1) |

#### Three text findings set aside on an iPhone Duo

The maintainer's decisions of 2027-01-01. Each covers one check, in one test, on an iPhone Duo in one
state; every other finding there, and the same finding anywhere else, still fails
(`ApprovedDuoTextFindings.swift`; `ApprovedDuoTextFindingsTests` tests the rules).

| Finding | Where | Condition |
| --- | --- | --- |
| "Text clipped" on the text that starts "This covers Photivra Nope Camera's own actions" | Settings › Assistant Access, closed, default text size, `testSettingsPagesHaveNoClippedTextAtTheDefaultSize` | the test finds the text's frame at least as high as its lines need |
| "Dynamic Type font sizes are unsupported" that names no element, once in an audit | Settings › Video, open, `testTheKeepSwitchesInSettings` | the Watch Haptics row is on screen, and the same test then finds its title and "On" whole at the smallest, the default and the largest regular text size, and higher at each |
| "Dynamic Type font sizes are partially unsupported" on the heading "Picture" | What's in This Video, its top, closed, default text size, `testVideoInLastPhotoAndItsDetails` | the same test then finds the heading whole on screen at the smallest, the default and the largest regular text size, and higher at each by as much as a line of its text |

Measured on the iPhone Duo Simulator (iOS 27.2, 2027-01-01), in points, from the smallest to the largest
regular text size:

| Text | XS | S | M | L | XL | XXL | XXXL |
| --- | --- | --- | --- | --- | --- | --- | --- |
| the assistants text, frame | 142 | 168 | 175.3 | 182.3 | 221 | 263.3 | 318.7 |
| its lines | 6 | 7 | 7 | 7 | 8 | 9 | 10 |
| "Watch Haptics" and "On" | 17 | 18 | 19.3 | 20.3 | 23 | 25.3 | 27.7 |
| "Picture", frame | 37 | | | 40.3 | | | 47.7 |
| a line of it | 16.7 | | | 20.3 | | | 27.4 |

The assistants text's frame is its lines and 28 points of padding at every size, and pictures show every
line. The "Picture" heading's frame is its line and about 20 points of space at the three sizes its test
measures. The second finding comes from the Watch Haptics row: with the row left out, none of 15 audits
reported it; with any other part of the page left out, they still did. If a measurement fails, its exception
is withdrawn.

#### The contrast of "Tint" on an open iPhone Duo

By the maintainer's decision of 2027-01-01 `testWhiteBalanceIsMeasuredFromAGrayCard` sets aside one contrast
finding in its second audit, after Set: the one on the word "Tint" in the White Balance dial, on an open iPhone
Duo, and only while the test measures the word at 4.5:1 or more in the picture at that moment. The same finding
on any other text, in any other test, in the first audit and on any other device still fails
(`isApprovedTintContrastFinding` in `ApprovedDuoTextFindings.swift`, with its rule test).

The audit reported it in all three rounds, with Camera Body Look and in a build from before it, also as the
only test after a start of the Simulator. After one start of four it reported nothing in five runs. The word
measures 20.4:1 (iOS 27.2 Simulator, 2027-01-01). Why the audit reports it isn't known.

#### The contrast of "No sound" on iPad

By the maintainer's decision of 2027-01-02 `testVideoWithNoSoundPassesTheAudit` and
`testTimeLapseOnTheCameraPassesTheAudit` set aside one contrast finding per audit, on iPad only, and only while
the test measures the words "No sound" at 4.5:1 or more in the picture at that moment: the finding that names
those words, or names no element, as it mostly does (`isApprovedNoSoundContrastFinding` in
`ApprovedContrastFindings.swift`, with its rule test). A second finding, one on any other text, and the audit of
the dimmed screen of a time-lapse still fail.

With Camera Body Look on, the audit reported it in three runs of three on GitHub's runners and on a Mac; with
the look off, or with the metal's texture left out of the drawing, in none (iPad Air 11-inch Simulator, iOS 27.2,
2027-01-02). The words are white on almost black, about 20:1. Why the audit misreads them over the texture isn't
known. Show Logo on or off makes no difference.

#### The switch rows in Video settings

At the largest text size the audit reported the name and the explanation of four switch rows as
"Dynamic Type font sizes are partially unsupported" and "Text clipped": Headphone Monitoring,
Time-lapse and Watch Haptics on iPhone, and Headphone Monitoring and Sound on iPad (iOS 27.2, Xcode
27.3, 2026-12-24). The pictures show each text whole. By the maintainer's decision of 2026-12-24
these two findings, on these texts only, are set aside in `testVideoSettingsPagesAtTheLargestTextSize`
and `testVideoSettingsAtTheLargestTextSize` (`isMeasuredVideoSwitchFinding`), and other tests measure
the texts instead: `testVideoSwitchTextsGrowAtEveryTextSize` the first three rows and
`testVideoSettingsTextsGrowAtEveryTextSize` the Sound row. Each text is larger at every one of the
nine text sizes than at the size before, and at least as high as the whole text in its width, less
half a line for rounding. Their heights in points on iPhone, from the default size (Large) to
AccessibilityXXXL:

| Text | L | XL | XXL | XXXL | AX M | AX L | AX XL | AX XXL | AX XXXL |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Headphone Monitoring | 20.3 | 23 | 25.3 | 27.7 | 67.7 | 79.7 | 96 | 112.3 | 187.3 |
| its explanation | 69.7 | 78 | 86.3 | 119 | 143.7 | 197.3 | 279.7 | 367.7 | 520.7 |
| Time-lapse | 20.3 | 23 | 25.3 | 27.7 | 33.7 | 39.7 | 48 | 56.3 | 63.3 |
| its explanation | 51.7 | 58 | 86.3 | 95 | 114.7 | 131.3 | 199.7 | 275.7 | 364.7 |
| Watch Haptics | 20.3 | 23 | 25.3 | 27.7 | 33.7 | 39.7 | 48 | 112.3 | 125.3 |
| its explanation | 69.7 | 98 | 108.3 | 143 | 143.7 | 197.3 | 279.7 | 413.7 | 572.7 |

If a measuring test fails, the exception is withdrawn.

#### Save To beside the iPad's popover

On iPad, `testVideoRecordsToADrive` reported "Potentially inaccessible text" with no element on the
Save To page, as other audits beside the Settings popover do (`isTextCutByAPopover`). By the
maintainer's decision of 2026-12-25 the test sets aside this finding, only without an element and only
while a popover is open. Every finding on an element still fails, and so does every finding on iPhone.

#### The usual audit in three Video tests

`testVideoRecordsAndReturnsToPhoto`, `testVideoInLastPhotoAndItsDetails` and
`testTheTimerAndTheLowBatteryBannerPassTheAudit` were first written with an audit that set nothing
aside and ran once. On the Simulators most of what it reported were contrast findings that name no
element, and two of the tests passed and failed in turn on the same app. The text that could be read
measured a contrast of 5.8:1 or more; WCAG 2.2 AA asks for 4.5:1. By the maintainer's decision of
2026-12-25 the three tests use `audit(_:)`, as the photo screens' tests do: its documented exceptions
apply, and any other finding fails the test when three audits in a row report it.

#### The text size in What's in This Video

At the largest text size the audit reported "Dynamic Type font sizes are unsupported" in What's in
This Video at 3 of 51 positions measured, from the sheet's top to its end, and named no element
(iPhone 18 Pro Simulator, iOS 27.2, Xcode 27.3, 2026-12-24). All three were where the summary's
Length and signing rows are scrolled partly away. The findings fit four texts there: Length, its
value, Not signed and Signing is off in Settings. The cause isn't known.

`testVideoDetailsAtTheLargestTextSize` audits the whole sheet with every check on and doesn't stop at
that part of the scroll. It keeps every text the sheet's list loads, and fails unless each was in
view whole in an audited position; a text taller than the sheet's visible part must have been in
view part by part, with nothing left out. The four texts are audited at the first position, where
the audit reports nothing. On that Simulator it saw 50 texts in 12 positions, one of them taller than
the sheet.

On iPhone the first position is 50 points down, and the video is recorded in Apple Log · ProRes 422,
whose name takes two lines. The text size check alone was measured there on the iPhone 18 Pro Simulator
(iOS 27.2, 2026-12-29):

| Format and sheet | Scrolled, in points | The heading "Picture" | Finding, never with an element |
| --- | --- | --- | --- |
| ProRes 422 | 0, 10, 20, 30 | cut by the screen's lower edge | "partially unsupported" |
| ProRes 422 | 40 | cut by 4 points | "unsupported" |
| ProRes 422 | 50, 60, 80, 120 | whole | none |
| ProRes 422, without the Picture group | 0 | not there; "Sound" is cut at the same place | none |
| ProRes 422, with 120 points of room above the Picture group | 0 | far below the screen | none |
| ProRes 422, without the Length row | 0 | whole | none |
| ProRes 422, without the signing row | 0 | whole | none |
| ProRes 422 HQ, whose name takes three lines | 0 | just below the screen | "partially unsupported" |

So the finding goes with the heading "Picture" cut by the lower edge or just below it, but a cut heading
alone doesn't cause it. The cause isn't known. At 50 points down the title, the four texts and the
heading are all in view whole. On iPad the test starts at the top, where the audit reports nothing.

`testVideoDetailsTextsGrowAtEveryTextSize` measures the four texts, the two signing texts again
under Content Credentials, the note under Sound, and the text under Processing, at each of the nine
text sizes: each is larger than at the size before, and inside the window. Their width and height in
points, from the default size (Large) to AccessibilityXXXL:

| Text | L | XL | XXL | XXXL | AX M | AX L | AX XL | AX XXL | AX XXXL |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Length | 53 × 20.3 | 59 × 23 | 64 × 25.3 | 69.7 × 27.7 | 84.7 × 33.7 | 99.3 × 39.7 | 120 × 48 | 140.3 × 56.3 | 157.7 × 63.3 |
| its value, 0:03 | 35.7 × 20.3 | 39.7 × 23 | 43.3 × 25.3 | 47.3 × 27.7 | 58.3 × 33.7 | 68.3 × 39.7 | 82.3 × 48 | 96.3 × 56.3 | 108.3 × 63.3 |
| Not signed, in the summary | 83 × 20.3 | 92 × 23 | 99.7 × 25.3 | 108 × 27.7 | 131.3 × 33.7 | 154 × 39.7 | 186 × 48 | 217.3 × 56.3 | 151 × 125.3 |
| Signing is off in Settings, in the summary | 166 × 18 | 183.7 × 20.3 | 203.7 × 23 | 219.7 × 25.3 | 258 × 30 | 173.7 × 72 | 206.7 × 86 | 240 × 100.3 | 211.7 × 174.7 |
| Not signed, under Content Credentials | 83 × 20.3 | 92 × 23 | 99.7 × 25.3 | 108 × 27.7 | 131.3 × 33.7 | 154 × 39.7 | 186 × 48 | 217.3 × 56.3 | 244.3 × 63.3 |
| Signing is off in Settings, under Content Credentials | 147 × 15.7 | 166 × 18 | 183.7 × 20.3 | 203.7 × 23 | 238 × 27.7 | 279 × 32.3 | 190 × 79.7 | 217.7 × 91.7 | 251.3 × 104.7 |
| Only the kind of microphone…, under Sound (its row) | 370 × 45.7 | 370 × 50 | 370 × 54.3 | 370 × 81 | 370 × 95.7 | 370 × 108.3 | 370 × 167.7 | 370 × 235.7 | 370 × 266.7 |
| Apple Log keeps more light and color…, under Processing (its row) | 370 × 138.3 | 370 × 173 | 370 × 185.3 | 370 × 202.7 | 370 × 301.7 | 370 × 389.7 | 370 × 558 | 370 × 758.3 | 370 × 961.3 |

On the iPad Air 11-inch (M4) Simulator (iOS 27.2, 2026-12-25):

| Text | L | XL | XXL | XXXL | AX M | AX L | AX XL | AX XXL | AX XXXL |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Length | 53 × 20.5 | 59 × 23 | 64 × 25.5 | 69.5 × 27.5 | 85 × 33.5 | 99.5 × 39.5 | 120 × 48 | 140.5 × 56.5 | 158 × 63.5 |
| its value, 0:03 | 35.5 × 20.5 | 39.5 × 23 | 43.5 × 25.5 | 47.5 × 27.5 | 58.5 × 33.5 | 68.5 × 39.5 | 82.5 × 48 | 96.5 × 56.5 | 108.5 × 63.5 |
| Not signed, in the summary | 83 × 20.5 | 92 × 23 | 99.5 × 25.5 | 108 × 27.5 | 131.5 × 33.5 | 154 × 39.5 | 186 × 48 | 217.5 × 56.5 | 244.5 × 63.5 |
| Signing is off in Settings, in the summary | 166 × 18 | 184 × 20.5 | 204 × 23 | 219.5 × 25.5 | 258 × 30 | 310 × 36 | 369 × 43 | 429 × 50.5 | 497.5 × 58.5 |
| Not signed, under Content Credentials | 83 × 20.5 | 92 × 23 | 99.5 × 25.5 | 108 × 27.5 | 131.5 × 33.5 | 154 × 39.5 | 186 × 48 | 217.5 × 56.5 | 244.5 × 63.5 |
| Signing is off in Settings, under Content Credentials | 147 × 16 | 166 × 18 | 184 × 20.5 | 204 × 23 | 238 × 27.5 | 279 × 32.5 | 339.5 × 39.5 | 389 × 45.5 | 448.5 × 53 |
| Only the kind of microphone…, under Sound (its row) | 780 × 30 | 780 × 32 | 780 × 34.5 | 780 × 37 | 780 × 68.5 | 780 × 77.5 | 780 × 91.5 | 780 × 103.5 | 780 × 167 |
| Apple Log keeps more light and color…, under Processing (its row) | 780 × 94.5 | 780 × 101 | 780 × 107.5 | 780 × 115.5 | 780 × 165.5 | 780 × 189.5 | 780 × 270 | 780 × 366.5 | 780 × 465.5 |

The text under Processing fills its list row, whose frame has 20 points at each side of the text and 15
above and below it. The test takes these off and compares the rest with the height all the text's
lines need, so a line cut off fails.

On iPad the audit reports that text. At the default size, at the sheet's top, it is near the sheet's
lower edge (from 1,009 to 1,103.5 of 1,180 points) and was reported as "Dynamic Type font sizes are
partially unsupported"; in the test's recording the audit's enlarged text runs past the edge. At the
largest size, with the sheet scrolled so that the text's end is 21 points above the edge, the audit
reports the same words with no element, in each of its three rounds and in both runs
(2026-12-24, 16:03 and 2026-12-25, 01:57). That it is the same text there is likely, not proven. The
first of the two runs passed only because of the gap described under "Findings on an element that is
gone".

By the maintainer's decision of 2026-12-25 `testVideoDetailsAtTheLargestTextSize` sets aside, on iPad
only, a Dynamic Type finding that names no element, and logs each one: the rule of "Help pages in the
iPad sheet" below, tested by `HelpSheetAuditRuleTests`. A finding that names an element still fails, and
so does every finding on iPhone. The text it most likely means is measured at all nine text sizes by
`testVideoDetailsTextsGrowAtEveryTextSize`, with every line in view.

By a second decision of the same day `testVideoInLastPhotoAndItsDetails` uses the same rule at the
sheet's top, at the default size. There, on the iPad Air 11-inch (M4) Simulator (iOS 27.2, Xcode 27.3),
three audits in a row reported "Dynamic Type font sizes are partially unsupported" with no element, and
one of the three also on the note under Sound, "Only the kind of microphone is shown here…". Which text
the first one means isn't known. On iPhone the test passed. The finding comes and goes: the test's next
iPad run, with the rule in place, didn't report it.

By the maintainer's decision of 2026-12-25 `testVideoInLastPhotoAndItsDetails` leaves out only the
Dynamic Type check of the sheet scrolled to Every Tag, at the default size, and, as after every
scroll, the contrast check. Every other check runs there, and every check runs at the sheet's top and on Every Tag. If one of the two tests above fails,
the exception is withdrawn. The finding set aside on iPad doesn't count as such a failure (the same day's
decision).

#### The note under Sound in What's in This Video

On iPad the audit reported "Dynamic Type font sizes are partially unsupported" on the note under Sound in What's
in This Video ("Only the kind of microphone is shown here…", at (20, 828.5), 780 × 30 points) at the default
text size (iOS 27.2 Simulator, Xcode 27.3, 2026-12-28). The note grows at every text size, so the finding is
false. By the maintainer's decision of 2026-12-28 this one finding, on this text only, is set aside on iPad in
`testVideoInLastPhotoAndItsDetails`, at the sheet's top (`isMeasuredVideoNoteFinding`, tested by
`VideoNoteAuditRuleTests`). The finding is matched by the text of the element it names. Every other finding
still fails, on this text too, on the condition that `testVideoDetailsTextsGrowAtEveryTextSize` measures the
note at each of the nine text sizes and `testVideoDetailsAtTheLargestTextSize` audits the whole sheet at the
largest. Its width and height in points, from the default size (Large) to AccessibilityXXXL:

| Text | Device | L | XL | XXL | XXXL | AX M | AX L | AX XL | AX XXL | AX XXXL |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| under Sound (its row) | iPad Air 11-inch (M4) | 780 × 30 | 780 × 32 | 780 × 34.5 | 780 × 37 | 780 × 68.5 | 780 × 77.5 | 780 × 91.5 | 780 × 103.5 | 780 × 167 |

If a measuring test fails, the exception is withdrawn.

#### The camera's texts behind Keep This Video?

On iPhone the audit reported "Potentially inaccessible text", naming no element, while the alert "Keep This
Video?" was open (402 point wide iPhone, iOS 27.2 Simulator, Xcode 27.3, 2026-12-30). The camera's own texts
behind the alert cause it: with all of them drawn it came in three of three audits, with none in none, and with
any one of them alone in none. Only the alert can be reached then, as iOS intends, so nothing was hidden from
anyone. By the maintainer's decision of 2026-12-30 it is fixed, not set aside: while the alert waits, the camera
shows its picture without its controls, which keep their places (`HeldRecordingAlert`).
`testAVideoThatHoldsADetailIsKeptOrDeleted` audits the alert with every check.

#### The texts of the Format page and under Record Run

At the default text size the audit reported texts of Settings › Video › Format, and of Settings › Video with
Record Run chosen, as "Dynamic Type font sizes are partially unsupported" (iOS 27.2 Simulators, Xcode 27.3,
2026-12-28), and not the same ones in each run: on the Format page "Frame Rate", its value, the line under
them about slow motion, the notes under Apple Log and Standard Video and the heading "Standard Video ·
Processed"; under Record Run its explanation, the privacy note, "Next video starts at", its timecode, "Reset
Record Run" and, on iPad, the heading "Focus and exposure". The cause wasn't found. By the maintainer's decision
of 2026-12-28 the text size of these two pages is checked at the largest size, as on the Video page: the Dynamic
Type check alone is left out of the Format page's audit in `testVideoRecordsAndReturnsToPhoto` and of the Video
page's in `testRecordRunGoesOnFromTheLastVideo`. Every other check runs there as before, on these conditions:

- `testVideoFrameRateTextsGrowAtEveryTextSize` measures the three texts of the Frame Rate row and
  `testVideoFormatNotesGrowAtEveryTextSize` the notes under Apple Log and Standard Video at each of the nine
  text sizes, and `testVideoFormatPageAtTheLargestTextSize` audits the page at the largest.
- `testRecordRunRowsGrowAtEveryTextSize` measures Record Run's explanation, the three texts below it and the
  heading after them, and `testRecordRunNoteGrowsAtEveryTextSize` the privacy note, at each of the nine
  text sizes. Both audit the page at the largest.

Each measured text is larger at every size than at the one before, and no line is cut. In a text of several lines the
height of a line is compared, because the iPad's page is wider at the accessibility sizes, or for the privacy
note its area.

On iPhone the audit also reported "Text clipped" on the timecode the next video starts at. It is whole at every
size (`testRecordRunRowsGrowAtEveryTextSize`), so by the same day's decision this finding, on this text only,
is set aside in `testRecordRunGoesOnFromTheLastVideo` (`isMeasuredTimecodeClipping`, tested by
`VideoNoteAuditRuleTests`).

The texts' width and height in points, from the default size (Large) to AccessibilityXXXL; on iPhone "Frame Rate"
grows from 87 × 20.3 to 254.3 × 63.3 and "30 fps" from 49 × 20.3 to 146.3 × 63.3, each on one line:

| Text | Device | L | XL | XXL | XXXL | AX M | AX L | AX XL | AX XXL | AX XXXL |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| under Apple Log (its row) | iPhone 18 Pro | 370 × 61.7 | 370 × 68 | 370 × 74.3 | 370 × 81 | 370 × 122.7 | 370 × 170.3 | 370 × 243.7 | 370 × 323.7 | 370 × 366.7 |
| under Apple Log (its row) | iPad Air 11-inch (M4) | 440 × 46 | 440 × 50 | 440 × 74.5 | 440 × 81 | 652 × 68.5 | 652 × 108.5 | 652 × 129.5 | 652 × 147.5 | 652 × 217 |
| under Standard Video (its row) | iPhone 18 Pro | 370 × 45.7 | 370 × 50 | 370 × 54.3 | 370 × 59 | 370 × 68.7 | 370 × 108.3 | 370 × 129.7 | 370 × 147.7 | 370 × 266.7 |
| under Standard Video (its row) | iPad Air 11-inch (M4) | 440 × 30 | 440 × 32 | 440 × 54.5 | 440 × 59 | 652 × 41.5 | 652 × 77.5 | 652 × 91.5 | 652 × 103.5 | 652 × 117 |
| Record Run's explanation (its row) | iPhone 18 Pro | 370 × 81.7 | 370 × 88 | 370 × 94.3 | 370 × 125 | 370 × 144.7 | 370 × 194.3 | 370 × 269.7 | 370 × 351.7 | 370 × 446.7 |
| Record Run's explanation (its row) | iPad Air 11-inch (M4) | 440 × 64 | 440 × 88 | 440 × 94.5 | 440 × 101 | 652 × 86.5 | 652 × 128.5 | 652 × 149.5 | 652 × 213.5 | 652 × 239 |
| the privacy note (its row) | iPhone 18 Pro | 370 × 81.7 | 370 × 108 | 370 × 116.3 | 370 × 125 | 370 × 173.7 | 370 × 227.3 | 370 × 309.7 | 370 × 397.7 | 370 × 550.7 |
| the privacy note (its row) | iPad Air 11-inch (M4) | 440 × 82 | 440 × 88 | 440 × 94.5 | 440 × 125 | 652 × 115.5 | 652 × 128.5 | 652 × 189.5 | 652 × 213.5 | 652 × 291 |
| the slow motion line | iPhone 18 Pro | 315 × 15.7 | 269.7 × 38 | 298.7 × 42.3 | 330 × 47 | 317.7 × 56.7 | 330 × 65.3 | 311 × 119.7 | 310 × 137.7 | 309.3 × 208.7 |
| the slow motion line | iPad Air 11-inch (M4) | 315 × 16 | 356 × 18 | 395 × 20.5 | 331.5 × 47 | 510.5 × 27.5 | 596.5 × 32.5 | 548.5 × 79.5 | 578 × 91.5 | 598.5 × 105 |
| Next video starts at | iPhone 18 Pro | 148 × 20.3 | 164.3 × 23 | 177 × 25.3 | 191.7 × 27.7 | 232.7 × 33.7 | 273 × 39.7 | 329 × 48 | 223.3 × 112.3 | 251 × 125.3 |
| Next video starts at | iPad Air 11-inch (M4) | 148 × 20.5 | 164.5 × 23 | 177 × 25.5 | 192 × 27.5 | 233 × 33.5 | 273 × 39.5 | 329 × 48 | 384.5 × 56.5 | 432 × 63.5 |
| the timecode | iPhone 18 Pro | 96.3 × 20.3 | 107 × 23 | 117 × 25.3 | 128.3 × 27.7 | 157.7 × 33.7 | 185.3 × 39.7 | 223.3 × 48 | 261.7 × 56.3 | 294 × 63.3 |
| the timecode | iPad Air 11-inch (M4) | 96.5 × 20.5 | 107 × 23 | 117 × 25.5 | 128.5 × 27.5 | 158 × 33.5 | 185.5 × 39.5 | 223.5 × 48 | 261.5 × 56.5 | 294 × 63.5 |
| Reset Record Run (its row) | iPhone 18 Pro | 370 × 52 | 370 × 54 | 370 × 56 | 370 × 59 | 370 × 63.7 | 370 × 69.7 | 370 × 78 | 370 × 142.3 | 370 × 155.3 |
| Reset Record Run (its row) | iPad Air 11-inch (M4) | 440 × 52 | 440 × 54 | 440 × 56 | 440 × 59 | 652 × 63.5 | 652 × 69.5 | 652 × 78 | 652 × 86.5 | 652 × 93.5 |
| Focus and exposure (its row) | iPhone 18 Pro | 370 × 40.3 | 370 × 43 | 370 × 45.3 | 370 × 47.7 | 370 × 53.7 | 370 × 59.7 | 370 × 116 | 370 × 132.3 | 370 × 145.3 |
| Focus and exposure (its row) | iPad Air 11-inch (M4) | 440 × 40.5 | 440 × 43 | 440 × 45.5 | 440 × 47.5 | 652 × 53.5 | 652 × 59.5 | 652 × 68 | 652 × 76.5 | 652 × 83.5 |

If a measuring test fails, the exception is withdrawn.

#### Trial: text findings settled by measurement

The audit's "Text clipped" and Dynamic Type findings on texts that are whole have each needed an
investigation, a measuring test and an exception of their own. By the maintainer's decision of
2026-12-25 one rule for them is on trial. **It changes no result yet:** it writes what it would do to
the test log, in lines that start with "Text rule (trial)". No finding is set aside by it before the
maintainer has seen the trial and approved the rule.
1.3.0's full run has it, to show how it judges the findings of a real run. It runs only after a test that
already failed on such a finding, and that test stays failed.

When a finding on a text is left after the audit's three rounds, the text's frame and a cut of the
screenshot are kept, and after the test the app is launched again with the test's launch arguments, at
the default and the largest text size (`MeasuredTextRule.swift`). The whole text is laid out by UIKit
in each of the system's text styles, in the width it has on screen (`MeasuredText` in
`Tests/TextMeasurementTests/MeasuredText.swift`, unit-tested without the app). The rule passes a text
only when one style, in one weight, fits at both sizes:

- the frame's width is within 1.5 points of the layout's, and its height within 0.75 points, plus 2%
  of a line for each further line;
- the drawn letters reach as far as the layout's on all four sides, within 1.5 points, and cover
  between 80% and 125% of its area.

Everything else keeps its finding: a finding with no element, an element that isn't a text (a whole
row), a text partly out of the window, a text that launching again doesn't show in the same place,
because the test reached it by tapping, and two texts that read the same. The rule doesn't measure the
seven sizes between the default and the largest.

`testTheTextRuleTellsWholeTextsFromBrokenOnes` is the proof, on a Debug-only screen
(`-NopeTextRuleGallery`): five whole texts must pass, and ten broken ones must keep their finding (cut
to one line, to two lines and by a low frame; of a fixed size, small and large; capped; shrunk to fit;
cropped below and at the side; partly covered). `testTheTextRuleMeasuresAFindingByLaunchingAgain`
checks the way from a finding to its judgment.

First run (52205081744, iPhone, iOS 27.2, 2026-12-28): all ten broken texts kept their finding, and four of
the five whole ones passed. The fifth, a centered text of two lines, kept its finding: its lines were
compared with leading ones, whose letters start elsewhere, while their size and area were the same. A
text's lines are now compared centered and trailing too. The second test failed on its own wording: it
expected the style "body", and other styles draw the same letters.

Second run (iPhone 52210838259, iPad 52210850418): on iPhone all fifteen were judged right. On iPad four texts
meant to be broken passed, because they weren't: with the iPad's width they had room for every word (the cut
line was 537 points wide, exactly the whole text). The screen now gives its texts an iPhone's width on iPad too.

Third run (iPad 52218385718, 2026-12-28): all fifteen judged right, so each device has judged all of them
right once (the iPhone in the second run). That is proof on texts made for it, not on findings of a real run,
and one run per device.

#### Help pages in the iPad sheet

In build run 50185300955 every audit of the Help topic "A photo was not saved" at the largest
text size in `testHelpAtTheLargestTextSize` on iPad reported "Dynamic Type font sizes are
unsupported" ("User will not be able to change the font size of this element") with no element;
on the Mac's iPad Simulator two audits of three did. Which text it measured couldn't be found: with
the topic's bulleted list removed the audit reported nothing; with the list's first three lines,
once; with its last three, or any one line alone, nothing. The bullet dots and the screen under the
sheet were ruled out. It depends on how far the page runs, as a row cut by the sheet's lower edge
does, not on a text. By the maintainer's decision of 2026-12-18 the test's Help audits
(`auditHelpPageRowByRow`) set aside, on iPad only, a Dynamic Type finding that names no element,
and log each one; every other finding fails, and each page is audited until every text has been
in view in an audit, so every row is audited whole. `HelpSheetAuditRuleTests` checks the rule
both ways. Until 1.3.0 the page was audited after each of at most 12 scrolls, which never reached a
long page's end, because an audit can leave the list somewhere else; the helper now reads the page
to its end first and then scrolls to each text not audited yet, and a page whose end isn't reached
fails. The topics and the search results have tests of their own since then
(`testHelpTopicsAtTheLargestTextSize`, `testHelpSearchAtTheLargestTextSize`). A search for "raw"
finds over 30 topics, more than a test can scroll through, so its first screen is audited, and a
search for "paired raw" to its end.

#### Menu bar tests

The iPad menu bar's menus are drawn by another process: SpringBoard's element tree shows
`RemotePlaceholder` windows and no menu or search field, so the Help menu's command,
"Photivra Nope Camera Help", is the only sign that the menu is open (iPad Air 11-inch (M4)
Simulator, iOS 27.2, 2026-12-11). After Command-? the command was readable at 1.6 seconds.
In a newly started Simulator, Command-? opened the menu only after an earlier key of the same
boot. Each `typeKey` attaches a keyboard for that key, and SpringBoard registers its key commands,
Command-? among them, only when the first key of a boot arrives (in the Simulator's log, 40 ms
after the key). So a first Command-? went to the app as plain keys and opened nothing:
`testCommandQuestionMarkOpensHelp`, which runs first of the two, failed in three fresh boots of a
new iPad Air 11-inch (M4) Simulator, iOS 27.2, and `testTheHelpMenuOpensNothingInTheLockScreenCamera`
passed after it (2026-12-12; item 46 of the 1.1 bug list). An older Simulator passed 20 of 20:
Xcode had attached a lasting hardware keyboard to it at boot, which CI doesn't have. The
kAXErrorServerNotFound lines logged meanwhile name `pointeruid`, not the menu, and show in
passing runs too.

`openHelpMenu` therefore presses Escape first, which the camera ignores while the Quick menu is
closed, and makes no query for 3 seconds: SpringBoard starts its keyboard service 0.6 to 1.7
seconds after the boot's first key, and with Shift sent first (which sent no key events but did
register the commands) the tap on the command came during that start, got no idle reply, and
every later SpringBoard idle wait in the boot timed out at 60 seconds. It then presses Command-?
once and looks for the command up to 20 times half a second apart, returns it no sooner than
2.5 seconds after the key, when the menu's search field has shown the keyboard's shortcut bar,
and presses Escape when it didn't show. The tests fail a tap on the command that takes over 30
seconds; it takes about 1.3. Whether a second Command-? closes an open menu isn't known, so the
key is pressed once.

On a real iPad without a hardware keyboard the command never appeared. First, about 20 queries in
5.3 seconds with no accessibility error. Then on 2026-12-12, on an iPad Air (5th generation) at
`4b4deec3`, both tests failed at the menu step: after Command-? the command didn't show in 20
queries half a second apart, with kAXErrorServerNotFound logged for the remote element
throughout. Whether the menu opened and couldn't be read, or didn't open, isn't known; no run
with a hardware keyboard was made. The owner decided on 2026-12-12 to skip both tests on a real
iPad, on the reading that iPadOS doesn't open the menu bar from a simulated Command-? key without
a hardware keyboard. Both tests call `skipTheMenuBarOnARealIPad()`, which throws `XCTSkip` outside
the Simulator (with or without a keyboard), so the Simulator still runs them. On a real iPad the
Help menu is checked by hand instead, with a hardware keyboard: Command-? opens the Help menu with
"Photivra Nope Camera Help", choosing it opens Help, and in the Lock Screen camera it opens
nothing.

#### Findings on an element that is gone

An audit finding's element is bound to the accessibility element the audit found, and the
screen can change before the finding is judged: on iPad the Settings popover lays its rows out
again after a scroll (issue #177), and the row the audit named is replaced by a new one with the
same text. Reading the `label`, `frame`, `identifier` or `elementType` of such an element records
a test failure, "Failed to get matching snapshot: No matches found for Descendant with identity
binding to AX element", even when `exists` answered true a moment before. That was
`testGuideOpensFromSettingsAndNotFromAbout` failing on the iPad Air 11-inch (M4) with iOS 27.2 (3 of 4
runs on 2026-11-22, and again in the iPad shard 3 run of 2026-11-24): a finding on the "How to Use nope."
row's text (the row is Quick Start since issue #237), read by a rule that set aside other findings.

So the rules never read the element itself:

- Every rule that judges a finding, and every failure message, reads the element through
  `XCUIAccessibilityAuditIssue.currentElement` (`UITestSupport.swift`): `exists`, then one
  `snapshot()`, which throws instead of failing the test. It is `nil` when the audit named no
  element or the element is gone; a failure on such an element says "an element no longer on
  screen".
- When an audit reports a finding whose element is already gone,
  `performCompleteAccessibilityAudit` waits for the layout to hold still, up to three seconds
  (`waitForStillLayout`, issue #334), and audits it once more, and that audit's findings are judged instead.
- A finding whose element is gone again is not one the audit named no element for: the rules for
  element-less findings don't apply to it, and a rule that places or names an element (by frame,
  label or identifier) can't set it aside, so it fails. Only the rules that already skipped an
  element that doesn't exist still do: after a scroll (`audit(_:afterScrolling: true)`) a finding
  whose element is gone is skipped as one whose text isn't on screen now, and a contrast finding
  on a scrolling camera screen is skipped as one not wholly on screen.
- Between the three audits of `audit(_:)`, each finding's label is read before the next audit,
  and the next audit's finding is the one kept, so a row laid out again between audits still
  counts as reported again. A finding whose element was gone before its label could be read
  counts as reported again by a later finding of the same type and description, and so does a later finding whose element is gone.
- `XCUIAccessibilityAuditIssue.element` is looked up on every read and is `nil` while the lookup finds
  nothing, so one finding can have an element in one read and none in the next, and the log's "no
  element" can mean either. Until 2026-12-25 a finding with an element and one without never counted
  as the same. In the iPad run of 2026-12-24, 16:03, `testVideoDetailsAtTheLargestTextSize` got the same
  Dynamic Type finding in all three rounds and passed: the log shows the third finding's element found
  on the lookup's second try, right after it was logged as "no element", while the earlier finding's
  element still wasn't. Now only two labels that were both read make two findings of one type
  different; otherwise the description decides.

The lazy Settings list on iPad also removes rows scrolled out of the popover. In
`testOverlaySettingsAndManualTools` full-window swipes looked for the Viewfinder Overlays row: one
swipe brought it in below the popover's lower edge, where it reads as not hittable, and the next
flung it past the top, after which it no longer existed and the tap failed ("No matches found",
about one run in three on the iPad Air 11-inch (M4) with iOS 27.2). The test now opens the page
with `openOverlaySettings`, as the other overlay tests do: drags of a third of the popover's height,
until the row is wholly inside it; the Grid Style choices on the page are found the same way.

#### Timed readings and controls that end on their own

Two failures in the CI run of pull request #89 came from timing on a loaded runner, not from the
app:

- **Readings dropped at the start.** `testTooCloseSuggestsTheUltraWideAndNeverSwitchesByItself`
  (iPad shard 5) waited 20 seconds for "Switch to Ultra Wide", which never came. The `tooClose`
  scenario sent its reading 12 times, a quarter second apart (3 seconds), and the close-up
  detector needs 2 seconds of them; the model drops readings that arrive before the lens is
  known or before full auto's shutter limit applies, so a slow start left too few. The scenario
  now sends 120 (30 seconds, longer than the tests wait), and `closeUpSweep` rests for 120
  readings instead of 12. A simulated reading stream that a test waits on lasts longer than that
  wait.
- **A control gone before the tap.** `testTheCloseUpSwitchIsDisabledDuringTheCountdown` (iPhone
  shard 2) failed with "Failed to get matching snapshot" on `if cancel.exists { cancel.tap() }`:
  the countdown ended between the two calls, because `tap()` waits for the app to be idle and
  then looks the element up again. A control that can go away by itself (Cancel Timer at the
  end of a countdown, Stop Burst at a burst's last photo) is tapped with `tapIfStillThere(_:)`
  (`UITestSupport.swift`), which expects only the "no longer found" failure for that one tap;
  the test then checks the outcome it needs. Controls that stay until they are tapped are tapped
  directly, so a missing one still fails. It is used in
  `testTheCloseUpSwitchIsDisabledDuringTheCountdown` and `testDriveCardsAtTheLargestTextSize`
  (Cancel Timer after an audit), in `testBurstLargestText` and
  `testLevelBecomesLevelUnderASheetAndDuringABurst` (Stop Burst after an audit or a wait), and
  in `testViewerNewPhotoWhileOpen` (`PhotoViewerUITests.swift`; Stop of the interval series,
  which can end on its own while the viewer is open).

Reviews of the iPad and iPhone shards and the watch tests after that run found the same kinds of
hazard in other tests, and the tests now follow these rules:

- **No audit inside a short countdown that a later check needs.** A 10-second countdown is
  checked and cancelled first; the audit runs in a further countdown that nothing after it
  depends on, which then ends with its photo, or in `launchCountingDown`'s 60-second countdown
  (`LensWhileBusyUITests.swift`). The same goes for a burst, which without a limit ends on its
  own at 50 photos (about 20 seconds in the `burst` scenario): it is stopped before the audit,
  or the audited burst is left to end. A burst that ends at 50 photos has the card "Burst
  stopped at 50 photos, the most one burst takes."; only a burst the person stops has the
  "photos saved" summary, so a test that waits for the end of a burst left to end waits for
  the first (`testBurstNightModeIsAllRed`), and one that may or may not have stopped it waits
  for Start Burst and accepts either (`testBurstLargestText`). A focus bracket that must
  outlast an audit or a trip to the background takes 50 frames; an astro run keeps the
  10-second start delay.
- **Scripted timings longer than a slow runner's steps.** The simulated level becomes level
  after 20 seconds (`SimulatedGravity`), the night-mode search test switches after 60 and 30
  seconds, the Shortcuts countdown tests use 30 seconds, and the Keep Screen On tests that act
  before the screen dims use a 15-second dim (`slowKeepScreenOnTimes`).
- **Brief states polled quickly or held.** Lock shows for three seconds after a tap: the tests
  about it poll every 50 ms, and the tests that aren't about its fade launch with
  `-NopeSimulatedAssistiveTechnology`, which holds it.
- **Going away is waited for.** A check that something goes after an action uses
  `waitForNonExistence`, not `XCTAssertFalse(x.waitForExistence(timeout:))`, which fails when it
  goes a moment later. A check that something never appears keeps the latter.
- **Settings rows below the bar.** In the iPad popover the list runs under its navigation bar,
  where a row reads as hittable but a tap lands on the bar. `settingsElement`,
  `scrollSettings(_:to:)` and `open(_:row:)` scroll with short, held drags inside the list until
  the row is in its part below the bar (`visibleSettingsFrame(_:in:)`), and tests no longer fling
  Settings with full-window swipes.
- **Turns and sheets waited for.** After a rotation the tests wait for the window's shape, not a
  fixed time; the shutter is tapped once a closing sheet has gone and Take Photo is enabled
  (`waitForTheShutter`); labels that change when the phone answers are waited for on the watch.

`testBurstSlideOffStops` (`BurstUITests.swift`) was reviewed and left as it is.

**Status: not yet built or run.** These changes touch shared helpers (`UITestSupport.swift`, the
Settings helpers of `NopeAppUITests.swift`, the watch's `SimulatedPhone`) and so every UI test.
Before they count as fixed: one build for testing for iPhone, iPad and the watch; the tests named
above and the two that failed in that run, ten times each on the device where each failed
(`NOPE_UI_TEST_REPEAT=10 scripts/run-ui-test-shard.sh --only …`); every shard once on an idle
Mac (`scripts/run-all-tests.sh`, with `--oldest-os` for iOS 26.5 and watchOS 26), with the
per-test times compared with the last full run; and, once the on-demand workflow is on `main`,
the two tests that failed in the CI run at 20 repeats on the runner. Until then each is recorded
here as "passes locally; not yet shown on the runner" once it has passed on the Mac.

#### Audits that don't finish

In build 44185929631 two tests failed with "Audit failed to complete in time" (XCTest's error
-56): `testComparisonShotShowsBothPicturesAndTheirDetails` on iPhone and
`testLastPhotoDetailsAtTheLargestTextSize` on iPad. Both failed in the audit that follows a
scroll (`audit(_:afterScrolling: true)`), in its first pass, so the rule about repeated audits
played no part. XCTest gives an audit 15 seconds. On a Mac the compare test failed the same way
six times out of six: on the compare details, scrolled to the identifier row, the whole audit
ran into the 15 seconds and so did the contrast check alone (the same list's audit before the
scroll took two seconds); `performCompleteAccessibilityAudit`, which runs one audit per check
after such a timeout, has nothing smaller than one check to fall back to. On the iPad runner
the audit of the last photo's details after a scroll had taken about ten seconds when it passed
(build 44149517211).

After a scroll every contrast finding is ignored (see `audit(_:)` above: the rows are
contrast-checked before scrolling), and so are the contrast or Dynamic Type findings of a test
that skips that check. `audit(_:)` and `auditScrollingScreen(_:)` now leave a check whose every
finding is ignored out of the audit, so the slowest check doesn't run where its result was
thrown away; what fails a test is unchanged. With that the compare test passes on a Mac (three
of three runs on iPhone, two of two on iPad). When an audit does time out,
`performCompleteAccessibilityAudit` writes to the test log how long it ran and how long each
check then took alone, which XCTest's error doesn't say. Why the contrast check doesn't finish
on that part of the compare details isn't known.

The contrast check alone doesn't finish either on an open iPhone Duo while the White Balance dial is open
(iOS 27.2 Simulator, 2027-01-01): it stopped after 15 seconds in every try, at each of the seven regular
text sizes, over a white, a black and the usual scene and in Night Mode. Every other check finishes there in
about two seconds, and with the other dials the contrast check takes less than one. No single part of the
dial is the cause: in a build for measuring only, it finished with Presets left out and found nothing, and
stopped again with the whole row of Presets, Measure and Tint left out. So everything but Presets passes
Apple's check there, and `testTheWhiteBalanceDialKeepsItsContrast` measures every text and symbol of the
dial, Presets too, from the picture.

One committed test starts that audit on an open iPhone Duo: `testManualDialForEachControl`, which audits each
dial. It fails there with "Audit failed to complete in time" when it comes to White Balance, and passes
elsewhere. `testWhiteBalanceIsMeasuredFromAGrayCard` and `testManualControlsNightMode` also audit with this dial
open and finished there (2027-01-01); the first one's audit reports the word "Tint" (see "The contrast of "Tint" on
an open iPhone Duo"). The check stays in the test.

##### The camera list's place at the largest text size

The contrast check also doesn't finish at one place of the camera's list at the largest text size, found in
`testLightMeterAtTheLargestTextSize` (iPhone 18 Pro Simulator, iOS 27.2, 2027-01-01). With the name "Aperture"
85 to 86 points below the top of the screen it ran into the 15 seconds, with Camera Body Look (at 85.0 and 85.3)
and without it (at 86.0), so the look isn't the cause; without the look it was watched for 2 minutes 45 seconds
and hadn't ended. At the other places tried, from 101 points to above the screen, it took 0.30 to 0.45 seconds
either way, and at the top of the list 0.26 to 0.38 seconds. Why it doesn't finish at that place isn't known.

`auditScrollingScreen(_:)` scrolls until the shutter stops moving, but at that text size the shutter is pinned and
never moves, so the test was left in the middle of the list, at a place that differed by some points between runs.
It now scrolls until the list itself stops moving, and the audit, with the same checks and time limit, runs at the
top. The other callers of `auditScrollingScreen(_:)` are unchanged.

##### After an audit that timed out

XCTest gives up after 15 seconds, but the audit itself goes on in the Simulator's `testmanagerd`: a sample
showed it counting the colors of a picture (`AXAuditContrastDetectionManager`). After several such audits that
process used 12 or more processor cores for hours and slowed every test on the Mac. So in a pass on the iPhone
Duo:

- Run `testManualDialForEachControl` last in each pass with the iPhone open.
- Shut the Simulator down after it and start it again before the next test
  (`xcrun simctl shutdown <udid>`, `xcrun simctl boot <udid>`). Do the same after any other audit that timed out.

#### Contrast findings set aside by measurement

An owner decision of 2026-11-19, from a code review of 1.0.0. The contrast audit of the
iOS 26.5 Simulator reported text that screenshots show far above the minimum: the "Guides"
header of Viewfinder Overlays (`testOverlaySettingsAndManualTools`), black on `#EFEFF3`, about
18:1, reported in every run on iOS 26.5 and in none on iOS 27.2.

The rule: every audit goes through `performCompleteAccessibilityAudit`
(`UITestSupport.swift`), which, for each contrast finding on an element that exists and lies
wholly in the window, cuts the element's frame (read in one snapshot) from a screenshot of the
app and measures its contrast
(`MeasuredContrast` in `Tests/ContrastMeasurementTests/MeasuredContrast.swift`, which the UI
test target builds too; issue #336): the frame's most common color is the
background, and the foreground is the color that at least 0.5% of the frame's pixels reach
(nine pixels at least); the ratio is the WCAG 2.2 contrast of the two. The finding is set aside
only when the measured ratio is **7:1 or more**, WCAG 2.2's enhanced level for text (1.4.6). A
finding measured below its minimum, one on an element that isn't wholly in the window, one with
no element, and every finding of another type go on to the test's own rules as before, so text that
is really low in contrast still fails.

A finding on a control that isn't enabled is set aside at **3:1 or more** instead, the floor of
a disabled control's text and symbols (issue #142, decision 51; docs/design/tokens.md, "Disabled
controls"): the audit reports text under 4.5:1, and a disabled control is drawn between the two
on purpose. Below 3:1 the finding is kept and fails. The floor with Increase Contrast, 4.5:1
outside Night Mode, isn't applied here, because the UI tests can't turn that setting on;
`DisabledContrastUITests` measures that look in the button gallery.

Each finding set aside is written to the test log as "Contrast finding set aside", with the
finding, the element's label, identifier and frame, the measured ratio and the iOS version, and
the element's screenshot is attached to the test result under the same ratio and version. A
finding measured and kept is logged as "Contrast finding kept" with its ratio.
`MeasuredContrastTests`, a unit test target (`ContrastMeasurementTests`) that launches no app,
checks the measurement on drawn images: the WCAG formula's fixed points
(21:1 for white on black, 5.25:1 for the night red on black), the background found by count, and
that a few stray pixels can't raise the result.

In Night Mode the minimum is **4.5:1**, WCAG 2.2's minimum for text (the maintainer's decision of
2026-12-25): the night red on black is 5.25:1 at best, so no finding there could ever reach 7:1.
Night Mode is read from the picture: every pixel of the element's frame must be a shade of red or
black (green and blue at most 2 of 255), and one pixel of another color keeps 7:1. The case behind
it is `testOverlaysAreSolidInNightMode` on iPhone: the audit reported "-1" and "-2" on the meter
scale in three rounds, and both measured 5.25:1. A darker red still fails: the secondary gray under
the night red is 2.85:1.

##### Contrast on iPad sheets

By the maintainer's decision of 2026-12-27, for text in the list of a sheet or popover on iPad:

- the minimum is **4.5:1**, WCAG 2.2's minimum for text. The system's secondary gray on a dark sheet's
  rows is 5.3:1. The audit reported it in What's in This Video ("Built-in" and "15 bytes", 5.29:1);
- a text that the title bar or the sheet's lower edge cuts off, or hides, isn't measured, and the
  finding is set aside: the picture of its frame shows the blurred bar ("Microphone", 1.21:1) or the camera
  behind the sheet ("LUTs Only When You Choose", 1.00:1).

Each finding set aside is logged with its reason. The list, or the page of text such as Honesty, must hold the element, so nothing on the camera
beside a popover is meant, and on iPhone nothing changes. `MeasuredContrastTests` tests both rules. The app's
themes are still measured at 7:1 by their own tests (`AppearanceMeasuredUITests`).

1.2.0 also sets aside, in every audit of the camera, a finding on the small meter text at
4.5:1 or more. 1.3.0 doesn't: that text is in the text color, at 7:1 or more ("Backgrounds over the live picture"; the maintainer's decision of 2026-12-26).

The element's part is cut from the screen's screenshot, turned to the device's upright pixels
when the device is on its side. The app's own screenshot is cut off there: until 2026-12-26 the
viewer's "Share…" and "Open in Photos" sideways fell on plain black and weren't measured. "+n",
whose 44-point target is larger than its pill, is measured inside the pill (`testThreePillsAndMore`).

Night mode's form rows are judged at that minimum too: the night red is 5.0:1 on their
`#1C0000` (`NopeColor.nightRowUnderMultiply`). Until 2026-11-19 they were `#2C0000` in sheets
(4.74:1), which the iOS 26.5 audit reported as "Contrast nearly passed" (`testProcessedMarkerAtTheLargestTextSizeRightToLeftAndNightMode`,
`testProcessedMarkerOnALensWithoutRAW`).

#### Backgrounds over the live picture

Issues #250 and #264, decisions 138 to 140. The controls over the live picture sit on one
shared token, `NopeMaterial.backing` (docs/design/tokens.md, "Materials"): the panel color at
the person's Overlay Opacity, 90% by default (issue #446), over
`.ultraThinMaterial`. Until 1.3.0 it was 80% with Standard, 88% with Blue and White and 90% with the
other themes and Custom; those are now the lowest values at which each theme's text passes
(`NopeMaterial.passingDimming(for:)`), below which text gets a thin edge. It is solid with Reduce Transparency, Increase Contrast or in Night Mode,
and Q's panel is always solid.

The values come from two checks:

- **By calculation** (`OverlayContrastTests`, unit tests): each theme's text colors on the panel
  at the theme's value, blended over a white and a black scene, with the material assumed to add
  nothing. The check covers the rows, the tiles on the picture and the meter line's accent. A
  theme takes the lowest value, in steps of 2 below 90%, at which its secondary text keeps 4.5:1
  with a margin of 0.15.
- **By measurement** (`OverlayContrastUITests`, UI tests): the simulated camera shows a white or
  a black scene (`-NopeSimulatedViewfinder white|black`) with manual controls on. Each test cuts
  the ISO readout tile, the meter scale, the Shutter dial and the Timer card from a screenshot,
  takes the frame's most common color as the background as drawn, and checks each of the theme's
  text colors against it: 4.5:1 for text, 3:1 for disabled text. The tile, the scale, the dial
  and the card draw all their text in the text color and must keep 7:1, the scale's ticks and the
  card's chevron 3:1. Q's panel is measured in a band
  inside its top padding and must be black. The tests run in Standard over both scenes; in
  Purple and Yellow and in Blue over white; in Hot Pink and in White over black; in Night Mode;
  with `-NopeSimulatedReduceTransparency YES`; and at the largest text size. Each audits the
  screen too. Increase Contrast can't be turned on in a UI test; it takes the same solid branch
  as Reduce Transparency (`OverlayContrastTests.materialsTurnSolid`).

At the default of 90% nothing has been measured yet in the themes that were below it; the
calculation says their contrast rises. The marks' lowest strengths are by calculation
(`PictureMarkTests`). How the thin edge reads at low values is to be judged on a device, outdoors.

Measured at the values before 1.3.0 on the iPhone 18 Pro Simulator, iOS 27.2, 2026-12-12. The weakest text is the secondary
text's color, which since 2026-12-26 these overlays use only for ticks and chevrons; the disabled column is the high-contrast gray
used for unfilled disabled words over the picture:

| Theme, scene | Background | Text | Secondary text | Disabled |
|---|---|---|---|---|
| Standard, white | `#232323` | 15.72:1 | 7.25:1 | 4.37:1 |
| Standard, black | `#060606` | 20.26:1 | 9.34:1 | 5.64:1 |
| Purple and Yellow, white | `#422D6E` | 8.12:1 | 5.11:1 | 4.45:1 |
| Blue, white | `#1D427E` | 9.85:1 | 5.51:1 | 4.52:1 |
| Hot Pink, black | `#EE7CB5` | 8.19:1 | 5.09:1 | 4.87:1 |
| White, black | `#DFDFDF` | 12.77:1 | 5.24:1 | 4.37:1 |
| Night Mode, Reduce Transparency | `#000000` | 21:1 | 9.68:1 | 5.85:1 |

The material darkens a light scene more than the calculation assumes: over white, Standard
measures `#232323` where 80% black alone would be `#333333`. The calculation is therefore the
stricter of the two. The readout tiles, a 30% gray over the backing, measure `#434345` over
white with Standard (white text 9.87:1; the readouts' letters were in the tile names' gray, 6.66:1,
until 2026-12-26). The iPad Air 11-inch (M4)
Simulator gives the same backgrounds (UI test results of the same commit).

Measured again on 2026-12-26 at 3a26fd5d (iPhone 18 Pro and iPad Air 11-inch Simulators, iOS 27.2),
with this text in the text color: the same backgrounds, and at least 8.12:1 for the text of the card,
the scale and the dial and 9.31:1 for the readouts', in every theme measured and on both devices.

#### Continue on the first-run screen (open)

In build 44149517211 two tests at the largest text size failed the same way, once each:
`testPresetsAtTheLargestTextSize` (iPhone shard 5) and `testLandscapeAtTheLargestTextSize` (iPad
shard 3). The test tapped Continue on the first-run screen and the camera didn't come within
ten seconds; the hierarchy and the screen recording at the failure still show the first-run
screen. The Simulator's log shows the touch reaching the app (touch down and up 71 ms apart,
then the app's own event dispatch lines), and the steps before the tap took as long as in runs
that passed. Neither ran during a remount of the runtime disk images (19 and 13 minutes into
their jobs). Both tests passed in the two builds before with the same app code, and in 25 local
runs of each on an iPhone Simulator the step worked every time; the camera model received one start request
per launch in a local check. The cause isn't known, and nothing was changed for it.

To run one shard locally, with a Simulator named as in CI:

```sh
xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeApp \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO
scripts/run-ui-test-shard.sh 1 "iPhone 18 Pro" DerivedData/Build/Products ui-tests.xcresult
```

Run this way, each test runs once, as on GitHub Actions: there is no retry (issue #333).

### On-demand UI tests

`.github/workflows/ui-tests-on-demand.yml` (`ui tests on demand`, issue #162) runs chosen UI
tests on a chosen device on a GitHub runner, each a chosen number of times, so a fix can be
checked or a flaky test told from a real failure without the Mac. It is started by hand only,
from the Actions tab or with `gh`, and only once it is on `main` (GitHub offers a manually started
workflow only from the default branch; the branch input picks the code it tests):

```sh
gh workflow run ui-tests-on-demand.yml -R Photivra/nope-camera -f branch=<branch> \
  -f tests="NopeAppUITests/NopeAppUITests/testBurstSpeedSheetFromTheSelectedWord" -f device=iPhone -f os=26 -f repeat=10
```

| Input | Values |
|---|---|
| `branch` | The branch, tag or commit to test (default `main`) |
| `tests` | Test identifiers, `Target/Class/testName` (for example `NopeWatchUITests/NopeWatchUITests/testTheShutterTakesASignedPhoto`), separated by spaces or commas |
| `device` | `iPhone`, `iPad` or `watch` |
| `os` | `27` or `26`: the Simulators of `build.yml` (`scripts/run-ui-test-shard.sh --device-for` reads them from its env), iPhone 18 Pro, iPad Air 11-inch (M4) and Apple Watch Series 12 (46mm) on 27.2, iPhone 17 Pro and Apple Watch Series 11 (46mm) on 26.5, whose runtime the job adds as `build.yml`'s 26 jobs do. `build.yml` has no iPad job on 26, so iPad with 26 is refused |
| `repeat` | Runs of each test, 1 to 20 |

It builds as `build.yml` does and runs the tests with the same scripts
(`scripts/run-ui-test-shard.sh --only`, `scripts/run-watch-ui-tests.sh --only`), each test the
given number of times (`NOPE_UI_TEST_REPEAT`, `-test-iterations`) with no retry and no second run
after an infrastructure failure. The job passes only when every run of every test passed; its
summary lists each test that failed in some runs with how many passed. It uploads the per-test
results (`test-results-ui-tests-on-demand`, 30 days) and the result bundle
(`ui-tests-on-demand-xcresult`, 7 days). Unlike `build.yml` it builds against the published C2PA
library that `Package.swift` pins by checksum, and on iPad it runs a named test that the iPad
jobs skip.

It is not a required check, not the release proof, and doesn't replace the one full run of a
release. It has no secrets and only reads the repository. Its inputs reach the steps as
environment variables; each test identifier must have the form `Target/Class/testName` and name
a test in that target's Swift files (`scripts/ui-test-run-lib.sh --only-testing`), and nothing in
an input is evaluated. `scripts/test-ui-test-shards.sh` tests the identifiers, the repeat count,
the device choices against `build.yml` and these properties of the workflow.

### Code scanning (CodeQL)

`.github/workflows/codeql.yml` (`codeql`, issue #309) runs CodeQL code scanning of the app's Swift
code. It runs by hand from the Actions tab (`gh workflow run codeql.yml -R Photivra/nope-camera
--ref <branch>`). Its weekly run on `main` and its run on a pull request that changes `codeql.yml`
are paused (issue #348, the maintainer's decision of 2026-12-21): CodeQL can't trace a build with
Xcode 27 on macOS 27 ([GitHub changelog, 2026-10-19](https://github.blog/changelog/2026-10-19-codeql-changes-for-macos-27-xcode-27-and-swift-6-4)),
so every run failed with "Bad CPU type in executable", and the app needs the iOS 27 SDK. When
CodeQL supports Xcode 27, restore the weekly schedule (Mondays, 06:23 UTC) and the pull request
run on that file's path in `codeql.yml` and `scripts/test-workflows.sh`, and close #348. The
workflow is also disabled in the repository's Actions settings, so `main`'s schedule stops before
this change reaches it; enable it again (Actions, "codeql", "Enable workflow") to run it by hand
or to restore the schedule.

It builds the app, its extensions and the Apple Watch app with `build.yml`'s Release device
build (the `release-checks` job's networking check step), traced by CodeQL in its manual build mode, and
uploads the results to code scanning. The C2PA library comes from `build.yml`'s cache when its
inputs are unchanged, otherwise it is built from source, as `testflight.yml` does; either way its
checksum must equal the pin in `Package.swift`, and it is unpacked before CodeQL starts, so the
Rust build isn't scanned. The package's test targets and `Tools/` aren't built, so they aren't
scanned.

The results are on the repository's **Security** tab, **Code scanning**, tool "CodeQL",
category `/language:swift`. Uploading them needs no repository setting on this public
repository: the workflow's `security-events: write` permission is enough. CodeQL's default setup stays off; GitHub rejects
the uploads of a CodeQL workflow while default setup is on.

It is not a required check. Its permissions are `actions: read`, `contents: read` and
`security-events: write`; it has no secrets. `scripts/test-workflows.sh` checks its triggers and
permissions.

### Siri and Shortcuts in the UI tests

XCTest can't speak to Siri or run a shortcut, so Debug builds take
`-NopeSimulatedShortcut <request>`: a number for Take Photo with that delay in seconds,
`burst<count>` for Take Photo with a count, `bracket<count>` for Take Bracket (darkest first;
`bracket<count>-metered` or `bracket<count>-brightest` for another order),
`lens-ultraWide` for Switch Lens, `preset-factory` for Apply Preset, `mode-video` for Set Camera
Mode, `record` for Start Recording, `stop-recording` for Stop Recording or `interval` for Start
Interval Shooting; several requests separated by commas are sent one after another, and the last
one's answer is shown (`interval,lens-ultraWide` asks for a lens while a series runs). The app sends
the request through the Assistant Access check and the same `ShortcutInbox` the intents use
(`AssistantGate`, issue #82) and shows what Siri would say. Access is off by default, so
`ShortcutUITests` launch with `-NopeSettings.assistantAccess YES -NopeSettings.assistantAsk never`;
`-NopeSimulatedAssistantAnswer cancel` cancels the question that Every Action and Only Before a
Photo ask (it is confirmed otherwise); a cancelled question gets no answer from the app, so the
result reads "No answer: the question was canceled." `TakePhotoIntentUITests.swift` (iOS 27 only)
runs the real Take Photo intent through the system's App Intents runner (`AppIntentsTesting`)
instead, in its own UI test target, `NopeAppIntentsUITests`, which isn't in the CI shards:
`AppIntentsTesting` links `AppIntentsTypeSupport`, which iOS 26 doesn't have, and while these
tests were in `NopeAppUITests` the test bundle couldn't be loaded on the iOS 26.5 Simulator, so
no UI test ran there ("Failed to load the test bundle"). Run them with
`-only-testing:NopeAppIntentsUITests` on an iOS 27 Simulator; no CI job runs them, so they are a
release gate, run by hand on a signed build before the release CI run. Last run: 2026-11-22, on
`int-1.0.0` with the final review's fixes, iPhone 18 Pro Simulator with iOS 27.2, Simulator
signing: all 5 passed. There are now six; they cover: access off, on with Never, on with Every Action (the runner confirms the question), a
40-second delay answered when the timer starts, the app closed, and a photo not confirmed in time
(`testAPhotoNotConfirmedInTimeIsAResultWithNoPhotoSaved`, `slowCapture`: a result with Photos
Saved 0, issue #149). The runner refuses an app
built with `CODE_SIGNING_ALLOWED=NO` ("Unable to run internal tests on a Customer build"), so
these tests are skipped in such a build and run with the Simulator's own signing (leave the
setting out). `AssistantAccessUITests.swift` covers the Settings page
(off and on, Ask First while off, the largest text size, right to left, night mode all red with
the iPad window corner excluded, search, the Lock Screen camera's read-only row) and the requests
through the check: every action refused while access is off with the refusal card and its count,
a cancelled question, the camera's hint and the This Session list, and the tip after five
confirmations. At the largest text size the audit's Dynamic Type check reports the page's switch
title, "Assistant Access", as "partially unsupported" or "Text clipped" on the iPhone and iPad Simulators (iOS 27.2)
wherever it is drawn; that one finding is set aside there, and
`testAssistantAccessTitleGrowsAtEveryTextSize` measures the switch's row growing at all nine
text sizes instead, and the page's first line with it: on the iPad Air 11-inch (M4) Simulator that line
is 52, 77, 81.5, 86.5, 97.5, 109.5, 126, 142.5 and 155.5 points high. The check, the session record, the stored settings and presets that keep the
Privacy settings are unit tested in `AssistantAccessTests`. Before Assistant Access, the request
went straight to the inbox, as described here:
(`ShortcutUITests`: a delay with the countdown, a cancelled countdown, no camera access, a burst
of three, a bracket in full auto, a bracket taken brightest first, a lens switch, and a lens switch refused during a series). The Interval drive mode is covered by
`testIntervalShootingFromTheDriveMenuInFullAuto` and the sheet's audits at the largest text size
and right-to-left; a series that stops after a time by `IntervalTimeUITests.swift` (the Stop
After picker, the hours and minutes, "At most", the check that the interval is shorter than the
time, the idle and running cards, audited at the default and largest text sizes, right to left
and in night mode). The request logic (counts, lenses, the light, interval shooting,
requests without a camera screen) is unit tested in `ShortcutTests`; a timed series (its end on
the monotonic clock, a change of the device's time, pausing, ending early, presets and the
duration of Start Interval Shooting) in `IntervalTimeTests`, with a `FakeClock` passed as the
model's `NopeClock`.

## Launch screen

The design and the reasons are in `docs/design/LAUNCH-SCREEN.md`; the build is described in
`docs/ARCHITECTURE.md`, "Launch screen".

Automated:
- `scripts/check-launch-screen.sh [<built .app>]` checks that the `LaunchBackground` color set has
  one color, opaque sRGB black, with no appearance variant; that `LaunchMark.svg` is byte for
  byte `docs/design/launch-mark.svg`, rendered as the original, and that its three paths are the
  icon's (`AppIcon.icon/Assets`) in the icon's colors; and, given a built app, that its Info.plist
  has exactly `UIColorName`, `UIImageName` and `UIImageRespectsSafeAreaInsets` (false) in
  `UILaunchScreen`, `UIStatusBarStyleLightContent`, and no launch storyboard, and (on macOS) that
  the compiled asset catalog holds both assets. `scripts/test-check-launch-screen.sh` has a
  passing and a failing case for each. The repository checks run both on every pull request; the
  `ui-build` job checks the app it builds.
- `LaunchHandOffUITests.swift` launches the `slowStart` scenario, whose camera stays starting
  until the app first goes to the background, and checks the first start: one element
  "Starting the camera…", no spinner, the mark's frame 78 × 54 points, centered across the window
  and 3 points above its center (within a point, from the screenshot's pixels), the picture
  black outside it, the screen black and the status bar's content white in the light
  appearance, red only in night mode, the audit, the largest text size and right to left (in the
  dark appearance); then that the indicator ends when the camera runs and stays gone after the
  background and a lens change, and that first run ends it; and that the shutter and Q are
  there under the indicator, whole, inside the window and usable (`testFirstStartKeepsTheControlsWhole`,
  on the iPhone and the iPad, at the default and the largest text size). At the largest text
  size (the scrolling layout, LAUNCH-SCREEN.md, 13) `testFirstStartAtTheLargestTextSizeAndRightToLeft`
  also checks that the lens rows don't exist during the first start, that Take Photo and Quick
  Menu exist, are whole and can be pressed, that no button intersects the indicator, that the
  audit passes with no finding set aside, and that the rows exist and the indicator is gone once
  the camera runs.
- `FirstStartTests` (NopeCore) covers `CameraModel.isFirstStart`; `StartIndicatorTests` (NopeUI)
  the mark's geometry and colors, and the arithmetic of the rule that leaves out the words and
  the plate where they would come within `NopeSpace.s` (12 points) of the pinned row
  (`StartIndicator.wordsFit(plateExtent:roomBelowCenter:)`). The UI tests can't make a window
  that short, so that case is check 11 below.

A UI test can't capture the launch screen: iOS draws it before the app runs. On the Simulator
it can be held for a screenshot:

```sh
xcrun simctl erase <device>          # or a new device: see "Kept launch screens" below
xcrun simctl boot <device>
xcrun simctl ui <device> appearance light
xcrun simctl install <device> <path>/nope.app
xcrun simctl launch --wait-for-debugger <device> com.photivra.nope.dev
xcrun simctl io <device> screenshot launch.png
xcrun simctl terminate <device> com.photivra.nope.dev
```

`--wait-for-debugger` holds the launch screen: the app's process is stopped (state `T` in `ps`)
before its first line of code, and the launch screen stayed up for as long as it was held (23
seconds, the longest tried, on an iPhone 17 Pro Simulator with iOS 27.2, 2026-11-18). Measured
that day with this method, in the light and the dark appearance, on an iPhone 17 Pro, an iPhone
SE (3rd generation) and an iPad Pro 13-inch (M5) in portrait, all iOS 27.2: every pixel outside
the mark, the status bar and the home indicator band was `#000000`; the status bar's content was
white; the mark's lit pixels were 78 × 54 points, centered across and 3 points above the
screen's center, unscaled, in `#EDEDEE` and `#40C8E0`; and the app's first start
(`-NopeSimulatedCamera slowStart`) drew the mark in the same pixels and colors. So the
`UILaunchScreen` image is placed as the design asks and the launch storyboard of the design's
section 6.2 isn't needed.

Kept launch screens: on the Simulator `simctl uninstall` and a new install did not replace the
launch screen iOS had kept from the previous build (the old period color still showed); erasing
the device did. Erase the device, or use a new one, before checking a changed launch screen.

Colors: Xcode's asset compiler reads an SVG's colors as Display P3 and stores the launch image in
sRGB. With the icon's `#40C8E0` written in the SVG the launch screen's period was `#00CBE4`; the
SVG therefore writes the period as `#6AC5DD`, the Display P3 value of sRGB `#40C8E0`, and the
launch screen shows `#40C8E0` (measured as above). `#EDEDEE` is the same in both spaces.

By hand, once for each release and again when a file of the design's section 6 changes (record
the results here):
1. Each Simulator check above also on the iPad in landscape and in Split View, and on the iPhone
   Duo closed and open.
2. A recording of a launch in the light appearance, stepped through frame by frame: no frame
   between the launch screen and the camera is lighter than the launch screen, and the mark is in
   the same pixels until it fades.
3. On an iPhone, an iPad and an iPhone Duo: a cold start (restart, wait a minute, open) and a
   start from the app switcher, in the light and the dark appearance, recorded, and filmed at
   240 frames a second for a single bright frame. Note how long the launch screen and the first
   start last.
4. On an iPhone, starting the app held sideways, both ways round: the mark stays upright and in
   place, with no turn that can be seen. If a turn shows, option A ships.
5. Night Mode on, the app opened in a dark room: nothing white but the status bar and the mark
   before the red camera; the mark turns red in one frame and doesn't move.
6. The Lock Screen camera, with Night Mode off and on: what iOS shows before the extension's first
   frame; nothing brighter than black, then red from the first frame in Night Mode, and the
   indicator for its first start.
7. Smart Invert and Classic Invert: the launch screen and the first frame agree. If iOS inverts
   one and not the other, option A ships.
8. First run on a fresh install, in each appearance: the mark, then the statements, nothing in
   between (black to white once in the light appearance, as decided).
9. After an update: install release 0.3.0, open it, install the new build over it, open it, and
   record whether the old launch screen is shown once.
10. The Home Screen icon is still the Icon Composer icon now that the app has an asset catalog.
11. At the largest text size, in a window too short for the words (an iPad in Stage Manager or
    Split View at its smallest height, or the 4.7-inch iPhone with `-NopeSimulatedCamera
    slowStart`): the first start shows the mark alone, with no words and no plate, at the
    window's center; VoiceOver still reads "Starting the camera…"; the pinned row is drawn and
    nothing else is until the camera runs. In a taller window the words and the plate show.

## Accessibility pass on the Simulator (1.1.0)

The owner decided on 2026-12-07 that 1.1.0 ships the manual's VoiceOver and Voice Control
topics after an accessibility pass on the Simulator (the `accessibility-pass` gate of
`manual/gates.json`). The pass was run on 2026-12-07 on the `int-1.1.0` code of that day, on an
iPhone 18 Pro and an iPad Air 11-inch (M4) Simulator, iOS 27.2. Accessibility Inspector's window
could not be driven in that session, so the pass used the same audit engine through XCTest
(`performAccessibilityAudit`, which runs the Inspector's audit) and read each screen's
accessibility tree in the order XCTest reports it, with each element's label (the name VoiceOver
reads and Voice Control answers to), value and identifier.

What was checked, on both devices:

- **The audits:** 24 UI tests that audit the main screens, each passed once on each device:
  the camera at the largest text size and in Night Mode, the largest text size with its scrolling
  layout, Q at the largest text size and in Night Mode, Settings at the default size, at the
  largest size and in Night Mode, Help at the largest size, in
  the dark appearance, in Night Mode and its controls, and the Light Meter, Appearance, Presets,
  Interval, Bracket, Last Photo viewer, What's in This Photo, guide, Honesty and Send Feedback
  screens at the largest text size, and the button gallery
  (`testCameraShellAtTheLargestTextSize`, `testCameraShellNightMode`, `testLargestTextSize`,
  `testQuickMenuLargestText`, `testQuickMenuNightMode`, `testSettingsScreensPassAccessibilityAudits`,
  `testSettingsAtTheLargestTextSize`,
  `testNightModeSettingsScreensAtTheLargestTextSize`, `testHelpAtTheLargestTextSize`,
  `testHelpInNightModeIsAllRed`, `testHelpControlsPassAudits`,
  `testLightMeterAtTheLargestTextSize`, `testAppearanceAtTheLargestTextSize`,
  `testPresetsAtTheLargestTextSize`, `testViewerLargestText`, `testDetailsLargestText`,
  `testGuideAtTheLargestTextSize`, `testHonestyEntriesAtTheLargestTextSizeRightToLeftAndInNightMode`,
  `testFeedbackAtTheLargestTextSize`, `testIntervalSheetAtTheLargestTextSizeAndRightToLeft`,
  `testBracketAtTheLargestTextSize`, `testButtonTypesPassAccessibilityAudits`).
- **Reading order and names:** the camera, Q, Settings, Help's home page and a Help topic
  (Presets), at the default text size in the dark appearance and at the largest accessibility
  size in the light and dark appearance and in Night Mode. On the camera the order is the format
  chip, the viewfinder (its value names the lens and the format), Manual Controls, the lenses,
  Switch Camera, the modes, Take Photo, the Photos button and Q. Every enabled button, switch,
  slider and field on these screens has a name; no two controls on a screen share a name, with
  the one exception below.

Findings:

- iPad, with Q open: the camera's Settings button and Q's Settings row are both on the screen, so
  Voice Control's "Tap Settings" shows numbers to choose between them. Both open Settings. Left
  for 1.2 (`docs/plans/notes-1.1/FX2.md`).
- On the camera, Take Photo comes before the Photos button to its left in the reading order. The
  manual's VoiceOver topic says only that the controls are read from the top of the screen to the
  bottom, which holds. Listed for the owner (`FX2.md`).
- Nothing else: no audit finding beyond those each test already sets aside (see "Audit
  coverage").

Not covered by this pass: VoiceOver, Voice Control and Switch Control used by hand, which the
Simulator doesn't run, and the Apple Watch. A pass by hand with VoiceOver on a physical iPhone is
still recommended before release; it is optional for the owner. `store/accessibility-status.json`
keeps `manualPass` at `null`: that field records a pass by hand on a device, and the site prints
it as "By hand on an iPhone".

## Accessibility pass by hand (1.2.0, issue #320)

The script for the pass the maintainer does on an iPhone, an iPad and an Apple Watch (decision
174). It needs no experience with these features: each row says what to do and what should
happen. **Not run yet.** Run it once every 1.2.0 change is in `int-1.2.0`, on the build that will
ship.

It covers the common tasks of [`accessibility-label.md`](store/accessibility-label.md) and what is
new in 1.2.0. The words to expect were read on 2026-12-21 from the code and Help of
`int-1.2.0` and of the 1.2.0 branches not merged yet; none of them has been heard on a device. If
a row's words differ from the app's but the app's make sense, write down what you heard and carry
on: the script may be what is wrong. Rows marked **1.2** are new or changed in 1.2.0.

### Before you start

1. **Install the build** on the iPhone (the watch app comes with it) and the iPad. Task 1 needs the
   first-run screen, so delete the app first. **Deleting it removes its settings, presets and
   picture styles.** Photos already saved to Photos stay.
2. **Set the shortcut.** In the Settings app, open Accessibility, then Accessibility Shortcut, and
   choose VoiceOver, Voice Control, Switch Control and Full Keyboard Access. Three presses of the
   side button (the top button on iPad) then turn each one on or off. **This is also the way out if
   you get stuck.** Check it before the first part.
3. **Have at hand** a keyboard that connects to the iPhone and the iPad, and one `.cube` file saved
   in Files (for picture styles).
4. **Turn on one feature at a time.** Turn it off again before the next part.
5. **Mark each row** in its device's column: `P` it worked; `F` it didn't; `–` it isn't on this
   device. Beside an `F`, write what you did and what you heard or saw. Keep going after an `F`,
   unless it stops the task.

A row also fails when any of these happens, whatever else it says:

- a button or value is skipped, or is read as "button" with no name;
- a name doesn't say what the control does;
- the reading jumps to another part of the screen by itself, or starts again from the top;
- you can't leave a screen without turning the feature off;
- you needed to look at the screen to finish (VoiceOver), or to touch it (Voice Control, Switch
  Control and the keyboard).

### Part 1: VoiceOver on the iPhone and the iPad

The gestures you need. To try them first, open Accessibility, VoiceOver, VoiceOver Practice in
the Settings app. Apple's guide:
[Use VoiceOver gestures on iPhone](https://support.apple.com/guide/iphone/use-voiceover-gestures-iph3e2e2281/ios).

| To | Do this |
| --- | --- |
| Hear what is under your finger | Touch it |
| Go to the next or previous item | Swipe right or left with one finger |
| Use the item you heard last | Double-tap anywhere |
| Change a value, or choose one of an item's actions | Swipe up or down with one finger. Double-tap to run an action |
| Scroll | Swipe with three fingers |
| Go back, or close what is open | Move two fingers quickly in a Z shape |

Close your eyes, or turn the screen away, for VO-2 to VO-6: these are the app's main task.

| # | Do this | What should happen | iPhone | iPad |
| --- | --- | --- | --- | --- |
| VO-1 | Open the app for the first time. Swipe right through the screen, then double-tap Continue and allow the camera | You hear "nope", heading, then three statements, the note about camera and Photos access, Learn More and "Continue, button". iOS's question is read. The camera follows | | |
| VO-2 | On the camera, swipe right from the top to the end | Each control has a name. In order on iPhone: Photo Format, Viewfinder, Manual Controls, the lenses, Switch Camera, the modes, Take Photo, Open Photos, Quick Menu. Settings is read too, on iPad outside Q. "Viewfinder" is followed by the lens and the format, such as "Lens: Wide" | | |
| VO-3 | Go to Take Photo and double-tap. Allow Photos when iOS asks | You hear the result without looking for it: "Saved. Not signed: signing is off in Settings." | | |
| VO-4 | Press a volume button | One photo, and its result is spoken | | |
| VO-5 | Go to Viewfinder. Swipe up or down until you hear Focus on Center, and double-tap. Do the same with Lock Focus and Exposure, then Unlock Focus and Exposure | "Focus and exposure locked", then "Focus and exposure unlocked" | | |
| VO-6 | Choose the mode Timer, at 3 seconds. Take a photo. Then choose Single | The mode's name is spoken. Each second of the countdown is spoken, then the result | | |
| VO-7 | Go to each lens. Double-tap one that isn't in use | Its name and magnification, such as "Ultra Wide, 0.5×", and "selected" on the one in use. The change is spoken. On a lens that can't save RAW, you hear "This lens can't save unprocessed RAW. Its photos have some device processing." | | |
| VO-8 (**1.2**) | On the iPad, find the rear lens, then use Switch Camera | With the rear lens in use, the lens is read as text, not as a button. With the front camera in use, it is a button again, and a double-tap on it returns to the rear lens. There is no choice between two front views | | |
| VO-9 | Turn on Manual Controls. Go to ISO and swipe up and down. Then choose the action Set All Controls to Auto | "ISO", then its value, which changes with each swipe. After the action, each control is automatic again | | |
| VO-10 | Open Quick Menu. Go through every tile, turn Grid on or off, then close it with the two-finger Z | Focus goes to the first tile and stays inside the panel. Each tile is read with its value. After closing, focus is back on Quick Menu | | |
| VO-11 | Open Last Photo's viewer: swipe up or down on Last Photo to Open Viewer and double-tap. Open Photo Details. Close both with the two-finger Z | The photo is read with its formats, whether it was signed, its lens and its time. Each detail is read with its value. Focus returns to Last Photo | | |
| VO-12 (**1.2**) | Take a photo, go to the Home Screen, and return to the app | Last Photo is empty; you hear Open Photos in its place. The photo is still in Photos | | |
| VO-13 | Open Settings, then Details in Each File. Turn off Remove All Optional Details, turn on one detail that isn't Location, then turn the master switch on again | Each switch is read with its name, its explanation and on or off. Focus stays on the switch you used. **1.2:** turning the master off turns no detail on by itself, and the Settings row then reads Custom; with the master on it reads Fewest Details | | |
| VO-14 | In Settings, turn on Sign Each File. Take a photo | "Saved and signed." Leave signing on for the next rows | | |
| VO-15 | In Settings, open the search field, type "location" and open the result | Each result is read with its page. The page opens at Location | | |
| VO-16 | Open Honesty and read the page. Move between headings: turn two fingers on the screen like a dial until you hear Headings, then swipe down | Every entry is read in order, with no part skipped | | |
| VO-17 | Open Help, open one topic, and return to the camera | The topic is read in order; pictures are described | | |
| VO-18 | Decline Photos access in the Settings app (Privacy & Security, Photos), take a photo, then allow it again | "Photo Not Saved" and the reason are spoken at once. The message stays until you close it, and Open Settings can be reached | | |
| VO-19 (**1.2**) | Turn on Histogram in Settings, Viewfinder Overlays. On the camera, go to it and choose Move Down, then Move to Original Place | After each move you hear where it is, such as "Moved to top leading". Focus stays on the histogram. The same actions work on the live readout, which is read as one item | | |
| VO-20 (**1.2**) | Import the `.cube` file in Settings, LUTs. On the camera, choose Next LUT and Previous LUT on Viewfinder | The import's result is read. The style's name is spoken with each change, and "No LUT" when none is in use | | |
| VO-21 (**1.2**) | In a dim room, in full auto, wait for "Hold it steady or use a tripod." Then double-tap Close Hint | The hint is spoken when it appears. After closing, focus goes somewhere sensible, and the hint stays away while the room is as dark | | |
| VO-22 (**1.2**) | Open Light Meter from Quick Menu. For another camera, set Calculate to ISO | The result is read once, such as "ISO, 400. Nearest third of a stop. Exact: ISO 387." | | |
| VO-23 (**1.2**) | Open Appearance from Quick Menu and choose Dark Blue, then Standard | Each theme is read by its name, and "selected" on the one in use | | |
| VO-24 (**1.2**) | Turn on Keep Screen On in Settings, Screen, and choose 1 Minute for Dim After. On the camera, touch nothing until the screen dims, then wake it | Dimming doesn't stop the reading of an item under way. The way to brighten the screen is read and works. The camera runs again | | |

### Part 2: Voice Control on the iPhone and the iPad

Set it up in the Settings app: Accessibility, Voice Control. The first time, it downloads a file.
Speak at a normal pace. "Show names" puts a label on each control, "Show numbers" a number, and
"Show me what to say" lists the commands. Apple's guide:
[Use Voice Control](https://support.apple.com/en-us/111778).

| # | Say this | What should happen | iPhone | iPad |
| --- | --- | --- | --- | --- |
| VC-1 | On the camera, "Show names" | Every control has a name, and it matches the word on the control where there is one. "Hide names" removes them | | |
| VC-2 | "Tap Take Photo" | One photo is saved | | |
| VC-3 | "Tap" and the name of another lens; "Tap Switch Camera", twice | The lens changes. The front camera comes on, then the rear one | | |
| VC-4 | "Tap Manual Controls", then "Tap ISO", and change the value | The dial opens, and its value can be changed by voice | | |
| VC-5 | "Tap Quick Menu", "Tap Grid", "Tap Quick Menu" | The panel opens, Grid changes, the panel closes. "Tap Q" works too | | |
| VC-6 | Open Settings by voice: "Tap Settings". Open Details in Each File, and turn a switch on and off by its name | Each row opens or changes when you say the title you see. "Scroll down" scrolls | | |
| VC-7 | Open Honesty and read to its end; return with "Go back" | The page scrolls to its end and closes | | |
| VC-8 | Take a photo, open the viewer and Photo Details, and close both | Each step works by a name you can see. If "Tap Last Photo" opens Photos, first set Last Photo Opens to Viewer in Settings, Screen | | |
| VC-9 (**1.2**) | With the histogram on, move it with its Move actions | It moves. How to reach an item's actions by voice hasn't been checked: write down the command that worked, or `F` if none did | | |
| VC-10 (**1.2**) | On a lens that can't save RAW, "Tap" and the name shown for it, with the iPhone upright and then on its side | It answers to its name in both positions, and its button shows only its number (1.3). Not on a device where every lens saves RAW | | |
| VC-11 (**1.2**) | When "Hold it steady or use a tripod." shows, "Tap Close" | The hint closes | | |

### Part 3: Switch Control on the iPhone and the iPad

The screen itself can be the switch. In the Settings app open Accessibility, Switch Control,
Switches, Add New Switch, Screen, Full Screen, Select Item. Then turn Switch Control on. A frame
moves from item to item; tap anywhere to select. Apple's guide:
[Use Switch Control](https://support.apple.com/119835). To stop, press the side button three times
(the top button on iPad).

| # | Do this | What should happen | iPhone | iPad |
| --- | --- | --- | --- | --- |
| SC-1 | On the camera, watch the frame go round once | It visits every control, in groups that make sense, and the frame can be seen over the picture | | |
| SC-2 | Select Take Photo | One photo is saved. The result can be read | | |
| SC-3 | Change the lens. Open Quick Menu, change one tile, and close it | Each works. While the panel is open, the frame stays on it and the row with the shutter | | |
| SC-4 | Open Settings, change one switch and return to the camera | Every row is reached and can be selected | | |
| SC-5 | Select the picture and focus there | The focus square and Lock stay long enough to select Lock | | |
| SC-6 (**1.2**) | With the histogram on, select it and look through its menu | The Move actions are in the menu and work | | |

### Part 4: a keyboard, with Full Keyboard Access

Connect the keyboard. In the Settings app open Accessibility, Keyboards & Typing, Full Keyboard
Access, and turn it on. Tab moves forward, Shift and Tab back, the arrow keys inside a group,
Space uses the item, and Tab with H lists the commands. Apple's guide:
[Control iPhone with an external keyboard](https://support.apple.com/guide/iphone/ipha4375873f/ios).

| # | Do this | What should happen | iPhone | iPad |
| --- | --- | --- | --- | --- |
| KB-1 | On the camera, press Tab until you return to the start; use the arrow keys inside the lenses and the modes | Every control is reached. The outline shows which one, also over a bright picture | | |
| KB-2 | Go to Take Photo and press Space | One photo is saved | | |
| KB-3 | Open Quick Menu, change a tile, press Escape | The panel closes and the outline is back on Quick Menu | | |
| KB-4 | Open Settings, change a switch, open a menu row such as Dim After and choose a value | Each works with the keyboard alone | | |
| KB-5 | Open the viewer. Press the left and right arrow keys, then Tab through its controls, then Escape | The photo changes; every control is reached; Escape closes the viewer | | |
| KB-6 | Turn Full Keyboard Access off. On the camera press Space once | One photo is saved. On iPad this is also the check of issue #145 | | |
| KB-7 | With Full Keyboard Access off, press the left and right arrow keys in the viewer and in Quick Start | The photo or the page changes | | |
| KB-8 | In a Debug build started with `-NopeSimulatedCamera manual -NopeSimulatedVideo -NopeSimulatedHeldVideo`, record a video, and press Escape when "Keep This Video?" shows | The alert closes, the video is kept, and the camera can record again | | |

### Part 5: text size and the display settings

Each setting is in the Settings app under Accessibility. Turn one on, look at the screens named, and
turn it off again. The screens for DS-1 to DS-8 are: the camera, Quick Menu, Settings, Details in
Each Photo, Honesty, the viewer and Photo Details, and, new in 1.2.0, LUTs, Appearance
and Light Meter.

| # | Turn on | What should happen | iPhone | iPad |
| --- | --- | --- | --- | --- |
| DS-1 | Display & Text Size, Larger Text: Larger Accessibility Sizes on, slider at its largest. Take a photo, change the lens and one privacy switch | No text is cut off or drawn over other text, and what doesn't fit scrolls. Every control can be reached | | |
| DS-2 | The same size. Touch and hold a lens button and Quick Menu | A large label shows the control's name in the middle of the screen, unless it has already grown | | |
| DS-3 | Bold Text | Text is bolder and still whole | | |
| DS-4 | Button Shapes | Anything you can tap looks like a button or a link | | |
| DS-5 | Increase Contrast. Point the camera at a white wall, then at something dark | All text and symbols over the picture can be read on both | | |
| DS-6 | Reduce Transparency. Point the camera at a white wall | The backing behind text over the picture is solid | | |
| DS-7 | Differentiate Without Color, with False Color and Zebras on. Then Color Filters, Grayscale | False color bands differ by pattern. In gray, you can still tell what is on, what is selected and what is a warning | | |
| DS-8 | Motion, Reduce Motion. Open and close Quick Menu, the viewer and a sheet. **1.2:** drag the histogram | Things fade in place of sliding or zooming. The histogram doesn't grow while it is dragged | | |
| DS-9 | Smart Invert | The picture on the camera and photos in the viewer keep their real colors | | |
| DS-10 | Appearance in the system's Display & Brightness: Light, then Dark | Settings follows it and can be read in both. The camera stays dark | | |
| DS-11 | Night Mode in the app, with the largest text size | Everything the app draws is red on black and can be read | | |
| DS-12 (**1.2**) | Each of the seven dark themes in Appearance, on the camera and in Settings | Text, symbols and switches can be read in each one | | |
| DS-13 | Reduce the text size to the default and hold the iPhone on its side. Repeat VO-2 | Names are the same as upright, and nothing is covered | | – |

### Part 6: the Apple Watch

Open the camera on the iPhone and keep it unlocked beside the watch. On the watch, open Settings,
Accessibility. VoiceOver's gestures are the same, and the Digital Crown scrolls. Apple's guide:
[Use VoiceOver on Apple Watch](https://support.apple.com/guide/watch/voiceover-apdaabc79d3b/watchos).
Apple offers no Voice Control label for the Apple Watch
([Overview of Accessibility Nutrition Labels](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels/)),
so it has no row here.

| # | Do this | What should happen | Watch |
| --- | --- | --- | --- |
| AW-1 | VoiceOver on. Open the app and swipe through the screen | "Camera ready", "Take Photo, button", "Delay" with its value | |
| AW-2 | Double-tap Take Photo | The result is spoken: "Saved and signed", or "Saved, not signed" with signing off | |
| AW-3 | Set Delay to 3 seconds. Take a photo; then start another and use Cancel Timer | Each second is spoken. After canceling, "Timer canceled. No photo taken." | |
| AW-4 | Go to the last result and double-tap it | The result, its age and, for a photo that wasn't signed, the reason | |
| AW-5 | Lock the iPhone, then swipe through the watch's screen | "Can't reach your phone", and what to do about it. Take Photo is read as dimmed | |
| AW-6 | VoiceOver off. Largest text size | Every control is reached by scrolling, and no text is cut off | |
| AW-7 | Reduce Motion on, then Bold Text on | Nothing slides; text is bolder and whole | |
| AW-8 | Look at the screen in Grayscale (Accessibility, on the watch) | A warning, a signed result and an unsigned one can be told apart without their colors | |

### Part 7: Video (1.3.0)

Added on 2026-12-24 for 1.3.0, which is the first release with this pass (the maintainer moved it
from 1.2.0 on 2026-12-23). The words were read from the code of the 1.3.0 branch; none has been
heard on a device. Use a device and lens that record video, with Sound on. Turn on one feature at a
time, as above.

| # | Do this | What should happen | iPhone | iPad |
| --- | --- | --- | --- | --- |
| VV-1 | VoiceOver on. Find Switch to Video beside the lenses and double-tap it | "Video" is spoken and a tap is felt. The button is now Switch to Photo, the shutter is Record, and the Viewfinder's value names the lens and the video format | | |
| VV-2 | Swipe through the camera in Video | You hear Video Format with its value, Sound level with "Normal", "Loud" or "Clipping", the format line (such as "4K, 30 fps", and how long the free space lasts, without the format), with the hint "Opens the video formats in Settings." | | |
| VV-3 | Double-tap Record. After a few seconds go to the clock above the picture, then double-tap Stop Recording | "Recording started." Then the clock reads "Recording" and the elapsed time when you go to it, not every second. After the stop: "Recording stopped.", "Saving video…", then "Video saved." or "Video saved and signed." | | |
| VV-4 | While recording, go to Switch to Photo and to a lens that isn't in use | Each is read as dimmed, with "Stop recording to switch to Photo." and "Stop recording to change lenses." | | |
| VV-5 | Press a volume button to start, and again to stop | The same announcements as VV-3 | | |
| VV-6 | Record with a loud sound close to the microphone, such as a clap | "The sound clipped." is spoken once. Sound level's value is "Clipping", it is read as a button, and a double-tap or its action Clear Clipped Mark removes the mark | | |
| VV-7 | After a recording, open Last Photo's viewer, then Video Details. Close both with the two-finger Z | The page is read as "Video", with where to play it. What's in This Video is read row by row, each with its name and value | | |
| VV-8 | In Settings, Video, go through the page, then open Microphone, Headphone Monitoring, Time-lapse and, on iPhone, Watch Haptics | Every row is read with its name, value and explanation. Each heading is a heading. A choice in use is read as selected | | |
| VV-9 | Voice Control on. "Tap Switch to Video", "Tap Record", "Tap Stop Recording", "Tap Switch to Photo" | Each works by the name shown with "Show names" | | |
| VV-10 | Voice Control on. After a clip (VV-6), "Tap Clipped" | The mark is removed. New in the review of 2026-12-24: before it, only a touch or VoiceOver's action removed it | | |
| VV-11 | Switch Control on. Reach Switch to Video, Record and Stop Recording | Each is reached and works. After a clip, Sound level is reached and removes the mark | | |
| VV-12 | Full Keyboard Access on. Tab to Switch to Video and press Space; press Space on Record, and again on Stop Recording | The camera changes to Video; the recording starts and stops | | |
| VV-13 | Largest text size (DS-1). Change to Video, record and stop | Switch to Video and the format line are rows of the scrolling camera, whole. Record stays in place. "REC" and the time aren't cut off | | |
| VV-14 | Differentiate Without Color, then Color Filters, Grayscale. Record | Recording is told by "REC", the time and the square in the button, not only by red. A clip is told by "Clipped" and "!" | | |
| VV-15 | Smart Invert. Record with Red Frame While Recording on | The picture and the red frame keep their colors | | |
| VV-16 | Night Mode in the app. Change to Video and record | The record button has "REC" on it, and everything is red on black and can be read | | |
| VV-17 | Reduce Motion. Change between Photo and Video, start and stop | Nothing slides or grows; the button changes shape without moving | | |
| VV-18 | On the Apple Watch, VoiceOver on, with the iPhone in Video. Start Recording, wait, then Stop Recording | "Recording started." on the watch, then the screen is read as "Recording" with the elapsed time, and the result is spoken after the stop. A tap is felt at the start and the stop if Watch Haptics is on | (Watch) | – |
| VV-19 | Only if the storage is nearly full: record until the format line says "Less than 1 min left" | "Less than 1 minute of recording left." is spoken once. Skip this row otherwise | | |

### Record the result

1. Fill in this table. A part passes when each of its rows is `P` or `–`.

   | Device and model | System | Commit | Date | Parts passed | Rows that failed |
   | --- | --- | --- | --- | --- | --- |
   | iPhone | | | | | |
   | iPad | | | | | |
   | Apple Watch | | | | | |

2. Each `F` becomes an issue in the 1.2.0 milestone, with the row's number, what was done and what
   happened. An accessibility failure blocks the release (AGENTS.md, "Accessibility"). After its
   fix, repeat that row and any row that uses the same control, not the whole pass.
3. When the parts a device needs have passed, set its `manualPass` in
   [`store/accessibility-status.json`](../store/accessibility-status.json) to the date and model. Parts
   1, 2, 3 and 5 are needed on the iPhone and the iPad, and part 6 on the watch. The site's
   accessibility page prints this value.
4. Update the answers in [`accessibility-label.md`](store/accessibility-label.md). `declared` stays empty
   until the maintainer has declared the features in App Store Connect, which is a separate
   approval.

## What was tested on real hardware

The real hardware for the 1.0.0 checks is an iPhone 16 Pro Max (iOS 27.2.1), an iPad Air
(5th generation) and an Apple Watch Series 10 (watchOS 27.2.1) paired with that iPhone: the watch
app connected, showed the camera's status and took photos on the iPhone, and showed the
unreachable warning with the iPhone locked or the iPhone app in the background (2026-11-23 and 2026-11-24, builds 3 to 6).
Everything else, including other iPhone, iPad and Apple Watch models and iOS, iPadOS and watchOS
26, was tested only in Apple's Simulator, which has no real camera. The only
recorded device result so far is the debug tag check on the iPhone 16 Pro Max (2026-11-11 and
2026-11-12, "Tag check" below); the release save path is still to be checked on a device.

Known limits that no available device can close before release:

- Whether any value of the locked details (the color matrices, the as-shot white balance, the
  black and white levels) differs between two devices of the same model. Only one unit of each
  model has been available, so the app doesn't say these values can't identify a device.
- What a real iPhone camera writes on iOS 26, and whether photos save there.
- An Apple Watch on watchOS 26, other Apple Watch models, the watch's reply time (not measured) and the Live Activity on the watch.
- Lenses on other iPhone models: which have RAW, fixed-focus ultra wide lenses, RAW buffer layouts.

The app and the store listing make no "tested" or "verified" claims; this section, the README's
requirements and the App Review notes (`docs/store/README.md`) say what was tested. Update this
section with each release.

## On-device checks

Some behavior can only be checked on hardware. Before a release, on at least one iPhone and one
iPad, with at least one device (or, where hardware isn't needed, a Simulator) on iOS or iPadOS 26
and one on 27, the oldest and newest supported versions (issue #78):

- the camera permission prompt shows the localized `NSCameraUsageDescription`, and each answer
  leads to the right screen (`SystemCameraAuthorization`);
- at the largest text size, the texts whose audit findings are set aside (see "UI tests and
  accessibility audits") show whole, with nothing cut off: on an iPad the Assistant Access
  switch's explanation ("Lets Siri, Shortcuts…", Settings › Privacy › Assistant Access) and, in
  night mode, the Accessibility page's "Pinching to switch lenses is optional. The lens buttons
  do the same."; on an iPhone, the "Grid Style" title in Settings › Viewfinder Overlays;
- a Secure Enclave key signs and verifies (`SecureEnclaveSigningKey`), and a DNG, HEIF and JPEG
  saved on the device validate with c2patool (below) as `Valid` with only
  `signingCredential.untrusted` failing;
- capture (`SystemCaptureHardware`): every physical lens appears with the right label; the
  viewfinder shows the scene; the shutter, the volume buttons and the Camera Control each take
  a photo and the last-photo slot appears with a teal seal; a lens
  without Bayer RAW turns the format chip amber; a phone call or another camera app shows the interruption message, and
  the camera comes back afterwards; and the tag check (below) shows exposed frames;
- saving (`PhotoKitLibrary`, `SystemCaptureHardware`, `CoreImageRAWRenderer`): the add-only
  prompt appears once and declining it shows the "isn't allowed to add photos" banner, whose
  Open Settings opens the app's page in the Settings app; a RAW
  plus HEIF appears as one photo in Photos, which shows the HEIF: two photos of one scene with
  different picture styles look different there; RAW plus HEIF, RAW plus
  JPEG, and RAW plus HEIF plus JPEG with each "Paired with RAW" choice are saved on the wide, 0.5×
  and 5× lenses, in full auto and manual, and in the Lock Screen camera while locked (see "RAW
  pairs not saved (PhotoKit error 3300)"); after these photos the app's container holds no photo
  file (Xcode › Devices and Simulators › Download Container); every saved file passes
  the read-back (`docs/PRIVACY.md`, "Device checks") and an exiftool dump matches the tables in
  `docs/PRIVACY.md`;
- last photo and its details (`ImageIOThumbnailer`, `PhotoDetails`, `openPhotosApp`): after a
  RAW + HEIF, a RAW-only, a RAW + JPEG and a no-RAW photo, the thumbnail shows the photo upright
  in portrait and landscape (time how long a RAW-only thumbnail takes: it decodes the DNG);
  tapping it opens Photos on a new install and the Last Photo viewer after an update from 1.0
  (Settings › Screen › Last Photo Opens; touch and hold opens the viewer with Photos chosen; issue
  #263); the viewer's Open in Photos opens Photos, where the new
  photo is the newest item (the `photos-redirect://` URL opens Photos, not a chosen asset; Apple
  documents no way to open one asset, and the URL itself isn't documented by Apple); the
  VoiceOver actions on the thumbnail offer Open in Photos and Photo Details with Viewer chosen,
  and Open Viewer and Photo Details with Photos chosen; for each photo, the details match `exiftool -a -G1 -s` of the files exported
  from Photos as originals: pixel size (`ImageWidth`/`ImageHeight` for the DNG, the image size
  for HEIF and JPEG), `BitsPerSample`, `CFAPattern`, `BlackLevel`, `WhiteLevel`, opcode lists,
  `ExposureTime`, `ISO`, `FNumber`, `FocalLength`, `ExposureCompensation`, `WhiteBalance`, the
  file sizes, and the tag list; RAW clipping (`RAWClippingMeter`) shows numbers, not "Not
  measured", on every lens (record each lens's `CVPixelBufferGetPixelFormatType`, width, height
  and bytes per row against the DNG's `ImageWidth`, `ImageLength`, `ActiveArea` and
  `BitsPerSample`, and whether the buffer's values are shifted), a frame with a bare bulb or the
  sun shows clipped highlights and a lens-cap frame clipped shadows (record both shares), and taking a RAW photo is no slower than before by more than the time the count
  takes (Time Profiler, `clipping(of:dng:)`); with signing on, c2patool shows the same claim generator and
  description; the timings look plausible;
- manual controls (`SystemCaptureHardware`), on each lens of each test device, with manual
  controls turned on: see "Manual controls on a device" below;
- rotation (`PreviewRotation`, `AppDelegate`, `DeviceOrientation`): on an iPhone 16 Pro Max in
  both landscape orientations, mounted on a tripod, the camera layout stays put while the chip,
  pills, warnings, banners, readouts and buttons turn upright and nothing collides; Settings and
  the format sheet rotate and the camera returns to its layout when they close: held sideways, and
  tipped flat after being held sideways, each page opened from the camera (Settings, Format, Presets,
  Appearance, Light Meter, Manual Tools, the modes' settings, Last Photo, Compare) turns once as it opens and
  once after it closes, and never shows a sideways camera (`SheetOrientationUITests.swift` checks how each
  page ends up, not the turns on the way); on an iPad Air in
  all four orientations the interface rotates with the controls in the trailing column; with the
  rear and front cameras the viewfinder is upright and not stretched, and each saved DNG's
  Orientation tag (read with `scripts/dump-tags.swift`) shows it upright (the developed HEIF and
  JPEG are rendered upright and carry Orientation 1); Split View or Stage Manager shows the
  multitasking pause; a hardware keyboard's Space bar takes a photo; pressing and holding the
  picture locks focus and exposure;
- contrast over real scenes: the chip, pills, warnings, banner, dial, thumbnail and shutter ring
  stay readable against a white wall and a yellow surface, with and without Reduce Transparency
  and Increase Contrast; the haptic on a good save is light;
- viewfinder overlays: see "Viewfinder overlays on a device" below;
- the manual accessibility pass in AGENTS.md (VoiceOver, Voice Control, Switch Control, the
  largest text size; step by step in "Accessibility pass by hand (1.2.0, issue #320)" above), including the turned icons and text on an iPhone held sideways, the failure
  banner taking VoiceOver focus, and the low-priority "Saved and signed" announcement;
- hardware shutter (issue #37), on an iPhone 16 Pro Max: volume up, volume down and a Camera
  Control press each take one photo on release; while the camera is paused (another app using
  it) the volume buttons change the volume; note what a press does with Settings open; the
  AirPods camera remote, where available, behaves the same;
- self-timer (issue #39): 3 s and 10 s count down with a light haptic each second and, with
  VoiceOver, each number spoken; pressing the shutter, a volume button or Cancel Timer stops it
  without a photo; Instruments shows no CPU work during the countdown beyond the running camera;
- burst (issue #46; docs/design/BURST.md, 5.7), on each lens for RAW, RAW + HEIF and HEIF:
  holding the on-screen shutter, a volume button or the Camera Control takes the first photo on
  the press and photos until it is released, stopping within one photo of the release; a tap
  takes one photo; sliding the finger off the shutter stops the burst; Start Burst runs one until
  the shutter or Stop Burst; record the frames per second (below, "Burst rate"); every saved
  frame passes the read-back and is its own photo in Photos; memory stays flat over three bursts
  of 50 frames at 12 MP and at 48 MP (Instruments, Allocations); the picture between photos stays
  live (record any stutter); focus and exposure follow a moving subject in full auto and hold with
  AE/AF lock; the light tap for each photo is felt; with Shutter Sound on (the default) iOS
  plays its shutter sound for each photo, with it off each photo asks iOS for silence, and where
  iOS requires the sound it always plays (see "Shutter Sound on a device" below);
  leaving the app during a burst saves every photo and the Live Activity counts them; with
  VoiceOver, a double tap takes one photo, a double tap and hold a burst, and the action Start
  Burst one with no hold; with Voice Control ("Tap Start Burst", "Tap Stop Burst") and Switch
  Control a burst starts and stops with no hold; record the heat level after three bursts of 50; memory stays flat
  once 20 frames hold Last Photo previews (`SessionPhotos`);
- Last Photo viewer (`PhotoViewer.swift`; BUILD-SPEC.md, 3.14): with real photos, the opening
  and closing motion (a fade with a short zoom; the system zoom transition isn't used, because
  its swipe down also closed a zoomed photo), the swipe down to close (and that it doesn't close
  a zoomed photo), double tap and pinch up to the preview's pixels with the hint, and a pinch
  back to fit (a synthesized pinch in left the photo zoomed in the iOS 27.2 Simulator, so the UI
  test returns to fit with a double tap), paging through 20 or more photos (the 21st shows the
  fallback at its 156-pixel thumbnail, at most 160 points), and a portrait and a landscape
  photo; Escape (a synthesized Escape didn't reach the viewer's command in the iOS 27.2
  Simulator, so no UI test covers it) and the VoiceOver scrub close it; the volume buttons and
  the Camera Control close the viewer and take no photo, and the next press takes one (decision
  V1), also with Photo Details open over the viewer, where both close (issue #109; in the
  Simulator `testHardwareShutterClosesPhotoDetailsAndTheViewer` covers it with a simulated press,
  `-NopeSimulatedHardwareButton`); a photo from Apple Watch while the viewer is open gives New Photo; the app switcher's
  snapshot shows no photo, for the viewer, for Photo Details opened from the camera and for
  Photo Details opened over the viewer (they rely on `sceneActivity` inside a full-screen cover and
  inside a sheet, which no UI test can see; a privacy claim in `docs/PRIVACY.md`, so record the
  device, iOS version and date here before each release; **passed** on an iPhone 16 Pro Max,
  iOS 27.2.1, 2026-12-12, at `int-1.1.0` `6dbd0d02`, checked by the maintainer: the viewer,
  Photo Details opened from the camera and Photo Details opened over the viewer were each
  covered in the app switcher, and the Lock Screen camera was live there, with no cover); Reduce Motion fades the viewer and crossfades pages; night mode draws
  the photo red; VoiceOver (the photo's value, the adjustable paging, the actions, Escape, focus
  back on Last Photo), Voice Control ("Close", "Photo Details", "Open in Photos", "New Photo"),
  Switch Control and Full Keyboard Access; the Lock Screen camera's viewer has no Open in
  Photos and shows "No Preview" for each photo (it makes no previews); Photo Details' Files row
  shows 10-bit for a 10-bit HEIF copy (unit-tested in `PhotoDetailsTests`; the simulated files
  have no 10-bit HEIF); the iPhone Duo fold pair (`duo-fold-viewer`): the viewer stays open on the same photo;
- Last Photo previews (`SessionPhotos`, `ImageIOPreviewer`): on the oldest and newest supported
  iPhone and an iPad, for RAW, RAW + HEIF and HEIF, record the time the preview adds to each
  save (Instruments, Time Profiler), the size of a 3072-pixel preview at JPEG quality 0.9 and
  whether it shows artifacts when zoomed in, and the app's memory with 20 previews held and
  with the viewer open (three decoded pages); after going to the background and back, and with
  Xcode's Simulate Memory Warning, every preview is released;
- storage and battery warnings (issue #44): see "Low storage" below; at 3% battery or less,
  unplugged, "Battery Low" shows (not at 4%) and is announced, and it goes away when the device
  is plugged in; Low Power Mode changes the explanation;
- interval shooting screen (issue #48): during a series the screen doesn't lock and is dimmed;
  a tap brightens it while the series continues; the brightness and auto-lock come back when the
  series ends, is stopped, or the app goes to the background, and after the camera screen closes.
- interval shooting that stops after a time: Stop After Time, 0 hours 5 minutes, 30 s apart:
  the card shows "n photos taken · 5 min left" counting down by minutes and the series ends by
  itself after about 5 minutes; start again and leave the app for 2 minutes: back in the app,
  the series continues with about 2 minutes less left (the time keeps running while paused);
  start again, leave for longer than the time: back in the app the series ends at once without
  another photo, and the Live Activity said "Paused: n photos taken · m:ss left" and counted down
  while away.

### Open device checks named by the third code review of 1.0.0

Each item below is a statement the app or its documents make that rests on iOS behavior no one
has recorded yet. None has been run. Record each result with the date, the device and the iOS
version in the section named, or list it in the changelog as not yet checked:

- **Assistant Access** ("Assistant Access on a device" below): that
  `authenticationPolicy = .requiresAuthentication` makes iOS ask for an unlock before
  `perform()` (check 5, and check 11 for Siri on a locked phone), and which of the two checks
  refuses on a locked phone: iOS's unlock, or the app's own fallback
  (`isProtectedDataAvailable`, which lags a lock by some seconds and is always true on a device
  without a passcode); that `requestConfirmation` shows and speaks its question from an intent
  started in the background mode (check 2); that a refused or cancelled request never opens the
  app, and that `continueInForeground` opens it after Confirm (check 1); and that the preset
  picker in the Shortcuts app lists no saved names while access is off (`PresetQuery`, check 13).
- **Focus bracketing** ("Bracketing on a device"): D5 to D7 (`focusSettleSeconds` of 0.1 s, the
  0.02 tolerance, whether a frame taken right after the handler is sharp where planned), and D11
  (exposure and white balance hold across the frames on each lens).
- **Keep Screen On** ("Keep Screen On and the Night Mode search field on a device"): checks 1 to
  3 and 7 of `docs/design/keep-screen-on.md`, section 11 (the idle timer after the limit,
  Auto-Brightness while dimmed, the brightness put back after each way out, VoiceOver with the
  cover); also whether a brightness set in Control Center while dimmed is kept.
- **Pinch** ("Pinch to switch lenses on a device"): the thresholds, a pinch that continues while
  the camera restarts for its first step, and that two fingers are never taken for a tap, a lock
  or a clean-view swipe.
- **Device feedback** ("Device feedback for 1.0.0"): C1 and C2 (the close-up detector and the
  Ultra Wide advice; for C1 also a tripod and a still close subject, where readings may stop),
  S1 to S5 (the stabilization signal and the 2-stop allowance, both provisional), and F1 to F7
  (the fade, Voice Control's "Tap Lock" in time, Full Keyboard Access focus through
  `@FocusState`).
- **Rate or Review** (once `AboutScreen.appStoreID` is set): tapping the row on About opens the
  App Store at the app's write-review page on an iPhone and an iPad, and the app stays as it
  was. The `?action=write-review` form is unverified until it can be opened for a live app, so
  check it after the first release; on a TestFlight build, note only that the App Store opens
  (it doesn't take reviews for a TestFlight build). With App Privacy Report on, the tap adds no
  domain under the app (`docs/SECURITY_AUDIT.md`, check 8). From the Lock Screen camera, if About
  is offered there, the link needs the device unlocked first, as the other two do.
- **About links on iOS 26**: on an iPhone with iOS 26, VoiceOver reads each of the three About
  links (Privacy Policy, the source code address, Rate or Review) as "link", not "button". The
  iOS 26.5 Simulator reported them as buttons until the button trait was removed; this checks
  the fix where VoiceOver speaks.
- **Opening Photos**: the `photos-redirect://` address, which Apple doesn't document, now has two
  entry points, the viewer's Open in Photos and the camera's Open Photos (P1 under "Device
  feedback for 1.0.0"). Record that each opens the Photos app; the app ignores the result of the
  call, so if a future iOS stops opening the address, both buttons would do nothing without a
  message (issue #148, 1.1.0).

### Open device check named by the fourth code review of 1.0.0

- **A HEIF copy saves on iOS 26.** The iOS 26.5 Simulator's ImageIO reader reports a top-level
  `Headroom` key on every HEIF the app writes, which the read-back now allows in a HEIF only
  (`MetadataPlan.heifDerivedImageIOKeys`, `docs/PRIVACY.md`, "ImageIO's own keys"). On an iPhone
  with iOS 26, take a photo with RAW + HEIF and with the processed fallback (HEIF), and record
  that each HEIF saves to Photos and that the read-back reports no other key. Not run.

### The viewer and What's in This Photo on a device (1.0.0)

Device checks added by the last viewer and details changes for 1.0.0. Not run.

- **The shown page zooms after a long series** (issue #102). Start an interval series of more
  than 100 photos, open the viewer on the oldest photo while it runs, and leave it until that
  photo is dropped from the session (the session keeps 100). The viewer moves to the newest
  photo; double tap and pinch zoom it. `PhotoViewerTests.theShownPageFollowsTheFallbackWhenItsPhotoIsDropped`
  covers the rule; no UI test runs a series that long.
- **Memory in the viewer** (issue #103). The viewer now decodes each of its three pages at the
  size it fills on the screen, and the page shown at the preview's full 3072 pixels only while
  it is zoomed in. By arithmetic (not measured), a 4:3 photo upright on a 402-point page at 3
  pixels per point decodes at 1206 × 1608 pixels (about 7.8 MB) instead of 2304 × 3072 (about
  28 MB), so three pages hold about 23 MB instead of 85 MB. With 20 photos taken, record the
  app's memory (Xcode's memory gauge, or Instruments, Allocations) on the camera, with the
  viewer open on a middle photo, zoomed in, and after a swipe to the next photo, on this build
  and on the build before the change, on the smallest and largest supported iPhone and an iPad.
  Check by eye that a fitted page is as sharp as before and that a zoomed page turns sharp
  within a moment. The simulated previews of the UI tests are 30 × 40 pixels, so the Simulator
  can't show it; `PhotoViewerTests.pagesDecodeAtTheirFittedSizeAndTheZoomedPageAtFull` covers
  the sizes asked for.
- **The viewer's status lines wrap** (issue #110). At the largest text size, with a processed
  photo of a lens without RAW and signing on but failed ("Processed · HEIF" and "Not signed"),
  open the viewer on the smallest supported iPhone and on an iPad in the narrowest window it
  allows (a resized window or Slide Over): each line wraps inside the window and nothing runs
  past its edge. `PhotoViewerTests.stackedStatusLinesWrapInANarrowWindow` measures the lines at
  160 points; the status is hidden from VoiceOver (its words are in the photo's value), so a UI
  test can't read its frame. `testViewerLargestText` runs on the iPhone SE (3rd generation)
  Simulator for the 4.7-inch width.
- **The summary card of What's in This Photo** (issue #118). With VoiceOver, swipe through the
  card for a RAW photo with signing off, a processed photo of a lens without RAW, a photo that
  could not be signed and a photo with the location kept: the head is read once ("RAW (DNG)",
  the lens and time, the pixel size and file size), then each row once and in order, its second
  line with it, and a warning row begins with "Warning". At the largest text size the symbol
  column grows and each row wraps under its own first word; right to left (the pseudo-language)
  the symbols are on the right; in Night Mode everything is red and a warning is told by its
  triangle and words; on an iPad the card fills the sheet's width and says "Processed by this
  iPad". Compare with the figures `summary-*` in `docs/design/screens`.

### Lock Screen, Control Center, Siri and Shortcuts on a device

Issues #42 and #62. Assumptions to confirm: the capture extension needs no entitlement, can add
to Photos with the add-only access granted in the app, and can create a Secure Enclave key while
the device is locked (if it can't, photos are saved unsigned and the "Not Signed" chip says so).

- Control: add "Open nope." in Control Center, on the Lock Screen and to the Action button;
  each opens the camera; unlocked, it opens the app.
- Locked: the camera opens without unlocking; a photo is saved to Photos (RAW plus HEIF by
  default), signed, and passes the read-back; the thumbnail opens the photo's details, not
  Photos; Settings changes made there don't change the app's settings; the volume buttons take a
  photo; first use before the app was ever opened (camera and Photos prompts) behaves sensibly.
  Settings: see "Shared settings" below. The live picture shows within about 2 seconds, with no
  privacy cover (black with the launch mark) over the camera, the Last Photo viewer, Photo
  Details or the Light Meter, and the level's tap plays; after closing it and unlocking, the app
  switcher shows no picture from it (issue #136).
- Light Meter (issue #390): the Light Meter control in Control Center, on the Lock Screen and on
  the Action button, the Open Light Meter action in Shortcuts, and "Open the Light Meter in nope."
  each open the meter over the camera, with the app closed, open on the camera, and open in
  Settings. A locked iPhone asks to unlock first. During an interval series the series goes on.
- Video (issue #22): "Start recording with nope." with the camera in Video, in Photo and set to Photo
  Only; Start Recording, Stop Recording, Set Camera Mode, Set Sound and Set Video Option in
  Shortcuts, with Assistant Access off and on; the "Open nope. in Video" control in Control Center, on
  the Lock Screen and on the Action button opens the camera in Video, with the app closed and open,
  and records nothing. A locked iPhone asks to unlock first.
- Interval phrases (issue #390): "Start interval shooting in nope." and "Stop interval shooting in
  nope." work as before, and a shortcut made in 1.1.0 with each of the two earlier actions still runs.
- Siri on the iPhone: "Take a photo with nope." takes a photo and Siri says "Photo saved and
  signed."; "Take a photo in 10 seconds with nope." shows and speaks the countdown; with camera
  access off, Siri says how to turn it on. From an Apple Watch through Siri, the same phrases.
- Siri while the iPhone is locked: "Take a photo with nope." asks to unlock before opening the
  app. "Open the camera in nope.": record whether Siri opens the Lock Screen camera, asks to
  unlock, or refuses (not documented by Apple; docs/ARCHITECTURE.md).
- Siri, other phrases: "Switch to Ultra Wide in nope." (and a lens the device lacks), "Turn on
  the light in nope." and "Turn off the light in nope." (the light comes on and goes off; with
  the app closed, turning it off says the light is off without opening the app), "Start interval
  shooting in nope." with Manual Controls off (the series runs in full auto; Manual Controls stay
  off) and on (the photos use the manual settings; the screen dims), "Stop interval shooting in
  nope.", and "Take a bracket with nope." in full auto and with a bracket chosen on the drive
  strip (three photos at different exposures; the strip's bracket and Manual Controls are
  unchanged afterwards; on the front camera Siri says the lens can't take it).
- Shortcuts: Take Photo with a custom delay, each lens (a missing lens says so) and Number of
  Photos 5 (five separate photos, no "Burst stopped" announcement), Switch Lens, Turn On and Turn
  Off the Light, Start Interval Shooting with Seconds Between Photos and Number of Photos, and
  with Duration in Minutes (the series stops after that time; with an interval as long as the
  duration or longer, the action says the time between photos must be shorter), Stop
  Interval Shooting, Take Bracket with 5 and 7 Photos, each Step and each Order (7 on a lens that
  takes fewer says so), and Set Night Mode on and off, with the app closed and with it open (the
  screen turns red at once).
- Siri does not mistake "Turn on the light in nope." for a HomeKit request.
- Shortcuts settings actions: Set Focus Range to Close-Up, Far Focus and No Limit (the Close-Up
  or Far Focus pill shows and goes; a lens without a range limit says so); Set Photo Size Largest
  and Standard on a lens with a choice (Settings > Photo Size shows it; the next photo's size
  changes) and on a Bayer RAW lens (says there is one size); Set Fast Shutter and Set Face
  Detection with the app closed (Settings shows the new value when the app opens). Apply
  Preset: the picker lists Factory Defaults and the saved presets (a renamed preset shows its new
  name, a deleted one is gone); with the app closed it opens, applies the preset (lens, values
  and settings), says it can be undone in Presets, and Presets shows Undo; with a preset that has
  Location on and access declined, it says some settings couldn't be applied; the light stays
  off.
- Check in each language that ships (English only in 1.0.0) that Siri accepts the phrases.

### Assistant Access on a device (issue #82)

The design's assumptions (`docs/design/assistant-access.md`, section 14). Each is an assumption
until it is confirmed in Apple's documentation for iOS 26 and 27 and on a device; record the
result, the device and the iOS version here. A check that fails changes the design (the column
"If it doesn't hold"), not the wording. None has been run yet.

| # | Check on a device | If it doesn't hold | Result |
| --- | --- | --- | --- |
| 1 | A gated intent starts in the background and moves to the foreground only after the check and the question (`supportedModes` `[.background, .foreground(.dynamic)]`, `continueInForeground`): with access off, "Take a photo with nope." answers without opening the app; a cancelled question doesn't open it either; after Confirm, `continueInForeground` opens it | Go back to `openAppWhenRun`: the app opens, then refuses or asks | Not run |
| 2 | `requestConfirmation`, from an intent started in the background mode, shows and speaks the question, the line under it ("You can change this in Photivra Nope Camera, in Settings › Privacy.") and the custom buttons (Take Photo, Switch Lens, Apply Preset, Cancel) in Siri and in Shortcuts, before the app opens, and throws on Cancel | The app's own card on the camera (design, 5.5); drop the line if only it fails | Not run |
| 3 | An unattended Shortcuts automation stops at the question and doesn't run the action | Every Action and Only Before a Photo must refuse when no person can answer | Not run |
| 4 | After Cancel, Siri and Shortcuts show "Cancelled. Nothing changed." | No answer; nothing is claimed. Adopted for 1.0.0 (owner decision, 2026-11-21, issue #126): the question's error passes to the system, which answers | Not run |
| 5 | `authenticationPolicy = .requiresAuthentication` makes Siri ask for an unlock for every gated action, on the Lock Screen, through headphones and in a car; the app's own check (protected data unavailable) answers "Unlock this device to use Photivra Nope Camera's actions. Nothing changed." if a request still arrives locked. Record which of the two refuses on a locked phone: the app's fallback (`isProtectedDataAvailable`) lags a lock by some seconds and is always true without a passcode | The check refuses while the device is locked, by the app's own test (built) | Not run |
| 6 | A result can carry one button that runs Open Assistant Access (Open Settings in the off answer). Not built: the off answer is the sentence alone, which names the path; the Open Assistant Access action exists in Shortcuts | Keep the sentence alone | Not run |
| 7 | Camera-domain assistant schemas: what exists on iOS 26 and 27, and whether a conforming intent still runs `perform()` and can ask for confirmation. None is adopted | No schema is adopted | Not run |
| 8 | The system doesn't record or suggest the app's actions unless the app donates them (the app donates nothing) | State what the system does on the Honesty screen; point to the system's Siri settings for the app | Not run |
| 9 | Siri on Apple Watch, headphones, a car or a speaker can't run the phone's actions around the check; the headphone remote's volume press stays a shutter button | Any path found gets the same check before release | Not run |
| 10 | iPhone Mirroring: whether the camera runs, and whether any control can be operated from the Mac | State it as a limit | Not run |
| 11 | Siri on a locked phone: the photo action requires unlocking | Release blocker | Not run |
| 12 | The camera stops when the app leaves the screen, and the system's camera indicator shows whenever it runs. Only after this is recorded may the page and the Honesty screen say "No photo is taken while nope. is not on screen" (decision 19) | Release blocker | Not run |
| 13 | With access off, the system lists the app's actions and phrases and nothing else about the app; the Apply Preset picker lists only Factory Defaults | State what is listed | Not run |

Also on a device: the manual accessibility pass with VoiceOver, Voice Control and Switch Control
over the Assistant Access page, a refused request, a question answered by voice and by touch,
and the camera's hint; each gated action from Siri and Shortcuts with access off (the off answer,
nothing changes, the refusal card the next time the camera is shown), with Every Action (the
question names the values the action runs with), with Only Before a Photo and with Never; Apply
Preset through Shortcuts with a preset that has Location and signing on while both are off (they
stay off; the answer says privacy settings weren't applied); a saved shortcut that names a
saved preset while access is off; and a shortcut saved before 1.0.0 (it answers that access is
off until it is turned on).

### The open bugs that need a device or the Simulator (issues #126, #145, #290, #307 and #405)

The Simulator parts of #145 and #290 were run on 2026-12-23 (iOS 27.2); their results are below. The
device checks haven't been run yet. Record the device, the iOS version, the build and each result here.

**#307, Light Meter: Whole Frame works only sometimes (iPhone).** One cause is found in the code and
fixed. A point tapped on the camera's picture stayed set when Whole Frame was chosen, and the app set
that point after the region. Apple's documentation of `AVCaptureDevice.exposureRectOfInterest` says that
setting the point returns the region to its default size, so the camera then metered around the tapped
point. The tap ends when the scene changes, but not while the Light Meter is open, which fits "only
sometimes". Now only Center sets the point (`DeviceControls.exposurePoint`); `LightMeterTests` cover it.
That this was the cause on the maintainer's iPhone is an assumption until it is checked. Point the iPhone
at a bright window beside a dark wall, with Manual Controls off, and leave it still:

1. Tap the dark wall on the camera, open the Light Meter from Q and choose Center, then Whole Frame. The
   outline goes around the whole picture, and the reading is the same as in Whole Frame without the tap.
   Do it five times, and once with Lock on.
2. In Whole Frame, change the lens and change back, then leave the app for 10 seconds and return. The
   reading is the same as before.
3. Bring a face into the picture, then take it out again. If the reading follows the face more than the
   change in the picture explains, turn Focus on Faces off and repeat. If it then doesn't, face-driven
   exposure is a second cause, and Whole Frame turns it off.

If a step fails, use the build that logs what the camera reports for the exposure region, the exposure
point, the exposure mode and face-driven exposure, and record which step leaves the region at another
size than the whole frame.

**#126, Siri (iPhone).** S1 to S5 in the next section. The issue closes when S2 saves one photo and
Siri answers as S1 says.

**#405, a 65-point picture style.** Its table was turned into Core Image's data on the main thread.
In a Linux container (Swift 6.2, release build, 15 runs) that took 59 ms in the median, over three
screen updates at 60 a second, and 9 ms with the present code, which also runs on the video queue.
On the oldest iPhone at hand, swipe between two 65-point styles ten times with Instruments' Animation
Hitches running, and choose Normal Contrast LUT once after a fresh start with Apple
Log on: its table is read and its lookup compiled in the background, so the picture keeps moving. No
hitch passes.

**#145, the Space bar on iPad.** On the iPad Air 11-inch (M4) Simulator, XCTest reported no element
with the keyboard's focus before or after Space, and Space took the photo without a change to the app.
`testSpaceTakesAPhoto` and `testViewerEscapeAndHardwareShutterClose` passed in 5 runs of 5 each, so
their skips are removed, and giving the shutter the first focus (`defaultFocus`) wasn't needed. The
earlier finding, that Space reached the focused button, didn't come back; why it was seen isn't known.
Still to do: Space on an iPad with a keyboard (KB-6).

**The arrow keys on iPad (found with #145).** In the viewer and in Quick Start the arrow keys did
nothing on the iPad Air 11-inch (M4) Simulator (iOS 27.2, 2026-12-23); on the iPhone 18 Pro Simulator
they worked. What was tried in the viewer on the iPad Simulator, before the fix:

| Trial | Left and right arrow |
|---|---|
| As it was: hidden buttons with the arrows as their `keyboardShortcut` | Nothing; the buttons' actions never ran |
| The pages' scrolling turned off | Nothing |
| No pages, so no scroll view | Nothing |
| One of the hidden buttons with the letter J as its shortcut | J paged; the arrow still didn't |
| The pages with the keyboard's focus and `onKeyPress` | Both paged |

So the shortcuts work there, except for the arrow keys, and the pages' scroll view isn't what takes
them. Apple's documentation of `UIKeyCommand.wantsPriorityOverSystemBehavior` says that the system
gives keys to text input and to the focus system before key commands; that this is what happens to
the arrows on iPad fits every trial, but wasn't seen directly. The pages of the viewer and of Quick
Start now take the keyboard's focus when they appear and handle the arrows there
(`PagingArrowKeys`, `PagingArrowTests`). `testViewerPagesThroughSessionPhotos`,
`testViewerArrowKeysPageFromAndToAVideo` and `testGuideArrowKeys` failed on the iPad Simulator
without the change and pass with it. An arrow on the first page has to count as handled: left to
the system, the next arrow did nothing in Quick Start on the iPad Simulator. With Full Keyboard Access
turned on in the Simulator's settings, no key from XCTest did anything in the viewer and no outline
showed, so that couldn't be checked there. Still to do: KB-5 and KB-7 on an iPad with a keyboard, which also
shows whether the outline of Full Keyboard Access still reaches every control of the viewer.

**#290, the audit finding on the iPhone 13 mini Simulator.** The iPhone 12 mini Simulator has it too.
The counts and the comparison with the accessibility tree are in "The audit finding on the iPhone 13
mini Simulator". Still to do: VoiceOver on an iPhone 12 mini or 13 mini.

**#290, the format chip on iPad.** RAW Only was chosen, the app was ended with
`XCUIApplication.terminate()` and started again, and the chip was read: 20 times ended at once, and 20
times two seconds after the choice, on the iPad Air 11-inch (M4) Simulator. The choice was kept all 40
times, so the lost value wasn't reproduced and its cause isn't known.

### Siri on a device (issue #126)

The report: iPhone 16 Pro Max, iOS 27, a Release build, the app open on the camera (Single, 1×,
Auto, low light, "Hold it steady or use a tripod." showing). "Hey Siri, tell nope to take a photo"
answered "Sorry, something's wrong. Please try again." and saved nothing. What the Simulator
showed (`TakePhotoIntentUITests`, iOS 27.2, the system's App Intents runner, which confirms the
question itself): before the fix, Take Photo with the app open saved one photo with access on and
Never or Every Action, and answered with access off; a 40-second delay ended with the system's
timeout after 31 seconds (`LNConnectionErrorDomain` 1014). The runner can't speak, so the spoken
phrase, Siri's own question and the voice-only move to the foreground are checked here. Settings
for each row are given; Assistant Access is in Settings › Privacy. Record Siri's exact words,
whether a photo was saved, the device and the iOS version.

| # | Say, with these settings | Expected | Result |
| --- | --- | --- | --- |
| S1 | "Take a photo with nope", app open on the camera, access on, Ask First Never | One photo saved; "Photo saved and signed." or "Photo saved. It isn't signed." | Not run |
| S2 | "Tell nope to take a photo", the same | The same as S1 | Not run with the app open. From another app with Every Action: passed on 2026-12-24 (S13) |
| S3 | "Take a picture in nope" and "Tell nope to take a picture", the same | The same as S1 | Not run |
| S4 | S2 with Ask First Every Action: answer Take Photo, then repeat and answer Cancel | Confirm: as S1. Cancel: nothing taken, the app gives no answer of its own; record what Siri says | Passed on 2026-12-24, iOS 27.3.1, with another app in front. Take Photo: one photo. Cancel ("Take a photo with nope"): nothing taken; what Siri said was not recorded |
| S5 | S2 with access off | "Assistant Access is off. You can turn it on in Photivra Nope Camera, in Settings › Privacy." | Refused as expected on 2026-12-24, iOS 27.3.1; the exact words were not recorded |
| S6 | S2 with the app closed (swiped away), access on, Never | The app opens on the camera and takes one photo; or "Open Photivra Nope Camera to do this. Nothing changed." where Siri can't open it | Not run |
| S7 | S2 with the phone locked, access on, Never | Siri asks to unlock (Assistant Access check 11); nothing is taken while locked | Not run |
| S8 | "Take a photo in 10 seconds with nope", app open, access on, Never | The countdown runs on the camera; Siri answers after the photo, as S1 | Not run with the app open. From another app with Every Action: passed on 2026-12-24, iOS 27.3.1 (a countdown, one photo) |
| S9 | Shortcuts app: Take Photo with Custom Delay 40, app open, access on, Never | At once: "Timer started, 40 seconds. Photivra Nope Camera shows the result."; Photos Saved 0; the photo is taken when the countdown ends | Not run |
| S10 | S1 in low light with the steady hint showing | As S1, within Siri's time | Not run |
| S11 | Shortcuts app: Take Photo with Number of Photos 50, no delay, app open on the camera, access on, Never; time it from Run to the answer | Record the time, the answer and the photos saved. Expected: "Photos saved …" with 50 saved. If the system's generic error appears instead (its time limit is about 30 seconds, `LNConnectionErrorDomain` 1014 in the Simulator), record when, and whether the photos kept saving | Not run |
| S12 | Shortcuts app: Take Bracket with Type Focus and Focus Frames 50, the same settings; time it the same way | As S11, for the bracket's 50 frames | Not run |
| S13 | S1 and S2 with another app in front and the app running behind it (opened, then left, not swiped away), first with Ask First Never, then with Every Action and Take Photo tapped | The app comes to the front and takes one photo; the answer as S1. The camera is interrupted while the app is in the background, and the request waits up to 10 seconds for iOS to give it back | Every Action: failed on 2026-12-24 with a pre-release build of 1.2.0 on iOS 27.3.1 (the app opened, no photo); after the fix it passed on the same iPhone with both sentences, one photo each. Never: not run |

S11 and S12 check the final review's S8 (owner decision, 2026-11-22: a device check, no code
change for 1.0.0): `perform()` waits for the whole run, and only a delay over 10 seconds is
answered at the start. If either ends with the system's error, file an issue with the timings.

If S1 works and S2 fails the same way as the report, the phrase or the name was the cause; if
both fail, watch the device log while repeating S1 (Console on a Mac, the app's process and the
App Intents subsystem) for the intent starting, an error or a timeout.

### Live Activity on a device

Issue #64. Turn on Settings › Photos › All Photo Settings › Live Activity first. Assumptions to confirm: the activity
starts when a run starts in the foreground, the update sent as the app leaves reaches the system,
and the time iOS gives to finish saving is enough for a burst's frames.

- Interval series: start one (10 photos, 10 s), go to the Home Screen: the Dynamic Island and the
  Lock Screen show "Paused: n of 10 photos taken. Open the app to continue."; tapping the activity
  opens the app and the series continues; going out again and pressing Stop ends the series and
  the activity at once, and the app shows the series stopped.
- Burst: hold the shutter in burst mode, go to the Home Screen while it saves: "Saving: n of m
  photos saved", then "Photos saved: m" with "Signed." (or the unsigned line with signing off),
  gone two minutes later; every frame is in Photos.
- Astro: leave during the frames: the frames pause and the activity shows "Paused: n of N
  frames. Open the app to continue." with Stop; coming back counts the start delay down again and
  the run continues from frame n + 1 (the frame cut short by leaving is taken again); Stop from
  the Lock Screen ends the run with every frame taken saved. Leave during the start delay: the
  run starts paused and begins after the delay on return. A call during a run pauses it the same
  way. Check that a frame cut short by leaving doesn't end the run as failed (the interruption
  may arrive after the frame fails).
- Self-timer: start a 10 s timer and lock the phone: the timer is cancelled and the activity says
  "Stopped. No photo taken."; no photo is taken when the app is opened again.
- In the foreground no activity is visible, and with the switch off none starts. Night mode shows
  it red on black. VoiceOver reads the compact, expanded and Lock Screen layouts; larger text sizes
  stay readable.
- With Live Activities turned off for nope. in the Settings app, the switch isn't offered.
- Network capture during these checks shows no traffic (`docs/SECURITY_AUDIT.md`, check 8).

### Clock and interval series on a device (issues #105, #106, #107, #122, #123, #125)

Pending verification. On the release build, on an iPhone, with Settings › Photos › All Photo Settings › Live Activity
on. The rules are unit tested with a fake clock (`IntervalTimeTests`, `IntervalScheduleTests`,
`DriveTests`, `LiveActivityTests`, `NopeClockTests`); these checks confirm them against the
system's clocks.

- Timed series and the device's clock (#106): start a 10-minute series (Interval, Stop After:
  Time, 10 s apart) and time it with a stopwatch on another device. After 3 minutes turn off
  Settings › General › Date & Time › Set Automatically and set the time an hour forward; after
  5 minutes set it two hours back. Expected: the series still ends 10 minutes after it began, the
  card's time left follows the stopwatch, and a photo is still taken every 10 seconds. Turn Set
  Automatically back on afterwards.
- A failed last photo (#105): start a series of 3 photos, 30 s apart, and before the third
  photo make saving fail (turn off the app's Photos access in the Settings app, or fill the
  storage). Expected: the camera says why the photo wasn't saved, and the card and the Live
  Activity end as Stopped, never Finished.
- Start to start (#123): with Manual Controls on, set the shutter to 2 s and an interval series
  of 10 photos every 10 s. Expected: "Takes 10 photos, starting one every 10 seconds." under the
  rows; the photos' times (Photos › Info, or the camera's own photo details) are 10 s apart, the
  card reads "Next photo in 8s" just after each save, and the series ends about 92 s after it
  started. Then set the shutter to 15 s: before Start, "The shutter time is longer than the
  interval, so photos follow one another."; while it runs, the card says "Each photo takes longer
  than the interval" instead of the countdown, VoiceOver announces it once, and no photo is taken
  twice (ten photos, each starting as the one before is saved). Check the line in Night Mode (red
  only), at the largest text size and right to left.
- Self-timer (#122): start a 10 s timer and a stopwatch together, five times, once with Low
  Power Mode on. Record each time to the shutter sound (or the haptic) and the numbers shown.
  Expected: about 10 s each time, with no drift from one run to the next; a number may be
  skipped only if the phone was held up for more than a second.
- Live Activity and the device's clock (#125): start the 10-minute timed series above, go to the
  Lock Screen, and set the time an hour forward and then back as above. Expected: after each change
  the activity's time left is right again at once, and its counts still update.

### Shared settings, the Night Mode control and the Lock Screen camera on a device

Issue #42. Assumptions to confirm: cross-process delivery of the settings change signal (a
Darwin notification) between the app and `NopeControls`; that `NopeControls` may write
`OpenCameraIntent`'s app context (Apple documents the app and the capture extension); and that
the Lock Screen camera reads the app context quickly enough not to be ended for having no camera
view.

Seen once, on an iPhone 18 Pro with iOS 27.3.1 (2026-12-29): iOS refused the app context for 1.3.0
and for the App Store's 1.1.0, both to write and to read. SpringBoard logged "Remote target is not
capture eligible to set a capture intent context", `AppIntentContext.data` did not exist, and
Settings showed its notice, as it should. The notice was still there just after a restart of the
phone; minutes later Try Again went through, without a change of the app. Why iOS refused is not
known, and the restart as the cure is an inference from the order of events. An iPhone 16 Pro Max and
an iPad with 1.3.0 did not have it. Look for the notice after each fresh install.

- Signing: a device build with automatic signing registers `group.<bundle identifier>` for the
  app and `NopeControls`; `codesign -d --entitlements - --xml` on each shows exactly that one App
  Group, and none on `NopeCaptureExtension`.
- Upgrade: install 0.2.0, change several settings (formats, a detail, signing off, night mode
  on), install this build over it: the settings are kept.
- Control: add Night Mode in Control Center and on the Lock Screen. It shows the app's state;
  turning it on with the app open turns the app red at once (also while Control Center covers the
  app); with the app in the background or closed, the app is red when opened. Turning night mode
  on or off in the app (Settings, Q or the Set Night Mode shortcut) updates the control.
- Lock Screen camera: with night mode on, RAW plus HEIF plus JPEG, a detail on and signing off
  in the app, lock the device and open "Open nope.": the camera opens red, without a white flash,
  and its photo has those formats, that detail and no signature. Change night mode from the
  Night Mode control on the Lock Screen, then open the camera again: it follows. A setting
  changed in the Lock Screen camera doesn't change the app's. With the Location switch on in the
  app, a photo from the Lock Screen camera has no location.
- After these checks the App Group's preferences file holds only `NopeSettings.` keys, the
  migration key and the saved presets, `NopePresets.saved` (`docs/SECURITY_AUDIT.md`, check 12).

### Settings presets on a device

Issue #72. The rules are unit-tested (`SettingsPresetsTests`, `CameraSetupTests`) and the screens
UI-tested on the Simulator; on a device, confirm the parts the simulated camera can't show:

- Save a preset on the telephoto with manual ISO and shutter, a 10 s timer and RAW + JPEG; apply
  Factory Defaults (wide lens, full auto, single, RAW + HEIF, saved presets still listed), then
  the preset: the lens switches once without a frozen or black viewfinder, the values and timer
  are back, and the next photo has those formats.
- A preset with Location on, applied after location access was declined in Settings: Location
  stays off, the notice says so, and no prompt appears; with access not yet asked, the system
  prompt appears once.
- A preset with the astro helper on, applied in daylight: the helper is on with the preset's
  frame count and delay, and night mode follows the preset.
- From Q in night mode: the presets sheet is red on black and VoiceOver reads each preset
  and the result after applying. Undo returns the lens and values.
- After applying a preset, open the Lock Screen camera: it uses the applied formats and night
  mode (the copy is handed over after every change).

### Apple Watch on a device (issue #63)

Both ends of the link are in `Sources/NopeWatchLink/` and are unit-tested over a fake session
pair (`WatchLinkTests`); the WatchConnectivity calls, in `SystemWatchSession.swift`, are what these
checks cover.

Needs an iPhone with the app installed from Xcode (the watch app is embedded and installs on the
paired Apple Watch through the Watch app, or automatically if that setting is on). Unverified
assumptions to confirm: a watch command reaches the iPhone app while it is open and unlocked,
`WCSession.isReachable` follows the watch app being open, and replies arrive within a second.
Run these checks with the watch on watchOS 26 and on watchOS 27 (issue #78), on a device or, for
what needs no hardware, the watchOS Simulator.

- Pairing: the watch app appears on the paired watch, named "nope."; it opens to "Camera ready"
  while the camera is open on the iPhone.
- Shutter: Take Photo saves a photo on the iPhone (RAW plus HEIF by default, signed); the watch
  says "Saved and signed" with a haptic; with signing off, "Saved, not signed" in amber.
- Delays: 3 and 10 seconds start the iPhone's own self-timer (its countdown shows and speaks on
  the iPhone); the watch shows "Photo in 3 seconds" and counts down with a light haptic each
  second; Cancel Timer on the watch stops it and nothing is taken; cancelling on the iPhone shows
  "Timer canceled. No photo taken." on the watch.
- Nothing taken when the camera isn't available: with Settings open over the camera on the
  iPhone, the watch says "Camera not available. Open nope. on your phone." and Take Photo is
  disabled; opening the camera later takes no photo. With camera access declined, the watch says
  so. With the iPhone locked, the iPhone app in the background or closed, or the iPhone out of
  range or off, the watch says "Can't reach your phone. Unlock it and open nope." and Take Photo
  is disabled.
- A photo whose result the watch missed (lower the wrist during the countdown): raising it shows
  the result.
- VoiceOver on the watch reads the status, the shutter and the delay, and announces each
  countdown second and the result; the largest text size keeps every control reachable by
  scrolling.
- App Privacy Report on the iPhone lists no domain for the app after these checks.
- iPad: the app runs as before (WatchConnectivity isn't supported there and stays off).
- Connecting and one status at a time (issues #170, #171; group V, device check 29 of the 1.1.0
  plan, not done yet; its timing part in the first sitting): open the watch app first, 10 times,
  and record the time to the camera's status (the target is 2 seconds). Every status the watch
  can show (`WatchStatusUITests` lists them) by eye on the smallest and the largest watch available; the
  last result's age over several minutes; the result sheet for a signed photo, one unsigned by
  choice and one unsigned otherwise; VoiceOver, including how it reads the main button when it
  can't be used (dimmed); Always On during a countdown and a burst; the largest watch text size
  by eye; the haptics.
- Start Burst (issue #181; group V, device check 30, not done yet): first, whether lowering the
  wrist or the watch app going to the background during a burst makes the phone report the watch
  out of reach, and how soon (`WCSession.isReachable`); the 5-second grace period is provisional
  until then. In Burst: Start Burst and Stop from the watch; Stop from the phone and by a
  hardware button; a Delay of 3 and 10 seconds with Cancel Timer; the watch taken out of range
  during a burst (the burst ends after the grace period, the photos are saved, the watch's result
  sheet says why) and brought back within it; the watch's words while out of reach; a phone and
  watch of different versions.
- Video (issue #22, not done yet): with the iPhone in Video, "Camera ready · Video"; Start Recording
  and Stop from the watch, with a Delay too; the time beside the iPhone's own (within a second);
  Stop from the iPhone; the red screen from a few steps away; Always On (whole minutes, no Stop);
  Night Mode on the iPhone; the drive disconnected while it records ("Recording stopped. Check your
  iPhone."); a watch out of range while it records, and back.
- Watch Haptics (issue #22; plan check VD5, not done yet): each pattern with Try on Apple Watch; a
  recording started, saved and failed with the wrist up, with it down, and with the watch app in the
  background. watchOS plays them only while the app is active, which Help says.
- Try Again (issue #226; decision 144 (a); plan section 8, not done yet): with the iPhone app
  closed or the iPhone locked, open the watch app and wait about 30 seconds. On the owner's watch,
  and on a 40 mm watch if one is at hand: at the default text size Try Again appears with
  "Can't reach your iPhone." under it and the column scrolls to its end so the row is clear of
  the bottom bar (on 40 mm the status line goes off screen); at the largest text size the row is
  below the fold and is reached with the crown. VoiceOver announces "Can't reach your iPhone." as
  the row appears and reads "Try Again, Can't reach your iPhone." on it. A tap shows Connecting…
  again, and unlocking the iPhone and opening the app brings the camera's status back without a
  tap.

### Low storage

`PhotoSizeEstimate` uses upper bounds that are assumptions until measured: 2 bytes a pixel for
Bayer RAW, 1 for HEIF, 2.5 for JPEG, and 1 MB a file. On each test device, save a RAW + HEIF and a
RAW + HEIF + JPEG photo with each lens, compare the file sizes in Photos with the estimate, and
record them here. Then fill the device until fewer than 25 photos fit and check that "Storage
Low" shows about the right number, that "Storage Full" shows before a save would fail, and that a
burst stops with "Burst stopped: storage is full." before it fails.

### Capture status and shooting during a save on a device (issue #129)

Groups D and E; device checks 4 and 12 of the 1.1.0 plan, not done yet. The rules are
unit-tested (`CaptureStatusTests`, `SaveQueueTests`) and the screens UI-tested
(`CaptureStatusUITests`, `SaveQueueUITests`) with the simulated camera.

- Check 4 (steps 1 and 2): the capture timing table again; the picture's dimming by eye for one
  photo, a 1 s exposure and an interval series (no more than twice a second), and none at all
  during a Fast and a Slow burst; the Last Photo spot from the press to "Saved" in RAW at the
  largest text size (record whether it shows the photo's preview or the neutral Saving tile); a
  save made to fail (Photos access removed): the mark on the spot, the message, and the last
  saved photo back once the message is dismissed; with VoiceOver, one announcement for a quick
  save and two for a slow one ("Photo taken. Saving." first); with Reduce Motion, the dimming as one
  short hold with no animation, and the system ring's reduced form.
- Check 12 (step 3): with two photos waiting at 12 MP and one at the largest size, 50 photos at
  each, pressing as fast as the shutter allows: no memory warning, no ended app, every photo in
  Photos in the order taken, each "Saved" once. By eye: the count in the ring from two photos,
  the shutter dimmed at the limit, and a failure of several photos ("Open Settings", with Photos
  access turned off part-way through a run).

### Burst rate

Not measured yet. The app shows only the rate it measures from the burst that is running, and
Slow is worded "up to 2 a second"; no rate is stated as a property of a device until it is
recorded here. On each test device, for each lens, at each Photo Size, for RAW, RAW + HEIF,
RAW + HEIF + JPEG and HEIF, with signing on and off:

- hold the shutter at Fast for a 20-photo burst and record the photos a second (the summary
  card's rate, checked against the photos' capture times);
- record the time to take one photo and the time to save it (Photo Details, "Taking the Photo",
  and a signpost around the save), which decide whether a deeper saving buffer is worth building
  (docs/design/BURST.md, decision 4: only if taking is at least one and a half times as fast as
  saving on the main lens at 12 MP);
- at Slow, check that no two photos start less than 0.5 s apart and that Slow is slower than
  Fast. Where Fast measures under about 3 a second, the app stops offering Slow on that lens for
  the session (`DriveModel.slowBurstMinimumFastRate`); check the Burst menu then has only Fast.

**What previews cost a burst (issue #104).** Each saved photo gets a compressed preview for the
Last Photo viewer: the saved file decoded at up to 3072 pixels and encoded as a JPEG, after the
photo is added to Photos and inside the same save task (`PhotoSaver`), so with RAW only it is a
full RAW decode per burst frame. Each frame is saved while the next is taken, so the preview
slows a burst only when saving is the slower half. Nobody has measured this yet; the fix depends
on the numbers (`docs/plans/1.0.0-finish.md`, section 4.3; owner decision 12: decide after the
numbers). Two Debug-only tools measure it (`App/NopeApp/DebugTools/PreviewCost.swift`):

- every preview made in a Debug build is a "Save preview" interval in Instruments' Points of
  Interest (subsystem `com.photivra.nope`), with no photo data or value recorded;
- the launch argument `-NopeNoSavePreviews` makes the saves of that launch make no preview
  (`PhotoSaver.makesPreviews`): the viewer shows each photo's "only the thumbnail is left"
  fallback. A normal launch makes them again.

On each test device, Debug build, signing off, RAW only (Settings › Format), Burst at Fast,
nothing else running:

1. Launch normally (`xcrun devicectl device process launch --device <device-id>
   --terminate-existing com.photivra.nope.dev`). On each rear lens, take three bursts of about
   20 photos (hold the shutter for each) and record each summary card's rate ("2.6 a second"). Record the photos a
   second from the photos' capture times for one of them, as a check of the card.
2. Record one burst on the main lens with Instruments' Points of Interest instrument, attached
   to the app on the phone, and note the median and the longest "Save preview" interval and the
   time between two photos' starts.
3. Launch again with `-- -NopeNoSavePreviews` and repeat step 1 on the same lenses.
4. Compare the median rates. If previews cost less than about 10% of the rate, the plan changes
   only two cheap things (no preview while the app is not active; none for a frame beyond the
   newest 20 of a counted burst, which the app's `ViewerLimits.maximumPreviews` would drop at once). If
   they cost more, the options are, in order: smaller previews for burst frames, previews made
   after the burst from data still in memory, or no preview for burst frames but the last; the
   last changes what the viewer shows and is the owner's call (decision 12).

Results (fill in; none yet):

| Device, iOS | Lens | Rate with previews (3 runs) | Rate without (3 runs) | "Save preview", median / longest |
| --- | --- | --- | --- | --- |
| | Main | | | |
| | Ultra Wide | | | |
| | Telephoto | | | |

### Capture timing (issue #179)

Device check 28 (the timing and energy of 1.1.0's capture speed work, plan 3.56) and device
check 39 (zero shutter lag) read the capture's stages from signposts. Every build has them,
Release included, because the check compares the build from the Mac with the released 1.0.0.
`SystemCaptureHardware` marks them in Instruments' Points of Interest (subsystem
`com.photivra.nope`), and `SystemSaveSignposter` marks the save path's stages there too
(`SaveSignpostStage`; `SaveSignpostTests` keeps their names stable). Privacy: a signpost records only a stage's name and time, and whether zero
shutter lag was on; no photo data, metadata or setting value. Nothing leaves the device unless
the person records it with Instruments.

| Signpost | Kind | From and to |
| --- | --- | --- |
| Capture readiness | Interval | The wait for the photo output's `captureReadiness` to be `.ready` before a request (at most 2 s) |
| Capture | Interval | `capturePhoto(with:delegate:)` to `didFinishCaptureFor`; ends with "zero shutter lag on" or "zero shutter lag off" |
| Exposure started | Event | `photoOutput(_:willCapturePhotoFor:)`, once for each photo, a bracket's frames included |
| Photo delivered | Event | `didFinishProcessingPhoto`, once for each photo |
| File with metadata | Interval | The file written with the allowlisted metadata (`fileDataRepresentation(with:)`) |
| Reference RAW data | Interval | The system's own DNG, flattened once to keep its RAW image data for the read-back |
| RAW clipping | Interval | The clipped photosites counted from the sensor buffer (`RAWClippingMeter`) |
| Save preview | Interval | Debug builds only: the Last Photo viewer's preview (see "Burst rate") |
| Read back | Interval | `PhotoSaver` reads one finished file back and checks it against its allowlist; once for each file, and again for a signed file (issue #254) |
| Sign | Interval | `PhotoSaver` signs one file with Content Credentials, when signing is on; ends whether or not the signature was made (issue #254) |
| Save | Interval | `PhotoSaver` adds the photo's files to Photos (`PhotoLibrary.add`), once for each photo (issue #254) |

"zero shutter lag on" means the output had it on and the photo was an ordinary RAW photo it can
apply to (`CapturePolicy.zeroShutterLagMayApply`): not a bracket frame, not a manual exposure,
and no flash. Whether it chose an earlier frame is not reported by iOS; device check 39 measures
it with a clock in the picture.

**Method.** On each test device, nothing else running, signing off and then on, RAW only, with
Instruments' Points of Interest instrument attached to the app on the phone:

1. Single: ten photos of a still scene, one tap each. Record, from each "Capture" interval, the
   time from its start to "Exposure started" (request to exposure) and to its end, and the time
   between two taps' "Capture" starts when tapping as fast as the shutter allows.
2. Burst at Fast, 20 photos, on each rear lens, at 1/1000 s and 1/60 s (Manual shutter): the
   summary card's rate, the time between successive "Exposure started" events, and the median
   and longest of each interval above.
3. With zero shutter lag in the log: count the "Capture" intervals that end "zero shutter lag on"
   for a RAW photo, a burst frame, a bracket, a flash photo and a manual exposure. The last three
   must always end "off".
4. Record the results in `docs/design/BURST.md` (the rate and the stage times) and the energy in
   `docs/POWER.md`, against 1.0.0's numbers measured the same day.

**Zero shutter lag (device check 39).** On a tripod, of a still scene with a running millisecond
clock in the picture: take a RAW photo, a RAW pair, a burst frame and a signed RAW, each with the
log showing "zero shutter lag on" where the device offers it. For each, compare the saved DNG
with one taken on a device or a path where it is off: one image, Bayer, the same size, the same
tag set by `exiftool -a -G1 -u`, the signature verified, and the noise in a flat dark patch not
lower than the single frame's. Note how long before the press the clock in the photo reads. Any
file that is not the same single Bayer frame fails the check: that path has it off in code. The
app also checks every RAW photo itself before accepting it
(`CapturePolicy.isSingleUnprocessedFrame`): a photo that fails is not saved, and zero shutter lag
is off for that camera until the app is closed; the log then says "a photo was not a single
unprocessed frame".

Compare's second photo is processed by the phone, so zero shutter lag and responsive capture are
turned off for it and put back afterwards (`SystemCaptureHardware.setPhotoPipeline`). Check: take
a comparison shot, then a RAW photo; the RAW photo's "Capture" interval ends "zero shutter lag
on" again where the device offers it, and the comparison shot's own RAW photo passes the
comparison above.

**Overlap, the saving buffer and signing (device check 28).** In step 2 above, also record the
most requests in flight (two "Capture" intervals open at once, never three), that every frame's
file is saved in the order taken, and the memory peak of a burst of 50 at 12 MP and at 48 MP
(Instruments, Allocations) against the buffer's bound, one sixteenth of the device's memory
(`SaveBufferPolicy`). In the Lock Screen camera, which keeps one frame waiting
(`CameraModel.keepsOneBurstFrameWaiting`), record the same memory peak and the extension's
memory limit; the deeper buffer is used there only if they leave room. With signing on, every
frame's DNG has a valid signature (`c2patool`), and the summary card's count reaches the number
of frames only after the last signature. Compare one frame's RAW image data and tag set (`exiftool -a -G1 -u`) with a single
photo taken the same way: the same single Bayer frame. The fixture test
(`CaptureQueueTests.everyFrameKeepsItsRAWBytesAndTags`) shows the same with a scripted camera.

**The lower viewfinder rate and zero shutter lag (device check 28).** The viewfinder keeps its
full rate while zero shutter lag is on (`PreviewFrameRate.applied`), because a zero shutter lag
photo can be a frame exposed while the lower rate applied. To lift that, on a tripod in dim
light (where auto exposure would choose a longer shutter at the lower rate), with a Debug build
that applies the lower rate with zero shutter lag on: let the viewfinder go to the lower rate
(10 seconds untouched), take a RAW photo, then take one right after a touch at the full rate.
The two photos' exposure time and ISO (`exiftool -ExposureTime -ISO`) must be the same, on each
rear lens. Until they are, the lower rate is not used with zero shutter lag on, and no copy says
it is.

**The idle pause (device check 28).** The rule is covered by `IdleRulesTests` on a fake clock and
by `CameraPausedUITests` with a shortened period. On a phone: leave the camera untouched for 3
minutes; the camera stops (the green camera indicator goes off) and the message shows; a touch on
the shutter's place resumes without a photo; with VoiceOver or Switch Control on it never pauses,
and turning VoiceOver on while paused resumes; with Voice Control on it pauses, and saying
"Resume" resumes without a photo; a photo from the watch and from Siri while paused is taken.
Record the power of the paused camera in `docs/POWER.md`.

### Holding the shutter on a device (issues #100, #101)

The order of a press and its release, the numbered presses, the hold of each source and the
three ways a hold ends without a release are covered by `BurstTests` (with the scripted camera)
and `ShutterTouchesTests`. A real touch and the real capture events need a phone:

- In Burst, hold and release with the on-screen shutter, a volume button and the Camera Control:
  each burst ends when its own button comes up. Ten fast taps take ten single photos, never a run.
- Hold the on-screen shutter, then press and release a volume button: the burst continues until
  the on-screen shutter comes up.
- Hold the shutter and swipe down Control Center, and hold it while the app is sent to the
  background: the burst ends after the photo being taken, and the next hold works as usual.
- On an iPhone Duo, if one is at hand: fold or unfold while the shutter is held. Record whether
  the system ends the touch first (then `onChange(of: isPressed)` already ends the burst) or the
  shutter view goes away with the finger down (then `onDisappear` does). On the iPhone Duo
  Simulator a fold can't be made with a finger held down, so this is not checked there.

### The first shutter tap on a device (issue #279)

`FirstTapUITests` checks in the Simulator that one tap, as soon as Take Photo is enabled, takes
one photo after Continue on the first-run screen, after a cold launch and after the app returns
from the background. On a phone:

- Launch the app, wait for the camera, tap the shutter once: one photo is saved.
- Delete and reinstall (or reset the first-run screen), tap Continue, then tap the shutter once
  as soon as it is enabled: one photo is saved.

Record the device, iOS version, commit, date and result here. Not run yet.

### Bursts on a camera without responsive capture (issue 29 of the 1.1 device findings)

A Bayer RAW request waits while another is in flight unless the photo output has responsive
capture on (`CapturePolicy.mayStartCapture`, `HeldCaptures`; docs/design/BURST.md, section 9).
`CapturePolicyTests` and `HeldCapturesTests` cover the rule and the held requests with a fake
session; the real photo output needs a device:

- On an iPad Air 5, or any device whose rear output reports responsive capture unsupported: Burst
  at Fast, RAW, hold the rear shutter about 4 seconds, 3 times, then the same with HEIF. Every
  burst ends with "N photos saved", N of 10 or more, and never "No Photo Taken". Repeat on the
  front camera, and with a Release build (only a Debug build with Swift optimization on has been
  measured: 5.4 a second on the iPad Air 5's rear camera, docs/design/BURST.md, "Measurements").
- On an iPhone, the same bursts: record the rate in docs/design/BURST.md, "Measurements". Its
  path changes only where responsive capture is off, which is not verified on an iPhone.
- Hold through a burst that ends by itself (a failure, or past the 50-photo limit): lifting the
  finger takes no photo, and a failure's message stays (issue 29b; `ShutterButtonDisabledTests`,
  and `BurstUITests` with the `burstFailsLater` scenario on the Simulator).

Results:

| Device, iOS | Build | Rear RAW, 3 holds | Rear HEIF, 3 holds | Front | Lift after a burst that ended by itself |
| --- | --- | --- | --- | --- | --- |
| iPad Air 5, iPadOS 27.2.1 (2026-12-10, a dark room: the app showed "Hold it steady or use a tripod.") | Debug | One hold of 14 s: 11 photos, 0.7 a second, no failure | One hold of 4 s: 4 photos, 0.7 a second, no failure | Not checked | Held 80 s past the 50-photo limit: "Burst stopped at 50 photos", the viewer "Photo 50 of 50", no photo on the lift |

### The Help "?" in Night Mode on a real iPad (issue 30 of the 1.1 device findings)

On a real iPad the system draws a bar item's "?" itself, outside Night Mode's red multiply, and
ignores the label's style: it was white. The "?" of `HelpButton` and `HelpHomeButton` now takes the
night red as its tint. The Simulator draws the mark inside the multiply, so
`BarButtonUITests.testHelpMarksAreNightRedInNightMode` (no pixel other than red or black inside the
"?" of a pushed Settings page and of the Settings list) passes there either way; it guards the rule
only on a device. On a real iPad, run it and
`LockScreenCopyUITests.testLockScreenCopyNoticeInNightModeAndRightToLeft`, and look at the "?" of one
camera sheet in Night Mode. Run `ComparisonUITests.testNightBarsInCompare` too, and look at Compare's
bar in Night Mode: Details is drawn in the night red, as the "?" is, since the system draws bar
items outside the multiply on a device. The `NopeAppUITests` teardown switches a dark device to light: read the
appearance first and restore it afterwards.

### Format chip after a relaunch (issue 31 of the 1.1 device findings, open)

Not reproduced in 12 launches on an iPad Air 5, 4 of them cycling through RAW + JPEG and back with
an immediate quit. No code path writes the formats at launch: the saved settings are written only
by their setters, a reload only reads, the Night Mode control writes its own keys, and the
migration fills only missing keys. Keep checking: after changing formats, quit and reopen 5 times;
the chip matches Settings each time. Record the steps of any mismatch.

### Shutter Sound on a device (issues #128, #232 and #233)

Group C; device checks 1 and 2 of the 1.1.0 plan, and the Shutter Sound check of section 8 of
`docs/plans/1.1.0-final.md` (group SS), not done yet. The rule is unit-tested (`ShutterSoundTests`
in `NopeCoreTests` and `NopeCaptureTests`, `ShutterSoundCaptureModelTests`): Shutter Sound is on
by default, a missing value reads as on and nothing writes one at launch, and with it off each
photo asks for silence (`isShutterSoundSuppressionEnabled`) only where the photo output reports
`isShutterSoundSuppressionSupported`. Only a device can say what is heard. On each test iPhone and
iPad, with Silent Mode on and with it off:

1. Check 1, Shutter Sound on (the default): take a photo and record whether iOS plays a sound.
   With Silent Mode off it plays; with Silent Mode on it is muted, as "On: iOS plays its shutter
   sound for each photo, except in Video and in Silent Mode." says.
   On a device whose output reports no support, Settings › Camera and the Accessibility page have
   no Shutter Sound row, the Honesty entry The Shutter Sound reads "The shutter sound belongs to
   iOS. On this iPhone, iOS always plays it for each photo, so Photivra Nope Camera has no
   Shutter Sound setting here." (iPad: "this iPad"), and the sound plays, also in Silent Mode.
   Record the device, iOS version and region; with no such device at hand, record it as not
   checked. If "on" is not muted by Silent Mode anywhere, the On sentence is cut back to what was
   heard.
2. Check 2, off and on: off is silent where iOS allows it, and on plays iOS's shutter sound for
   each photo, for a single photo, a burst (each photo), a bracket (each frame), an interval
   photo, the Lock Screen camera, the Apple Watch remote, Siri, and with headphones connected.
   Where iOS requires the sound, it plays in every case. VoiceOver reads the Settings row and the
   Accessibility page's Shutter Sound row with their values.
3. Check 3, the default after an update (decision 143): the test build installed over 1.0.0 has
   Shutter Sound on; installed over a build in which it was turned off, it stays off; deleted and
   installed again, it is on.

### Headphones as a remote shutter on a device (issue #81)

Checked with AirPods Pro 3 on 2026-12-24 (results below); not checked with other AirPods or with
wired EarPods, and nothing here is claimed in the store listing. The app handles hardware buttons only through `onCameraCaptureEvent` (AVKit), so anything the system
delivers as a capture event works without app code. From Apple's sources:
- AirPods with the H2 chip send stem clicks as primary capture events from iOS 26; apps that
  already use the capture event interaction get it with no change, and the system plays a default
  tone for an AirPods click (WWDC25 session 253, "Enhancing your camera experience with capture
  controls"). The person picks the click type in the AirPods settings ("Remote Camera Capture").
  The SDK header says AirPods Camera Control is not available in the European Union
  (`AVCaptureEventInteraction.h`, `defaultCaptureSoundDisabled`).
- Wired EarPods: Apple's documentation doesn't say whether their volume buttons send capture
  events to third-party apps. Record what happens.
- Siri through AirPods uses the same App Shortcuts as Siri on the iPhone.

Steps, on an iPhone with iOS 26 or later, with the app open on the camera screen (unlocked):
- AirPods Pro 2, AirPods Pro 3 or AirPods 4: in the AirPods settings, choose a click type under
  remote camera capture (record the section's exact name); press the stem once: one photo is saved (signed only if signing is on in Settings), and the tone plays; press and
  hold: record whether it takes one photo or, in Burst, a burst until released.
- Repeat with Drive set to 3 s and 10 s (the self-timer starts; a second press cancels it), Burst,
  an interval series (a press starts and stops it, as the volume buttons do) and the astro helper
  (a press starts the countdown); each behaves as the volume buttons do.
- With the camera paused (another app using the camera) and with Settings open: record what a
  stem press does; it must not take a photo while the camera isn't running.
- Wired EarPods (Lightning or USB-C): press volume up and volume down on the cord in the same
  modes; record whether each takes a photo or changes the volume.
- Siri through AirPods ("Hey Siri" or press and hold the stem, as set): "Take a photo with
  nope." and "Take a photo in 10 seconds with nope." with the app open and with it closed, the
  iPhone unlocked; Siri says the photo was saved, and whether it was signed (signing is off by default) Record what happens while the iPhone is
  locked (Siri asks to unlock, as on the iPhone).
- Record the device, AirPods model and firmware, iOS version and region with the results.

Results on 2026-12-24: an iPhone with iOS 27.3.1, a pre-release build of 1.2.0, AirPods Pro 3 (the
firmware and region were not recorded). In iOS the setting is Settings › the AirPods › Controls &
Gestures › Camera Remote. While it was off, a press played music with the camera on the screen. With
Press Once:

| Case | Result |
| --- | --- |
| One press, Single | Passed: one photo. The tone was not confirmed |
| 3 s timer | Passed: the timer starts, one photo |
| 10 s timer, second press | Passed: the timer is canceled |
| Interval series | Passed: a press starts it and a press stops it |
| A press with Settings open | Passed: nothing is taken |
| Press and Hold, Burst, the astro helper, a paused camera, Siri through AirPods, AirPods Pro 2, AirPods 4, wired EarPods | Not run |

### Flash, light and night mode on a device

- the Light and Flash controls appear on each rear lens that has them and never on the front
  camera; record which lenses report a torch and which flash modes on each test device;
- light on at 10%, 25% and 100%: it stays on, without blinking, through framing, focusing,
  single RAW (DNG) photos, RAW + HEIF, a bracket and an interval series, and the photos are
  lit by it; a Bayer RAW photo with Flash On and Auto fires the flash, is saved and passes the
  read-back (`docs/PRIVACY.md`, "Device checks"); does Flash On keep a locked focus (capability
  survey, question 6)?
- the light turns off when the app goes to the background, on a phone call or another camera
  app, on a lens without a light, and at a critical heat level; warm the device and check the
  "Light Unavailable" warning and that a lower level can be chosen;
- a Light request before the camera is ready (issue #75): force-quit the app, open it, and turn
  the Light on as soon as the switch shows, before the picture appears; the switch stays on and
  the light comes on once the camera has started (or "Light Unavailable" shows), and it is never
  silently off. Repeat 10 times from a cold start, and also right after switching lenses and
  right after changing the Photo Size; record any try where the switch went back to off with no
  light and no warning;
- night mode at night: no white or blue element in the app's own screens (camera, tray, pills,
  manual controls, Manual Tools, the format sheet, Settings and every detail screen, warning
  popovers); list what the system still draws (status bar, menus, alerts); the app never changes
  the screen's brightness; the real viewfinder keeps its colors by default and is red with Red
  Viewfinder; energy with the red viewfinder on (Instruments);
- night mode and Red Viewfinder switch at once from Q and from Settings › Screen, with the
  live picture never freezing, going black or restarting (Instruments Hangs: no hang on the
  switch; the 0.2.0 build rebuilt the preview layer each time).

### Manual controls on a device

The rules are unit-tested against a scripted backend; these checks cover the hardware calls.
Do each on every lens (ultra wide, wide, telephoto, front) of each test device, in RAW and, on a
lens without RAW, in the fallback:

- the grid shows only what the lens supports: "n/a" or "Fixed" where the lens can't, the
  aperture adjustable only on a variable-aperture lens (iOS 27), S and I only on iOS 27;
- ISO and shutter at both ends of the lens's range, and a long exposure (1 s where offered):
  the viewfinder changes and the DNG's `ExposureTime` and `ISOSpeedRatings` match the set
  values (`.speed` keeps them, `AVCaptureDevice.h`);
- S and I: the camera adjusts the other value and the meter stays near 0;
- exposure compensation in P, S and I changes brightness; blocked in M;
- manual focus from Closest to Far moves the focus, and autofocus comes back with Auto; AF-L
  holds focus;
- white balance: each preset, 2500 K and 10,000 K, and tint ±150 are accepted without an
  exception (gains limited to `maxWhiteBalanceGain`), and the DNG's as-shot neutral changes;
- metering: spot and whole frame (iOS 26) change the exposure of a high-contrast scene;
- AE-L holds exposure when the phone points elsewhere;
- a bracket of 3 (and 5 or 7 where `maxBracketedCapturePhotoCount` allows) returns that many
  separate DNGs with the planned exposures, and no frame is blank;
- interval shooting: 3 photos 5 s apart; Stop ends it; leaving the camera screen ends it;
- switching lenses and an interruption: the manual settings are applied again afterwards;
- Set All Controls to Auto and turning the option off return the camera to continuous auto;
- readings: the meter and the Auto values update while manual controls are on; with them off
  the readings still arrive (for full auto's aids) but aren't shown, and nothing is observed
  once the camera screen closes (Instruments: no key-value observation callbacks);
- with VoiceOver: each slot adjusts by swiping up and down, and the eyes-free shutter (volume
  buttons, Camera Control) still works with manual controls on and in clean view.

**Recorded, 2026-12-15 (issue #288):** the owner checked the TestFlight build 1.1.0 (8), commit
65372fc3, on an iPhone 16 Pro Max with iOS 27.3: every manual control (focus, shutter, ISO, white
balance) on each lens changes the photo. Passed. This is a check by hand of the controls' effect;
the DNG tag comparison and the other items in the list above were not part of it. Store
screenshot 6 ("Manual when you want it.") rests on this record.

### The Light Meter in Spot on a device (issue #243)

The UI tests (`LightMeterUITests`) can't swipe an adjustable element on iOS or watch what the
real camera meters, so these are checked with VoiceOver on, on a device, in Manual Tools › Light
Meter with Metering set to Spot:

1. Swiping up and down on **Metering Spot** steps through the nine places (top left to bottom
   right), and the spoken value names each place.
2. The reading spoken after a move is the settled one, not one from before the move.
3. A tap on the Light Meter's picture replaces a point tapped earlier on the camera: autofocus goes
   back to continuous at the center (decision 130).
4. With exposure and focus both set by hand, a spot moved from the camera's picture doesn't go
   back to the middle when the scene changes.

### Metering on the Light Meter in full auto on a device (issue #245)

With Manual Controls off, the Light Meter's Metering is used only while the page is open, and
the camera meters at Center again when it closes (design 22, owner decision of 2026-12-09). The
unit tests (`LightMeterTests`) check the controls sent to a scripted backend, and the UI tests
(`testSpotInFullAutoFromQuickMenu`) a simulated reading; what the real camera exposes is checked
on an iPhone, in full auto, with the Light Meter opened from Q:

1. Spot on a bright window and then on a dark corner changes the EV, and the picture's
   brightness follows.
2. A photo taken with a volume button while the page is open in Spot is exposed for the spot.
3. After Done, the picture returns to Center exposure. Note how long it takes, and whether a
   photo taken right away matches one taken before the page was opened.
4. The front camera shows only the metering modes it offers (no Metering row when it offers
   Center alone).
5. One tap on Spot in Metering chooses it while the reading changes, and one tap on a value in
   Film or Sensor ISO, Aperture and Shutter chooses it.

### Light Meter menus while the reading changes every frame

On a device the camera reports its exposure about 30 times a second. While the Light Meter's page
read each report in its own body, the open Metering menu was rebuilt with each one and a tap on
Spot was lost: the item only pulsed (found on an iPhone by the maintainer, 2026-12-22). Metering
and the menus of the group for another camera are now views of their own that read only their
own values (`LightMeterMeteringPicker`, `LightMeterCalculatePicker`, `LightMeterCalculatorMenu`).
The `lightMeterEveryFrame` scenario sends a reading every frame, a hundredth of a stop or so apart
(`SimulatedMeterReading.everyFrame`), and `testMenusTakeAChoiceWhileTheReadingChangesEveryFrame`
opens the page from Q in full auto and picks Spot, ISO 400 and f/11 with one tap each. Before
the fix the Spot tap left Metering at Center; after it, all three take. Step 5 above checks the
same on a device.

### Settings choice rows with assistive technologies on a device (issue #220)

A menu row (Dim After, Pinch, the Files rows of HEIF and JPEG Copies) is a drawn row under a
clear system menu button, and the button is the accessibility element (`SettingsMenuButton`,
`BUILD-SPEC.md` 3.10). The UI tests read its label, value, hint and traits and open its menu with
a tap; what a person hears and says is checked on a device, on the Dim After row in Settings ›
Screen with Keep Screen On on:

1. VoiceOver: the row is one element and reads "Dim After, 2 Minutes, <its note>, button, Opens
   the choices."; it doesn't stop on the drawn row's texts; a double tap opens the menu, and a
   choice is read back as the row's new value.
2. Voice Control: "Tap Dim After" opens the menu.
3. Full Keyboard Access: the row takes focus, and Space opens the menu.
4. Switch Control: the row is one item, and selecting it opens the menu.
5. iPad at the largest text size: the Settings panel is the window less about 64 points on each
   side, and no row's text is cut (`testIPadSettingsPanelTakesThePageSizingAtTheLargestSize`
   checks the width on the Simulator).

### File options, pairing, mirroring and location

The rules are unit-tested; every file option combination is encoded and read back on the
Simulator (`FileOptionsEncodingTests`). The location adapter's decisions are unit-tested with a
fake (`CoreLocationProviderTests`); its Core Location calls, in
`Sources/NopeCapture/SystemLocation.swift`, are checked here. On a device:

- **File options** (issue #57): with each color space, a RAW plus HEIF plus JPEG photo is
  saved, opens in Photos and a RAW editor, the HEIF is 10-bit, and both copies' color profile
  (exiftool `ProfileDescription`) matches the choice;
- **Full-size copies** (the maintainer's decision of 2026-12-28): on an iPhone where an earlier build
  had Copy Size on Half Size or Quarter Size, the HEIF and JPEG now have the RAW's width and height
  in Photos, and exiftool's `ExifImageWidth` and `ExifImageHeight` match;
- **Focus on Faces** (issues #57 and #80; Face Detection before 1.0.0): on a fresh install it is off; with it off, autofocus
  and exposure stay on the center (or the tapped point) with a face in the frame, on the wide
  and the front camera; turned on, they follow a face in the frame in full auto, as before;
  nothing in the files changes either way. Installing over a build that stored Focus on Faces
  on keeps it on;
- **Far Focus** (issue #57): with manual controls on, Far Focus in Q, on each rear lens:
  autofocus ignores a near subject (a hand or a branch close to the lens) and keeps the far scene
  sharp; Close-Up then replaces it and back; the live readout's focus range shows the limit;
- **Photo Size** (issue #57): on a device with a lens without Bayer RAW that reports more than
  one size (the Debug tag check lists each lens's `supportedMaxPhotoDimensions`), each size saves
  a processed photo of that size that opens in Photos; record the lenses and sizes. On a lens
  with Bayer RAW, confirm the RAW is 12 MP whatever `maxPhotoDimensions` is (the reason the
  choice isn't offered there);
- **Paired with RAW** (issues #50 and #362), with RAW, HEIF and JPEG selected and a picture style in
  use. None: Photos shows three items for a shot, in a burst and a bracket too; the HEIF and the
  JPEG show the style and the RAW doesn't. HEIF or JPEG: two items, the chosen copy with the RAW,
  shown with its style, and the other copy on its own; note how Photos labels the paired item and
  what it shares by default. Repeat with the Lock Screen camera while the phone is locked;
- **Mirror Front Camera** (issue #45): see `docs/PRIVACY.md`, "Device checks";
- **Location** (issue #43): turning Location on shows the system prompt with the localized
  `NSLocationWhenInUseUsageDescription`; Allow turns the switch on and shows "Location On"; Don't
  Allow leaves it off with the explanation and Open Settings; a photo then carries the location
  (`docs/PRIVACY.md`, "Device checks"); location services stop (the status bar arrow goes) when
  the camera is interrupted, the app goes to the background or Location is turned off; with
  Precise Location off, the approximate location is written; Instruments shows no location
  activity with Location off.

### The preview inside RAW files on a device (issue #131)

Group L; device check 19 of the 1.1.0 plan, a hard release gate, not done yet. Made on a build of
the integrated branch from the Mac: a RAW, a RAW pair, a burst frame, a bracket frame, a Lock
Screen camera RAW and a signed RAW, taken in each of the four orientations and with the front
camera mirrored, and a control: the same scene saved by a build without the preview.

1. Moved to a Mac (macOS 27): Finder's icon view and Quick Look show the preview as the
   thumbnail (and not for the control); Preview and `sips` open the file; `exiftool -a -G1 -u`
   lists exactly the allowlist with the preview's directory, and nothing in its JPEG beyond
   `DNGPreviewRules`.
2. On the iPhone and an iPad: Files shows the preview as the thumbnail (and not for the control).
3. ImageIO on the device: `PixelWidth` and `PixelHeight` of the app's DNG equal the RAW's
   (`DefaultCropSize`), with and without the preview. (In the Simulator a hand-built DNG reads at
   the preview's size, and every DNG with a preview reads `Depth` 8.)
4. Photos on the iPhone and the Mac at 100%: the photo shows RAW detail, not the 1024-pixel
   preview, compared with the control.
5. The file-compatibility checks (#58) on those files: `scripts/check-file-compat.sh` with
   `exiftool`, `dng_validate` and `c2patool`.
6. The signature verifies; the preview is upright for every orientation and for the mirrored
   front camera.
7. What it costs: the preview's size in bytes (within 300,000), its long side, and which quality
   and size it took; the time from Photo Details › Timing › Making the Preview; the burst rate
   with it against the control build ("Burst rate" above); the Lock Screen camera's memory during
   the step.

**Pass:** all of the above; in particular 3 and 4 hold, Finder and Files show the preview where
the control has none, the tag set is the allowlist's, the signature verifies, the preview is
upright, and the burst rate drops by less than a tenth. **Fail:** fixed, or the preview removed.
If Finder ignores the preview, there is no preview in 1.1.0. If only Files or only Finder shows
it, the Photo Details footer, the Honesty entry and `docs/PRIVACY.md` say only what was seen.

### A picture style inside a RAW file on a device (issue #362)

Not done yet. The unit tests cover the packet, its place in the file and the read-back
(`DNGLookSettingsTests`, `DNGLookLayoutTests`, `DNGLookSaveTests`); one package-made DNG was rendered
in a RAW editor on a Mac (`docs/research/dng-look-settings.md`). On a device, with a style in use,
LUT in RAW Files on and Tone Curve with LUTs off, take: RAW alone; RAW and HEIF; a burst; a signed RAW; and a control
with no style. Then turn LUT in RAW Files off and take RAW and HEIF, and RAW alone, with
the style still chosen. Export the originals from Photos.

1. Each RAW is saved, and What's in This Photo says under Files that the RAW file holds the style.
   The control says nothing about a style.
2. `exiftool -a -G1 -u` lists, beside the allowlist of `docs/PRIVACY.md`, only `XMLPacket` and the
   packet's `XMP-crs` properties, whose look is named "LUT". The control has neither. With
   LUT Name on, the look has the style's name.
3. Photos on the iPhone and the Mac opens each file and shows it without the style.
4. A RAW editor that reads Adobe settings, on the Mac and on the iPhone from Photos, opens the file
   with the style applied, close to the app's HEIF copy, and the look can be turned off. Note the
   editor and its version.
5. The signed file is valid in `c2patool`, its description ends "The file also holds a LUT
   the person chose, as settings a RAW editor can apply. The RAW data is unchanged.", and
   `dng_validate` reports no error. With LUT Name on, the action's `name` parameter is the
   style's name; with it off there is none. A signed control ends with "as the device allows."
6. The copy shared without optional details holds no `XMLPacket`.
7. The burst rate with a style drops by less than a tenth against the control.
8. With the switch off, the RAW files have no `XMLPacket`, What's in This Photo and the signature say
   nothing of a style in them, and a RAW editor opens them unstyled; the HEIF copy has the style.
   With RAW alone the camera names no style, a swipe does nothing, and LUTs says why.

### The camera's lens correction instructions on a device (issue #58)

Done in part, on 2026-12-25 with 1.2.0 (13) on an iPhone, iOS 27: six signed RAW photos from three
cameras, exported through Photos. Each held a list, `FixVignetteRadial` in two cameras and `GainMap` in
the third, and each signature was valid and failed after a change of one bit. A photo with the switch
off, `dng_validate` and the second photo of one camera are left. After this check the switch was turned
off by default ("Lens correction instructions" in docs/PRIVACY.md). The lists' values may be those of one
device, so never record them here or in an issue.

The unit tests cover the check, the place in the file and the read-back. On an iPhone,
take two RAW photos with each camera with Lens Correction Instructions on, and one with it off, and
export the originals.

1. `exiftool -a -G1 -u` lists `OpcodeList3` for the photos taken with the switch on, and not for the
   one with it off. What's in This Photo says Stored, not applied, and Not stored.
2. The list holds only `FixVignetteRadial` and `GainMap`. If a camera's photos have none, its list may
   be a form the check refuses. Compare the two photos of each camera.
3. `dng_validate` reports no error, and Photos and a RAW editor open every file.
4. A signed RAW is valid in `c2patool`.

### Processing disclosure and new defaults on a device (issue #80)

The defaults, Factory Defaults and preset decoding are unit-tested (`NopeSettingsTests`,
`SettingsPresetsTests`); the marker, its note and the switch are UI-tested with the simulated
cameras (`ProcessedMarkerUITests.swift`). What the camera reports about distortion correction
can only be checked on hardware. On each device available (record the model and iOS version):

- **Fresh install:** Settings shows Format "RAW (DNG)", Sign Each File off and Focus on Faces
  off; the first photo says "Saved. Not signed: signing is off in Settings." and Photos gets one
  DNG; Factory Defaults returns to the same values. Installing over an earlier build keeps the
  formats, signing and Focus on Faces the person had stored.
- **Which lenses have no Bayer RAW:** run the Debug tag check (`-NopeTagCheckRun`, "Tag check"
  below) and record, for each physical camera, whether it gives Bayer RAW.
- **Marker and note:** on each lens without Bayer RAW (for example an iPad's cameras, or a
  front camera without RAW), "Processed: No RAW on This Lens" shows before the first photo and
  in clean view; tapping it shows the note. Record its distortion line for each such lens: "lets
  apps turn it off" is `isGeometricDistortionCorrectionSupported` true, "doesn't let apps turn
  it off" false. Settings › Photos › All Photo Settings › Show Processed Marker appears only on such a device; turning it
  off hides the marker and nothing else.
- **Distortion correction actually applied:** for each lens without Bayer RAW, take the same
  scene with straight lines near the frame's edges (a door frame or a grid) with the app and
  with the system Camera app. With the Live Camera Readout on (Settings › Camera › Viewfinder
  Overlays), check whether its "Processing Off" line includes "Lens distortion fix" while that
  lens is in use (it reads `isGeometricDistortionCorrectionEnabled` after the app turned it
  off: "All" includes it). A lens that reports the switch but whose line leaves the fix out, or
  whose photos are visibly corrected (curved lines
  straightened, a narrower field of view than its RAW on the same device, where it has one),
  keeps correction on even when the app turns it off: record it, so the note's wording for that
  lens can be changed by a reviewed pull request.
- **What's in This Photo:** for a processed fallback photo, the Processing section shows the
  same distortion line as the note; a RAW photo shows none. For a RAW + HEIF photo with every
  detail on and with every detail off, compare each value of the 1.0.0 groups with
  `exiftool -a -G1 -s` of the files exported from Photos as originals: the exposure values
  (`FocalLengthIn35mmFormat`, `ExposureMode`, `ExposureProgram`, `MeteringMode`,
  `BrightnessValue`, `MaxApertureValue`, `SubjectArea`), the lens and camera names, the DNG's
  `ActiveArea`, `DefaultCropOrigin`, `DefaultCropSize`, `Compression`, `DNGVersion`,
  `BaselineExposure` and `AsShotNeutral`, the date and location values, and that each Every Tag
  page lists exactly the file's tags; with Exposure Settings off, the shutter and ISO marked
  "Not in the files" match the camera's readout for that photo; with a RAW, a HEIF and a JPEG,
  Photos shows the pairing the Files group states. With a location shown after Show Value, open
  the app switcher: the sheet's snapshot is covered and shows no value (a UI test can't query the
  app while its scene is inactive; it checks that the value is hidden again on return). Check VoiceOver, Voice Control and Switch
  Control on the flows in `docs/design/ACCESSIBILITY.md` ("What's in This Photo").

### Viewfinder overlays on a device

The geometry, level, analysis and rate rules are unit-tested; these checks cover the hardware
(`SystemLiveView`, `PreviewRotation.previewAngle`, and Core Motion in
`Sources/NopeCapture/SystemDeviceMotion.swift`, which `MotionGravitySource` reads):

- grid: each style in portrait and both landscape orientations; the spiral keeps its place
  relative to the horizon when the phone turns; lines stay visible over white, yellow and dark
  scenes;
- level: the bar matches a real horizon (or a spirit level) within about 1 degree in portrait
  and both landscape orientations; pointing straight down shows the top-down level; pointing
  straight up shows the up level, and raising each edge toward you moves the inner circle toward
  that edge (device check 21);
  Instruments shows no motion updates while the level is off, and none added by the tap;
- level tap (`docs/design/level-haptic.md`, section 10; the rule is unit-tested in
  `LevelTapTests`, the path and wording by the `testLevel…` UI tests with
  `-NopeSimulatedGravity becomesLevel`):
  1. iPhone: the tap can be felt in the hand, in portrait and on its side, with and without a
     case, and can't be mistaken for the saved-photo tap. If it can't be felt, switch
     `NopeHaptic.levelTap` to `.rigidFallback` (one line in `DesignTokens.swift`; the
     fallback, `.impact(flexibility: .rigid, intensity: 0.6)` from the design's section 3, is
     built and unit-tested) and repeat. Open until done: until this check is recorded, the tap
     may not be felt;
  2. one tap per entry; none while held; none within 1 second of the last; none when Level is
     switched on while level;
  3. with System Haptics off in iOS Settings: no tap; with Low Power Mode on: record what the
     system does;
  4. no tap during a 1 second or longer exposure, a bracket, a burst, a countdown, an interval
     series or Astro; a photo taken as the device comes level is as sharp as one taken with
     Level off;
  5. Lock Screen camera: record whether the tap plays;
  6. iPhone Duo: outer display, inner display and half-open; record what the level reads
     half-open;
  7. iPad: no tap and no error; with VoiceOver on, "Level" is spoken;
  8. VoiceOver on iPhone: "Level" is spoken once per entry and doesn't cut off "Saved." or a
     countdown second;
- focus peaking: on the rear and front cameras, in portrait and landscape (and every iPad
  orientation), the highlight sits on the in-focus edges, not mirrored or turned; a small
  subject 5 to 15 cm away in front of a busy background shows sharp when focused (issue #51),
  and the highlight stays on the same edges with the 3× focus magnifier on;
- histogram: a bright window flags clipped highlights and a dark corner clipped shadows; the
  thresholds (`Histogram.highlightThreshold`, `shadowThreshold`, `clippedShare`) and
  `FocusPeakingMap.minimumEdge` look right on real scenes;
- captures unchanged: with peaking and the histogram on, a DNG and its HEIF from the same scene
  match ones taken with them off (dimensions, exposure, the metadata dump), and Bayer RAW is still
  offered on every lens that had it;
- rate and energy: with Instruments (Energy Log, Time Profiler), the analysis runs at most four
  times a second (two in Low Power Mode), the video output is gone from the session when every
  live aid is off, and the energy impact with them on is recorded in the release notes;
- live camera readout: the values match the saved files' EXIF (ExposureTime, ISOSpeedRatings,
  FNumber, ExposureBiasValue); the processing line reads "All" in RAW; the near focus limit and
  the torch show when another feature turns them on; clean view hides it.

### Zebras and false color on a device (issue #207)

The bands, the zebra levels, their agreement with the histogram and the spoken shares are
unit-tested (`ExposureBandsTests`), and the drawing, the legend, Night Mode, right to left and
the largest text size by `ExposureAidsUITests` against the simulated frame. What needs the real
camera is checked on a device (plan 1.1.0-final, 3.10 and section 8; design section 12). The store
text, the site and the manual's topic describe the aids only after this check has passed.

1. Energy and frame cost (`docs/POWER.md`, its table): a Release build, Instruments Power
   Profiler and Time Profiler, the same still scene, brightness and battery level, 5 minutes per
   run. Run 1, the baseline: Manual Controls on, Histogram and Focus Peaking on. Run 2: the
   baseline and Zebras at Clipping. Run 3: the baseline and Zebras at 70%. Run 4: the baseline
   and False Color. Run 5: run 4 in Night Mode (the patterns drawn). Run 6: run 4 in Low Power
   Mode. Record the average power, the percentage above the baseline, and the CPU time per update
   of `FrameAnalysisDelegate.captureOutput` and of the main thread's drawing. Pass: each aid is no
   more than 10% above the baseline.
2. Usefulness: with Zebras on, then False Color, pan and reframe; record whether four updates a
   second on about 160 by 120 cells is usable while framing. If it isn't, the options for the
   owner are 8 a second, 320 by 240 cells, zebras alone, or the next release.
3. Band accuracy: a gray card exposed as metered (expect the green Middle gray band), a step
   chart and a bright window. The red band and the Clipping zebra cover the areas the histogram
   reports as clipped, and Shadows clipped matches the histogram's shadow warning.
4. Night Mode: with False Color on, the six patterns (solid, dense stripes, wide stripes, dots,
   level lines, crosshatch) can be told apart, and zebra stripes are visible. Repeat with
   Differentiate Without Color on, outside Night Mode.
5. VoiceOver: the legend reads "False color" and each band with its share; the zebra line at 90%
   reads "Zebras at 90%: N% of the picture."; nothing is announced on its own.
6. Photos unchanged: one photo with each aid on and one with both off; the saved files look the
   same and carry the same tags (the tag check, below).
7. Heat and pause: when the camera pauses after idling, the map and the stripes go away rather
   than freeze; in Low Power Mode the updates slow down.
8. Landscape on iPhone and on iPad: the legend sits opposite the histogram and the map lines up
   with the picture, also with the focus magnifier on.

### Comparison shot on a device (issue #55)

The rules (which photos are comparison shots, that only the app's files reach the library, failure
handling, the metadata grouping and masking) are unit-tested with a scripted backend; the UI tests
audit the compare view at the default and largest text sizes, right-to-left and in night mode.
On the iPhone 16 Pro Max, record:

- the time between the two photos (the compare view's "started … after nope.'s"), on the wide,
  ultra wide and telephoto lenses and the front camera, in good and low light;
- that the phone-processed side visibly shows the phone's processing (tone, noise reduction,
  sharpening, multi-frame fusion in low light), and the app's side matches the saved photo;
- that only the app's files appear in Photos after several comparison shots, and that a following
  photo with Compare off has the same DNG tags and image data as before (the output's maximum
  prioritization is back at `.speed`): run the tag check after a comparison shot;
- memory in Xcode's memory gauge or Instruments: it rises while the compare view is open and
  returns to the camera's level when Done is pressed;
- the app switcher shows the hidden-contents cover, not the photos;
- with the flash set to On, whether the second photo fires the flash again and how long it
  waits for it;
- App Privacy Report after a session of comparison shots: no network activity for the app;
- the masked values in Details (maker notes, `ImageUniqueID`, any serial number) and whether iOS
  adds location to the phone's file (it shouldn't: the app supplies none).

### Focus, exposure and close-up aids on a device

The rules (point handling, the lock, the fast shutter limit and its hysteresis, the hint and the
close-up trigger) are unit-tested against a scripted backend; these checks cover the hardware
calls and the assumptions. Do them on every lens of the test iPhone (16 Pro Max) and the iPad:

- tap to focus: the focus square appears where tapped and the camera focuses and exposes there,
  in portrait and with the iPhone turned, on the front camera too (its preview is mirrored; the
  point must still match); moving the phone returns focus to the center; a lens without a focus
  point (some front cameras) only re-exposes;
- press and hold (and the Lock button) lock focus and exposure: they stay when the phone points
  elsewhere; the AE/AF pill and the button unlock; VoiceOver's Focus on Center and Lock Focus
  and Exposure actions do the same, and the lock change is announced;
- exposure compensation in full auto: Q's Exposure dial brightens and darkens the
  viewfinder over the lens's range, the pill resets it, and the DNG's `ExposureBiasValue` follows
  (with exposure settings kept);
- fast shutter: on each lens in bright light the DNG's `ExposureTime` is no slower than
  1/(2 × focal length) (wide about 1/50, ultra wide about 1/26, 5× about 1/240), and no slower
  than 1/500 or 1/1000 with Freeze Motion; in dim light the shutter gets slower than that only
  when ISO is at the lens's highest; the focal lengths computed from the field of view match
  Apple's published ones within a few millimeters;
- the steady hint, "Hold it steady or use a tripod.": checks S1 to S5 under "Device feedback
  for 1.0.0" below;
- manual controls: a manual shutter is never changed, and shows no steady hint; P mode isn't
  limited;
- the hint after a mode change: in dim light with the hint showing, turn Manual Controls on (the
  hint goes and stays away), set a slow shutter, then turn them off; turn Astro on and off; switch lenses; in a bright scene
  the hint must be gone within about a second of each change (the first readings after a slow
  exposure are ignored while their shutter is more than a quarter stop longer than full auto's
  limit, an assumption to check: record the first reported shutters after leaving Astro). While
  Astro is on the hint doesn't show. In a dark scene it comes back from the new readings;
- Close-Up: a small subject 5 to 15 cm away in front of a busy background focuses with Close-Up
  on and a tap, and the pill turns it off;
- close-up hint: check C1 under "Device feedback for 1.0.0" below; it never switches by itself,
  and Dismiss hides it until the lens changes;
- the magnifier enlarges the viewfinder around the focus point and the saved photo isn't
  zoomed (its dimensions and field of view are the same);
- energy: with the camera screen open in full auto, readings arrive at most four a second
  (Instruments), and nothing is observed after leaving the camera screen.

### Device feedback for 1.0.0

The changes of `docs/design/device-feedback-1.0.md` are unit-tested (`CloseUpDetectorTests`,
`SteadyHintTests`, `AutoValueTests`, `ManualControlSupportTests`, `DeviceFeedbackTests`) and
UI-tested (`DeviceFeedbackUITests`, `FocusBracketUITests`) against the simulated camera; these
checks cover the hardware and the provisional values. Checks S1, S2 and F1 gate release 1.0.0:
the values they set are provisional in the code until then. Record results here, with the
device and iOS version; record no distance.

The Last Photo spot (section 1):

- **P1** On iPhone 16 Pro Max and an iPad, on the iOS version released with 1.0.0: Open Photos
  opens the Photos app from the camera, from a cold start and after a relaunch.
- **P2** What Photos shows when opened this way, so no wording promises more.
- **P3** Take a photo, quit the app, open it: Open Photos is there; take a photo: the thumbnail
  replaces it.
- **P4** The Lock Screen camera before its first photo: the spot is empty and nothing there can
  be pressed.
- **P5** iPhone Duo: fold and unfold with Open Photos showing.

Use the Whole Range (section 2):

- **W1** Night mode on an iPad, Bracket Settings as a sheet at its regular width: the check mark
  and the words are easy to read in a dark room.
- **W2** VoiceOver reads "Use the Whole Range, button" with another range set, and "Selected,
  Use the Whole Range, In use, button" with the whole range.

Close-up focus (section 3 and the detector):

- **C1** On 1× and 5×, a subject nearer than the lens can focus brings up the hint, and About
  Close-Up Focus opens the entry. The detector's thresholds are provisional
  (`CloseUpDetector`): lens position 0.05 or less, for 2 of the last 2.5 seconds, with a search
  seen within 4 seconds. Record when the hint comes (or doesn't) for a subject the lens can't
  focus on and one at its closest focus, and whether readings keep arriving while the lens rests
  at its nearest position (the reading throttle now sends the last reading once things settle,
  and `isAdjustingFocus` is observed).
- **C2** On iPhone 16 Pro Max, 0.5× focuses nearer than 1× and 5×, so "try the Ultra Wide lens"
  is good advice there. Also record whether each lens reports `minimumFocusDistance` (not −1):
  where both report it, the hint offers the Ultra Wide lens only if it focuses closer; where one
  doesn't, it is still offered. No distance is recorded in the app.

"Hold it steady or use a tripod." (section 4):

- **S1** On iPhone 16 Pro Max, an iPad and one iPhone with an unstabilized lens: the value of
  `AVCapturePhotoOutput.isLensStabilizationDuringBracketedCaptureSupported` with each lens
  attached (`Lens.reportsStabilization`). If no usable signal is found, the allowance stays at 0
  for every lens (decision 16).
- **S2** For each lens of iPhone 16 Pro Max, handheld, a flat target with fine text: ten photos at
  each shutter from the handheld rule to 3 stops slower, one stop apart, by two people. The
  allowance for that lens is the slowest step at which at least eight of ten are sharp at 100%.
  Set `AutoShutter.stabilizationAllowance` (now 2 stops, provisional) from the result.
- **S3** Walking between a bright and a dim room on each lens: the hint does not flicker (the
  half-stop `AutoShutter.returnMargin` and the 2-second minimum).
- **S4** An evening indoors on each lens, Manual Controls off: note when the hint shows, beside
  the system camera in the same light.
- **S5** Manual Controls on, Shutter on Auto and set to 1 s: no hint.

The focus square and Lock (section 5):

- **F1** Beside the system camera on iPhone 16 Pro Max: three seconds
  (`NopeMotion.focusAidLinger`, provisional) is long enough to press Lock with one hand and short
  enough to be out of the way. Adjust within 2 to 5 seconds.
- **F2** VoiceOver on: the square and Lock stay; focus on Lock is never lost; the viewfinder's
  actions work after a tap.
- **F3** Switch Control with automatic scanning at its slowest: Lock can be reached.
- **F4** Voice Control: "Tap Lock" in time; "Long press Viewfinder" locks.
- **F5** iPad with a keyboard: Tab to Lock holds it (read through SwiftUI's focus state, an
  assumption).
- **F6** Touch and hold after the fade locks at the held point.
- **F7** On a tripod with a still subject: after the fade, focus and exposure stay at the tapped
  point.

### Astro helper on a device

The rules (starting exposure, the run, its stop conditions) are unit-tested against a scripted
backend, and the screens with UI tests; these checks need the iPhone 16 Pro Max at night on a
tripod (issue #60):

- record each rear lens's `activeFormat.maxExposureDuration` and ISO range for the RAW format
  here (the Astro Settings sheet shows the shutter and ISO it set); the helper offers no lens
  without manual focus or Bayer RAW;
- focus at lens position 1 (the far end): is a bright star sharp, or does it need fine-tuning
  with Magnify and the Focus control? Lens position isn't calibrated to a distance (AVFoundation,
  `lensPosition`), so record the result per lens;
- whether the highest ISO is a useful starting point or should be lower (owner decision);
- a run of 20 frames with a 10 second start delay: every frame is a separate Bayer RAW (DNG)
  photo that passes the read-back and is signed, the frames open in a stacking application, and
  the time per frame beyond the shutter (read-out and saving) is recorded here;
- the screen stays awake and dims during the run; the light can't be turned on; night mode
  (natural and red viewfinder) with the magnifier on enlarges the real viewfinder;
- the run stops when storage is nearly full and at 10% battery unplugged (`TimingOptions.seriesStopBatteryLevel`, 10% in `TimingConfig`,
  an assumption), and every frame taken before is saved.
- night mode: off before Astro, on with it, and off again after choosing another drive mode, after
  switching to a lens without Astro; after the app is closed during Astro and opened again it is
  still on, and leaving Astro later doesn't turn it off; on before Astro, or changed with the Control Center or Lock Screen control while Astro is on, it
  stays as it is; with Keep Night Mode After Astro on, it stays on.

Issue #108, the night mode record and the Lock Screen camera: with night mode off, turn Astro
on in the app (night mode turns on), lock the phone, open the Lock Screen camera and take a
photo, then unlock and return to the app, and leave Astro: night mode turns off. Repeat with the
app closed by the system in between (it then keeps night mode on, as after any relaunch).

### Bracketing on a device

Exposure bracketing on the drive strip (docs/design/BRACKETING.md, section 9). The plan, the
order, the progress and each photo's place are unit-tested against a scripted backend
(`BracketDriveTests.swift`), and the screens with UI tests (`BracketUITests.swift`); these checks
need each back lens of each supported iPhone, and gate release 1.0.0 (D4 is optional):

- **D1** each order (Darkest First, Metered First, Brightest First) with 3, 5 and 7 frames where
  the lens allows: the saved files' exposure times and ISO, in the order they were saved, match
  The Frames in Bracket Settings. Decides whether Order ships.
- **D2** a bracket in full auto, in bright and in dim light: the frames are planned from the
  camera's reading at the press of the shutter (the files' exposures centre on the metered one).
  Decides the footer under The Frames.
- **D3** the limited-frame mark: at the longest shutter and highest ISO (Manual Controls, or dim
  light), the frame taken has the offset The Frames states ("+2 EV, not +4"). Decides the mark's
  wording.
- **D4** (optional) whether the per-frame delegate calls arrive while later frames are still being
  exposed. Decides whether "Taking 3 frames" could count frames; not needed to ship.

Focus bracketing (issue #90; docs/design/BRACKETING.md, sections 8 and 9) is unit-tested against a
scripted backend (`CameraModelFocusBracketTests.swift`, `FocusBracketSettingsTests.swift`) and its
screens with UI tests (`FocusBracketUITests.swift`). The build uses provisional values that these
checks replace: a reported position counts as at its plan within 0.02 (`FocusFramePlace.tolerance`)
and each photo waits 0.1 seconds after the handler (`CameraModel.focusSettleSeconds`). Closest
Focus of This Lens is not shown until D5 confirms it for a lens. At the largest text size the
accessibility audit reports the texts of Bracket Settings' Type row ("Type", and its value
"Exposure" or "Focus") as "Dynamic Type font sizes are partially unsupported" or "Text clipped" in
some runs and not others, on the iPhone and the iPad Simulator, in every form of the row tried,
while each is one whole line at the largest size's line height; the audit skips those findings
(`measuredTypeRowLabels`) and `testFocusBracketAtTheLargestTextSize` measures the row instead.
The device checks gate release 1.0.0:

- **D5** `isLockingFocusWithCustomLensPositionSupported` and `minimumFocusDistance` for each lens,
  and the real closest focus measured with a ruler. Decides which lenses offer Focus and whether
  Closest Focus of This Lens is shown for a lens.
- **D6** for positions 0 to 1 in steps of 0.05: the position reported after the handler, twice in
  each direction. Decides the tolerance and whether a direction rule is needed.
- **D7** the time from the request to the handler, and whether a photo taken at once after it is
  sharp where expected (a slanted ruler); the same with a wait of 50, 100 and 200 ms. Decides the
  wait, and go or no-go for the feature on a lens.
- **D8** the time for each frame of a 12-frame series at 12 MP and at 48 MP, with a RAW and with a
  RAW and a HEIF. Nothing is shown; decides whether the limit of 50 frames stands.
- **D9** a 20-frame series over the whole range on a slanted ruler: whether the sharp zones of
  neighboring frames overlap, by lens and step. Decides the default frame count.
- **D10** the shift of the picture's scale between the two ends of the range. Decides the tripod
  advice wording.
- **D11** exposure and white balance read from each file of a series in changing light: constant
  (acceptance criterion 4).
- **D12** battery and heat over a 50-frame series; the pause and continue on a call. Decides the
  stop rules.
- **D13** the frames of one series stacked in two stacking programs: they load and align. No
  program is named in the app.

Record the device, lens, iOS version and the result of each check here.

### The lens while the camera is busy on a device (issue #96)

The rule (`CameraModel.canChangeLens`) is unit tested with a simulated backend that holds a photo
in flight (`LensWhileBusyTests`), and the disabled lens controls with UI tests
(`LensWhileBusyUITests`, `ShortcutUITests`). What only a device shows
(docs/design/lens-while-busy.md, section 7):

- a 1/60 s photo: the lens row does not blink. A 10 s exposure (manual shutter): the row dims
  after about half a second and returns when the photo is saved;
- a lens press during a long exposure, a burst and an interval series: nothing changes, and the
  photo or series ends normally with one lens;
- the capture backend's own check: the rule (`CapturePolicy.cameraToCapture`, a plan made for
  lens A with lens B attached, a stopped session or no camera takes no photo) is unit-tested in
  `CapturePolicyTests`; that `SystemCaptureHardware` calls it before a photo, a bracket and the
  comparison shot needs camera hardware. It is not reachable from the interface any more; a
  debug build that sends `.selectLens` during a long exposure should end that photo with
  "camera not running" rather than lose it silently or raise an exception;
- VoiceOver reads "dimmed" and, during a series, the hint "The camera is taking photos. Try
  again when it's done."; focus stays on a control that becomes dimmed. Switch Control and Full
  Keyboard Access skip the dimmed controls. The Large Content Viewer still shows a dimmed lens
  button;
- night mode in the dark: the dimmed outline is still visible and clearly weaker than the lens in
  use.

### Keep Screen On and the Night Mode search field on a device (issues #88, #97, #98, #99)

Not yet checked on a device. Before the wording ships, run the device checks of
`docs/design/keep-screen-on.md`, section 11 (the idle timer back on after the limit, Auto-Lock
set to Never, Auto-Brightness while dimmed, the brightness restored after each way out, touches
everywhere on the camera screen, Low Power Mode, the Lock Screen camera left alone, VoiceOver with
the cover, energy with Instruments for the Honesty page, 10% in daylight and in the dark), and of
`docs/design/night-search-field.md`, section 9 (the field, cursor and selection red; what the
dark keyboard's bar still shows with autocorrection off; selection handles, the magnifier and the
edit menu; dictation, a hardware keyboard and Escape; the two fields' heights when Night Mode
changes and the iPad popover becoming the sheet; VoiceOver with both fields; the largest text size
on the smallest iPhone). Also: a series (interval or Astro) with the screen already at 10% or
darker shows no Brighten Screen cover (issue #99), and Every Tag in What's in This Photo shows the
red field in Night Mode (issue #98).

### Dim After on a device (issue #119)

Not yet checked on a device. Dim After (Settings › Screen, under Keep Screen On) is covered by
`KeepScreenOnTests` with a fake screen and clock (each choice, Never, Low Power Mode and the
serious heat level, Battery Low, the limit, an unknown stored value, presets and Factory
Defaults) and by `KeepScreenOnUITests.swift` (the row, the menu, the note for each choice,
Never not dimming, search, the largest text size, right to left and Night Mode, with audits).
In the UI tests `-NopeKeepScreenOnSeconds <dim>,<lowPowerDim>,<limit>` gives every choice but
Never the same `<dim>`. The Simulator has no Low Power Mode or heat, so these need a phone,
with Keep Screen On on and the camera showing:

1. Each choice, 1, 2 and 5 minutes, against a stopwatch: the Brighten Screen cover comes at
   that time after the last touch or photo, and not before.
2. Never for 30 minutes without a touch: the screen keeps its brightness, and Auto-Lock applies
   at 30 minutes. Note the battery level and how warm the phone feels (or the thermal state in
   Xcode's energy gauge) before and after. This is the evidence for the note "Never uses more
   battery and can warm the phone." in the Honesty review.
3. Never with Low Power Mode on: the screen dims after 30 seconds.
4. Never while the phone is hot (the serious thermal state, for example after a long 4K video
   in the Camera app in the sun, read in Xcode's energy gauge): the screen dims after
   30 seconds. Record how the state was reached.
5. Never during an interval series and an Astro run: the screen still dims at once when the
   series starts.
6. VoiceOver reads the note with the row, and with Never also the cost; changing the choice
   doesn't move focus. With Reduce Motion on, the dimming still fades as Keep Screen On's does.

### The Quick Start guide on a device (issues #117, #237)

Not yet checked on a device. The invitation's rules are covered by `GuideInvitationTests` (when
the card shows, what puts it away, the answer kept across a relaunch and Factory Defaults), the
pages and words by `GuideTests`, and the card, every page, the links (the drive modes page's opens
Settings › Shooting Modes), the Settings
row, search, the largest text size, right to left and Night Mode by `GuideUITests.swift`, with
audits. The UI tests' settings start with the invitation answered; `-NopeSimulatedGuideCard`
shows the card. The audit's "Potentially inaccessible text" finding with no element is set aside
while the guide is open (`isGuidePictureText`): it is the text of a page's picture, the camera's
own controls drawn as decoration and hidden from VoiceOver by design. On a phone and an iPad:

1. A fresh install: after the first-run screen and camera access, the card shows on the picture
   once the camera is live, and not over the start indicator. A photo taken with the shutter, a
   volume button and the Camera Control while it shows is saved, and the card stays.
2. Dismiss, then close and reopen the app: the card doesn't come back. Factory Defaults
   (Settings › Presets) doesn't bring it back either. An app updated from a build without the
   guide shows the card once.
3. Open: the guide opens at page 1; after Close the card is gone, and stays gone after a
   relaunch. Opening the guide from Settings on a fresh install also removes the card.
4. The Lock Screen camera never shows the card; its Settings row opens the guide.
5. VoiceOver: the card is read after the picture's elements and doesn't take focus when it
   appears; Open's and Dismiss's hints are read. In the guide each title is a heading, a page
   reads title, text, link, then Back, "Page, 2 of 9", Next, and moving to a page announces
   "Page 2 of 9: Photos as the camera took them" (in the Lock Screen camera, which has no picture
   styles, the guide has eight pages: "Page, 2 of 8"). Page 9 reads title, text, Open Help (hint
   "Closes the guide and opens Help."; not in the Lock Screen camera, which has no Help), Back,
   "Page, 9 of 9", Done. The pictures are not read.
6. Voice Control: "Tap Open", "Tap Dismiss", "Tap Next", "Tap Back", "Tap Done", "Tap Close",
   "Tap Open Help", "Tap About processing", "Tap Details in Each File", "Tap Start in Clean View" and "Tap LUTs" work.
7. Switch Control and a hardware keyboard reach every button; the left and right arrows move
   between pages (swapped right to left) and Escape closes the guide.
8. The largest text size: the card's name wraps and its buttons move under it; each page
   scrolls with Back, the page number and Next in reach.
9. Reduce Motion: pages cross-fade. Night Mode: the card and every page are red on black, and
   the links are underlined.
10. iPad in both orientations and in Split View, and the iPhone Duo's inner display: the guide
    is a form sheet with the text at a readable width, and the card sits on the picture in the
    column layout.
11. Each page's words against the device: page 4 names only the lenses it has, page 5 (Hide the
    Controls, issue #174) matches what the swipe and the status bar do, and pages 6 to 8 match the
    controls on the camera (Auto, the drive words, Q and its Appearance tile).

### Shooting Modes, Settings rows and Show Steady Hint on a device (issues #172, #173, #178)

The rules and the stored choices are unit tested (`ShootingModesTests`, `NopeSettingsTests`,
`SettingsPresetsTests`, `SteadyHintTests`, `ShootingModesSettingsTests`), and the screens with
the simulated backend (`ShootingModesUITests.swift`, also the camera's row with one, three and
six modes and the page in Night Mode; `SettingsRowAlignmentUITests.swift`, which measures each
row's mark against its title's first line in the row's pixels, at the default and the largest
text size, right to left, and for Pinch where the device has the row; and
`SteadyHintUITests.swift`, with audits). On the narrowest iPhone available and an iPad, at the
default and the largest text size, by eye:

- Shooting Modes with a mode hidden: the strip leaves it out, and Siri and the watch still use it;
- the Settings rows: each chevron and menu mark on the title's first line, all ending at one
  edge, and at the largest text size the value under the title;
- with Show Steady Hint off, at a slow shutter in dim light, no hint;
- an update from 1.0.0 with a burst count set: the limit is gone, a tap takes one photo and a
  hold a burst, and the Lock Screen camera does the same.

### Pinch to switch lenses on a device (issue #95)

The step logic, where a pinch is used, the settling and the setting are unit tested
(`LensPinchTests`, `LensPinchSearchTests`), and the gesture with the simulated backend's one,
two and three rear lenses in `LensPinchUITests` (`XCUIElement.pinch(withScale:velocity:)`). The
values below are starting values from docs/design/pinch-lens.md, marked as device-tuning values
in the code; tune them here and record what was tried:

| Value | Start | Where |
| --- | --- | --- |
| First step | scale 1.25 spreading, 0.80 pinching | `LensPinch.firstSpreadStep`, `firstPinchStep` |
| Each further step | factor 1.35 | `LensPinch.furtherStep` |
| Return margin | 10% | `LensPinch.returnMargin` |
| Settle time | 0.25 s | `LensPinchSwitcher.settleSeconds` |

What only a device shows (docs/design/pinch-lens.md, section 11):

- the thresholds with one hand and with two, on the smallest and the largest iPhone and on an
  iPad: a short pinch moves one lens, a long one passes further lenses, a brush of a second
  finger moves none, and a hand resting at a threshold doesn't flip between lenses;
- the time a lens switch takes for each pair of lenses (record it here); the picture changes when
  the next camera has started and is never drawn enlarged in between;
- a long pinch across three lenses restarts the camera once, not for each lens passed;
- one haptic tick for each step, also in clean view, and none at an end of the range;
- a pinch that ends cancels a pending hold: no AE/AF lock, no tap focus and no clean-view swipe;
- an inward pinch on an iPad held upright: on the iPad Simulator in portrait no simulated inward
  pinch reached the picture, so the UI tests turn the iPad to landscape first;
- a trackpad pinch on iPad, and AssistiveTouch's pinch;
- the iPhone Duo on both displays; folding during a pinch keeps the lens the camera has;
- the label with Increase Contrast and Reduce Transparency (solid black backing), in Night Mode
  (red on black) and sideways (upright);
- VoiceOver: a pinch isn't delivered while it is on; the lens buttons still change the lens.

### Slide to select on a device (issue #239)

`RowSlideUITests` drives a slide with a synthetic finger and checks what is selected after the
lift; it can't feel the tick or judge the speed. On an iPhone and an iPad:

1. Slide along the lens buttons, upright and sideways (on iPad, in the lens column, which stands
   up): the outline follows the finger, one tick is felt per lens, and the lens changes once, on
   lift. A touch that moves less than 10 points is a tap, and a tap still works.
2. Slide along the shooting modes (on iPad, in the mode capsule), with Astro at the edge: one tick
   per mode, and the mode changes on lift.
3. Slide 44 points or more away from the row: the outline goes, and nothing changes on lift.
4. On an iPhone where the mode row scrolls (five modes shown, the largest text size below the
   accessibility sizes), touch a word, slide to within 44 points of the row's end and hold: the
   row moves at 120 points a second. Each word can be read and lifted on as it passes, and the
   row doesn't feel slow. Report it if 120 feels wrong.
5. With VoiceOver, Switch Control and Voice Control on, the lens and mode elements are unchanged.

### iPhone Duo (foldable) on a device

The layout rule is unit-tested at the Duo's measured sizes (`CameraLayoutTests`), and the
layouts, folding and unfolding were checked on the iPhone Duo Simulator (iOS 27.2). In the
Simulator, Device Hub's Closed, Partially Open and Open buttons fold and unfold the device (no
`simctl` command does); `xcrun devicectl device orientation set --device <udid> <orientation>`
turns it. After a fold, UI test queries wait about a minute for the app to idle, so a UI test
can't fold the device; no UI test covers folding, and no CI job runs on the Duo. The Simulator
has no camera, so the checks in the list below need a real iPhone Duo.

Settings and the format details are popovers on iPad only (`AdaptivePresentationTests`). On the
unfolded Duo, which has iPad's regular width, open both in the Simulator before a release, upright
and turned: each is a sheet whose first and last rows can be reached.
The results for 1.2.0 are in "The iPhone Duo check of 1.2.0" below.

On a real iPhone Duo:

- the outer display: the stacked layout in portrait, upright icons and text with the phone on
  its side, the bands over the picture's bottom, and the status bar strip not covering a control;
- the outer display in Video, held sideways both ways round, while recording: the clock and the format
  are at the picture's top as held, the sound meter and the format line at its lower edge, none covers
  another, and
  the record button is under the picture (`testAWideVideoIsAsWideAsTheScreen` can't check it on the
  Simulator);
- the inner display held like a book and turned: the column layout, the interface turning with
  the phone, the preview and the saved photos upright (`AVCaptureDevice.RotationCoordinator`,
  with the inner display's own orientation), and the level's horizon and the grid's spiral in
  the right place (they assume the interface is portrait; on the inner display and on iPad the
  interface turns);
- folding and unfolding with the live view open, during a self-timer, an interval series and an
  astro run: whether the capture session is interrupted (`AVCaptureSession.wasInterruptedNotification`,
  and its reason), whether the scene leaves the foreground, and that the run continues or pauses
  and continues as it says; the self-timer is cancelled only if the app really leaves the
  foreground; record what happens here;
- folding with the phone on its side returns the outer display to portrait; the half-open
  (Partially Open) posture: what the system shows and whether the camera keeps running;
- the lens row lists only the cameras the Duo reports (expected: ultra wide, wide and front, no
  telephoto), each with Bayer RAW, and a RAW plus HEIF photo is saved on each;
- which camera the inner display uses for selfies (the rear cameras or a front camera), and
  whether the front camera changes when folding. From iOS 27.1 the app discovers the Duo's two
  physical front cameras, `builtInOuterUltraWideCamera` and `builtInInnerUltraWideCamera`, as
  front lenses; the wide angle and ultra wide types return the virtual front camera there, which
  the app drops (Apple, "Choosing a camera by the direction it faces"). The app doesn't use the
  direction coordinator (`AVCaptureDeviceDirectionCoordinator`; backlog #268). It takes the front
  camera beside the display it is shown on, read from the hinge (closed: the outer camera; partly
  or fully open: the inner one; docs/plans/notes-1.1/FL.md). This is unverified on a real Duo:
  record each camera's `position` and `displayVideoZoomFactorMultiplier`, which one Switch Camera
  opens on each display, closed, partly open and open, whether it faces the person, whether the
  front camera changes to the other one when the device opens or closes with a front camera in
  use, and what Siri's "Front" takes on each display. The rule is unit-tested with fake lenses
  (`FrontLensTests`, `CameraDisplayTests`) and UI-tested with the simulated `duo` scenario and
  `-NopeSimulatedDisplay` (`DuoFrontCameraUITests`). On the iPhone Duo Simulator, launched
  closed, run `testOnTheDuoSimulatorTheClosedHingeTakesTheOuterFrontCamera` with
  `TEST_RUNNER_NOPE_DUO_SIMULATOR=1` in the environment of `xcodebuild test-without-building`
  (it skips elsewhere); in Device Hub, Open, then Switch Camera twice should give the inner
  camera (the viewfinder names "HEIF with some device processing" in the `duo` scenario).
  `testOnTheDuoSimulatorTheClosedHingeTakesTheOuterFrontCamera` passed on the iPhone Duo
  Simulator (iOS 27.2, closed) on 2026-12-11, which shows the hinge is reported as the camera
  screen appears there; the open and partly open states were not tried on the Simulator.
  Known limits to record on a Duo: a fold or unfold while the lens can't change (a burst, a
  bracket, an interval series, a countdown) leaves the front camera of the other display in use
  until the next fold or unfold; the Lock Screen camera (`NopeCaptureExtension`) doesn't follow
  the display, so its Switch Camera takes the first front camera the device lists; if the two
  front cameras report different `displayVideoZoomFactorMultiplier` values, the lens buttons
  offer both, and the one picked by hand stays until the next fold or unfold; quick folds one
  after another each restart the camera;
- the system camera handoff: the "Open nope." control and the Lock Screen camera
  (`NopeCaptureExtension`) on each display, and opening the app from the Lock Screen camera
  after unfolding.

The full release audit is in AGENTS.md, "Before any release, a full security audit must pass".

### The iPhone Duo check of 1.2.0

Checked on 2026-12-26 in the iPhone Duo Simulator (iOS 27.2, Xcode 27.3), first on the build
before the fixes, then on commit ae7f22dc, and last, with the device closed, on commit
934302f7. The app has not been run on a real iPhone Duo. The cameras and the pictures were
simulated.

Positions: closed and upright, closed and held sideways, open and upright, open and sideways,
and folding and turning while the app runs.

Screens: the first run; the camera in full auto and with Manual Controls, with every drive mode,
warnings, live aids, clean view and the front cameras; Q; Settings with its search, Presets and
Picture Styles; Compare; the photo viewer, its details and Share a Copy; Help; Notices and
Trademarks; the Files picker; and the main sheets in Night Mode. Right to left was checked closed,
open and upright, and open and sideways. The largest text size was checked closed, in both
positions.

Found and fixed:

- On the open display, Settings and the format details opened as a strip at the lower edge.
- Turning the open device sideways while the app ran hid the Auto button, and starting the app
  sideways cut it off.
- With the open device sideways, Night Mode's own time and battery were cut off at the top edge.
  They are not drawn there now.
- In Night Mode, the closed device showed the system's white clock and battery beside sheets.
- Outside the ready camera, the Settings button touched the screen's edge while the device was
  closed, or open and held sideways.
- On the open display, a Settings page opened directly in Night Mode drew its large title over
  the first section.
- Unfolding the device with Quick Start open broke the word on its Back button over two lines.
  No automated test covers this, because a UI test can't fold the device.
- In Night Mode, − and + of Calibration, and of the manual controls list shown at the largest
  text sizes, could not be seen. This was not only on the iPhone Duo.

Found and left for later (issues #414, #415 and #416):

- Manual Tools shows the system's white clock in Night Mode.
- Compare shows a very small picture while the device is closed and held sideways.
- On the closed device, the interval's "Screen dimmed" message overlaps the top edge of the
  running card.
- At the largest text size, the gear on the first-run screen is larger than its circle, Compare's
  labels on the picture break inside words (both names are in full below it), and the Controls
  button in clean view keeps its small text.

1.3.0 fixes these four (issues #414, #415 and #416), and Compare's two names, which broke inside words
at the largest text size. Manual Tools and Compare hide the system's clock on every device
(`testTheCoversInNightModeShowNoStatusBar`); on an iPhone held sideways Compare's controls are
beside the picture (`ComparisonLayoutTests`, `testCompareSidewaysPutsTheControlsBesideThePictures`);
at the accessibility text sizes its two names are above the pictures (`ComparisonSideNames`,
`testCompareViewAtTheLargestTextSizeAndRightToLeft`), since names that stopped growing at XXL on the
pictures failed the audit's Dynamic Type check at every size, on an iPhone and an iPad;
the message moves above the card (`BrightenScreenButtonTests`,
`testTheDimmedMessageIsClearOfTheRunningCard`); and the symbols of the 44-point round buttons stop
growing at XXXL, where the Large Content Viewer takes over (`SettingsGearTests`). The Controls
button of clean view stops there too, as designed, and offers the Large Content Viewer.

Two more faults were found on the iPhone and iPad Simulators (iOS 27.2) on 2026-12-26 and are fixed in
1.3.0. An unavailable − or + of a stepper could not be seen in Night Mode and in the themes: the system
draws the sign and the shape behind it in one style there (measured 1.00:1), so the app draws that sign
itself in the disabled color (`StepperColorsTests`, `testTakesSignsAreSeenInNightMode`,
`testCalibrationsSignsAreSeenInNightModeAndInATheme`). At the largest text size, Compare didn't scroll when
the swipe started on the pictures (`testCompareSavedStatusShowsUnderTheControls`).

Not reached: right to left while closed, or while open and upright; Quick Start opened from
Settings and Share a Copy, in Night Mode while open and upright; the Files picker.

In 1.2.0's own check, with the device closed and held sideways, Bracket and an interval other than Astro
were not tried, nor the values in the manual controls list at the largest text size. Long pages
were not all scrolled to their end.

A Simulator can't show the real cameras, how the hinge feels and how fast the app follows it,
haptics, or the Lock Screen camera. These need a real device.

By the maintainer's decision of 2026-12-26 the fix of Settings and the format details is merged on
all unit tests and the closest UI tests on iPhone and iPad; the other fixes above are tested the
same way. The full UI suite runs on `main` after the merge.

### Two front cameras on a device (docs/plans/notes-1.1/FL.md)

Which front cameras a device reports, and their names, are unit tested with the iPad Air (5th
generation)'s values (`FrontLensCatalogTests`); the choice, Switch Camera, Siri and Shortcuts and
presets in `FrontLensTests`; the lens group with the simulated `twoFront` backend in
`FrontLensUITests`. What only a device shows:

- the cameras each device reports at the front, their `displayVideoZoomFactorMultiplier` and
  photo sizes (the iPad Air (5th generation): 'Front Camera' 1.0 and 3088 × 2316 at most, 'Front
  Ultra Wide Camera' 0.5 and 4032 × 3024; front lens probe, 2026-12-09);
- one photo with each front lens at its largest size, compared by `FocalLengthIn35mmFilm`,
  `FocalLength` and pixel size: the result for the iPad Air (5th generation) is below;
- Switch Camera, the 0.5× and 1× buttons and the VoiceOver names on the device.

**Result for the iPad Air (5th generation), 2026-12-11: 1× shows a smaller part of the same
camera's view, which the manual calls a crop of the wider front camera's picture.** The two-photo check was attempted on 2026-12-10 and could not start (the iPad was
locked); it ran on 2026-12-11 (the size of each photo, read in Photo Details):

| Front lens | `FocalLength` | `FocalLengthIn35mmFilm` | Default size | Largest size |
|---|---|---|---|---|
| 1× ('Front Camera') | 1.65 mm | 28 mm | 2016 × 1512 | 3088 × 2316 |
| 0.5× ('Front Ultra Wide Camera') | 1.65 mm | 19 mm | 2736 × 2052 | 4032 × 3024 |

The same focal length with a longer 35 mm equivalent at 1× means a smaller part of the view.
That it is the same camera rests on Apple's technical specifications, which list one front
camera (12 MP Ultra Wide); the metadata alone can't tell one sensor from two. At the largest
sizes 1× is 3088 / 4032 = 0.766 of 0.5×'s width, the value the plan expected (about 0.77;
docs/plans/notes-1.1/FL.md, "Crop check"). The fields of view give a smaller ratio: 0.69 from the
tangents of the half angles (63° and 83°), 0.68 from the 35 mm equivalents (19 / 28). That 1×
has a few more pixels across than its share of the 0.5× picture suggests the system scales the
crop up slightly; this is an inference, not measured further, and the manual doesn't say it. The manual's Two front cameras topic says 1× is a
crop of the wider front camera's picture, for this iPad only; other devices are not measured.
Largest-size photos needed the Photo Size capture fix of 1.1.0 (item 49 of the release bugs):
before it, a front lens at a size other than its default took no photo.

### Photo Size during a series on a device (item 51 of the 1.1.0 release bugs, done)

Unit-tested (`PhotoSizeWhileBusyTests`) and UI-tested on the Simulator
(`PhotoSizeWhileBusyUITests`). **Passed on a device:** the maintainer's check on an iPad Air (5th
generation) at `int-1.1.0` `427a9a3d`, 2026-12-12. The check: on the iPad Air (5th generation),
on a front lens at its default size: start a burst, a 10-second self-timer and, where the lens
offers one, a focus bracket, and during each open Settings › Photo Size. Expected: the sizes are dimmed with the
reason, every photo of the series is saved at the default size, and once it ends the sizes can be
changed and the next photo is taken at the new size.

### Device checks 14, 16 and 17 of the 1.1.0 plan: results

The maintainer's results of 2026-12-06, on the iPhone. Section 7 of the 1.1.0 plan
(`docs/plans/1.1.0.md`, on the `plan-1.1.0` branch) lists each check in full. Only what is
written here was checked; the store and site text claims no more (`docs/plans/notes-1.1/K.md`,
"The gating rule used").

| Check | Issue | Result |
|---|---|---|
| 14, the Lock Screen camera's settings notice | #134 | Passed on the iPhone |
| 16, what the app leaves behind | #135 | The container scan (below) found nothing the app left. Not done by hand: Spotlight, Siri Suggestions, the clipboard after each share route, a log capture read for paths and identifiers, and Handoff with a second device (`docs/SECURITY_AUDIT.md`, check 11) |
| 17, the privacy cover in the app switcher's snapshot | #136 | Passed on the iPhone. The iPad parts (Split View and Stage Manager) are not recorded |

### Sound for video on a device (issue #22, to be run)

Not run yet: every line is an open question or an assumption until it is (spikes VS7 and VD6 of the
1.3.0 plan). Use an iPhone with the app in Video and Sound on.

1. **The camera starts with sound.** The first change to Video asks for the microphone. The meter
   moves, with two bars for Stereo and one for Mono, and the picture has no frozen or black frames.
   Changing Photo and Video ten times leaves other apps' music able to play in Photo.
2. **What the default path applies.** Record a steady tone at two distances: whether the level is
   changed automatically, and whether the system applies voice processing in the audio session's
   `videoRecording` mode.
3. **The meter tells the truth.** Compare its peak with the recorded track's in an editor. Clap close
   to the microphone: "Clipped" shows, stays until the recording stops, and a tap clears it.
4. **Each microphone.** Built-in, USB-C, a wired headset and Bluetooth: each is listed by its name,
   records when it is chosen, and Automatic never uses the Bluetooth one. Unplug the one in use while
   recording: the video goes on or is saved, and the page says that it isn't connected.
5. **Opening Settings › Video › Microphone** lists a paired Bluetooth headset. Note any gap in the
   meter or the monitoring while it looks.
6. **Input Gain.** Where the slider shows, it changes the recorded level, also while recording, and
   Use the Microphone's Own Gain brings the first level back.
7. **Headphone Monitoring** with wired, USB-C and Bluetooth headphones (AirPods included): the delay
   heard, that the built-in microphone goes on recording, that the file is the same with monitoring on
   and off, and that nothing plays from the speaker when the headphones are unplugged.
8. **A call or Siri** during Video with sound: the meter and the recording work again afterwards.
9. **Haptics** at a recording's start and stop are felt with Sound on; note whether the microphone
   records them.
10. **Energy** in Video with Sound on, with and without monitoring.
11. **How the sound is stored:** "Uncompressed sound on a device", below.

### Microphone direction on a device (issue #22, partly run)

The app sets the built-in input's preferred data source. For stereo it also sets that source's stereo
polar pattern and, as a recording starts, the input orientation (Apple, "Capturing stereo audio from
built-in microphones"). With no direction chosen, stereo uses the back source for a rear camera and the
front source for the front camera.

**Measured** on an iPhone 16 Pro Max (iOS 27.3.1) on 2026-12-29, in HEVC 4K at 30, two seconds each, in a
quiet room, with the device in one position:

| Sound | Channels | Level (dBFS) | Left minus right (dBFS) |
| --- | --- | --- | --- |
| Before the change, Stereo chosen, any direction | 1 | | |
| Stereo, no direction, rear camera (source: back) | 2 | -42.7, -42.4 | -49.0 |
| Stereo, Front | 2 | -41.8, -41.9 | -47.3 |
| Stereo, Back | 2 | -43.0, -42.5 | -49.2 |
| Stereo, Bottom | 1 | -38.6 | |
| Mono | 1 | -39.0 | |
| Stereo, no direction, front camera (source: front) | 2 | -41.5, -41.6 | -47.6 |
| Stereo, iOS Sound Processing off | 1 | -54.4 | |

The first seven rows are with iOS Sound Processing on. Without the capture input's `multichannelAudioMode`
the video had two channels too, and it had two when the pattern was set two seconds after the microphone,
while the camera ran.

**Still to be run:** that left and right are the right way round, held upright and on each side, and
everything below that the table doesn't show. Use each test iPhone and iPad, in Video with Sound on.

1. **What is reported.** The directions each device lists under Settings › Video › Microphone, and which of
   them show Mono with the line under it. Note a data source that points another way: it isn't listed.
2. **The choice holds.** Play a steady sound in front of the device, then behind it. With Front, Back and
   Bottom the recorded level follows the side, in Stereo and in Mono, and the level meter shows the same
   before a recording starts. The setting still holds after a recording, a change of lens and format, a
   call, and Photo and back.
3. **Stereo.** For each direction with stereo, held upright and on each side: the file has two channels, and
   a voice at the left of the picture is heard at the left. Turned during a recording, both stay as they
   were at its start. If left and right are swapped on a side, `SoundSessionRules.stereoOrientation(rearAngle:)`
   is wrong for it.
4. **Automatic** records as before Direction was added, also right after another direction was used.
5. **Another microphone.** With a USB or Bluetooth microphone chosen, or in use under Automatic, the row is
   gone and the recording is that microphone's. Unplugged, the chosen direction is used again.
6. **While recording** Direction and Channels are dimmed. A preset brings a direction back; one the device
   doesn't have leaves the choice to iOS. The Lock Screen camera uses the direction.

### Uncompressed sound on a device (issue #22, to be run)

**Untested until this is run, and to be run before a release with Uncompressed Sound.** That the movie
output takes the requests for Linear PCM, Apple Lossless and a bit rate of AAC in every format without
raising an exception, what it then reports, and the name iOS gives the sound in the file are
assumptions. A video whose sound has a name or a box that isn't on `MovieAllowlist` (`lpcm`, `twos`,
`sowt`, `in24`, `in32`, `fl32`, `fl64`, `alac` and `mp4a` are) is **not saved**. Use an iPhone and `ffprobe -show_streams` (`codec_tag_string`,
`sample_rate`, `bits_per_raw_sample`, `channels`).

1. **On, in every format.** Ten seconds each in HEVC, HEVC with a LUT, with the unmodified video beside
   it, Apple Log and Apple Log 2 in each ProRes 422 codec, ProRes RAW HQ and ProRes RAW: the camera opens, each is saved, the
   sound is Linear PCM, and What's in This Video says so. Note each name, and any format in which the log
   says "no uncompressed sound in this format": there, Settings › Video and its search don't show the
   switch, also after changing to Photo, and the sound is what 2 records.
2. **Off,** the same formats: each is saved in Photos and plays with sound there. The sound is Apple
   Lossless (`alac`), or AAC; note which, and the bit rate of AAC (`bit_rate`). What's in This Video says
   the same.
3. **On, off and on again** without leaving Video, and with a change of format, lens and Stereo or Mono in
   between: each recording follows the switch.
4. **The microphone's own samples.** With the built-in microphones, a USB-C one, a wired headset and a
   Bluetooth one: the file's rate, depth and channels, beside the ones the microphone gives. Record the
   first video right after the camera opens, too, when a LUT is in use.
5. **The sound is whole.** Ten minutes with a clap at each end: no gaps or clicks, and in step with the
   picture. The file opens and plays with sound in Photos, QuickTime Player and DaVinci Resolve.
6. **The rest works with it:** a signed video, a video of a drive, a timecode,
   the Lock Screen camera, and that no more frames are dropped than with the switch off.

## Saving a video while the device locks (issue #22)

Not run yet (check VS4 of the 1.3.0 plan). On an iPhone with a passcode, with a timecode and Sign Each
File on, so that the save copies the file twice:

1. **Finish Saving While Locked on.** Record about a minute, stop, and lock the phone at once. Unlock
   it after a minute: the video is in Photos and signed. Repeat by locking while it records, which ends
   the recording. Then repeat with a recording too long to be saved in the time iOS gives, and note what
   the camera says and what is in Photos after unlocking.
2. **Off.** The same: note whether the video is saved, saved after unlocking, or lost, and that the
   camera says so.
3. In both, the container scan after the next launch shows nothing left behind.

### External drives (issue #251, to be run)

Not run yet: every line is an open question or an assumption until it is (checks VS4, VS6 and VD3 of
the 1.3.0 plan). Use an iPhone that supports recording to drives, a fast USB-C drive and a slow one.

1. **Who has it.** Note `AVExternalStorageDeviceDiscoverySession.isSupported` for each iPhone and iPad:
   Save To shows only where it is true.
2. **Access.** Opening Settings › Video › Save To asks for nothing. "Record to a Drive…" shows iOS's
   prompt once; note its words. Declined, the page says so, and Open Settings leads to the switch.
   Changing the switch there: note whether iOS closes the app, and that the page is right afterwards.
3. **A recording.** In each format, a recording to the drive opens on a Mac and isn't in Photos,
   and `exiftool` lists only what the switches allow.
4. **The name.** With Clip Names on, the file is `<scene>_T<take>.mov` in the folder iOS chose. If iOS
   refuses to rename it, the camera says that it has another name; note whether it refuses. With Clip
   Names off, the name is the date, or a random one while the date is off. With camera A and reel 1 the
   name starts with `A001_`; with no camera there is no reel in it.
   **A good take.** After such a recording, Mark Good Take adds `_G` before `.mov`, right away and also
   after several minutes. Note whether iOS lets the app rename the file again after its access ended: it
   isn't documented, and the app starts the access once more. With Sign Each File on, the signature is
   still valid afterwards (the name isn't part of what is signed: an assumption to check with
   `c2patool`). With a LUT and Also Save Unmodified on, both files get `_G`. With the drive pulled out
   first, the camera says that it isn't connected, and connected again a second tap works.
5. **The copies.** With a timecode, and with Sign Each File on, the drive holds one file afterwards,
   and every write went to the drive, not to the device.
6. **Pulled out** while recording, while stopping and while signing: the recording stops, the camera
   says that the drive was removed, the app goes on working, and what is left on the drive is noted:
   whether the file plays, up to where, and whether more than one file is left.
7. **Connected again.** The same drive is found again by its identifier, also after a restart, and by
   another USB port or cable. Two drives of the same kind are told apart.
   **Unplugged between recordings** (the maintainer's decision of 2026-12-29): the format line says
   "Saving to Photos", both Save To rows in Settings say "Photos · No drive", and a recording is saved
   to Photos. With ProRes RAW chosen, the line names the format used instead. Plugged in again, the
   line names the drive and the chosen format, and the next recording is on the drive. Note how long
   after unplugging a press of record still says "Nothing Recorded".
8. **Full.** The recording stops, and the camera says that the drive is full; what was recorded plays.
   Note whether there is room left for the copy that removes details.
9. **A slow drive.** Whether iOS marks it, what the page then says, and what a 4K ProRes recording to
   it does.
   **The cable.** Note the cable of every drive check, and use the drive's own or one made for fast
   data. A USB 2 cable carries at most 480 Mbit/s (60 MB/s), under the 884 Mbit/s (about 110 MB/s) of
   4K ProRes 422 HQ at 29.97 fps (Apple ProRes White Paper). On 2026-12-28 a fast SSD on another
   device's USB-C cable lost 16 frames of a 6-second 4K ProRes 422 HQ recording and took 78 seconds to
   save; iOS logged that frames were dropped because the writer's queue was full. The cable is the
   suspected cause, not a proven one: repeat the recording with the drive's own cable.
10. **File systems.** exFAT, APFS and a write-protected drive: each is listed or not, and what a
    recording does.
    **Why a drive isn't recommended.** On iOS 27, with a drive of another file system, an encrypted
    one and a slow one (or a slow cable): which of `reasonsNotRecommendedForCaptureUse` iOS gives, and
    that Save To shows that reason's line under the drive's name, for photos and for videos. On iOS 26
    the line names no reason. Whether a slow cable makes iOS report a slow drive isn't documented.
11. **Leaving the app, a call and the lock button** while recording to a drive.
12. **What needs the drive.** Which formats the camera offers only with a drive (ProRes RAW, open
    gate, 4K at 120): `VideoCatalog` marks them from published specifications.

### Photos on an external drive (issue #251, partly run)

On 2026-12-28 the maintainer saved photos to a USB-C drive from an iPhone 18 Pro with a test build of
1.3.0. The files weren't looked at, so every line below stays an open question or an assumption until it
is run. Use the iPhone and the drives of "External drives" above.

1. **A photo.** With RAW, HEIF and JPEG on, one photo puts three files with one name on the drive and
   nothing in Photos. Each opens on a Mac, and `exiftool` lists only what the switches allow. With Sign
   Each File on, each signature is valid.
2. **The name.** The files have the app's name, not iOS's (`IMG_0001`), so iOS lets the app rename them.
   If it refuses, note the names, and whether the files of one photo still share one.
3. **The drive's own times.** With Date and Time Taken off, note the creation and modification times the
   drive shows for the files, on exFAT and APFS.
4. **Speed.** How long What's in This Photo says "Writing to the Drive" took, on the fast and the slow
   drive, and whether a burst and a bracket keep up.
5. **Pulled out** before a photo and while one is being written: the photo is in Photos, the camera says
   "Saving to Photos", and what is left on the drive is noted. Connected again, the next photo is on the
   drive and the warning is gone.
6. **Full.** The photo is in Photos, the camera says that it didn't fit, and none of its files is left on
   the drive. "Drive Almost Full" shows before that.
7. **Access.** Turned off for the app in the Settings app: the camera says so, and photos go to Photos.
8. **The Lock Screen camera** saves to Photos while a drive is chosen and connected.
9. **Leaving the app** and locking the iPhone right after a photo: the photo is on the drive or in
   Photos, whole.

### Waveform and vectorscope on a device (issue #417, to be run)

Not run yet. The thirteen checks are in `docs/design/waveform.md`, section 9: levels against the
histogram and false color, the Log signal, switching while recording, the rate, legibility, room
with every aid on, ProRes RAW, energy, the front camera's sides, that every format's frames have a
color plane and name their color standard, color against a chart, the cost of reading color, and
the detail of the RGB graphs and the vectorscope. The second sentences under the Waveform and
Vectorscope switches rest on check 3 of the next section, as the Histogram's does.

### Live aids in Video on a device (issue #22, to be run)

Not run yet: every line is an open question or an assumption until it is (spikes VS1 and VS5 of the
1.3.0 plan). Run it in each format the iPhone offers.

1. **Both outputs run together.** The movie output and the live frames work at the same time in every
   format, size and frame rate, and the size asked for raises no exception.
2. **A switch doesn't end a recording.** While recording, turn the histogram, zebras, focus peaking,
   the readout and Hide Controls on and off ten times. The recording goes on, and the file has no
   missing or repeated frames.
3. **The pixel format.** Which format the frames have in Apple Log and Apple Log 2, and that they hold
   the Log signal: the histogram doesn't change with Normal Contrast LUT, and a gray card matches the
   recorded file's value in an editor.
   The sentence under the Histogram switch, "For Apple Log video, it shows the Log signal as
   recorded.", rests on this check, and so does the last sentence of the note under the live aids. If it
   fails, both change and go back to the maintainer.
4. **Clipping in Log.** Point the camera at a clipped light. The thresholds are 3 and 252 of 255, and
   a Log curve may clip below full code: if the graph stops short of them, "Highlights clipped" never
   shows, and the thresholds or the words must change for Log.
5. **ProRes RAW's white balance.** Apple asks for a locked white balance while ProRes RAW is recorded
   (`WhiteBalanceHold`). The camera follows the light for one second and then holds it: note whether
   one second is enough after opening Video, after a lens switch and in dim light, that the control
   shows a lock, that Auto measures again, and that a recording started within the second is accepted.
   With Lens Correction Instructions on, list the file's tags: the name of the item that holds the
   lens data must be in `MovieAllowlist`, or the video is refused.
6. **ProRes RAW's live frames.** Whether the live frames have a brightness plane. If they don't, the histogram shows
   nothing. The caption is "Preview" until this is known (decision V19).
7. **The readout** shows the angle for the shutter in use, and its timecode matches the file's at the
   start and at the end.
8. **Focus and exposure** change in the recording no faster with the histogram on than off.
9. **The aids lie on the picture.** With a 16:9 format, held upright and on its side, on iPhone and
   iPad: the grid's outer edges, false color, zebras and focus peaking end where the video's picture
   does, and mark the things they cover.
10. **Frame guides.** Each guide, held upright and on its side, on iPhone and iPad: its shape is right
   in the finished video, and turning the device while recording doesn't change which part of the
   video it marks. The shade is dark enough to see and light enough to see through. Safe Area's box shows over a
   dark and a bright scene and in Night Mode, is in the middle of the guide, or of the picture without
   one, and is in no recorded video.
10. **False color in Log.** A gray card exposed as the camera meters is "Middle gray" in Apple Log and
    Apple Log 2, and a covered lens is "Shadows clipped". Note whether "Near clipping" and "Highlights
    clipped" ever show on a clipped light; if the signal stops below 233 or 252 of 255, their bounds
    must change.
11. **Energy** in Video with every aid off (the output attached, its connection off) and with the
   histogram on.

### Focus peaking's color and strength on a device (to be run)

Not run yet. The strengths were chosen on fixed pictures in unit tests.

1. **The strengths.** With focus set by hand on a detailed subject, in good light and in dim light:
   Low marks fewer edges than Medium, High more, and at High an even wall in dim light shows no marks
   from the preview's grain.
2. **The colors.** Each of the five can be told from the others and seen on a dark and on a bright
   scene, except white on bright parts, which Help says. In Night Mode the marks are red and visible
   with every color.
3. **Both modes.** A color and a strength chosen in Photo are used in Video, on the Lock Screen camera
   and while setting the ends of a focus bracket.

### Which way a video lies on a device (issue #22, to be run)

Not run yet. The rule (the maintainer, 2026-12-27): the bottom of a video is the bottom of the device as
it is held when the recording starts, and nothing is cropped. By reading of the code, the movie output
gets the rotation coordinator's capture angle as the recording starts, which it writes as the track's
matrix without turning a pixel
(<https://developer.apple.com/documentation/avfoundation/avcaptureconnection/videorotationangle>), and a
video the app writes itself gets the same angle, less what its connection already applied, as its
transform (`FrameTurn`). Only a device shows that each file opens the right way up.

1. **Every way of holding it.** Record a few seconds upright, on each side and upside down, with the
   rear and the front camera, and open each video in Photos and in one video editor on a Mac: the scene
   is the right way up, upright recordings are higher than wide, and the others are wide. A front video
   isn't mirrored. The front camera of an iPhone 17 or later reports other angles than the rear one
   (<https://developer.apple.com/forums/thread/813548>), so it is the case most likely to fail.
2. **Every kind of file.** The same four ways in HEVC · Processed, Apple Log in ProRes 422 HQ,
   ProRes RAW on a drive, a time-lapse, slow motion, and a video with a LUT
   with Also Save Unmodified on. For ProRes RAW note whether the file is turned at all: Apple's page
   says a connection doesn't rotate ProRes RAW buffers, and whether the movie output still writes the
   matrix isn't known.
3. **Turning while recording.** Start on its side, turn upright and stop: the whole video is wide, and
   the second part plays on its side. That is the file's one orientation, not a fault.
4. **Lying flat.** Point the camera straight down at a table, and straight up, after holding the device
   upright and after holding it on its side: note which way each video lies, and whether it is the way
   the device was last held. That the rotation coordinator keeps its last angle while the device lies
   flat is an assumption; Apple's documentation doesn't say.
5. **The screen against the file.** The camera's icons and texts turn with `UIDevice`'s orientation
   (`DeviceOrientation`), the file with the rotation coordinator's angle: two sources. Note every case
   where the icons stand one way and the video lies another: with the device flat, right after opening
   the app while it lies flat, and upside down (there the icons stay upright and the video is expected
   turned half a turn, the right way up).
6. **The whole frame.** In each case the camera shows the whole recorded picture: compare the edges of
   the viewfinder with the edges of the video, with Stabilization off and on.
7. **iPad and a foldable iPhone,** closed and open, in each orientation of the window: as 1.
8. **Started from the Apple Watch and from Siri,** upright and on its side: as 1.

### Frame Rate on the Format page, and the largest size (issue #22, to be run)

Written without a compiler for Apple's platforms. The rule is unit tested in the package
(`LargestSizeTests`) and the rows in the app (`VideoSettingsRowsTests`, `VideoPillTests`,
`AppConfigurationTests`); none of them has run yet. On an iPhone, in Video:

1. Settings › Video › Format lists the formats, then Frame Rate. All Video Settings has neither
   Frame Rate nor Resolution. A search for "fps" or "4K" finds Frame Rate, "Video › Format", and
   opens the page at that row.
2. A tap on the camera's format line opens that page; a frame rate chosen there shows on the line.
3. For each format of each lens, at each frame rate listed: the line names the largest size the
   camera has for it (compare with `AVCaptureDevice.formats`, device check VS1), and the file has
   that size. Note which rates open gate has, and whether a rate is listed that a recording
   then refuses.
4. With Stabilization at a level: the size is the largest that has the level at that rate, and the
   line says "Stabilized" with the level. Note whether open gate has any level.
5. ProRes without a drive records the largest size the device's own storage takes; with a drive
   connected, the larger one.
6. A preset or settings saved by an earlier build with 1080p records the largest size.
7. Time-lapse on: Frame Rate is dimmed with its note, and the file has the largest size of the
   playback rate.

The Dynamic Type measurement of the Video page (`testVideoSettingsTextsGrowAtEveryTextSize`) no
longer has the Resolution and Frame Rate rows; `testVideoFrameRateTextsGrowAtEveryTextSize` measures
the Format page's Frame Rate row, `testVideoFormatNotesGrowAtEveryTextSize` the notes under its formats,
and `testVideoFormatPageAtTheLargestTextSize` audits that page at the largest text size.
`testRecordRunRowsGrowAtEveryTextSize` measures Record Run's explanation, "Next video starts at", its
timecode, Reset Record Run and the next heading on the Video page with Record Run chosen.

### Video's values beside the sound meter, held sideways (issue #425, to be run)

The row's layout is unit tested (`SidewaysVideoRowTests`). Points 2 and 7 are replaced for a video wider
than a photo by "A wide video as wide as the screen" below: it has no bars. On an iPhone, in Video, held
sideways both ways round:

1. With an open gate video, the size, the frame rate and the time left are on one line in a pill beside
   the sound meter, along the picture's lower edge, level with the meter. Nothing is between the lens
   buttons and the record button.
2. With a 16:9 video, the meter and the line are in the bar below the picture, and don't cover it at the
   default text size.
3. With Record Sound off, the line is beside "No sound".
4. The longest case: record to a drive with a frame guide and Stabilization at its highest
   level. The line wraps beside the meter, no value is cut, and the row grows upwards.
   The same at the largest text size below the accessibility sizes, also on a small iPhone.
5. A tap on the line before a recording opens Format. While recording, a tap there focuses. VoiceOver
   reads the whole line.
6. Clip the sound: "Clipped" shows, the meter keeps its place, and the line moves aside. A tap on the
   meter clears it.
7. Turning the iPhone moves neither the picture nor the shutter. Upright, the line is under the lens row.
8. With another frame rate or Stabilization than the defaults, no pill names them.
9. With Manual Controls on, their row is the lowest, with the meter and the line above it
   (`testTheManualRowIsTheLowestOverlay`, which also checks Photo's drive strip and Video's format line
   where they are on the picture of an iPad or an iPhone Duo).

### A wide video as wide as the screen (issue #439)

The picture's size and what lies on its end are unit tested (`VideoPictureFrameTests`), and that the
camera lays the picture, the status and the lens row out that way is UI tested
(`testAWideVideoIsAsWideAsTheScreen`); both pass in the iOS 27.2 Simulator. The sizes were measured there
too, not on a device. On an iPhone, in Video with a 16:9 format:

1. Upright, the picture starts at the top of the camera, under the clock, and is as wide as the screen. On
   an iPhone with a Home button it is narrower, about seven eighths of the width, with an even margin on
   both sides.
2. The format and the pills are on the picture's top. Upright, the sound meter with the size, the frame
   rate and the time left is under them; held sideways it is at the picture's lower edge as held, under
   the manual readouts, and stops before the lens row. Each has its backing and reads over a bright scene and a dark one.
   With open gate, upright, the picture is above the lens row with as much black to the lens buttons as above the format, and the format is above it where the space
   holds it with 8 points free. Held sideways the picture, the lens buttons and the shutter stay where they
   are upright, in Photo too (`testNothingMovesWhenTheIPhoneIsTurned`). Nothing changes place when a
   recording starts or when the iPhone is turned during one.
3. The lens row and, with Manual Controls on, the readouts lie on the picture's end, each control on its
   own backing, with the picture showing between them. The shutter, Last Photo and Q are never on the
   picture: their row is under it, about midway between the picture's end and the Home indicator, and
   nothing of it is cut off by the screen's edge or covered by the indicator. On iPhones narrower than
   440 points the record button is smaller than Photo's shutter, 45 points across at the least, and its
   ring, its disc and the stop square keep their proportions; VoiceOver's and Voice Control's frames
   are the smaller button's.
4. Every control takes its tap; a tap between two controls focuses.
5. Held sideways both ways round, the picture keeps its place and size, the texts turn upright, and
   nothing lies outside the picture except the shutter row.
6. Start a recording: the clock joins the format; nothing moves.
7. Q opens over the lens row and doesn't cover the shutter; closed, the lens row is back.
8. Clean view leaves only what stays there, and the picture keeps its size.
9. Change to open gate: the picture stays as wide as the screen and gets shorter, ending above the lens
   row; the format, the meter, the line and every row keep their places. Change to Photo and back: the
   picture takes the 4:3 area, with the status above it.
   Each change is one step: the picture takes its new shape once, as the camera restarts, and no text or
   row shows in one place and then another. From Photo, the picture is in the video's shape before the
   camera has started in Video. The same with the iPhone held sideways, and with Reduce Motion on.
10. Frame guides, the safe area, the grid and the level follow the picture's new frame; Lock Controls,
    the focus square and pinch work over the whole picture.
11. The record button takes a tap on every part of it, also its lowest points, which lie under the safe
    area on an iPhone with a Home indicator, in the app and in the Lock Screen camera. The camera's own
    view reaches the screen's lower edge for that (`reachingLowerEdge(wrap:)`), which is measured in the
    Simulator only. On an iPhone: the volume buttons and the Camera Control still take a photo and start
    and stop a recording; with the keyboard open, as while a preset is named, and with a sheet over the
    camera, the camera keeps its size and place; a swipe up from the lower edge still goes Home.
12. On an iPhone with a Home button (375 × 667): with a 16:9 video the picture has an even border at each
    side and the lens row's end buttons are inside it; with open gate the lens row is under the picture,
    not across its edge, over a smaller record button. In Photo held sideways, the format and the drive
    mode's name on the picture are level.
13. With VoiceOver, the order is the format, the pills, the meter, the line, the picture's aids, the lens
    row, the shutter row. At the largest text size below the accessibility sizes nothing is cut.

### Every ProRes codec on a device (issue #22, to be run)

Not run in full: every line is an open question or an assumption until it is. The app offers ProRes RAW HQ and
ProRes RAW, and ProRes 422 HQ, 422 and 422 LT in Apple Log 2, in Apple Log and as standard
video (not ProRes 422 Proxy, which the package records but the app leaves out; the maintainer's decision
of 2026-12-29), wherever a lens has the pixels for them, and finds out only when the camera is configured which
of them iOS writes (Apple, TN3104: the movie output's codecs depend on the camera's format). Run it on
each kind of iPhone that records ProRes (13 Pro or 14 Pro, 15 Pro or 16 Pro, 17 Pro or later), on a
128 GB model if there is one, and with and without a drive.

0. **Every format saves.** Record five seconds in each format the iPhone offers, with sound: each video is
   in Photos, and none ends with "Video Not Saved". An iPhone 16 Pro Max with an earlier test build refused
   two videos in Apple Log · ProRes. The likely cause, reproduced on a Mac with movies `AVAssetWriter`
   wrote (2026-12-28): the read-back didn't know the `logs` box that names the curve. With the fix, a test
   build saves Apple Log · ProRes on an iPhone (the maintainer, 2026-12-28); whether that was tried both
   with and without sound isn't recorded. Which boxes ProRes RAW has isn't known yet.
1. **What iOS lists.** For each lens, picture (RAW, Apple Log 2, Apple Log, standard), size and frame
   rate: the movie output's `availableVideoCodecTypes` and the frames' `availableVideoCodecTypesForAssetWriter`.
   Note whether the list changes with the size, the rate or the color space. The app keeps one finding
   for each lens, picture and kind of pixels (`VideoCatalog.unwrittenFormats`), which is right only if it
   doesn't. On an iPhone 16 Pro Max (iOS 27.3.1, 2026-12-29) a 4:2:2 format lists the four ProRes 422 codecs
   and no HEVC, and the 8-bit 4:2:0 format lists no ProRes. An earlier test build took HEVC above 30 frames a
   second from 4:2:2, so the camera didn't start, and stopped offering standard ProRes once HEVC had run.
   **HEVC at every rate:** choose each frame rate on each lens; the camera is ready at every one offered,
   and standard ProRes is still in the list afterwards.
2. **A format iOS doesn't list.** Choose one in Settings › Video › Format. The camera must start in the
   nearest format, the format line must name that one, and the format must be gone from the list. No
   error may show.
3. **Each format records.** Ten seconds in every format left in the list: the file is saved, its codec is
   the one named (`ffprobe`: `apch`, `apcn`, `apcs`, `apco`, `aprh`, `aprn`, `hvc1`), and the encoder's name is
   on the list (`MovieAllowlist.compressorNames`). An unlisted name means the video is **not saved**.
4. **Sizes.** Each file's bytes a minute against the line under its format in Settings, which is Apple's
   target rate: about 6.6 GB a minute for ProRes 422 HQ in 4K at 30 fps, 4.4 GB for 422 and 3.1 GB for 422
   LT. ProRes RAW HQ and ProRes RAW have no published rate; the app takes
   ProRes 4444's and ProRes 422 HQ's.
5. **Inside the device.** Which sizes and rates each codec records without a drive. The app assumes one
   rule for the four ProRes 422 codecs (4K up to 30 fps, 1080p at every rate, open gate on a drive only)
   and a drive for both ProRes RAW codecs. On a 128 GB iPhone: 1080p up to 30 fps only (Apple, TN3104),
   read from the volume's size, and on a 256 GB iPad the same (Apple's iPad Pro technical
   specifications; an assumption for what iOS refuses there, no iPad Pro was tried); a 4K ProRes format must be dimmed there with "Connect an external
   drive".
6. **The first format.** Before any choice: ProRes 422 HQ in Apple Log 2 where the lens has it, else in
   Apple Log, else as standard video, else HEVC; ProRes RAW HQ with a drive that takes it. The largest
   size wins (the maintainer's decision of 2026-12-28): where ProRes inside the device is smaller than
   HEVC (a 128 GB model; 60 fps on any model), the first format is HEVC in 4K, and ProRes 422 HQ again
   once a drive is in use. Open gate counts as 4K (the maintainer's decision of 2026-12-29): build 32
   started an iPhone 18 Pro in HEVC in open gate, and the next build must start it in ProRes 422 HQ in
   4K at 30 fps, with HEVC, once chosen, still in open gate. Apple Log 2 takes no photo
   while recording.
7. **A LUT in ProRes.** Standard video in each ProRes 422 codec with a 65-point LUT, as in "A LUT in a
   video on a device": the app encodes the drawn frames in that codec itself. No frame may be missing in
   4K at 30 fps; a size and rate that loses frames isn't offered with a LUT.
8. **Held sideways.** The longest names, "Apple Log 2 · ProRes 422 HQ" and "ProRes 422 HQ ·
   Processed", in the format status at the top, upright and sideways, at the default and the largest
   text size: nothing is cut off.
9. **Standard video in ProRes inside a newer iPhone.** Apple's Camera records ProRes inside an iPhone
   16 Pro and later in HDR or Log only, and in SDR too on a 13 Pro to 15 Pro (Apple, "About Apple
   ProRes on iPhone", https://support.apple.com/109041). Whether iOS holds other apps to that isn't
   documented. On a 16 Pro or later, record standard video in each ProRes 422 codec to the device and
   to a drive: note whether the camera starts, whether iOS lists the codecs, and that the file is
   standard video and not HDR.
10. **Live frames beside ProRes 422 on an older iPhone.** A developer reports that a movie file output
    and a video data output fail together once the camera is in ProRes 422, on an iPhone 14 Pro with
    iOS 26.0, with no answer from Apple (https://developer.apple.com/forums/thread/807734). The app
    uses both for the histogram and a LUT's preview. On a 13 Pro, 14 Pro or 15 Pro, start Video in a
    ProRes 422 format with the histogram on and record: an unproven risk until it is tried.
11. **Little free space.** Apple asks for at least 10 percent of the device's storage free for ProRes
    (the same page). With less, record ProRes to the device and note what iOS does. The app has no
    rule for it.
12. **On an iPad.** Nothing about ProRes was tried on an iPad. Apple lists ProRes recording for iPad
    Pro only, "up to 4K at 30 fps (1080p at 30 fps for 256GB storage)" on the M5 model
    (https://www.apple.com/ipad-pro/specs), and HEVC and H.264 only for iPad Air.
    - On an iPad Air or iPad: Settings › Video › Format lists no ProRes format.
    - On an iPad Pro: which formats the camera reports (ProRes 422, Apple Log, ProRes RAW), and each
      records and is saved.
    - On a 256 GB iPad Pro: whether 4K ProRes records to the device. The app's rule for small storage
      is the iPhone's (under 200 GB, `VideoCatalog.smallStorageBytes`), so it offers 4K there; if iOS
      refuses, the rule needs the iPad's size.
    - Whether ProRes in 1080p at 60 fps records to an iPad Pro: Apple lists it for iPhone only.
    - `AVExternalStorageDeviceDiscoverySession.isSupported` on each iPad, and with it whether Save To
      shows. A 10th generation iPad reported `false`
      (https://developer.apple.com/forums/thread/775194).
    - Whether an iPad has Pro Video Storage in iPadOS Settings, and whether ProRes records without it.

**Found on an iPhone 18 Pro, 2026-12-29** (a test build, 4K at 30 fps, a USB drive on a cable that is
probably slow):

- **ProRes RAW HQ and ProRes RAW didn't start the camera:** "The camera couldn't start". A diagnostic build
  found why: the live frames were asked for at 2112 × 1512, and iOS scales none of the RAW format's 4224 ×
  3024 (error -11800, `scalingNeeded`). Without the live frames, or with them at full size, the
  camera ran. The app now asks for iOS's preview size in RAW, and leaves the frames out when the camera
  doesn't run beside them (`LiveVideoDelivery`). To check: the camera starts in both formats; whether the
  histogram and the color table get frames; whether focus changes too fast in the video, which Apple
  names as an effect of the preview size; and that a RAW file is recorded and saved. While the camera had no picture its exposure read 0, and the buttons showed "ISO 0", "1/NaN" and
  "f/0". Such values are no reading now (`ExposureReading.isMeasured`), so the buttons show none.
- **Apple Log · ProRes 422 HQ records,** but iOS estimated about 15 MB/s to the drive, where the format
  needs about 110 MB/s, and dropped frames ("Dropped frames on a device").
- **ProRes to the iPhone itself ended the app.** Without Pro Video Storage set up, `startRecording` raises
  "Capturing ProRes on this device requires Pro Video Storage". See "Pro Video Storage on a device".
- **After Stop** iOS needed 29 seconds to empty its queue to the drive, and the app 48 more to check the
  file and write its copy: 78 seconds for a 7 second video. The app takes no new recording in that time, and
  only the small line "Saving video…" said so. The shutter now shows a spinner in its ring until the
  video is saved. To check: it shows at once after Stop, in every theme and in Night Mode, and VoiceOver
  reads the button as "Saving video…".
  Since 2026-12-30 the spinner is the only sign, by the maintainer's decision: the lines "Saving video…" and
  "Signing video…" are gone, and VoiceOver reads the button as "Signing video…" with the part done while
  the video is signed.

### Standard video's formats and HEVC's data rate on a device (issue #22, to be run)

Not run yet: every line is an open question or an assumption until it is (spikes VS1 and VS5 of the
1.3.0 plan). Run it on an iPhone with 10-bit formats (iPhone 12 or later) and on an older one.

1. **The formats offered.** For each camera, the pixel formats with their color spaces, and whether any
   10-bit one has sRGB or P3. HEVC · Processed must be offered on every lens, in 8 bits where there is no
   other, and must not record HDR.
2. **The data rate.** For each HEVC format, size and frame rate: iOS's own rate, whether
   `supportedOutputSettingsKeys` lists `AVVideoCompressionPropertiesKey`, and the rate of a two-minute
   recording of a detailed scene against 100, 150 and 200 Mbit/s in 4K. No frame may be missing.
3. **Heat and battery** over ten minutes of 4K at 60 fps, against iOS's own rate.
4. **The size in Help,** about 750 MB a minute in 4K at 30 fps, against a real file.

### Aperture in photos and video on a device (issue #22, partly run)

Run once on 2026-12-28, on an iPhone 18 Pro with a test build of 1.3.0, by a UI test that read the
app's own readouts, and the files. Confirmed: the dial offers four stops; on Auto the shutter and ISO
make up the light each stop loses, in Photo and in HEVC video; each photo and video file names the stop
set; in Photo, Aperture Priority keeps the stop while exposure compensation changes the shutter and ISO;
the stop can be changed during an HEVC recording, which goes on. A video's file names one aperture, the
one at its start. Still open: depth of field in the pictures, which only a person can judge; Apple Log
and ProRes; Aperture Priority in Video; missing frames; ISO and the shutter both set (point 7); and what
each format reports (point 1). Until it is run, each of those is an assumption. Run it on an iPhone 18 Pro
with iOS 27, on the main camera, with Manual Controls on. The rules are covered by
`VideoPlanTests`, `VideoReadingsTests` and `VideoCatalogTests`.

1. **What each format reports.** For the photo format and every video format, size and frame rate:
   `minLensAperture`, `maxLensAperture`, `recommendedLensApertureStops`, and which of the shutter, ISO
   and aperture priority modes `supportsExposureModeCustom(lensAperture:duration:iso:)` allows. Note any
   video format that differs from the photo format, and any without a priority mode.
   Note how many stops the lens recommends: up to five the aperture dial shows them as segments, with
   more as a slider (`AperturePicker.mostStops`). Look at the dial with that number, also at the
   largest text size.
2. **Photos.** Each stop, with ISO and the shutter on Auto and then set: the picture's depth of field
   changes, the meter stays near 0 on Auto, and the DNG's `FNumber` (with Exposure Settings on) is the
   stop set.
3. **Video.** Each stop in HEVC, each Apple Log format and ProRes RAW, before and during a recording:
   the change shows in the file, no frame is missing, and the recording goes on.
4. **From photos to video and back.** Each mode keeps its own stop, on Auto until one is set there, and
   the dial says the value in use.
5. **The other lenses** say the aperture is fixed, in both modes, and Exposure Mode in Manual Tools has
   no Aperture Priority there.
6. **Aperture Priority** in Manual Tools, in Photo and in Video: the aperture stays at the stop set, the
   camera adjusts ISO and the shutter as the light changes, and the meter stays near 0. Exposure
   compensation makes the picture brighter and darker.
7. **ISO and the shutter set, the aperture on Auto:** the app asks iOS to hold the aperture where it is,
   the aperture shows a lock, and VoiceOver says "Held", in Photo and in Video. Whether the aperture moves with the light, and whether iOS would let auto exposure drive the aperture alone.

### The flicker hint on a device (issue #22, to be run)

Not run yet: every line is an open question until it is. The rules are covered by `LightFlickerTests`,
`FlickerHintTests` and `VideoSettingsRowsTests`; the camera's report exists only on a device with
iOS 27 (`AVCaptureDevice.activeExposureSignals`). Use a light that is known to flicker, such as a
fluorescent tube or an LED lamp without a smoothing driver.

1. **Which cameras report it.** Flicker Hint is in Settings › Video on each iPhone and iPad tried, and
   the hint comes with each lens. Note the ones without it. The app leaves `enabledExposureSignals` to
   iOS (`automaticallyEnablesExposureSignals`); that a flicker iOS hasn't enabled is still reported is an
   assumption. If the switch is there but the hint never comes, check that first.
2. **With the shutter set by hand,** at 1/250: the camera still reports flicker. Then on Auto.
3. **In every format:** HEVC, each Apple Log format and ProRes RAW, and at 24, 60, 120 and 240 fps.
4. **How steady the report is.** The hint doesn't come and go while the light and the shutter stay as
   they are, and doesn't show in daylight.
5. **The words are right.** At 1/250 the recording shows bands; at the speeds the hint names, one of
   them shows none. Compare 1/50 with 1/60 to tell the power's frequency.
6. **The 5% limit** (`LightFlicker.visibleRipple`, a choice, not a measured value): at 1/48 under 50 Hz
   light no bands are seen.
7. **Closing it.** After Dismiss it stays away for an hour, through lens and mode changes.
8. **While recording:** a hint that shows when the recording starts stays, and isn't in the file.

### The too bright hint on a device (issue #22, to be run)

Not run yet: every line is an open question until it is. The rules are covered by `TooBrightTests`,
`TooBrightHintTests` and `VideoSettingsRowsTests`. Its numbers (1 EV over, for 2 seconds) are choices,
not measured values. Use daylight, Video at 30 fps, Manual Controls on and the shutter at 180°.

1. **When it comes.** Point at a sunlit scene with ISO on Auto: ISO goes to the format's lowest, the meter
   on the dial reads 1 EV or more over, and the hint shows about two seconds later. Then with ISO set by
   hand to its lowest. Note each lens and format: whether the reading reaches the lowest ISO the format
   reports.
2. **When it doesn't.** With the shutter on Auto, in shade, in a pan past a window, and with the picture
   made brighter with Exposure Compensation.
3. **Both cures work.** With an ND filter, and then with a faster shutter, the hint leaves.
4. **A lens with a variable aperture** (iPhone 18 Pro): with the aperture on Auto and ISO and the shutter
   not both set, the hint waits until the aperture is closed as far as it goes; held or set by hand, it
   doesn't wait.
5. **In Log.** Whether a Log video exposed over on purpose, by 1 EV or more, brings the hint too often.
6. **Closing it.** After Dismiss it stays away for an hour, through lens and mode changes. While recording it
   isn't in the file.

### Smoother manual controls on a device (issue #22, to be run)

Not run yet. In Video, record each of these and look at the file frame by frame:

1. **No jump.** With each of ISO, focus and white balance on Auto, open its dial and take it over with
   Manual (the switch, at large text sizes) or by choosing a mode in Manual Tools: brightness, focus and color
   don't change at that moment. Then the shutter with the ISO that a lens without shutter priority holds
   with it.
2. **The first step** after that goes to the next marked value, and back to Auto works.
3. **Finer focus.** Move the slider and tap Decrease and Increase from 0 to 100: the number changes by one
   each time, and VoiceOver reads the word and the number ("Near 32", "Middle 34" two steps later). The
   controls keep their widths, in one row that slides where not all fit. ISO and focus have their small
   names, "ISO" and "Focus"; no control shows A or M. Set by hand, a control is filled and bold.
   Whether each of the 100 steps moves the lens is unknown; compare the position the camera reports.
4. **A value for each mode.** In Photo set 1/1000 s and ISO 100. In Video the shutter and ISO start on Auto;
   set 1/50 s. Back in Photo the shutter is 1/1000 s and ISO 100; in Video again it is 1/50 s and ISO is on Auto.
   Focus, white balance and exposure compensation are the same in both. Set All Controls to Auto and
   turning Manual Controls off clear both.
5. **A preset** saved then holds both, and one saved in 1.2 sets Photo's values and leaves Video on Auto.

### The manual controls, Overlay Opacity and clean view on an iPhone (issues #441, #442, #446, #447, to be run)

Not run yet. One sitting with an iPhone 16 Pro Max, outdoors in daylight, held upright. The rules are covered by
`ManualControlVisibilityTests`, `OverlayOpacityTests` and `CleanViewToolsTests`, the screens by
`ManualControlsShownUITests`, `OverlayContrastUITests` and `CleanViewToolsUITests`; whether the controls
are easy to read and use in the hand, only a person can judge. Note the build and the iOS version.
Start with Night Mode, Reduce Transparency and Increase Contrast off, Overlay Opacity at 90%, Manual
Controls on, and all four switches under "When controls are hidden" off. Use HEVC for the videos.

1. **The row, in Photo (#442).** Set ISO and the shutter by hand: both are filled and bold, and the rest
   stay plain. The aperture has a lock. Every value can be read at arm's length. Slide the row to white
   balance and back: Manual Tools stays at its end.
2. **The dial (#442).** Open ISO and hold the slider: the value shows large above the finger. Then
   touch and hold ISO in the row for half a second: a tap is felt, and ISO is on Auto.
3. **While recording (#442).** In Video, record for about 30 seconds. Change ISO, the shutter and focus
   with the dial, and put one back on Auto by touching and holding it. Each change shows in the picture,
   and the recording goes on.
4. **Readable outdoors (#446).** At 90%, point at a bright sky and then at deep shade, in Photo and while
   recording: every value, button and line of text over the picture can be read. Then set Settings ›
   Screen › Overlay Opacity to 40% and look again: more of the picture shows through. Note what is hard to
   read. Set it back to 90%.
5. **Hide a control (#441).** Set ISO by hand in Photo and in Video. In Settings › Camera › Manual Controls
   turn ISO off: it is gone from the row in both modes, and the brightness follows the light again. Turn it
   on: it is back, on Auto, in both modes.
6. **Clean view (#447).** Turn on the grid, the level and the histogram. In Q choose Hide Controls, in Photo
   and in Video: all three hide, and the shutter stays where it is. C brings the controls back.
7. **Keep tools (#447).** In All Photo Settings turn on Keep Scopes and Readout: in clean view the histogram
   stays in Photo, and still hides in Video. Then turn on Keep Guides and Exposure Aids in All Video
   Settings: in Video the grid and the level stay, also while recording, and in Photo they hide.

Afterward, turn the two switches off again. Steps 1 to 3 settle what #442 asks of a device, step 4 #446, and
step 5 #441. #447 asks for no device check; steps 6 and 7 are there because the same sitting covers it.

### Security checks on an iPhone (1.3.0, to be run)

1.2.0 was released without these checks on an iPhone, by the maintainer's decision of 2026-12-28; the
Simulator, the unit tests or an earlier build stood in for them. 1.3.0 runs them all before its
release, on photos and videos. The numbers are those of [`SECURITY_AUDIT.md`](SECURITY_AUDIT.md),
which has the commands. Use the build that is to be released, or the last test build with the same app
code, and record the build, the iPhone and the iOS version with each result.

**By hand, on the iPhone.** One session of about 15 minutes serves steps 1, 5, 6 and 7.

1. **App Privacy Report (check 8).** Turn on iOS Settings › Privacy & Security › App Privacy Report.
   Then take about 50 photos and five short videos: every lens, RAW, HEIF and JPEG, an HEVC, a Log and
   a LUT video, Sign Each File on and off, Location on and off, one photo and one video from the
   Lock Screen camera, one photo with Siri, an interval series, Help and the Honesty screen. Pass: the
   app's entry lists the camera, the microphone, photos and location, and no domain under network
   activity.
2. **Offline (check 8).** With Airplane Mode on and Wi-Fi off, take a signed photo in each format,
   record a signed video with sound, and open Help and the Honesty screen. Pass: everything works and
   is saved as it is online.
3. **Search and clipboard (check 11).** Search the Home Screen for "Photivra", for a photo's file name
   and for a video's; then paste in Notes. Pass: search finds the app or its Siri actions at most, and
   nothing of a photo or video; nothing from the app is pasted.
4. **Lists in iOS Settings (check 16).** Look at Privacy & Security › Camera, Photos, Location Services,
   Microphone, Local Network and Tracking. Pass: the app is in the first four only, Photos says that it
   may only add, and Location says While Using.

**From the Mac, with the iPhone connected and unlocked.** The person only uses the app.

5. **Packet capture (check 8).** During step 1's session, `rvictl` and `tcpdump` as in the audit plan
   (`sudo` asks for the Mac's password once), and a capture of the same length with the app closed to
   compare. Pass: no connection and no DNS lookup by the app.
6. **What is left on the iPhone (checks 11 and 12).** After the session, list every file in the app's
   container and its App Group. If iOS refuses this for a TestFlight build, repeat the session's
   captures with the development-signed Release build and list that one. Pass: only what check 11
   allows; no photo, video, temporary recording or thumbnail.
7. **Logs (check 13).** Stream the device's log for the app during photos, a recording, and one start
   with camera access refused. Pass: fixed sentences or `<private>`; no path, file name, place or text
   the person typed.
8. **Memory (check 15).** With the development-signed Release build, since Instruments can't attach to
   a distribution-signed one: 30 photos in each format, then three one-minute recordings, one with a
   LUT. Pass: memory returns to where it started, and nothing that holds image or video data leaks.

**Files, read on the Mac (checks 9 and 10).** The person takes them and sends them with AirDrop, All
Photos Data on. Take one of each kind with Sign Each File off and one with it on.

9. **Location on:** a photo as RAW, HEIF and JPEG, and a video. Pass: the location is there with the
   items `PRIVACY.md` lists and nothing more. With Location off, the same files hold none.
10. **Copyright Line filled in:** a photo as RAW, HEIF and JPEG, and a video. Pass: each holds the text
    exactly as typed, in the place `PRIVACY.md` lists. Emptied again, no file holds one.
11. **A mirrored selfie** (Mirror Front Camera on) as RAW, HEIF and JPEG, with text in the picture.
    Pass: only the orientation differs from an unmirrored one, and the picture looks as in the
    viewfinder.
12. **Every file above:** only tags or boxes on the allowlist for its switches; each signed file
    verifies, and stops verifying after one byte is changed in a copy.

Also open from 1.2.0's audit, without an iPhone: Xcode's privacy report of the archive (check 6).
CodeQL (check 18) is paused (issue #348).

### Optical Stabilization on a device (1.3.0, to be run)

Not run yet. From Apple's documentation: `AVCapturePhotoBracketSettings.isLensStabilizationEnabled`
asks the camera to hold the lens steady, only where the photo output's
`isLensStabilizationDuringBracketedCaptureSupported` is true, and `AVCapturePhoto.lensStabilizationStatus`
says whether it was active for the whole capture. The app takes a photo that asks as a manual exposure
bracket of one frame at the camera's current shutter and ISO (`PhotoSettingsFactory.stabilizedFrame`).
Everything below is an open question until it is run, on an iPhone with Settings › Camera › Optical
Stabilization on, hand-held, with the flash off:

1. **The row.** Settings › Photos › All Photo Settings has Optical Stabilization on a device where a lens reports
   stabilization, and not where none does. Note which lenses report it.
2. **The lens is steadied.** On each rear lens, take a RAW photo with a debugger attached and read
   `lensStabilizationStatus`: `.active` with the switch on where the lens reports it, `.off` with it
   off. Record `.outOfRange` and `.unavailable` where they come up.
3. **Sharpness.** At 1/8 s and 1/4 s (Manual Controls, a still subject with fine detail), take ten
   photos with the switch on and ten with it off, and compare them at 100%.
4. **The same exposure.** In full auto, with Exposure Compensation at 0 and at +1, a photo with the
   switch on is as bright as one with it off, and its file holds the same shutter and ISO as the
   readout showed.
5. **The delay.** A bracket takes no zero shutter lag. Note whether the photo is taken noticeably
   later with the switch on, and the speed of a burst and of Continuous shooting on and off.
6. **The file.** A RAW photo taken with the switch on passes the single-frame check, opens, and the
   on-device tag check finds the same tags as with the switch off.
7. **Where it isn't used.** With Flash on, the flash fires and the photo is taken as before.
8. **Brackets.** An exposure bracket and a focus bracket with the switch on save every frame; read
   the status of each frame as in step 2.
9. **The hint.** "Hold it steady or use a tripod." appears at a slower shutter with the switch on
   than with it off on a lens that reports stabilization, and at the same shutter on one that doesn't.
   The 2-stop allowance is still provisional (S1 to S5 of "Device feedback for 1.0.0").

### Camera Control on a device (1.3.0, to be run)

Not run yet. The Simulator has no Camera Control, so nothing of what the button shows or does has been
seen. From Apple's article "Enhancing your app experience with the Camera Control": a session with
`supportsControls` takes up to `maxControlsCount` controls, shows them after a light press only when it
has a controls delegate, and an `AVCaptureIndexPicker` reports the index picked on its action queue.
The app adds one index picker per setting turned on in Settings › Camera › Camera Control
(`SystemCaptureControls`); which pickers exist and what a pick does are unit-tested
(`CaptureControlsTests`). Everything below is an open question until it is run, on an iPhone with a
Camera Control:

1. **The row.** Settings › Camera has Camera Control after Pinch on an iPhone with the button, and
   not on an iPad or an iPhone without it. Every switch on the page is off after a first install. The
   page has Aperture only on an iPhone with a lens that can change its aperture, and Lens only with two
   or more rear lenses.
2. **Off changes nothing.** With every switch off, a light press shows nothing of the app's, and a full
   press takes a photo as before. Note what iOS itself shows, if anything.
3. **Exposure Compensation.** Turn it on. In Photo, in full auto, a light press shows a picker titled
   Exposure Compensation with its symbol; a slide changes the value in thirds of a stop, the picture and
   the pill on the screen follow, and the value is the one the on-screen control then shows. Record
   whether the title is cut short.
4. **Lens.** Turn it on. A light double press, then a slide, chooses Lens; the list has the rear lenses
   as their buttons name them (such as 0.5× and 1×); picking one switches the lens, and the lens buttons
   show it. On the front camera the Lens picker is gone. While a series or a recording keeps the lens,
   the picker is dimmed.
5. **Manual Controls.** Turn on ISO, Shutter and Aperture. With Manual Controls off, the button offers
   none of the three. With them on, each is offered (Aperture only on a lens with a variable aperture);
   a pick sets the value as the dial does, and the readout follows. Note how usable the long lists are
   (ISO has about 30 steps, the shutter about 55).
6. **In step with the screen.** Change the ISO with the dial on the screen, then press lightly: the
   picker starts at that value. Change exposure compensation on the button: the on-screen control shows
   it. Note whether setting a picker's value from the app makes the picker report a pick (the app
   ignores a pick of the value it already shows).
7. **How many.** With all five on, note how many pickers iOS offers (`maxControlsCount`) and which are
   left out.
8. **Video.** Repeat steps 3 to 6 in Video, before and during a recording. A full press starts and
   stops the recording. Note any dropped frame or pause of the viewfinder when the pickers change, such
   as when Manual Controls are turned on during a recording.
9. **The full press.** In every state above, a full press takes the photo or starts and stops the
   recording, also while a picker is open; a burst, the self-timer and a running series behave as
   before.
10. **Presets and the Lock Screen camera.** A preset saved with two switches on turns them on when
    applied. Open the camera from the Lock Screen: note whether the button shows the pickers there.
11. **Accessibility.** With VoiceOver on, note what iOS reads for a picker and its values. The Settings
    page is checked by `testCameraControlListsItsSettingsOffAndCountsThoseOn`.

### Lock Controls on a device (1.3.0, to be run)

Not run yet. The rules are covered by `ControlsLockTests` and `ControlsLockViewTests`, and touches in the
Simulator by `ControlsLockUITests`. The hold of one second and the two seconds of the hint are design
choices, not measured values. On an iPhone, with Settings › Camera › Lock Controls on:

1. **Touches.** Lock from Q in Photo and in Video, also during a recording. Tap, hold, pinch and swipe on
   the picture, the readouts, the lens row, the pills, Q and Last Photo, upright and sideways: nothing
   changes. Rest a palm on the screen for several seconds: note whether it unlocks.
2. **What still works.** The record button, the volume buttons, a full press of the Camera Control, the
   Apple Watch and Siri start and stop a recording, and the shutter takes a photo.
   **The light press.** With all settings of Settings › Camera › Camera Control on, lock, then press
   the Camera Control lightly and slide, in Photo, in Video and during a recording: exposure, lens and
   the other values don't change. Lock while a picker is open too. Note what iOS shows for the disabled
   pickers, and that a full press works from there. After unlocking, the light press works again.
3. **Unlocking.** A tap on the pill shows Hold to Unlock; holding it for a second unlocks with a haptic.
   Note whether the haptic is felt during a recording with sound, where iOS may silence it.
   Do the same at the largest text size, where the controls scroll: the pill has no Large Content Viewer
   there, because iOS shows it for the same held touch.
4. **The pill's place.** With REC, a long format name and several changed settings, upright and
   sideways, on the smallest and the largest iPhone: the pill is whole and covers nothing.
5. **Assistive technologies.** With VoiceOver, Voice Control, Switch Control and Full Keyboard Access in
   turn: Unlock Controls unlocks at once, and the other controls read as dimmed and can't be activated.
6. **Leaving.** Lock, go to the Home Screen and come back: the controls are unlocked. The same in the
   Lock Screen camera.

### Smooth autofocus on a device (1.3.0, to be run)

Not run yet: which lenses have it, how it looks and a change during use are known only from Apple's
documentation of `isSmoothAutoFocusEnabled`. The Simulator has no camera. On an iPhone, with
Manual Controls off:

1. On each lens, and on the front camera, note whether Settings › Video has Smooth Autofocus. The row shows where any
   lens has it.
2. In Video, record near and far subjects one after the other, once with Smooth Autofocus on and once
   off, in Apple Log and in HEVC. With it on, the change of focus takes longer, and with it off it is
   as fast as before.
3. In Photo, with Smooth Autofocus on, do the same on the camera: focus is as fast as in 1.2, also
   right after leaving Video.
4. In Video with the switch on, tap the picture: focus moves to the point, more slowly. Turn on Manual
   Controls: the Focus dial moves the lens as fast as before, and the pill is gone.
5. Switch lenses and modes, and lock and unlock the device, with the switch on: it still applies in Video.
6. In the Lock Screen camera, repeat step 2 once.

### Lock Exposure and White Balance on a device (issue #22, to be run)

Not run yet: every line is an open question or an assumption until it is. Run it on an iPhone with
iOS 27, in Video, with the switch on in Settings › Video and the Live Camera Readout shown. The rules
are covered by `RecordingLockTests`, `WhiteBalanceHoldTests` and `AVFoundationCaptureBackendTests`.

1. **It holds.** Record in full auto and turn from a window to a dark corner, then from daylight to a
   warm lamp: the shutter, ISO, white balance and gains in the readout don't change, and the file shows
   the same exposure and color throughout. With the switch off, both change.
2. **It lets go.** After the recording stops, and after one that fails, exposure and white balance
   follow the light again.
3. **The wait.** Press the record button as soon as the camera opens, right after a lens change, and
   right after turning from dark to light: the held exposure looks right. Note how long the wait is,
   and whether half a second (`TimingConfig`) is enough and isn't felt as a delay. With a steady camera
   the recording starts as fast as with the switch off.
4. **Exposure compensation** during a held recording in full auto brightens and darkens the video.
   Apple documents this for the locked mode; the app has not measured it.
5. **Priority modes.** With only the shutter set, and only ISO, and on an iPhone with a variable aperture
   only the aperture: the set value stays, the others hold, and the compensation dial says why it can't
   be set.
6. **The person's own values.** With ISO, the shutter and white balance set, with AE-L on, and with a
   point locked by touch and hold: starting and stopping a recording changes nothing, and the locked
   point isn't focused or metered again.
7. **Focus.** Autofocus goes on, and a tap during the recording focuses there without changing the
   exposure.
8. **Every format.** HEVC, each Apple Log format, ProRes RAW (which holds its white balance either way),
   120 fps, and a time-lapse of 30 minutes toward sunset, which goes dark and doesn't flicker.
9. **A gray card** measured during the recording still sets the white balance.
10. **The Lock Screen camera** follows the switch.

### Gray card white balance on a device (issue #418, to be run)

Not run yet: every line is an open question or an assumption until it is. Nothing of this feature has
run on a device. Run it on an iPhone with iOS 27, with Manual Controls on, with a gray card and a reference such as a color chart. The rules
are covered by `WhiteBalanceMeasurementTests`, `ManualControlSupportTests`,
`AVFoundationCaptureBackendTests` and `WhiteBalanceMeasureTests`.

1. **Accuracy by light.** In daylight, shade, tungsten, LED and mixed light: measure from the card, take
   a RAW photo of the card and the chart, and read the card's values in the developed copy. Note how far
   from neutral each is, beside the same photo on Auto.
2. **What "the center 50%" means.** Apple's value assumes a neutral subject "filling the center 50% of
   the frame". With a card that fills only half of each side of the picture, then half of its area
   (the box drawn, `ViewfinderConfig.whiteBalanceBoxSide`), then all of it, with a strongly colored
   surround: which size first gives the same value as the full card. Also in Video, whose picture is
   cut from the sensor's.
3. **The conversion.** The dial's temperature and tint after Set, converted back to gains, equal the
   gains the camera reports in the Live Camera Readout.
4. **Bad readings.** A strongly colored surface, a very dark scene and a blown-out card: the app says
   that the camera can't fully correct the light, or that it couldn't measure, and never sets a value
   the camera refuses. Note what a colored surface gives; the app can't detect it.
5. **Lens changes.** After Set, change the lens and come back: the value in use and what the dial says.
6. **Settle time.** How soon after the card enters the box the value is steady, with white balance on
   Auto and set by hand. Measure and Set have no timer; note whether one is needed.
7. **Video.** In HEVC, each Apple Log format and ProRes RAW: Set before a recording holds the value for
   the whole file. During a ProRes RAW recording Measure isn't offered; in the other formats Set during a
   recording changes the picture at once and the recording goes on.
8. **Layout.** The dial with Measure, the line and Set and Cancel, at the largest text size, in both
   orientations, on the smallest iPhone and on iPad; the box over light and dark scenes; VoiceOver says
   the result once.
9. **The RAW data is unchanged.** Two DNG files of the same scene, one on Auto and one measured, differ
   in the white balance tags only (`AsShotNeutral`), not in the image data's size or layout.
10. **Shortcuts.** Measure White Balance asks, opens the app, sets the value and answers; with Manual
    Controls off it says why nothing changed.

### Videos in Last Photo on a device (issue #22, to be run)

Not run yet: every line is an open question or an assumption until it is.

1. **The first frame** shows in Last Photo and its viewer after a recording in every format, upright
   however the device was held, and flat for Log.
2. **Leaving the app or locking the device** as a recording ends: whether iOS still decodes the frame
   in the background. If not, Last Photo shows a video symbol, and the video is saved all the same.
3. **What's in This Video** against the file: the channels, the sample rate, the timecode, and each
   optional detail with its switch on and off.
4. **A video on a drive** names the drive, and has no Open in Photos.

### Keep Shutter Angle on a device (issue #22, to be run)

Not run yet. In Video at 30 fps, with Show Shutter Angle and Manual Controls on and the shutter at 1/60 (180°):

1. Change the frame rate to 60, 24 and 120 fps: the shutter reads 1/120, 1/48 and 1/240, the angle
   stays 180°, and a recording at each has that exposure time in the live readout.
2. Turn Keep Shutter Angle off and go from 30 to 60 fps: the shutter stays 1/60, now 360°.
3. With the shutter on Auto, the camera sets it at every rate.
4. Turn Show Shutter Angle off: the Shutter readout, its dial and the live readout show the speed alone.

### 180° shutter on a device (issue #22, to be run)

Not run yet. In Video with Manual Controls on, open Shutter:

1. At 23.98, 24, 25, 29.97, 30, 48, 50, 59.94, 60, 100, 120 and 240 fps, where the camera has them, tap 180°: the
   readout shows 1/48, 1/48, 1/50, 1/60, 1/60, 1/96, 1/100, 1/120, 1/120, 1/200, 1/240 and 1/480, the live readout shows the same time in use,
   and 180° is filled.
2. Step once each way and back: the same speed returns, and 180° is filled again. VoiceOver says the speed and
   "180 degrees" there, with Show Shutter Angle off too.
3. Change the frame rate, the lens and the format with Keep Shutter Angle on: 180° stays filled.
4. In Photo and in a time-lapse there is no 180°.
5. At the largest text sizes and in Night Mode, 180° is whole and readable, in the dial and in the list.

### Broadcast frame rates on a device (issue #22, to be run)

**Untested on an iPhone until this is run.** That an iPhone's camera holds 24000/1001, 30000/1001 and 60000/1001 frames a
second, and that the system's movie writer keeps drop-frame timecode, are assumptions. Use an iPhone, `ffprobe`
and an editor that reads timecode, such as DaVinci Resolve.

**Measured on an iPad (9th generation), iPadOS 27.3.1, 2027-01-01.** Its cameras don't hold these rates. A
debug build set the 1080p format and the frame duration as the app does and read the frames' times for 6 to
10 seconds in each case. No frame was dropped, and the frames came evenly.

| Camera and rate | As the app sets it, automatic exposure | Automatic exposure, at most 90% of a frame | 180° shutter by hand |
|---|---|---|---|
| Front, 23.98 | 23.915 (23.005 in one run, at another exposure) | 24.005 | 23.978 |
| Front, 29.97 | 29.867 | 30.000 | 29.974 |
| Front, 59.94 | 59.471 | 59.999 | 59.965 |
| Rear, 23.98 | 24.010 | 24.010 | 23.981 |
| Rear, 29.97 | 29.986 | 29.986 | 29.986 |

- At 30 and 60 fps the front camera gave 29.999 and 59.998, and the rear camera 29.986 at 30. The rear camera
  has no 1080p at 59.94 there.
- On the front camera the exposure was then 33.32 ms at 29.97 and 16.65 ms at 59.94, and every frame lasted
  about 0.165 ms longer than that. At 30 and 60 fps iOS chose 33.17 and 16.50 ms, which fit.
- A limit of 99% of a frame changed nothing at 29.97 and 59.94. At 90% automatic exposure went to the next
  shorter time it uses: 24.99 ms at 29.97 and 8.32 ms at 59.94, which is 0.4 and 1 stop less light.
- `AVCaptureDeviceInput.isLockedVideoFrameDurationSupported`, Apple's way to an exact rate
  (`activeLockedVideoFrameDuration`), was false for both cameras.

So the app sets no exposure limit for these rates: none gave the front camera the rate itself, and one that
changed anything at 29.97 and 59.94 costs light. On the front camera an exposure set by hand came closest, at
180° and also at 99% of a frame (29.975 and 59.966). Files
keep the time the camera gave each frame, so the picture isn't sped up or slowed down.

1. **What is offered.** For each lens and format, whether Frame Rate lists 23.98, 29.97 and 59.94 fps.
2. **The rate.** Record two minutes at each in Apple Log ProRes 422 HQ, standard video in HEVC, and standard
   video with a LUT in HEVC and in ProRes 422 HQ. `ffprobe -show_streams` says `avg_frame_rate` 24000/1001, 30000/1001 or 60000/1001, or its
   frame times differ from that by less than one frame over the two minutes; the app reports no dropped frame.
   Do it in dim light with automatic exposure, where the exposure lasts as long as a frame, and again with the
   shutter at 180°.
3. **Sound.** A clap at the start and at the end of ten minutes at 23.98 is in step with the picture.
4. **Timecode.** With Time of Day at 29.97 and 59.94, the camera with Show Timecode, and the editor, show a
   semicolon before the frames and the same time, and after ten minutes the time is still within 0.2 s of a
   radio-controlled clock. At 23.98 there is a colon, the start is the clock's time, and the count is 0.6 s
   behind after ten minutes. From Zero starts at zero at each.
5. **180° and Keep Shutter Angle** at each rate: see "180° shutter on a device".
6. **Stored settings.** A preset saved with 30 fps before the update still gives 30 fps; one saved with
   29.97 fps gives 29.97, also after a restart and on the Lock Screen camera.

### Record Run timecode on a device (issue #22, to be run)

**Untested until this is run.** That the length the finished file reports, times its frame rate, is the
number of frames in it is an assumption on a real camera. Use an iPhone, `ffprobe` and an editor that reads
timecode.

1. **It goes on.** With Record Run at 30 fps, record three videos of different lengths. In the editor each starts
   at the number after the last one's end, none overlaps the one before, and the page shows the start of the
   fourth. The same at 29.97 fps, with a semicolon.
2. **Another rate.** Change to 24 fps: the next video starts at the next whole second.
3. **Not saved.** Turn off access to Photos and record: the next start doesn't change.
4. **It is kept.** Close the app and open it again, apply a preset and Factory Defaults: the next start stays.
   Reset Record Run returns it to 00:00:00:00.
5. **Time-lapse.** One of 10 seconds at 30 fps moves the start on by 10 seconds.
6. **Leaving the app.** Go to the Home Screen while recording: once the video is saved, the next start has
   moved on, also after the app was closed.
7. **Lock Screen camera.** Its first video starts at zero, its second goes on, and the app's next start is
   unchanged.
8. **Date and Time Taken**, on and off: Record Run goes on either way, and What's in This Video never calls
   it the time of day.

### Video stabilization levels on a device (issue #22, to be run)

**Untested until this is run.** The levels come from Apple's documentation of `AVCaptureVideoStabilizationMode`;
which ones a camera has, how much each crops, and how the recording outputs behave with them are open.

1. **What is offered.** For each lens, format (Apple Log and Log 2 in ProRes and HEVC, ProRes RAW, standard video),
   size (open gate, 4K, 1080p) and frame rate (24, 30, 60, 120, 240), the levels in Settings › Video ›
   Stabilization. Where none is offered, the row is not shown. Compare with
   `isVideoStabilizationModeSupported(_:)` of each `AVCaptureDevice.Format`: note a level the app leaves out
   because only an 8-bit or a joined-pixel format has it.
2. **It records.** Ten seconds at each level offered in each format, alone, with a LUT, and with a LUT and Also
   Save Unmodified. Each starts, plays, and has sound in step with the picture (a clap at the start and the end).
   If the camera can't start with two files at a level, note the format and level.
3. **What the camera says.** The level on the camera's line, in What's in This Video and in the signed claim are
   the same. If What's in This Video names another, `activeVideoStabilizationMode` wasn't what was asked for:
   note the format and frame rate, because the camera's line was then wrong.
4. **The crop.** On a tripod, the same scene at Off and at each level: measure the width of the scene in each
   video. The Cinematic levels show less than Standard, as the texts say.
5. **The viewfinder against the file.** At each level, compare the edges of the viewfinder with the edges of the
   video, and note any delay of the viewfinder.
6. **Steadiness.** The same walk at each level: each stronger level looks at least as steady.
7. **A level that isn't there.** Choose the strongest level at 30 fps, then a frame rate without it: the setting
   and the camera's line name the weaker level in use. Back at 30 fps, the strongest is used again.
8. **Dropped frames and heat.** Five minutes at the strongest level in ProRes and with a LUT: no dropped frames
   notice; note the thermal state.
9. **Stored settings.** With Stabilization on in a build before this one, the update shows Standard.
10. **The Lock Screen camera** uses the same level.

### Pause and resume on a device (issue #22, to be run)

**Untested until this is run.** Apple documents that `AVCaptureMovieFileOutput` pauses and goes on in the same
file, not what is at the join. That it leaves no gap there larger than half a second, and that the file then
has one timecode track that goes on, are assumptions. Use an iPhone, `ffprobe`, a clock with hundredths of a
second in the picture and an editor that reads timecode.

1. **Every format,** ProRes RAW included, at each rate, with and without a LUT and Also Save Unmodified:
   record 10 seconds, pause for 20, go on for 10. The file plays for 20 seconds, the clock jumps once, and
   `ffprobe` shows the size of the gap between the frame times at the join.
2. **Dropped frames.** The app says nothing after a pause. When frames are really lost elsewhere in a recording
   with a pause, it still says how many.
3. **Sound.** A clap before and after each of ten pauses is in step with the picture, and nothing clicks at
   the joins.
4. **Timecode.** The camera with Show Timecode and the editor agree after the pause. Time of Day runs behind the
   clock by the pause. The next Record Run video starts where this one ends.
5. **Stop while paused,** leave the app while paused, lock the device and take a call: each video is saved
   with what was recorded, signed when signing is on, and the banner says why where the app stopped it.
6. **Five minutes paused:** the recording stops, is saved, and the banner says so.
7. **A drive, and Pro Video Storage:** pause and go on with each.
8. **A photo while paused** is saved, and the recording goes on afterwards.
9. **Manual controls** changed while paused apply when the recording goes on, and the join shows no frame with
   the old values.
10. **Apple Watch:** the screen turns black with "PAUSED" and a time that stands still, and red again after.
    Stop on the watch ends a paused recording. VoiceOver says each change once, on both.
11. **What is said of it.** After a pause and going on, with and without a LUT, What's in This Video and the
    signed claim (`c2patool`) say that the recording was paused, and Recording stopped is the time it stopped.
    After one pause and a stop they don't say it.
12. **Quick presses** on Pause and Resume leave the camera in the state the button shows.

### Dropped frames on a device (issue #22, to be run)

**Untested until this is run.** The app counts missing frames from the gaps in the finished file's frame
times (`MovieFrameTimes`), because `AVCaptureMovieFileOutput` reports no dropped frame. That iOS leaves a
gap for each dropped frame, and none otherwise, is an assumption. One real case agrees with it: on
2026-12-29 an iPhone 18 Pro recorded Apple Log in ProRes 422 HQ, 4K at 30 fps, to an external drive that
couldn't keep up. The picture track of the file has 156 frames, one gap of 17 frame times (16 frames missing), and
a last frame of 25 frame times, over which the picture stands still while the sound goes on (24 missing). The
system's log named 24 dropped frames at the end, because the queue to the drive was full. Frames missing
at the end count from a tenth of a second on (`MovieFrameTimes.shortestFreezeAtTheEnd`), a choice: how
long the last frame of a good recording lasts isn't measured, so step 1 checks it. Use an iPhone, and a clock with
hundredths of a second in the picture. Compare the app's count with the frame times from `ffprobe`.

1. **No false notice.** Two minutes in every format at each rate it offers, on a cool device, with a slow
   shutter and with a fast one, in full auto in low light, with stabilization on, and while the lens
   focuses: when the clock shows no jump, the app says nothing. Note the length of the last frame.
2. **A real drop.** Record until frames are lost: ProRes in 4K at the highest rate to a slow drive, or on
   a hot device. The banner says "Video Saved With Dropped Frames", and the count equals the jumps of the
   clock. If the clock jumps and the file has no gap, the count can't be trusted for that format.
3. **With a LUT,** alone and with the unmodified video beside it: both files are counted, and What's in
   This Video names the file with the higher count when they differ.
4. **A time-lapse** that skips a frame says so; one that doesn't says nothing.
5. **Apple Watch and Siri** say "Video saved, frames missing" for the same recording, and VoiceOver
   reads the banner.

### Slow motion and time-lapse on a device (issue #22, to be run)

Not run yet: every line is an open question or an assumption until it is (spike VS12 of the 1.3.0
plan). Use an iPhone with the app in Video.

1. **Frame rates.** For each lens and format, whether 120 and 240 fps are listed, and at which sizes.
   Record ten seconds at each: the file's rate, that no frame is missing, and whether it has sound.
2. **Slow Motion Playback.** At 120 and 240 fps, with each choice: whether the file passes its read-back
   (the item is written as a 32-bit integer, an assumption), and how Photos and QuickTime Player play it.
   Apple documents the item but not which apps follow it.
3. **A time-lapse in each format** (Apple Log and Apple Log 2 in ProRes and HEVC, standard video): the
   camera starts, with the histogram on and off (a second video data output), and an editor reads the
   same color tags and bit depth as from a normal recording of that format.
4. **Upright, sideways and on the front camera,** a time-lapse plays the right way up, and not mirrored.
5. **Every frame is there.** A clock with seconds, at 0.5, 1 and 2 seconds for five minutes: one frame
   an interval, none twice, none missing. The encoder must not hold the camera's frames back.
6. **Automatic.** Under ten minutes every frame is kept. After 25 minutes the video is evenly spaced
   and plays for 20 to 40 seconds at 30 fps. Compare the picture of an HEVC frame with one of a
   recording at a fixed interval: each frame is encoded on its own at the system's recommended bit
   rate, which may be too low.
7. **One hour at 1 second:** the device's heat and battery use, that the screen stays on and dims, and
   that touching it brings the brightness back.
8. **Ends.** Leaving the app, a call, and nearly full storage each leave a saved video that plays, with
   the reason shown.

### A photo while recording on a device (issue #22, to be run)

Photivra Nope Camera offers no photo during a recording for now (the maintainer's decision of
2026-12-31): the package takes one for an app that offers it. Run this before the app offers it again
(issue #448). Not run yet: every line is an open question or an assumption until it is (spike VS11 of the
1.3.0 plan). Use an iPhone with the app in Video.

1. **Which format.** For each lens, video format, size and frame rate: whether the button is there while
   recording, and whether it says RAW or HEIF. Apple documents no list.
2. **The recording is whole.** Record a clock with a sweeping hand for a minute, with ten photos: the
   frames are evenly spaced, none missing, in each format, and with a LUT.
3. **The photo.** Upright however the device is held, on the front camera too; its size; the file passes
   the tag check with every switch off and on; a signed one verifies.
4. **The sound.** With Shutter Sound on and off, a photo taken while recording makes no shutter sound
   and none is in the recording: every such photo asks iOS for silence (the maintainer's decision of
   2026-12-28). Where iOS always plays the sound, note that it does and whether the recording holds it.
   Back in Photo, the switch decides again.
5. **The camera's limits.** The camera starts in every format with Photo While Recording on, and the
   device's heat after ten minutes of 4K at 60 fps with it on and off.
6. **Off.** The button is gone, and so it is in Apple Log 2, with Video Only and in a time-lapse the
   camera can't take a photo beside.
7. **The first recording.** The first press of the record button after the app opens starts at once: the
   camera's outputs are told not to start late (`isDeferredStartEnabled`).

### Sound processing on a device (issue #22, to be run)

Not run yet. This check settles the default of Settings › Video › iOS Sound Processing before 1.3.0 is
released (the maintainer's decision of 2026-12-29). Off, the default, the audio session's mode is
`.measurement`; on, it is `.videoRecording`. From Apple's documentation: `.measurement` is for apps that
"need to minimize the amount of system-supplied signal processing to input and output signals", and
"if recording on devices with more than one built-in microphone, the session uses the primary
microphone"; `.videoRecording` uses "the microphone closest to the video camera" and "appropriate
audio-signal processing". Whether a chosen data source, its stereo pattern and the capture input's
stereo still apply with `.measurement` isn't documented. On an iPhone, with the built-in microphones:

1. **Channels.** With the switch off and then on, record ten seconds with Stereo and with Mono, on the
   back and the front camera. What's in This Video names the channels of each. Clap on the left and on
   the right of the phone and listen on headphones: note whether the off recordings have two different
   channels.
2. **Direction.** With the switch off and then on, Settings › Video › Microphone lists Direction or
   doesn't. Choose Front, Back and Bottom, record a voice from each side, and note whether the choice
   is heard.
3. **Level.** Record the same sound at the same distance with the switch off and on, with Input Gain
   untouched. Note the meter's reading and the level of the two files in an editor.
4. **What changes.** Compare the two recordings of a voice in a quiet room and outdoors in wind: noise,
   tone, and loud sounds (a clap at arm's length). The app says only that iOS "shapes the sound".
5. **Other microphones.** With a USB, a wired headset and a Bluetooth microphone, the switch changes
   nothing that stops a recording, and Input Gain and Headphone Monitoring work in both positions.
6. **A change of the switch.** Change it with Video open: the camera goes on, the meter moves, and the
   next recording has the new mode. The switch is dimmed while recording.
7. **Uncompressed sound and signing.** A recording with the switch off still has Linear PCM where the
   format has it, passes the read-back and is signed.

If stereo or Direction is lost with the switch off, the maintainer decides between this default with
the rows hidden while it is off, and iOS's processing as the default.

### Low light noise reduction on a device (issue #22, to be run)

Not run yet. From iOS 27, `AVCaptureConnection.automaticallyEnablesLowLightVideoNoiseReduction`
"defaults to true for movie file output connections", and the app sets it to false and sets
`isLowLightVideoNoiseReductionEnabled` to false too, where `isLowLightVideoNoiseReductionSupported`:
Photivra Nope Camera has no setting for it (the maintainer's decisions of 2026-12-29). The package
sets it from `VideoSettings.reducesLowLightNoise`, for an app that offers the choice. Apple doesn't
say which formats have it or how it works. On an iPhone with iOS 27, with a debugger attached:

1. **Where it exists.** For HEVC, ProRes 422 HQ, Apple Log and Apple Log 2 in ProRes, and ProRes RAW, at
   24, 30 and 60 frames a second, with Stabilization off and at each level, on each rear lens and the
   front camera: read the movie connection's `isLowLightVideoNoiseReductionSupported`. Record the table.
2. **Off means off.** In the app, `automaticallyEnablesLowLightVideoNoiseReduction` and
   `isLowLightVideoNoiseReductionEnabled` are both `false` after the camera is configured, and still
   `false` while recording in a dark room.
3. **The package's value.** In a debug build that sets `VideoSettings.reducesLowLightNoise` to `true`,
   `isLowLightVideoNoiseReductionEnabled` is `true` wherever step 1 found support, and `false`
   elsewhere, and a recording starts in every format.
4. **The picture.** In a dim room, on a tripod, record the same scene with the app as it ships and with
   that debug build, in each format that has it. Compare frames at 100%: noise, fine detail, and trails
   behind a moving hand (which would show that frames are combined).
5. **A LUT and a time-lapse.** With a LUT in use and in a time-lapse, where the app writes the frames
   itself, both values stay `false` as in step 2.
6. **iOS 26.** A recording is as before.

### Red-eye reduction on a device (1.3.0, to be run)

Not run yet. Every photo's settings now set `AVCapturePhotoSettings.isAutoRedEyeReductionEnabled` to
`false` (the maintainer's decision of 2026-12-29); up to 1.2 the app left it unset. Apple's
documentation: it applies to flash captures, "only when needed", and with a RAW and a processed photo
only to the processed one. On an iPhone:

1. **Nothing is refused.** With the flash on Auto and On, take a photo on every lens, RAW and processed,
   a bracket, and a burst: each is saved.
2. **The value.** With a debugger attached, the resolved settings of a flash photo on a lens without
   Bayer RAW report `isRedEyeReductionEnabled` as `false`. Read the photo output's
   `isAutoRedEyeReductionSupported` on each lens and record it.
3. **The picture.** In a dark room, take a flash photo of a person looking at the lens on a lens
   without Bayer RAW. Note whether the eyes are red, and compare with the same photo from 1.2.

### Pro Video Storage on a device (issue #22, to be run)

Not run yet: every line is an open question or an assumption until it is. Use an iPhone with iOS 27 that
has Pro Video Storage in iOS Settings, and Apple Log in ProRes, recorded to the device.

**It is required on an iPhone 18 Pro** (2026-12-29): without it, starting a ProRes recording to the device
raises an exception and ends the app. **It isn't on an iPhone 16 Pro Max** (2026-12-29): `isSupported` is
`true` there, none was set up, and ProRes was saved inside. No value of iOS tells the two apart, so the app
goes by the hardware model (`ReservedStorageRequirement`): `iPhone19` and later, and unknown models, need
it. Where it is needed, without at least 10 GB of it ProRes is offered to a drive only and Video starts in
HEVC. To check:

- **Not set up:** Video starts in HEVC, the ProRes formats are dimmed with the reason, and a recording is
  saved. Set the space up and return: the camera changes to ProRes 422 HQ, and a recording is saved.
- **An iPhone 16 Pro Max, not set up:** ProRes is still offered and saved inside.
- **An iPhone 15 Pro or 17 Pro:** the same is assumed, from published reports that name the iPhone 18 Pro
  models only. Starting ProRes there without the space would show it.
- **An iPad Pro:** assumed not to need it (issue #438); no iPad was tried. If iPadOS refuses a ProRes
  recording to the iPad itself, the camera must show "Nothing Recorded" with "The recording didn't start
  in this format. Choose another format, or record to an external drive.", and the chosen format must
  stay. Not run.
- **A model the list gets wrong.** The start of a recording is made inside `NopeCatchException`, so a
  refusal fails the start instead of ending the app: the camera shows that the recording didn't start,
  changes to HEVC, and dims the ProRes formats with the reason. To check it on an iPhone 18 Pro with the
  space not set up, use a build whose model list leaves `iPhone19` out: start a ProRes recording five
  times. Each time the app must stay open, the camera must go on in HEVC, and an HEVC recording made right
  after must be saved and play. **Assumption** until then: that the movie output and the session can be
  used again after the exception.
- **A ProRes video with a LUT,** with the space set up: the app's own writer asks for the space
  (`AVAssetWriter.usesProVideoStorage`). Not run: that the video is saved and plays, that what is left
  goes down by about its size, and that nothing is left out. If iOS refuses the writer with the space, the
  log says "the look's file didn't start in Pro Video Storage" and the file is written to the ordinary
  storage, where an iPhone 18 Pro wrote 30 frames of ProRes 422 HQ in 4K in a probe (2026-12-29).
- **A time-lapse** in ProRes: `AVAssetWriter` writes it to the ordinary storage. A long one on an iPhone
  18 Pro isn't tried.
- **What the row says.** Change the size in iOS Settings and return at once: "Changing Size…" until iOS is
  done. Right after a ProRes video: "Filling Up…". With the device's storage nearly full, after a ProRes
  video: the second line "It couldn't be filled up again: there is too little free space.", gone once
  space is freed and the app is opened again. Whether iOS reports each of the three states long enough to
  be seen isn't known.
- **The row on the Format page:** there while a ProRes format is dimmed with "needs at least 10 GB of Pro
  Video Storage", gone once the space is set up.
- **An iPad:** ProRes above 30 frames a second is offered to a drive only, at every size
  (`VideoCatalog.fastestInternalProResOnIPad`, from Apple's iPad Pro specifications, which name nothing
  faster). **Assumption:** no iPad was tried (issue #438).
- **Record again at once** after a video: the record button waits while iOS fills the space up. How long
  that takes isn't known.

1. **The row.** Settings › Video shows Pro Video Storage only on such a device, "Not Set Up" before any
   space is set aside. A tap opens its page in iOS Settings, and coming back shows the new size.
2. **It is used.** What is left goes down by about a recording's size, and the time left on the camera
   matches it. Compare the frames left out in ten minutes of 4K ProRes with and without it.
3. **When it runs out.** Set aside a little over 10 GB and record 4K ProRes until it is used up: whether
   the recording goes on in the ordinary storage or ends, and whether what there is is saved. Apple's
   documentation doesn't say. The least space a recording starts in (`ReservedVideoStorage.leastBytes`)
   rests on this.
4. **It is filled again.** After the save, what is left goes back up. A recording started at once waits
   for that and is saved.
5. **Little free space.** With the storage nearly full it isn't filled again, and photos can still be
   saved.
6. **The temporary file.** It is checked, signed and moved to Photos as any recording's, also when the
   device locks while it is saved, and nothing is left behind. With a debugger attached, read the
   recording file's protection (`URLResourceValues.fileProtection`) while it records with the space
   and without: it is the folder's. End the app from the app switcher during a ProRes recording, open
   it again, and check that the temporary folder is empty and that the space's remaining capacity
   in iOS Settings is back to what it was.
7. **Faster formats.** Whether 4K ProRes above 30 frames a second, open gate and ProRes RAW can then be
   recorded without a drive. The app offers them only with one (`VideoCatalog.canRecordInside`).
8. **The Lock Screen camera.** Whether a capture extension can use it.

### Video from the Lock Screen camera on a device (issue #22, to be run)

Not run yet: every line is an open question or an assumption until it is (spike VD4 of the 1.3.0
plan). Apple's documentation says that a capture extension can record video and add it to Photos while
the device is locked; it says nothing on the microphone, on time to finish, or on limits. Use an iPhone
with the Open nope. control on the Lock Screen, locked.

1. **It records.** Change to Video, record 10 seconds in each format, and stop: the video is in Photos,
   passes the tag check with every switch off and on, and is signed with Sign Each File on.
2. **Sound.** With the microphone allowed in the app: the video has sound and the meter moves. On a
   device where it was never asked: no prompt appears, and the camera says that there is no sound.
3. **Closing it.** While it records, and again while the shutter shows its spinner: press the side button, and
   swipe up. Whether the video is in Photos, and how long a video can be saved in the time iOS gives.
   Then the container scan finds no file.
4. **The settings.** The camera opens in the mode the app was left in, with the app's format, size, rate
   and Stabilization. Video Only and Photo Only apply. Change the mode there: the app keeps its own.
5. **Memory.** A 4K recording of five minutes in each format, signed: the system doesn't end the
   extension.
6. **What is left out:** no Save To, no LUT, no imported table and no Finish Saving While Locked in its
   Settings, and Normal Contrast shows Log video when it was chosen in the app.
8. **Opening the app** from the Lock Screen camera during a recording ends it, and it is saved.

### A LUT in a video on a device (issue #362, to be run)

Not run yet (spike VS8 of the 1.3.0 plan). The Simulator has no camera, so only a device shows whether
the frames are drawn and encoded in time. Use an iPhone, the format HEVC · Processed, a 65-point LUT and
a clock with hundredths of a second in the picture. Count the frames and their times with `ffprobe`.
The goal is the smoothness of a video without a LUT: for each case, record the same without one and
compare the missing frames.

1. **Every size and rate.** Two minutes in each of 1080p and 4K at 24, 30 and 60 fps, on each lens, with
   Also Save Unmodified off and on. The camera starts, no frame is missing from either file, and both have
   the same length. A size and rate that loses frames isn't offered with a LUT, and the app says why.
2. **Slow motion.** The same at 120 and 240 fps.
3. **Heat and battery.** Twenty minutes in 4K at 30 fps, without a LUT, with one, and with the unmodified
   video beside it: when the device warns of heat, and the battery used. What a recording that ends for
   heat leaves plays in full.
4. **The colors.** The saved video, a photo with the same LUT and the viewfinder look alike, on the back
   and front cameras.
5. **The sound.** A clap at the start and after ten minutes is in step in both files, with the built-in
   microphone and with a wired and a Bluetooth one. Stereo stays stereo.
6. **Upright** in both orientations, on the back and front cameras, and not mirrored.
7. **Ends.** Leaving the app, a call, locking the device, and nearly full storage each leave a video with
   the LUT that plays, and the unmodified one when it was asked for.
8. **Changing the LUT.** Turning a LUT on or off restarts the camera once, and how long the viewfinder
   stands still; changing from one LUT to another doesn't. A press of the record button right after either
   records what the viewfinder shows.
   During the restart note what the viewfinder shows, the last picture or black, and that "Starting the
   camera…" shows only when the restart lasts longer than one second (`SlowStart`); the same for another
   lens, another photo size and a change between Photo and Video. Not run yet.
9. **On a drive,** both files are there, named after the clip.
10. **What the files hold.** The on-device tag check on both files, with every switch off and with every
    switch on: the encoder's and the handlers' names are on the allowlist.
11. **After a frame that couldn't be drawn.** Not provoked on purpose: when a recording loses frames or ends
    by itself, note whether the viewfinder still shows the LUT live, and that the next recording has it.
12. **A time-lapse with a LUT,** at a fixed interval and automatic: check 5 and 6 of "Slow motion and
    time-lapse on a device".

### Two 4K files with a LUT on an A13 chip (speed test, 2026-12-31 and 2027-01-01)

Measured on an iPad (9th generation, A13) with a debug-only speed test that isn't in this repository. It
has no 4K camera, so the test used made-up frames, `MovieLookRenderer` and two HEVC encoders: one for the
file with the LUT, one for the unmodified file. The third run changed only how the frames were shared:

| Size and rate | How a frame was shared | Result |
|---|---|---|
| 3840 × 2160, 30 fps | rested for 16 frames, drawn, then given to the encoder | 448 frames in 15.3 s, 3 lost |
| 4032 × 3024, 24 fps | the same | 353 frames in 15.9 s, 8 lost |
| 3840 × 2160, 30 fps | given to the unmodified file's encoder right before it was drawn | the GPU gave up on the third frame, after 5.1 s |
| 4032 × 3024, 24 fps | the same | the GPU gave up on the third frame, after 17.2 s |
| 3840 × 2160, 30 fps | drawn first, but used again after 2 frames | the GPU gave up on the ninth frame, after 5.1 s |

The two runs before it used frames again after 2 frames, and all five of their cases with two files in
these sizes failed. In the first run, which kept one renderer for every case, it drew nothing more after the
second failure. In the second run the GPU took 5 to 86 seconds to give up. In the second and third runs
the same renderer and a new one drew again after each failure. The error was
`MTLCommandBufferErrorDomain` 2, a timeout. Two files in 1080p lost no frame at 30 fps.

**What this means for the app.** With Also Save Unmodified the movie output and the LUT's drawing get the
same camera frames, and nothing in the app orders the two. Apple's documentation of
`captureOutput(_:didOutput:from:)` says that the camera's buffers may "directly reference pools of memory";
whether the movie output's encoder reads the buffer that is drawn isn't documented. So the order that
failed can't be ruled out from the code. No such fault has been seen in the app: on an iPhone 16 Pro Max,
three takes of 30 seconds each in open gate at 24 and 25 fps and in 4K at 30 fps lost no frame in either
file. Recording 4K this way with the camera of a device with an A13 chip is not tested. If a drawing fails,
the recovery in docs/ARCHITECTURE.md, "A LUT in a recording", applies.

### Center Stage on a device (to be run)

Not run yet: the Simulator has no camera. The app takes control of Center Stage and turns it off
(`AVCaptureDevice.turnCenterStageOff()`; the unit test reads the class's two properties). On a device
whose front camera has Center Stage:

1. **Control Center.** Open the front camera in Photo, then in Video, and open Control Center each time:
   Center Stage isn't offered, or can't be turned on.
2. **The picture.** Move from side to side in front of the camera, before and during a recording: the
   picture's edges stay where they are, and the saved video shows the same.
3. **From another app.** Turn Center Stage on in another camera or video call app, then open Photivra Nope
   Camera: 1 and 2 still hold.
4. **The other effects.** Note which effects Control Center offers while the app is open, such as Portrait,
   Studio Light, a replaced background or reactions, and whether one of them changes the picture, in
   Photo and in Video, also after it was turned on in another app. The app sets nothing for them. From
   Apple's documentation (read 2026-12-29): reactions are on by default in iOS "only for video
   conferencing apps (apps that enable the Voice over IP option)", and another app has them only with
   `NSCameraReactionEffectsEnabled` in its Info.plist; the app has neither. The pages of Portrait
   (`AVCaptureDevice.isPortraitEffectEnabled`), Studio Light and Background Replacement say that the
   person turns each on in Control Center and name no such condition, so this step decides. If one
   can be turned on, read `isPortraitEffectActive` and `isStudioLightActive` while it is.

### The viewfinder's smoothness with a LUT on a device (to be run)

Not run yet: the Simulator has no camera. The goal is that the picture with a LUT is as smooth as
without one. `TableFrameRate` and `FramePacer` decide which frames are drawn. Without a debugger
attached, with Low Power Mode off and the iPhone cool:

1. **Record the screen.** Point the camera at another screen that shows a running clock with hundredths
   of a second, record this iPhone's screen for 20 seconds without a LUT and 20 seconds with a 65-point
   one, and touch the screen now and then: after a while without a touch the app lowers the camera's own
   rate, with a LUT or not.
2. **Count the different pictures.** Crop to the camera picture, so that nothing else that moves is
   counted, and divide the frames `mpdecimate` keeps by the seconds. The pixels of the crop are read from
   a still of the recording:
   `ffmpeg -i screen.mov -vf "crop=WIDTH:HEIGHT:X:Y,mpdecimate" -fps_mode vfr -f null -`
   A screen recording holds at most 60 frames a second, so a faster picture can't be told apart.
3. **The cases.** Photo; HEVC at 24, 30 and 60 fps, before and during a recording; and Apple Log at the
   same rates with Normal Contrast and with an imported table. In each, the count with a LUT is no lower
   than without. Do it with a build from before the change too, for the difference.
4. **The recording.** During the recordings of 3, no frame is missing from the file that isn't missing
   without a LUT on the screen (Log and ProRes RAW: Normal Contrast LUT off).
5. **Low Power Mode, and a warm device.** At 24 and 30 fps the count is the same as without a LUT. At
   60 fps it is about 30: the table mode halves its rate then.
6. **Heat and battery.** Ten minutes of 60 fps video on the screen with a LUT and without: the battery
   used and the heat level.

### A clean picture on a monitor (to be run)

Not run yet: it needs an iPhone or iPad with iOS 27 and a monitor or television on a USB-C to HDMI
cable or adapter. The code was written from Apple's documentation ("Presenting content on a connected
display", `UISceneAccessory`) and has not been compiled against a connected display. With Settings ›
Video › Clean Picture on Monitor on:

1. **The scene connects.** In Video the monitor shows only the camera's picture; in Photo, and with
   the switch off, it mirrors the iPhone. This also checks three assumptions of
   `MonitorRegistrationController`: that a controller SwiftUI hosts may register the scene, that the
   app needs no `UIApplicationSupportsMultipleScenes`, and that the registration follows `isEnabled`.
2. **Nothing but the picture.** With the histogram, zebras, focus peaking, false color, a frame guide,
   the grid and Night Mode with Red Viewfinder on, none of them is on the monitor, and the monitor's
   picture is not red.
3. **A recording goes on.** Start a recording, plug the monitor in, pull it out, plug it in again and
   turn the switch off and on from Siri's Set Video Option: the recording never ends, and its file
   has every frame (compare the frame count with a recording without a monitor).
4. **Which way it lies.** Held sideways, a 16:9 video fills a 16:9 monitor; held upright, the picture
   stands upright between black bars. The front camera's picture is not mirrored. Note whether the
   picture turns during a recording when the iPhone is turned, while the file keeps its direction.
5. **What it shows.** Standard HEVC with a LUT: the LUT. Apple Log and Apple Log 2: flat, and with
   Normal Contrast LUT on the same picture as the iPhone's. ProRes RAW: note what the frames hold.
6. **Sheets and other screens.** Open Settings, Help and the Last Photo viewer over the camera: note
   whether the monitor keeps the picture, goes black or mirrors.
   Then lock the device, leave the app, and let the camera pause after its idle time: note whether
   the monitor goes black, mirrors, or keeps the last frame it drew. A frame that stays is a fault.
7. **Smoothness and delay.** Film the iPhone and the monitor together while a clock with hundredths
   of a second is in the picture, at 24, 30 and 60 fps: the monitor's delay behind the iPhone, and
   whether 24 fps looks even on a 60 Hz monitor. The app leaves the display's rate to the system.
8. **Load.** Ten minutes of 4K 60 fps with a LUT recorded and the monitor on: dropped frames
   (the app's notice), the heat level and the battery used, against the same without the monitor.
9. **AirPlay.** With a television chosen under Screen Mirroring, note what it shows.
10. **iOS 26.** The switch is not in Settings, and the monitor mirrors the iPhone.

### Container scan (issue #135)

Photivra Nope Camera writes temporary files in four folders of its own inside its temporary
directory, `tmp/NopeStaging` (a JPEG, and the second file of a RAW pair, while Photos adds it),
`tmp/NopeShare` (copies handed to the share sheet), and `tmp/NopeRecordingWhileLocked` or, with
Finish Saving While Locked off, `tmp/NopeRecording` (a video while it is
recorded, checked and saved). The app and the Lock Screen camera empty them
at launch, before the camera starts (`TemporaryFiles.sweep()`), and delete the files Photivra
Nope Camera 1.0.0 staged in `tmp` itself. `LeftBehindTests` covers the folders, the sweep and a
save that starts during it.

The container scan is a Debug-only screen. Launched with `-NopeContainerScan`, a Debug build
shows, instead of the camera, every file in the app's container and its App Group container,
read at launch before the sweep: the files the last session left, or the single row "Nothing
left behind". It leaves nothing out: below, in "Kept by the system", it lists the files the
system writes for every app, found by the scan in the Simulator and read on 2026-11-29 (the
launch and app-switcher snapshots in `Library/SplashBoard`, Metal's shader cache in
`Library/Caches/<bundle>/com.apple.metal`, UIKit's list of scene sessions in
`Library/Saved Application State/…/KnownSceneSessions`, the records of both containers, and SwiftUI's
restoration record of the window's scene, `Library/Saved Application State/…/<session>/data.data`
and `userInfo.data`, written although the app adopts no state restoration), and on a device the
dynamic loader's launch closure cache, `Library/Caches/com.apple.dyld/`; and in "Settings",
the `.plist` files in `Library/Preferences` and the Lock Screen camera's settings copy
(`Library/com.apple.SecureCapture/AppIntentContext.data`). A scene record counts as the system's
only while it holds nothing but the scene's identifier, and the settings copy counts as settings
only while it decodes to a settings snapshot with settings keys only, in its compressed form
(exactly the keys `z`, `n` and `c`) or 1.0.0's (the one key `values`); anything else is listed as
left behind. On a device the container is under `/private/var`, and the scan drops `/private`
from the container's path and from every file's before it makes a file's path relative, since a
file the app can't read keeps it. SwiftUI's `restorationBehavior(.disabled)`, which would stop the scene record, is
unavailable on iOS (iOS 27.2 SDK; macOS and visionOS only). The simulated drive of the UI tests
(`-NopeSimulatedDrive`) is a folder, `tmp/NopeSimulatedDrive`, which every launch of a Debug build
empties before the scan, since a real drive is outside the container; until 2026-12-26 its recordings
stayed in `tmp` and failed the scan of a later test. `-NopeSimulatedLeftover` leaves a file in each folder after the sweep, as a
save or share the app was closed during would.

`LeftoversUITests` runs the scan after a save in each format (RAW, HEIF, JPEG and both RAW
pairs), each format's session scanned on its own, and after a failed save, and shows that the
scan finds a leftover and that the next launch's sweep removes it. The Simulator's save pipeline stages no file, so on a device (device check 16
of `docs/plans/1.1.0.md`), with a Debug build: take photos in each format, including RAW pairs,
with the screen locking during a save; close the app during a save; then launch it with
`-NopeContainerScan` (`xcrun devicectl device process launch --device <device-id>
--terminate-existing com.photivra.nope.dev -- -NopeContainerScan`, with your build's
`NOPE_BUNDLE_IDENTIFIER`; the arguments follow `--`, as for the tag check) and record what it
lists. Compare it with the downloaded container (Xcode, Devices and Simulators, Download
Container), whose `Library/Saved Application State`, `Library/Caches` and `tmp` the scan also
reads.

### The status bar, Night Mode's time and battery, and Settings over the camera (issues #175, #176, #177)

Clean view hides the status bar and asks the Home indicator to hide; Night Mode does the same on
the camera and draws the app's own red time and battery in the band the bar leaves. One rule,
`SystemBarsRule` in `NopeCore`, decides both bars for the camera, the Last Photo viewer and the
camera screen's pages before the camera is ready (first run, camera access declined, no camera),
which keep the bar. `SystemBarsRuleTests` covers every row of the design's table
(`docs/design/release-1.1.md`, 30.2) and the top inset the camera keeps while the bar is hidden
(`KeptTopInset`: the larger of the inset measured with the bar in this window size and the current
one, forgotten when the window's size changes). The camera hides the bar only once that inset is
known for the window, so on a device whose safe area shrinks when the bar hides, the first layout
of Start in Clean View, and the first after a turn in clean view, still shows the bar. An inset
that is still there with the bar hidden is the island's or the notch's, not the bar's, so a window
size first seen with the bar hidden keeps it at once and the bar doesn't come back. Night Mode
never shows the bar to measure it: in a window size not measured yet (an iPad turned or resized)
it borrows the inset last measured with the bar in a window of the same height class, since the
bar's height doesn't change with the window's width or orientation and iOS hides the bar in a
vertically compact window (`UIViewController.prefersStatusBarHidden`). A borrowed inset is
replaced by the first measurement with the bar in that size; clean view alone keeps measuring.
Each screen keeps its own insets, so a screen opened later (the Last Photo viewer over the camera)
starts with the insets the screens before it measured with the bar to borrow, and in Night Mode
doesn't show the bar for its first layout either; it adds nothing for a borrowed inset until its
own window is measured (`aLaterScreenBorrows`).
Before this, a recording of the iPad Air 11-inch (M4) Simulator, iOS 27.2, showed the system's
white Wi-Fi symbol for about two frames at the start of the turn to landscape in Night Mode.
`testTurningIPadInNightModeNeverShowsTheStatusBar` samples SpringBoard's bar through three turns,
and the top band once the turn animation is over, and checks the turned picture against a fresh
launch; a moment of two frames is shorter than either sample, so the rule itself is unit tested
(`hidesStatusBarAfterATurn`). The first layout after the app starts in Night Mode still shows the
bar while it measures, as the launch screen does. Night Mode's
time and battery are drawn only once the bar is hidden, so the time is never shown twice.
`NightStatusTests` covers the time (12- and 24-hour locales, the hour cycle overriding the locale,
the locale's digits), the level in steps of 5%, a level that rounds to 0 shown as 5, charging,
plugged in at 100, the time alone when the level is unknown, the battery outline's bar and where
the two parts sit.

`SystemBarsUITests` sees the status bar by asking SpringBoard for it
(`XCUIApplication(bundleIdentifier: "com.apple.springboard").statusBars`), which the iOS 27.2
Simulator reports reliably as shown or hidden. The Home indicator can't be seen by a UI test; the
rule's unit tests and device check 31 cover it. Two Debug launch arguments fix what the indicator
shows:

| Argument | What it does |
| --- | --- |
| `-NopeSimulatedClock <HH:mm>` | Today at that time in place of the clock (`App/NopeApp/DebugTools/SimulatedClock.swift`) |
| `-NopeSimulatedDeviceStatus battery45`, `battery80Charging`, `fullPluggedIn`, `batteryUnknown` | 45% unplugged; 80% charging; 100% plugged in; a level the system doesn't report (`SimulatedDeviceStatus.swift`, besides the storage and low battery states) |

The camera's Night Mode screenshot checks in `LightAndNightModeUITests` count the status bar's
band too (`nonRedPixelsWithTheTopBand`); the checks of other screens still leave it out, and the
viewer's check will count it once the viewer hides the bar (group O, wave 3).
`SystemBarsUITests` also counts the pixels inside the indicator's frame: none may be other than
black or red.

**Settings over the camera on iPad (issue #177).** On iPad Settings is a popover beside the
camera. An accessibility audit run there made the camera lay itself out again: a log of the
camera's layout rule's inputs (window size, size classes, text size) on the iPad Air 11-inch (M4)
Simulator, iOS 27.2, showed the audit's text checks stepping the text size through every size,
the accessibility sizes included, even with the Dynamic Type check left out, and the camera
behind the popover switching from its column layout to its scrolling layout and back. The camera
now keeps the text size it had when Settings opened until Settings closes (`CameraScreen`). The
viewfinder's accessibility identifier names the camera's layout and counts its changes since the
camera appeared (`camera.layout.column.0`; counted without view state, so counting redraws
nothing), so
`testAuditBehindIPadSettingsLeavesTheCameraInPlace` sees a switch and back during the audit:
without the held text size it read `camera.layout.column.2` after the audit; with it, `.0`.
Settings' own list also moves under the audit's sweep: the row the test scrolled to was 332
points higher after the audit with the held text size and 405 without it (one run each), so its
exact scroll position isn't compared. At times the move takes the row past the popover's top
edge (the test failed on that check 1 run in 3), so the test scrolls back to the row before its
tap, and checks that the camera's layout identifier, picture and shutter are as they were.
`testProcessedMarkerSwitchHidesOnlyTheMarker` runs its audit before the tap again.

**The Details in Each File text at every size on a 375-point iPhone.**
`testChooseDetailsTextGrowsAtEveryTextSize` failed on an iPhone SE (3rd generation) Simulator at
the largest text size: "Location" not found. The header was below the sheet's lower edge (the
Remove All Optional Details row is 280 points high there), and the list makes no element for a row
it hasn't laid out; one drag brought it into view, whole, 83.5 points high. The test now drags the
list a short step at a time until the text exists.

On a device, device check 31 (clean view: the bars hidden and back by eye, the picture not moving,
Split View and Stage Manager, the Home indicator's fade and the first swipe Home, the system's
edge gestures with VoiceOver on, Settings over clean view) and device check 32 (Night Mode in a
dark room, 12- and 24-hour time, charging and not, plugged in at 100, Low Power Mode, held
sideways, the largest text size and the Large Content Viewer, a sheet over the camera, and
whether the Lock Screen camera can hide its bar) of `docs/plans/1.1.0.md`.

### The clean-view swipe in the empty area, and the guide's Hide the Controls page (issues #166, #174)

The swipe that hides and shows the controls on the picture also works in the empty area below
the picture, or beside it in the iPad's column layout (`docs/design/release-1.1.md`, 30.1). It is
a clear layer behind the controls (`CleanViewSwipeArea` in `CameraReadyView.swift`), so a touch
that starts on a control, or on its 44-point target, is the control's. The layer uses the
picture's rule (`ViewfinderTouches.cleanViewSwipe`: at least 60 points, more vertical than
horizontal) and sends the picture's action. It takes nothing that starts above the picture's top
edge, in the bottom 24 points of the window or on the shutter (an unavailable shutter takes no
touch of its own), and it is off in the scrolling layout, while Q is
open, while a dial or the exposure control is open, and while a sheet of the camera is presented.
`CleanViewSwipeTests` covers the rule and the area's edges.

`CleanViewSwipeUITests.swift` drags from points worked out from the controls' frames: a swipe down
then up in the shutter row's space between the shutter and Q (on iPad, below the picture) hides
and shows the controls with the picture in place; a short or sideways drag there does nothing; a
swipe that starts on Q, the shutter or Last Photo, and in clean view a swipe up that starts on the
shutter, doesn't change clean view, nor does one that starts on the shutter while the camera is
paused for heat and the shutter is unavailable, or on the Telephoto button or Switch Camera while a
countdown makes them unavailable; a swipe from the bottom margin doesn't either (if the system
takes it as the Home gesture, the test brings the app back first); the swipe is off while Q is
open; a swipe from a drive word's target doesn't toggle, and a sideways drag on the drive strip is
the strip's; and the scrolling layout still scrolls. The guide's page is covered by `GuideTests`
(the order, nine pages and eight where picture styles aren't offered, the page's text, the link's destination, "Page 9 of 9" and "Page 8 of 8") and `GuideUITests.swift`
(page 5 of 9 after Lenses, the reading order,
the link opening Settings at Start in Clean View, the largest text size and Night Mode, with
audits).

On a device, device check 31 of `docs/plans/1.1.0.md` adds the swipe in the empty area with one
hand, on an iPhone and an iPad, and that it never sets off the Home gesture.

## The C2PA library and the networking check

`NopeSigning` links the C2PA library built from source with every network feature off. It comes
from its own repository,
[c2pa-swift-offline](https://github.com/Shackelford-Creative/c2pa-swift-offline) (issue #401), as a
Swift package: SwiftPM downloads its published, checksummed build. That repository's CI builds the
library from source, checks its licences, that the build equals the published checksum, and that
the library and an iOS binary linking its wrapper hold no networking code; its
`docs/BUILDING.md` shows how to build it yourself. Here:

```sh
scripts/test-check-no-networking.sh
```

CI's `release-checks` job builds `Tools/NopeSigningLinkCheck` and the app in Release for a device
and runs `scripts/check-no-networking.sh` on both, with no exceptions; for the app it checks the
app binary, both extension binaries (`NopeCaptureExtension`, `NopeControls`, which also draws
the Live Activity) and the embedded Apple Watch app (`Watch/NopeWatch.app/NopeWatch`).

## Checking signatures

The unit tests in `Tests/NopeSigningTests` sign synthetic DNG, HEIF and JPEG files with a
software key and validate them with the C2PA library's reader, offline: the hash binding and
claim signature are valid, the only failure is `signingCredential.untrusted`, and a one-bit
change in the image data or in the claim makes the file invalid. They also check that signing
adds only the Content Credentials store (`docs/PRIVACY.md`, "Content Credentials").

They also open every signed file in ImageIO, as Photos and other apps do: it must report the
file's own type (`com.adobe.raw-image`, `public.heic` or `public.jpeg`) with exactly one image
(`signedFileOpensInImageIOAsItsTypeWithOneImage`, and `ReadBackTests` runs the app's own
`ImageIOReadBack`). The synthetic DNG is 256 × 256 pixels because ImageIO doesn't recognize the
same DNG as a DNG at 200 × 200 or smaller (macOS 27, 2026-11-14), and a test needs an unsigned
DNG that ImageIO opens to show the signed one still does.

### Signed recordings (issue #22)

`RecordingSigningTests` signs small synthetic movies in every video format from file to file and
validates them the same way: the hash and the signature are valid, a one-bit change in the media
makes the file invalid, and the media is where the moved offsets say.
`MovieManifestSlotTests` changes random bytes of a movie's headers and checks that a damaged file is
refused or moved, never a crash. `RecordingSaverTests` covers what is saved when the copy isn't
signed, has no room or holds anything but the added box.

Real files, checked on Linux on 2026-12-23 with the same sources (Swift 6.2, c2pa-rs 0.92.9) and not
part of the tests: HEVC with AAC sound and ProRes 422 HQ with PCM sound, made with ffmpeg, with
`moov` before and after the media. Every signed copy validated, had only the one box more
(12,089 bytes), and decoded to the same picture and sound. A ProRes file of 4.9 GB took 9.3 seconds,
with 140 MB of memory at most for the whole test process. These are not device measurements.

Not checked yet: a recording from the camera, and that Photos and QuickTime Player play the signed
file. That is part of the 1.3.0 plan's device check VS3.

### Signed DNG and ImageIO

**How it was found (issue #66).** On an iPhone 16 Pro Max (iOS 27.2.1) with every metadata item
on, the RAW and HEIF passed the read-back before signing, but after signing the DNG,
`CGImageSourceCreateWithData` reported `public.tiff` with 0 images instead of
`com.adobe.raw-image`, so the read-back rejected it and nothing was saved.

**Cause.** The C2PA library's own DNG writer (c2pa-rs 0.92.0) writes a new IFD0, the old tags
plus tag 52545, at the end of the file and points the header at it; the old IFD0 stays in the
file unreferenced. Reproduced on a Mac with c2patool 0.28.6, on a camera DNG and on the
synthetic one: ImageIO reports `public.tiff` for the signed file. On the camera DNG, moving IFD0
to the end of the file is enough to cause it, with no store at all, and inserting tag 52545 into
IFD0 where it is keeps `com.adobe.raw-image` (macOS 27, 2026-11-14).

**Fix.** The app inserts the entry into IFD0 in place and appends the store
(`DNGManifestSlot`), then signs with the C2PA library's data-hash workflow: a placeholder store
of the final size, the hash over the file with the store excluded, and the signed store written
over the placeholder (`ContentCredentialsSigner.embedInDNG`). The tests check that every value in
every directory is unchanged after the insertion, in both byte orders, with IFD0 first or last,
SubIFDs, EXIF, GPS and interoperability directories, a chained IFD1 and SHORT offsets, plus 400
seeded random layouts and damaged files (`DNGManifestSlotTests`), and
`theLibrarysOwnDNGWriterMakesAFileImageIOCantOpenAsDNG` records the library's behavior, so a
library update that changes it is noticed. Checked by hand on 2026-11-14: c2patool 0.28.6
reports `Valid` for the signed synthetic DNG, HEIF and JPEG files of every kind from the tests
(`assertion.dataHash.match` for the DNG and JPEG, `assertion.bmffHash.match` for the HEIF), with
`signingCredential.untrusted` the only failure, and ImageIO on macOS 27 opens each as its own
type with one image. A DNG from the camera is signed this way only on a device (`docs/PRIVACY.md`,
"Device checks").

**Safety net.** If a signed file still fails the read-back for any reason, `PhotoSaver` saves
the unsigned file, which passed the read-back first, and the status says "Saved. Not signed: the
signed file didn't pass the check." An unreadable file is never saved.

### Checking a signed file by hand

To check a signed file by hand, use [c2patool](https://github.com/contentauth/c2patool) on a Mac
(a local tool only; it isn't a project dependency):

```sh
c2patool photo.dng             # the manifest and its validation report
c2patool photo.dng --detailed  # also the claim and the hash exclusions
```

Expect `"validation_state": "Valid"`, with `signingCredential.untrusted` as the only failure.
The anonymous per-photo certificate isn't on any trust list; that is by design.

The software key is compiled only for the Simulator. To confirm it isn't in a device build:

```sh
xcodebuild build -scheme NopeKit-Package -destination 'generic/platform=iOS' \
  -configuration Release -derivedDataPath DerivedData-device CODE_SIGNING_ALLOWED=NO
nm "$(find DerivedData-device/Build/Products/Release-iphoneos -name NopeSigning.o)" | grep -c Simulator   # 0
```

## Tag check (metadata dump from a real device)

The tag check lists every metadata tag in real files captured on an iPhone or iPad, so the
privacy list in [`PRIVACY.md`](PRIVACY.md) is based on what the device actually writes (issue
#1, step 2). It has two parts: a debug-only capture mode in the app, and a tag dumper that runs
on a Mac.

### Each new iOS and iPadOS version

The read-back fails closed for a tag a new iOS version adds, but nothing fails closed for a new
processing switch. On each iOS and iPadOS beta and major release, as well as the tag check below,
read the new SDK's `AVCapturePhotoSettings.h`, `AVCapturePhotoOutput.h`, `AVCaptureDevice.h` and
`CIRAWFilter.h` for any new processing, fusion, distortion correction or RAW decoder setting, and
check that `ProcessingSwitches.bayerRAWPhoto(_:)` and `NeutralDevelopment` set each one to its
least-processing value.

### Entry sweep (1.3.0, to be run)

From 1.3.0 Photivra Nope Camera keeps a photo or a video whose file holds an entry its policy
doesn't name, marks the entry "Not recognized" on Every Tag and says so once after saving. The
sweep makes the lists complete before a release, so that a person is told only about an entry a
later iOS version adds. It is a release step: 1.3.0 is not released until it passes.

1. **SDK comparison, on each iOS and iPadOS beta and major release.** Compare the new SDK's
   ImageIO image property keys (`CGImageProperties.h`) and AVFoundation metadata keys and
   identifiers (`AVMetadataIdentifiers.h`, `AVMetadataFormat.h`) with the previous version's:
   `scripts/sdk_metadata_keys.py` lists the names the newest installed SDK declares that
   `security/sdk-metadata-keys.txt` lacks, and fails while there is one. Each new name is placed:
   allowed, under a switch, or blocked; then `scripts/sdk_metadata_keys.py --write` writes the list
   again, in the same pull request. The list is first written on the Mac for 1.3.0 (to be done).
   After a change to the package's lists, `NOPE_WRITE_FILE_DATA=1 swift test --filter
   FileDataDocumentTests` writes `docs/file-data.json`, the published list, again.
2. **Simulator check, on each installed iOS version.** Save a HEIF and a JPEG copy, a video with a
   LUT, a time-lapse and a video the app copied to remove an entry, and list the entries marked
   "Not recognized". The Simulator has no camera, so it shows neither a RAW nor a recording.
3. **Device sweep.** On every device the release is tested on, an iPad among them, take one photo
   in each photo format and one video in each video format, size and frame rate the device
   offers, with every switch off and again with every switch on. For each file, list the entries
   marked "Not recognized", with the format only, never a value. A Debug build launched with
   `-NopeDeviceSweep` does it by itself (`App/NopeApp/DebugTools/DeviceSweep.swift`), through the
   app's own camera and save pipeline: it writes the names to `Documents/DeviceSweep/report.json`
   inside the app, adds nothing to Photos and deletes each video once it is checked, so removing
   the app leaves nothing on the device. `-NopeDeviceSweepShort` takes one frame rate for each
   format, and `-NopeDeviceSweepLocation` adds the location. Formats that need a drive or Pro Video
   Storage are listed, not recorded. Copy the report as the tag check's files are copied (below).
4. **Blocked names first.** Compare the entries of the files that were refused with the names the
   package always blocks (`MetadataField.knownIdentifiers`, `MovieMetadataField.knownIdentifiers`,
   the blocked blocks of `MetadataVerifier`). A blocked name that iOS itself writes stops every
   file of that kind from saving, so it is settled before anything else: moved under a switch,
   or kept blocked with the format withdrawn.
5. **Place every unrecognized entry.** Each entry of step 3 is read (what it holds, whether it
   differs between two recordings and between two devices) and placed: allowed, under a switch,
   or blocked. The sweep passes when no file of any format holds an entry marked "Not
   recognized".
6. Rerun steps 1 to 5 on each iOS and iPadOS beta.

Where the read-back doesn't look, the sweep can't either, and Every Tag says so: the data inside
video frames, and bytes of a photo that no tag points to.

### What the capture mode does

The code is in `App/NopeApp/DebugTools/` (`TagCheckScreen.swift`, `TagCheckRunner.swift`,
`TagCheckReport.swift`), wrapped in `#if DEBUG`. It is compiled only in the Debug
configuration, and Release builds contain none of it. It runs only when the app is launched
with the `-NopeTagCheckRun` launch argument, or from an armed run (below).

The tag check drives the app's own capture backend (`AVFoundationCaptureBackend`) through the
`CaptureBackend` API only, the same instance the camera screen would use. It creates no capture
session, input or output of its own, and adds no video data output: the one session belongs to
`SystemCaptureHardware` in `NopeCapture`. So the files are exactly what the app captures, with
the backend's processing switches (`CapturePolicy`), photo settings (`PhotoSettingsFactory`),
setup order and blank-picture check.

1. It asks for camera access if it hasn't been decided (tap Allow once).
2. It asks the backend for the lenses (`deviceCapabilities()`): every physical camera, never a
   virtual multi-camera device.
3. For each lens, through the backend:
   - `startSession` with a Bayer RAW request switches to the lens (the backend replaces the
     camera input inside one configuration on the same session); after 2 seconds, so
     continuous auto exposure, focus and white balance can converge, `capturePhoto` takes a
     RAW-only DNG;
   - `startSession` with `CaptureRequest(lens:format:)` and the lens's processed fallback
     re-prepares the photo output for HEIF on the same running camera; after 0.5 seconds,
     `capturePhoto` takes the `.speed` HEIF (JPEG if the lens has no HEVC).

   A lens without a Bayer RAW format gets only the processed photo, and its report says so.
   The screen shows the backend's own viewfinder (its preview layer) while the lenses run.
4. At the end it calls `stopSession()`, which stops the session and tears it down in order
   (below) before the summary is written.
5. It writes, per lens, `<lens>-raw.dng`, `<lens>-speed.heic` and `<lens>-report.json` (device
   model identifier, OS version, the lens's published capabilities, and for each file the
   format, size, dimensions, the exposure duration and ISO read before the capture, every
   ImageIO property dictionary of the file, its decoded `luminance` and its
   `unaccountedByteCount`: the bytes nothing in the file points to and no reader reads, such as
   a name in a HEIF's item table, counted as for a copy shared without details
   (`CopyImageData`)), and a `summary.json`. The read-back of a saved photo doesn't count these
   bytes; record the counts of each run here before a rule is made of them.
   A capture the backend rejected as blank is reported as `failed: blankPicture`.

Earlier versions also wrote a metadata-stripped DNG (`fileDataRepresentation(with:)`), one live
video frame per lens and `AVCapturePhoto.metadata`. They needed their own session per lens
with an extra video data output, which is what left the camera service stuck (see "Black
frames"), so they were removed. The tag dumper reads the same metadata from the files.

Lens names are `back-wide`, `back-ultrawide`, `back-telephoto`, `front-wide` and so on. Every
file goes to the app's `Documents/TagCheck/` folder, with complete file protection; each run
replaces the folder. The screen lists each step, and the same lines are logged with `Logger`
as private values. No location is requested and no GPS metadata is supplied.

Writing photos to the app's container is acceptable here only because this is a debug tool.
Release builds never write photos to the container: photos go from memory to Photos (AGENTS.md,
"Photos never linger").

### Running it

**Check first that no Mac is viewing the phone's screen** (no viewing icon in the Dynamic
Island): while one is, every app other than Apple's Camera gets blank frames (see "Black
frames").

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and set your own team ID.
2. Install a Debug build. Open the app normally from the Home Screen once and check that the
   viewfinder shows the scene.
3. Launch the tag check. In Xcode: Product › Scheme › Edit Scheme › Run, keep the Build
   Configuration at Debug, add `-NopeTagCheckRun` to "Arguments Passed On Launch", and run. From the
   command line:
   ```sh
   xcrun devicectl device process launch --device <device-id> --terminate-existing \
     com.photivra.nope.dev -- -NopeTagCheckRun
   ```
   Arguments after the bundle ID must follow `--`; without it `devicectl` parses `-Nope...` as
   its own options and does not launch the app.
4. Point the phone at a well-lit scene, and keep it still until the list says "Finished".
5. Keep the device unlocked (the files use complete file protection) and copy the folder to the
   Mac:
   ```sh
   xcrun devicectl device copy from --device <device-id> \
     --domain-type appDataContainer --domain-identifier com.photivra.nope.dev \
     --source Documents/TagCheck --destination TagCheckOutput
   ```
   `xcrun devicectl list devices` shows the device identifier.
6. Open the app normally again and check that the viewfinder still shows the scene.
7. Dump the tags:
   ```sh
   swift scripts/dump-tags.swift TagCheckOutput
   ```

### Checking that frames are exposed

Every file is decoded on the device (`CIRAWFilter` for DNGs, `CIImage` otherwise) and
measured. In each `<lens>-report.json`, `captures.<file>.luminance` has:

- `meanLuma`, `minLuma`, `maxLuma`: Rec. 709 luma of the sRGB-encoded image, 0 to 1;
- `looksBlack`: the mean is below 0.01;
- `looksFlat`: the whole image is within one 8-bit step, a constant fill;
- `maxRed`, `maxBlue` and `looksZeroFilled`: a zero-filled YCbCr buffer decodes as a green
  field with no red or blue anywhere, which can pass the mean test.

The status list and `summary.json` say "done, but the image looks black or flat" for such a
file. For a lit scene, expect all three flags to be `false`, a `meanLuma` well above 0.01 and a
`maxLuma` above `minLuma`, and the HEIF's `{Exif}` `ExposureTime` and `ISOSpeedRatings` not 0.
The thresholds are tool settings, not platform values.

### Black frames

**Symptom.** On an iPhone 16 Pro Max (iOS 27.2.1), every tag check run produced zero-filled
buffers on every lens and output: the Bayer DNGs were a constant fill (all 16 tiles identical,
the lossless-JPEG data one repeated byte, decoded mean exactly 0), the 15 KB `.speed` HEIFs
decoded to a green field (a zero YCbCr buffer) with no `ExposureTime` or ISO, and every
sampled luma byte of the video data output frames was 0. At the same time the session reported
running, frames arrived at the exposure's rate, `captureReadiness` was `.ready`, and auto
exposure metered the room normally (for example 1/60 s, ISO 134, −0.06 EV).

**Cause (confirmed 2026-11-12).** A Mac was viewing and controlling the phone's screen. While
such a session runs, the Dynamic Island shows a purple screen-and-person icon, and Settings
shows "“MacBook Pro” is viewing and controlling this iPhone" with a **Stop Session** button.
During the session, every app other than Apple's Camera got blank frames, including other
camera apps from the App Store, while the session ran normally and auto exposure followed
the room. Tapping **Stop Session** brought the app's live viewfinder back at once, with no code
change and no restart, and the next tag check produced real images on every lens. The session
started while the phone was connected to the Mac for development builds; which Mac feature
starts it has not been isolated. No Apple documentation found describes the blanking.

**Before any camera test on a device:** check that the Dynamic Island shows no viewing icon.
If it does, tap it, then **Stop Session**. Stopping it also unpairs the Mac; plug the phone in
again and tap **Trust** to install builds.

**Earlier diagnosis, now superseded.** Before the cause was found, the blank frames were blamed
on the old tag check's pipeline (a separate `AVCaptureSession` per lens, an extra
`AVCaptureVideoDataOutput`, and a bare `stopRunning()`), because a phone restart sometimes
seemed to clear them. That was not confirmed: after a restart, the main-branch build, a fresh
bundle identifier and a session with none of the app's settings were all blank while the viewing
session ran. The changes below are kept because they are simpler and safer, not because they
fixed the blank frames.

**Changes kept from the earlier diagnosis.**

- The tag check now uses the app's backend and its single session (above). It builds no
  sessions and no video data output.
- Teardown is strictly sequential everywhere a session stops: `SystemCaptureHardware.stop()`
  and the probe call `stopRunning()` on the session's own serial queue, which "is synchronous
  and blocks until the receiver has completely stopped running" (`AVCaptureSession.h`), then
  remove every input and output in one configuration, and only then return. The backend's
  `stopSession()` awaits that, so nothing configures or starts the session while it is
  stopping. The backend never creates a second session.
- **Stuck-camera detection** in the real backend. After every capture, `SystemCaptureHardware`
  reads 128 bytes (two adjacent bytes at 64 evenly spaced places) from the photo's pixel
  buffer, and `PictureCheck` (tested) calls it blank when they are all equal: a sensor readout
  always has noise, a zero or constant fill never does. `AVFoundationCaptureBackend` then
  drops the photo and throws `CaptureError.blankPicture`. `CameraModel` stops and restarts the
  session once and retakes the photo; if that is blank too, it moves to
  `SessionStatus.noPicture`, which the camera screen shows as "The camera isn't sending a
  picture." with the shutter disabled (another lens
  tries again). The check runs on the photo, not on preview frames: the backend has no video
  data output, and adding one to the pipeline under suspicion, and processing frames ahead of
  need, was ruled out. `AVCapturePhoto.pixelBuffer` is documented as `nil` for compressed
  formats, so a HEIF or JPEG photo (a lens without Bayer RAW) isn't checked and counts as a
  picture. That the RAW-only DNG capture does carry its pixel buffer is an assumption from the
  documentation, not yet confirmed on a device; if it is `nil`, the check is skipped, never
  falsely triggered. The restart-and-retry logic and the message are unit- and UI-tested
  (`CameraModelTests`, the `blankPicture` scenario); the trigger itself can only be seen on a
  phone that delivers blank frames.

### Debug runs for diagnosis

These Debug-only tools stay for future diagnosis. **Before a run, check that no Mac is viewing
the phone's screen** (above), and open the app normally first to check the viewfinder: a run while
the camera picture is blanked gives blank frames whatever the pipeline, and proves nothing.

- `-NopeCameraProbe` runs the simplest pipeline from Apple's sample flow
  ([Setting up a capture session](https://developer.apple.com/documentation/avfoundation/setting-up-a-capture-session),
  [AVCam](https://developer.apple.com/documentation/avfoundation/avcam-building-a-camera-app)):
  its own session with the `.photo` preset, `AVCaptureDevice.default(for: .video)`, a
  full-screen preview layer, a video data output and one default HEVC photo, then the same
  sequential teardown. The app's backend never starts in that launch. It writes
  `probe-report.json`, `probe-frame.jpg` and `probe-photo.heic` to `Documents/TagCheck/`, with
  the app and scene activation state, authorization, `isInterrupted`, every interruption or
  runtime-error notification, `isSuspended`, multitasking camera access, the exposure state,
  the photo's `{Exif}`, the decoded luminance and the raw luma-plane bytes of the frame.
  `-NopeProbeNoVideoOutput` leaves out the video data output; `-NopeProbeFrontCamera` uses the front
  camera.
- `-NopeArmDebugRun tagcheck` (or `probe`) only stores the run and shows a message. The next
  launch from the Home Screen performs it once and clears it.
- `-NopeSimulatedHardwareButton` (UI tests): each `notify_post` of
  `com.photivra.nope.debug.simulatedHardwareButton` is a hardware shutter press and release
  (`SimulatedHardwareButton`), which the Simulator can't make.
- `-NopeNoSavePreviews` makes the launch's saves make no preview for the Last Photo viewer, to
  measure what previews cost a burst ("Burst rate" above). Debug builds also mark each preview
  as a "Save preview" signpost interval.

Pass every argument after `--`, for example
`xcrun devicectl device process launch --device <device-id> --terminate-existing com.photivra.nope.dev -- -NopeCameraProbe -NopeProbeFrontCamera`.

### The tag dumper

`scripts/dump-tags.swift` uses only Foundation and ImageIO; it reads local files and never
uploads or fetches anything. For each DNG, TIFF, HEIC or JPEG file it prints:

- every ImageIO property dictionary (`CGImageSourceCopyPropertiesAtIndex`), including
  `{MakerApple}`, `{Exif}`, `{TIFF}`, `{DNG}`, `{GPS}` and `{IPTC}`, and every XMP tag
  (`CGImageSourceCopyMetadataAtIndex`, enumerated recursively);
- for DNG and TIFF, a walk of the file's TIFF structure: every entry's tag ID and name (TIFF
  6.0, EXIF 3.0 and DNG 1.7 names, "Unknown" otherwise), type, count and a short value preview,
  following SubIFDs, the EXIF IFD, the GPS IFD and the interoperability IFD.

It writes the same report as `tags-report.txt` and `tags-report.json` in the input folder, or
in the folder given with `--out`. `--redact` replaces serial numbers, unique IDs, owner names,
maker note contents and the location, wherever the file holds it (EXIF GPS, XMP and IPTC), with
`<redacted>`, for sharing a report. A redacted report still names the device and the time.

**Never commit captured files or tag reports.** They contain the device's serial numbers and
unique IDs. `.gitignore` ignores `TagCheckOutput/` and `tags-report.*`; keep the output there.
Post only redacted reports, and only the tag lists, in issues and pull requests.

`scripts/test-dump-tags.sh` tests the TIFF walker against synthetic TIFF files built in memory:
both byte orders, every pointer IFD, redaction, and truncated, corrupt and looping input. It runs
in the `unit-tests` CI job.
