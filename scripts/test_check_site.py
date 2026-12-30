#!/usr/bin/env python3
"""Tests the site's build rules and checks: each rule gets a passing and a failing case. Also tests
the local preview, scripts/preview-site.sh, against servers it starts on 127.0.0.1.

Run by scripts/test-check-site.sh. Works in a temporary copy of the files the build reads (a
fresh git repository, so the "Last updated" rules can be tested), with site/node_modules linked
in for the Tailwind CLI. Standard library only.
"""
import contextlib
import datetime
import hashlib
import http.client
import importlib.util
import io
import json
import os
import pathlib
import re
import queue
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
# The files the build reads, the site's checks and January 1 guard, and the pinned tools' files.
COPY = [
    "scripts/build-site.py", "scripts/site_checks.py", "scripts/site_release_guard.py",
    "site/site.json", "site/content", "site/templates", "site/styles", "site/assets", "site/tools",
    "site/package.json", "site/package-lock.json", "site/.nvmrc",
    "docs/store/privacy-policy-draft.md", "docs/store/accessibility-label.md", "docs/store/README.md",
    "docs/design/tokens.md", "store/metadata/en-US", "store/accessibility-status.json",
    "store/screenshots/captions/en-US.json",
    "Config/Base.xcconfig", "CHANGELOG.md", "README.md", "NOTICE",
    "manual", "scripts/manual_tool.py", "scripts/site_manual.py", "llms.txt",
    "scripts/preview-site.sh",
    "scripts/site_api.py", "scripts/site_style_chart.py", "docs/BUILDING-YOUR-OWN-CAMERA.md", "docs/BUILDING-AN-INTERFACE.md",
    # What a file may hold (/file-data/): its builder and the list the code's tests check.
    "scripts/site_file_data.py", "docs/file-data.json",
]
# Folders and files the guides link and show (scripts/site_api.py), and the store pictures the home
# page's are made from: linked in, read-only.
LINKED = ["AGENTS.md", "docs/*.md", "docs/design/*.html", "docs/design/screens/example-*.png", "Examples", "Tools",
          "store/screenshots/en-US/IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE/*.png"]
# The API reference's modules, each cut to about this many characters of its docs/api/ file: the
# cases build and check the site a few hundred times, and the whole reference would double their time.
API_BYTES = 6000
# Mirrored files that cases edit: copied into the test tree as real files.
EDITED_APP_FILES = ["App/NopeUI/AccessibilitySettingsView.swift", "App/NopeUI/AboutScreen.swift",
                    "App/NopeUIResources/Honesty.xcstrings"]
# Read-only inputs of the manual (String Catalogs, identifiers, test names): mirrored into the test
# tree as real folders of symbolic links, which is quick; `edit` refuses to write through a link.
MIRROR = ["Sources", "App", "Tests"]
# Repository checks a topic's tests: may name (manual/FORMAT.md): linked in as files.
MIRROR_FILES = ["scripts/check-*.sh"]
# The build reads every date in UTC, so the tests do too.
TODAY = datetime.datetime.now(datetime.timezone.utc).date().isoformat()
# The app version the repo is on, so the cases follow each release.
APP_VERSION = re.search(r"^MARKETING_VERSION = (\S+)$", (ROOT / "Config/Base.xcconfig").read_text(), re.M).group(1)
NEXT_VERSION = re.sub(r"\d+$", lambda m: str(int(m.group()) + 1), APP_VERSION)
# The year the tests' builds are made in (UTC), for the footer's copyright years.
BUILD_YEAR = int(TODAY[:4])
# The end of a link that opens in a new tab, from its address on.
NEW_TAB = ' target="_blank" rel="noopener">{}<span class="sr-only"> (opens in a new tab)</span></a>'
# The test tree's first commit is dated before every "Last updated" in the repository, so the
# staleness rules pass on the unchanged files whatever day the tests run.
TREE_DATE = "2026-01-01T12:00:00+0000"
failures = []
passed = 0


def run(cmd, cwd, env=None):
    return subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, env=env)


def git(tree, *args, date=None):
    env = {**os.environ, "GIT_AUTHOR_NAME": "test", "GIT_AUTHOR_EMAIL": "test@example.invalid",
           "GIT_COMMITTER_NAME": "test", "GIT_COMMITTER_EMAIL": "test@example.invalid"}
    if date:
        env.update(GIT_AUTHOR_DATE=date, GIT_COMMITTER_DATE=date)
    result = run(["git", *args], tree, env=env)
    if result.returncode != 0:
        sys.exit(f"git {' '.join(args)} failed: {result.stderr}")


def make_tree(base):
    tree = pathlib.Path(base) / "repo"
    for folder in MIRROR:
        mirror(ROOT / folder, tree / folder)
    for pattern in MIRROR_FILES:
        for source in ROOT.glob(pattern):
            target = tree / source.relative_to(ROOT)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.symlink_to(source)
    copy_api(tree)
    for item in EDITED_APP_FILES:
        (tree / item).unlink()
        shutil.copy(ROOT / item, tree / item)
    for item in COPY:
        source, target = ROOT / item, tree / item
        target.parent.mkdir(parents=True, exist_ok=True)
        if source.is_dir():
            shutil.copytree(source, target)
        else:
            shutil.copy(source, target)
    for pattern in LINKED:
        for source in ROOT.glob(pattern):
            target = tree / source.relative_to(ROOT)
            target.parent.mkdir(parents=True, exist_ok=True)
            if not target.exists():
                target.symlink_to(source)
    (tree / "site/node_modules").symlink_to(ROOT / "site/node_modules")
    # Cases edit page text without committing, which the build dates today (UTC): the pages'
    # "Last updated" dates are today too, so only the rule a case tests can stop its build.
    for page in ("site/content/support.json", "site/content/accessibility.json", "site/content/file-data.json"):
        set_last_updated(tree, page, TODAY)
    # The cases start from the site before the app is on the App Store (no id, no badge), whatever
    # the repository's site.json says; "available" below checks the published state.
    config = tree / "site/site.json"
    config.write_text(re.sub(r'"appStoreId": [^,]+,\n  "available": (true|false),', '"appStoreId": null,\n  "available": false,',
                             config.read_text(), count=1))
    (tree / "site/assets/app-store-badge.svg").unlink(missing_ok=True)
    policy = tree / "docs/store/privacy-policy-draft.md"
    # Its effective date is an old one, so that finishing it (tree_policy_done) changes its text also
    # on the day the repository's policy takes effect.
    policy.write_text(re.sub(r"(?m)^Effective date: .+?\. Last updated: [0-9-]+\.",
                             f"Effective date: 2026-01-01. Last updated: {TODAY}.", policy.read_text(), count=1))
    link_every_topic(tree)
    git(tree, "init", "-q")
    git(tree, "add", "-A")
    git(tree, "commit", "-q", "-m", "test tree", date=TREE_DATE)
    return tree


def copy_api(tree):
    """Of each docs/api/ file, the first public top-level declarations with their members."""
    (tree / "docs/api").mkdir(parents=True)
    for source in (ROOT / "docs/api").glob("*.md"):
        kept = ""
        for part in re.split(r"(?m)^(?=## `[^/`\n]+`$)", source.read_text(encoding="utf-8")):
            if re.match(r"## `[^`]+`\n\npublic, ", part) and len(kept) < API_BYTES:
                kept += part
        (tree / "docs/api" / source.name).write_text(kept, encoding="utf-8")


def mirror(source, target):
    for directory, folders, names in os.walk(source):
        here = target / pathlib.Path(directory).relative_to(source)
        here.mkdir(parents=True, exist_ok=True)
        for name in names:
            (here / name).symlink_to(pathlib.Path(directory) / name)


