"""Plans the UI tests of a CI run: which tests the run needs, less those that already passed on the
same app and tests (docs/TESTING.md, "Draft pull requests and tests that already passed").

    python3 -I scripts/ui_test_plan.py inputs [--root DIR]
    python3 -I scripts/ui_test_plan.py plan <inputs file> [--root DIR]

`inputs` prints what the checked-out commit's UI tests build from and run with, as JSON: the key of
everything but the test sources (`app`), and each test source with its git blob id (`tests`).
build.yml's scope job uploads it from every run as the artifact ui-tests-inputs-<first 16 digits of
the key>, so a later run finds the runs of the same app by that name. The key covers
scripts/ui-content-key.sh --without-tests and the parts of build.yml that choose Xcode, the
Simulators and how the app and its tests are built.

`plan` prints, one per line, for the scope job's outputs:

    planned=true|false      whether the planned jobs replace the iPhone and iPad shards
    plan_run=true|false     whether any iPhone or iPad test runs
    plan_matrix=<JSON>      the UI test jobs: {"include": [{"device", "part", "ids"}, ...]}
    plan_watch=true|false   whether the watch UI tests run (all of them, or none)
    plan_failed_iphone=<n>  how many tests failed earlier on the same app and tests, and so fail the
                            check whatever runs now; plan_failed_ipad and plan_failed_watch likewise
    plan_note_iphone=<text> what the check rests on; plan_note_ipad and plan_note_watch likewise

The tests a run needs: every UI test; on a draft pull request only the smoke tests and the ones
scripts/affected_tests.py chooses for its changes, or the smoke tests alone when a change can
affect every screen. A draft's checks have names of their own in build.yml, so they never stand in
for the required ones.

A result counts only from a build.yml run of this repository's own branches in the last MAX_DAYS
days, with the same app key, and only for a test that no test source changed since can affect: its
own function and everything it uses are as they were (scripts/changed_tests.py). For each device:

- a test that failed in any such run, or passed only on a second try, is failed: running it again
  on unchanged code can't clear it, only a fix can;
- a test that passed, or was skipped by its own condition, is not run again;
- any other test runs, one that was cut short included.

On a pull request that is ready for review (without the label ci:full), a pass also counts when only a
helper that several test files share changed since, unless the test failed in that run or a later one.
So after a failed run a fix of tests runs the fixed tests and those without a result. The run on main
after the merge doesn't count such a pass, and so runs those tests with the changed helper.

After a finished full run of the same pull request, on GitHub or as a proof from the owner's Mac, a change of the app needs fewer tests on a pull request
that is ready (without the label ci:full; docs/TESTING.md, "A fix of the app after the full run"): the
smoke tests, the tests scripts/affected_tests.py chooses for everything that changed since, and every
test that didn't pass in that run or whose own code changed. A shared Swift file of the app or the
package leads to no test of its own, so the smoke tests stand for it. Any other shared path, a text that
can't be traced or a run that can't be read needs every UI test. The run on main after the merge always
needs every UI test.

The watch UI tests run together unless every one of them has passed. When nothing is reused, nothing
failed and the run isn't a draft, or when anything goes wrong, a result that can't be read included,
it prints planned=false and the full suite runs in its shards. A draft whose earlier results can't be
read runs all of its chosen tests.

Environment of `plan`: NOPE_CI_EVENT, NOPE_CI_DRAFT and NOPE_CI_FULL_LABEL ("true" or not), BASE_SHA,
NOPE_HEAD_SHA and NOPE_CI_HEAD_REF (a pull request's), GITHUB_REPOSITORY, GH_TOKEN (actions: read), NOPE_GH (the gh command,
default gh; the tests use a stand-in), GITHUB_STEP_SUMMARY (optional).
"""

import base64
import concurrent.futures
import datetime
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.parse
import zipfile

# No __pycache__ beside the scripts: the Mac proof refuses a tree with untracked files.
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import affected_tests  # noqa: E402
import changed_tests  # noqa: E402
import hot_release  # noqa: E402
import shard_times  # noqa: E402
import test_only_fix  # noqa: E402
import watch_ui_test_shards  # noqa: E402

