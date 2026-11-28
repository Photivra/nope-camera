# Group A notes: CI scope (#85)

**Integration (n110-wave0):** merged with the other wave 0 groups. Remove the three notes files
(`docs/plans/notes-1.1/A.md`, `U.md`, `Y.md`) before the pull request to `main`:
`scripts/check-repo.sh` fails while they are in the tree and not in `llms.txt`.

Branch `n110-A`, from `int-1.1.0` (c520b52). Plan section 3.4; decisions 18 (a) and 19 (a).

## What changed

- **`scripts/ci-scope.sh <base> <head>`** (new). Lists the changed paths with
  `git diff --name-only -z --no-renames <base>...<head>`, gives each the group of the first
  matching rule, and prints one line, `app=true` or `app=false`. The job summary lists each path
  with its group (escaped with `printf %q`, after the group name, in a code block, at most 200)
  and the reason. Full run: an event other than `pull_request`; a pull request to `main` from
  `release-*`, `release/*` or `int-*`; the label `ci:full`, from the event or read again with
  `gh` (so a re-run after adding the label is full); a missing base or head commit, a failing or
  empty diff, an unusable rules file, unreadable labels, or any path in `app`, `ci` or `none`.
  An unexpected exit still prints `app=true`.
- **`scripts/ci-scope-rules.txt`** (new): the ordered rules. As in the plan's table, plus three
  files the unit tests read, which are in the app group: `LICENSE` and `NOTICE`
  (`AboutScreenTests` compares the bundled copies) and `docs/design/tokens.md`
  (`DesignTokensTests`). The plan put `LICENSE` and `NOTICE` in the docs group; a light run on a
  change to them would have skipped the test that checks them. Also added: any `*.xcodeproj`,
  `*.xcworkspace` (app).
- **`scripts/ci-required.sh [--or-owner-mac-proof] <check> <scope result> <scope app> <work result>…`**
  (new): the one reporting rule. Fails when a work job failed or was canceled; passes "Ran and
  passed" when all passed; passes "Not needed for this change" only when the scope job succeeded
  with `app=false` and every work job was skipped (or passed); fails otherwise, for example work
  skipped on a full run. With `--or-owner-mac-proof`, everything except "Not needed" goes to
  `scripts/check-owner-mac-proof.sh` with the combined result, as before.
- **`.github/workflows/build.yml`**: a `scope` job first (Ubuntu, full history, `contents: read`
  and `pull-requests: read`; branch names, labels and the PR number reach the script through the
  environment only). Every other job needs `scope`. Work jobs run on
  `!cancelled() && needs.scope.outputs.app != 'false' && <their own needs succeeded>`, so a failed
  or canceled scope job means a full run. `unit-tests` and `docs` were split: the work is now
  `unit-tests-run` and `docs-run`, and `unit-tests` and `docs` are reporting jobs on Ubuntu.
  `ui-tests`, `ui-tests-ipad`, `ui-tests-watch` and `oldest-os` now call `ci-required.sh`.
  `file-compat` needs `unit-tests-run`. Required check names are unchanged; checked against the
  `main` ruleset on 2026-11-28: `repo-checks`, `unit-tests`, `ui-tests`, `docs`, `ui-tests-ipad`,
  `ui-tests-watch`. Triggers are unchanged (pull requests and pushes to `main`), with no `paths`
  filter.
- **`scripts/test-ci-scope.sh`** (new, 107 cases), run in `repo-checks`: every case of the plan
  (documents only, app only, both, no group, CI file, a move from `docs/` to `Sources/`, deleted
  files, empty diff, missing base and head, no common ancestor, a base that looks like an option,
  a string catalog and `.docc`/`.xcassets` under `docs/`, `docs/api`, paths with spaces, a newline,
  backticks and `$(…)`, documents paths containing `Sources` and `App`, 250 paths, the release
  branch names, the label from the event and read again, unreadable labels, broken rules files),
  the reporting script (including the proof path through a stand-in), and a check that every
  `build.yml` job needs `scope` and is either a gated work job or an `if: always()` reporting job
  that runs `ci-required.sh`, with the six reporting names required. The check is itself tested
  on five broken copies of the workflow.