def output_topics():
    spec = importlib.util.spec_from_file_location("site_manual", ROOT / "scripts" / "site_manual.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    _, document, _, errors = module.load(ROOT)
    if errors or document is None:
        sys.exit("test setup: manual/ has errors; run scripts/check-manual.sh")
    return [topic["id"] for topic in document["topics"]]


def link_every_topic(tree):
    """The rule that every topic page has links in from two other topic pages is tested on its own
    cases; so that the good build doesn't depend on how the topics link today, two topics of the
    test tree list every topic as related."""
    ids = output_topics()
    for topic_id in ids[:2]:
        path = tree / "manual/en-US" / f"{topic_id}.md"
        text = path.read_text(encoding="utf-8")
        others = ", ".join(i for i in ids if i != topic_id)
        text, count = re.subn(r"(?m)^related: .*$", f"related: {others}", text, count=1)
        if not count:
            text = re.sub(r"(?m)^tests: ", f"related: {others}\ntests: ", text, count=1)
        path.write_text(text, encoding="utf-8")


def png(width, height):
    """A small grey PNG, written with the standard library."""
    def chunk(kind, data):
        return len(data).to_bytes(4, "big") + kind + data + zlib.crc32(kind + data).to_bytes(4, "big")
    rows = b"".join(b"\x00" + b"\x80" * width for _ in range(height))
    header = width.to_bytes(4, "big") + height.to_bytes(4, "big") + bytes([8, 0, 0, 0, 0])
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")


def replace_file(path, data):
    """Writes a file of the test tree. A mirrored file is a link to the repository's own, so the
    link is removed first and the repository's file is never written."""
    path.unlink(missing_ok=True)
    if isinstance(data, str):
        path.write_text(data, encoding="utf-8")
    else:
        path.write_bytes(data)


def add_picture(tree, shot="camera-format-status", site_images=True):
    """Records a captured picture (group MP's files) and, with site_images, its site images as
    site/tools/render-images.mjs --manual writes them."""
    capture = png(1206, 180)
    app_copy = b"heic stand-in"
    (tree / "manual/shots").mkdir(parents=True, exist_ok=True)
    replace_file(tree / "manual/shots" / f"{shot}.png", capture)
    images = tree / "App/NopeUIResources/Manual/images"
    images.mkdir(parents=True, exist_ok=True)
    replace_file(images / f"{shot}.heic", app_copy)
    # Added to the repository's own records, which list the pictures already captured.
    manifest_path = tree / "manual/shots/manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {"appVersion": APP_VERSION, "shots": {}}
    manifest["shots"][shot] = {
        "png": hashlib.sha256(capture).hexdigest(), "heic": hashlib.sha256(app_copy).hexdigest(),
        "crop": {"x": 0, "y": 120, "width": 1206, "height": 180}}
    replace_file(manifest_path, json.dumps(manifest))
    folder = tree / "site/assets/help"
    record_path = folder / "manifest.json"
    if not site_images:
        # The repository may already hold site images for this shot; drop their record.
        if record_path.exists():
            record = json.loads(record_path.read_text(encoding="utf-8"))
            if record.get("shots", {}).pop(shot, None) is not None:
                replace_file(record_path, json.dumps(record))
        return
    folder.mkdir(parents=True, exist_ok=True)
    files = {}
    for width, kind, data in ((402, "webp", b"RIFF-402"), (804, "webp", b"RIFF-804"), (402, "png", png(402, 60)), (804, "png", png(804, 120))):
        name = f"{shot}-{width}.{kind}"
        replace_file(folder / name, data)
        files[name] = {"type": kind, "width": width, "sha256": hashlib.sha256(data).hexdigest()}
    record = json.loads(record_path.read_text(encoding="utf-8")) if record_path.exists() else {"shots": {}}
    record["shots"][shot] = {"source": hashlib.sha256(capture).hexdigest(), "width": 402, "height": 60, "files": files}
    replace_file(record_path, json.dumps(record))


def edit(tree, path, old, new, count=1):
    file = tree / path
    if file.is_symlink():
        sys.exit(f"test setup: {path} is a link into the repository; copy it into the test tree first")
    text = file.read_text(encoding="utf-8")
    if old not in text:
        sys.exit(f"test setup: {old!r} not in {path}")
    file.write_text(text.replace(old, new, count), encoding="utf-8")


def set_last_updated(tree, path, day):
    """Sets a content file's lastUpdated by pattern, whatever date it holds now."""
    file = tree / path
    text, count = re.subn(r'"lastUpdated": "[^"]*"', f'"lastUpdated": "{day}"', file.read_text(encoding="utf-8"), count=1)
    if count != 1:
        sys.exit(f"test setup: no lastUpdated in {path}")
    file.write_text(text, encoding="utf-8")


def expect(name, result, ok, needle=None):
    global passed
    output = result.stdout + result.stderr
    if ok and result.returncode != 0:
        failures.append(f"{name}: expected to pass, failed:\n{output}")
    elif not ok and result.returncode == 0:
        failures.append(f"{name}: expected to fail, passed")
    elif not ok and needle and needle not in output:
        failures.append(f"{name}: failed without {needle!r}:\n{output}")
    else:
        passed += 1


def build(tree, out, preview=True):
    return run([sys.executable, "scripts/build-site.py", "--out", str(out)] + (["--preview"] if preview else []), tree)


def check(tree, out, preview=True):
    return run([sys.executable, "scripts/site_checks.py"] + (["--preview"] if preview else []) + [str(out)], tree)


def noise(size):
    """A paragraph of about this many bytes that don't compress, in words: the end of a page's main."""
    return "<p>" + re.sub("(.{16})", r"\1 ", os.urandom(size).hex()) + "</p></main>"


# Mutations of a good build: (name, file in the build, old, new, text expected in the failure).
PAGE_CASES = [
    ("script", "support/index.html", "</main>", "<script>1</script></main>", "isn't the JSON-LD"),
    ("event handler", "support/index.html", "<main id=\"main\">", "<main id=\"main\" onclick=\"x\">", "event handler"),
    ("style attribute", "support/index.html", "<main id=\"main\">", "<main id=\"main\" style=\"color:red\">", "style attribute"),
    ("style element", "support/index.html", "</head>", "<style>p{}</style></head>", "<style> is not allowed"),
    ("iframe", "support/index.html", "</main>", "<iframe></iframe></main>", "<iframe> is not allowed"),
    ("form", "support/index.html", "</main>", "<form></form></main>", "<form> is not allowed"),
    ("outside image", "support/index.html", "</main>", "<img src=\"https://example.com/a.png\" alt=\"\"></main>", "loads from another site"),
    ("outside stylesheet", "support/index.html", "</head>", "<link rel=\"stylesheet\" href=\"https://example.com/a.css\"></head>", "loads from another site"),
    ("link not allowed", "support/index.html", "</main>", "<a href=\"https://example.com/\">x</a></main>", "not on the allowed list"),
    ("mailto body", "support/index.html", "mailto:hello@photivra.com\"", "mailto:hello@photivra.com?subject=x\"", "prefilled"),
    ("CSP changed", "support/index.html", "form-action 'none'", "form-action 'self'", "differs from the design"),
    ("CSP moved", "support/index.html", "<meta http-equiv=\"Content-Security-Policy\"", "<meta name=\"x\" content=\"y\">\n<meta http-equiv=\"Content-Security-Policy\"", "must follow the character set"),
    ("referrer", "support/index.html", "<meta name=\"referrer\" content=\"no-referrer\">", "", "referrer"),
    ("doctype", "support/index.html", "<!doctype html>", "<!DOCTYPE html PUBLIC \"x\">", "<!doctype html>"),
    ("broken link", "support/index.html", "</main>", "<a href=\"/nowhere/\">x</a></main>", "broken link"),
    ("broken anchor", "support/index.html", "</main>", "<a href=\"/privacy/#nowhere\">x</a></main>", "broken anchor"),
    ("http link", "support/index.html", "</main>", "<a href=\"http://photivra.com/\">x</a></main>", "http: address"),
    ("source link in the same tab", "support/index.html", "</main>", "<a href=\"https://github.com/Photivra/nope-camera\">x</a></main>", "doesn't open in a new tab"),
    ("two h1", "support/index.html", "</main>", "<h1>x</h1></main>", "h1 elements"),
    ("same title", "support/index.html", "<title>Help and support · Photivra Nope Camera</title>", "<title>Privacy policy · Photivra Nope Camera</title>", "the same title"),
    ("no description", "support/index.html", "<meta name=\"description\"", "<meta name=\"x-description\"", "no meta description"),
    ("canonical", "support/index.html", "href=\"https://nope.photivra.com/support/\"", "href=\"https://nope.photivra.com/support\"", "canonical address"),
    ("lang", "support/index.html", "lang=\"en-US\"", "lang=\"en\"", "lang must be"),
    ("sitemap link", "support/index.html", "<link rel=\"sitemap\"", "<link rel=\"x-sitemap\"", "no sitemap link"),
    ("og", "support/index.html", "property=\"og:image\"", "property=\"og:picture\"", "no og:image"),
    ("sitemap pages", "sitemap.xml", "</urlset>", "<url><loc>https://nope.photivra.com/404.html</loc></url></urlset>", "sitemap.xml must list"),
    ("robots sitemap", "robots.txt", "Sitemap:", "Site-map:", "robots.txt"),
    ("404 noindex", "404.html", "<meta name=\"robots\" content=\"noindex\">", "", "no noindex"),
    ("JSON-LD", "index.html", "\"@context\"", "@context\"", "doesn't parse"),
    ("rating", "index.html", "\"isAccessibleForFree\"", "\"aggregateRating\":1,\"isAccessibleForFree\"", "aggregateRating"),
    ("offer", "index.html", "\"isAccessibleForFree\"", "\"offers\":{},\"isAccessibleForFree\"", "an offer while"),
    ("badge", "index.html", "</main>", "<img src=\"/assets/app-store-badge.1.svg\" alt=\"x\"></main>", "badge is shown"),
    ("store link, another action", "support/index.html", "</main>", "<a href=\"https://apps.apple.com/app/id1?action=x\">x</a></main>", "not on the allowed list"),
    ("store link", "index.html", "</main>", "<a href=\"https://apps.apple.com/us/app/id1\">x</a></main>", "App Store link"),
    ("character", "support/index.html", "</main>", "<p>→</p></main>", "outside the font subset"),
    ("private host", "support/index.html", "</main>", "<p>example-" "stag" "ing.example.com</p></main>", "private test deployment"),
    ("security.txt", ".well-known/security.txt", "Expires: ", "Expires: 2001-01-01T00:00:00Z\nX: ", "Expires"),
    ("big page", "support/index.html", "</main>", "<p>" + os.urandom(9000).hex() + "</p></main>", "HTML"),
    # The package's API reference and guides (scripts/site_checks.py, "developers"; decision 197).
    ("api: page text", "developers/api/nopedevelop/detailfreecopywriter/index.html", '<h2 id="members">Members</h2>', '<h2 id="members">Member</h2>', "the page's text is not its source's"),
    ("api: guide text", "developers/api/building-an-interface/index.html", "The package in this repository", "A package in this repository", "the page's text is not its source's"),
    ("api: id twice", "developers/api/nopedevelop/index.html", "</main>", '<p id="x"></p><p id="x"></p></main>', "ids used more than once: x"),
    ("api: declaration not listed", "developers/api/nopedevelop/index.html", 'href="/developers/api/nopedevelop/detailfreecopywriter/"', 'href="/developers/api/nopedevelop/"', "doesn't list DetailFreeCopyWriter"),
    ("api: the C2PA library elsewhere", "support/index.html", "</main>", '<a href="https://github.com/Shackelford-Creative/c2pa-swift-offline">x</a></main>', "not on the allowed list"),
    ("api: Apple's documentation elsewhere", "support/index.html", "</main>", '<a href="https://developer.apple.com/documentation/swift">x</a></main>', "not on the allowed list"),
    ("api: another Apple address", "developers/api/index.html", "</main>", '<a href="https://developer.apple.com/account">x</a></main>', "not on the allowed list"),
    ("api: llms.txt without a module", "llms.txt", "/developers/api/nopedevelop/)", "/developers/api/nopecore/)", "isn't listed with its page's own title"),
    ("api: big declaration", "developers/api/nopedevelop/detailfreecopywriter/index.html", "</main>", noise(28000), "over 28672"),
    ("api: big module page", "developers/api/nopecapture/index.html", "</main>", noise(28000), "over 28672"),
    ("api: big guide", "developers/api/building-an-interface/index.html", "</main>", noise(140000), "bytes, over 133120"),
    # The manual's pages (scripts/site_checks.py, "manual"; docs/design/manual-1.1.md, section 10).
    ("help: long title", "help/shoot-raw/index.html", "<title>Shoot RAW · ", "<title>Shoot RAW " + "x" * 80 + " · ", "at most 90"),
    ("help: short description", "help/a-z/index.html", '<meta name="description" content="Every feature', '<meta name="description" content="A to Z." data-x="', "70 to 160"),
    ("help: same description", "help/a-z/index.html", '<meta name="description" content="Every feature, control, setting and term of Photivra Nope Camera, in alphabetical order, each linked to the topic that explains it.">',
     '<meta name="description" content="How to use Photivra Nope Camera: every feature and setting, by what you want to do.">', "the same meta description"),
    ("help: skipped heading", "help/shoot-raw/index.html", '<h2 id="check">Check the format of the next photo</h2>', '<h4 id="check">Check the format of the next photo</h4>', "a heading level is skipped"),
    ("help: empty heading", "help/shoot-raw/index.html", '<h2 id="related">', '<h2 id="empty"></h2>\n<h2 id="related">', "an empty h2"),
    ("help: image without size", "help/shoot-raw/index.html", '<nav class="pager"', '<img src="/favicon.ico" alt="x"><nav class="pager"', "without width, height"),
    ("help: breadcrumbs", "help/shoot-raw/index.html", '<nav aria-label="Breadcrumb">', '<nav aria-label="Path">', 'aria-label="Breadcrumb"'),
    ("help: topics nav", "help/index.html", '<nav aria-label="Help topics">', '<nav aria-label="Topics">', "the topics are not in"),
    ("help: all noindex", "help/all/index.html", '<meta name="robots" content="noindex, follow">', "", "robots is None"),
    ("help: structured type", "help/shoot-raw/index.html", '"@graph":[', '"@graph":[{"@type":"FAQPage"},', "is not allowed under"),
    ("help: type for kind", "help/shoot-raw/index.html", '{"@type":"HowTo",', '{"@type":"TechArticle",', "this page has"),
    ("help: HowTo steps", "help/shoot-raw/index.html", '"text":"Tap the format.', '"text":"Tap it.', "HowTo steps are not"),
    ("help: structured address", "help/shoot-raw/index.html", '"item":"https://nope.photivra.com/help/#saving"', '"item":"https://nope.photivra.com/help/nowhere/"', "wasn't built"),
    ("help: structured anchor", "help/shoot-raw/index.html", '"item":"https://nope.photivra.com/help/#saving"', '"item":"https://nope.photivra.com/help/#nowhere"', "an anchor that isn't there"),
    ("help: structured other site", "help/shoot-raw/index.html", '"item":"https://nope.photivra.com/help/#saving"', '"item":"https://example.com/"', "not on this site"),
    ("help: page text", "help/shoot-raw/index.html", "<li><p>Tap the format.", "<li><p>Tap the button.", "the page's text is not the topic's text"),
    ("help: hash", "help/shoot-raw/index.html", '<meta name="manual-hash" content="', '<meta name="manual-hash" content="0', "manual-hash"),
    ("help: h1", "help/shoot-raw/index.html", "<h1>Shoot RAW</h1>", "<h1>Shoot RAW files</h1>", "the h1 is"),
    ("help: summary", "help/shoot-raw/index.html", '<meta name="description" content="Save each photo', '<meta name="description" content="Saves each photo', "not the topic's summary"),
    ("help: og article", "help/shoot-raw/index.html", '<meta property="og:type" content="article">', '<meta property="og:type" content="website">', "og:type is not article"),
    ("help: markdown link", "help/shoot-raw/index.html", '<link rel="alternate" type="text/markdown" href="/help/shoot-raw/index.md">', "", "rel=alternate"),
    ("help: task steps", "help/shoot-raw/index.html", '<ol class="steps">', '<ol class="list">', "a task topic with no"),
    ("help: JSON-LD twice", "help/shoot-raw/index.html", "</head>", '<script type="application/ld+json">{}</script></head>', "JSON-LD is allowed once"),
    ("help: index.json topics", "help/index.json", '"id": "shoot-raw"', '"id": "shoot-raws"', "doesn't list exactly"),
    ("help: index.json parse", "help/index.json", "{", "{{", "doesn't parse"),
    ("help: index.json hash", "help/index.json", '"hash": "', '"hash": "0', "hash is not the topic's"),
    ("help: markdown hash", "help/shoot-raw/index.md", "hash: ", "hash: 0", "its hash is not"),
    ("help: markdown text", "help/shoot-raw/index.md", "2. Tap the format.", "2. Tap the button.", "its text is not the topic's text"),
    ("help: markdown title", "help/shoot-raw/index.md", "# Shoot RAW\n", "# Shoot RAW files\n", "title and summary"),
    ("file data: llms without the data file", "llms.txt", "](https://nope.photivra.com/file-data.json)", "](https://nope.photivra.com/file-data/)", 'under "Data" it lists exactly /file-data.json'),
    ("file data: another list", "file-data.json", '"format": 1', '"format": 2', "is not docs/file-data.json"),
    ("help: llms extra page", "llms.txt", "## Help", "- [Elsewhere](https://nope.photivra.com/privacy/): x\n\n## Help", "isn't listed with its page's own title"),
    ("help: llms missing page", "llms.txt", "- [Help and support · Photivra Nope Camera]", "- [Support]", "isn't listed with its page's own title"),
    ("help: llms help list", "llms.txt", "](https://nope.photivra.com/help/shoot-raw/index.md)", "](https://nope.photivra.com/help/shoot-raw/)", 'under "Help"'),
    ("help: llms broken link", "llms.txt", "](https://nope.photivra.com/help/shoot-raw/index.md)", "](https://nope.photivra.com/help/nowhere.md)", "not a file of this site"),
    ("help: llms-full extra", "llms-full.txt", 'title: "Shoot RAW"', 'title: "Shoot RAW"\nhash: 0', "holds a topic that isn't built"),
    ("help: one-page text", "help/all/index.html", '<h3 id="shoot-raw">Shoot RAW</h3>', '<h3 id="shoot-raw">Shoot RAWs</h3>', "its text is not every group and topic"),
    ("help: home list", "help/index.html", "<span>Save each photo", "<span>Saves each photo", "the topics nav doesn't list every topic"),
    ("help: A to Z entries", "help/a-z/index.html", "<span>Settings › More › About and Licenses</span>", "<span>About</span>", "the entries are not the manual's A to Z"),
    ("help: Related items", "help/shoot-raw/index.html", "Processed</a><span>Why", "Processed</a><span>Because", "the Related list is not"),
    ("help: llms-full is the Markdown", "llms-full.txt", "# Shoot RAW\n", "# Shoot RAW!\n", "is not the topics' Markdown files joined"),
    ("help: index.json keywords", "help/index.json", '"keywords": [', '"keywords": ["x", ', "keywords is not the topic's"),
    ("help: index.json groupTitle", "help/index.json", '"groupTitle": "Start here"', '"groupTitle": "Begin"', "groupTitle is not its group's title"),
    ("help: HowTo name", "help/shoot-raw/index.html", '{"@type":"HowTo","name":"Shoot RAW"', '{"@type":"HowTo","name":"Shoot"', "name or headline and description"),
    ("help: TechArticle headline", "help/fast-shutter/index.html", '"headline":"Fast Shutter"', '"headline":"Fast"', "name or headline and description"),
    ("help: breadcrumb names", "help/shoot-raw/index.html", '"name":"Choose what gets saved"', '"name":"Saving"', "the breadcrumb data"),
    ("help: breadcrumb starts at the site", "help/index.html", '"name":"Photivra Nope Camera"', '"name":"Home"', "the breadcrumb data"),
    ("help: duplicate id", "help/shoot-raw/index.html", '<nav class="pager"', '<p id="check">x</p><nav class="pager"', "ids used more than once: check"),
    ("help: home budget", "help/index.html", "</main>", "<p>" + os.urandom(12000).hex() + "</p></main>", "over 16384"),
    ("help: all budget", "help/all/index.html", "</main>", "<p>" + os.urandom(45000).hex() + "</p></main>", "over 71680"),
]


def page_cases(tree, good):
    for name, file, old, new, needle in PAGE_CASES:
        with tempfile.TemporaryDirectory() as tmp:
            out = pathlib.Path(tmp) / "site"
            shutil.copytree(good, out)
            target = out / file
            text = target.read_text(encoding="utf-8")
            if old not in text:
                failures.append(f"{name}: test setup, {old!r} not in {file}")
                continue
            target.write_text(text.replace(old, new, 1), encoding="utf-8")
            expect(name, check(tree, out), False, needle)
    with tempfile.TemporaryDirectory() as tmp:
        out = pathlib.Path(tmp) / "site"
        shutil.copytree(good, out)
        css = next(out.rglob("*.css"))
        css.write_text(css.read_text() + "/*" + os.urandom(8000).hex() + "*/")
        (out / "assets" / "app.js").write_text("1")
        (out / "assets" / "fonts" / "extra.woff2").write_bytes(os.urandom(30000))
        result = check(tree, out)
        for needle in ("over 10240", "JavaScript file", "fonts: 3 files"):
            expect(f"size: {needle}", result, False, needle)
        (out / "assets" / "x.css").write_text("@import url(https://example.com/a.css);")
        expect("css import", check(tree, out), False, "@import")
    with tempfile.TemporaryDirectory() as tmp:
        out = pathlib.Path(tmp) / "site"
        shutil.copytree(good, out)
        page = out / "developers/api/index.html"
        page.write_text(page.read_text(encoding="utf-8").replace(
            "</main>", '<p>\u2212\u221a</p><a href="https://developer.apple.com/documentation/swift/x(_:)">x</a></main>'), encoding="utf-8")
        expect("api: signs and Apple's documentation", check(tree, out), True)
        shutil.copytree(out / "developers/api/nopedevelop", out / "developers/api/nopeother")
        expect("api: stray page", check(tree, out), False, "/developers/api/nopeother/ is a stray page")
        shutil.rmtree(out / "developers/api/nopedevelop")
        expect("api: missing pages", check(tree, out), False, "/developers/api/nopedevelop/detailfreecopywriter/ wasn't built")
    expect("preview build without --preview", check(tree, good, preview=False), False, "--preview build")
    help_cases(tree, good)
    home_cases(tree, good)


def help_cases(tree, good):
    """The manual's rules that need more than one replacement in one file, and what the good build holds."""
    global passed
    topic = (good / "help/shoot-raw/index.html").read_text()
    home = (good / "help/index.html").read_text()
    if 'href="/support/" aria-current="true">Help and support' in topic and 'href="/support/" aria-current="true">Help and support' in home:
        passed += 1
    else:
        failures.append("help: the header's Help and support link isn't aria-current=true on /help/ and under it")
    spec = importlib.util.spec_from_file_location("site_manual", tree / "scripts/site_manual.py")
    site_manual = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(site_manual)
    escapes = {"3. Three": "3\\. Three", "- dash": "\\- dash", "# hash": "\\# hash", "a*b": "a\\*b"}
    for text, wanted in escapes.items():
        if site_manual.md_escape(text) == wanted:
            passed += 1
        else:
            failures.append(f"help: Markdown escape of {text!r} is {site_manual.md_escape(text)!r}, not {wanted!r}")

    def mutated(change):
        tmp = tempfile.mkdtemp()
        out = pathlib.Path(tmp) / "site"
        shutil.copytree(good, out)
        change(out)
        return out

    def stray(out):
        (out / "help/old-page").mkdir()
        (out / "help/old-page/index.html").write_text((out / "help/shoot-raw/index.html").read_text())
    expect("help: stray folder", check(tree, mutated(stray)), False, "help/old-page/ is a stray folder")
    expect("help: stray file", check(tree, mutated(lambda out: (out / "help/notes.txt").write_text("x"))), False,
           "help/notes.txt is a stray file")
    expect("help: stray file in a topic", check(tree, mutated(lambda out: (out / "help/shoot-raw/old.md").write_text("x"))), False,
           "help/shoot-raw/old.md is a stray file")

    def unlinked(out):
        for page in (out / "help").glob("*/index.html"):
            if page.parent.name != "shoot-raw":
                page.write_text(page.read_text().replace('href="/help/shoot-raw/"', 'href="/help/"'))
    expect("help: links in", check(tree, mutated(unlinked)), False, "/help/shoot-raw/: linked from 0 other topic")

    def far(out):
        page = out / "help/index.html"
        page.write_text(page.read_text().replace('href="/help/a-z/"', 'href="/help/all/"'))
    expect("help: two links from /help/", check(tree, mutated(far)), False, "/help/a-z/ is more than two links from /help/")

    def no_page(out):
        shutil.rmtree(out / "help/all")
    expect("help: a page not built", check(tree, mutated(no_page)), False, "/help/all/ wasn't built")
    expect("help: no llms.txt", check(tree, mutated(lambda out: (out / "llms.txt").unlink())), False, "no /llms.txt")

    def no_markdown(out):
        (out / "help/shoot-raw/index.md").unlink()
    expect("help: no Markdown", check(tree, mutated(no_markdown)), False, "no /help/shoot-raw/index.md")

    def full_missing(out):
        full = out / "llms-full.txt"
        full.write_text(re.sub(r"(url: https://nope\.photivra\.com/help/shoot-raw/\nversion: \S+\nhash: )", r"\1x", full.read_text(), count=1))
    expect("help: llms-full holds each topic once", check(tree, mutated(full_missing)), False, "doesn't hold shoot-raw exactly once")

    def heavy_topic(out):
        page = out / "help/shoot-raw/index.html"
        (out / "assets/help").mkdir(parents=True, exist_ok=True)
        (out / "assets/help/big.webp").write_bytes(os.urandom(150000))
        page.write_text(page.read_text().replace(
            "</main>", '<img src="/assets/help/big.webp" width="10" height="10" alt="A large test picture"></main>'))
    result = check(tree, mutated(heavy_topic))
    expect("help: a topic's first view", result, False, "first view")
    expect("help: a picture's budget", result, False, "over 46080")

# The home page's checks (scripts/site_checks.py, "home"; docs/design/marketing-1.1.md, 7.5).
HOME_CASES = [
    ("home: short description", "support/index.html", '<meta name="description" content="How to get help with Photivra Nope Camera, report a problem, and check which devices it runs on.">',
     '<meta name="description" content="Support.">', "70 to 160"),
    ("home: same description", "support/index.html", '<meta name="description" content="How to get help with Photivra Nope Camera, report a problem, and check which devices it runs on.">',
     '<meta name="description" content="Photivra Nope Camera saves single-frame Bayer RAW (DNG) and records video, labeled for what the camera still does to it. No network connections. Open source.">', "the same meta description"),
    ("home: og:title", "support/index.html", '<meta property="og:title" content="Help and support · Photivra Nope Camera">', '<meta property="og:title" content="Support">',
     "og:title and og:description must equal"),
    ("home: skipped heading", "index.html", '<h3 class="mb-2 font-semibold text-h3 tracking-[-0.01em]">Devices</h3>',
     '<h4>Devices</h4>', "a heading level is skipped"),
    ("home: tagline item as a flex box", "index.html", '<li><strong>Processing? Nope.</strong>',
     '<li class="flex"><strong>Processing? Nope.</strong>', "split into columns"),
    ("home: tagline link as a flex box", "index.html", '<li><strong>Tracking? Nope.</strong>',
     '<li><a class="inline-flex items-center min-h-11" href="#privacy">See <em>this</em></a><strong>Tracking? Nope.</strong>', "split into columns"),
    ("home: unnamed section", "index.html", 'aria-labelledby="h-raw"', 'aria-labelledby="h-none"', "a section not named by a heading"),
    ("home: image without alternative text", "index.html", "</main>", '<img src="/favicon.ico" width="1" height="1"></main>', "without alternative text"),
    ("home: picture without WebP", "index.html", "</main>", '<picture><img src="/favicon.ico" alt="x" width="1" height="1" fetchpriority="high"></picture></main>', "a WebP source"),
    ("home: two eager pictures", "index.html", "</main>",
     '<picture><source type="image/webp" srcset="/favicon.ico 1w" sizes="1px"><img src="/a.png" sizes="1px" alt="x" width="1" height="1" fetchpriority="high"></picture></main>',
     "2 eager pictures"),
    ("home: eager picture priority", "index.html", "</main>",
     '<picture><source type="image/webp" srcset="/favicon.ico 1w" sizes="1px"><img src="/a.png" sizes="1px" alt="x" width="1" height="1"></picture></main>', "fetchpriority"),
    ("home: statement not in the listing", "index.html", "<li class=\"mb-2.5\">No AI image processing in your RAW photos.</li>",
     "<li class=\"mb-2.5\">No AI image processing in your RAW photos, ever.</li>", "isn't a bullet of description.txt"),
    ("home: section id", "index.html", 'id="raw" ', 'id="raw-photos" ', "no section #raw"),
    ("home: figure caption", "index.html", "</main>", "<figure><figcaption>A caption of its own</figcaption></figure></main>", "isn't a caption of"),
    ("home: softwareVersion", "index.html", '"softwareVersion":"', '"softwareVersion":"9.', "softwareVersion isn't the app's version"),
    ("home: featureList", "index.html", '"isAccessibleForFree"', '"featureList":"x","isAccessibleForFree"', "featureList"),
    ("home: screenshot not on the page", "index.html", '"screenshot":[', '"screenshot":[{"url":"https://nope.photivra.com/x.png","caption":"y"},',
     "isn't a picture on the page"),
    ("home: two badges", "support/index.html", "</main>", '<img src="/assets/app-store-badge.1.svg" alt="x" width="1" height="1">' * 2 + "</main>", "badges; at most one"),
    ("home: No AI without its scope", "support/index.html", "</main>", "<p>No AI. Ever.</p></main>", "without its scope"),
    ("home: No AI image processing without its scope", "support/index.html", "</main>", "<p>No AI image processing.</p></main>", "without its scope"),
]


# The end of the home page's last description section, More ways to shoot.
HOME_ACCESSIBILITY_LINK = '<p class="mt-2 text-small"><a href="/accessibility/">Accessibility</a></p>'


def home_cases(tree, good):
    home = (good / "index.html").read_text(encoding="utf-8")
    if HOME_ACCESSIBILITY_LINK + '<p class="mt-6 text-small text-muted">Screens of Photivra Nope Camera ' not in home:
        failures.append("home: the line about the pictures isn't under More ways to shoot")
    # A group shows only the statements "show" names in home.json; a group without it shows all.
    if "LUTs are optional." in home or "Want a HEIF or JPEG?" not in home or "The volume buttons work as a shutter." not in home:
        failures.append("home: the statements shown aren't those site/content/home.json names")
    for name, file, old, new, needle in HOME_CASES:
        with tempfile.TemporaryDirectory() as tmp:
            out = pathlib.Path(tmp) / "site"
            shutil.copytree(good, out)
            target = out / file
            text = target.read_text(encoding="utf-8")
            if old not in text:
                failures.append(f"{name}: test setup, {old!r} not in {file}")
                continue
            target.write_text(text.replace(old, new, 1), encoding="utf-8")
            expect(name, check(tree, out), False, needle)
    # Scoped forms pass.
    for name, sentence in (("home: No AI scoped to RAW photos", "No AI image processing in your RAW photos."),
                           ("home: No AI the app adds", "No AI Image Processing. Photivra Nope Camera adds no AI image processing.")):
        with tempfile.TemporaryDirectory() as tmp:
            out = pathlib.Path(tmp) / "site"
            shutil.copytree(good, out)
            target = out / "support/index.html"
            target.write_text(target.read_text(encoding="utf-8").replace("</main>", f"<p>{sentence}</p></main>", 1), encoding="utf-8")
            expect(name, check(tree, out), True)
    with tempfile.TemporaryDirectory() as tmp:
        out = pathlib.Path(tmp) / "site"
        shutil.copytree(good, out)
        for social in (out / "assets").glob("social.*.png"):
            social.write_bytes(png(1200, 600))
        expect("home: social image size", check(tree, out), False, "1200 x 630")
    page = (good / "index.html").read_text(encoding="utf-8")
    global passed
    # Not on the App Store (the test tree's default): no App Store link in any page's header or footer.
    pages = [(good / p).read_text(encoding="utf-8") for p in ("index.html", "support/index.html", "help/shoot-raw/index.html")]
    links = [re.search(r'<nav class="print:hidden".*?</nav>', text, re.S).group(0) for text in pages]
    links += [re.search(r'<footer.*?</ul>', text, re.S).group(0) for text in pages]
    if any("apps.apple.com" in h for h in links) or not all('href="/privacy/"' in h for h in links):
        failures.append("home: the header or footer links the App Store while the app isn't available")
    else:
        passed += 1
    support = (good / "support/index.html").read_text(encoding="utf-8")
    if '<h3>How do you say Photivra?</h3><p>Photivra (foh-TIV-ruh, <span lang="en-fonipa">/foʊˈtɪvɹə/</span>)</p>' in support and "en-fonipa" not in page:
        passed += 1
    else:
        failures.append("home: the pronunciation isn't the support page's last common question, its IPA marked lang=en-fonipa (and not on the home page)")
    if 'id="review"' in support or "write-review" in support:
        failures.append("home: the support page asks for a review while the app isn't on the App Store")
    # Help and support are one section: one header link, current on the support page and under
    # /help/; the support page leads with the links to Help.
    topic = (good / "help/shoot-raw/index.html").read_text(encoding="utf-8")
    nav = re.search(r'<nav class="print:hidden".*?</nav>', topic, re.S).group(0)
    support_nav = re.search(r'<nav class="print:hidden".*?</nav>', support, re.S).group(0)
    cards = re.search(r'<h2 id="help">.*?</ul>', support, re.S)
    if ('href="/support/" aria-current="true">Help and support</a>' in nav and 'href="/help/"' not in nav
            and 'href="/support/" aria-current="page">Help and support</a>' in support_nav
            and cards and all(f'href="{h}"' in cards.group(0) for h in ("/help/", "/help/#problems", "/help/a-z/"))):
        passed += 1
    else:
        failures.append("home: Help and support aren't one header link, or the support page doesn't lead with the Help links")
    with tempfile.TemporaryDirectory() as tmp:
        out = pathlib.Path(tmp) / "site"
        shutil.copytree(good, out)
        target = out / "support/index.html"
        target.write_text(target.read_text(encoding="utf-8").replace("</main>", "<p>ʊ</p></main>", 1), encoding="utf-8")
        expect("home: IPA outside lang=en-fonipa", check(tree, out), False, "outside the font subset")
    original = (tree / "llms.txt").read_text(encoding="utf-8")
    (tree / "llms.txt").write_text(original.replace("https://nope.photivra.com", "https://example.invalid"), encoding="utf-8")
    expect("home: the repository's llms.txt without the site's address", check(tree, good), False, "doesn't hold the site's address")
    (tree / "llms.txt").write_text(original, encoding="utf-8")


def add_home_figure(tree, caption="Unprocessed RAW. One frame.", captions_hold=True):
    """A store capture, its caption in the store's captions file, and the site's copies of it as
    site/assets/home/manifest.json records them (figure 2, the RAW section)."""
    capture = png(1320, 2868)
    shots = tree / "store/screenshots/en-US/IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE"
    shots.mkdir(parents=True, exist_ok=True)
    (shots / "02-raw.png").write_bytes(capture)
    (tree / "store/screenshots/captions").mkdir(parents=True, exist_ok=True)
    (tree / "store/screenshots/captions/en-US.json").write_text(
        json.dumps({"02": {"caption": caption if captions_hold else "Something else."}}), encoding="utf-8")
    folder = tree / "site/assets/home"
    folder.mkdir(parents=True, exist_ok=True)
    files = {}
    for width, kind, data in ((240, "webp", b"RIFF-240"), (480, "webp", b"RIFF-480"), (240, "png", png(240, 520)), (480, "png", png(480, 1040))):
        name = f"02-raw-{width}.{kind}"
        (folder / name).write_bytes(data)
        files[name] = {"type": kind, "width": width, "sha256": hashlib.sha256(data).hexdigest()}
    manifest = {"figures": {"2": {"source": "store/screenshots/en-US/IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE/02-raw.png",
                                  "caption": caption, "alt": "The camera. The status line reads RAW.", "width": 240, "height": 520, "files": files}}}
    (folder / "manifest.json").write_text(json.dumps(manifest), encoding="utf-8")


def build_cases(base):
    def fresh(name):
        tree = make_tree(pathlib.Path(base) / name)
        return tree, pathlib.Path(base) / name / "out"

    # The policy: markers stop a publishing build, and are listed.
    tree, out = fresh("markers")
    tree_policy_markers(tree)
    result = build(tree, out, preview=False)
    expect("policy markers", result, False, "isn't ready to publish")
    expect("policy markers listed", result, False, "line ")

    # A finished policy builds; a later change without a new date doesn't.
    tree, out = fresh("finished")
    tree_policy_done(tree)
    git(tree, "commit", "-q", "--allow-empty", "-am", "finish the policy")
    expect("finished policy builds", build(tree, out, preview=False), True)
    expect("finished policy passes the checks", check(tree, out, preview=False), True)
    edit(tree, "docs/store/privacy-policy-draft.md", f"Last updated: {TODAY}", "Last updated: 2026-01-01")
    expect("stale last updated", build(tree, out, preview=False), False, "Last updated")
    edit(tree, "docs/store/privacy-policy-draft.md", "Last updated: 2026-01-01", f"Last updated: {TODAY}")
    edit(tree, "docs/store/privacy-policy-draft.md", f"App version: {APP_VERSION}.", "App version: 9.9.9.")
    expect("policy version", build(tree, out, preview=False), False, "isn't the app's")

    # Source rules, each in a fresh tree, built in preview.
    cases = [
        ("unknown Markdown", "docs/store/privacy-policy-draft.md", "## Children\n", "## Children\n\n| a | b |\n", "doesn't know"),
        ("single asterisk", "docs/store/privacy-policy-draft.md", "## Children\n", "## Children\n\nSome *word*.\n", "doesn't know"),
        ("no claims", "site/content/support.json", "\"h1\": {\"md\": \"Help and support\", \"claims\": [\"none\"]}", "\"h1\": {\"md\": \"Help and support\"}", "no \"claims\""),
        ("empty claims", "site/content/support.json", "\"h1\": {\"md\": \"Help and support\", \"claims\": [\"none\"]}", "\"h1\": {\"md\": \"Help and support\", \"claims\": []}", "or an empty one"),
        ("none with claims", "site/content/support.json", "\"h1\": {\"md\": \"Help and support\", \"claims\": [\"none\"]}", "\"h1\": {\"md\": \"Help and support\", \"claims\": [\"none\", \"C1\"]}", "names \"none\" with"),
        ("unknown claim", "site/content/support.json", "\"h1\": {\"md\": \"Help and support\", \"claims\": [\"none\"]}", "\"h1\": {\"md\": \"Help and support\", \"claims\": [\"C99\"]}", "unknown claims"),
        ("api: a comment the build can't read", "docs/api/NopeDevelop.md", "```\n\n", "```\n\n> Quoted.\n\n", "docs/api/NopeDevelop.md, "),
        ("api: a guide's broken link", "docs/BUILDING-AN-INTERFACE.md", "](BUILDING-YOUR-OWN-CAMERA.md)", "](GONE.md)", "links GONE.md, which isn't in the repository"),
        ("api: a module without its line", "site/content/developers.json", '"NopeDevelop": {', '"NopeDevelops": {', "must name exactly the modules"),
        ("new listing group", "store/metadata/en-US/description.txt", "MORE WAYS TO SHOOT", "FOR ALL", "has no section in site/content/home.json"),
        # The home page's sources (docs/design/marketing-1.1.md, 7.5; plan 3.55, 3.57, 3.73).
        ("pronunciation in the description", "store/metadata/en-US/description.txt", "Photivra (foh-TIV-ruh,", "Photivra (foh-TEEV-ruh,",
         "isn't the site's pronunciation"),
        ("pronunciation on About", "App/NopeUI/AboutScreen.swift", '"Photivra (foh-TIV-ruh,', '"Photivra (foh-TEEV-ruh,',
         "the About screen's pronunciation line"),
        ("home: long title", "site/content/support.json", '"md": "Help and support · Photivra Nope Camera"',
         '"md": "Help and support · Photivra Nope Camera · get help, report a problem, devices"', "at most 60"),
        ("pronunciation without IPA", "site/content/common.json", ", /foʊˈtɪvɹə/)", ")", "has no /IPA/ part"),
        ("App Store totals in the policy", "docs/store/privacy-policy-draft.md", "was viewed in the store and downloaded.",
         "was viewed in the store.", "the privacy policy doesn't say"),
        ("tagline without its sentence", "site/content/home.json",
         '"**Processing? Nope.** One frame of sensor data, with as little processing as the camera allows."', '"**Processing? Nope.**"',
         "needs its sentence after it"),
        ("claim not recorded", "site/content/home.json", '"md": "One frame. Bayer DNG. Nothing merged.", "claims": ["C1"]',
         '"md": "One frame. Bayer DNG. Nothing merged.", "claims": ["C14"]', "unknown claims"),
        ("no section for a group", "site/content/home.json", '"MORE WAYS TO SHOOT"', '"MORE WAYS"', "has no section in"),
        ("shown statement missing", "site/content/home.json", '"show": ["RAW is on from the start"', '"show": ["RAW is off"',
         "starts with 'RAW is off' to show"),
        ("set-apart statement missing", "site/content/home.json", '"starts": "Check it yourself"', '"starts": "Check it later"',
         "no statement starts with"),
        ("No AI unscoped in the listing", "store/metadata/en-US/description.txt", "• No AI image processing in your RAW photos.",
         "• No AI image processing.", "without its scope"),
        ("README devices", "README.md", "iPhone 11 and later", "iPhone 12 and later", "relies on README.md"),
        ("app string", "site/content/accessibility.json", "take a photo.\", \"claims\": [\"C11\"]", "take a picture.\", \"claims\": [\"C11\"]", "isn't a string of"),
        ("app heading", "site/content/accessibility.json", "\"appHeading\": \"Feedback\"", "\"appHeading\": \"Responses\"", "isn't a string of"),
        ("evidence", "docs/store/accessibility-label.md", "| Captions | Not applicable |", "| Captions | Yes |", "no longer says"),
        ("declared without pass", "store/accessibility-status.json", "\"declared\": []", "\"declared\": [\"VoiceOver\"]", "without a manual pass"),
        ("listing accessibility without a pass", "store/metadata/en-US/description.txt", "• The volume buttons work as a shutter.",
         "• Designed to work with VoiceOver, Voice Control and the largest text sizes. The volume buttons work as a shutter.",
         "records no manual pass on an iPhone"),
        ("listing largest text without a pass", "store/metadata/en-US/description.txt", "• The volume buttons work as a shutter.",
         "• Works with the largest text. The volume buttons work as a shutter.", "names largest text,"),
        ("listing screen readers without a pass", "store/metadata/en-US/description.txt", "• The volume buttons work as a shutter.",
         "• Works with screen readers. The volume buttons work as a shutter.", "names screen readers,"),
        ("listing accessible without a pass", "store/metadata/en-US/description.txt", "• The volume buttons work as a shutter.",
         "• Fully accessible. The volume buttons work as a shutter.", "names accessible,"),
        ("listing Large Text and AssistiveTouch without a pass", "store/metadata/en-US/description.txt", "• The volume buttons work as a shutter.",
         "• Supports Large Text and AssistiveTouch. The volume buttons work as a shutter.", "names AssistiveTouch, Large Text,"),
        ("listing Reduce Motion without a pass", "store/metadata/en-US/description.txt", "• The volume buttons work as a shutter.",
         "• Respects Reduce Motion. The volume buttons work as a shutter.", "names Reduce Motion,"),
        ("manual pass without a device", "store/accessibility-status.json", "\"manualPass\": null", "\"manualPass\": {\"date\": \"2026-11-19\"}", "needs {\"date\""),
        ("manual pass date", "store/accessibility-status.json", "\"manualPass\": null", "\"manualPass\": {\"date\": \"19 November\", \"device\": \"iPhone 16 Pro Max\"}", "YYYY-MM-DD"),
        ("unknown feature", "store/accessibility-status.json", "\"manualPass\": null,\n      \"declared\": []",
         "\"manualPass\": {\"date\": \"2026-11-19\", \"device\": \"iPhone 16 Pro Max\"},\n      \"declared\": [\"Talking\"]", "unknown features"),
        ("badge file", "site/site.json", "\"appStoreId\": null,\n  \"available\": false", "\"appStoreId\": \"6838151647\",\n  \"available\": true", "badge file"),
        ("available without id", "site/site.json", "\"available\": false", "\"available\": true", "appStoreId is missing"),
        ("token", "site/styles/site.css", "--color-period: #40C8E0;", "--color-period: #6AC5DD;", "token period"),
        ("radius", "site/styles/site.css", "--radius-large: 24px;", "--radius-large: 20px;", "token radius large"),
        ("wordmark color", "site/assets/wordmark.svg", "#40C8E0", "#6AC5DD", "wordmark.svg"),
    ]
    for name, path, old, new, needle in cases:
        tree, out = fresh(slug(name))
        edit(tree, path, old, new)
        result = build(tree, out)
        if result.returncode == 0:
            result = check(tree, out)
        expect(name, result, False, needle)

    # The manual: a source error stops the build; the help content has its claims.
    tree, out = fresh("manual-error")
    edit(tree, "manual/en-US/shoot-raw.md", "title: Shoot RAW\n", "titel: Shoot RAW\n")
    expect("help: a manual error stops the build", build(tree, out), False, "manual/ has errors")
    tree, out = fresh("help-claims")
    edit(tree, "site/content/help.json", '"h1": {"md": "Help", "claims": ["none"]}', '"h1": {"md": "Help"}')
    expect("help: claims of the help sentences", build(tree, out), False, "no \"claims\"")

    tree, out = fresh("reserved-anchor")
    # A new heading, so the shipped #notes (manual/released-ids.txt) stays.
    edit(tree, "manual/en-US/shoot-raw.md", "## Good to know {#notes}", "## Also {#related}\n\nMore.\n\n## Good to know {#notes}")
    expect("help: a heading anchor the page already uses", build(tree, out), False, "the anchor #related")

    # A removed topic leaves a noindex page that links its replacement.
    tree, out = fresh("removed-topic")
    edit(tree, "manual/manual.json", '"removed": {', '"removed": {"old-topic": "shoot-raw", ')
    expect("help: a removed topic's stub builds", build(tree, out), True)
    expect("help: a removed topic's stub passes the checks", check(tree, out), True)
    stub = out / "help/old-topic/index.html"
    if not stub.exists() or '<meta name="robots" content="noindex">' not in stub.read_text() or "/help/old-topic/" in (out / "sitemap.xml").read_text():
        failures.append("help: a removed topic's stub is missing, indexable or in the sitemap")
    else:
        stub.write_text(stub.read_text().replace('href="/help/shoot-raw/"', 'href="/help/"'))
        expect("help: a stub without its replacement", check(tree, out), False, "doesn't link its replacement")

    # Pictures: none until group MP captures them; once one is captured, its site images must exist.
    tree, out = fresh("picture-no-site-images")
    add_picture(tree, site_images=False)
    expect("help: a captured picture without site images", build(tree, out), False, "no site images for shot:camera-format-status")
    tree, out = fresh("picture")
    add_picture(tree)
    expect("help: a captured picture builds", build(tree, out), True)
    expect("help: a captured picture passes the checks", check(tree, out), True)
    page = (out / "help/shoot-raw/index.html").read_text() if (out / "help/shoot-raw/index.html").exists() else ""
    picture = re.search(r"<picture>.*?</picture>", page, re.S)
    if not picture or '<source type="image/webp"' not in picture.group(0) or 'width="402" height="60"' not in picture.group(0) \
            or 'loading="lazy"' in picture.group(0) or '"image":"https://nope.photivra.com/assets/help/camera-format-status-804.' not in page:
        failures.append("help: a captured picture: no <picture> with WebP, its size, an eager first-step image and a HowTo image")
    markdown = (out / "help/shoot-raw/index.md").read_text() if (out / "help/shoot-raw/index.md").exists() else ""
    if "![The top of the camera. The status line reads RAW + HEIF.](https://nope.photivra.com/assets/help/camera-format-status-804." not in markdown:
        failures.append("help: a captured picture is not in the topic's Markdown")
    edit(tree, "site/assets/help/manifest.json", '"camera-format-status": {"source": "', '"camera-format-status": {"source": "0')
    expect("help: site images from another capture", build(tree, out), False, "made from another capture")

    # Without a manifest the page has no pictures and doesn't describe them.
    tree, out = fresh("home-no-figures")
    shutil.rmtree(tree / "site/assets/home")
    expect("home: no figures builds", build(tree, out), True)
    expect("home: no figures passes the checks", check(tree, out), True)
    page = (out / "index.html").read_text() if (out / "index.html").exists() else ""
    if HOME_ACCESSIBILITY_LINK + "</div></section>" not in page or "Screens of Photivra Nope Camera" in page or "<figure" in page:
        failures.append("home: More ways to shoot doesn't end with the accessibility link, or a page without pictures describes them")

    # The committed pictures alternate: the hero's is on the right, so the sections start on the left.
    tree, out = fresh("home-sides")
    expect("home: the committed pictures build", build(tree, out), True)
    page = (out / "index.html").read_text() if (out / "index.html").exists() else ""
    if picture_sides(page) != ["left", "right", "left", "right", "left"]:
        failures.append(f"home: the pictures don't alternate from the left after the hero's: {picture_sides(page)}")

    # The home page's pictures: a figure needs a store capture and
    # a store caption, and its picture (the page's first, so eager) is WebP and PNG, in the structured data with its caption.
    tree, out = fresh("home-figure")
    add_home_figure(tree)
    expect("home: a figure builds", build(tree, out), True)
    expect("home: a figure passes the checks", check(tree, out), True)
    page = (out / "index.html").read_text() if (out / "index.html").exists() else ""
    if '<figcaption class="mt-2 text-small text-muted max-md:text-center">Unprocessed RAW. One frame.</figcaption>' not in page or 'fetchpriority="high"' not in page \
            or '"screenshot":[{"@type":"ImageObject"' not in page or '<source type="image/webp"' not in page:
        failures.append("home: a figure: no <picture> with WebP, eager as the first, with its caption and its structured data")
    if HOME_ACCESSIBILITY_LINK + '<p class="mt-6 text-small text-muted">Screens of Photivra Nope Camera ' not in page:
        failures.append("home: a figure: the line about the pictures isn't under More ways to shoot")
    if picture_sides(page) != ["right"]:
        failures.append(f"home: a figure: the page's first picture isn't on the right: {picture_sides(page)}")
    tree, out = fresh("home-figure-caption")
    add_home_figure(tree, captions_hold=False)
    expect("home: a figure whose caption isn't the store's", build(tree, out), False, "isn't a caption of")
    tree, out = fresh("home-figure-file")
    add_home_figure(tree)
    (tree / "site/assets/home/02-raw-240.webp").write_bytes(b"other")
    expect("home: a figure file the manifest doesn't record", build(tree, out), False, "isn't the file manifest.json records")

    tree, out = fresh("available")
    edit(tree, "site/site.json", "\"appStoreId\": null,\n  \"available\": false", "\"appStoreId\": \"6838151647\",\n  \"available\": true")
    shutil.copy(ROOT / "site/assets/app-store-badge.svg", tree / "site/assets/app-store-badge.svg")
    expect("on the App Store: the badge and the link build", build(tree, out), True)
    expect("on the App Store: the build passes the checks", check(tree, out), True)
    home = (out / "index.html").read_text() if (out / "index.html").exists() else ""
    if "https://apps.apple.com/us/app/id6838151647" not in home or "Not on the App Store yet" in home:
        failures.append("on the App Store: the home page doesn't link the App Store, or still says it isn't on it")
    if 'app-store-badge' not in home or 'width="120" height="40"' not in home:
        failures.append("on the App Store: the home page has no App Store badge drawn at 120 by 40")
    # The header's App Store link (the maintainer's request of 2026-12-16): on every page while the
    # app is available, last, after Source code. home_cases checks it is absent while it isn't.
    # The support page's write-review link (the maintainer's request of 2026-12-23): About's address,
    # only while the app is available.
    review_link = ('<h2 id="review">Rate or review the app</h2>\n<p>You can <a href="https://apps.apple.com/app/id6838151647'
                   '?action=write-review">rate or review Photivra Nope Camera in the App Store</a>.')
    if review_link not in ((out / "support/index.html").read_text() if (out / "support/index.html").exists() else ""):
        failures.append("on the App Store: the support page has no write-review link")
    store_link = ('<a class="inline-flex items-center min-h-11 px-2 font-semibold text-nav" '
                  'href="https://apps.apple.com/us/app/id6838151647"' + NEW_TAB.format("App Store") + '</li></ul></nav>')
    foot_link = ('<a class="inline-flex items-center min-h-11 text-ink font-semibold text-small" '
                 'href="https://apps.apple.com/us/app/id6838151647"' + NEW_TAB.format("App Store") + '</li></ul>\n<p')
    for page in ("index.html", "support/index.html", "help/shoot-raw/index.html"):
        text = (out / page).read_text() if (out / page).exists() else ""
        if store_link not in text:
            failures.append(f"on the App Store: {page}'s header has no App Store link, last")
        if foot_link not in text:
            failures.append(f"on the App Store: {page}'s footer has no App Store link, last")
        # Every link to the repository or the App Store page opens in a new tab and says so; no other
        # link does (the maintainer's request of 2026-12-29).
        for link in re.findall(r"<a\b.*?</a>", text, re.S):
            named = re.search(r'href="https://(github\.com/Photivra/nope-camera|apps\.apple\.com/us/app/id6838151647)"', link)
            says = 'target="_blank" rel="noopener">' in link and link.endswith('<span class="sr-only"> (opens in a new tab)</span></a>')
            if says if not named else not says:
                failures.append(f"on the App Store: {page}: which links open in a new tab: {link}")

    tree, out = fresh("support-stale")
    set_last_updated(tree, "site/content/support.json", "2026-01-01")
    git(tree, "commit", "-q", "-am", "an old date", date=TREE_DATE)
    edit(tree, "site/content/support.json", "\"md\": \"Help and support\"", "\"md\": \"Help and support \"")
    expect("support last updated, in preview too", build(tree, out), False, "site/content/support.json: \"Last updated\"")
    tree_policy_done(tree)
    expect("support last updated", build(tree, out, preview=False), False, "site/content/support.json: \"Last updated\"")

    # "Last updated" dates: UTC days, one day of tolerance, a real date, never after today.
    def dated_change(name, written, committed):
        tree, out = fresh(name)
        set_last_updated(tree, "site/content/support.json", written)
        edit(tree, "site/content/support.json", "\"md\": \"Help and support\"", "\"md\": \"Help and support \"")
        git(tree, "commit", "-q", "-am", "a dated change", date=committed)
        return build(tree, out)

    # 20:00 on 2026-10-20 at UTC-5 is 01:00 on 2026-10-21 in UTC: a local reading would accept
    # 2026-10-19 (one day before the 20th); the UTC reading doesn't (two days before the 21st).
    expect("last updated: the UTC day", dated_change("utc-day", "2026-10-21", "2026-10-20T20:00:00-0500"), True)
    expect("last updated: one day earlier is accepted", dated_change("one-day", "2026-10-20", "2026-10-20T20:00:00-0500"), True)
    expect("last updated: two days earlier in UTC", dated_change("two-days", "2026-10-19", "2026-10-20T20:00:00-0500"), False,
           "Write \"Last updated\" 2026-10-21")
    # Changing only a "Last updated" date isn't a change of the text it dates: a merge that moves
    # only the date leaves the text's day where it was.
    def date_only(name, path, written):
        tree, out = fresh(name)
        if path.endswith(".json"):
            set_last_updated(tree, path, written)
        else:
            tree_policy_done(tree)
            git(tree, "commit", "-q", "-am", "finish the policy", date=TREE_DATE)
            policy = tree / path
            policy.write_text(re.sub(r"Last updated: [0-9-]+\.", f"Last updated: {written}.", policy.read_text(), count=1))
        git(tree, "commit", "-q", "-am", "only the date", date="2026-06-01T12:00:00+0000")
        return build(tree, out, preview=path.endswith(".json"))

    expect("last updated: a date-only commit, support", date_only("date-only-support", "site/content/support.json", "2026-01-01"), True)
    expect("last updated: a date-only commit, accessibility",
           date_only("date-only-accessibility", "site/content/accessibility.json", "2026-01-01"), True)
    expect("last updated: a date-only commit, policy", date_only("date-only-policy", "docs/store/privacy-policy-draft.md", "2026-01-01"), True)
    expect("last updated: a text commit moves the day", dated_change("text-commit", "2026-01-01", "2026-06-01T12:00:00+0000"), False,
           "Write \"Last updated\" 2026-06-01")
    tree, out = fresh("policy-text-commit")
    tree_policy_done(tree)
    git(tree, "commit", "-q", "-am", "finish the policy", date=TREE_DATE)
    edit(tree, "docs/store/privacy-policy-draft.md", f"Last updated: {TODAY}.", "Last updated: 2026-01-01.")
    edit(tree, "docs/store/privacy-policy-draft.md", "## Children\n", "## Children\n\nA new sentence.\n")
    git(tree, "commit", "-q", "-am", "a policy change", date="2026-06-01T12:00:00+0000")
    expect("last updated: a policy text commit moves the day", build(tree, out, preview=False), False, "Write \"Last updated\" 2026-06-01")

    tree, out = fresh("future-date")
    set_last_updated(tree, "site/content/support.json", "2099-01-01")
    expect("last updated: a future date", build(tree, out), False, "after today")
    tree, out = fresh("bad-date")
    set_last_updated(tree, "site/content/accessibility.json", "2026-11-31")
    expect("last updated: not a real date", build(tree, out), False, "real date")
    tree, out = fresh("compact-date")
    set_last_updated(tree, "site/content/accessibility.json", "20261119")
    expect("last updated: not YYYY-MM-DD", build(tree, out), False, "YYYY-MM-DD")

    # The policy: lowercase "draft" is a marker; a finished policy's rules run in preview too.
    tree, out = fresh("draft-lowercase")
    tree_policy_done(tree)
    edit(tree, "docs/store/privacy-policy-draft.md", "## Children\n", "## Children\n\nThis is a draft.\n")
    expect("policy: draft in lowercase", build(tree, out, preview=False), False, "line ")
    tree, out = fresh("effective-date")
    tree_policy_done(tree)
    edit(tree, "docs/store/privacy-policy-draft.md", f"Effective date: {TODAY}.", "Effective date: TBD soon.")
    expect("policy: effective date", build(tree, out, preview=False), False, "\"Effective date\" must be a date")
    tree, out = fresh("policy-future")
    tree_policy_done(tree)
    edit(tree, "docs/store/privacy-policy-draft.md", f"Last updated: {TODAY}.", "Last updated: 2099-01-01.")
    expect("policy: future last updated", build(tree, out, preview=False), False, "after today")
    tree, out = fresh("policy-version-preview")
    tree_policy_done(tree)
    edit(tree, "Config/Base.xcconfig", f"MARKETING_VERSION = {APP_VERSION}", f"MARKETING_VERSION = {NEXT_VERSION}")
    edit(tree, "CHANGELOG.md", "## [Unreleased]\n", f"## [Unreleased]\n\n## [{NEXT_VERSION}] - 2026-11-19\n")
    expect("policy: app version, in preview once finished", build(tree, out), False, f"isn't the app's ({NEXT_VERSION})")
    tree, out = fresh("policy-markers-preview")
    tree_policy_markers(tree)
    edit(tree, "Config/Base.xcconfig", f"MARKETING_VERSION = {APP_VERSION}", f"MARKETING_VERSION = {NEXT_VERSION}")
    edit(tree, "CHANGELOG.md", "## [Unreleased]\n", f"## [Unreleased]\n\n## [{NEXT_VERSION}] - 2026-11-19\n")
    expect("policy: version and dates skipped in preview while markers remain", build(tree, out), True)

    tree, out = fresh("ipad-pass-only")
    status_file = tree / "store/accessibility-status.json"
    status = json.loads(status_file.read_text())
    status["devices"]["iPad"]["manualPass"] = {"date": "2026-11-19", "device": "iPad Air (5th generation)"}
    status_file.write_text(json.dumps(status, indent=2))
    edit(tree, "store/metadata/en-US/description.txt", "• The volume buttons work as a shutter.",
         "• Works with VoiceOver. The volume buttons work as a shutter.")
    expect("listing accessibility, iPad pass only", build(tree, out), False, "records no manual pass on an iPhone")

    tree, out = fresh("passes")
    tree_policy_done(tree)
    edit(tree, "store/accessibility-status.json", "\"manualPass\": null,\n      \"declared\": []",
         "\"manualPass\": {\"date\": \"2026-11-19\", \"device\": \"iPhone 16 Pro Max\"},\n      \"declared\": [\"VoiceOver\", \"Larger Text\"]")
    edit(tree, "store/metadata/en-US/description.txt", "• The volume buttons work as a shutter.",
         "• Designed to work with VoiceOver, Voice Control and the largest text sizes. The volume buttons work as a shutter.")
    expect("a recorded pass builds, with the listing's accessibility sentence", build(tree, out, preview=False), True)
    page = (out / "accessibility/index.html").read_text()
    if "Declared on the App Store for iPhone: VoiceOver, Larger Text." not in page or "Done on an iPhone 16 Pro Max, 2026-11-19" not in page:
        failures.append("a recorded pass: the page doesn't show the declared features and the pass")


def app_store_id_cases(tree):
    """The site's App Store ID is compared with the app's own, wherever the app declares it (issue #408)."""
    global passed
    spec = importlib.util.spec_from_file_location("build_site_app_store_id", tree / "scripts/build-site.py")
    build_site = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(build_site)
    about = tree / "App/NopeUI/AboutScreen.swift"
    original = about.read_text(encoding="utf-8")
    line = '    nonisolated static let appStoreID: String? = "6838151647"\n'
    if original.count(line) != 1:
        failures.append("app store id: AboutScreen.swift's declaration isn't the one these cases change")
        return
    unread = "no appStoreID declaration"
    cases = [
        ("the same ID", original, "6838151647", None),
        ("the same ID as a number", original, 6838151647, None),
        ("no ID on the site yet", original, None, None),
        ("another ID", original, "123", "differs from App/NopeUI/AboutScreen.swift (6838151647)"),
        ("no ID in the app yet", original.replace(line, "    static let appStoreID: String? = nil\n"), "123", None),
        ("a declaration that is gone", original.replace(line, ""), "6838151647", unread),
        ("a declaration only in a comment", original.replace(line, "    // " + line.strip() + "\n"), "6838151647", unread),
        ("a declaration written another way", original.replace(line, "    static let appStoreID = makeID()\n"), "6838151647", unread),
        ("a file that is gone", None, "6838151647", unread),
    ]
    try:
        for name, text, site_id, message in cases:
            if text is None:
                about.unlink()
            else:
                about.write_text(text, encoding="utf-8")
            try:
                build_site.check_app_store_id(site_id)
                problem = None
            except build_site.BuildError as error:
                problem = str(error)
            if (message is None and problem is None) or (message and problem and message in problem):
                passed += 1
            else:
                failures.append(f"app store id: {name}: expected {message or 'to pass'}, got {problem or 'a pass'}")
    finally:
        about.write_text(original, encoding="utf-8")


def figure_row_cases(tree):
    """A section's pictures: none, one, or a row; a figure without a picture is left out."""
    global passed
    spec = importlib.util.spec_from_file_location("build_site", tree / "scripts/build-site.py")
    build_site = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(build_site)
    pictures = {2: "<figure>2</figure>", 7: "<figure>7</figure>"}
    def figure(number):
        return pictures.get(number, "")
    row = '<div class="flex flex-wrap gap-x-6 gap-y-8 max-md:justify-center md:flex-nowrap md:*:w-40 lg:*:w-56"><figure>2</figure><figure>7</figure></div>'
    for name, numbers, want in [
        ("no figure", None, ""), ("one figure", 2, "<figure>2</figure>"), ("two figures", [2, 7], row),
        ("two figures, one without a picture", [2, 9], "<figure>2</figure>"), ("no pictures at all", [8, 9], ""),
    ]:
        got = build_site.figure_row(figure, numbers)
        if got != want:
            failures.append(f"figure row, {name}: {got!r}, expected {want!r}")
        else:
            passed += 1
    grid = '<div class="grid gap-y-8 md:items-center md:gap-x-12 lg:gap-x-20 md:grid-cols-'
    for name, pictures, left, want in [
        ("no pictures", "", True, "<p>Text</p>"),
        ("on the right", "<figure>2</figure>", False,
         grid + '[minmax(0,1fr)_auto]"><div><p>Text</p></div><div class="max-md:flex max-md:justify-center"><figure>2</figure></div></div>'),
        ("on the left, after the text in the page", "<figure>2</figure>", True,
         grid + '[auto_minmax(0,1fr)]"><div><p>Text</p></div><div class="max-md:flex max-md:justify-center md:order-first"><figure>2</figure></div></div>'),
    ]:
        got = build_site.beside("<p>Text</p>", pictures, left)
        if got != want:
            failures.append(f"pictures beside text, {name}: {got!r}, expected {want!r}")
        else:
            passed += 1


def picture_sides(page):
    """The side of each section's pictures on the home page, in page order."""
    return ["left" if "md:order-first" in part else "right"
            for part in page.split("<section ")[1:] if "<figure" in part]


def copyright_cases(tree, good, year):
    """The site's copyright years: 2026 alone in 2026, then 2026 to the build's year (issue #209)."""
    global passed
    spec = importlib.util.spec_from_file_location("build_site", tree / "scripts/build-site.py")
    build_site = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(build_site)
    holder = (tree / "store/metadata/en-US/copyright.txt").read_text(encoding="utf-8").strip().split(" ", 1)[1]
    cases = [
        ("copyright years: 2026", build_site.copyright_years(2026), "2026"),
        ("copyright years: 2027", build_site.copyright_years(2027), "2026\u20132027"),
        ("copyright years: 2031", build_site.copyright_years(2031), "2026\u20132031"),
        ("copyright notice: 2026", build_site.copyright_notice(2026), f"2026 {holder}"),
        ("copyright notice: 2027", build_site.copyright_notice(2027), f"2026\u20132027 {holder}"),
    ]
    store_file = tree / "store/metadata/en-US/copyright.txt"
    original = store_file.read_text(encoding="utf-8")
    try:
        # The App Store line may carry its own range once a release writes one; the site's years
        # still come from the build.
        store_file.write_text(f"2026\u20132027 {holder}\n", encoding="utf-8")
        cases.append(("copyright notice: the store line's range is ignored", build_site.copyright_notice(2028), f"2026\u20132028 {holder}"))
        store_file.write_text(f"{holder}\n", encoding="utf-8")
        try:
            build_site.copyright_notice(2027)
            failures.append("copyright notice: a store line without a year: expected to fail, passed")
        except build_site.BuildError as error:
            if "isn't a year" in str(error):
                passed += 1
            else:
                failures.append(f"copyright notice: a store line without a year failed with {error}")
    finally:
        store_file.write_text(original, encoding="utf-8")
    for name, got, want in cases:
        if got != want:
            failures.append(f"{name}: {got!r}, expected {want!r}")
        else:
            passed += 1
    # Every page's footer carries the notice for the year the build was made in, UTC.
    years = build_site.copyright_years(year)
    for page in sorted(good.rglob("*.html")):
        if f"\u00a9 {years} {holder}." not in page.read_text(encoding="utf-8"):
            failures.append(f"copyright footer: {page.relative_to(good)} has no \u201c\u00a9 {years} {holder}.\u201d")
            break
    else:
        passed += 1


def guard_cases(base):
    """The January 1 guard: main's built site may differ from the live site's only in the
    copyright years and the commit stamp. The GitHub API is faked; nothing here uses the network."""
    global passed
    tree = make_tree(pathlib.Path(base) / "guard")

    def head(where=tree):
        return run(["git", "rev-parse", "HEAD"], where).stdout.strip()

    def load(where):
        spec = importlib.util.spec_from_file_location(f"guard_{where.name}", where / "scripts/site_release_guard.py")
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    guard_module = load(tree)

    def fake_api(deployments, statuses):
        def fetch(path):
            if "/statuses" in path:
                deployment_id = int(re.search(r"/deployments/([0-9]+)/statuses", path).group(1))
                return [{"state": state} for state in statuses.get(deployment_id, [])]
            return [{"id": number, "sha": sha} for number, sha in deployments]
        return fetch

    def guard(fetch=None, argv=(), env=None, module=None):
        stdout, stderr = io.StringIO(), io.StringIO()
        env = {"GITHUB_REPOSITORY": "Photivra/nope-camera", "GITHUB_TOKEN": None} if env is None else env
        saved = {key: os.environ.get(key) for key in env}
        for key, value in env.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        try:
            with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
                main_function = (module or guard_module).main
                code = main_function(list(argv), fetch=fetch) if fetch else main_function(list(argv))
        finally:
            for key, value in saved.items():
                if value is None:
                    os.environ.pop(key, None)
                else:
                    os.environ[key] = value
        return subprocess.CompletedProcess([], code, stdout.getvalue(), stderr.getvalue())

    def commit_edit(path, old, new, message):
        edit(tree, path, old, new)
        git(tree, "commit", "-q", "-am", message)
        return head()

    # Finding the live site.
    expect("guard: no GITHUB_REPOSITORY", guard(env={"GITHUB_REPOSITORY": None}), False, "GITHUB_REPOSITORY is not set")
    expect("guard: no GITHUB_TOKEN", guard(env={"GITHUB_REPOSITORY": "Photivra/nope-camera", "GITHUB_TOKEN": None}), False,
           "GITHUB_TOKEN is not set")
    expect("guard: no deployment found", guard(fake_api([], {})), False, "no successful deployment to github-pages")
    expect("guard: no successful deployment", guard(fake_api([(2, head())], {2: ["failure", "in_progress"]})), False,
           "no successful deployment to github-pages")
    expect("guard: an unexpected API answer", guard(lambda path: {"message": "Not Found"}), False, "isn't a list")
    expect("guard: a deployment without a commit", guard(lambda path: [{"id": 1}]), False, "without an id and a commit SHA")
    expect("guard: a deployment with a commit that isn't a SHA", guard(lambda path: [{"id": 1, "sha": "main"}]), False,
           "without an id and a commit SHA")

    def api_error(path):
        raise guard_module.GuardError(f"the GitHub API request for {path} failed: HTTP Error 502")
    expect("guard: an API error", guard(api_error), False, "HTTP Error 502")

    # The API client: one retry after a pause on a transient error, none on a client error.
    def opener_from(answers):
        calls = []
        def opener(request, timeout):
            calls.append(request.full_url)
            answer = answers[len(calls) - 1]
            if isinstance(answer, Exception):
                raise answer
            return io.BytesIO(answer)
        return opener, calls

    def fetch_with(answers):
        opener, calls = opener_from(answers)
        pauses = []
        saved = os.environ.get("GITHUB_TOKEN")
        os.environ["GITHUB_TOKEN"] = "test-token"
        try:
            return guard_module.github_fetch("/x", opener=opener, sleep=pauses.append), calls, pauses
        except guard_module.GuardError as error:
            return error, calls, pauses
        finally:
            if saved is None:
                os.environ.pop("GITHUB_TOKEN", None)
            else:
                os.environ["GITHUB_TOKEN"] = saved

    def http_error(code):
        return urllib.error.HTTPError("https://api.github.com/x", code, "error", {}, None)

    api_cases = [
        ("guard API: a transient error, then an answer", [http_error(503), b"[1]"], [1], 2, 1),
        ("guard API: a network error twice", [urllib.error.URLError("down"), urllib.error.URLError("down")], "failed", 2, 1),
        ("guard API: a client error isn't retried", [http_error(401)], "failed", 1, 0),
        ("guard API: a broken HTTP answer, then an answer", [http.client.BadStatusLine("x"), b"[2]"], [2], 2, 1),
        ("guard API: an answer that isn't JSON", [b"<html>"], "isn't JSON", 1, 0),
    ]
    for name, answers, want, want_calls, want_pauses in api_cases:
        got, calls, pauses = fetch_with(answers)
        if isinstance(want, str):
            ok = isinstance(got, guard_module.GuardError) and want in str(got)
        else:
            ok = got == want
        if ok and len(calls) == want_calls and len(pauses) == want_pauses:
            passed += 1
        else:
            failures.append(f"{name}: {got!r} after {len(calls)} calls and {len(pauses)} pauses")

    # Comparing the builds. Each case commits the live site's state and main's state on two
    # branches from the same start, and compares them with --commit.
    git(tree, "branch", "guard-start")
    next_year = f"{max(BUILD_YEAR, 2026) + 1}-01-01"

    def text_edit(path, old, new):
        return lambda: edit(tree, path, old, new)

    def bytes_edit(path):
        return lambda: (tree / path).write_bytes((tree / path).read_bytes() + b"\0")

    def pair(name, live_edits, head_edits, argv=()):
        for branch, edits in (("guard-live", live_edits), ("guard-head", head_edits)):
            git(tree, "checkout", "-q", "-B", branch, "guard-start")
            for change in edits:
                change()
            git(tree, "commit", "-q", "--allow-empty", "-am", f"{name}: {branch}")
        return guard(argv=["--commit", "guard-live", *argv])

    pre_209 = text_edit("scripts/build-site.py", "copyright_notice(utc_today().year)", "copyright_notice(2026)")
    support_h1 = "\"h1\": {\"md\": \"Help and support\""
    support_title = lambda text: text_edit("site/content/support.json", support_h1, f"\"h1\": {{\"md\": \"{text}\"")
    cases = [
        ("guard: only the commit differs", [], [], (), True, None),
        ("guard: only the copyright years and the commit differ", [pre_209], [], ("--date", next_year), True, None),
        ("guard: a change that doesn't reach the site", [], [text_edit("README.md", "## ", "## \n\n## ")], (), True, None),
        ("guard: a changed page", [], [support_title("Help")], (), False, "  support/index.html (changed)"),
        ("guard: a changed binary file", [], [bytes_edit("site/assets/favicon.ico")], (), False, "  favicon.ico (changed)"),
        ("guard: a file only in main's build", [], [bytes_edit("site/assets/apple-touch-icon.png")], (), False, "(only in main's build)"),
        ("guard: a file only in the live site", [], [bytes_edit("site/assets/apple-touch-icon.png")], (), False, "(only in the live site)"),
        ("guard: a changed date that isn't a copyright year", [],
         [lambda: set_last_updated(tree, "site/content/support.json", "2026-01-01")], (), False, "  support/index.html (changed)"),
        ("guard: a short hex string that isn't a commit", [support_title("Support 1234567")], [support_title("Support abcdef0")], (),
         False, "  support/index.html (changed)"),
        ("guard: wrong copyright years in main's build",
         [], [text_edit("scripts/build-site.py", "FIRST_COPYRIGHT_YEAR = 2026", "FIRST_COPYRIGHT_YEAR = 2025")], (), False,
         "main's build has"),
        ("guard: copyright years from the future in the live site",
         [text_edit("scripts/build-site.py", "copyright_notice(utc_today().year)", "copyright_notice(2099)")], [], (), False,
         "the live site has"),
        ("guard: a changed third-party copyright line", [support_title("Support \u00a9 2019 Example")],
         [support_title("Support \u00a9 2020 Example")], (), False, "  support/index.html (changed)"),
        ("guard: a year in a text about copyright, in a later year", [support_title("Support \u00a9 2026 Example")],
         [support_title("Support \u00a9 2026 Example")], ("--date", next_year), True, None),
        ("guard: the site tools changed", [], [text_edit("site/.nvmrc", "\n", "\n\n")], (), False, "the site tools changed"),
        ("guard: --date with a build script that can't take it",
         [lambda: (tree / "scripts/build-site.py").write_text((tree / "scripts/build-site.py").read_text().replace("utc_today", "today_utc"))],
         [], ("--date", TODAY), False, "no utc_today"),
        ("guard: a build script without utc_today, without --date",
         [lambda: (tree / "scripts/build-site.py").write_text((tree / "scripts/build-site.py").read_text().replace("utc_today", "today_utc"))],
         [], (), True, None),
        ("guard: a live commit that doesn't build", [text_edit("site/content/support.json", "\"lastUpdated\": ", "\"lastUpdated\":: ")], [],
         (), False, "doesn't build"),
    ]
    for name, live_edits, head_edits, argv, ok, needle in cases:
        result = pair(name, live_edits, head_edits, argv)
        expect(name, result, ok, needle)
        if name == "guard: a changed page" and "index.html (changed)" in result.stderr.replace("support/index.html", ""):
            failures.append(f"guard: listed a page that didn't change:\n{result.stderr}")
    git(tree, "checkout", "-q", "guard-start")

    # The live site found through the API, past a newer failed deployment.
    live = head()
    deployments = fake_api([(3, "0" * 40), (2, live), (1, "1" * 40)], {3: ["failure"], 2: ["success"], 1: ["inactive", "success"]})
    expect("guard: the live site from the API", guard(deployments), True)
    commit_edit("site/content/support.json", support_h1, "\"h1\": {\"md\": \"Help\"", "a page change")
    expect("guard: the live site from the API, a changed page", guard(deployments), False, f"differs from the live site ({live[:7]})")
    expect("guard: a commit that can't be found", guard(argv=["--commit", "f" * 40]), False, "couldn't be fetched")
    without_tools = load(tree)
    without_tools.ROOT = pathlib.Path(base)
    expect("guard: no site tools", guard(argv=["--commit", "HEAD"], module=without_tools), False, "run npm ci")

    # A live commit this clone doesn't have is fetched from origin by its SHA.
    clone = pathlib.Path(base) / "guard-clone"
    git(pathlib.Path(base), "clone", "-q", str(tree), str(clone))
    # The test tree tracks its site/node_modules link, so the clone has the tools too.
    (tree / "docs/later.md").write_text("only in origin\n")
    git(tree, "add", "-A")
    git(tree, "commit", "-q", "-m", "only in origin")
    missing = head()
    if run(["git", "cat-file", "-e", f"{missing}^{{commit}}"], clone).returncode == 0:
        failures.append("guard: test setup, the clone already has the commit")
    expect("guard: fetches the live commit by SHA", guard(argv=["--commit", missing], module=load(clone)), True)
    if run(["git", "cat-file", "-e", f"{missing}^{{commit}}"], clone).returncode != 0:
        failures.append("guard: the live commit wasn't fetched from origin")
    git(tree, "branch", "only-in-origin", missing)
    expect("guard: fetches a branch by name, then FETCH_HEAD", guard(argv=["--commit", "only-in-origin"], module=load(clone)), True)


def note(name, ok, detail=""):
    """Counts a case that isn't a command's result: ok passes, otherwise the detail is the failure."""
    global passed
    if ok:
        passed += 1
    else:
        failures.append(f"{name}: {detail}")


def other_address():
    """An IPv4 address of this machine that isn't the loopback one, or None. Connecting a UDP
    socket sends nothing; it only picks the interface a packet would leave from."""
    with contextlib.suppress(OSError), socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        probe.connect(("192.0.2.1", 9))  # a documentation address (RFC 5737), never reached
        address = probe.getsockname()[0]
        if not address.startswith("127.") and address != "0.0.0.0":
            return address
    return None


def listening(host, port):
    with socket.socket() as probe:
        probe.settimeout(1)
        return probe.connect_ex((host, port)) == 0


def fetch(url):
    try:
        with urllib.request.urlopen(url, timeout=10) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.read()


class Preview:
    """scripts/preview-site.sh run in the test tree in a session of its own, as a terminal runs it,
    with its output read line by line."""

    def __init__(self, tree, *args):
        self.process = subprocess.Popen(
            ["bash", "scripts/preview-site.sh", "--no-open", *args], cwd=tree, stdin=subprocess.PIPE,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, start_new_session=True)
        self.lines = queue.Queue()
        self.output = []
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self):
        for line in self.process.stdout:
            self.lines.put(line)
        self.lines.put(None)

    def wait_for(self, needle, timeout=120):
        """The first line holding needle, or None when the script ends or the time is up."""
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            try:
                line = self.lines.get(timeout=max(0.1, end - time.monotonic()))
            except queue.Empty:
                break
            if line is None:
                self.lines.put(None)
                return None
            self.output.append(line)
            if needle in line:
                return line
        return None

    def text(self):
        return "".join(self.output)

    def interrupt(self, timeout=20):
        """Ctrl-C: SIGINT to the whole process group, as the terminal sends it."""
        with contextlib.suppress(ProcessLookupError):
            os.killpg(self.process.pid, signal.SIGINT)
        try:
            return self.process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            return None

    def group_alive(self):
        try:
            os.killpg(self.process.pid, 0)
            return True
        except ProcessLookupError:
            return False
        except PermissionError:
            return True

    def kill(self):
        with contextlib.suppress(ProcessLookupError):
            os.killpg(self.process.pid, signal.SIGKILL)
        with contextlib.suppress(subprocess.TimeoutExpired):
            self.process.wait(timeout=5)


