# Group MA: Help in the app, the reader (#190)

Branch `n110-MA`, from `int-1.1.0` at `883a567` (T1, B, MT, MS and 64 of MW's topics merged).
Plan: [1.1.0.md](../1.1.0.md), 3.62, 5.4e (row MA), 5.9 (MA's added files); design:
`docs/design/manual-1.1.md` (on `plan-1.1.0`), sections 4, 9, 12, 14, 19 and 20 (20.1 to 20.3,
20.7 to 20.9); decisions M1 to M16 and 76 as decided. Wave 1: Help has no entry point yet; a
Debug launch argument opens it, for the UI tests.

## What changed

- **`Sources/NopeCore/Manual.swift`** (new): the model of the bundled file, format 1 of
  `manual/FORMAT.md`: groups, topics, blocks (heading, paragraph, note, steps, bullets, figure),
  spans, the A to Z and the help map; `Manual.decode(from:)`, which refuses another format and
  unknown blocks; the lookups (`topic(_:)`, `group(_:)`, `topic(forScreen:)`, `entries(for:)`,
  `position(of:)`); a block's and a topic's search text by the rule of `manual/FORMAT.md`.
- **`Sources/NopeCore/ManualSearch.swift`** (new): the scan of 20.3. Words split at white space;
  every word first, then any word (Settings search's rule); the match ranked title, entry or
  keyword, heading, text; topics a device lacks last; then the groups' order. The line: the
  summary, the heading, or the sentence cut at a word to 120 characters with "…". Where a result
  opens: the entry's or the heading's anchor, or the heading above the sentence. Nothing stored.
- **`Sources/NopeCore/ManualTopicID.swift`** (new): `ManualTopicID`, and `HelpScreen`, the fixed
  list of the `screen` namespace: `everyTag`, `comparison`, `cameraAccess`, `warning`,
  `guideLastPage` (which opens Help's home page, not a topic). The share step and summary (#132)
  and the Lock Screen notice (#134) are added with those screens (hand-offs).
- **`Sources/NopeUI/`** (new files): `ManualHomeView.swift` (home, page routing, the device's
  capabilities by name, the bundled file decoded once, the picture provider, `ManualReader` and
  `ReaderStart` for the Debug argument, the unreadable state), `ManualGroupView.swift`,
  `ManualTopicView.swift` (topic, blocks, steps, links, setting buttons, All Help Topics),
  `ManualIndexView.swift` (A to Z with the system's section index), `ManualSearchResults.swift`
  (results, the In Settings section, no result, the announcement, the search field with its red
  Night Mode form), `ManualFigure.swift` (picture, missing picture, full-screen zoom),
  `ManualText.swift` (strings R1, R2, R4 to R22).
- **`Sources/NopeUI/Resources/Manual/en.lproj/manual.json`** (new): the output of
  `scripts/build-manual.py`. SwiftPM's `.process("Resources")` already takes it (it lands in
  `NopeKit_NopeUI.bundle/en.lproj/manual.json`): **no line in `Package.swift`**.
- **`App/NopeApp/DebugTools/SimulatedHelp.swift`** (new): `-NopeSimulatedHelp <place>` and
  `-NopeSimulatedHelpFile <fixture>` (docs/TESTING.md, "Help in the app").
- **`App/NopeApp/NopeApp.swift`**: one line in the Debug block (its own commit; see hand-offs).
- **`scripts/manual_tool.py`**: the skip for a missing app file is removed; the namespaces
  `camera` (CameraPointer.all), `drive` (DriveWord), `intent` (structs that are an AppIntent),
  `warning` (CameraWarnings.builders) and `screen` (HelpScreen); a summary is 70 to 150
  characters (20.6); `--touched` knows the new namespaces.
- **`scripts/test-check-manual.sh`**: not in MA's list, changed because the two rule changes broke
  its fixture (summaries under 70 characters, the passing case for a missing app folder): the
  fixture's summaries are longer, the missing folder now fails, and new cases for the lower
  limit, exactly 70 characters, and each new namespace (164 cases). MP has the file in wave 4.
- **`docs/TESTING.md`**: "The manual" (the namespaces, the required file, the summary's limits)
  and a new "Help in the app" (the tests and the Debug arguments).

## Choices where the design left a detail open, or where it couldn't be built as drawn

1. **Headings are rows, not section headers** (20.1 said section headers). As headers, a topic
   couldn't open at a heading (`ScrollViewReader` doesn't scroll a list to a header), and the
   audit reported "Dynamic Type partially unsupported" on them. Each heading is the first row of
   its section, in the headline style, a header for VoiceOver. **Accepted by the owner
   (2026-11-30); design 9 and 20.1 are updated at integration.**
2. **Titles:** inline in the navigation bar, and the whole title drawn as the first row of each
   topic and group page (headline, header trait, wrapping), so nothing is cut (**owner,
   2026-11-30**). The large title is drawn by the system outside Night Mode's red: the night pixel
   test found white in it; Settings' pages are inline for the same reason.
3. **The A to Z's section index is the system's** (`sectionIndexLabel`), left out at
   accessibility text sizes (**owner, 2026-11-30**). The audit reports its 15-point hit area and
   its letters' contrast; `ManualUITests` sets aside only those two finding types on the element
   "Section index". In Night Mode its letters measured red (no non-red pixel).
4. **Links inside a sentence** are `AttributedString` links with an address of the view's own
   (`nope-help:topic/<id>#<anchor>`, `nope-help:setting/<id>`), handled by the topic's
   `openURL` action in place. No URL scheme is registered (no `CFBundleURLTypes`) and nothing
   leaves the view; each link is also a VoiceOver custom action. `check-security.sh` passes.
5. **Opening a setting** uses the existing `openSettingsAt` environment action. In the Debug
   reader it opens Settings in a sheet over Help, at the setting.
6. **Help's search field** is the reader's own modifier (`ManualSearchField`), because the
   shared `nightSearchable` gives the system field no prompt: system field with "Search Help",
   red field with "Search" and the VoiceOver name "Search Help".
7. **The "In Settings" rows** are drawn as Settings search's rows (same words, place and VoiceOver
   label), in the reader's file: `SettingsSearchResults.settingRow` is private to
   `SettingsSearch.swift`, which isn't MA's.
8. **Pictures:** the default provider finds a file of the module and draws it with SwiftUI's
   `Image(_:bundle:)`. No picture is captured yet, so drawing a bundled HEIC is **not verified**
   (group MP's first capture). The Debug fixture's shown picture is drawn by the Debug tool.
9. **R11 and R12** use the iPhone words as the key; the catalog's iPad variation comes with the
   strings at integration. Until then the iPad shows the iPhone words; the UI tests check the
   words both share.
10. **R15** is one plural key ("%lld results", the catalog's one/other variants at integration)
    and "No results". Announced 0.5 s after the last change, once for each search.
11. **Done** is on Help's first page, as on Settings' first page; a page pushed above it (All Help
    Topics) has Back. The full-screen picture's Done has a 44-point target.
12. **The coverage test's awaiting lists** (`ManualCoverageTests.awaitingTopics`,
    `awaitingScreens`) hold what the committed manual doesn't name yet. An item that becomes
    covered fails until it is removed, and a new identifier in neither list fails. **Owner,
    2026-11-30:** allowed now, empty before the release: `scripts/check-manual.sh --release`
    fails while either list holds an identifier (`check_awaiting` in `scripts/manual_tool.py`,
    with its case in `scripts/test-check-manual.sh`). **The rule** (docs/TESTING.md, "Help in the
    app"): a group whose merge adds a setting, control, drive mode, Q tile, action, warning or
    screen adds its identifier to the awaiting list in that merge; group MW removes it when a
    topic names it. The merge of `int-1.1.0` (C, #128) added `settings.shutterSound` and
    `settings.honesty.shutterSound`.
13. **Pro Tools rows:** the namespace `proTools.<row>` reads each row's accessibility identifier
    `"proTools.<row>"` in `ProToolsSheet.swift` (scripts and coverage test); no row has one yet
    (hand-off to integration). **Names the code draws:** `{code:Name}` (`CODE_NAMES` in
    `scripts/manual_tool.py`) for "Q" (`LensRow.swift`) and "AE/AF" (`FocusAids.swift`); a renamed
    one fails the check. Lens labels ("0.5×") are worked out for each device and stay bold words.
14. **The app's file is format 2** (review #3): it leaves out what the reader never reads (each
    topic's `hash`, `kind`, `platforms`, `since`; empty lists; an absent need), writes a span of
    plain words as a string and a one-span paragraph as `text`. The site builds from the full
    parse (`load_manual`), and `--site` compares the site with that parse, so the drift check is
    unchanged. `manual/FORMAT.md` is updated.
15. **Review fixes (2026-11-30):** the page opens at its heading once (#1); the full-screen picture
    is laid out at the fitted width times the zoom, so it pans to every edge, with a zoom-and-pan
    UI test (#2); the caption is the picture's accessibility value, also for the missing picture
    (#5); a step contains its elements and its first sentence reads "Step n of m, …" (#6); an A to
    Z entry `= camera.<id>` shows that control's place (#8); a topic ranks at its best place that
    holds any word (#9); each topic's search texts are worked out once when the file is decoded,
    and a keystroke searches once (#10); the A to Z's no-result state has no second A to Z (#14);
    `ManualRowLabel` leaves out a `nil` line (#15); the right-to-left test checks the header's
    side (#16); a Night Mode change clears a search (new test). The search time limit of 50 ms is
    a device check; the Simulator test allows 250 ms (#11).

## Strings

New, through `ManualText` with translator comments, **not yet in `Localizable.xcstrings`** (plan
5.4e: added at integration): R1 "Help", R2 "Search Help", R4 "What do you want to do?", R5
"A to Z", R6 "Every feature and setting", R7 "The quick tour", R8 (Honesty table) "Help is part
of the app. It works without a connection. It describes version %@.", R9 "Related" (key
"Help: Related"), R10 "Open %@ in Settings", R11 "This iPhone doesn't have this feature." (iPad
variation), R12 "Not on this iPhone" (iPad variation), R13 "See %@", R14 "Help Topics", R15
"%lld results" (plural) and "No results" (key "Help search: No results"), R16 "No Results for
“%@”", R17 "Check the spelling, or look in the A to Z.", R18 "Step %1$lld of %2$lld" and, for VoiceOver, R18 with the step's text (key "Help step: %1$@, %2$@", default "%1$@, %2$@"), R19 "All
Help Topics", R20 "Help Couldn't Be Opened", R21 "Update the app, or read the same topics at
nope.photivra.com/help.", R22 "Shows the picture larger.". Existing strings used as they are:
"Done", "Search", "In Settings", "How to Use nope.", "Opens the guide.". R8 is an H string for
the Honesty review (claim C4).

## Size

The bundled file is **168,156 bytes** (164 KB) for the 64 topics in the output today (format 1
was 190,013 bytes), within the 250 KB text budget; at about 2.6 KB a topic, 80 topics would be
about **210 KB**. No budget was raised. No pictures yet. Code: not measured.

## Tests

Run on this Mac, iOS 27.2 Simulator, Xcode 27.2, Simulator slot 3 (`n110 slot3 iPhone`,
`n110 slot3 iPad`), with other groups' runs on the Mac at the same time. Final tree: after the
merge of `int-1.1.0` at `57ef8cc` and the review fixes of 2026-11-30.

- `build-for-testing`, scheme `NopeApp` (app, extensions, watch app, UI test bundles): passes.
- Unit tests, scheme `NopeKit-Package`, with coverage and the atomic counters, on `n110 slot3
  iPhone`: 1,874 tests pass on the first run (337, 56, 35, 1,294 and 152), the new ones included
  (`ManualTests`, `ManualSearchTests` in NopeCoreTests; `ManualCoverageTests`, `ManualFactsTests`
  (62 facts), `ManualSettingsPlacesTests`, `ManualViewsTests` in NopeUITests).
- `scripts/check-coverage.sh`: 100% of lines and regions (NopeCore 9,809/9,809 lines,
  5,215/5,215 regions; NopeCapture, NopeDevelop and NopeSigning at 100%).
- `scripts/check-architecture.sh`, `check-security.sh`, `check-manual.sh`,
  `check-localization.sh`, `ui-test-shards.sh check`, `test-check-manual.sh` (171 cases): pass.
  `check-manual.sh --release` fails, as it must: pending gates, planned topics, and now the
  awaiting lists.
- `scripts/check-docs.sh`: no warning in the new files (checked before the review round); it fails
  on `int-1.1.0` already (`NopeMarkColors` in `DesignTokens.swift`), and `docs/api/` is
  regenerated at integration. `scripts/check-site.sh` fails on `int-1.1.0` already, on the
  privacy policy draft's "Last updated" date (not MA's); the site builds from `load_manual`.
- `ManualUITests` (20 tests), `scripts/run-ui-test-shard.sh --only`, no retry:
  - `n110 slot3 iPhone` (iPhone 18 Pro, iOS 27.2): 20 of 20 passed in the full run; the six tests
    the last test fix touched passed again after it.
  - `n110 slot3 iPad` (iPad Air 11-inch (M4), iOS 27.2): 17 of 20 in the full run. Fixed: the A to
    Z's audit measured a row cut by the sheet's lower edge (now leaves out rows not wholly in the
    list, as `audit` does for a popover), and the device-lacks test didn't scroll to its row below
    the group's new title row. The six affected tests then passed on iPad and on iPhone.
  - `testHelpTaskTopicHasStepsRelatedAndOpenInSettings` sets aside one finding, "Text clipped" on
    Open Formats in Settings at the iPad sheet's lower edge (three runs in a row);
    `testHelpAtTheLargestTextSize` measures that row instead (taller than 70 points and wholly on
    screen at the largest size).
  - New: the zoom-and-pan check in the pictures test, and `testHelpSearchIsGoneWhenNightModeChanges`.
  - The 20 tests are in `scripts/ui-test-shards.txt` with twice their local times, marked "e".

## Hand-offs

- **`App/NopeApp/NopeApp.swift` (group J's in wave 1):** the one line
  `.modifier(SimulatedHelp(settings: settings, model: model, presets: presets))` in the Debug block
  after `SimulatedAppStore.Override()` is its own commit on this branch; if J's change to the file
  conflicts, take J's file and add the line again.
- **Integration:** the strings above into `Localizable.xcstrings` and `Honesty.xcstrings` (R8),
  with R11 and R12's iPad variations and R15's plural; `docs/api/` regenerated; `llms.txt` (this
  file, or the notes removed); CHANGELOG: "Help: the full manual in the app, with search, an A to
  Z and pictures, working without a connection" once ML gives it its entry points.
- **Group ML:** the entry points. The reader's views are internal to NopeUI and expect, from the
  host: `.manualDestinations(manual)` once on the stack's root; `\.manualAvailability` set to
  Settings' availability; `\.openSettingsAt` set (Settings' own `navigation.open`); and
  `\.manualOpenedFrom` set to the screen id when a "?" or Learn More opens a topic (that topic
  gets All Help Topics and loses its own setting's button). Settings' path is typed
  (`[SettingsPage]`), so pushing `ManualPage` values needs `SettingsNavigation.path` to become a
  `NavigationPath`, or Help's pages to be `SettingsPage` cases. `ManualLibrary.bundled` is the
  decoded file; `manual.topic(forScreen:)` is the lookup for "?" and Learn More. `ManualReader`
  and `SimulatedHelp` can go once the entry points exist, or stay for the tests. The search text
  cleared when Help closes and reopens is to be tested with the Help row (MA's test covers the
  page leaving the stack); R3, R23 to R30 are ML's.
- **Group MW:** add to the topics, then remove from `ManualCoverageTests`: the identifiers of
  `awaitingTopics` (each named in exactly one topic's `settings:` or `controls:` and an A to Z
  entry with `= identifier`): `settings.accessibility` and `settings.howToUse`; `camera.*` (14);
  `drive.*` (6); `intent.*` (14); `warning.*` (5); and A to Z entries for `q.fastShutter`,
  `watch.result`, `watch.status`. And of `awaitingScreens` (in a topic's `screens:`):
  `screen.cameraAccess` (camera-access), `screen.comparison` (compare), `screen.everyTag`
  (whats-in-this-photo), `screen.warning` (warnings). The summary's lower limit of 70 passes for
  all 67 files today.
- **Group ML, from the review (#12, #13):** the guide opened from Help's home page gets no
  lenses (`guideSheet(isPresented:lenses: [])`): pass Settings' lenses when Help is in Settings.
  `ReaderStart` and `ManualReader` are public only for the Debug tool in the app target; once the
  entry points exist, make them internal or Debug-only (or keep `ManualReader` as the Debug
  reader).
- **Integration (Pro Tools):** give each Pro Tools row a stable accessibility identifier
  `"proTools.<row>"` in `ProToolsSheet.swift` (for example `proTools.exposureMode`,
  `proTools.metering`, `proTools.exposureLock`, `proTools.focusLock`, `proTools.liveAids`), add them
  to `awaitingTopics` until MW names them, and replace the existing `"exposure-mode"` only with
  the UI tests that use it.
- **Group MW:** 51 uses of "nope." as the app's name in the manual's prose become "Photivra Nope
  Camera" (owner rule: documentation and the manual say the full name); interface text quoted
  with `{ui:...}` keeps "nope.". Write "Q" and "AE/AF" as `{code:Q}` and `{code:AE/AF}` where a
  topic names them. Also `settings.shutterSound` and `settings.honesty.shutterSound` (C) for the
  `shutter-sound` topic.
- **Group MS:** R21 names nope.photivra.com/help, so `/help/` must be live when 1.1.0 ships. The
  app's file is format 2; the site keeps building from `load_manual`, which still has every field.
- **Group G (#132) and H (#134), or integration:** add `HelpScreen.shareStep`, `shareSummary`
  and `lockScreenNotice` with their screens (and to `awaitingScreens` until MW claims them).
- **Group MP:** verify that a bundled HEIC draws through `ManualImageProvider.bundled`
  (`Image(_:bundle:)`); if not, that provider is the one place to change. The full-screen picture
  and the missing-picture state are covered by the `pictures` fixture.
- **Later groups that add a setting, control, drive mode, Q tile, intent or warning:** the
  coverage test fails until MW's topic names it (design 14).

## Questions for the owner or the design lead

Answered by the owner on 2026-11-30 (choices 1, 2, 3 and 12). None open.