WORKFLOW = ".github/workflows/build.yml"
# The jobs of build.yml that build what the UI tests run.
BUILD_JOBS = ("ui-build", "ui-build-watch")
# GitHub updates its runner images about weekly, so an older pass is not taken as one of today's.
MAX_DAYS = 7
# A record's results are about 20 small downloads; the newest runs are read, and with more the
# full suite runs, since a failure in an unread one would be missed.
MAX_RUNS = 20
# About as long as a shard; the job's time limit leaves room for the setup and for one second run after an
# infrastructure failure.
PART_SECONDS = 6000
# The number that stands for a proof from the owner's Mac among the runs, and how many of a pull request's
# earlier commits are asked for one, as in scripts/mac-proof-probe.sh.
MAC = 0
MAX_PROOFS = 30
# The shared source files whose change after a full run is left to the smoke tests, and those among them
# that change how the UI tests drive the app, which need every test.
SHARED_SOURCES = re.compile(r"(?:App|Sources)/.+\.swift")
TEST_SUPPORT = re.compile(r"App/NopeApp/DebugTools/|Sources/NopeCore/Simulated")
FAILED = ("failed", "flaky")
PASSED = ("passed", "skipped")
KINDS = ("iphone", "ipad", "watch")
NAMES = {**dict(hot_release.DEVICES), "watch": "Apple Watch"}


class NoPlan(Exception):
    """The results can't be used; the message says why."""


def workflow_parts(text):
    """build.yml's top-level env block and its BUILD_JOBS, without comments and blank lines."""
    lines = [line.rstrip() for line in text.splitlines() if line.strip() and not line.strip().startswith("#")]
    kept, found, section, job = [], set(), "", ""
    for line in lines:
        if not line.startswith(" "):
            section, job = line.rstrip(":"), ""
        elif section == "jobs" and re.fullmatch(r"  [A-Za-z0-9_-]+:", line):
            job = line.strip().rstrip(":")
        name = "env" if section == "env" else job
        if name == "env" or name in BUILD_JOBS:
            kept.append(line)
            found.add(name)
    missing = {"env", *BUILD_JOBS} - found
    if missing:
        raise NoPlan(f"{WORKFLOW} has no {sorted(missing)[0]}")
    return "\n".join(kept)


def inputs(root, commit="HEAD"):
    """What the commit's UI tests build from and run with."""
    workflow = workflow_parts(hot_release.git(root, "show", f"{commit}:{WORKFLOW}"))
    app = test_only_fix.content_key_without_tests(root, commit) + "\n" + workflow
    tests = {}
    for entry in hot_release.git(root, "ls-tree", "-r", "-z", "--full-tree", commit).split("\0"):
        if entry:
            meta, path = entry.split("\t", 1)
            if test_only_fix.is_test_source(path):
                tests[path] = meta.split()[2]
    return {"app": hashlib.sha256(app.encode()).hexdigest(), "tests": tests}


def gh(path):
    """The bytes GitHub's API answers with."""
    try:
        return subprocess.run([os.environ.get("NOPE_GH") or "gh", "api", path], check=True, capture_output=True).stdout
    except (OSError, subprocess.CalledProcessError) as error:
        raise NoPlan(f"GitHub didn't answer {path.split('?')[0]}") from error


def artifacts(path):
    """Every artifact a list call names, over all its pages."""
    found, page = [], 1
    while True:
        answer = json.loads(gh(f"{path}{'&' if '?' in path else '?'}per_page=100&page={page}"))
        found += answer["artifacts"]
        if not answer["artifacts"] or len(found) >= answer["total_count"]:
            return found
        page += 1


