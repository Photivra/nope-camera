# The manual's formats

The formats `scripts/manual_tool.py` reads and writes, for the groups that build on them (MA, MW,
ML, MP, MS). The design is `docs/design/manual-1.1.md`, section 8; the checks are in
`docs/TESTING.md`, "The manual".

## The app's file

`scripts/build-manual.py` writes `Sources/NopeUI/Resources/Manual/<language>.lproj/manual.json`
(`en.lproj` for `manual/en-US/`). It is compact JSON, written so that a diff shows which topics
changed: one line for each top-level key, then `"topics"` with one topic on each line. It must stay
within 250 KB for each language; the check fails over it.

Top level, format 1:

| Key | Holds |
| --- | --- |
| `format` | `1` |
| `language` | The catalog language, `en` |
| `groups` | Each group with at least one topic in the output, in order: `id`, `title`, `subtitle` (may be empty), `topics` (ids in order) |
| `index` | The A to Z, sorted ignoring case and diacritics: `entry`, `topic`, and when present `anchor` (open the topic at that heading) and `see: true` (a word the app doesn't use, shown as "see") |
| `helpMap` | Screen identifier to the topic its "?" or Learn More opens |
| `topics` | The topics in the output, in group order |

A topic: `id`, `title`, `summary`, `kind` (`task`, `reference`, `concept`, `problem`), `group`,
`keywords`, `settings`, `controls`, `screens`, `platforms` (all three when the source names none),
`needs` (a property of `SettingsSearch.Availability`, or `null`), `since`, `related` (topic ids:
the topics the body links to, in order, then those the header's `related:` adds; only topics in
the output),
`blocks` and `hash`.

`blocks`, in order:

| `type` | Fields |
| --- | --- |
| `heading` | `text`, `anchor` |
| `paragraph` | `spans` |
| `note` | `spans` (the first span is the bold label, such as "Good to know.") |
| `steps` | `items`: each item has `blocks`, a paragraph first, then paragraphs and figures |
| `bullets` | `items`: each item has `spans` |
| `figure` | `shot`, `image` (the file in `images/`), `alt`, `caption` |

A span is `{"text": …}` with, when they apply, `"strong": true`, `"topic"` and `"anchor"` (a link
to a topic in the output), or `"setting"` (a `SettingsID` raw value: a button that opens it). A
link to a topic or heading that is in no output is written as plain text.

**Search text.** The file holds no separate search text. The reader derives each topic's text from
its blocks by this rule (`block_text` in `scripts/manual_tool.py`), so the app's search and any
other reader agree:

- a heading is its `text`; a figure is its `caption` (its `alt` is not searched);
- a paragraph, note or bullet item is the concatenation of its spans' `text`, with nothing added;
- a steps item is its blocks' texts joined with a line break; a list is its items' texts joined
  with a line break;
- the topic's text is its blocks' texts joined with a line break.

**The hash** is the SHA-256, in lowercase hexadecimal, of the topic without its `hash` key,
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

- `documents[language]`: the app's document above, the topics the site builds pages for;
- `report.errors`: the build stops if there are any;
- `contexts[language].removed`: each removed topic's id and its replacement (`"removed"` in
  `manual.json`), for the stub page left at a released address;
- `contexts[language].settings_places`: `settings.json`.

Each topic page carries the topic's `hash`; `scripts/check-manual.sh --site DIR` compares them.

## The pictures: `shots.json` and `shots/manifest.json`

`shots.json` says what each picture is for the person who reads it: `devices` (the Simulators),
`settings` (the fixed capture settings), and for each picture its `device`, `state` and `crop` in
words. `manual/shots/manifest.json` is written by group MP's capture script and records what was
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
