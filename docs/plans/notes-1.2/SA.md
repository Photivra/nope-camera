# Group SA of release 1.2.0: the developer reference on the site (#206, decision 197)

Plan: `docs/plans/1.2.0-developer-base.md` on `plan-1.2.0`, decision 197. Built on branch
`claude/project-thread-86bm56`, from `claude/project-thread-zwyv0c` at `78d86c76` (the site's WCAG
pass, #322, which this builds on), so that branch merges first. This note is removed before the
release pull request.

## What was built

- `scripts/site_api.py` turns the committed `docs/api/*.md` and the two guides into pages under
  `/developers/api/`: a home page, two guides, a page per module and a page per stable top-level
  declaration. The design is `docs/design/nope-site.md`, section 7.3.
- `scripts/site_checks.py` gains the `developers` group: each page's text against its committed file.
- `site/checks/api-sample.mjs` picks the declarations the browser checks load on each run;
  `browser-checks.mjs --all` loads every one.
- The footer of every page links "Developer reference"; `/llms.txt` lists the home page, the guides and
  the modules; the sitemap lists every page.

No app code, string or test changed.

## Choices to check in review

- Declarations marked as not promised are left out, one of the two options decision 197 gives.
- Pages say the version the site is built for, and the guides' links to repository files go to
  GitHub at that version's tag, so they work once the release is tagged.

## Waiting

- **Decision 186.** The guides' license paragraph is left out while it holds only its placeholder,
  and the build says so. Nothing on these pages makes a license statement of its own. The
  developer page of group MN, `/developers/`, is not built.
- **Group PK's API narrowing.** Regenerate `docs/api/` after it merges (on a Mac, `scripts/check-docs.sh <derived-data-path> --write`);
  the site's pages follow with no other change. Then run `scripts/test-check-site.sh` (its cases name
  `DetailFreeCopyWriter`) and `scripts/check-site.sh --preview`.