def files(repo, artifact):
    """The texts of the artifact's files whose names end in .json or .jsonl."""
    if artifact["expired"]:
        raise NoPlan(f"the artifact {artifact['name']} of run {artifact['workflow_run']['id']} has expired")
    with zipfile.ZipFile(io.BytesIO(gh(f"repos/{repo}/actions/artifacts/{artifact['id']}/zip"))) as archive:
        return [archive.read(name).decode() for name in sorted(archive.namelist()) if name.endswith((".json", ".jsonl"))]


def recent(artifact, now):
    """Whether the artifact is at most MAX_DAYS old."""
    created = datetime.datetime.fromisoformat(artifact["created_at"].replace("Z", "+00:00"))
    return now - created <= datetime.timedelta(days=MAX_DAYS)


def records(repo, head, now):
    """[(run id, test sources, result rows)] of the usable runs of the same app."""
    listed = {}
    for artifact in artifacts(f"repos/{repo}/actions/artifacts?name=ui-tests-inputs-{head['app'][:16]}"):
        run = artifact["workflow_run"]
        # A fork's run could hold any text it likes, so only this repository's own branches count.
        if run["head_repository_id"] == run["repository_id"] and recent(artifact, now):
            listed.setdefault(run["id"], artifact)
    found = []
    for run_id, artifact in sorted(listed.items(), reverse=True):
        run = json.loads(gh(f"repos/{repo}/actions/runs/{run_id}"))
        if run["path"].split("@")[0] != WORKFLOW or run["event"] not in ("pull_request", "push"):
            continue
        if len(found) == MAX_RUNS:
            raise NoPlan(f"more than {MAX_RUNS} runs have the same app")
        texts = files(repo, artifact)
        if len(texts) != 1:
            raise NoPlan(f"run {run_id} has no single inputs file")
        recorded = json.loads(texts[0])
        if recorded["app"] != head["app"]:
            continue
        # Every attempt's results are listed, so a pass in a second attempt doesn't hide a failure.
        results = [each for each in artifacts(f"repos/{repo}/actions/runs/{run_id}/artifacts")
                   if each["name"].startswith("test-results-ui-tests")]
        with concurrent.futures.ThreadPoolExecutor(8) as pool:
            rows = [json.loads(line) for texts in pool.map(lambda each: files(repo, each), results)
                    for text in texts for line in text.splitlines() if line.strip()]
        found.append((run_id, recorded["tests"], rows))
    return found


def kind(device):
    """The device a result row names, as iphone, ipad or watch."""
    return "watch" if "Watch" in device else "ipad" if "iPad" in device else "iphone"


def last_results(rows):
    """{(kind, Class/test): [result, ...]}, the last result of each test in each job attempt: a
    test that an infrastructure failure cut short has a second row in the same attempt."""
    last = {}
    for row in rows:
        if row["mode"] == "once":
            place = kind(row["device"]), row["test"].replace("()", "")
            last.setdefault(place, {})[row["job"], str(row["run_attempt"])] = row["result"]
    return {place: list(results.values()) for place, results in last.items()}


def blob(root, repo, blob_id):
    """The text of a test source of an earlier run. After a squash merge the checkout doesn't have the
    pull request's commits, so GitHub is asked for what is missing."""
    here = subprocess.run(["git", "-C", root, "cat-file", "blob", blob_id], check=False, capture_output=True)
    if here.returncode == 0:
        return here.stdout.decode()
    return base64.b64decode(json.loads(gh(f"repos/{repo}/git/blobs/{blob_id}"))["content"]).decode()


def settled(root, repo, head, found, older_helpers):
    """({(kind, Class/test): run id} of the passes, the same of the failures, and of the passes made
    before a shared helper changed, which count only with older_helpers)."""
    passed, failed, older, fixed = {}, {}, {}, set()
    # The newest run first, so that a pass from before a failure doesn't count for a fixed test.
    for run_id, tests, rows in sorted(found, key=lambda each: each[0], reverse=True):
        changed = [path for path in set(tests) | set(head["tests"]) if tests.get(path) != head["tests"].get(path)]
        try:
            reached, own = changed_tests.compare(
                root, {path: blob(root, repo, tests[path]) if path in tests else None for path in changed})
        except ValueError:
            continue
        for place, results in last_results(rows).items():
            group = "watch" if place[0] == "watch" else "app"
            same = place[1] not in reached[group]
            if any(result in FAILED for result in results):
                if same:
                    failed.setdefault(place, run_id)
                else:
                    fixed.add(place)
            elif any(result in PASSED for result in results):
                if same:
                    passed.setdefault(place, run_id)
                elif older_helpers and place[1] not in own[group] and place not in fixed:
                    older.setdefault(place, run_id)
    passed = {place: run for place, run in passed.items() if place not in failed}
    return passed, failed, {place: run for place, run in older.items() if place not in failed and place not in passed}


