#!/usr/bin/env python3
"""The site's own checks on a built _site/ (docs/design/nope-site.md, 14.3). Standard library only.

    python3 scripts/site_checks.py [--preview] DIR

Groups, each failure printed as "site: <group>: <what>":
- promises: no script but one JSON-LD block, no event handler attributes, no style attributes or
  elements, nothing loaded from another site, external links only from the allowed list, the
  Content-Security-Policy and referrer policy on every page, no forms, frames or embeds;
- links: every internal link and anchor resolves; no http: anywhere;
- search: one h1, unique titles, descriptions, canonical addresses, lang, the sitemap link, the
  sitemap and robots.txt, the not-found page, the structured data;
- truth: no preview build, no unfinished policy, the app version, the tokens, the badge, the
  font's characters, security.txt, no private host names (AGENTS.md rule 6);
- size: the budgets of section 11, and of the manual's pages (docs/design/manual-1.1.md, 10.4);
- manual: the manual's pages, /help/ (docs/design/manual-1.1.md, section 10 and 20.6): each topic
  page's text is its topic's text, its structured data and Markdown copy match it, the help pages'
  titles, descriptions, headings, links and landmarks, no stray folder under help/, the topic
  index, /llms.txt and /llms-full.txt;
- developers: the package's API reference and guides, /developers/api/ (decision 197): each
  declaration's page holds the text of its docs/api/ entries and each guide's page its guide's
  text, both worked out here from the committed files; nothing outside the stable tier has a page;
  no ids used twice, and no page beyond the ones those files give.
scripts/test-check-site.sh gives each rule a passing and a failing case.
"""
import argparse
import collections
import datetime
import gzip
import html
import html.parser
import importlib.util
import json
import pathlib
import re
import sys
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent
CSP = (
    "default-src 'none'; style-src 'self'; img-src 'self'; font-src 'self'; "
    "manifest-src 'self'; base-uri 'none'; form-action 'none'"
)
# External links a page may have (section 12). Anything else needs a reviewed change here.
ALLOWED_EXTERNAL = [
    re.compile(r"^https://github\.com/Photivra/nope-camera(/[A-Za-z0-9/_.\-]*)?$"),
    re.compile(r"^https://docs\.github\.com/site-policy/privacy-policies/github-general-privacy-statement$"),
    re.compile(r"^https://apps\.apple\.com/us/app/id[0-9]+$"),
    re.compile(r"^https://apps\.apple\.com/app/id[0-9]+\?action=write-review$"),
    re.compile(r"^https://photivra\.com/$"),
    re.compile(r"^https://www\.gnu\.org/licenses/gpl-3\.0\.html$"),
    re.compile(r"^mailto:hello@photivra\.com$"),
]
# Under /developers/api/ only: Apple's documentation, which the package's documentation comments cite,
# and the C2PA library's repository, which the guide to building a camera app names.
API_EXTERNAL = [
    re.compile(r"^https://developer\.apple\.com/documentation/[^?\s]+$"),
    re.compile(r"^https://github\.com/Shackelford-Creative/c2pa-swift-offline$"),
]
PUBLIC = ["/", "/privacy/", "/support/", "/accessibility/", "/file-data/"]  # and the manual's pages, read from manual/
PREVIEW_MARK = "PREVIEW-NOT-FOR-PUBLISHING.txt"
KB = 1024
BUDGETS = {
    "html": 12 * KB,
    "html_privacy": 16 * KB,
    "css": 10 * KB,
    "fonts": 45 * KB,
    "icons": 8 * KB,
    "landing_first_view": 150 * KB,
    "landing_all": 400 * KB,
    "document_page": 80 * KB,
    "social": 120 * KB,
    # The manual's pages (docs/design/manual-1.1.md, 10.4; decision M12). A topic page's HTML has
    # the site's page budget ("html").
    "html_help_long": 16 * KB,  # /help/
    "html_help_index": 22 * KB,  # /help/a-z/: it grows with every feature; 1.3.0's took it past 16 and 20 KB
    "html_help_all": 70 * KB,   # /help/all/
    "help_picture": 45 * KB,    # a picture, in the format a phone loads (WebP)
    "help_topic_all": 200 * KB,
    "help_topic_first_view": 110 * KB,
    # The package's API reference and guides. A page is one declaration with all its members, so the
    # largest type sets the first; a guide has its lazy pictures of the example app.
    # CameraModel, the camera's one model, holds every state and action: video took it past 24 KB.
    "html_api": 28 * KB,
    # A module's page lists every type, so it grows with every feature; video took NopeCore's past 24 KB.
    "html_api_module": 28 * KB,
    "guide_page": 130 * KB,
}
HELP = "/help/"
API = "/developers/api/"
# Structured data under /help/: only these types at the top of the graph, and only these inside them.
HELP_TYPES = {"BreadcrumbList", "HowTo", "TechArticle"}
HELP_INNER_TYPES = {"ListItem", "HowToStep", "HowToSection"}
HELP_TITLE_MAX = 90
TITLE_MAX = 60  # outside /help/ (docs/design/marketing-1.1.md, 7.1)
DESCRIPTION_RANGE = (70, 160)
# A flex container makes each child element and each run of text its own box, laid out side by
# side; a sentence that mixes text with one of these elements then splits into columns on a narrow
# screen ("Processing?" beside "One frame of ...").
INLINE_TEXT = {"a", "abbr", "b", "code", "em", "i", "kbd", "small", "strong"}
VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}


