"""The manual's pages on the site, /help/ (docs/design/manual-1.1.md, section 10). Standard library only.

scripts/build-site.py calls `build(site, out, ...)`; scripts/site_checks.py reads the same parse
through `load()` and the text rules below, so the pages, the checks and the app's file all come
from one call of `manual_tool.load_manual` (manual/FORMAT.md, "For the site").

What is written, for each topic of the app's file (the topics in the output; a topic behind a
pending gate or with no file yet has no page, and appears as soon as manual_tool puts it in the
output):
- /help/<id>/index.html: the topic, with its text hash in <meta name="manual-hash">;
- /help/<id>/index.md: the topic as plain Markdown, with the same hash;
and once: /help/ (every group with every topic), /help/a-z/ (the A to Z), /help/all/ (every
topic on one page, noindex), a stub page at the address of each removed topic (noindex),
/help/index.json, /llms.txt and /llms-full.txt.

Pictures: a figure is in the app's file only once group MP has captured it (manual_tool leaves an
uncaptured picture out), so until then a step simply has no picture, on the site as in the app.
Once a figure is in the file, its site images must exist in site/assets/help/ (written by
`node site/tools/render-images.mjs --manual` from manual/shots/), made from the capture the app's
copy was made from; otherwise the build stops. A page never points at an image that isn't there.
"""
import hashlib
import html
import importlib.util
import json
import pathlib
import re

LANGUAGE = "en-US"
HELP = "/help/"
TITLE_SUFFIX = " · Photivra Nope Camera Help"
APP_NAME = "Photivra Nope Camera"
# The folders under /help/ that are not topics.
FIXED_FOLDERS = ("a-z", "all")
# Ids a topic page has of its own (the layout's main, the Related heading), which no heading's
# anchor may take.
RESERVED_IDS = {"main", "related"}
# The site's images of the manual's pictures, and the record of what they were made from.
IMAGES = "site/assets/help"
IMAGES_MANIFEST = IMAGES + "/manifest.json"
# The image formats, best first; a picture's <img> is the last one (the PNG fallback). WebP and
# PNG only: the owner decided on 2026-11-29 that the site has no AVIF.
IMAGE_TYPES = (("webp", "image/webp"), ("png", "image/png"))
# The `sizes` of a picture: the column's width on a phone (the page's side margins are 1rem),
# at most the picture's natural width (design, 20.5, rule 3).
SIZES = "(max-width: {break_rem}rem) calc(100vw - 2rem), {width}px"