def listed_tests(root):
    """{kind: {Class/test: seconds}} of every UI test."""
    lines = [line for line in shard_times.read_list(os.path.join(root, hot_release.SHARDS)) if isinstance(line, dict)]
    tests = {column: {line["name"]: line["seconds"][column][0] for line in lines if line[column] is not None}
             for column, _ in hot_release.DEVICES}
    tests["watch"] = {name: seconds for _, name, seconds in watch_ui_test_shards.listed_tests(root)}
    return tests


def needed(root, tests, draft_paths, draft_base):
    """({kind: tests the run needs}, a sentence for a draft's notes); draft_paths is None when the run
    isn't a draft's, and draft_base is the commit the draft starts from."""
    if draft_paths is None:
        return {each: set(tests[each]) for each in KINDS}, ""
    mode, watch, ids, _ = affected_tests.select(root, draft_paths, draft_base)
    chosen = hot_release.smoke_tests(root) | {each.split("/", 1)[1] for each in ids}
    need = {column: chosen & set(tests[column]) for column, _ in hot_release.DEVICES}
    if mode == "full":
        need["watch"] = set()
        return need, "A draft: only the smoke tests, because its changes can affect every screen."
    need["watch"] = set(tests["watch"]) if watch else set()
    return need, "A draft: only the smoke tests and the tests its changes can affect."


def tests_at(root, commit):
    """{(kind, Class/test)} of the UI tests listed at the commit."""
    with tempfile.TemporaryDirectory() as folder:
        for path in (hot_release.SHARDS, watch_ui_test_shards.LIST):
            place = os.path.join(folder, path)
            os.makedirs(os.path.dirname(place), exist_ok=True)
            with open(place, "w", encoding="utf-8") as handle:
                handle.write(hot_release.git(root, "show", f"{commit}:{path}"))
        return {(each, test) for each, tests in listed_tests(folder).items() for test in tests}


def full_run(root, repo, head, branch, base, commit, now):
    """(commit, runs) of the pull request's newest earlier commit whose full suite finished, or None: with
    every run of its app together, each of its UI tests passed, failed or was skipped by its own condition.
    Without one on GitHub, the newest commit with a proof from the owner's Mac, whose tests all passed."""
    earlier = [sha for sha in hot_release.git(root, "rev-list", f"{base}..{commit}").split() if sha != commit]
    listed = json.loads(gh(f"repos/{repo}/actions/workflows/{os.path.basename(WORKFLOW)}/runs"
                           f"?branch={urllib.parse.quote(branch, safe='')}&event=pull_request&per_page=100"))["workflow_runs"]
    seen = {head["app"]}
    for sha in dict.fromkeys(run["head_sha"] for run in sorted(listed, key=lambda each: each["id"], reverse=True)):
        if sha not in earlier:
            continue
        was = inputs(root, sha)
        if was["app"] in seen:
            continue
        seen.add(was["app"])
        found = records(repo, was, now)
        ended = {place for _, _, rows in found for place, results in last_results(rows).items()
                 if any(result in FAILED + PASSED for result in results)}
        if found and tests_at(root, sha) <= ended:
            return sha, found
    for sha in earlier[:MAX_PROOFS]:
        if mac_proof(root, sha):
            rows = [{"mode": "once", "device": NAMES[each], "test": test, "job": "", "run_attempt": 1, "result": "passed"}
                    for each, test in tests_at(root, sha)]
            return sha, [(MAC, inputs(root, sha)["tests"], rows)]
    return None