def load_helper(name):
    spec = importlib.util.spec_from_file_location(name, ROOT / "scripts" / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module
BANNED_ELEMENTS = {"form", "iframe", "frame", "frameset", "object", "embed", "applet", "base", "style", "audio", "video"}


class Page(html.parser.HTMLParser):
    """Collects what the checks need from one HTML file."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.elements = []  # (tag, attrs dict, line)
        self.ids = set()
        self.id_counts = collections.Counter()
        self.text = []
        # Text inside an element marked lang="en-fonipa" (the pronunciation's IPA), and all other text.
        self.fonipa_text = []
        self.other_text = []
        self.scripts = []  # (attrs, content)
        self._script = None
        self.title = ""
        self._in_title = False
        self.h1 = 0
        self.head_order = []
        self._in_head = False
        # For the manual's checks: the text inside <div class="topic">, the text of each step of an
        # <ol class="steps"> there, the headings, and the text of every element by its id.
        self.topic_text = None
        self.steps = []
        self.headings = []  # (level, text, id), in the order the headings close
        self.headings_in_order = []  # (level, text, id), in the order they open
        self.statements = []  # the text of each <li> of a <ul class="statements">
        self.figcaptions = []
        self.split_flex = []  # lines of flex containers holding both text and an INLINE_TEXT element
        self._flex = {}     # id(attributes) of an open flex container: (line, has text, has inline element)
        self._open = []     # (tag, attributes, [text]) of the open elements

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        self._mark_flex_child(inline=tag in INLINE_TEXT)
        if tag not in VOID:
            self._open.append((tag, attributes, []))
            if {"flex", "inline-flex"} & set(attributes.get("class", "").split()):
                self._flex[id(attributes)] = (self.getpos()[0], False, False)
        self.elements.append((tag, attributes, self.getpos()[0]))
        if "id" in attributes:
            self.ids.add(attributes["id"])
            self.id_counts[attributes["id"]] += 1
        if tag == "head":
            self._in_head = True
        elif self._in_head:
            self.head_order.append((tag, attributes))
        if tag == "script":
            self._script = (attributes, [])
        if tag == "title":
            self._in_title = True
        if tag == "h1":
            self.h1 += 1
        if re.fullmatch(r"h[1-6]", tag):
            self.headings_in_order.append((int(tag[1]), None, attributes.get("id")))

    def handle_startendtag(self, tag, attrs):
        self.handle_starttag(tag, attrs)

    def handle_endtag(self, tag):
        if tag not in VOID and any(open_tag == tag for open_tag, _, _ in self._open):
            # Close up to the matching element (HTML lets some end tags be left out).
            while self._open:
                open_tag, attributes, text = self._open.pop()
                content = "".join(text)
                for parent in self._open[-1:]:
                    parent[2].append(content)
                classes = attributes.get("class", "").split()
                line, has_text, has_inline = self._flex.pop(id(attributes), (0, False, False))
                if has_text and has_inline:
                    self.split_flex.append(line)
                if open_tag == "div" and "topic" in classes and self.topic_text is None:
                    self.topic_text = content
                if open_tag == "li" and self._open and self._open[-1][0] == "ol" and "steps" in self._open[-1][1].get("class", "").split():
                    self.steps.append(content)
                if re.fullmatch(r"h[1-6]", open_tag):
                    self.headings.append((int(open_tag[1]), content, attributes.get("id")))
                    for index, (level, text, heading_id) in enumerate(self.headings_in_order):
                        if text is None and level == int(open_tag[1]) and heading_id == attributes.get("id"):
                            self.headings_in_order[index] = (level, content, heading_id)
                if open_tag == "li" and self._open and self._open[-1][0] == "ul" and "statements" in self._open[-1][1].get("class", "").split():
                    self.statements.append(content)
                if open_tag == "figcaption":
                    self.figcaptions.append(" ".join(content.split()))
                if open_tag == tag:
                    break
        if tag == "head":
            self._in_head = False
        if tag == "script" and self._script:
            self.scripts.append((self._script[0], "".join(self._script[1])))
            self._script = None
        if tag == "title":
            self._in_title = False

    def handle_data(self, data):
        if self._script is not None:
            self._script[1].append(data)
            return
        if self._in_title:
            self.title += data
        self.text.append(data)
        if any(attributes.get("lang") == "en-fonipa" for _, attributes, _ in self._open):
            self.fonipa_text.append(data)
        else:
            self.other_text.append(data)
        if self._open:
            self._open[-1][2].append(data)
        if data.strip():
            self._mark_flex_child(text=True)

    def _mark_flex_child(self, text=False, inline=False):
        """Notes text or an INLINE_TEXT element directly inside the innermost open flex container."""
        key = id(self._open[-1][1]) if self._open else None
        if key in self._flex:
            line, has_text, has_inline = self._flex[key]
            self._flex[key] = (line, has_text or text, has_inline or inline)


class Checks:
    def __init__(self, out, preview):
        self.out = out
        self.preview = preview
        self.failures = []
        self.config = json.loads((ROOT / "site/site.json").read_text())
        self.domain = self.config["domain"]
        self.pages = {}
        for file in sorted(out.rglob("*.html")):
            parser = Page()
            parser.feed(file.read_text(encoding="utf-8"))
            self.pages[self.address(file)] = (file, parser)
        # The manual, from the same parse the build and the app's file use.
        self.site_manual = load_helper("site_manual")
        self.tool, self.document, self.context, self.manual_errors = self.site_manual.load(ROOT)
        if self.document is not None:
            self.help_listed, self.help_unlisted = self.site_manual.page_paths(self.document, self.context)
        else:
            self.help_listed, self.help_unlisted = [], []
        # The API reference, from the same reading of docs/api/ and the guides as the build's.
        self.site_api = load_helper("site_api")
        self.api_modules = self.site_api.load(ROOT)
        self.api_guides = json.loads((ROOT / self.site_api.CONTENT).read_text(encoding="utf-8"))["guides"]
        self.api_overview, self.api_declarations = self.site_api.addresses(self.api_modules, self.api_guides)
        # llms.txt lists these; the sitemap lists each declaration's page too.
        self.overview = PUBLIC + self.help_listed + self.api_overview
        self.public = self.overview + self.api_declarations

    def address(self, file):
        relative = file.relative_to(self.out).as_posix()
        if relative == "index.html":
            return "/"
        if relative.endswith("/index.html"):
            return "/" + relative[: -len("index.html")]
        return "/" + relative

    def fail(self, group, message):
        self.failures.append(f"site: {group}: {message}")

    # -- promises ---------------------------------------------------------------------------

    def promises(self):
        for address, (file, page) in self.pages.items():
            if not file.read_text(encoding="utf-8").startswith("<!doctype html>\n"):
                self.fail("promises", f"{address}: the page must start with <!doctype html>")
            json_ld = 0
            for tag, attrs, line in page.elements:
                where = f"{address} line {line}"
                if tag in BANNED_ELEMENTS:
                    self.fail("promises", f"<{tag}> is not allowed ({where})")
                for name in attrs:
                    if name.lower().startswith("on"):
                        self.fail("promises", f"event handler attribute {name} ({where})")
                    if name.lower() == "style":
                        self.fail("promises", f"style attribute ({where})")
                if tag == "script":
                    if attrs.get("type") != "application/ld+json" or "src" in attrs:
                        self.fail("promises", f"a script that isn't the JSON-LD data block ({where})")
                    else:
                        json_ld += 1
                for name in ("src", "srcset", "poster", "data"):
                    if name in attrs:
                        for url in re.split(r",\s*", attrs[name]):
                            url = url.strip().split(" ")[0]
                            if not self.same_site(url):
                                self.fail("promises", f"{tag} {name} loads from another site: {url} ({where})")
                if tag == "link" and "href" in attrs and attrs.get("rel") != "canonical" and not self.same_site(attrs["href"]):
                    self.fail("promises", f"<link rel={attrs.get('rel')}> loads from another site: {attrs['href']} ({where})")
                if tag == "a":
                    href = attrs.get("href", "")
                    allowed = ALLOWED_EXTERNAL + (API_EXTERNAL if address.startswith(API) else [])
                    if self.is_external(href) and not any(p.match(href) for p in allowed):
                        self.fail("promises", f"external link not on the allowed list: {href} ({where})")
                    if href.startswith("mailto:") and "?" in href:
                        self.fail("promises", f"mailto with a prefilled field: {href} ({where})")
            if json_ld > 1 or (json_ld and address != "/" and not address.startswith(HELP)):
                self.fail("promises", f"{address}: JSON-LD is allowed once, on the landing page and the help pages only")
            head = page.head_order
            if len(head) < 2 or head[0][0] != "meta" or "charset" not in head[0][1]:
                self.fail("promises", f"{address}: the character set must be the first element of the head")
            elif head[1][0] != "meta" or head[1][1].get("http-equiv") != "Content-Security-Policy":
                self.fail("promises", f"{address}: the Content-Security-Policy must follow the character set")
            elif head[1][1].get("content") != CSP:
                self.fail("promises", f"{address}: the Content-Security-Policy differs from the design's")
            if not any(t == "meta" and a.get("name") == "referrer" and a.get("content") == "no-referrer" for t, a in head):
                self.fail("promises", f"{address}: no <meta name=referrer content=no-referrer>")
        for css in self.out.rglob("*.css"):
            text = css.read_text(encoding="utf-8")
            if "@import" in text:
                self.fail("promises", f"{css.name}: @import")
            for url in re.findall(r"url\(\s*['\"]?([^'\")]+)", text):
                if not self.same_site(url) and not url.startswith("data:"):
                    self.fail("promises", f"{css.name}: url() loads from another site: {url}")
        for js in list(self.out.rglob("*.js")) + list(self.out.rglob("*.mjs")):
            self.fail("promises", f"a JavaScript file: {js.relative_to(self.out)}")

    @staticmethod
    def same_site(url):
        parsed = urllib.parse.urlparse(url)
        return not parsed.scheme and not parsed.netloc

    def is_external(self, href):
        parsed = urllib.parse.urlparse(href)
        return bool(parsed.scheme) and not (parsed.scheme == "https" and parsed.netloc == self.domain)

    # -- links ------------------------------------------------------------------------------

    def links(self):
        # The repository's and the App Store page's exact addresses open in a new tab (the
        # maintainer's request of 2026-12-29).
        new_tab = {self.config["repository"], f"https://apps.apple.com/us/app/id{self.config.get('appStoreId')}"}
        for address, (file, page) in self.pages.items():
            for tag, attrs, line in page.elements:
                if tag == "a" and attrs.get("href") in new_tab and (attrs.get("target"), attrs.get("rel")) != ("_blank", "noopener"):
                    self.fail("links", f"{attrs['href']} doesn't open in a new tab ({address} line {line})")
                for name in ("href", "src", "content"):
                    value = attrs.get(name, "")
                    if value.startswith("http:"):
                        self.fail("links", f"http: address {value} ({address} line {line})")
                href = attrs.get("href") or attrs.get("src")
                if not href or self.is_external(href) or href.startswith("mailto:"):
                    continue
                if href.startswith(f"https://{self.domain}"):
                    href = href[len(f"https://{self.domain}"):] or "/"
                parsed = urllib.parse.urlparse(href)
                target_path = parsed.path or address
                if not target_path.startswith("/"):
                    self.fail("links", f"relative link {href} ({address} line {line}); use an address from the site root")
                    continue
                target = self.resolve(target_path)
                if target is None:
                    self.fail("links", f"broken link {href} ({address} line {line})")
                    continue
                if parsed.fragment:
                    target_address = self.address(target) if target.suffix == ".html" else None
                    ids = self.pages[target_address][1].ids if target_address in self.pages else set()
                    if parsed.fragment not in ids:
                        self.fail("links", f"broken anchor {href} ({address} line {line})")
        manifest = self.out / "manifest.webmanifest"
        if manifest.exists():
            for icon in json.loads(manifest.read_text()).get("icons", []):
                if self.resolve(icon["src"]) is None:
                    self.fail("links", f"manifest icon missing: {icon['src']}")
        for text_file in [self.out / "robots.txt", self.out / "sitemap.xml", self.out / ".well-known/security.txt"]:
            if text_file.exists() and re.search(r"\bhttp://(?!www\.sitemaps\.org/schemas)", text_file.read_text()):
                self.fail("links", f"http: address in {text_file.name}")

    def resolve(self, path):
        path = urllib.parse.unquote(path)
        candidate = self.out / path.lstrip("/")
        if path.endswith("/"):
            candidate = candidate / "index.html"
        return candidate if candidate.is_file() else None

    # -- search -----------------------------------------------------------------------------

    def search(self):
        titles = {}
        for address, (file, page) in self.pages.items():
            if page.h1 != 1:
                self.fail("search", f"{address}: {page.h1} h1 elements; exactly one is needed")
            title = page.title.strip()
            if not title:
                self.fail("search", f"{address}: no title")
            elif title in titles:
                self.fail("search", f"{address}: the same title as {titles[title]}")
            titles[title] = address
            html_tag = next((a for t, a, _ in page.elements if t == "html"), {})
            if html_tag.get("lang") != "en-US":
                self.fail("search", f'{address}: lang must be "en-US"')
            heads = {(t, a.get("name") or a.get("property") or a.get("rel")): a for t, a in page.head_order}
            if ("link", "sitemap") not in heads or heads[("link", "sitemap")].get("href") != "/sitemap.xml":
                self.fail("search", f"{address}: no sitemap link")
            if address == "/404.html":
                robots = heads.get(("meta", "robots"), {}).get("content", "")
                if "noindex" not in robots:
                    self.fail("search", "/404.html: no noindex")
                continue
            if not heads.get(("meta", "description"), {}).get("content"):
                self.fail("search", f"{address}: no meta description")
            canonical = heads.get(("link", "canonical"), {}).get("href", "")
            if canonical != f"https://{self.domain}{address}":
                self.fail("search", f"{address}: the canonical address must be https://{self.domain}{address}, not {canonical!r}")
            for name in ("og:title", "og:description", "og:url", "og:image", "og:type", "og:locale"):
                if not heads.get(("meta", name), {}).get("content"):
                    self.fail("search", f"{address}: no {name}")
        expected = set(self.public)
        sitemap = self.out / "sitemap.xml"
        if not sitemap.exists():
            self.fail("search", "no sitemap.xml")
        else:
            listed = re.findall(r"<loc>https://" + re.escape(self.domain) + r"(/[^<]*)</loc>", sitemap.read_text())
            if set(listed) != expected or len(listed) != len(expected):
                self.fail("search", f"sitemap.xml must list exactly {sorted(expected)}, not {listed}")
            if "sitemaps.org/schemas/sitemap/0.9" not in sitemap.read_text():
                self.fail("search", "sitemap.xml isn't in the sitemaps.org 0.9 format")
        for address in expected:
            if address not in self.pages:
                self.fail("search", f"the public page {address} wasn't built")
        if "/404.html" not in self.pages:
            self.fail("search", "no 404.html")
        robots = self.out / "robots.txt"
        if not robots.exists() or f"Sitemap: https://{self.domain}/sitemap.xml" not in robots.read_text():
            self.fail("search", "robots.txt without the Sitemap line")
        elif any(line and not re.match(r"^(User-agent: \S+|Allow: /\S*|Disallow: /?\S*|Sitemap: https://\S+)$", line)
                 for line in robots.read_text().splitlines()):
            self.fail("search", "robots.txt has a line that isn't User-agent, Allow, Disallow or Sitemap")
        available = bool(self.config.get("available")) and bool(self.config.get("appStoreId"))
        for address, (file, page) in self.pages.items():
            for attrs, content in page.scripts:
                if attrs.get("type") != "application/ld+json":
                    continue
                try:
                    data = json.loads(content)
                except json.JSONDecodeError as error:
                    self.fail("search", f"{address}: JSON-LD doesn't parse ({error})")
                    continue
                text = json.dumps(data)
                for banned in ("aggregateRating", "review", "award"):
                    if f'"{banned}' in text:
                        self.fail("search", f"{address}: JSON-LD holds {banned}")
                if '"offers"' in text and not available:
                    self.fail("search", f"{address}: JSON-LD holds an offer while the app isn't available")

    # -- truth ------------------------------------------------------------------------------

    def truth(self):
        if (self.out / PREVIEW_MARK).exists() and not self.preview:
            self.fail("truth", "this is a --preview build, not for publishing")
        version = re.search(r"^MARKETING_VERSION = (\S+)$", (ROOT / "Config/Base.xcconfig").read_text(), re.M).group(1)
        privacy = self.pages.get("/privacy/")
        if privacy:
            text = " ".join(privacy[1].text)
            markers = re.search(r"\[[^\]]*\]", text) or re.search(r"\bdraft\b", text, re.I)
            if markers and not self.preview:
                self.fail("truth", "/privacy/: a [bracketed] item or the word draft on the policy page")
            if not markers:
                values = re.findall(r'<dt[^>]*>App version</dt><dd[^>]*>([^<]*)</dd>', privacy[0].read_text())
                if values != [version]:
                    self.fail("truth", f"/privacy/: the policy's app version {values} isn't the app's ({version})")
        badge = self.config.get("badge", "")
        available = bool(self.config.get("available")) and bool(self.config.get("appStoreId"))
        stem = pathlib.Path(badge).stem
        for address, (file, page) in self.pages.items():
            for tag, attrs, _ in page.elements:
                if tag == "img" and stem and stem in attrs.get("src", "") and not available:
                    self.fail("truth", f"{address}: the App Store badge is shown while the app isn't available")
                if tag == "a" and attrs.get("href", "").startswith("https://apps.apple.com") and not available:
                    self.fail("truth", f"{address}: an App Store link while the app isn't available")
        self.tokens()
        self.font_characters()
        self.security_txt()
        host = re.compile(r"[a-z0-9-]*" + "stag" + r"ing[a-z0-9-]*([.][a-z0-9-]+)*[.](com|dev|app|net|org|io)([^a-z0-9-]|$)", re.I)
        for file in self.out.rglob("*"):
            if file.is_file() and file.suffix in {".html", ".txt", ".xml", ".css", ".webmanifest", ".svg"}:
                if host.search(file.read_text(encoding="utf-8", errors="replace")):
                    self.fail("truth", f"a private test deployment host name in {file.relative_to(self.out)} (AGENTS.md rule 6)")

    def tokens(self):
        """Six site values must equal the app's tokens in docs/design/tokens.md (14.2)."""
        tokens = (ROOT / "docs/design/tokens.md").read_text()

        def token(name):
            match = re.search(rf"^\| `{name}` \|.*?\| `(#[0-9A-Fa-f]{{6}})` \|", tokens, re.M)
            return match.group(1).upper() if match else None

        def radius(name):
            match = re.search(rf"^\| `{name}` \| ([0-9]+) \|", tokens, re.M)
            return match.group(1) if match else None

        css = (ROOT / "site/styles/site.css").read_text()
        theme = re.search(r"@theme \{(.*?)\n\}", css, re.S).group(1)
        if "prefers-color-scheme" in css:
            self.fail("truth", "site/styles/site.css: the site has one theme, dark; no prefers-color-scheme rule (1.1.0)")

        def value(block, name):
            match = re.search(rf"--{name}:\s*([^;]+);", block)
            return match.group(1).strip().upper() if match else None

        pairs = [
            ("mark", value(theme, "color-mark"), token("mark")),
            ("period", value(theme, "color-period"), token("markPeriod")),
            ("band", value(theme, "color-band"), token("launchBackground")),
            ("ground", value(theme, "color-ground"), token("launchBackground")),
            ("muted", value(theme, "color-muted"), token("labelSecondary")),
            ("radius small", (value(theme, "radius-small") or "").removesuffix("PX"), radius("small")),
            ("radius large", (value(theme, "radius-large") or "").removesuffix("PX"), radius("large")),
        ]
        for name, site_value, app_value in pairs:
            if not app_value or site_value != app_value:
                self.fail("truth", f"token {name}: the site has {site_value}, docs/design/tokens.md has {app_value}")
        for svg in ("wordmark.svg", "icon.svg"):
            text = (ROOT / "site/assets" / svg).read_text()
            fills = {f.upper() for f in re.findall(r'fill="(#[0-9A-Fa-f]{6})"', text)}
            if token("markPeriod") not in fills or token("mark") not in fills:
                self.fail("truth", f"site/assets/{svg}: the mark and period must be {token('mark')} and {token('markPeriod')}")
            if "#6AC5DD" in fills:
                self.fail("truth", f"site/assets/{svg}: #6AC5DD is the launch screen's asset-compiler value, not the web teal")

    def font_characters(self):
        allowed = set()
        for line in (ROOT / "site/assets/fonts/charset.txt").read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            first, _, last = line[2:].partition("-")
            allowed.update(range(int(first, 16), int(last or first, 16) + 1))
        allowed.update({0x0A, 0x09, 0x0D})
        # IPA (U+0250 to U+02FF) may appear only in text marked lang="en-fonipa": the browser draws it
        # with the fallback font, which has those characters (docs/design/release-1.1.md, section 35).
        ipa = set(range(0x0250, 0x0300))
        # The mathematical and other signs of the documentation comments and the guides, on their own
        # pages only: the browser draws these few with the fallback font too.
        signs = {ord(ch) for ch in "\u2212\u00b1\u2194\u2192\u00b2\u00b3\u00e9\u00a7\u0394\u00f7\u221a"}
        for address, (file, page) in self.pages.items():
            here = allowed | signs if address.startswith(API) else allowed
            missing = sorted({ch for ch in "".join(page.other_text) if ord(ch) not in here}
                             | {ch for ch in "".join(page.fonipa_text) if ord(ch) not in allowed | ipa})
            if missing:
                self.fail("truth", f"{address}: characters outside the font subset {missing} (site/assets/fonts/charset.txt)")

    def security_txt(self):
        path = self.out / ".well-known/security.txt"
        if not path.exists():
            self.fail("truth", "no /.well-known/security.txt")
            return
        text = path.read_text()
        contacts = re.findall(r"^Contact: (.+)$", text, re.M)
        if not contacts or "security/advisories/new" not in contacts[0] or f"mailto:{self.config['contactEmail']}" not in contacts:
            self.fail("truth", "security.txt: Contact must be private vulnerability reporting first, then the email address")
        match = re.search(r"^Expires: (\d{4}-\d{2}-\d{2})T00:00:00Z$", text, re.M)
        if not match or datetime.date.fromisoformat(match.group(1)) <= datetime.datetime.now(datetime.timezone.utc).date():
            self.fail("truth", "security.txt: Expires is missing or not in the future")
        if f"Canonical: https://{self.domain}/.well-known/security.txt" not in text:
            self.fail("truth", "security.txt: no Canonical line with its own address")

    # -- size -------------------------------------------------------------------------------

    def size(self):
        def served(path):
            data = path.read_bytes()
            if path.suffix in {".html", ".css", ".svg", ".txt", ".xml", ".webmanifest", ".ico", ".json"}:
                return len(gzip.compress(data, compresslevel=6, mtime=0))
            return len(data)

        def asset(page, kinds, skip_pictures=False):
            # skip_pictures: a topic page's <picture> elements are counted by self.pictures (one
            # format each), so their PNG fallback isn't counted again here.
            files, in_picture = [], False
            for tag, attrs, _ in page.elements:
                if tag == "picture":
                    in_picture = True
                if in_picture and tag == "img":
                    in_picture = False
                    if skip_pictures:
                        continue
                url = attrs.get("src") or (attrs.get("href") if tag == "link" else None)
                if url and self.same_site(url) and any(url.endswith(k) for k in kinds):
                    target = self.resolve(url)
                    if target:
                        files.append(target)
            return files

        module_pages = {self.site_api.module_path(module) for module in self.api_modules}
        for address, (file, page) in self.pages.items():
            limit = {"/privacy/": BUDGETS["html_privacy"], HELP: BUDGETS["html_help_long"],
                     f"{HELP}a-z/": BUDGETS["html_help_index"], f"{HELP}all/": BUDGETS["html_help_all"]}.get(
                         address, BUDGETS["html_api_module" if address in module_pages
                                          else "html_api" if address.startswith(API) else "html"])
            if served(file) > limit:
                self.fail("size", f"{address}: HTML {served(file)} bytes, over {limit}")
        css_files = list(self.out.rglob("*.css"))
        if len(css_files) != 1:
            self.fail("size", f"{len(css_files)} CSS files; the site has one")
        for css in css_files:
            if served(css) > BUDGETS["css"]:
                self.fail("size", f"{css.name}: {served(css)} bytes, over {BUDGETS['css']}")
        fonts = list(self.out.rglob("*.woff2"))
        if len(fonts) > 2 or sum(served(f) for f in fonts) > BUDGETS["fonts"]:
            self.fail("size", f"fonts: {len(fonts)} files, {sum(served(f) for f in fonts)} bytes; budget 2 files, {BUDGETS['fonts']}")
        icons = [self.out / "favicon.ico"] + list((self.out / "assets").glob("icon.*.svg"))
        icon_bytes = sum(served(f) for f in icons if f.exists())
        if icon_bytes > BUDGETS["icons"]:
            self.fail("size", f"icons: {icon_bytes} bytes, over {BUDGETS['icons']}")
        for social in (self.out / "assets").glob("social.*.png"):
            if served(social) > BUDGETS["social"]:
                self.fail("size", f"{social.name}: {served(social)} bytes, over {BUDGETS['social']}")
        for address, (file, page) in self.pages.items():
            if address == "/404.html":
                continue
            loaded = {file} | set(asset(page, [".css", ".woff2", ".png", ".svg", ".avif", ".webp", ".ico"],
                                        skip_pictures=self.is_topic(address)))
            loaded |= set(fonts) | {f for f in icons if f.exists()}
            loaded = {f for f in loaded if "apple-touch-icon" not in f.name}
            total = sum(served(f) for f in loaded)
            if address == "/":
                eager = {f for f in loaded if not self.lazy(page, f)}
                first = sum(served(f) for f in eager)
                if first > BUDGETS["landing_first_view"]:
                    self.fail("size", f"/: first view {first} bytes, over {BUDGETS['landing_first_view']}")
                if total > BUDGETS["landing_all"]:
                    self.fail("size", f"/: everything {total} bytes, over {BUDGETS['landing_all']}")
            elif self.is_topic(address):
                # A topic page loads one format of each picture, the best its browser takes, at the
                # width its screen needs: counted here as the first listed format at its largest width.
                pictures = self.pictures(page)
                everything = total + sum(served(f) for f, _ in pictures)
                first = total + sum(served(f) for f, eager in pictures if eager)
                if everything > BUDGETS["help_topic_all"]:
                    self.fail("size", f"{address}: everything {everything} bytes, over {BUDGETS['help_topic_all']}")
                if first > BUDGETS["help_topic_first_view"]:
                    self.fail("size", f"{address}: first view {first} bytes, over {BUDGETS['help_topic_first_view']}")
            elif address == f"{HELP}all/":
                continue  # its budget is its HTML (manual design, 10.4); its pictures are the topics'
            else:
                guides = [self.site_api.guide_path(guide) for guide in self.api_guides]
                limit = BUDGETS["guide_page" if address in guides else "document_page"]
                if total > limit:
                    self.fail("size", f"{address}: {total} bytes, over {limit}")
        for image in sorted((self.out / "assets" / "help").glob("*")) if (self.out / "assets" / "help").is_dir() else []:
            if image.suffix in {".avif", ".webp"} and served(image) > BUDGETS["help_picture"]:
                self.fail("size", f"{image.relative_to(self.out)}: {served(image)} bytes, over {BUDGETS['help_picture']}")

    def pictures(self, page):
        """(file, eager) for each picture of a page: its first listed format at its largest width."""
        result, sources = [], []
        for tag, attrs, _ in page.elements:
            if tag == "source" and attrs.get("srcset"):
                sources.append(attrs["srcset"])
            elif tag == "img":
                candidates = sources[:1] or [attrs.get("srcset") or attrs.get("src", "")]
                widest = None
                for part in re.split(r",\s*", candidates[0]):
                    url, _, width = part.strip().partition(" ")
                    width = int(width.rstrip("w") or 0) if width.rstrip("w").isdigit() else 0
                    if widest is None or width > widest[0]:
                        widest = (width, url)
                target = self.resolve(widest[1]) if widest and self.same_site(widest[1]) else None
                if target:
                    result.append((target, attrs.get("loading") != "lazy"))
                sources = []
        return result

    def lazy(self, page, file):
        for tag, attrs, _ in page.elements:
            if tag == "img" and attrs.get("loading") == "lazy" and file.name in attrs.get("src", "") + attrs.get("srcset", ""):
                return True
        return False

    # -- manual ---------------------------------------------------------------------------

    def is_topic(self, address):
        return self.document is not None and address.startswith(HELP) and address[len(HELP):-1] in self.topic_ids()

    def topic_ids(self):
        return [t["id"] for t in self.document["topics"]] if self.document else []

    def manual(self):
        """The manual's pages (docs/design/manual-1.1.md, section 10 and 20.6)."""
        if self.manual_errors or self.document is None:
            for error in self.manual_errors or ["no en-US document"]:
                self.fail("manual", f"manual/: {error}")
            return
        sm = self.site_manual
        labels = json.loads((ROOT / "site/content/help.json").read_text(encoding="utf-8"))["text"]
        topics = {t["id"]: t for t in self.document["topics"]}
        places = self.context.settings_places
        help_pages = {a: p for a, p in self.pages.items() if a.startswith(HELP)}
        for address in self.help_listed + self.help_unlisted:
            if address not in self.pages:
                self.fail("manual", f"{address} wasn't built")
        self.stray_files(topics)
        descriptions = {}
        for address, (file, page) in self.pages.items():
            heads = {(t, a.get("name") or a.get("property") or a.get("rel")): a for t, a in page.head_order}
            description = heads.get(("meta", "description"), {}).get("content")
            if description:
                if description in descriptions:
                    self.fail("manual", f"{address}: the same meta description as {descriptions[description]}")
                descriptions[description] = address
        for address, (file, page) in help_pages.items():
            heads = {(t, a.get("name") or a.get("property") or a.get("rel")): a for t, a in page.head_order}
            title = page.title.strip()
            if len(title) > HELP_TITLE_MAX:
                self.fail("manual", f"{address}: the title has {len(title)} characters; at most {HELP_TITLE_MAX} under {HELP}")
            description = heads.get(("meta", "description"), {}).get("content", "")
            if not DESCRIPTION_RANGE[0] <= len(description) <= DESCRIPTION_RANGE[1]:
                self.fail("manual", f"{address}: the meta description has {len(description)} characters; "
                                    f"{DESCRIPTION_RANGE[0]} to {DESCRIPTION_RANGE[1]}")
            self.heading_outline(address, page)
            twice = sorted(i for i, n in page.id_counts.items() if n > 1)
            if twice:
                self.fail("manual", f"{address}: ids used more than once: {', '.join(twice)}")
            for tag, attrs, line in page.elements:
                if tag == "img" and not (attrs.get("width") and attrs.get("height") and attrs.get("alt", "").strip()):
                    self.fail("manual", f"{address} line {line}: an image without width, height and alternative text")
            navs = [a.get("aria-label") for t, a, _ in page.elements if t == "nav"]
            if address == HELP:
                if labels["topicsLabel"]["md"] not in navs:
                    self.fail("manual", f"{HELP}: the topics are not in <nav aria-label=\"{labels['topicsLabel']['md']}\">")
            elif labels["breadcrumbLabel"]["md"] not in navs:
                self.fail("manual", f"{address}: no <nav aria-label=\"{labels['breadcrumbLabel']['md']}\"> with the breadcrumbs")
            robots = heads.get(("meta", "robots"), {}).get("content")
            wanted = {f"{HELP}all/": "noindex, follow"}.get(address)
            if address in [sm.topic_path(old) for old in self.context.removed]:
                wanted = "noindex"
            if robots != wanted:
                self.fail("manual", f"{address}: robots is {robots!r}, not {wanted!r}")
            self.structured_data(address, page, topics.get(address[len(HELP):-1]))
        for topic_id, topic in topics.items():
            address = sm.topic_path(topic_id)
            if address not in self.pages:
                continue
            file, page = self.pages[address]
            self.topic_page(address, file, page, topic, places)
        for old, new in self.context.removed.items():
            address = sm.topic_path(old)
            if address in self.pages:
                hrefs = [a.get("href") for t, a, _ in self.pages[address][1].elements if t == "a"]
                if sm.topic_path(new) not in hrefs:
                    self.fail("manual", f"{address}: the stub of a removed topic doesn't link its replacement {sm.topic_path(new)}")
        self.home_list(topics)
        self.a_to_z(topics, places, labels)
        self.all_page(topics, places)
        self.links_in(topics)
        self.depth()
        self.index_json(topics)
        self.markdown(topics, places)
        self.llms(topics)

    def stray_files(self, topics):
        """Nothing under help/ but the topics, the stubs of removed topics, a-z and all (MT review, 12)."""
        folder = self.out / "help"
        if not folder.is_dir():
            self.fail("manual", "no help/ folder")
            return
        allowed = set(topics) | set(self.context.removed) | set(self.site_manual.FIXED_FOLDERS)
        for item in sorted(folder.iterdir()):
            if item.is_dir():
                if item.name not in allowed:
                    self.fail("manual", f"help/{item.name}/ is a stray folder: no topic, removed topic, a-z or all")
                    continue
                files = {"index.html", "index.md"} if item.name in topics else {"index.html"}
                for inner in sorted(item.rglob("*")):
                    if inner.relative_to(item).as_posix() not in files:
                        self.fail("manual", f"help/{item.name}/{inner.relative_to(item).as_posix()} is a stray file")
            elif item.name not in {"index.html", "index.json"}:
                self.fail("manual", f"help/{item.name} is a stray file")

    def heading_outline(self, address, page):
        previous = 0
        for level, text, _ in page.headings:
            if not text.strip():
                self.fail("manual", f"{address}: an empty h{level}")
            if previous and level > previous + 1 or not previous and level != 1:
                self.fail("manual", f"{address}: h{level} after h{previous or 'nothing'}: a heading level is skipped")
            previous = level

    def topic_page(self, address, file, page, topic, places):
        sm = self.site_manual
        h1 = [text for level, text, _ in page.headings if level == 1]
        if h1 != [topic["title"]]:
            self.fail("manual", f"{address}: the h1 is {h1}, not the topic's title {topic['title']!r}")
        heads = {(t, a.get("name") or a.get("property") or a.get("rel")): a for t, a in page.head_order}
        if heads.get(("meta", "description"), {}).get("content") != topic["summary"]:
            self.fail("manual", f"{address}: the meta description is not the topic's summary")
        if heads.get(("meta", "og:type"), {}).get("content") != "article":
            self.fail("manual", f"{address}: og:type is not article")
        found = re.search(r'<meta name="manual-hash" content="([0-9a-f]{64})">', file.read_text(encoding="utf-8"))
        if not found or found.group(1) != topic["hash"]:
            self.fail("manual", f"{address}: no <meta name=\"manual-hash\"> with the topic's hash")
        if heads.get(("link", "alternate"), {}).get("href") != sm.markdown_path(topic["id"]):
            self.fail("manual", f"{address}: no <link rel=alternate type=text/markdown> to {sm.markdown_path(topic['id'])}")
        # The page's text is the topic's text (MT review, 12), not only its hash.
        expected = sm.normalize(sm.site_text(self.tool, topic, places))
        actual = sm.normalize(page.topic_text or "")
        if actual != expected:
            at = next((i for i, (a, b) in enumerate(zip(actual, expected)) if a != b), min(len(actual), len(expected)))
            self.fail("manual", f"{address}: the page's text is not the topic's text, from …{actual[max(0, at - 30):at + 30]!r} "
                                f"(the topic has …{expected[max(0, at - 30):at + 30]!r})")
        topics = {t["id"]: t for t in self.document["topics"]}
        related = [(sm.topic_path(r), topics[r]["title"], topics[r]["summary"]) for r in topic["related"] if r in topics]
        html_text = file.read_text(encoding="utf-8")
        section = re.search(r'<h2 id="related">.*?</ul>', html_text, re.S)
        if list_items(section.group(0) if section else "") != related:
            self.fail("manual", f"{address}: the Related list is not the topic's related topics, each with its title and summary")
        if topic["kind"] == "task" and not page.steps:
            self.fail("manual", f"{address}: a task topic with no <ol class=\"steps\">")

    def structured_data(self, address, page, topic):
        graphs = []
        for attrs, content in page.scripts:
            if attrs.get("type") == "application/ld+json":
                try:
                    graphs.append(json.loads(content))
                except json.JSONDecodeError:
                    return  # the search group says so
        if len(graphs) != 1:
            self.fail("manual", f"{address}: {len(graphs)} JSON-LD blocks; one is needed")
            return
        graph = graphs[0].get("@graph", [graphs[0]])
        top = [item.get("@type") for item in graph if isinstance(item, dict)]
        wanted = ["BreadcrumbList"] + ([{"task": "HowTo"}.get(topic["kind"], "TechArticle")] if topic else [])
        if top != wanted:
            self.fail("manual", f"{address}: structured data {top}; this page has {wanted}")

        def walk(node, depth):
            if isinstance(node, dict):
                kind = node.get("@type")
                if kind and (depth == 0 and kind not in HELP_TYPES or depth > 0 and kind not in HELP_INNER_TYPES):
                    self.fail("manual", f"{address}: the structured data type {kind} is not allowed under {HELP}")
                for key, value in node.items():
                    if key in ("url", "item", "image") and isinstance(value, str):
                        self.address_exists(address, value)
                    walk(value, depth + 1)
            elif isinstance(node, list):
                for value in node:
                    walk(value, depth)

        for item in graph:
            walk(item, 0)
        article = next((item for item in graph if isinstance(item, dict) and item.get("@type") in ("HowTo", "TechArticle")), None)
        if article and topic:
            name = article.get("name") if article["@type"] == "HowTo" else article.get("headline")
            if name != topic["title"] or article.get("description") != topic["summary"]:
                self.fail("manual", f"{address}: the structured data's name or headline and description are not the topic's title and summary")
        crumbs = next((item for item in graph if isinstance(item, dict) and item.get("@type") == "BreadcrumbList"), {})
        names = [entry.get("name") for entry in crumbs.get("itemListElement", [])]
        positions = [entry.get("position") for entry in crumbs.get("itemListElement", [])]
        text = self.pages[address][0].read_text(encoding="utf-8")
        visible = re.search(r'<nav aria-label="[^"]*"><ol class="crumbs">(.*?)</ol></nav>', text, re.S)
        shown = [html.unescape(re.sub(r"<[^>]+>", "", li)) for li in re.findall(r"<li[^>]*>(.*?)</li>", visible.group(1))] if visible else \
            [h for level, h, _ in page.headings if level == 1]
        if names != [self.site_manual.APP_NAME] + shown or positions != list(range(1, len(names) + 1)) or len(names) < 2:
            self.fail("manual", f"{address}: the breadcrumb data {names} is not the site's name, then the page's breadcrumbs {shown}")
        howto = next((item for item in graph if isinstance(item, dict) and item.get("@type") == "HowTo"), None)
        if howto and topic:
            steps = []
            for entry in howto.get("step", []):
                steps += entry.get("itemListElement", []) if entry.get("@type") == "HowToSection" else [entry]
            texts = [self.site_manual.normalize(step.get("text", "")) for step in steps]
            if texts != [self.site_manual.normalize(text) for text in page.steps]:
                self.fail("manual", f"{address}: the HowTo steps are not the page's steps, word for word")
            pictured = ["<img" in step for step in self.step_html(address)]
            if [bool(step.get("image")) for step in steps] != pictured:
                self.fail("manual", f"{address}: a HowTo step has an image exactly when the page's step has a picture")

    def step_html(self, address):
        text = self.pages[address][0].read_text(encoding="utf-8")
        return [m.group(1) for block in re.findall(r'<ol class="steps">(.*?)</ol>', text, re.S)
                for m in re.finditer(r"<li>(.*?)</li>", block, re.S)]

    def address_exists(self, where, url):
        base = f"https://{self.domain}"
        if not url.startswith(base + "/"):
            self.fail("manual", f"{where}: the structured data names {url}, which is not on this site")
            return
        parsed = urllib.parse.urlparse(url[len(base):])
        target = self.resolve(parsed.path)
        if target is None:
            self.fail("manual", f"{where}: the structured data names {url}, which wasn't built")
        elif parsed.fragment:
            page = self.pages.get(self.address(target))
            if not page or parsed.fragment not in page[1].ids:
                self.fail("manual", f"{where}: the structured data names {url}, an anchor that isn't there")

    def home_list(self, topics):
        """/help/'s topics nav: every topic, group by group, each as its title and summary."""
        if HELP not in self.pages:
            return
        text = self.pages[HELP][0].read_text(encoding="utf-8")
        nav = re.search(r'<nav aria-label="Help topics">(.*?)</nav>', text, re.S)
        expected = [(self.site_manual.topic_path(t), topics[t]["title"], topics[t]["summary"])
                    for group in self.document["groups"] for t in group["topics"]]
        if list_items(nav.group(1) if nav else "") != expected:
            self.fail("manual", f"{HELP}: the topics nav doesn't list every topic in group order, each with its title and summary")

    def a_to_z(self, topics, places, labels):
        """/help/a-z/ lists every A to Z entry, in order (digits and symbols last), with its address and place."""
        address = f"{HELP}a-z/"
        if address not in self.pages:
            return
        sm = self.site_manual
        see = labels["azSee"]["md"]
        expected = []
        for entry in sorted(self.document["index"], key=lambda e: sm.letter_of(e["entry"]) == "#"):
            topic = topics[entry["topic"]]
            if entry.get("see"):
                place = see.replace("{title}", topic["title"])
            else:
                words = sm.setting_words(entry.get("id", ""), places) if entry.get("id", "").startswith("settings.") else None
                place = words or topic["title"]
            expected.append((sm.topic_path(entry["topic"], entry.get("anchor")), entry["entry"], place))
        if list_items(self.pages[address][0].read_text(encoding="utf-8")) != expected:
            self.fail("manual", f"{address}: the entries are not the manual's A to Z, in order, each with its address and place")

    def all_page(self, topics, places):
        """/help/all/ holds every group and every topic, in order: titles, summaries and text."""
        address = f"{HELP}all/"
        if address not in self.pages:
            return
        sm = self.site_manual
        parts = []
        for group in self.document["groups"]:
            parts.append(group["title"])
            for topic_id in group["topics"]:
                topic = topics[topic_id]
                parts += [topic["title"], topic["summary"], sm.site_text(self.tool, topic, places), topic["title"]]
        if sm.normalize(self.pages[address][1].topic_text or "") != sm.normalize("\n".join(parts)):
            self.fail("manual", f"{address}: its text is not every group and topic of the manual, in order")

    def links_in(self, topics):
        """Every topic page has links in from at least two other topic pages (design, 10.2)."""
        sources = collections.defaultdict(set)
        for topic_id in topics:
            address = self.site_manual.topic_path(topic_id)
            if address not in self.pages:
                continue
            for tag, attrs, _ in self.pages[address][1].elements:
                if tag == "a":
                    path = urllib.parse.urlparse(attrs.get("href", "")).path
                    target = path[len(HELP):-1] if path.startswith(HELP) and path.endswith("/") else None
                    if target in topics and target != topic_id:
                        sources[target].add(topic_id)
        for topic_id in topics:
            if len(sources[topic_id]) < 2:
                self.fail("manual", f"{self.site_manual.topic_path(topic_id)}: linked from {len(sources[topic_id])} other topic "
                                    "page(s); at least two are needed (a Related topic or a link in the text)")

    def depth(self):
        """No page of the sitemap under /help/ is more than two links from /help/."""
        seen, frontier = {HELP: 0}, [HELP]
        while frontier:
            address = frontier.pop(0)
            if seen[address] >= 2 or address not in self.pages:
                continue
            for tag, attrs, _ in self.pages[address][1].elements:
                if tag == "a":
                    path = urllib.parse.urlparse(attrs.get("href", "")).path
                    if path.startswith(HELP) and path in self.pages and path not in seen:
                        seen[path] = seen[address] + 1
                        frontier.append(path)
        for address in self.help_listed:
            if address not in seen:
                self.fail("manual", f"{address} is more than two links from {HELP}")

    def index_json(self, topics):
        path = self.out / "help/index.json"
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as error:
            self.fail("manual", f"help/index.json doesn't parse ({error})")
            return
        listed = [entry.get("id") for entry in data.get("topics", [])]
        if listed != list(topics):
            self.fail("manual", "help/index.json doesn't list exactly the built topics, in order")
        for entry in data.get("topics", []):
            topic = topics.get(entry.get("id"))
            if not topic:
                continue
            base = f"https://{self.domain}"
            for key, wanted in (("url", self.site_manual.topic_path(topic["id"])), ("markdown", self.site_manual.markdown_path(topic["id"]))):
                if entry.get(key) != base + wanted or self.resolve(wanted) is None:
                    self.fail("manual", f"help/index.json: {topic['id']}'s {key} is not {base + wanted}, a file that was built")
            for key in ("title", "summary", "kind", "group", "hash", "keywords"):
                if entry.get(key) != topic[key]:
                    self.fail("manual", f"help/index.json: {topic['id']}'s {key} is not the topic's")
            group_title = next((g["title"] for g in self.document["groups"] if g["id"] == topic["group"]), None)
            if entry.get("groupTitle") != group_title:
                self.fail("manual", f"help/index.json: {topic['id']}'s groupTitle is not its group's title")

    def markdown(self, topics, places):
        sm = self.site_manual
        for topic_id, topic in topics.items():
            path = self.out / sm.markdown_path(topic_id).lstrip("/")
            if not path.exists():
                self.fail("manual", f"no {sm.markdown_path(topic_id)}")
                continue
            text = path.read_text(encoding="utf-8")
            match = re.match(r"---\n(.*?)\n---\n", text, re.S)
            front = dict(line.split(": ", 1) for line in match.group(1).split("\n")) if match else {}
            if front.get("hash") != topic["hash"]:
                self.fail("manual", f"{sm.markdown_path(topic_id)}: its hash is not the topic's")
                continue
            body = text[match.end():].strip().split("\n\n", 2)
            if len(body) < 2 or body[0] != f"# {sm.md_escape(topic['title'])}" or unescape(body[1]) != topic["summary"]:
                self.fail("manual", f"{sm.markdown_path(topic_id)}: doesn't start with the topic's title and summary")
                continue
            expected = sm.normalize(sm.site_text(self.tool, topic, places))
            if sm.normalize(markdown_text(body[2] if len(body) > 2 else "")) != expected:
                self.fail("manual", f"{sm.markdown_path(topic_id)}: its text is not the topic's text")

    def llms(self, topics):
        """/llms.txt lists every sitemap page with its own title and description, and nothing else
        except, under "Help", /help/index.json, /llms-full.txt and each topic's Markdown address
        (manual design, 20.6). /llms-full.txt holds every topic once."""
        path = self.out / "llms.txt"
        if not path.exists():
            self.fail("manual", "no /llms.txt")
            return
        base = f"https://{self.domain}"
        sections = collections.defaultdict(list)
        section = None
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.startswith("## "):
                section = line[3:]
            match = re.match(r"^- \[(.+?)\]\((\S+?)\)(?:: (.*))?$", line)
            if match:
                sections[section].append((match.group(1).replace("\\[", "[").replace("\\]", "]"), match.group(2), match.group(3) or ""))
        labels = json.loads((ROOT / "site/content/help.json").read_text(encoding="utf-8"))["text"]
        help_heading = labels["llmsHelp"]["md"]
        # The data file of /file-data/ has a heading of its own, with that one line.
        file_data = load_helper("site_file_data")
        data_heading = json.loads((ROOT / file_data.CONTENT).read_text(encoding="utf-8"))["llmsHeading"]["md"]
        if [url for _, url, _ in sections.get(data_heading, [])] != [base + file_data.DATA]:
            self.fail("manual", f"llms.txt: under \"{data_heading}\" it lists exactly {file_data.DATA}")
        built = self.out / file_data.DATA.lstrip("/")
        if not built.is_file() or built.read_bytes() != (ROOT / file_data.SOURCE).read_bytes():
            self.fail("manual", f"{file_data.DATA} is not {file_data.SOURCE}, the list the code's tests check")
        listed_pages = []
        for name, items in sections.items():
            for title, url, description in items:
                if not url.startswith(base + "/") or self.resolve(urllib.parse.urlparse(url[len(base):]).path) is None:
                    self.fail("manual", f"llms.txt: {url} is not a file of this site")
                    continue
                path_part = urllib.parse.urlparse(url[len(base):]).path
                if name in (help_heading, data_heading):
                    continue
                listed_pages.append(path_part)
                page = self.pages.get(path_part)
                heads = {(t, a.get("name")): a for t, a in page[1].head_order} if page else {}
                if not page or title != page[1].title.strip() or description != heads.get(("meta", "description"), {}).get("content"):
                    self.fail("manual", f"llms.txt: {url} isn't listed with its page's own title and description")
        if sorted(listed_pages) != sorted(self.overview):
            self.fail("manual", "llms.txt doesn't list exactly the sitemap's pages (without the API's declarations)")
        allowed = {f"{base}{HELP}index.json", f"{base}/llms-full.txt"} | {base + self.site_manual.markdown_path(t) for t in topics}
        help_urls = [url for _, url, _ in sections.get(help_heading, [])]
        if sorted(help_urls) != sorted(allowed):
            self.fail("manual", f"llms.txt: under \"{help_heading}\" it lists exactly /help/index.json, /llms-full.txt "
                                "and each topic's Markdown address")
        full = self.out / "llms-full.txt"
        text = full.read_text(encoding="utf-8") if full.exists() else ""
        joined = "\n".join((self.out / self.site_manual.markdown_path(t).lstrip("/")).read_text(encoding="utf-8")
                            for t in topics if (self.out / self.site_manual.markdown_path(t).lstrip("/")).exists())
        if text != joined:
            self.fail("manual", "llms-full.txt is not the topics' Markdown files joined, in order")
        for topic_id, topic in topics.items():
            if text.count(f"hash: {topic['hash']}\n") != 1:
                self.fail("manual", f"llms-full.txt doesn't hold {topic_id} exactly once")
        if text.count("\nhash: ") + text.startswith("hash: ") != len(topics):
            self.fail("manual", "llms-full.txt holds a topic that isn't built")

    # -- developers (decision 197) ----------------------------------------------------------

    def developers(self):
        """The API reference's and the guides' pages hold their committed files' text, and no more pages."""
        api = self.site_api
        expected = {api.type_path(module, name): api.type_text(entry)
                    for module, types in self.api_modules.items() for name, entry in types.items()}
        for guide in self.api_guides:
            expected[api.guide_path(guide)] = api.guide_text((ROOT / guide["source"]).read_text(encoding="utf-8"))
        for address, text in expected.items():
            if address in self.pages:
                self.same_text(address, api.squeeze(self.pages[address][1].topic_text or ""), text)
        known = set(self.api_overview + self.api_declarations)
        for address, (_, page) in self.pages.items():
            if not address.startswith("/developers/"):
                continue
            if address not in known:
                self.fail("developers", f"{address} is a stray page: no module, stable declaration or guide")
            twice = sorted(i for i, n in page.id_counts.items() if n > 1)
            if twice:
                self.fail("developers", f"{address}: ids used more than once: {', '.join(twice)}")
        for module, types in self.api_modules.items():
            address = api.module_path(module)
            listed = [a.get("href") for t, a, _ in self.pages[address][1].elements if t == "a"] if address in self.pages else []
            missing = [name for name in types if api.type_path(module, name) not in listed]
            if missing:
                self.fail("developers", f"{address} doesn't list {', '.join(missing[:5])}")

    def same_text(self, address, actual, expected):
        if actual != expected:
            at = next((i for i, (a, b) in enumerate(zip(actual, expected)) if a != b), min(len(actual), len(expected)))
            self.fail("developers", f"{address}: the page's text is not its source's, from …{actual[max(0, at - 30):at + 30]!r} "
                                    f"(the source has …{expected[max(0, at - 30):at + 30]!r})")

    # -- home (docs/design/marketing-1.1.md, 7.5) -------------------------------------------

    def home(self):
        """The added checks of the marketing design's 7.5, on every page outside /help/ (whose
        pages have the manual's own rules), and the No AI scope rule on every page (plan 3.73)."""
        version = re.search(r"^MARKETING_VERSION = (\S+)$", (ROOT / "Config/Base.xcconfig").read_text(), re.M).group(1)
        descriptions = {}
        for address, (file, page) in self.pages.items():
            if address == "/404.html":
                continue
            heads = {}
            for tag, attrs in page.head_order:
                if tag == "meta":
                    heads[attrs.get("name") or attrs.get("property")] = attrs.get("content", "")
            title, description = page.title.strip(), heads.get("description", "")
            if heads.get("og:title") != title or heads.get("og:description") != description:
                self.fail("home", f"{address}: og:title and og:description must equal the page's title and description")
            if address.startswith(HELP):
                continue
            if len(title) > TITLE_MAX:
                self.fail("home", f"{address}: the title has {len(title)} characters; at most {TITLE_MAX}")
            if not DESCRIPTION_RANGE[0] <= len(description) <= DESCRIPTION_RANGE[1]:
                self.fail("home", f"{address}: the meta description has {len(description)} characters; 70 to 160")
            if description in descriptions:
                self.fail("home", f"{address}: the same meta description as {descriptions[description]}")
            descriptions.setdefault(description, address)
            self.outline(address, page)
            self.images(address, page)
            for line in page.split_flex:
                self.fail("home", f"{address} line {line}: text and an inline element in one flex box split into columns")
            badges = sum(1 for tag, attrs, _ in page.elements
                         if tag == "img" and pathlib.Path(self.config.get("badge", "x")).stem in attrs.get("src", ""))
            if badges > 1:
                self.fail("home", f"{address}: {badges} App Store badges; at most one on a page")
        for social in (self.out / "assets").glob("social.*.png"):
            data = social.read_bytes()
            if data[12:16] != b"IHDR" or (int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")) != (1200, 630):
                self.fail("home", f"{social.name}: the social image must be 1200 x 630")
        home = self.pages.get("/")
        if home:
            self.home_page(home[0], home[1], version)
        for address, (file, page) in self.pages.items():
            for problem in unscoped_no_ai(" ".join(" ".join(page.text).split())):
                self.fail("home", f"{address}: {problem}")
        repository_llms = (ROOT / "llms.txt").read_text(encoding="utf-8") if (ROOT / "llms.txt").exists() else ""
        if f"https://{self.domain}" not in repository_llms:
            self.fail("home", f"llms.txt (the repository's) doesn't hold the site's address https://{self.domain}")

    def outline(self, address, page):
        """No heading level is skipped; every <section> is named by aria-labelledby, which resolves
        to a heading on the page."""
        previous = 0
        for level, text, _ in page.headings_in_order:
            if previous and level > previous + 1:
                self.fail("home", f"{address}: h{level} after h{previous}: a heading level is skipped")
            previous = level
        heading_ids = {heading_id for _, _, heading_id in page.headings_in_order if heading_id}
        for tag, attrs, line in page.elements:
            if tag == "section" and attrs.get("aria-labelledby") not in heading_ids:
                self.fail("home", f"{address} line {line}: a section not named by a heading (aria-labelledby)")

    def images(self, address, page):
        """Every img has alternative text, width and height; every picture has WebP and PNG sources
        and sizes (no AVIF: the owner's decision of 2026-11-29); at most one picture is eager, and it
        has fetchpriority="high"."""
        in_picture, sources, eager, pictures = False, [], 0, 0
        for tag, attrs, line in page.elements:
            if tag == "picture":
                in_picture, sources = True, []
                pictures += 1
            elif tag == "source" and in_picture:
                sources.append(attrs)
            elif tag == "img":
                if not attrs.get("alt", "").strip() or not attrs.get("width") or not attrs.get("height"):
                    self.fail("home", f"{address} line {line}: an image without alternative text, width and height")
                if in_picture:
                    types = {s.get("type") for s in sources}
                    if "image/webp" not in types or not attrs.get("src", "").endswith(".png") \
                            or not all(s.get("sizes") for s in sources) or not attrs.get("sizes"):
                        self.fail("home", f"{address} line {line}: a picture needs a WebP source, a PNG image and sizes")
                    if attrs.get("loading") != "lazy":
                        eager += 1
                        if attrs.get("fetchpriority") != "high":
                            self.fail("home", f"{address} line {line}: the eager picture needs fetchpriority=\"high\"")
                in_picture = False
        if pictures and eager != 1:
            self.fail("home", f"{address}: {eager} eager pictures; exactly one, the first")

    def home_page(self, file, page, version):
        """The landing page: its statements are the description's bullets, its sections are there
        for the description's groups, its figure captions are the store's, and its structured data
        names only true fields."""
        text = (ROOT / "store/metadata/en-US/description.txt").read_text(encoding="utf-8")
        bullets = {line[2:].strip() for line in text.splitlines() if line.startswith("• ")}
        for item in page.statements:
            if " ".join(item.split()) not in bullets:
                self.fail("home", f"/: the statement {item[:60]!r} isn't a bullet of description.txt")
        content = json.loads((ROOT / "site/content/home.json").read_text(encoding="utf-8"))
        headings = [block.splitlines()[0].strip() for block in re.split(r"\n\s*\n", text.strip())[1:-1]]
        for heading in headings:
            entry = content["groups"].get(heading)
            if not entry:
                self.fail("home", f"/: the description group {heading!r} has no section entry in site/content/home.json")
            elif entry.get("id") not in page.ids:
                self.fail("home", f"/: no section #{entry.get('id')} for the description group {heading!r}")
        for part in content.get("tagline", []):
            if not re.fullmatch(r"\*\*[^*]+\? Nope\.\*\* \S.*", part["md"]) or part.get("claims") in (None, [], ["none"]):
                self.fail("home", f"/: the tagline part {part['md']!r} isn't followed by a sentence with claim ids")
        captions_file = ROOT / "store/screenshots/captions/en-US.json"
        captions = set(re.findall(r'"((?:[^"\\]|\\.)*)"', captions_file.read_text(encoding="utf-8"))) if captions_file.exists() else set()
        store_set = {p.name for p in (ROOT / "store/screenshots").rglob("*.png")}
        manifest_file = ROOT / "site/assets/home/manifest.json"
        manifest = json.loads(manifest_file.read_text()).get("figures", {}) if manifest_file.exists() else {}
        sources = {pathlib.Path(e["source"]).name for e in manifest.values()}
        for caption in page.figcaptions:
            if caption not in captions:
                self.fail("home", f"/: the figure caption {caption!r} isn't a caption of store/screenshots/captions/en-US.json")
        if page.figcaptions and not sources <= store_set:
            self.fail("home", "/: a picture isn't made from a file of the store set (site/assets/home/manifest.json)")
        for attrs, data in page.scripts:
            if attrs.get("type") != "application/ld+json":
                continue
            try:
                graph = json.loads(data).get("@graph", [])
            except json.JSONDecodeError:
                continue
            for node in graph:
                if node.get("@type") != "MobileApplication":
                    continue
                if node.get("softwareVersion") != version:
                    self.fail("home", f"/: the structured data's softwareVersion isn't the app's version ({version})")
                if "featureList" in node:
                    self.fail("home", "/: the structured data holds a featureList")
                images = {attrs_.get("src") for tag, attrs_, _ in page.elements if tag == "img"}
                for shot in node.get("screenshot", []):
                    path = urllib.parse.urlparse(shot.get("url", "")).path
                    if path not in images or shot.get("caption") not in page.figcaptions:
                        self.fail("home", f"/: the structured data's screenshot {path} isn't a picture on the page with its caption")


    def run(self):
        if not self.pages:
            self.fail("links", f"no pages in {self.out}")
        for group in (self.promises, self.links, self.search, self.truth, self.size, self.manual, self.developers, self.home):
            group()
        return self.failures


# "No AI" as a claim: "No AI" alone or "No AI image processing" ("no AI enhancement" in string 328
# names a feature the app lacks, not the claim).
NO_AI = re.compile(r"\bno AI(?= image processing\b|\s*[.,:;!?)]|\s*$)", re.I)


def unscoped_no_ai(text):
    """Each "No AI" that is not scoped (plan 3.73): it must be "adds no AI…" ("the app adds"), or be
    followed in its sentence by "in your RAW photos", or be a heading followed at once by the
    sentence "… adds no AI image processing". Shared with scripts/check-store.sh's rule."""
    problems = []
    for match in NO_AI.finditer(text):
        before, after = text[max(0, match.start() - 5):match.start()], text[match.end():]
        sentence = re.split(r"(?<=[.!?])\s", after, maxsplit=1)[0]
        if before.lower().endswith("adds ") or "in your RAW photos" in sentence or "adds no AI image processing" in after[:120]:
            continue
        problems.append(f"\"No AI\" without its scope (\"in your RAW photos\" or \"the app adds\"): …{text[match.start():match.start() + 60]!r}")
    return problems


def list_items(text):
    """(address, link text, line) of each <li><a href=…>…</a><span>…</span></li> in a piece of HTML."""
    return [(html.unescape(href), html.unescape(re.sub(r"<[^>]+>", "", name)), html.unescape(re.sub(r"<[^>]+>", "", line)))
            for href, name, line in re.findall(r'<li[^>]*><a href="([^"]*)"[^>]*>((?:(?!</a>).)*)</a><span>((?:(?!</span>).)*)</span></li>', text, re.S)]


def unescape(text):
    return re.sub(r"\\(.)", r"\1", text)


def markdown_text(text):
    """The plain text of a topic's Markdown body, for comparing with the topic's text: headings,
    list and quote marks, bold and link syntax removed, picture lines dropped (the caption on the
    next line is the text), and backslash escapes undone."""
    lines = []
    for line in text.split("\n"):
        line = line.strip()
        if re.match(r"^!\[.*\]\(\S+\)$", line):
            continue
        line = re.sub(r"^(## |\d+\. |- |> )", "", line)
        line = re.sub(r"(?<!\\)\[((?:[^\]\\]|\\.)*)\]\(\S+?\)", r"\1", line)
        line = re.sub(r"(?<!\\)\*\*", "", line)
        lines.append(unescape(line))
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out", nargs="?", default=str(ROOT / "_site"))
    parser.add_argument("--preview", action="store_true", help="allow a --preview build (local use only)")
    args = parser.parse_args()
    out = pathlib.Path(args.out)
    if not out.is_dir():
        print(f"site: no built site at {out}; run scripts/build-site.py first", file=sys.stderr)
        return 1
    failures = Checks(out, args.preview).run()
    for failure in failures:
        print(failure, file=sys.stderr)
    if failures:
        print(f"site checks failed: {len(failures)} problem(s)", file=sys.stderr)
        return 1
    print("site checks passed (promises, links, search, truth, size, manual, developers, home)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