def preview_cases(base):
    """scripts/preview-site.sh (docs/design/release-1.1-final.md, section 26): it builds, serves on
    127.0.0.1 only, serves exactly the files of the build, rebuilds on Return, and leaves nothing
    listening after Ctrl-C."""
    tree = make_tree(pathlib.Path(base) / "preview")
    # The copied lock file is newer than the linked tools; give it the repository's time, so the
    # script sees the pinned tools as installed and never runs npm ci through the link.
    lock = ROOT / "site/package-lock.json"
    os.utime(tree / "site/package-lock.json", (lock.stat().st_atime, lock.stat().st_mtime))

    expect("preview: an unknown option", run(["bash", "scripts/preview-site.sh", "--nope"], tree), False, "usage:")
    expect("preview: a port that isn't a number", run(["bash", "scripts/preview-site.sh", "--port", "x"], tree), False, "usage:")

    preview = Preview(tree)
    try:
        note("preview: the first line says it is a local preview, not for publishing",
             (preview.wait_for("Local preview") or "").startswith("Local preview of the site, built with --preview: not for publishing."),
             preview.text())
        line = preview.wait_for("Serving ")
        match = re.search(r"http://127\.0\.0\.1:(\d+)/", line or "")
        note("preview: builds and prints a 127.0.0.1 address", match is not None, preview.text())
        if match is None:
            return
        port = int(match.group(1))
        url = match.group(0)
        site = tree / "_site"
        note("preview: the port is 8043 or the next free one up to 8052", 8043 <= port <= 8052, f"port {port}")
        note("preview: the build is in _site", (site / "index.html").is_file() and (site / "PREVIEW-NOT-FOR-PUBLISHING.txt").is_file(),
             "no _site/index.html or no preview mark")
        address = other_address()
        note("preview: nothing answers on the machine's other address",
             address is None or not listening(address, port), f"{address}:{port} answers")

        status, body = fetch(url)
        note("preview: the home page loads", status == 200 and body == (site / "index.html").read_bytes(), f"status {status}")
        topic = next(iter(sorted((site / "help").glob("*/index.html"))), None)
        note("preview: the build has a Help topic", topic is not None, "no help/*/index.html")
        if topic is not None:
            path = topic.parent.relative_to(site).as_posix()
            status, body = fetch(f"{url}{path}/")
            note("preview: a Help topic loads", status == 200 and body == topic.read_bytes(), f"/{path}/: status {status}")
        status, body = fetch(f"{url}nowhere/")
        note("preview: a missing page is the build's 404.html", status == 404 and body == (site / "404.html").read_bytes(), f"status {status}")

        # Every file of the build, byte for byte, and the build is what build-site.py --preview writes.
        differ = []
        for file in sorted(p for p in site.rglob("*") if p.is_file()):
            relative = file.relative_to(site).as_posix()
            status, body = fetch(url + urllib.parse.quote(relative))
            if status != 200 or body != file.read_bytes():
                differ.append(relative)
        note("preview: every served file is the build's file, byte for byte", not differ, ", ".join(differ[:10]))
        direct = pathlib.Path(base) / "preview-direct"
        expect("preview: a direct build to compare", build(tree, direct), True)
        listing = lambda root: {p.relative_to(root).as_posix(): p.read_bytes() for p in root.rglob("*") if p.is_file()}
        built, served = listing(direct), listing(site)
        extra = sorted(set(served) ^ set(built)) + sorted(k for k in set(served) & set(built) if served[k] != built[k])
        note("preview: _site is what build-site.py --preview writes, with nothing added", not extra, ", ".join(extra[:10]))

        # Return rebuilds; a page changed in the source is served after it.
        edit(tree, "site/content/support.json", '"h1": {"md": "Help and support", "claims": ["none"]}', '"h1": {"md": "Support desk", "claims": ["none"]}')
        preview.process.stdin.write("\n")
        preview.process.stdin.flush()
        note("preview: Return rebuilds and says so", preview.wait_for("Rebuilt.") is not None, preview.text())
        status, body = fetch(f"{url}support/")
        note("preview: the rebuilt page is served", status == 200 and b"Support desk" in body, f"status {status}")

        # A failed rebuild keeps the last good pages.
        edit(tree, "site/content/support.json", '"h1": {"md": "Support desk", "claims": ["none"]}', '"h1": {"md": "Support desk"}')
        preview.process.stdin.write("\n")
        preview.process.stdin.flush()
        note("preview: a failed rebuild says so", preview.wait_for("still serving the last good build") is not None, preview.text())
        status, body = fetch(f"{url}support/")
        note("preview: a failed rebuild keeps the last good pages", status == 200 and b"Support desk" in body, f"status {status}")
        edit(tree, "site/content/support.json", '"h1": {"md": "Support desk"}', '"h1": {"md": "Help and support", "claims": ["none"]}')

        # --port N: a port that is in use is refused, not replaced by another.
        busy = Preview(tree, "--port", str(port))
        code = busy.process.wait(timeout=120) if busy.wait_for("No free port") is not None else None
        busy.kill()
        note("preview: --port N with N in use stops", code not in (None, 0), busy.text())

        # Ctrl-C stops the server and leaves no process behind.
        code = preview.interrupt()
        note("preview: Ctrl-C ends the script", code == 0, f"exit {code}: {preview.text()}")
        time.sleep(0.5)
        note("preview: nothing listens on the port after Ctrl-C", not listening("127.0.0.1", port), f"127.0.0.1:{port} answers")
        note("preview: no process is left after Ctrl-C", not preview.group_alive(), "the process group is still running")
    finally:
        preview.kill()

    # --release builds as a publishing run does, so the policy's draft markers stop it.
    tree_policy_markers(tree)
    result = run(["bash", "scripts/preview-site.sh", "--no-open", "--release"], tree)
    expect("preview: --release stops on the policy's draft markers", result, False, "isn't ready to publish")
    expect("preview: --release says what kind of preview", result, False, "built as a publishing run builds it (--release)")
    note("preview: a failed build serves nothing", "Serving " not in result.stdout + result.stderr, result.stdout)