- **`.github/workflows/repo-checks.yml`**: one step at the end, `scripts/test-ci-scope.sh`.
- **`docs/TESTING.md`**, "Continuous integration": the job table updated (`scope`,
  `unit-tests-run`, `docs-run`, the reporting rows) and a new subsection, "Which changes run which
  jobs": the groups, the full-run rules, the reporting rule, how to force a full run, and a local
  dry run.

## Tests run (on the Mac, shell only, no build)

- `scripts/test-ci-scope.sh`: all 107 passed (macOS `/bin/bash` 3.2).
- `shellcheck` on the three new scripts: clean. `bash -n`: clean.
- `actionlint` on `build.yml`: no new findings (the three it reports, and the unknown `xcode-27`
  label, are on lines this branch doesn't change). `repo-checks.yml`: clean.
- Unchanged checks that read `build.yml` or the scripts: `scripts/ui-test-shards.sh check`,
  `scripts/test-ui-test-shards.sh`, `scripts/test-owner-mac-proof.sh`,
  `scripts/test-check-security.sh`, `scripts/check-security.sh`, `scripts/check-repo.sh` (before
  this notes file was added): all passed.
- A dry run of `ci-scope.sh` on this branch against `origin/main`: full run, as expected.
- Group U's `build.yml` changes on `origin/n110-159-retry` (3097725b) merge with this branch
  without conflicts (`git merge-tree`); on the merged file `test-ci-scope.sh` passes and
  `actionlint` reports nothing new.

## For integration

- **Group U's `build.yml` lines:** not on this branch. U's branch `n110-159-retry` (3097725b)
  changes `build.yml` itself (`NOPE_TEST_TIME_LIMIT_MINUTES`, `id: tests`, step time limits, the
  retry result bundles); it merges cleanly with this branch. Merge both, then run
  `scripts/test-ci-scope.sh` on the result. If U's final branch differs, any job it adds to
  `build.yml` must need `scope` and follow one of the two patterns, or the test fails.
- **Group W** later removes the iPad `-skip-testing` line in `build.yml`; no conflict with this
  change.
- **`llms.txt`**: `scripts/check-repo.sh` fails until `docs/plans/notes-1.1/A.md` is listed in
  `llms.txt`, or the notes are removed before the pull request to `main`.
- **`CHANGELOG.md`**: one line, for example "CI: pull requests that change only documents, store
  text or the site skip the build and test jobs; the required checks report that they weren't
  needed (#85)."
- **`docs/TESTING.md`, "Quick checks"** (outside A's section): add `scripts/test-ci-scope.sh`.
- **`scripts/ui-content-key.sh`** (not A's file, optional): the four new scripts are UI test
  inputs under its current rule (every file under `scripts/` but the proof scripts), so they
  change the content key. They don't affect the UI tests; leaving them as inputs is harmless.
- **Group Y** also adds one step to `repo-checks.yml`; whichever merges second keeps both.
- **Run order on the joint pull request to `main` (decision 55 a):** that pull request changes
  `.github/` and `scripts/`, so its own run is full.

## Needs a CI run later

- The workflow logic (job conditions, outputs, the reporting jobs) can only be proven on GitHub.
  On the first pull request after this reaches `main`, check: the `scope` summary; on a
  documents-only pull request, that the macOS jobs are skipped and the six reporting checks pass
  with "Not needed for this change"; on a full run, that every check reports "Ran and passed".
  Branch protection must still see `unit-tests` and `docs` as the same checks (same names, now on
  Ubuntu).
- The tests ran here with bash 3.2 only; `repo-checks` runs them with the Ubuntu runner's bash 5.
  The one assertion that depends on `printf %q`'s format checks only the start of the escaped
  newline path.
- No owner decision is open for this group.
