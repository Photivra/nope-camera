#!/usr/bin/env python3
"""Stops the site's January 1 run unless it would publish the live site with only its copyright
years changed (issue #209).

    scripts/site_release_guard.py [--commit REF] [--date YYYY-MM-DD]

The scheduled run publishes main with no one watching, so it may change nothing but the
copyright years. This builds the site twice with the same build date (today in UTC, or --date):
from HEAD, and from the live site's commit, the newest deployment to github-pages whose status is
"success", read from the GitHub API with the workflow's token (GITHUB_TOKEN and
GITHUB_REPOSITORY; the job needs `deployments: read`). The two builds must be identical except
for the copyright years ("© 2026", "© 2026–2027") and the commit each was built from. Any other
difference stops the run and lists the pages and files, and so does a copyright year that isn't
the build year's ("© 2026" to the build year) in main's build, or an earlier form of it in the
live site's. A live site that can't be found or built, or site tools (site/package.json, its lock
file, site/.nvmrc) changed since the live site, stop it too. The maintainer then checks and runs
the workflow by hand, which doesn't run this guard. --commit compares with that commit (a SHA,
tag or branch) instead of asking GitHub. Neither build sees GITHUB_TOKEN. Needs git and
site/node_modules (the pinned Tailwind CLI), as scripts/build-site.py does.
"""
import argparse
import datetime
import http.client
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
API = "https://api.github.com"
ENVIRONMENT = "github-pages"
RETRY_SECONDS = 10
SHA = re.compile(r"[0-9a-f]{40}")
# The first copyright year, as FIRST_COPYRIGHT_YEAR in scripts/build-site.py. Kept here on its own
# so the guard checks the build rather than trusting the build's own rule.
FIRST_YEAR = 2026
# The site's pinned tools. The live checkout builds with this checkout's, so they must be the same.
SITE_TOOLS = ["site/package.json", "site/package-lock.json", "site/.nvmrc"]

# Builds one checkout's site with its own scripts/build-site.py, as a publishing build, with the
# build date fixed, so both builds share one date whatever their build script's age.
BUILD_WITH_DATE = """
import datetime, importlib.util, pathlib, sys
spec = importlib.util.spec_from_file_location("build_site", "scripts/build-site.py")
build_site = importlib.util.module_from_spec(spec)
# Registered first: the build passes itself to the manual's pages as sys.modules[__name__].
sys.modules["build_site"] = build_site
spec.loader.exec_module(build_site)
day = datetime.date.fromisoformat(sys.argv[2])
if hasattr(build_site, "utc_today"):
    build_site.utc_today = lambda: day
elif sys.argv[3] == "fixed":
    sys.exit("build-site: this build script has no utc_today, so --date can't set its build date")
try:
    build_site.build(pathlib.Path(sys.argv[1]), False)
except build_site.BuildError as error:
    sys.exit(f"build-site: {error}")
"""
TEXT_SUFFIXES = {".html", ".xml", ".txt", ".css", ".json", ".webmanifest", ".svg", ".js"}
# The site's own notice: the years, then the holder of store/metadata/en-US/copyright.txt. Any other
# "© 2026" (Help's example of a copyright line, the developer reference's code samples) is text,
# whose year stays as written, so it's compared like the rest of the page.
COPYRIGHT_YEARS = re.compile("© ([0-9]{4})(?:–([0-9]{4}))?(?= Shackelford Creative, LLC)")


class GuardError(Exception):
    """A reason the scheduled run mustn't publish; printed without a traceback."""


def git(*args, cwd=ROOT):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)


# ---------------------------------------------------------------------------------------------
# The live site's commit


def transient(error):
    """A network failure, a broken HTTP answer or a server-side HTTP error (429, 5xx), worth one
    more try."""
    if isinstance(error, urllib.error.HTTPError):
        return error.code == 429 or error.code >= 500
    return isinstance(error, (OSError, http.client.HTTPException))