def tree_policy_done(tree):
    """Dates the finished policy today, so a publishing build reaches the later rules."""
    policy = tree / "docs/store/privacy-policy-draft.md"
    text, count = re.subn(r"^Effective date: .+?\. Last updated: .+?\. App version: .+?\.$",
                          f"Effective date: {TODAY}. Last updated: {TODAY}. App version: {APP_VERSION}.",
                          policy.read_text(), count=1, flags=re.M)
    if count != 1:
        sys.exit("test setup: the policy has no dates line")
    policy.write_text(text)


def tree_policy_markers(tree):
    """Puts an unfilled item back, as in a policy that isn't finished."""
    edit(tree, "docs/store/privacy-policy-draft.md", "Shackelford Creative, LLC", "[LLC legal name]")


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower())


def main():
    if not (ROOT / "site/node_modules/.bin/tailwindcss").exists():
        sys.exit("site/node_modules is missing: run npm ci --ignore-scripts in site/")
    with tempfile.TemporaryDirectory() as base:
        tree = make_tree(pathlib.Path(base) / "good")
        good = pathlib.Path(base) / "good" / "out"
        expect("a preview build", build(tree, good), True)
        expect("the checks pass on a good build", check(tree, good), True)
        page_cases(tree, good)
        app_store_id_cases(tree)
        copyright_cases(tree, good, BUILD_YEAR)
        figure_row_cases(tree)
        guard_cases(base)
        build_cases(base)
        preview_cases(base)
    for failure in failures:
        print(f"FAIL {failure}", file=sys.stderr)
    print(f"site check tests: {passed} passed, {len(failures)} failed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