def load_tool(root):
    """scripts/manual_tool.py, by its path: the scripts run with python3 -I, so the folder is not on
    the import path."""
    path = pathlib.Path(root) / "scripts" / "manual_tool.py"
    spec = importlib.util.spec_from_file_location("manual_tool", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def load(root):
    """(tool, document, context, errors) for the source language."""
    tool = load_tool(root)
    documents, report, contexts = tool.load_manual(str(root))
    return tool, documents.get(LANGUAGE), contexts.get(LANGUAGE), list(report.errors)


# ---------------------------------------------------------------------------------------------
# Addresses and words shared with the checks


def topic_path(topic_id, anchor=None):
    return f"{HELP}{topic_id}/" + (f"#{anchor}" if anchor else "")


def markdown_path(topic_id):
    return f"{HELP}{topic_id}/index.md"


def setting_words(setting, places):
    """The words of a settings: link on the site: the path as Settings search shows it
    ("Settings › Camera › Fast Shutter"), from manual/settings.json."""
    entry = places.get(setting)
    if not isinstance(entry, dict):
        return None
    parts = ["Settings"]
    for part in [p.strip() for p in entry["place"].split("›")] + [entry["title"]]:
        if part and part != parts[-1]:
            parts.append(part)
    return " › ".join(parts)


def site_blocks(blocks, places):
    """The blocks with each settings: span's text replaced by its words, as the pages show them."""
    def spans(items):
        out = []
        for span in items:
            if "setting" in span:
                words = setting_words(span["setting"], places)
                span = {**span, "text": words if words is not None else span["text"]}
            out.append(span)
        return out

    result = []
    for block in blocks:
        copy = dict(block)
        if "spans" in copy:
            copy["spans"] = spans(copy["spans"])
        if "items" in copy:
            copy["items"] = [
                {**item, **({"spans": spans(item["spans"])} if "spans" in item else {}),
                 **({"blocks": site_blocks(item["blocks"], places)} if "blocks" in item else {})}
                for item in copy["items"]]
        if "blocks" in copy:
            copy["blocks"] = site_blocks(copy["blocks"], places)
        result.append(copy)
    return result


def normalize(text):
    return " ".join(text.split())


def site_text(tool, topic, places):
    """The topic's text as its page shows it: manual_tool's block_text (manual/FORMAT.md, "Search
    text"), with the words of each settings: link. The checks compare each page with it."""
    return "\n".join(tool.block_text(block) for block in site_blocks(topic["blocks"], places))


def step_sections(tool, topic, places):
    """Each list of steps with the heading above it: [(heading or None, [step text, ...])]."""
    sections, heading = [], None
    for block in site_blocks(topic["blocks"], places):
        if block["type"] == "heading":
            heading = block["text"]
        elif block["type"] == "steps":
            texts = [normalize(tool.block_text({"type": "item", **item})) for item in block["items"]]
            sections.append((heading, texts))
    return sections


def page_paths(document, context):
    """(paths in the sitemap, paths built but not in it) under /help/."""
    listed = [HELP] + [topic_path(t["id"]) for t in document["topics"]] + [f"{HELP}a-z/"]
    unlisted = [f"{HELP}all/"] + [topic_path(old) for old in sorted(context.removed)]
    return listed, unlisted


def entry_id(entry):
    return "entry-" + (re.sub(r"[^a-z0-9]+", "-", entry.lower()).strip("-") or "x")


def letter_of(entry):
    first = entry[:1].upper()
    return first if "A" <= first <= "Z" else "#"


def letter_id(letter):
    return "letter-" + (letter.lower() if letter != "#" else "other")


# ---------------------------------------------------------------------------------------------
# The build


class Help:
    """Everything the help pages are built from."""

    def __init__(self, site, out, base, version, released, texts, common_text, home_description):
        self.site = site  # the build-site module: fill, md, plain, fail, WRAP, DOC
        self.out = out
        self.base = base
        self.version = version
        self.released = released
        self.t = texts
        self.common = common_text
        self.home_description = home_description
        self.tool, self.document, self.context, errors = load(site.ROOT)
        if errors:
            site.fail("manual/ has errors; run scripts/check-manual.sh:\n  " + "\n  ".join(errors))
        if self.document is None:
            site.fail("manual/: no en-US document")
        self.places = self.context.settings_places
        self.topics = self.document["topics"]
        self.by_id = {t["id"]: t for t in self.topics}
        self.groups = self.document["groups"]
        self.group_by_id = {g["id"]: g for g in self.groups}
        self.images = self.load_images()

    # -- pictures --------------------------------------------------------------------------

    def load_images(self):
        """The site's images of the figures in the output (site/assets/help/manifest.json)."""
        figures = [b for t in self.topics for b in walk(t["blocks"]) if b["type"] == "figure"]
        if not figures:
            return {}
        path = self.site.ROOT / IMAGES_MANIFEST
        rendered = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
        captured = self.context.manifest.get("shots", {})
        images = {}
        for figure in figures:
            shot = figure["shot"]
            entry = rendered.get("shots", {}).get(shot)
            if not entry:
                self.site.fail(f"{IMAGES_MANIFEST}: no site images for shot:{shot}; run "
                               "`node site/tools/render-images.mjs --manual` in site/ and commit site/assets/help/")
            if entry.get("source") != captured.get(shot, {}).get("png"):
                self.site.fail(f"{IMAGES_MANIFEST}: the site images of shot:{shot} were made from another capture; "
                               "run `node site/tools/render-images.mjs --manual` again")
            variants = {}
            for name, info in entry.get("files", {}).items():
                file = self.site.ROOT / IMAGES / name
                if not file.exists() or hashlib.sha256(file.read_bytes()).hexdigest() != info.get("sha256"):
                    self.site.fail(f"{IMAGES}/{name}: missing, or not the file {IMAGES_MANIFEST} records")
                variants.setdefault(info["type"], []).append((info["width"], self.site.hashed(file, self.out, f"help/{name}")))
            if "png" not in variants:
                self.site.fail(f"{IMAGES_MANIFEST}: shot:{shot} has no PNG fallback")
            images[shot] = {"width": entry["width"], "height": entry["height"],
                            "variants": {k: sorted(v) for k, v in variants.items()}}
        return images

    def picture(self, figure, eager):
        image = self.images[figure["shot"]]
        width, height = image["width"], image["height"]
        sizes = SIZES.format(break_rem=f"{(width + 32) / 16:g}", width=width)
        sources = []
        fallback = None
        for kind, mime in IMAGE_TYPES:
            files = image["variants"].get(kind)
            if not files:
                continue
            srcset = ", ".join(f"{url} {w}w" for w, url in files)
            if kind == "png":
                fallback = (files[-1][1], srcset)
            else:
                sources.append(f'<source type="{mime}" srcset="{srcset}" sizes="{sizes}">')
        loading = 'decoding="async"' if eager else 'loading="lazy" decoding="async"'
        img = (f'<img class="block max-w-full h-auto rounded-small" src="{fallback[0]}" srcset="{fallback[1]}" '
               f'sizes="{sizes}" width="{width}" height="{height}" alt="{esc(figure["alt"])}" {loading}>')
        return (f'<figure class="figure"><picture>{"".join(sources)}{img}</picture>'
                f'<figcaption>{esc(figure["caption"])}</figcaption></figure>')

    def image_url(self, figure):
        """The address of a figure's PNG fallback at its largest width (for structured data and Markdown)."""
        return self.base + self.images[figure["shot"]]["variants"]["png"][-1][1]

    # -- text ------------------------------------------------------------------------------

    def spans_html(self, spans, link):
        parts = []
        for span in spans:
            if "setting" in span:
                words = setting_words(span["setting"], self.places)
                if words is None:
                    self.site.fail(f"manual/settings.json: no words for {span['setting']}")
                text = esc(words)
            else:
                text = esc(span["text"])
            if span.get("strong"):
                text = f"<strong>{text}</strong>"
            if "topic" in span:
                text = f'<a href="{link(span["topic"], span.get("anchor"))}">{text}</a>'
            parts.append(text)
        return "".join(parts)

    def blocks_html(self, blocks, link, level=2, anchor_prefix="", first_step=None):
        """The blocks as HTML, one element per block on its own line (the checks read the text with
        a line break between blocks, as manual_tool's block_text joins them)."""
        out = []
        for block in blocks:
            kind = block["type"]
            if kind == "heading":
                out.append(f'<h{level} id="{anchor_prefix}{block["anchor"]}">{esc(block["text"])}</h{level}>')
            elif kind == "paragraph":
                out.append(f"<p>{self.spans_html(block['spans'], link)}</p>")
            elif kind == "note":
                out.append(f'<p class="note">{self.spans_html(block["spans"], link)}</p>')
            elif kind == "bullets":
                items = "\n".join(f"<li>{self.spans_html(item['spans'], link)}</li>" for item in block["items"])
                out.append(f"<ul>\n{items}\n</ul>")
            elif kind == "steps":
                items = []
                for item in block["items"]:
                    # Only a picture in the page's first step loads eagerly (design, 10.4).
                    eager = first_step is not None and not first_step
                    if first_step is not None:
                        first_step.append(True)
                    items.append("<li>" + "\n".join(self.step_blocks(item["blocks"], link, eager)) + "</li>")
                out.append('<ol class="steps">\n' + "\n".join(items) + "\n</ol>")
            elif kind == "figure":
                out.append(self.picture(block, eager=False))
            else:
                self.site.fail(f"the site doesn't know the block type {kind!r} (manual/FORMAT.md)")
        return out

    def step_blocks(self, blocks, link, eager):
        out = []
        for block in blocks:
            if block["type"] == "figure":
                out.append(self.picture(block, eager=eager))
            else:
                out.extend(self.blocks_html([block], link))
        return out

    # -- pages -----------------------------------------------------------------------------

    def link_page(self, topic_id, anchor=None):
        return topic_path(topic_id, anchor)

    def crumbs(self, items):
        """Visible breadcrumbs: every item but the last is a link; the last is the current page."""
        parts = []
        for index, (name, path) in enumerate(items):
            if index == len(items) - 1:
                parts.append(f'<li aria-current="page">{esc(name)}</li>')
            else:
                parts.append(f'<li><a href="{path}">{esc(name)}</a></li>')
        return (f'<nav aria-label="{self.t["breadcrumbLabel"]}"><ol class="crumbs">'
                + "".join(parts) + "</ol></nav>")

    def breadcrumb_data(self, items):
        """The trail in the data starts at the site's home, so even /help/ has the two items Google's
        breadcrumb rules ask for; the visible breadcrumbs start at Help."""
        trail = [(APP_NAME, "/")] + items
        return {"@type": "BreadcrumbList", "itemListElement": [
            {"@type": "ListItem", "position": n, "name": name, "item": self.base + path}
            for n, (name, path) in enumerate(trail, 1)]}

    def jsonld(self, graph):
        data = json.dumps({"@context": "https://schema.org", "@graph": graph}, ensure_ascii=False,
                          separators=(",", ":")).replace("<", "\\u003c")
        return f'<script type="application/ld+json">{data}</script>'

    def page(self, title, description, main, graph, robots=None, og_type="website", head=""):
        return {"title": title, "description": description, "main": main, "jsonld": self.jsonld(graph),
                "robots": robots, "ogType": og_type, "head": head}

    def version_line(self, key):
        return self.site.md(self.t_raw[key], "site/content/help.json", version=self.version)

    def home(self):
        help_title = self.t["h1"]
        sections = []
        for group in self.groups:
            items = "\n".join(
                f'<li><a href="{topic_path(tid)}">{esc(self.by_id[tid]["title"])}</a>'
                f'<span>{esc(self.by_id[tid]["summary"])}</span></li>' for tid in group["topics"])
            sections.append(f'<section aria-labelledby="{group["id"]}"><h2 id="{group["id"]}">{esc(group["title"])}</h2>'
                            f'<ul class="topics">\n{items}\n</ul></section>')
        start, rest = sections[:1], sections[1:]
        main = self.site.fill("help-home.html", {
            **self.t, "wrap": self.site.WRAP,
            "versionHome": self.version_line("versionHome"),
            "start": "".join(start), "groups": "\n".join(rest),
        })
        items = [(help_title, HELP)]
        return self.page(self.site.plain(self.t_raw["title"]), self.site.plain(self.t_raw["lede"]), main,
                         [self.breadcrumb_data(items)])

    def topic_page(self, topic, previous, following):
        group = self.group_by_id[topic["group"]]
        # A heading's anchor must not take an id the page already uses.
        for block in topic["blocks"]:
            if block["type"] == "heading" and block["anchor"] in RESERVED_IDS:
                self.site.fail(f"manual/en-US/{topic['id']}.md: the anchor #{block['anchor']} is an id the topic page "
                               f"already uses ({', '.join(sorted(RESERVED_IDS))}); choose another")
        crumbs = [(self.t["h1"], HELP), (group["title"], f"{HELP}#{group['id']}"), (topic["title"], topic_path(topic["id"]))]
        body = "\n".join(self.blocks_html(topic["blocks"], self.link_page, first_step=[]))
        where = [setting_words(s, self.places) for s in topic["settings"]]
        where = [w for w in where if w][:3]
        where_html = f'<p>{self.t["where"]} {esc("; ".join(where))}.</p>' if where else ""
        related = [self.by_id[r] for r in topic["related"] if r in self.by_id]
        related_html = ""
        if related:
            items = "\n".join(f'<li><a href="{topic_path(r["id"])}">{esc(r["title"])}</a><span>{esc(r["summary"])}</span></li>'
                              for r in related)
            related_html = f'<h2 id="related">{self.t["related"]}</h2>\n<ul class="topics">\n{items}\n</ul>'
        pager = [f'<li><a href="{HELP}">{self.t["allTopics"]}</a></li>']
        if previous:
            pager.append(f'<li><a href="{topic_path(previous["id"])}" rel="prev">{self.t["previous"]} {esc(previous["title"])}</a></li>')
        if following:
            pager.append(f'<li><a href="{topic_path(following["id"])}" rel="next">{self.t["next"]} {esc(following["title"])}</a></li>')
        main = self.site.fill("help-topic.html", {
            **self.t, "doc": self.site.DOC,
            "crumbs": self.crumbs(crumbs),
            "title": esc(topic["title"]), "summary": esc(topic["summary"]),
            "body": body, "where": where_html, "relatedList": related_html,
            "pager": "".join(pager),
            "versionLine": self.version_line("version"),
            "markdownUrl": markdown_path(topic["id"]),
        })
        url = self.base + topic_path(topic["id"])
        if topic["kind"] == "task":
            article = {"@type": "HowTo", "name": topic["title"], "description": topic["summary"],
                       "inLanguage": "en-US", "url": url, "step": self.howto_steps(topic)}
        else:
            article = {"@type": "TechArticle", "headline": topic["title"], "description": topic["summary"],
                       "dateModified": str(self.released), "inLanguage": "en-US", "url": url,
                       "about": {"@id": f"{self.base}/#app", "name": APP_NAME}}
        head = (f'<meta name="manual-hash" content="{topic["hash"]}">\n'
                f'<link rel="alternate" type="text/markdown" href="{markdown_path(topic["id"])}">')
        return self.page(topic["title"] + TITLE_SUFFIX, topic["summary"], main,
                         [self.breadcrumb_data(crumbs), article], og_type="article", head=head)

    def howto_steps(self, topic):
        """HowToStep items, word for word the page's steps; HowToSection items when the topic has more
        than one list of steps, each named by the heading above it."""
        raw = [b for b in topic["blocks"] if b["type"] == "steps"]
        sections = step_sections(self.tool, topic, self.places)
        lists = []
        for (heading, texts), block in zip(sections, raw):
            steps = []
            for position, (text, item) in enumerate(zip(texts, block["items"]), 1):
                step = {"@type": "HowToStep", "position": position, "text": text}
                figures = [b for b in item["blocks"] if b["type"] == "figure"]
                if figures:
                    step["image"] = self.image_url(figures[0])
                steps.append(step)
            lists.append((heading, steps))
        if len(lists) == 1:
            return lists[0][1]
        return [{"@type": "HowToSection", "position": n, "name": heading or topic["title"], "itemListElement": steps}
                for n, (heading, steps) in enumerate(lists, 1)]

    def a_to_z(self):
        letters = []
        sections = {}
        seen = {}
        for entry in self.document["index"]:
            letter = letter_of(entry["entry"])
            if letter not in sections:
                letters.append(letter)
                sections[letter] = []
            identifier = entry_id(entry["entry"])
            if identifier in seen:
                self.site.fail(f"A to Z: the entries {seen[identifier]!r} and {entry['entry']!r} have the same id {identifier}")
            seen[identifier] = entry["entry"]
            topic = self.by_id[entry["topic"]]
            if entry.get("see"):
                place = self.site.md(self.t_raw["azSee"], "site/content/help.json", title=topic["title"].replace("*", ""))
            else:
                words = setting_words(entry.get("id", ""), self.places) if entry.get("id", "").startswith("settings.") else None
                place = esc(words or topic["title"])
            sections[letter].append(
                f'<li id="{identifier}"><a href="{topic_path(entry["topic"], entry.get("anchor"))}">{esc(entry["entry"])}</a>'
                f"<span>{place}</span></li>")
        # Digits and symbols last, as the app's A to Z (design, 20.1).
        letters.sort(key=lambda letter: (letter == "#", letter))
        index = "".join(f'<li><a href="#{letter_id(letter)}">{esc(letter)}</a></li>' for letter in letters)
        body = "\n".join(f'<section><h2 id="{letter_id(letter)}">{esc(letter)}</h2>'
                         f'<ul class="topics">\n' + "\n".join(sections[letter]) + "\n</ul></section>" for letter in letters)
        crumbs = [(self.t["h1"], HELP), (self.t["azTitle"], f"{HELP}a-z/")]
        main = self.site.fill("help-index.html", {**self.t, "doc": self.site.DOC, "crumbs": self.crumbs(crumbs),
                                                  "letters": index, "sections": body})
        return self.page(self.site.plain(self.t_raw["azTitle"]) + TITLE_SUFFIX, self.site.plain(self.t_raw["azDescription"]),
                         main, [self.breadcrumb_data(crumbs)])

    def all_topics(self):
        def link(topic_id, anchor=None):
            return f"#{topic_id}--{anchor}" if anchor else f"#{topic_id}"

        parts = []
        for group in self.groups:
            topics = []
            for tid in group["topics"]:
                topic = self.by_id[tid]
                body = "\n".join(self.blocks_html(topic["blocks"], link, level=4, anchor_prefix=f"{tid}--"))
                topics.append(f'<section><h3 id="{tid}">{esc(topic["title"])}</h3>\n'
                              f'<p class="lead">{esc(topic["summary"])}</p>\n{body}\n'
                              f'<p class="text-small"><a href="{topic_path(tid)}">{esc(topic["title"])}</a></p></section>')
            parts.append(f'<section aria-labelledby="group-{group["id"]}"><h2 id="group-{group["id"]}">{esc(group["title"])}</h2>\n'
                         + "\n".join(topics) + "</section>")
        crumbs = [(self.t["h1"], HELP), (self.t["allTitle"], f"{HELP}all/")]
        main = self.site.fill("help-all.html", {**self.t, "doc": self.site.DOC, "crumbs": self.crumbs(crumbs),
                                                "versionLine": self.version_line("version"), "topics": "\n".join(parts)})
        return self.page(self.site.plain(self.t_raw["allTitle"]) + TITLE_SUFFIX, self.site.plain(self.t_raw["allDescription"]),
                         main, [self.breadcrumb_data(crumbs)], robots="noindex, follow")

    def removed_page(self, old, new):
        replacement = self.by_id.get(new)
        if replacement is None:
            self.site.fail(f"manual/manual.json: the replacement of the removed topic {old}, {new}, has no page")
        crumbs = [(self.t["h1"], HELP), (self.site.plain(self.t_raw["removedHeading"]), topic_path(old))]
        values = {"title": replacement["title"], "address": topic_path(new)}
        main = self.site.fill("help-removed.html", {
            **self.t, "doc": self.site.DOC, "crumbs": self.crumbs(crumbs),
            "removed": self.site.md(self.t_raw["removed"], "site/content/help.json", **values),
        })
        title = f"{self.site.plain(self.t_raw['removedHeading'])} ({old}){TITLE_SUFFIX}"
        description = self.site.plain(self.t_raw["removedDescription"]).replace("{title}", replacement["title"])
        return self.page(title, description, main, [self.breadcrumb_data(crumbs)], robots="noindex")

    # -- files for software agents ----------------------------------------------------------

    def markdown(self, topic):
        def link(topic_id, anchor=None):
            return self.base + topic_path(topic_id, anchor)

        # The front matter is YAML: the title and summary are written as JSON strings, which YAML reads.
        lines = ["---", f"title: {quote(topic['title'])}", f"summary: {quote(topic['summary'])}",
                 f"url: {self.base}{topic_path(topic['id'])}", f"version: {self.version}", f"hash: {topic['hash']}", "---", "",
                 f"# {md_escape(topic['title'])}", "", md_escape(topic["summary"]), ""]
        for block in topic["blocks"]:
            lines.extend(self.markdown_block(block, link, ""))
            lines.append("")
        return "\n".join(lines).rstrip("\n") + "\n"

    def markdown_spans(self, spans, link):
        out = []
        for span in spans:
            text = setting_words(span["setting"], self.places) if "setting" in span else span["text"]
            text = md_escape(text, start=not out)
            if span.get("strong"):
                text = f"**{text}**"
            if "topic" in span:
                text = f"[{text}]({link(span['topic'], span.get('anchor'))})"
            out.append(text)
        return "".join(out)

    def markdown_block(self, block, link, indent):
        kind = block["type"]
        if kind == "heading":
            return [f"{indent}## {md_escape(block['text'])}"]
        if kind == "paragraph":
            return [indent + self.markdown_spans(block["spans"], link)]
        if kind == "note":
            return [f"{indent}> " + self.markdown_spans(block["spans"], link)]
        if kind == "bullets":
            return [f"{indent}- " + self.markdown_spans(item["spans"], link) for item in block["items"]]
        if kind == "steps":
            lines = []
            for number, item in enumerate(block["items"], 1):
                first = True
                for part in item["blocks"]:
                    sub = self.markdown_block(part, link, "   ")
                    if first:
                        sub[0] = f"{number}. " + sub[0][3:]
                        first = False
                    else:
                        lines.append("")
                    lines.extend(sub)
            return lines
        if kind == "figure":
            return [f"{indent}![{md_escape(block['alt'])}]({self.image_url(block)})", indent + md_escape(block["caption"])]
        self.site.fail(f"the site doesn't know the block type {kind!r}")

    def index_json(self):
        group_titles = {g["id"]: g["title"] for g in self.groups}
        return {
            "name": f"{APP_NAME} Help",
            "version": self.version,
            "released": str(self.released),
            "language": "en-US",
            "home": self.base + HELP,
            "topics": [{
                "id": t["id"], "title": t["title"], "summary": t["summary"], "kind": t["kind"],
                "group": t["group"], "groupTitle": group_titles[t["group"]], "keywords": t["keywords"],
                "url": self.base + topic_path(t["id"]), "markdown": self.base + markdown_path(t["id"]), "hash": t["hash"],
            } for t in self.topics],
        }

    def llms(self, pages, sitemap):
        """/llms.txt (design, 10.6 and 20.6): the app in one paragraph, every sitemap page with its
        own title and description, then under "Help" the index, llms-full.txt and every topic's
        Markdown address."""
        lines = [f"# {APP_NAME}", "", f"> {self.home_description}", "", f"## {self.t_raw['llmsPages']['md']}", ""]
        for path in sitemap:
            page = pages[path]
            lines.append(f"- [{md_link_text(page['title'])}]({self.base}{path}): {page['description']}")
        lines += ["", f"## {self.t_raw['llmsHelp']['md']}", "",
                  f"- [{self.site.plain(self.t_raw['llmsIndex'])}]({self.base}{HELP}index.json): {self.site.plain(self.t_raw['llmsIndexLine'])}",
                  f"- [{self.site.plain(self.t_raw['llmsFull'])}]({self.base}/llms-full.txt): {self.site.plain(self.t_raw['llmsFullLine'])}"]
        for topic in self.topics:
            lines.append(f"- [{md_link_text(topic['title'])}]({self.base}{markdown_path(topic['id'])}): {topic['summary']}")
        return "\n".join(lines) + "\n"

    def build(self):
        """The pages, keyed by address, and the paths of the sitemap; writes the other files."""
        pages = {HELP: self.home()}
        for group in self.groups:
            ids = group["topics"]
            for n, tid in enumerate(ids):
                previous = self.by_id[ids[n - 1]] if n > 0 else None
                following = self.by_id[ids[n + 1]] if n + 1 < len(ids) else None
                pages[topic_path(tid)] = self.topic_page(self.by_id[tid], previous, following)
        pages[f"{HELP}a-z/"] = self.a_to_z()
        pages[f"{HELP}all/"] = self.all_topics()
        for old, new in sorted(self.context.removed.items()):
            pages[topic_path(old)] = self.removed_page(old, new)
        listed, _ = page_paths(self.document, self.context)
        full = []
        for topic in self.topics:
            text = self.markdown(topic)
            target = self.out / markdown_path(topic["id"]).lstrip("/")
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(text, encoding="utf-8")
            full.append(text)
        (self.out / "help").mkdir(parents=True, exist_ok=True)
        (self.out / "help/index.json").write_text(json.dumps(self.index_json(), ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        (self.out / "llms-full.txt").write_text("\n".join(full), encoding="utf-8")
        return pages, listed


def walk(blocks):
    for block in blocks:
        yield block
        for item in block.get("items", []):
            yield from walk(item.get("blocks", []))
        yield from walk(block.get("blocks", []))


def esc(text):
    return html.escape(text, quote=True)


MD_SPECIAL = re.compile(r"([\\`*_\[\]<>])")


def md_escape(text, start=True):
    """Plain text as Markdown: the characters Markdown reads are escaped with a backslash, and so is a
    line start that would read as a heading, list or quote."""
    text = MD_SPECIAL.sub(r"\\\1", text)
    if start:
        text = re.sub(r"^(#|>|-|\+)", r"\\\1", text)
        text = re.sub(r"^(\d+)\.", r"\1\\.", text)
    return text


def quote(text):
    return json.dumps(text, ensure_ascii=False)


def md_link_text(text):
    return text.replace("[", "\\[").replace("]", "\\]")


def build(site, out, base, version, released, content, common_text, home_description):
    """Builds the help pages. Returns (pages, sitemap paths, the llms.txt writer)."""
    texts = site.texts(content, "site/content/help.json")
    builder = Help(site, out, base, version, released, texts, common_text, home_description)
    builder.t_raw = content["text"]
    pages, listed = builder.build()
    return pages, listed, builder.llms