def github_fetch(path, opener=urllib.request.urlopen, sleep=time.sleep):
    """GET a GitHub REST API path with the workflow's token; returns the parsed JSON. A
    transient error is tried once more after a short pause."""
    token = os.environ.get("GITHUB_TOKEN")
    if not token:
        raise GuardError("GITHUB_TOKEN is not set, so the live site's commit can't be read")
    request = urllib.request.Request(f"{API}{path}", headers={
        "Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "site-release-guard",
    })
    for attempt in (1, 2):
        try:
            with opener(request, timeout=30) as response:
                return json.load(response)
        except ValueError as error:
            raise GuardError(f"the GitHub API's answer for {path} isn't JSON ({error})") from error
        except (OSError, http.client.HTTPException) as error:
            if attempt == 1 and transient(error):
                sleep(RETRY_SECONDS)
                continue
            raise GuardError(f"the GitHub API request for {path} failed: {error}") from error


def live_commit(repository, fetch):
    """The commit of the newest deployment to github-pages whose latest status is "success".

    A newer successful deployment marks the older ones "inactive", and a failed one never reaches
    "success", so the first one found, newest first, is the live site. None if there is none."""
    deployments = fetch(f"/repos/{repository}/deployments?environment={ENVIRONMENT}&per_page=100")
    if not isinstance(deployments, list):
        raise GuardError("the GitHub API's list of deployments isn't a list")
    for deployment in deployments:
        if not isinstance(deployment, dict) or not isinstance(deployment.get("id"), int) \
                or not isinstance(deployment.get("sha"), str) or not SHA.fullmatch(deployment["sha"]):
            raise GuardError("the GitHub API returned a deployment without an id and a commit SHA")
        statuses = fetch(f"/repos/{repository}/deployments/{deployment['id']}/statuses?per_page=1")
        if not isinstance(statuses, list) or (statuses and not isinstance(statuses[0], dict)):
            raise GuardError(f"the GitHub API's statuses of deployment {deployment['id']} aren't a list")
        if statuses and statuses[0].get("state") == "success":
            return deployment["sha"]
    return None


def resolve(commit):
    """The full SHA of `commit`, fetched from origin if this clone doesn't have it (the live
    commit may be on a release branch deleted after its merge)."""
    found = git("rev-parse", "--verify", "--quiet", f"{commit}^{{commit}}")
    if found.returncode != 0 and git("fetch", "--quiet", "--no-tags", "origin", commit).returncode == 0:
        found = git("rev-parse", "--verify", "--quiet", "FETCH_HEAD^{commit}")
    if found.returncode != 0:
        raise GuardError(f"the commit {commit} isn't in this clone and couldn't be fetched from origin")
    return found.stdout.strip()


# ---------------------------------------------------------------------------------------------
# The two builds


def build(checkout, out, day, fixed, label):
    """Builds `checkout`'s site into `out` with its own build script, dated `day`. `fixed`: the
    date was given (--date), so a build script that can't take it fails. The build never sees the
    workflow's token."""
    env = {key: value for key, value in os.environ.items() if key != "GITHUB_TOKEN"}
    result = subprocess.run([sys.executable, "-c", BUILD_WITH_DATE, str(out), day.isoformat(),
                             "fixed" if fixed else "today"], cwd=checkout, capture_output=True, text=True, env=env)
    if result.returncode != 0:
        lines = (result.stderr or result.stdout).strip().splitlines()
        raise GuardError(f"the site at {label} doesn't build: {lines[-1] if lines else 'no output'}")


def expected_years(year):
    """The copyright years a site built in `year` must show: "2026", or "2026–2027" and on."""
    return str(FIRST_YEAR) if year <= FIRST_YEAR else f"{FIRST_YEAR}\u2013{year}"


def year_problems(path, text, day, live):
    """Copyright years that aren't right for a build on `day`: main's build must show exactly the
    build year's; the live site's, the same or an earlier form (a site built in an earlier year)."""
    problems = []
    for match in COPYRIGHT_YEARS.finditer(text):
        first, last = int(match.group(1)), int(match.group(2) or match.group(1))
        if live:
            ok = first == FIRST_YEAR and (match.group(2) is None or FIRST_YEAR < last <= day.year)
        else:
            ok = match.group(0) == f"\u00a9 {expected_years(day.year)}"
        if not ok:
            which = "the live site has" if live else "main's build has"
            problems.append((path, f"{which} \u201c{match.group(0)}\u201d, not \u201c\u00a9 {expected_years(day.year)}\u201d"
                             + (" or an earlier form" if live else "")))
    return problems


def normalized(path, commits):
    """A built file's bytes, with the copyright years and the commit it was built from (in full
    and as the 7-character short form) replaced by placeholders in text files."""
    data = path.read_bytes()
    if path.suffix not in TEXT_SUFFIXES:
        return data
    text = data.decode("utf-8")
    for sha in commits:
        text = text.replace(sha, "{commit}").replace(sha[:7], "{commit}")
    return COPYRIGHT_YEARS.sub("\u00a9 {years}", text).encode("utf-8")


