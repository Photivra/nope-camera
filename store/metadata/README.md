# App Store listing text

One folder per App Store locale, one file per App Store Connect field (`name.txt`,
`subtitle.txt`, `promotional_text.txt`, `description.txt`, `keywords.txt`, `copyright.txt`), in the layout
fastlane `deliver` reads. The files hold only the field text, so this page records their review
status.

Version 1.0.0 is listed in English (U.S.) only (issue #86). The Spanish listings, `es-ES` and
`es-MX` (from the app's `es` and `es-419` strings), are in the backlog with the Spanish
strings (issue #87); they are drafts on branch `spanish-1.1.0`, not on this branch. Other
languages come in later releases; their earlier draft translations are in the git history.

Field limits, the rules the text follows, and the claim table (which features each sentence
depends on) are in [`docs/store/README.md`](../../docs/store/README.md).

## Publishing from the repository

The `store page` workflow compares these files with App Store Connect and publishes them to the
version being prepared (`docs/RELEASING.md`, "The store page from CI"; `Tools/StorePage`). Each
file is one field; a field without a file is left as App Store Connect has it:

| File | App Store Connect field |
|---|---|
| `name.txt`, `subtitle.txt` | App Information: name and subtitle |
| `privacy_url.txt` | App Information: privacy policy URL |
| `promotional_text.txt`, `description.txt`, `keywords.txt` | The version's promotional text, description and keywords |
| `support_url.txt`, `marketing_url.txt` | The version's support and marketing URLs |
| `copyright.txt` | The version's copyright |

A file's trailing line break isn't part of the field. `scripts/check-store.sh` checks every pull
request against the limits in `docs/store/README.md`. Publishing changes only what the store page
shows; the review status below still applies before any submission.

## Review status

**Every file here is a draft that needs human review.** Nothing is approved for submission.
Before a release, the maintainer removes any sentence whose feature isn't in the release.

| Locale | Language | Source | Status |
|---|---|---|---|
| `en-US` | English (U.S.) | Written by the project | Draft, needs human review. The 1.3.0 texts on video (`description.txt`, `promotional_text.txt`, `keywords.txt` and the video section of the site's home page) were approved by the maintainer on 2026-12-24; a line whose check on an iPhone fails comes out |
| `es-ES` | Spanish (Spain) | Translation of `en-US` (issue #87) | In the backlog (drafts on branch `spanish-1.1.0`); needs native-speaker review |
| `es-MX` | Spanish (Mexico) | `es-ES` with the app's `es-419` wording (issue #87) | In the backlog (drafts on branch `spanish-1.1.0`); needs native-speaker review |

## Notes for reviewers

- The listing names the app "Photivra Nope Camera", then "the app" (AGENTS.md, "Name and
  wordmark"). "nope." appears only in quoted interface text, exactly as written: lowercase,
  with the period. "Photivra Nope Camera" is never translated.
- The listing makes no "tested" or "verified" claims. What was tested is in the README,
  `docs/TESTING.md` and the App Review notes (`docs/store/README.md`).
- Apple setting and feature names (App Privacy Report, Voice Control, Settings) must match the
  names Apple uses on the current iOS version.
- The Honesty screen's name must match the app's own name for that screen.
