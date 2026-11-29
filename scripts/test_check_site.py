#!/usr/bin/env python3
"""Tests the site's build rules and checks: each rule gets a passing and a failing case.

Run by scripts/test-check-site.sh. Works in a temporary copy of the files the build reads (a
fresh git repository, so the "Last updated" rules can be tested), with site/node_modules linked
in for the Tailwind CLI. Standard library only.
"""
import datetime
import hashlib
import importlib.util
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
COPY = [
    "scripts/build-site.py", "scripts/site_checks.py", "site/site.json", "site/content", "site/templates",
    "site/styles", "site/assets", "docs/store/privacy-policy-draft.md", "docs/store/accessibility-label.md",
    "docs/store/README.md", "docs/design/tokens.md", "store/metadata/en-US", "store/accessibility-status.json",
    "Config/Base.xcconfig", "CHANGELOG.md", "README.md", "NOTICE",
    "manual", "scripts/manual_tool.py", "scripts/site_manual.py",
]
# Read-only inputs of the manual (String Catalogs, identifiers, test names): mirrored into the test
# tree as real folders of symbolic links, which is quick; `edit` refuses to write through a link.
MIRROR = ["Sources", "App", "Tests"]
# Repository checks a topic's tests: may name (manual/FORMAT.md): linked in as files.
MIRROR_FILES = ["scripts/check-*.sh"]
# The build reads every date in UTC, so the tests do too.
TODAY = datetime.datetime.now(datetime.timezone.utc).date().isoformat()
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
    accessibility = tree / "Sources/NopeUI/AccessibilitySettingsView.swift"
    accessibility.unlink()
    shutil.copy(ROOT / "Sources/NopeUI/AccessibilitySettingsView.swift", accessibility)
    for item in COPY:
        source, target = ROOT / item, tree / item
        target.parent.mkdir(parents=True, exist_ok=True)
        if source.is_dir():
            shutil.copytree(source, target)
        else:
            shutil.copy(source, target)
    (tree / "site/node_modules").symlink_to(ROOT / "site/node_modules")
    # Cases edit page text without committing, which the build dates today (UTC): the pages'
    # "Last updated" dates are today too, so only the rule a case tests can stop its build.
    for page in ("site/content/support.json", "site/content/accessibility.json"):
        set_last_updated(tree, page, TODAY)
    # The cases start from the site before the app is on the App Store (no id, no badge), whatever
    # the repository's site.json says; "available" below checks the published state.
    config = tree / "site/site.json"
    config.write_text(re.sub(r'"appStoreId": [^,]+,\n  "available": (true|false),', '"appStoreId": null,\n  "available": false,',
                             config.read_text(), count=1))
    (tree / "site/assets/app-store-badge.svg").unlink(missing_ok=True)
    policy = tree / "docs/store/privacy-policy-draft.md"
    policy.write_text(re.sub(r"(?m)^(Effective date: .+?\. )Last updated: [0-9-]+\.", rf"\g<1>Last updated: {TODAY}.",
                             policy.read_text(), count=1))
    link_every_topic(tree)
    git(tree, "init", "-q")
    git(tree, "add", "-A")
    git(tree, "commit", "-q", "-m", "test tree", date=TREE_DATE)
    return tree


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


