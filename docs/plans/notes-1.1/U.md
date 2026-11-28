# Notes for group U of 1.1.0: test runs

**Integration (n110-wave0):** merged with the other wave 0 groups. Remove the three notes files
(`docs/plans/notes-1.1/A.md`, `U.md`, `Y.md`) before the pull request to `main`:
`scripts/check-repo.sh` fails while they are in the tree and not in `llms.txt`.

Issues: #159 (one recorded retry of a failed UI test), #162 (on-demand UI tests), #163 and the
Simulator setup part of #164 (the iOS 26 and watchOS 26 jobs), #187 (one command for every test).
Plan: `docs/plans/1.1.0.md` (branch `plan-1.1.0`), sections 3.34, 3.37, 3.38, 3.40, 5.2, 5.4c.
Branch `n110-U`, from `int-1.1.0` (c520b52).

## What changed

- **#159, the retry.** `scripts/ui-test-run-lib.sh` adds `-retry-tests-on-failure
  -test-iterations 2` to the UI test runs: a failed test runs once more in the same `xcodebuild`
  run. A test's result is read from its runs in the log: `passed`, `failed`, `skipped`,
  `interrupted`, or `flaky` (it both failed and passed). A flaky test passes the job, and the
  summary says "Passed with N flaky test(s)" and lists each one with its first failure. One retry
  in all, together with the second run after an infrastructure failure: a test cut short in the
  first run gets the second run as its retry, and a later run of it there isn't counted
  (`retry_not_counted`); a test that ran twice in the first run isn't run a third time. When
  `xcodebuild` ends with a failure status although every test passed, a shard passes only with
  the retry on, at least one test `flaky`, and every one of its tests with a result. The result rows gain `iterations`,
  `mode` and `first_failure`. The step output `flaky` gives the count. The retry is on by default
  only on GitHub Actions (`GITHUB_ACTIONS` set); `NOPE_UI_TEST_RETRY=0` or `=1` decides it
  anywhere; `NOPE_UI_TEST_SECOND_RUN=0` turns off the second run.
  `scripts/flaky-tests.sh` lists the flaky tests first, with the number of runs, and marks one
  flaky in two or more runs "open an issue". CI opens no issue.
  The parked branch `n110-159-retry` (3097725, never reviewed) ran each failed test again alone in
  its own `xcodebuild` run, with its own time budget. It wasn't reused: the plan names
  `-retry-tests-on-failure`, and the parked code could give a test cut short in the first run a
  third run. Its first-failure parsing and `unfinished_tests` were reused, changed.
- **#162, on demand.** New `.github/workflows/ui-tests-on-demand.yml`: `workflow_dispatch` only,
  `contents: read`, no secrets. Inputs: branch, test identifiers, device (iPhone, iPad, watch),
  OS (27, 26), repeat (1 to 20). The inputs reach the steps only as environment variables. The
  device is read from `build.yml`'s env by the new `scripts/run-ui-test-shard.sh --device-for`.
  iPad on 26 is refused, because `build.yml` has no such job. The tests run through
  `run-ui-test-shard.sh --only` or `run-watch-ui-tests.sh --only`, with
  `NOPE_UI_TEST_REPEAT=<n>` (`-test-iterations n`, no retry, no second run). Each identifier must
  have the form `Target/Class/testName` and must name a test in `App/<Target>`
  (`ui-test-run-lib.sh --only-testing`). The workflow uploads the per-test results and the result
  bundle. It builds against the published C2PA library, as the owner's Mac proof does.
- **#163 and #164, setup.** When preparing fails, and on an infrastructure failure, the job logs
  `xcrun simctl runtime list` and `xcrun simctl list devices`, which include unavailable
  devices. `scripts/add-simulator-runtime.sh` records what it added in
  `SIMULATOR_ADDED_RUNTIMES_FILE` (default `$RUNNER_TEMP`): platform, version, device type,
  name, runtime, and whether it downloaded the runtime. Before each new preparation (the second
  try, and the second run), the shard and watch scripts run it again for their device (`readd`),
  so a runtime or device that went away is added back, not looked up. The shard script then
  uses the new device identifier. `scripts/wait-for-simulator-runtimes.sh` also waits, up to
  300 s, until a runtime the job downloaded is `Ready` and available. When the runtime still
  isn't ready, it logs the state and returns, and the next try adds the runtime again. No
  `build.yml` line is needed: the record passes between the job's steps through `$RUNNER_TEMP`.
- **#187, one command.** New `scripts/run-all-tests.sh` (steps, options and output as in
  `docs/TESTING.md`, "Run every test locally before CI"). The `repo-checks` step runs every
  `run:` line of `repo-checks.yml`, so the steps that A and Y add there are included without an
  edit. The devices and the iPad skip are read from `build.yml`. Each UI test runs once
  (`NOPE_UI_TEST_RETRY=0`, `NOPE_UI_TEST_SECOND_RUN=0`), and only the UI test steps get that
  environment. New `scripts/test-run-all-tests.sh` is the drift test. It fails when a job of
  `build.yml`, `repo-checks.yml` or `pages.yml` has no step and no stated reason, or when a step
  stands for no job. It also runs the script against stand-ins. One step in `repo-checks.yml`
  runs it.
- **Documents.** `docs/TESTING.md`: the first section, "Run every test locally before CI" (the
  heading AGENTS.md already links to), now opens with the command, a table of its steps and
  options, and the idle-Mac sentence. The time is "not measured yet". "Flaky tests" is rewritten
  with the exception, stated exactly. "On-demand UI tests" is new, before "Siri and Shortcuts in
  the UI tests". `CONTRIBUTING.md` has one pointer.

## Tests and results (2026-11-28, on the Mac, bash 3.2 and Homebrew bash)

- `bash -n` on every changed script; `shellcheck -x` shows only the expected caller-variable,
  `SC1007` and `SC2016` notes. `actionlint` on the new workflow reports only the `xcode-27`
  runner label, as it does for `build.yml`.
- `scripts/test-ui-test-shards.sh`: all 167 cases passed. New cases cover a pass; a fail then a
  pass (flaky, job passes, listed with its first failure); two fails (job fails); a fail and a
  retry cut short; a flaky pass with a failure status, with and without a missing test; the
  retry turned off; repeated runs (counted, failing, no second run, a count out of range); the
  one-retry rule with the second run (not counted, not run a third time, a test that never
  started still gets its retry); `--iteration-args`; `--only-testing` with valid and invalid
  identifiers (a refused one runs nothing); the shard and watch scripts refusing a bad
  identifier; `--device-for` against `build.yml` for every choice; the workflow's trigger,
  permissions, secrets, input handling, Xcode, runner and runtime list. They also cover:
  unit-test jobs have no retry flag; a prepare failure logs the state and runs `readd`; the
  runtime record; a runtime and device that went away are added back; the wait for a downloaded
  runtime (ready, becomes ready, never ready, not listed); and the watch job's retry, which adds
  the watch back and runs on it, with stand-in scripts.
- `scripts/test-run-all-tests.sh`: all cases passed, including with `/bin/bash` 3.2 only on
  PATH. Two mutations were checked by hand: an iPhone shard without the once-only environment,
  and a job missing from the table. Both made the test fail.
- `scripts/run-all-tests.sh --only repo-checks`: every `repo-checks.yml` command passed in 2 m 30 s
  (under `taskpolicy -b nice -n 19`; shell and Python only).
- Not run: anything with a real `xcodebuild`, Simulator or UI test. A nope 1.0 UI proof run was
  using the Mac. The Ubuntu run of the shell tests (repo-checks runs them with Ubuntu's bash 5)
  also wasn't done: Docker would have competed with the proof run.

## For integration

- **`scripts/test-run-all-tests.sh` with group A's `build.yml`.** A adds the jobs `scope`,
  `unit-tests-run` and `docs-run`, and the drift test then fails on all three (checked against
  `origin/n110-A`). Add these rows to `jobs_table` in `scripts/run-all-tests.sh`:
  `build.yml	scope	-	decides which jobs a change needs; not a test`,
  `build.yml	unit-tests-run	unit-tests	unit tests with the coverage gate` and
  `build.yml	docs-run	docs	the DocC build and docs/api`. Also reword the `unit-tests` and
  `docs` rows as the reporting jobs. The same applies to any later job in those three workflows.
- **`docs/TESTING.md` outside U's sections:**
  - "UI test shards", the sentence "…is an infrastructure failure and is run again once; a test
    that failed is never run again (see "Infrastructure and test failures" below)" becomes
    "…is run again once; a test that fails runs once more in the same run, and a pass then is
    recorded as flaky (see "Flaky tests" below)".
  - "Infrastructure and test failures", **Test failure:** becomes "a test's result is failed: it
    failed, and failed again or was cut short on its retry (`Test Case '…' failed`). It isn't
    run again, whatever else happened in the run." **Infrastructure failure:** "no test failed"
    in place of "no test failed with a result". Add a sentence: "When preparing fails, or the
    run ends with an infrastructure failure, the job logs `xcrun simctl runtime list` and
    `xcrun simctl list devices`; a runtime and device that the job added
    (`scripts/add-simulator-runtime.sh`) are added again before the next preparation (issues
    #163, #164)." The summary's headings now include "Passed with N flaky test(s)".
  - "Simulator runtime disk images on the runner": add that the wait also covers a runtime the
    job downloaded, until it is Ready (up to 300 s), and that `add-simulator-runtime.sh` records
    what it added.
  - "Continuous integration": the `ui-tests 1/6 (iOS 26)` and `ui-tests-watch (watchOS 26)`
    rows can mention the re-add on retry; this is A's section.
- **`CHANGELOG.md`, [Unreleased]**, proposed:
  - Added: "CI: a UI test that fails runs once more in its job
    (`-retry-tests-on-failure -test-iterations 2`); a pass then passes the job and is recorded as
    flaky in the job summary and the per-test results, and `scripts/flaky-tests.sh` marks a test
    flaky in two or more runs for an issue. Unit tests never retry (`scripts/ui-test-run-lib.sh`;
    docs/TESTING.md, "Flaky tests"; issue #159)."
  - Added: "CI: the `ui tests on demand` workflow runs chosen UI tests on a chosen device and OS,
    each up to 20 times, started by hand (docs/TESTING.md, "On-demand UI tests"; issue #162)."
  - Added: "`scripts/run-all-tests.sh` runs every test CI runs, in CI's order, on a Mac
    (docs/TESTING.md, "Run every test locally before CI"; issue #187)."
  - Changed: "CI: when a Simulator can't be prepared, the iOS and watchOS jobs log the
    Simulator's runtimes and devices, and the iOS 26 and watchOS 26 jobs add their runtime and
    device again before the next try (issues #163, #164)."
- **`llms.txt`**: `scripts/check-repo.sh` fails until `docs/plans/notes-1.1/U.md` is listed, or
  until the notes are removed before the pull request to `main` (as for A's notes). No other
  new document.
- No strings, `docs/api` changes or `scripts/ui-test-shards.txt` changes.
- `scripts/owner-mac-ui-proof.sh` (no group's file) runs `run-ui-test-shard.sh` with the retry
  and the second run off (188d3ef2), so a pass on a second try counts as a failure there.

## For group A (`build.yml`)

- Keep the result bundle of a job with a flaky test: give each UI test step an `id` (for
  example `tests`) and change the bundle upload's `if: failure()` to
  `if: failure() || (steps.tests.outputs.flaky != '' && steps.tests.outputs.flaky != '0')`.
  This applies in `ui-tests-shard`, `ui-tests-ipad-shard`, `ui-tests-watch-run`,
  `ui-tests-watch-again`, `ui-tests-oldest-os` and `ui-tests-watch-oldest-os`.
- Comments that are now out of date: "A test failure is never run again" (the iPhone shard step,
  both watch run steps) and the paragraph above `ui-build`. A failed test now runs once more in
  its job, and a pass then is recorded as flaky.
- Time limits: a retry adds one more run of each failed test. The limits keep room for a second
  run of unfinished tests, so no change is expected. Check this against the first runs.
- Nothing else is needed. The runtime record goes from the "Add the … runtime" step to the test
  step through `$RUNNER_TEMP`.

## Review fixes (2026-11-28)

- `run-all-tests.sh`: each `repo-checks.yml` command runs in its own `bash -eo pipefail -c`, so a
  failure early in an `&&` list fails the step; a step that fails before any part runs (no
  commands, no shard count) is named as the failed step instead of the run passing.
- `ui-test-run-lib.sh`: the failure-status reclassification needs the retry and a `flaky` row;
  the retry defaults on only on GitHub Actions; `--only-testing` splits into an array, so no
  pattern is expanded. `ui-tests-on-demand.yml`: `shell: bash`, so a refused device fails the step.

## Real runs still needed (when the Mac is free, or in the release run)

1. One shard with `-retry-tests-on-failure -test-iterations 2` from `test-without-building
   -xctestrun`, with a test made to fail once. Confirm the log has two `started` lines and that
   `xcodebuild` exits 0 for a fail then a pass. The shard scripts allow a non-zero exit when
   every test has a result. The watch job, which runs a whole scheme, needs exit 0.
2. Confirm that `xcrun simctl runtime list -j` gives a downloaded runtime `"state": "Ready"` (the
   readiness wait reads that key).
3. A full `scripts/run-all-tests.sh` on the Mac, with the time recorded in `docs/TESTING.md`.
   Also `--site`, and `--oldest-os` with the 26.5 runtimes installed.
4. The shell tests on Ubuntu (an `ubuntu:24.04` container, or the `repo-checks` run):
   `scripts/test-ui-test-shards.sh` and `scripts/test-run-all-tests.sh`.
5. Once on `main` (decision 55 (a)): the on-demand workflow with iPhone 27, iPhone 26, watch 26
   and a repeat of 3, and a bad identifier, which must fail in the first step.
6. #163 and #164 are done when an iOS 26 or watchOS 26 job whose runtime or device goes away
   recovers on its retry with the state in its log, and when the iOS 26 shard passes in two
   consecutive CI runs (counted from runs the release needs anyway).

## Questions for the owner

- Settled in 188d3ef2: AGENTS.md names `scripts/run-all-tests.sh`, and the owner's Mac proof runs
  each UI test once (`NOPE_UI_TEST_RETRY=0`, `NOPE_UI_TEST_SECOND_RUN=0`).
- **`c2pa-lib`** isn't a step of `run-all-tests.sh`. It builds the library from source (Rust)
  and, for every change, runs the Release app's networking and Debug-only-strings checks. AGENTS
  scopes the library's checks to changes that touch it. Should the script gain a `--c2pa-lib`
  step for the Release checks?
- **On demand, iPad on iOS 26** is refused, because `build.yml` has no iPad 26 job. Is an iPad
  model on 26.5 wanted?
