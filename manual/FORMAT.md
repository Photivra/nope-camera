# The manual's formats

The formats `scripts/manual_tool.py` reads and writes, for the groups that build on them (MA, MW,
ML, MP, MS). The design is `docs/design/manual-1.1.md`, section 8; the checks are in
`docs/TESTING.md`, "The manual".

## The source

`manual/` holds `manual.json` (the groups, in order, each with its topics; `"removed"`, each
removed topic's replacement), `gates.json` (each gate's `state`, `pending`, `shipped` or
`dropped`, and what `decides` it), `facts.json` (each fact's `text`, what `ManualFactsTests`
compares it with as `compare`, and an optional `gate`), `settings.json`, `shots.json`,
`released-ids.txt`, and one folder per language with one file per topic, `<id>.md`.

A topic file starts with a header of `key: value` lines between two `---` lines:

| Key | Required | Value |
| --- | --- | --- |
| `id` | Yes | The file's name: lowercase words with hyphens |
| `title`, `summary` | Yes | Plain text; the summary is one sentence of at most 150 characters |
| `kind` | Yes | `task`, `reference`, `concept` or `problem` |
| `keywords` | No | Words people search with, separated by commas |
| `index` | Yes | A to Z entries separated by semicolons, each `Entry`, then optionally ` > #anchor` (open at that heading) or ` (see)`, then optionally ` = identifier` (what the entry names) |
| `settings`, `controls`, `screens` | No | Identifiers separated by commas, in the namespaces of `docs/TESTING.md`, "The manual": `settings.<SettingsID raw value>`, `q.<Q tile id>` (any `QuickControlItem(id: ...)` in `Sources/NopeUI`), `sheet.<name>`, `watch.<name>` |
| `platforms` | No | `iphone`, `ipad`, `watch`; all when absent |
| `needs` | No | One property of `SettingsSearch.Availability` |
| `since` | Yes | The version the topic first describes |
| `gate` | No | A gate of `gates.json` for the whole topic |
| `claims` | No | Claim ids of the claim table in `docs/store/README.md` |
| `related` | No | Topic ids to show as related, beyond the topics the body links to |
| `tests` | Yes | `File` or `File/testName`, a Swift file in a test folder, or a repository check, `scripts/check-*.sh` |

The body is a fixed subset of Markdown: paragraphs; `## Heading {#anchor}`; steps `1. `, a line
that goes on a step indented by three spaces, with a picture inside a step; bullets `- `, a line
that goes on indented by two; notes `> **Label.** text`; `**bold**`; pictures
`![alternative text](shot:name)` with the caption on the next line; and a marked part between
`::: gate name` and `:::`, each on a line of its own. Tokens: `{ui:Key}` (a String Catalog key;
`{ui:watch:Key}` and `{ui:shortcuts:Key}` for the watch and App Shortcuts catalogs), `{fact:id}`,
`[text](topic:id#anchor)` and `[text](settings:id)`. `docs/TESTING.md`, "The manual", lists what
the check refuses.

## The app's file

`scripts/build-manual.py` writes `Sources/NopeUI/Resources/Manual/<language>.lproj/manual.json`
(`en.lproj` for `manual/en-US/`). It is compact JSON, written so that a diff shows which topics
changed: one line for each top-level key, then `"topics"` with one topic on each line. It must stay
within 250 KB for each language; the check fails over it.

Top level, format 2:

