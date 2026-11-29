# Group MT notes: manual tooling (#189)

Branch `n110-MT`, from `int-1.1.0` (c520b52). Plan sections 3.62 and 5.4e; design
`docs/design/manual-1.1.md`, sections 8, 13, 14 and 15; decisions M1 to M16 as decided.

## What changed

- **`manual/`** (new), the one source:
  - `manual.json`: the eleven task groups and Start here of design 3.2, with the 80 topics of
    section 7 in their groups, and `"removed"` (empty) for topics removed after a release.
  - `gates.json`: ten gates, all `pending`: the nine of section 7: `half-press` (R6), `light-meter`
    (R16, decision 59), `raw-preview` (R11, decision 52), `camera-paused` (R15), `share-dng` (R9),
    `photos-file-names` (R7), `save-while-saving` (R3, decision 8), `watch-status-layout` (#171),
    `headphone-remote` (device check 35); and `watch-burst` (#181, group V), added after review
    for the Burst sentence of watch-remote and for the topic watch-burst when MW writes it.
  - `shots.json`: the CI Simulators (iPhone 18 Pro and Apple Watch Series 12 (46mm), iOS and
    watchOS 27.2), the fixed capture settings of design 11.2, and the two pictures the drafts use.
  - `facts.json`: `formats.rawName`, `fastShutter.default` and `halfPress.default` (behind the
    `half-press` gate).
  - `settings.json`: the English title and place of the two settings the drafts name, for the
    site's words of a `settings:` link.
  - `FORMAT.md`: the source format, the app's file, the pictures' manifest and what the site
    reads.
  - `released-ids.txt`: empty; nothing of the manual has shipped.
  - `en-US/`: the four drafts of section 15 (below).
- **`scripts/manual_tool.py`** (new): the parser, the build and every check, standard library
  only, Python 3.9 or later. `load_manual(root)` returns the app's document per language, with the
  removed topics and `settings.json` on each language's context; the site (group MS) builds from
  the same call.
- **`scripts/build-manual.py`** (new): writes `Sources/NopeUI/Resources/Manual/en.lproj/manual.json`;
  `--record-released` runs the release check and, if it passes, adds every topic id and anchor of
  the output to `released-ids.txt`. It runs Python with `-I`.
- **`scripts/check-manual.sh`** (new): design 8.6 steps 1 to 5 and 11.3, with `--release`,
  `--site DIR` and `--touched BASE` (14.2). Rules: docs/TESTING.md, "The manual".
- **`scripts/test-check-manual.sh`** (new, 141 cases): a fixture manual with a task, a reference
  and a gated topic, one captured picture and the app's file; passing cases, and a failing case
  for each rule, each checked for the rule's own message.
- **`.github/workflows/repo-checks.yml`**: one step, `scripts/test-check-manual.sh && scripts/check-manual.sh`.
- **`docs/TESTING.md`**: a new section, "The manual", with the identifier namespaces.
- **AGENTS.md**: the owner-approved paragraph "The user manual changes with the app" (added by
  the coordinator, 70ca9aca).

## Test results

Run on the Mac with `taskpolicy -b nice -n 19`, no build and no Simulator, after the review fixes:

- `scripts/test-check-manual.sh`: 141 of 141 cases passed.
- `scripts/check-manual.sh`: passed; 3 topics in the output (shoot-raw, fast-shutter,
  watch-remote), half-press left out by its gate, 76 planned topics without a file, the two
  pictures not captured, the app's folder not in the repository yet.
- `scripts/check-manual.sh --release`: fails, as it must now: ten pending gates, 76 topics
  without a file, two pictures not captured, links to topics not written yet, and no app file.
- `scripts/check-security.sh`: passed. `scripts/check-repo.sh` fails only because `llms.txt`
  doesn't list this file yet (integration, as for the other groups' notes).

## Review fixes (design lead, on 70ca9aca)

1. A `:::` fence inside a step, bullet or note, or in running text, fails (it could leak gated
   text into the output).
2. The app's file is compact, one topic on each line, with no `text` field and no empty groups
   (about 2.5 KB a topic, within the 250 KB budget at 80 topics).
3. The watch's Burst sentence is behind a new pending gate, `watch-burst` (#181).
4. A marked word in typed text always needs `claims:`; a Honesty `{ui:...}` covers only its own
   text; the title and summary are scanned.
5. A link to a heading in a pending part is plain text, and fails with `--release`.
6. A fact whose gate has not shipped can't be used in text that is in the output.
7. The committed file is compared as bytes; a stale `<language>.lproj/manual.json` fails.
8. A to Z entries may carry an identifier (`Entry = settings.fastShutter`); identifiers are in the
   namespaces `settings`, `q`, `sheet`, `watch`, each checked against its code
   (docs/TESTING.md); the drafts use real identifiers.
9. The drafts' wording, checked against the code (below).
10. Bare web addresses, entities, `_emphasis_`, `+`/`*` bullets, `1)` steps, rules, and lines that
    go on a bullet, step or note without their indent fail.
11. Malformed JSON entries fail with a message.
12. (MS's, below.)
13. A missing String Catalog fails; `{ui:shortcuts:Key}`.
14. `tests:` names a file in a test folder; `--record-released` needs the release check to pass;
    `build-manual.py` runs with `-I`.

Settled for later groups: `manual/settings.json` (MA's NopeUI unit test compares it with
`SettingsSearch.place(of:)`), a `related:` header key (related = body links, then `related:`),
`load_manual` gives the removed topics, and the manifest records each crop in pixels.

## Choices where the design left a detail open

1. **The committed app file is not in this branch.** `Sources/` belongs to group MA in wave 1,
   so this branch commits no file there. The byte comparison (of bytes, so other line ends fail)
   runs once `Sources/NopeUI/Resources/Manual/` exists, and `--release` fails without it. A
   `<language>.lproj/manual.json` that no folder of `manual/` builds fails as stale.
2. **`{ui:Key}`** looks up the key in `Sources/NopeUI/Resources/{Localizable,Honesty}.xcstrings`
   and `App/Shared/{Localizable,Honesty}.xcstrings`; `{ui:watch:Key}` in
   `App/NopeWatch/Localizable.xcstrings`; `{ui:shortcuts:Key}` in
   `App/NopeApp/AppShortcuts.xcstrings`. A catalog of that list that is missing fails. The English value is the `en` value, or the key when
   there is none. A key with two different values, plural, device or phrase variants, or a
   placeholder fails: a topic quotes one whole sentence.
3. **Statements that need a source (8.3).** A topic with `claims:` covers all of its
   sentences, as 8.3 reads. Without one, a marked word anywhere in the topic's typed text (title,
   summary, and the body outside `{ui:...}` tokens) fails: a quoted Honesty string covers only its
   own text (review finding 4). The words are matched as stems at the start of a word, also after
   "un": process, track, network, connect, sign, metadata, location, anonym, priva.
4. **Planned topics.** `manual.json` lists all 80 topics now. A listed topic without a file is
   planned: a note before the release, an error with `--release` (decision M14). A link to a
   planned or pending topic is plain text in the output, and an error with `--release`.
5. **Pending content** is parsed and checked as written, but its `{ui:...}`, `settings:`,
   `needs:` and `tests:` are not looked up (the feature isn't in the code yet), and it is in no
   output, including the A to Z and the help map.
6. **Pictures** are left out of the output until they are captured, that is, until
   `manual/shots/manifest.json` lists them and `manual/shots/<name>.png` exists. The manifest
   format, for group MP's capture script, is in `manual/FORMAT.md`: `{"appVersion": "1.1.0",
   "shots": {"<name>": {"png": "<sha256>", "heic": "<sha256>", "crop": {"x", "y", "width",
   "height"}}}}`, the crop in whole pixels of the capture, with the app's copy at
   `Sources/NopeUI/Resources/Manual/images/<name>.heic`. Each picture is used in one place.
7. **The app's file** (format 1) is specified in `manual/FORMAT.md`: compact JSON, one topic on
   each line, groups with no topic in the output left out. It holds no separate search text: the
   reader derives it from `blocks` by the rule written there (`block_text`). At about 2.5 KB a
   topic, 80 topics stay within the 250 KB budget (review finding 2: the first version, indented
   and with a `text` field, was about 4.2 KB a topic).
8. **The text hash** is the SHA-256 of the topic's object without `hash`, as JSON with sorted
   keys and no spaces (`manual_tool.topic_hash`).
9. **Limits:** 250 words and nine steps as hard limits; KB and MB are 1024 and 1024 × 1024 bytes;
   a summary is one sentence ending in a period. Titles and summaries are plain text.
10. **Languages:** a folder other than `en-US` fails ("not built yet"), until a translation's
    structure check exists (8.4 builds nothing more for 1.1.0).
11. **Index entries** are separated by semicolons, since an entry can hold a comma; an entry is
    `Entry[ > #anchor][ (see)][ = identifier]`.
12. **Facts** need `text` and `compare` (what `ManualFactsTests` compares), may name a `gate`
    (the test then skips it while it is pending), and a fact no topic uses fails.
13. **Released identifiers** are written at a release by `build-manual.py --record-released`,
    which first runs the release check. A
    removed topic is listed under `"removed"` in `manual.json` with its replacement.
14. **Group ids:** `start-here`, `saving`, `framing`, `manual`, `series`, `review`, `privacy`,
    `screen`, `watch`, `launch`, `accessibility`, `problems`; none is a topic id.

## The four drafts, against the code

- **After review (finding 9):** shoot-raw names the row "RAW (DNG)" through the fact
  `formats.rawName` (compared with `FormatsSettingsView.name(of: .raw)`), says the status line is
  hidden in clean view, and adds "unless you turned off Show Processed Marker"; fast-shutter says
  Q shows the tile only while Manual Controls are off (`QuickControls.swift`), that the pill
  shows only then (`StatePills.swift`), and that Standard "aims for" a speed you can hold.
- **shoot-raw:** "RAW" is written as a word, not `{ui:RAW}`: format names are not in any
  catalog (`FormatChip`, "Format names are the same in every language"). The
  `{ui:Honesty.neverProRAW}` bullet became "The RAW file is never ProRAW, and frames are never
  merged into it.", claim C1: the Honesty sentence closest to it ("Each photo is one frame from
  the sensor…") has device variants. The `{fact:raw.typicalSize}` bullet was dropped: the code
  states no typical size.
- **fast-shutter:** the summary is one sentence. The choices are the catalog's own names, which
  hold the speeds ("Freeze Motion (1/500 s)"), so no `fastShutter.choices` fact is needed; the
  default is `{fact:fastShutter.default}`. The unverified "aims for 1/500 or faster" and "raises
  the ISO" sentences were replaced by the reviewed Honesty sentence under the Fast Shutter row.
  The pill sentence follows `StatePills.fastShutter` ("Use Standard Shutter").
- **watch-remote:** the Burst bullet is behind `watch-burst` (#181 is not merged); step 3 (the mark at the bottom) is behind `watch-status-layout`, since the
  1.0.0 watch shows its last result as a line under the status. "The watch can take a photo only
  while the camera is showing" was dropped as not checked.
- **half-press:** as drafted, behind the `half-press` gate; `halfPress.default` is "Off" (plan
  3.8).

All four are drafts for the owner's Honesty review; group MW finishes them from the code.

## Hand-offs

- **`scripts/run-all-tests.sh` (group U):** no line is needed. U's script runs every one-line
  `run:` command of `repo-checks.yml` in order, so the new step runs with it. If U lists steps by
  hand instead, the line is:
  `part "repo-checks: manual" - bash -c 'scripts/test-check-manual.sh && scripts/check-manual.sh'`
  (only one of the two, so the check runs once).
- **AGENTS.md:** done; the owner approved the paragraph and the coordinator committed it.
- **At integration:** `llms.txt` gains `manual/`, `docs/design/manual-1.1.md` and this file
  (`scripts/check-repo.sh` fails until this file is listed, as for the other groups' notes); the
  quick checks list of `docs/TESTING.md` may gain the two commands; `CHANGELOG.md`;
  `docs/RELEASING.md` gains `scripts/check-manual.sh --release` before the release and
  `scripts/build-manual.py --record-released` at it.
- **Group MA:** adds `Sources/NopeUI/Resources/Manual/` with the output of
  `scripts/build-manual.py` (the check then compares it byte for byte), and reads the format of
  choice 7. **MA's pull request must also remove the skip** in `command_check` of
  `scripts/manual_tool.py` (the branch that only notes a missing `Sources/NopeUI/Resources/Manual/`),
  so that from then on a missing app file fails every check, not only `--release`.
- **Group MS:** `scripts/site_manual.py` loads `scripts/manual_tool.py` (by file path, as
  `build-manual.py` does, since the scripts run with `python3 -I`), builds from
  `load_manual(root)`, writes each topic's `hash` as `<meta name="manual-hash" content="…">`,
  and `scripts/check-site.sh` runs `scripts/check-manual.sh --site _site`. The words of a
  `[text](settings:id)` link come from `contexts[language].settings_places` (`settings.json`),
  the stub pages from `contexts[language].removed`, and the related links from `related`
  (`manual/FORMAT.md`). **Review finding 12 is MS's:** `--site` compares only the hash in each
  page's `meta`; MS's site checks must also confirm that each page's text is the topic's text
  (not only that the page carries the right hash), and fail on a stray folder under `help/` that
  is neither a topic, a removed topic's stub, `a-z` nor `all`.
- **Group MA:** also adds the NopeUI unit test that compares each entry of `manual/settings.json`
  with `SettingsText.title(of:)` and `SettingsSearch.place(of:)`, reads the identifier
  namespaces of `docs/TESTING.md` in `ManualCoverageTests`, and derives search text by the rule in
  `manual/FORMAT.md`.
- **Group MP:** writes `manual/shots/manifest.json` in the format of choice 6, with each crop.
- **Group MW:** writes the topic watch-burst behind the `watch-burst` gate; adds a namespace to
  `NAMESPACES` and to docs/TESTING.md when a topic first names a drive mode, Siri action, warning
  chip or Pro Tools row; adds a `settings.json` entry for each setting it names.

## Left or blocked

Nothing blocked. The committed app file waits for MA; the site comparison waits for MS; the
pictures wait for MP; 76 topics wait for MW.