def differences(live_out, head_out, commits, day):
    """The built files that differ between the two builds, beyond the copyright years and the
    commit stamp, and any copyright years that are wrong: (path, what) pairs, sorted."""
    def files(out):
        return {str(p.relative_to(out)) for p in out.rglob("*") if p.is_file()}

    live_files, head_files = files(live_out), files(head_out)
    found = [(path, "only in main's build") for path in head_files - live_files]
    found += [(path, "only in the live site") for path in live_files - head_files]
    for out, live in ((head_out, False), (live_out, True)):
        for path in sorted(head_files if not live else live_files):
            if pathlib.Path(path).suffix in TEXT_SUFFIXES:
                found += year_problems(path, (out / path).read_text(encoding="utf-8"), day, live)
    for path in live_files & head_files:
        if normalized(live_out / path, commits) != normalized(head_out / path, commits):
            found.append((path, "changed"))
    return sorted(found)


def compare(base, day, fixed):
    """Builds HEAD and `base` with the build date `day`; returns their differences."""
    if not (ROOT / "site/node_modules/.bin/tailwindcss").exists():
        raise GuardError("site/node_modules is missing: run npm ci --ignore-scripts in site/ first")
    live_sha = resolve(base)
    head_sha = git("rev-parse", "HEAD").stdout.strip()
    tools = git("diff", "--quiet", live_sha, "HEAD", "--", *SITE_TOOLS)
    if tools.returncode != 0:
        raise GuardError(f"the site tools changed since the live site ({live_sha[:7]}): "
                         f"{', '.join(SITE_TOOLS)} must be the same to compare the builds")
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        live = tmp / "live"
        try:
            added = git("worktree", "add", "--quiet", "--detach", str(live), live_sha)
            if added.returncode != 0:
                raise GuardError(f"couldn't check out {live_sha[:7]}: {added.stderr.strip()}")
            # The live checkout builds with this checkout's pinned tools (the same, checked above).
            linked = live / "site/node_modules"
            if not os.path.lexists(linked):
                linked.symlink_to(ROOT / "site/node_modules")
            build(live, tmp / "live-out", day, fixed, f"the compared commit ({live_sha[:7]})")
            build(ROOT, tmp / "head-out", day, fixed, f"this commit ({head_sha[:7]})")
            return differences(tmp / "live-out", tmp / "head-out", [live_sha, head_sha], day)
        finally:
            git("worktree", "remove", "--force", str(live))
            git("worktree", "prune")


def main(argv=None, fetch=github_fetch):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--commit", help="compare with this commit, tag or branch instead of the live site's")
    parser.add_argument("--date", help="the build date, YYYY-MM-DD (default: today, UTC)")
    args = parser.parse_args(argv)
    try:
        day = (datetime.date.fromisoformat(args.date) if args.date
               else datetime.datetime.now(datetime.timezone.utc).date())
        base, label = args.commit, args.commit
        if not base:
            repository = os.environ.get("GITHUB_REPOSITORY")
            if not repository:
                raise GuardError("GITHUB_REPOSITORY is not set, so the live site's commit can't be read")
            base = live_commit(repository, fetch)
            if not base:
                raise GuardError(f"no successful deployment to {ENVIRONMENT} was found, so there is no "
                                 "live site to compare with")
            label = f"the live site ({base[:7]})"
        found = compare(base, day, bool(args.date))
    except (GuardError, ValueError) as error:
        print(f"site release guard: {error}. Check main and run the site workflow by hand from main "
              "(docs/RELEASING.md, \"Each January 1\").", file=sys.stderr)
        return 1
    if found:
        print(f"site release guard: built on {day}, main's site differs from {label} in more than the "
              "copyright years, so the scheduled run doesn't publish it. Check these pages and files, "
              "then run the site workflow by hand from main (docs/RELEASING.md, \"Each January 1\"):",
              file=sys.stderr)
        for path, what in found:
            print(f"  {path} ({what})", file=sys.stderr)
        return 1
    print(f"site release guard: built on {day}, main's site matches {label} apart from the copyright years")
    return 0


if __name__ == "__main__":
    sys.exit(main())