def mac_proof(root, sha):
    """Whether the commit has a valid proof from the owner's Mac of its own UI test inputs."""
    environment = {**os.environ, "NOPE_HEAD_SHA": sha, "NOPE_KEY_COMMIT": sha, "NOPE_BASE_SHA": os.environ["BASE_SHA"],
                   "GITHUB_STEP_SUMMARY": os.devnull}
    return subprocess.run(["scripts/check-owner-mac-proof.sh", "ui-tests", "skipped"], cwd=root, env=environment,
                          check=False, capture_output=True).returncode == 0


def since_full_run(root, repo, head, found, earlier):
    """({kind: tests}, a sentence for the notes) that a change of the app needs after the full run
    `earlier`, or None when it needs every UI test."""
    sha, runs = earlier
    changed = [path for path in hot_release.git(root, "diff", "--name-only", "-z", "--no-renames", sha, "HEAD").split("\0")
               if path and not test_only_fix.is_test_source(path)]
    if hot_release.VERSION_FILE in changed:
        # A new version or build number changes no screen but the one that shows it.
        was, now = (hot_release.VERSION_LINE.sub(r"\1", hot_release.git(root, "show", f"{commit}:{hot_release.VERSION_FILE}"))
                    for commit in (sha, "HEAD"))
        if was == now:
            changed.remove(hot_release.VERSION_FILE)
    shared, watch, ids, _ = affected_tests.trace(root, changed, sha)
    if any(not SHARED_SOURCES.fullmatch(path) or TEST_SUPPORT.match(path) for path in shared):
        return None
    chosen = hot_release.smoke_tests(root) | {each.split("/", 1)[1] for each in ids}
    passed, _, older = settled(root, repo, head, runs, True)
    # A test that failed on this app needs its fix checked, also when nothing leads to it.
    broken = {place for _, _, rows in found for place, results in last_results(rows).items()
              if any(result in FAILED for result in results)}
    need = {each: {test for test in tests if test in chosen or (each, test) in broken
                   or (each, test) not in passed and (each, test) not in older}
            for each, tests in listed_tests(root).items()}
    if watch or shared:
        need["watch"] = set(listed_tests(root)["watch"])
    where = "on the owner's Mac" if runs[0][0] == MAC else f"runs {named(run for run, _, _ in runs)}"
    return need, (f"A change after the full run on {sha[:8]} ({where}): the smoke tests, the tests "
                  "the change can affect and those that hadn't passed there. The full suite runs on main after the merge.")


def named(run_ids):
    """The runs, for a note."""
    return ", ".join(str(run) for run in sorted(set(run_ids)))


def plan(root, repo, head, found, draft_paths, draft_base=None, older_helpers=False, reduced=None):
    """The plan's outputs, as {name: value}. `reduced` is what since_full_run returned."""
    tests = listed_tests(root)
    need, draft = needed(root, tests, draft_paths, draft_base)
    need, since = reduced or (need, "")
    passed, failed, older = settled(root, repo, head, found, older_helpers)
    out, include, failures, reused = {}, [], {}, 0
    for each in KINDS:
        done = {test: passed[each, test] for test in need[each] if (each, test) in passed}
        broken = {test: failed[each, test] for test in need[each] if (each, test) in failed}
        kept = {test: older[each, test] for test in need[each] if (each, test) in older}
        rest = need[each] - set(done) - set(broken) - set(kept)
        if each == "watch":
            # The watch tests are short and run together: all of them, or none.
            out["plan_watch"] = "true" if rest else "false"
            if rest:
                rest, done, kept = set(need[each]), {}, {}
        else:
            for number, names in enumerate(hot_release.parts({test: tests[each][test] for test in rest}, PART_SECONDS), 1):
                include.append({"device": NAMES[each], "part": number,
                                "ids": ",".join(f"{affected_tests.TARGET}/{name}" for name in names)})
        reused += len(done) + len(kept)
        failures[each] = broken
        note = [each for each in (draft, since) if each]
        note.append(f"{NAMES[each]}: {len(need[each])} of {len(tests[each])} UI tests are needed; {len(rest)} run now.")
        if done:
            note.append(f"{len(done)} already passed on the same app and tests (runs {named(done.values())}).")
        if kept:
            note.append(f"{len(kept)} already passed on the same app, before a helper that several test files share changed "
                        f"(runs {named(kept.values())}); they run again on main after the merge.")
        if broken:
            shown = ", ".join(sorted(broken)[:10]) + (" and more" if len(broken) > 10 else "")
            note.append(f"{len(broken)} failed on the same app and tests and need a fix, not another run: {shown} "
                        f"(runs {named(broken.values())}).")
        if draft:
            note.append("The full suite runs when the pull request is ready for review.")
        out[f"plan_failed_{each}"] = str(len(broken)) if broken else ""
        out[f"plan_note_{each}"] = " ".join(note)
    if not (draft or since or reused or any(failures.values())):
        raise NoPlan("no earlier run has a result for this app and these tests")
    return {"planned": "true", "plan_run": "true" if include else "false",
            "plan_matrix": json.dumps({"include": include}), **out}


