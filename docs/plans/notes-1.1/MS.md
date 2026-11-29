# Group MS notes: the manual on the site (#194)

Branch `n110-MS`, from `int-1.1.0` (d18e0cc9). Plan sections 5.4e, 5.8 and 6 (#194); design
`docs/design/manual-1.1.md` (on `plan-1.1.0`), sections 10, 19 and 20.6, with the figures
`site-home.html` and `site-topic.html`; `docs/design/nope-site.md`; `manual/FORMAT.md` and
`docs/plans/notes-1.1/MT.md`. The plan puts MS in wave 4; it was started early because it needs no
Xcode. Nothing here depends on a topic that isn't written: every page is generated from the
manual's output, so a topic gets its pages the moment `manual_tool` puts it in the output.

## What is built

- **`scripts/site_manual.py`** (new): builds the help pages from `manual_tool.load_manual` (loaded
  by its path), the parse the app's file comes from. A manual error stops the site build.
  - `/help/`: every group, "Start here" first, each topic with its summary, in
    `<nav aria-label="Help topics">`; the Find card and the version line (`versionHome`).
  - `/help/<id>/`: breadcrumbs (Help › group › topic), the title, the summary, the topic's blocks
    (headings `h2` with the source's anchors, paragraphs, notes, bullets, steps in
    `<ol class="steps">`, pictures), "Where it is in the app:" with up to three settings'
    places, Related, previous and next in the group, the version line and the Markdown link.
    `<meta name="manual-hash">` carries the topic's hash; `<link rel="alternate"
    type="text/markdown">` points to its Markdown.
  - `/help/a-z/`: every A to Z entry under its letter (digits and symbols under "#", last), with
    letter links, an `id` on each entry, and its place: the setting's place for an entry that
    names a setting, "See …" for a "see" entry, the topic's title otherwise.
  - `/help/all/`: every topic on one page, `noindex, follow`, not in the sitemap; in-page links.
  - A stub at the address of each removed topic (`contexts[lang].removed`): one sentence and a
    link to its replacement, `noindex`, not in the sitemap. None exists yet.
  - `/help/<id>/index.md`, `/help/index.json`, `/llms.txt` and `/llms-full.txt` (design, 10.6 and
    20.6).
  - Structured data: `BreadcrumbList` on every help page; `HowTo` on a task topic, its steps word
    for word the page's (in `HowToSection`s named by their headings when a topic has more than one
    list of steps), a step's `image` only when it has a picture; `TechArticle` on the other
    topics, with `about` the app by `@id` (the landing page's `MobileApplication` gained
    `"@id": "https://nope.photivra.com/#app"`).
  - The words of a `settings:` link are the path as Settings search shows it, from
    `contexts[lang].settings_places`: "Settings › Camera › Fast Shutter".
- **Pictures, with a no-picture fallback.** `manual_tool` leaves a picture out of the output until
  group MP has captured it, so a step simply has no picture and the page is complete without it,
  on the site as in the app; no `<img>` is written for a picture that isn't captured. Once one is
  captured, `node site/tools/render-images.mjs --manual` (in `site/`) writes its site images to
  `site/assets/help/`: the natural width and twice it, WebP and a PNG fallback, in a `picture` with
  `srcset`, `sizes`, `width` and `height`, lazy except in the page's first step, and
  `site/assets/help/manifest.json` records the capture each was made from. The build stops, with
  the command to run, if a captured picture has no site images or they were made from another
  capture, so a page never points at a missing or stale image. Tried once on a temporary copy with
  a generated capture: Chrome wrote the four files and the record.
- **`scripts/build-site.py`**: the import and the call, the "Help" link in the header (after
  Accessibility, before Source code) and the footer of every page, the help pages in the sitemap,
  `/llms.txt`, and per-page `robots`, `og:type` and extra head tags.
- **Templates** `help-home.html`, `help-topic.html`, `help-index.html`, `help-all.html` and
  `help-removed.html` (the stub); **`site/content/help.json`**: the sentences of design 20.6 with
  their claims, and the ones the pages also need (descriptions of the A to Z and the one-page
  version, "See {title}", the landmarks' labels, the stub's heading and description, the
  `llms.txt` headings); `navHelp` in `common.json`.
- **`site/styles/site.css`**: a `.help` component layer; `site_manual.py` is a Tailwind source.
- **Support page**: the "Get help" section opens with a link to Help (`helpLink`;
  `lastUpdated` 2026-11-29). **Not-found page**: lists Help, and says "the site's main pages"
  instead of "four pages".
- **`scripts/site_checks.py`**: the sitemap's expected pages are read from the manual; JSON-LD is
  allowed on the help pages too; the new budgets; a new group, `manual`:
  - each topic page: its text is the topic's text (the app's `block_text`, with the words of each
    `settings:` link), its `h1` is the title, its description the summary, `og:type` `article`,
    the `manual-hash` and the Markdown link present, a task has `<ol class="steps">`;
  - structured data: only the three types at the top and `ListItem`, `HowToStep`, `HowToSection`
    inside; the type matches the kind; the HowTo steps equal the page's steps word for word, with
    an image exactly where the page's step has a picture; every `url`, `item` and `image` is a
    built page of this site, with its anchor;
  - every help page: a title of at most 90 characters, a description of 70 to 160, no skipped or
    empty heading, every image with `width`, `height` and alternative text, the breadcrumb or
    topics `nav`, `noindex, follow` on `/help/all/` and `noindex` on a stub; no two pages of the
    site with the same description;
  - every topic page linked from at least two other topic pages; no sitemap page under `/help/`
    more than two links from `/help/`;
  - no stray folder or file under `help/` (MT review, finding 12): only topics, removed topics'
    stubs, `a-z` and `all`, each with only its own files;
  - `help/index.json` lists exactly the built topics, in order, with their addresses and hashes;
    each Markdown copy carries the topic's hash and has its title, summary and text;
  - `/llms.txt` lists every sitemap page with its own title and description, and under "Help" only
    `/help/index.json`, `/llms-full.txt` and each topic's Markdown; every link resolves;
    `/llms-full.txt` holds each topic once.
- **`scripts/check-site.sh`** runs `scripts/check-manual.sh --site "$out"` after the site checks
  (also with `--static-only`).
- **`site/checks/`**: the browser checks run every `index.html` of the build (`builtPages` in
  `serve.mjs`), so every help page gets axe and the sideways-scrolling rule at four views;
  Lighthouse adds `/help/`, one task topic (the first with a picture, or the first task while none
  is captured) and `/help/a-z/`.
- **`.github/workflows/pages.yml`**: the path filter gains `manual/**`, `scripts/site_manual.py`,
  `scripts/manual_tool.py`, `scripts/check-manual.sh`, the String Catalogs the manual reads and
  `Sources/NopeUI/SettingsSearch.swift`, since each changes the pages' text.
- **Docs**: `docs/design/nope-site.md` (sections 3, 10, 11, 14.1 and 14.3), `docs/TESTING.md`
  ("The website"), `docs/RELEASING.md` ("What can stop a publication") and `llms.txt` (this file
  and the site's Help).

## Sizes against the budgets

Measured on the `--preview` build of this branch (64 topics in the output), gzip level 6 as the
site checks count them:

| Item | Budget | Now |
| --- | --- | --- |
| `/help/` HTML | 16 KB | 6.2 KB |
| `/help/a-z/` HTML (356 entries) | 16 KB | 10.5 KB |
| `/help/all/` HTML | 70 KB | 29.7 KB |
| A topic page's HTML | 12 KB | 2.8 to 3.6 KB |
| A topic page, everything (no pictures yet) | 200 KB | at most 36.3 KB |
| A topic page, first view | 110 KB | at most 36.3 KB |
| CSS, the one file | 10 KB | 4.3 KB (was 3.9 KB) |
| A picture a phone loads | 45 KB | none captured |
| JavaScript; requests to other hosts | 0 | 0 |

At 80 topics, scaling by topic count: about 7.7 KB for `/help/`, 13 KB for the A to Z and 38 KB
for `/help/all/`. No existing budget was raised. Every character the topics use is in the fonts'
subset, so the fonts are unchanged.

## Test results

Run on the Mac with `taskpolicy -b nice -n 19`; no Xcode, no Simulator, no browser checks:

- `scripts/build-site.py --preview`: builds.
- `scripts/site_checks.py --preview _site`: passes, after the merge of `int-1.1.0` at a17557c3
  (group MW's related topics). Before it, it failed only on three topics linked from one other
  topic each.
- `scripts/test-check-site.sh`: 147 passed, 0 failed (91 before this branch).
- `scripts/check-manual.sh` and `scripts/check-manual.sh --site _site`: pass (64 topics; the
  committed app file is not compared until group MA adds it).
- `scripts/test-check-manual.sh`: 155 of 155 cases passed (`manual_tool.py` is unchanged).
- `scripts/check-repo.sh`: fails only on `llms.txt` not listing `MT.md` and `MW.md`, as on
  `int-1.1.0` before this branch (integration's, per MT's notes); this file is listed.
- `scripts/check-security.sh`: passed.
- Not run: the Nu HTML Checker, the browser checks and Lighthouse (Chrome-heavy, left for a quiet
  Mac or CI); `node --check` passes on the three changed scripts.

The new tests are date-independent: none reads or writes a date. The test tree mirrors `Sources/`,
`App/` and `Tests/` as folders of links (the manual's String Catalogs, identifiers and test names)
and refuses to edit through a link; so that the good build doesn't depend on how the topics link
today, two topics of the test tree list every topic as related, and the links-in rule is tested on
its own case.

## What waits, and on whom

- **Topics (group MW).** 16 topics of the 80 are not in the output (14 waiting for their feature,
  two behind `accessibility-pass`, `half-press` behind its gate). Each gets its page, Markdown,
  index line, `llms.txt` line and A to Z entries with no change here.
- **Links between topics**: done by group MW in a17557c3 (every topic is linked from at least two
  others; `fast-shutter` and `watch-remote` have Related lists), merged here.
- **Pictures (group MP).** None is captured. When MP captures them: run
  `node tools/render-images.mjs --manual` in `site/`, commit `site/assets/help/`, and the pictures
  appear. The tool assumes the iPhone Simulator captures at 3× and the watch at 2× (the natural
  width is the capture's width divided by that); MP's first captures confirm or correct the two
  numbers in the tool.
- **The landing page (group K).** `home.html` and `home.json` are K's in wave 4 and were not
  touched, so the home page's link to Help (`helpLink`, "How to use the app", marketing-1.1.md,
  6.2) is K's to add; plan 6's "linked from the home page" for #194 waits for it. K also owns the
  60-character title rule outside `/help/`; and if K applies the 70 to 160 description rule
  everywhere, the landing page's description (180 characters) is over it. The landing page's
  JSON-LD gained one key, `@id`, in `build-site.py`. `/llms.txt` now exists, built here with the
  rule of 20.6; K's check of the same file should extend it rather than add a second.
- **The app's file (group MA).** `check-manual.sh --site` compares the pages with the document
  `manual_tool` builds; once MA commits the app's file, the byte comparison ties the two together.

## Hand-offs

- **MP:** after capturing, run `node tools/render-images.mjs --manual` in `site/` and commit
  `site/assets/help/` with the captures; confirm the 3× and 2× scales in the tool.
- **K:** the home page's Help link; the shared rules above; extend the `/llms.txt` check.
- **Integration:** `llms.txt` also needs `MT.md` and `MW.md` (`check-repo.sh` fails on those two
  until then, as before this branch).

## Decided by the owner (2026-11-29)

1. **No AVIF:** pictures are WebP with a PNG fallback.
2. **Help in the header and footer** goes after Accessibility, as built.
3. **The site-only sentences** (those of 20.6 and the ones this group added: the A to Z and
   one-page descriptions, "See {title}", the stub's heading and description, the landmark labels,
   the `llms.txt` headings and lines, the support page's `helpLink` and the not-found page's
   "These are the site's main pages:") go into the owner's wording review with the rest.

The version line says the version in `Config/Base.xcconfig`, as the rest of the site does: 1.0.0 on
this branch, 1.1.0 once the release sets it; the site is published only from a release.

## Design review fixes (2026-11-29)

1. **Publishing needs a complete manual.** A publishing run of `scripts/check-site.sh` (no
   `--preview`) calls `scripts/check-manual.sh --release --site`, so the site isn't published while
   a gate is pending, a planned topic has no file, a picture isn't captured or the app's file is
   missing (owner's decision; `docs/RELEASING.md`, "What can stop a publication").
2. A picture is never drawn wider than its natural width (`block max-w-full h-auto`).
3. More comparisons in the `manual` group, each with a failing case: `/help/all/`'s text against
   every group and topic; `/help/`'s topics nav (every topic in group order, with its title and
   summary); the A to Z's entries in order, with address and place; each topic's Related items as
   title and summary; `llms-full.txt` equal to the topics' Markdown files joined; `index.json`'s
   `keywords` and `groupTitle`; the structured data's name or headline and description, and the
   breadcrumb names.
4. The build fails on a heading anchor `related` or `main` (ids the topic page already has), and
   the checks fail on an id used twice on a help page.
5. The breadcrumb data starts with the site, `{"name": "Photivra Nope Camera", "item":
   "https://nope.photivra.com/"}`, so `/help/` has two items: Google's breadcrumb documentation
   asks for "at least two ListItems" (Search Central, "Breadcrumb (BreadcrumbList) structured
   data", read 2026-11-29). The visible breadcrumbs still start at Help.
6. Landmarks: the per-topic sections of `/help/all/` and the letter sections of the A to Z are
   plain `<section>`s; the group sections of `/help/all/` keep their labels.
7. The Markdown escape of a numbered line start is `3\.`, not `\3.`.
8. The header's Help link is `aria-current="true"` under `/help/` (`"page"` on `/help/` itself);
   logical `me-2` and `ps-6`; the breadcrumb separator has empty alternative text
   (`content: "›" / ""`). The support page's Help sentence is the owner's wording.