def add_picture(tree, shot="camera-format-status", site_images=True):
    """Records a captured picture (group MP's files) and, with site_images, its site images as
    site/tools/render-images.mjs --manual writes them."""
    capture = png(1206, 180)
    app_copy = b"heic stand-in"
    (tree / "manual/shots").mkdir(parents=True, exist_ok=True)
    (tree / "manual/shots" / f"{shot}.png").write_bytes(capture)
    images = tree / "Sources/NopeUI/Resources/Manual/images"
    images.mkdir(parents=True, exist_ok=True)
    (images / f"{shot}.heic").write_bytes(app_copy)
    manifest = {"appVersion": "1.0.0", "shots": {shot: {
        "png": hashlib.sha256(capture).hexdigest(), "heic": hashlib.sha256(app_copy).hexdigest(),
        "crop": {"x": 0, "y": 120, "width": 1206, "height": 180}}}}
    (tree / "manual/shots/manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
    if not site_images:
        return
    folder = tree / "site/assets/help"
    folder.mkdir(parents=True, exist_ok=True)
    files = {}
    for width, kind, data in ((402, "webp", b"RIFF-402"), (804, "webp", b"RIFF-804"), (402, "png", png(402, 60)), (804, "png", png(804, 120))):
        name = f"{shot}-{width}.{kind}"
        (folder / name).write_bytes(data)
        files[name] = {"type": kind, "width": width, "sha256": hashlib.sha256(data).hexdigest()}
    record = {"shots": {shot: {"source": hashlib.sha256(capture).hexdigest(), "width": 402, "height": 60, "files": files}}}
    (folder / "manifest.json").write_text(json.dumps(record), encoding="utf-8")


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
    ("two h1", "support/index.html", "</main>", "<h1>x</h1></main>", "h1 elements"),
    ("same title", "support/index.html", "<title>Support · Photivra Nope Camera</title>", "<title>Privacy policy · Photivra Nope Camera</title>", "the same title"),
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
    ("store link", "index.html", "</main>", "<a href=\"https://apps.apple.com/us/app/id1\">x</a></main>", "App Store link"),
    ("character", "support/index.html", "</main>", "<p>→</p></main>", "outside the font subset"),
    ("private host", "support/index.html", "</main>", "<p>example-" "stag" "ing.example.com</p></main>", "private test deployment"),
    ("security.txt", ".well-known/security.txt", "Expires: ", "Expires: 2001-01-01T00:00:00Z\nX: ", "Expires"),
    ("big page", "support/index.html", "</main>", "<p>" + os.urandom(9000).hex() + "</p></main>", "HTML"),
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
    ("help: llms extra page", "llms.txt", "## Help", "- [Elsewhere](https://nope.photivra.com/privacy/): x\n\n## Help", "isn't listed with its page's own title"),
    ("help: llms missing page", "llms.txt", "- [Support · Photivra Nope Camera]", "- [Support]", "isn't listed with its page's own title"),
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
    expect("preview build without --preview", check(tree, good, preview=False), False, "--preview build")
    help_cases(tree, good)


def help_cases(tree, good):
    """The manual's rules that need more than one replacement in one file, and what the good build holds."""
    global passed
    topic = (good / "help/shoot-raw/index.html").read_text()
    home = (good / "help/index.html").read_text()
    if 'href="/help/" aria-current="true">Help' in topic and 'href="/help/" aria-current="page">Help' in home:
        passed += 1
    else:
        failures.append("help: the header's Help link is aria-current=page on /help/ and true under it")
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
    edit(tree, "docs/store/privacy-policy-draft.md", "App version: 1.0.0.", "App version: 9.9.9.")
    expect("policy version", build(tree, out, preview=False), False, "isn't the app's")

    # Source rules, each in a fresh tree, built in preview.
    cases = [
        ("unknown Markdown", "docs/store/privacy-policy-draft.md", "## Children\n", "## Children\n\n| a | b |\n", "doesn't know"),
        ("single asterisk", "docs/store/privacy-policy-draft.md", "## Children\n", "## Children\n\nSome *word*.\n", "doesn't know"),
        ("no claims", "site/content/support.json", "\"h1\": {\"md\": \"Support\", \"claims\": [\"none\"]}", "\"h1\": {\"md\": \"Support\"}", "no \"claims\""),
        ("empty claims", "site/content/support.json", "\"h1\": {\"md\": \"Support\", \"claims\": [\"none\"]}", "\"h1\": {\"md\": \"Support\", \"claims\": []}", "or an empty one"),
        ("none with claims", "site/content/support.json", "\"h1\": {\"md\": \"Support\", \"claims\": [\"none\"]}", "\"h1\": {\"md\": \"Support\", \"claims\": [\"none\", \"C1\"]}", "names \"none\" with"),
        ("unknown claim", "site/content/support.json", "\"h1\": {\"md\": \"Support\", \"claims\": [\"none\"]}", "\"h1\": {\"md\": \"Support\", \"claims\": [\"C99\"]}", "unknown claims"),
        ("new listing group", "store/metadata/en-US/description.txt", "FOR EVERYONE", "FOR ALL", "no sentence-case name"),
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
        ("badge file", "site/site.json", "\"appStoreId\": null,\n  \"available\": false", "\"appStoreId\": 123,\n  \"available\": true", "badge file"),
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
    edit(tree, "manual/en-US/shoot-raw.md", "## Good to know {#notes}", "## Good to know {#related}")
    expect("help: a heading anchor the page already uses", build(tree, out), False, "the anchor #related")

    # A removed topic leaves a noindex page that links its replacement.
    tree, out = fresh("removed-topic")
    edit(tree, "manual/manual.json", '"removed": {}', '"removed": {"old-topic": "shoot-raw"}')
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
    if "![The top of the camera. The status line reads RAW.](https://nope.photivra.com/assets/help/camera-format-status-804." not in markdown:
        failures.append("help: a captured picture is not in the topic's Markdown")
    edit(tree, "site/assets/help/manifest.json", '"source": "', '"source": "0')
    expect("help: site images from another capture", build(tree, out), False, "made from another capture")

    tree, out = fresh("available")
    edit(tree, "site/site.json", "\"appStoreId\": null,\n  \"available\": false", "\"appStoreId\": \"6838151647\",\n  \"available\": true")
    shutil.copy(ROOT / "site/assets/app-store-badge.svg", tree / "site/assets/app-store-badge.svg")
    expect("on the App Store: the badge and the link build", build(tree, out), True)
    home = (out / "index.html").read_text() if (out / "index.html").exists() else ""
    if "https://apps.apple.com/us/app/id6838151647" not in home or "Not on the App Store yet" in home:
        failures.append("on the App Store: the home page doesn't link the App Store, or still says it isn't on it")
    if 'app-store-badge' not in home or 'width="120" height="40"' not in home:
        failures.append("on the App Store: the home page has no App Store badge drawn at 120 by 40")

    tree, out = fresh("support-stale")
    set_last_updated(tree, "site/content/support.json", "2026-01-01")
    git(tree, "commit", "-q", "-am", "an old date", date=TREE_DATE)
    edit(tree, "site/content/support.json", "\"md\": \"Support\"", "\"md\": \"Support \"")
    expect("support last updated, in preview too", build(tree, out), False, "site/content/support.json: \"Last updated\"")
    tree_policy_done(tree)
    expect("support last updated", build(tree, out, preview=False), False, "site/content/support.json: \"Last updated\"")

    # "Last updated" dates: UTC days, one day of tolerance, a real date, never after today.
    def dated_change(name, written, committed):
        tree, out = fresh(name)
        set_last_updated(tree, "site/content/support.json", written)
        edit(tree, "site/content/support.json", "\"md\": \"Support\"", "\"md\": \"Support \"")
        git(tree, "commit", "-q", "-am", "a dated change", date=committed)
        return build(tree, out)

    # 20:00 on 2026-10-20 at UTC-5 is 01:00 on 2026-10-21 in UTC: a local reading would accept
    # 2026-10-19 (one day before the 20th); the UTC reading doesn't (two days before the 21st).
    expect("last updated: the UTC day", dated_change("utc-day", "2026-10-21", "2026-10-20T20:00:00-0500"), True)
    expect("last updated: one day earlier is accepted", dated_change("one-day", "2026-10-20", "2026-10-20T20:00:00-0500"), True)
    expect("last updated: two days earlier in UTC", dated_change("two-days", "2026-10-19", "2026-10-20T20:00:00-0500"), False,
           "Write \"Last updated\" 2026-10-21")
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
    edit(tree, "Config/Base.xcconfig", "MARKETING_VERSION = 1.0.0", "MARKETING_VERSION = 1.0.1")
    edit(tree, "CHANGELOG.md", "## [Unreleased]\n", "## [Unreleased]\n\n## [1.0.1] - 2026-11-19\n")
    expect("policy: app version, in preview once finished", build(tree, out), False, "isn't the app's (1.0.1)")
    tree, out = fresh("policy-markers-preview")
    tree_policy_markers(tree)
    edit(tree, "Config/Base.xcconfig", "MARKETING_VERSION = 1.0.0", "MARKETING_VERSION = 1.0.1")
    edit(tree, "CHANGELOG.md", "## [Unreleased]\n", "## [Unreleased]\n\n## [1.0.1] - 2026-11-19\n")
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


def tree_policy_done(tree):
    """Dates the finished policy today, so a publishing build reaches the later rules."""
    policy = tree / "docs/store/privacy-policy-draft.md"
    text, count = re.subn(r"^Effective date: .+?\. Last updated: .+?\. App version: .+?\.$",
                          f"Effective date: {TODAY}. Last updated: {TODAY}. App version: 1.0.0.",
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
        build_cases(base)
    for failure in failures:
        print(f"FAIL {failure}", file=sys.stderr)
    print(f"site check tests: {passed} passed, {len(failures)} failed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