def main(argv, now=None):
    args = list(argv)
    root = "."
    if "--root" in args[:-1]:
        index = args.index("--root")
        root = args[index + 1]
        del args[index:index + 2]
    if args == ["inputs"]:
        print(json.dumps(inputs(root), sort_keys=True))
        return 0
    if args[:1] != ["plan"] or len(args) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    environment = os.environ.get
    now = now or datetime.datetime.now(datetime.timezone.utc)
    try:
        with open(args[1], encoding="utf-8") as handle:
            head = json.load(handle)
        repo, paths, base = environment("GITHUB_REPOSITORY"), None, None
        ready = (environment("NOPE_CI_EVENT") == "pull_request" and environment("NOPE_CI_DRAFT") != "true"
                 and environment("NOPE_CI_FULL_LABEL") != "true")
        if (environment("NOPE_CI_EVENT") == "pull_request" and environment("NOPE_CI_DRAFT") == "true"
                and environment("NOPE_CI_FULL_LABEL") != "true"):
            diff = hot_release.git(root, "diff", "--name-only", "-z", "--no-renames",
                                   f"{environment('BASE_SHA')}...{environment('NOPE_HEAD_SHA')}")
            paths = sorted(path for path in diff.split("\0") if path)
            base = hot_release.git(root, "merge-base", environment("BASE_SHA"), environment("NOPE_HEAD_SHA")).strip()
        try:
            found = records(repo, head, now)
        except (NoPlan, OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile):
            # A draft's run is small and stands in for nothing, so it runs without the earlier results.
            if paths is None:
                raise
            found = []
        reduced = None
        if ready:
            try:
                fork = hot_release.git(root, "merge-base", environment("BASE_SHA"), environment("NOPE_HEAD_SHA")).strip()
                earlier = full_run(root, repo, head, environment("NOPE_CI_HEAD_REF"), fork, environment("NOPE_HEAD_SHA"), now)
                reduced = earlier and since_full_run(root, repo, head, found, earlier)
            except Exception:  # Without an earlier full run that can be read, every UI test is needed.
                reduced = None
        out = plan(root, repo, head, found, paths, base, ready, reduced)
        reason = "\n".join(f"- {out[f'plan_note_{each}']}" for each in KINDS)
    except NoPlan as error:
        out, reason = {"planned": "false"}, f"The full suite runs: {error}."
    except Exception as error:  # Whatever goes wrong, the full suite runs.
        out, reason = {"planned": "false"}, f"The full suite runs: the earlier results couldn't be read ({type(error).__name__})."
    for name, value in out.items():
        print(f"{name}={value}")
    with open(environment("GITHUB_STEP_SUMMARY") or os.devnull, "a", encoding="utf-8") as summary:
        summary.write(f"### UI test plan\n\n{reason}\n\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
