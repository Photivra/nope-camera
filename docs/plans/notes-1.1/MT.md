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
  - `facts.json`: `fastShutter.default` and `halfPress.default` (behind the `half-press` gate).
  - `released-ids.txt`: empty; nothing of the manual has shipped.
  - `en-US/`: the four drafts of section 15 (below).
- **`scripts/manual_tool.py`** (new): the parser, the build and every check, standard library
  only, Python 3.9 or later. `load_manual(root)` returns the app's document per language; the
  site (group MS) builds from the same call.
- **`scripts/build-manual.py`** (new): writes `Sources/NopeUI/Resources/Manual/en.lproj/manual.json`;
  `--record-released` also adds every topic id and anchor of the output to `released-ids.txt`.
- **`scripts/check-manual.sh`** (new): design 8.6 steps 1 to 5 and 11.3, with `--release`,
  `--site DIR` and `--touched BASE` (14.2). Rules: docs/TESTING.md, "The manual".
- **`scripts/test-check-manual.sh`** (new, 88 cases): a fixture manual with a task, a reference
  and a gated topic, one captured picture and the app's file; 9 passing cases and a failing
  case for each rule, each checked for the rule's own message.
- **`.github/workflows/repo-checks.yml`**: one step, `scripts/test-check-manual.sh && scripts/check-manual.sh`.
- **`docs/TESTING.md`**: a new section, "The manual".

## Test results

Run on the Mac with `taskpolicy -b nice -n 19`, no build and no Simulator:

- `scripts/test-check-manual.sh`: 88 of 88 cases passed.
- `scripts/check-manual.sh`: passed; 3 topics in the output (shoot-raw, fast-shutter,
  watch-remote), half-press left out by its gate, 76 planned topics without a file, the two
  pictures not captured, the app's folder not in the repository yet.
- `scripts/check-manual.sh --release`: fails, as it must now: nine pending gates, 76 topics
  without a file, two pictures not captured, four links to topics that don't exist yet, and no
  app file.
- `scripts/check-repo.sh` (before this notes file was added), `scripts/check-security.sh`: passed.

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
11. **Index entries** are separated by semicolons, since an entry can hold a comma.
12. **Facts** need `text` and `compare` (what `ManualFactsTests` compares), may name a `gate`
    (the test then skips it while it is pending), and a fact no topic uses fails.
13. **Released identifiers** are written at a release by `build-manual.py --record-released`. A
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
- **AGENTS.md (owner approval needed), "Readable, documented code", after the bullet "Human
  documentation lives in `docs/`":**

  > - **The user manual changes with the app.** `manual/` is the one source of Help in the app
  >   and of `/help/` on the site (`docs/design/manual-1.1.md`). A pull request that changes what
  >   a person sees or does changes the topic that describes it in the same pull request, and a
  >   new setting or control comes with its topic or an A to Z entry. Interface names are
  >   `{ui:...}` tokens and values the code decides are `{fact:...}` tokens, never retyped. Run
  >   `scripts/build-manual.py` and commit its output; `scripts/check-manual.sh` fails when the
  >   committed file is not what `manual/` builds, and `scripts/check-manual.sh --touched <base>`
  >   lists the topics a change touches.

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
  and `scripts/check-site.sh` runs `scripts/check-manual.sh --site _site`. Open for MS: a
  `[text](settings:id)` link carries only the setting's id; the site needs the words of its place
  ("Settings › Camera › Fast Shutter"), which today exist only in Swift
  (`SettingsSearch.place(of:)`).
- **Group MP:** writes `manual/shots/manifest.json` in the format of choice 6.

## Left or blocked

Nothing blocked. The committed app file waits for MA; the site comparison waits for MS; the
pictures wait for MP; 76 topics wait for MW.