| Key | Holds |
| --- | --- |
| `format` | `2` |
| `language` | The catalog language, `en` |
| `groups` | Each group with at least one topic in the output, in order: `id`, `title`, `subtitle` (may be empty), `topics` (ids in order) |
| `index` | The A to Z, sorted ignoring case and diacritics: `entry`, `topic`, and when present `anchor` (open the topic at that heading), `see: true` (a word the app doesn't use, shown as "see") and `id` (the identifier the entry names) |
| `helpMap` | Screen identifier to the topic its "?" or Learn More opens |
| `topics` | The topics in the output, in group order |

A topic: `id`, `title`, `summary`, `group`, `keywords`, `settings`, `controls`, `screens`,
`needs` (a property of `SettingsSearch.Availability`), `related` (topic ids: the topics the body
links to, in order, then those the header's `related:` adds; only topics in the output) and
`blocks`. Format 2 holds only what the reader reads, to stay within the text budget: a list that
is empty and a need that is absent are left out (the reader takes them as empty and none), and
the topic's `kind`, `platforms`, `since` and `hash` are not in the file. They are in the parse
`load_manual` returns, which the site builds from (`kind` for the structured data, `hash` for
`meta name="manual-hash"`), and `--site` compares the site with that parse.

`blocks`, in order:

| `type` | Fields |
| --- | --- |
| `heading` | `text`, `anchor` |
| `paragraph` | `spans`, or `text` when the paragraph is one span of plain words |
| `note` | `spans` (the first span is the bold label, such as "Good to know.") |
| `steps` | `items`: each item has `blocks`, a paragraph first, then paragraphs and figures |
| `bullets` | `items`: each item has `spans` |
| `figure` | `shot`, `image` (the file in `images/`), `alt`, `caption` |

A span is `{"text": …}` with, when they apply, `"strong": true`, `"topic"` and `"anchor"` (a link
to a topic in the output), or `"setting"` (a `SettingsID` raw value: a button that opens it); a
span of plain words alone is written as its text, a JSON string. A
link to a topic or heading that is in no output is written as plain text.

**Search text.** The file holds no separate search text. The reader derives each topic's text from
its blocks by this rule (`block_text` in `scripts/manual_tool.py`), so the app's search and any
other reader agree:

- a heading is its `text`; a figure is its `caption` (its `alt` is not searched);
- a paragraph, note or bullet item is the concatenation of its spans' `text`, with nothing added;
- a steps item is its blocks' texts joined with a line break; a list is its items' texts joined
  with a line break;
- the topic's text is its blocks' texts joined with a line break.

**The hash** (in the parse, not the app's file) is the SHA-256, in lowercase hexadecimal, of the
topic without its `hash` key,
written as JSON with sorted keys, no spaces and no ASCII escaping (`topic_hash`). The site
carries it in each topic page's `meta name="manual-hash"`.

## The words of a setting's place: `settings.json`

A `[text](settings:id)` link is a button in the app, which knows where each setting is. The site
writes the words instead ("Settings › Camera › Fast Shutter"), and takes them from
`manual/settings.json`: for each `SettingsID` raw value a topic names, its English `title` and
`place`, exactly as Settings search shows them (`SettingsText.title(of:)` and
`SettingsSearch.place(of:)`).

```json
{ "settings.fastShutter": { "title": "Fast Shutter", "place": "Camera" } }
```

The check fails when a setting named in text that is in the output has no entry, when an entry is
no `SettingsID` raw value, lacks its title or place, or is named by no topic. A NopeUI unit test
(group MA) compares every entry with the app's own title and place, so the words can't drift from
the app's.

## For the site: `load_manual`

The site (group MS) builds from the same parse as the app. `scripts/site_manual.py` loads
`scripts/manual_tool.py` by its path (the scripts run with `python3 -I`, so the folder is not on
the import path) and calls `load_manual(root)`, which returns `(documents, report, contexts)`,
each keyed by the source language (`en-US`):

- `documents[language]`: the app's document above with every field (also those format 2 leaves out of the app's file), the topics the site builds pages for;
- `report.errors`: the build stops if there are any;
- `contexts[language].removed`: each removed topic's id and its replacement (`"removed"` in
  `manual.json`), for the stub page left at a released address;
- `contexts[language].settings_places`: `settings.json`.

Each topic page carries the topic's `hash`; `scripts/check-manual.sh --site DIR` compares them.

## The pictures: `shots.json` and `shots/manifest.json`

`shots.json` says what each picture is for the person who reads it: `devices` (the Simulators),
`settings` (the fixed capture settings), and for each picture its `device`, `state` and `crop` in
words, the `topic` it is for, `shows` and, when it applies, `whole` (design, 20.5):

| Key | Required | Value |
| --- | --- | --- |
| `device` | Yes | A key of `devices` |
| `state`, `crop` | Yes | In words: the state the test sets up, and the part of the screen it keeps |
| `topic` | No | The topic whose step shows it |
| `shows` | Yes | The controls the step names, as the picture test finds them: each one's accessibility identifier, or its label where it has none. The test fails unless each is wholly inside the crop |
| `whole` | No | Why the crop may be taller than 45% of the screen, in words (the camera screen; a sheet or page that is the subject) |

```json
{ "camera-lens-row": { "device": "iphone", "state": "The camera with default settings",
                       "crop": "The lens row", "topic": "lenses",
                       "shows": ["ManualControlsButton", "Wide", "Switch Camera"] } }
```

Each picture has one test, `testManualShot` and its name in camel case (`testManualShotCameraLensRow`),
in `App/NopeAppUITests/ManualShotsUITests.swift`, or `App/NopeWatchUITests/ManualShotsWatchUITests.swift`
for the watch. `manual/shots/manifest.json` is written by group MP's capture script and records what was
captured:

```json
{ "appVersion": "1.1.0",
  "shots": { "camera-format-status": { "png": "<sha256>", "heic": "<sha256>",
                                       "crop": { "x": 0, "y": 120, "width": 1206, "height": 180 } } } }
```

`png` is the SHA-256 of `manual/shots/<name>.png`, `heic` that of
`Sources/NopeUI/Resources/Manual/images/<name>.heic`, and `crop` the rectangle cut from the
capture, in whole pixels of the capture, so the crop can be repeated and checked. A picture is in
the output only once the manifest lists it.
