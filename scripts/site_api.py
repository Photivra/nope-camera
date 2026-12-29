"""The package's API reference and guides on the site, /developers/api/ (decision 197). Standard
library only.

scripts/build-site.py calls `build(site, ...)`; scripts/site_checks.py calls `load()`, `addresses()`
and `page_text()`, so the pages and the checks read the same committed files:
- docs/api/<module>.md, which scripts/check-docs.sh generates from the DocC comments: the stable
  tier only (docs/PACKAGE.md). Internal entries and the not-promised tier are left out, as are
  the members of a type that is itself in neither;
- the guides named in site/content/developers.json, from docs/.

What is written:
- /developers/api/: the guides and the modules;
- /developers/api/<module>/: every stable top-level declaration with its first sentence;
- /developers/api/<module>/<declaration>/: the declaration, its documentation and its members;
- /developers/api/<guide>/: a guide, its links to repository files pointing at the release's tag.

Every code block is colored by build-site's `color_code` (highlight.js, run once at build time): the
page holds spans that site/styles/site.css colors, and no script.

A guide's license paragraph that still waits for its review (AWAITING_REVIEW) is left out, and the
build says so; it appears once the guide holds the real text.
"""
import html
import pathlib
import posixpath
import re

HOME = "/developers/api/"
CONTENT = "site/content/developers.json"
TITLE_SUFFIX = " · Photivra Nope Camera"
# Shorter, for a declaration's page: with its module, the longest names leave no room for the other.
DECLARATION_SUFFIX = " · NopeKit"
AWAITING_REVIEW = "License and permissions: to be written; awaiting legal review (decision 186)."
# The limits of scripts/site_checks.py, DESCRIPTION_RANGE.
DESCRIPTION_MIN, DESCRIPTION_MAX = 70, 160
# Ids of the page itself, which no member's anchor may take.
RESERVED_IDS = ("main", "members")

ENTRY = re.compile(
    r"^## `(?P<name>[^`\n]+)`\n\n(?P<access>[^\n]*), declared in `(?P<path>[^`\n]+)`\n\n"
    r"(?:Conforms to: (?P<conforms>[^\n]*)\.\n\n)?```swift\n(?P<declaration>.*?)\n```\n", re.M | re.S)


class ApiError(Exception):
    """A reason the reference can't be built from its sources."""


# ---------------------------------------------------------------------------------------------
# The committed export, docs/api/


def entries(text):
    """Every entry of one docs/api/ file, in order, as dictionaries with its documentation."""
    found = list(ENTRY.finditer(text))
    result = []
    for number, match in enumerate(found):
        end = found[number + 1].start() if number + 1 < len(found) else len(text)
        result.append({
            "name": match["name"], "access": match["access"], "path": match["path"],
            "conforms": re.findall(r"`([^`]+)`", match["conforms"] or ""),
            "declaration": match["declaration"], "doc": text[match.end():end].strip(),
        })
    return result


def stable_types(items):
    """{top-level name: {"own": its entry or None, "members": [entries]}} of the stable tier.

    "own" is None when the module only adds members to a type declared elsewhere (`View`)."""
    promised = {"public", "open"}
    hidden = {item["name"] for item in items if item["access"] not in promised}
    hidden -= {item["name"] for item in items if item["access"] in promised}  # overloads
    types = {}
    for item in items:
        parts = item["name"].split("/")
        parents = {"/".join(parts[:n]) for n in range(1, len(parts))}
        if item["access"] not in promised or parents & hidden:
            continue
        entry = types.setdefault(parts[0], {"own": None, "members": []})
        if len(parts) == 1:
            entry["own"] = item
        else:
            entry["members"].append(item)
    return types


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def load(root):
    """{module: {top-level name: type}} of every file in docs/api/."""
    modules = {}
    for file in sorted((pathlib.Path(root) / "docs/api").glob("*.md")):
        types = stable_types(entries(file.read_text(encoding="utf-8")))
        if not types:
            raise ApiError(f"docs/api/{file.name}: no stable declaration found; is it scripts/check-docs.sh's export?")
        slugs = {}
        for name in types:
            other = slugs.setdefault(slug(name), name)
            if other != name:
                raise ApiError(f"docs/api/{file.name}: {other} and {name} have the same address")
        modules[file.stem] = types
    if not modules:
        raise ApiError("docs/api/ has no files")
    return modules


def module_path(module):
    return f"{HOME}{slug(module)}/"


def type_path(module, name):
    return f"{module_path(module)}{slug(name)}/"


def guide_path(guide):
    return f"{HOME}{guide['folder']}/"


def addresses(modules, guides):
    """(the home, guide and module pages, the declarations' pages); together, every page here."""
    overview = [HOME] + [guide_path(g) for g in guides] + [module_path(m) for m in modules]
    return overview, [type_path(m, name) for m, types in modules.items() for name in types]


def anchors(members):
    """The id of each member on its type's page, in order: its name, numbered when overloaded."""
    used, result = set(RESERVED_IDS), []
    for member in members:
        base = re.sub(r"[^A-Za-z0-9]+", "-", member["name"].split("/", 1)[1]).strip("-") or "operator"
        name, number = base, 2
        while name in used:
            name, number = f"{base}-{number}", number + 1
        used.add(name)
        result.append(name)
    return result


# ---------------------------------------------------------------------------------------------
# Markdown: what the DocC comments and the guides use

LIST_ITEM = re.compile(r"(- |\d+\. )")
# A link's address may hold one pair of parentheses, as Apple's addresses of Swift functions do.
TARGET = r"(?:[^()\s]|\([^()\s]*\))+"
INLINE = re.compile(
    r"``(?P<symbol>[^`]+)``|`(?P<code>[^`]+)`|\*\*(?P<strong>.+?)\*\*"
    rf"|!\[(?P<alt>[^\]]*)\]\((?P<src>{TARGET})\)|\[(?P<label>[^\]]+)\]\((?P<href>{TARGET})\)")


def blocks(lines):
    """[(kind, value)]: heading (level, text), code (language, text), table rows, list (ordered, items as
    blocks) and paragraph text."""
    result, n = [], 0
    while n < len(lines):
        line = lines[n]
        if not line.strip():
            n += 1
        elif line.startswith("```"):
            end = next((m for m in range(n + 1, len(lines)) if lines[m].startswith("```")), None)
            if end is None:
                raise ApiError(f"a code block that doesn't end: {line!r}")
            result.append(("code", (line[3:].strip(), "\n".join(lines[n + 1:end]))))
            n = end + 1
        elif re.match(r"#{1,4} ", line):
            marks, text = line.split(" ", 1)
            result.append(("heading", (len(marks), text.strip())))
            n += 1
        elif line.startswith("|"):
            rows = []
            while n < len(lines) and lines[n].startswith("|"):
                rows.append([cell.strip() for cell in lines[n].strip().strip("|").split("|")])
                n += 1
            if len(rows) < 2 or not all(re.fullmatch(r":?-+:?", cell) for cell in rows[1]) or len({len(r) for r in rows}) != 1:
                raise ApiError(f"a table without a header row, or with uneven rows: {rows[0]}")
            result.append(("table", [rows[0]] + rows[2:]))
        elif LIST_ITEM.match(line):
            ordered, items = line[0] != "-", []
            while n < len(lines) and LIST_ITEM.match(lines[n]) and (lines[n][0] != "-") == ordered:
                width = LIST_ITEM.match(lines[n]).end()
                item, n = [lines[n][width:]], n + 1
                while n < len(lines) and continues_item(lines, n, width):
                    item.append(lines[n][width:] if lines[n].startswith(" " * width) else lines[n].strip())
                    n += 1
                items.append(blocks(item))
                while n + 1 < len(lines) and not lines[n].strip() and LIST_ITEM.match(lines[n + 1]):
                    n += 1
            result.append(("list", (ordered, items)))
        elif re.match(r">|<|\s", line):
            raise ApiError(f"Markdown the build doesn't know: {line!r}")
        else:
            text = [line.strip()]
            n += 1
            while n < len(lines) and lines[n].strip() and not starts_block(lines[n]):
                text.append(lines[n].strip())
                n += 1
            result.append(("paragraph", " ".join(text)))
    return result


def starts_block(line):
    """Whether a line ends the paragraph before it (CommonMark: a numbered list only from 1)."""
    return bool(re.match(r"```|#{1,4} |\||- |1\. ", line))


def continues_item(lines, n, width):
    if not lines[n].strip():
        following = next((line for line in lines[n:] if line.strip()), "")
        return following.startswith(" " * width)
    return lines[n].startswith(" " * width) or not starts_block(lines[n]) and not LIST_ITEM.match(lines[n])


def esc(text):
    return html.escape(text, quote=True)


def code_block(language, text, kind=""):
    """A code block before its colors: `color_blocks` fills it in."""
    return f'<pre{kind}><code data-language="{esc(language)}">{esc(text)}</code></pre>'


CODE_BLOCK = re.compile(r'<code data-language="([^"]*)">([^<]*)</code>')


def color_blocks(pages, color_code):
    """Fills every code block of the pages with its colored HTML. `color_code([(language, text)])`
    gives each sample's HTML, in order; it is called once, since it starts a program."""
    samples = list(dict.fromkeys(
        (html.unescape(language), html.unescape(text))
        for page in pages.values() for language, text in CODE_BLOCK.findall(page["main"])))
    colored = dict(zip(samples, color_code(samples), strict=True))
    for (_, text), markup in colored.items():
        if html.unescape(re.sub(r"</?span[^>]*>", "", markup)) != text:
            raise ApiError(f"coloring changed the text of a code block: {text[:60]!r}")
    for page in pages.values():
        page["main"] = CODE_BLOCK.sub(
            lambda match: f"<code>{colored[html.unescape(match[1]), html.unescape(match[2])]}</code>", page["main"])


class Renderer:
    """Blocks as HTML. `symbol(name)` gives a DocC link's address or None, `link(href)` a link's
    address, and `image(src, alt)` an image's markup."""

    def __init__(self, symbol, link, image=None):
        self.symbol, self.link, self.image = symbol, link, image

    def inline(self, text):
        out, position = [], 0
        for match in INLINE.finditer(text):
            out.append(self.text(text[position:match.start()]))
            position = match.end()
            if match["symbol"]:
                code = f"<code>{esc(match['symbol'].replace('/', '.'))}</code>"
                address = self.symbol(match["symbol"])
                out.append(f'<a href="{esc(address)}">{code}</a>' if address else code)
            elif match["code"]:
                out.append(f"<code>{esc(match['code'])}</code>")
            elif match["src"]:
                if not self.image:
                    raise ApiError(f"an image in a documentation comment: {match[0]!r}")
                out.append(self.image(match["src"], match["alt"]))
            elif match["href"]:
                out.append(f'<a href="{esc(self.link(match["href"]))}">{self.inline(match["label"])}</a>')
            else:
                out.append(f"<strong>{self.inline(match['strong'])}</strong>")
        out.append(self.text(text[position:]))
        return "".join(out)

    @staticmethod
    def text(text):
        if "`" in text or "**" in text or "](" in text:
            raise ApiError(f"unmatched Markdown in {text!r}")
        return esc(text)

    def render(self, parsed):
        return "\n".join(self.block(kind, value) for kind, value in parsed)

    def block(self, kind, value):
        if kind == "heading":
            level, text = value
            return f'<h{level} id="{slug(text)}">{self.inline(text)}</h{level}>'
        if kind == "code":
            return code_block(*value)
        if kind == "paragraph":
            return f"<p>{self.inline(value)}</p>"
        if kind == "table":
            return self.table(value)
        ordered, items = value
        tag = "ol" if ordered else "ul"
        return f"<{tag}>" + "".join(f"<li>{self.item(item)}</li>" for item in items) + f"</{tag}>"

    def item(self, parsed):
        """A list item: its first paragraph without <p>, then its other blocks."""
        first = parsed[:1]
        if first and first[0][0] == "paragraph":
            rest = parsed[1:]
            return self.inline(first[0][1]) + ("\n" + self.render(rest) if rest else "")
        return self.render(parsed)

    def table(self, rows):
        """A table whose rows stack on a narrow screen, each cell then showing its column's name
        (site.css)."""
        head = "".join(f'<th scope="col">{self.inline(cell)}</th>' for cell in rows[0])
        body = "".join(
            "<tr>" + "".join(
                f'<td data-label="{esc(plain(label))}">{self.inline(cell)}</td>' for label, cell in zip(rows[0], row))
            + "</tr>" for row in rows[1:])
        return (f'<table><thead><tr>{head}</tr></thead>'
                f'<tbody>{body}</tbody></table>')


def plain(text):
    """Inline Markdown as plain text."""
    def replace(match):
        if match["symbol"]:
            return match["symbol"].replace("/", ".")
        if match["src"]:
            return ""
        return match["code"] or plain(match["label"] or match["strong"])
    return INLINE.sub(replace, text)


def summary(doc):
    """The first sentence of a documentation comment, as plain text."""
    parsed = blocks(doc.split("\n"))
    text = plain(parsed[0][1]) if parsed and parsed[0][0] == "paragraph" else ""
    return re.split(r"(?<=[.!?])\s+(?=[A-Z`])", text, maxsplit=1)[0]


def description(text):
    """A meta description of 70 to 160 characters, cut at a word."""
    if len(text) < DESCRIPTION_MIN:
        text += " From NopeKit, the Swift package Photivra Nope Camera is built on."
    if len(text) > DESCRIPTION_MAX:
        text = text[:DESCRIPTION_MAX - 1].rsplit(" ", 1)[0].rstrip(",;:. ") + "…"
    return text


# ---------------------------------------------------------------------------------------------
# The text a page must hold, worked out without the renderer, for scripts/site_checks.py


def source_text(markdown):
    """The text of a piece of Markdown with its marks removed; the text of its code blocks as it is."""
    out, prose, code = [], [], False
    for line in markdown.split("\n") + ["```"]:
        if line.lstrip().startswith("```"):
            code = not code
            out.append(prose_text("\n".join(prose)))
            prose = []
        elif code:
            out.append(line)
        elif not re.fullmatch(r"[|:\- ]+", line):  # not a table's rule
            line = re.sub(r"^\s*(- |\d+\. |#+ )", "", line)
            prose.append(line.replace("|", " ") if line.startswith("|") else line)
    return "\n".join(out)


def prose_text(text):
    text = re.sub(rf"!\[[^\]]*\]\({TARGET}\)", "", text)
    text = re.sub(rf"\[([^\]]+)\]\({TARGET}\)", r"\1", text)
    text = re.sub(r"``([^`]+)``", lambda m: m[1].replace("/", "."), text)
    return text.replace("**", "").replace("`", "")


def squeeze(text):
    """Text without white space: the HTML's line breaks aren't the source's."""
    return "".join(text.split())


def type_text(entry):
    """What a declaration's page must hold, from its docs/api/ entries."""
    parts = []
    for item in [entry["own"]] * bool(entry["own"]) + entry["members"]:
        if item is not entry["own"]:
            if item is entry["members"][0]:
                parts.append("Members")
            parts.append(item["name"].split("/", 1)[1].replace("/", "."))
        parts += [item["declaration"], conformance(item), source_text(item["doc"])]
    return squeeze("\n".join(parts))


def conformance(item):
    return f"Conforms to {', '.join(item['conforms'])}." if item["conforms"] else ""


def guide_source(text):
    """(title, the Markdown under it, how many license paragraphs were left out)."""
    title, _, body = text.partition("\n")
    if not title.startswith("# "):
        raise ApiError("a guide must start with its # title")
    paragraphs = re.split(r"\n{2,}", body.strip())
    kept = [p for p in paragraphs if " ".join(p.split()) != AWAITING_REVIEW]
    body = "\n\n".join(kept)
    if "awaiting legal review" in " ".join(body.split()):
        raise ApiError("a guide says \"awaiting legal review\" outside the paragraph the site leaves out")
    return title[2:].strip(), body, len(paragraphs) - len(kept)


def guide_text(text):
    """What a guide's page must hold."""
    return squeeze(source_text(guide_source(text)[1]))


# ---------------------------------------------------------------------------------------------
# The pages


class Reference:
    """Everything the pages are built from. `site` is the build-site module."""

    def __init__(self, site, out, version, content):
        self.site, self.out, self.version = site, out, version
        self.raw = content["text"]
        self.guides, self.module_lines = content["guides"], content["modules"]
        self.repository = site.load_json("site/site.json")["repository"]
        self.modules = load(site.ROOT)
        if set(self.module_lines) != set(self.modules):
            raise ApiError(f"{CONTENT}: \"modules\" must name exactly the modules of docs/api/: {', '.join(self.modules)}")
        # {module: {declaration path: address}}, for the DocC links. An overload's link goes to the first.
        self.index = {}
        for module, types in self.modules.items():
            known = self.index[module] = {}
            for name, entry in types.items():
                known[name] = type_path(module, name)
                for member, anchor in zip(entry["members"], anchors(entry["members"])):
                    known.setdefault(member["name"], f"{type_path(module, name)}#{anchor}")

    def t(self, key, **values):
        return self.site.md(self.raw[key], CONTENT, **values)

    def resolve(self, module, context, symbol):
        """The address of a DocC link written in `context` (a declaration's path), or None when it
        names something the reference leaves out. As DocC does, the name is looked up beside the
        declaration, then outward, then in the other modules."""
        symbol = re.sub(r"-[a-z0-9.]+$", "", symbol)  # DocC's suffix for overloads
        if symbol in self.modules:
            return module_path(symbol)
        first, _, rest = symbol.partition("/")
        if first in self.modules:
            return self.index[first].get(rest)
        parts = context.split("/") if context else []
        for depth in range(len(parts), -1, -1):
            address = self.index[module].get("/".join(parts[:depth] + [symbol]))
            if address:
                return address
        return next((known[symbol] for known in self.index.values() if symbol in known), None)

    def repository_link(self, href, folder="docs"):
        """A guide's link: a page of the site when the file has one, otherwise the file on GitHub at
        the release's tag. An address with a scheme, or an anchor of the page, stays as it is."""
        if re.match(r"https://|#", href):
            return href
        target, _, fragment = href.partition("#")
        path = posixpath.normpath(posixpath.join(folder, target))
        anchor = f"#{fragment}" if fragment else ""
        for guide in self.guides:
            if path == guide["source"]:
                return guide_path(guide) + anchor
        if path == "docs/api":
            return HOME
        match = re.fullmatch(r"docs/api/(\w+)\.md", path)
        if match and match[1] in self.modules:
            return module_path(match[1])
        file = self.site.ROOT / path
        if not file.exists():
            raise ApiError(f"a guide links {href}, which isn't in the repository")
        return f"{self.repository}/{'tree' if file.is_dir() else 'blob'}/v{self.version}/{path}{anchor}"

    def image(self, src, alt, folder="docs"):
        file = self.site.ROOT / folder / src
        data = file.read_bytes() if file.exists() else b""
        if data[12:16] != b"IHDR":
            raise ApiError(f"a guide's image {src} isn't a PNG in the repository")
        width, height = int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")
        url = self.site.hashed(file, self.out, f"developers/{file.name}")
        return (f'<img class="block max-w-full h-auto" src="{url}" width="{width}" height="{height}" '
                f'alt="{esc(alt)}" loading="lazy" decoding="async">')

    def page(self, title, about, crumbs, heading, intro, body, suffix=TITLE_SUFFIX):
        trail = [(self.t("title"), HOME)] + crumbs
        items = "".join(
            f'<li aria-current="page">{esc(name)}</li>' if n == len(trail) - 1 else f'<li><a href="{path}">{esc(name)}</a></li>'
            for n, (name, path) in enumerate(trail))
        nav = f'<nav aria-label="{self.t("breadcrumbLabel")}"><ol class="crumbs">{items}</ol></nav>' if crumbs else ""
        main = self.site.fill("developers.html", {
            "doc": self.site.DOC, "crumbs": nav, "heading": heading, "intro": intro, "body": body,
            "versionLine": self.t("version", version=self.version)})
        return {"title": title + suffix, "description": description(about), "main": main}

    @staticmethod
    def topics(rows):
        return '<ul class="topics">\n' + "\n".join(
            f'<li><a href="{path}">{name}</a><span>{line}</span></li>' for path, name, line in rows) + "\n</ul>"

    def home(self, titles):
        guides = self.topics((guide_path(g), esc(titles[g["folder"]]), self.site.md(g["line"], CONTENT)) for g in self.guides)
        modules = self.topics((module_path(m), f"<code>{m}</code>", self.site.md(self.module_lines[m], CONTENT)) for m in self.modules)
        body = (f'<h2 id="guides">{self.t("guides")}</h2>\n{guides}\n'
                f'<h2 id="modules">{self.t("modules")}</h2>\n<p>{self.t("tier")}</p>\n{modules}')
        return self.page(self.site.plain(self.raw["title"]), self.site.plain(self.raw["lede"]), [], self.t("title"),
                         f'<p class="lead">{self.t("lede")}</p>', body)

    def guide(self, guide):
        title, body, left_out = guide_source(self.site.read(guide["source"]))
        renderer = Renderer(lambda name: None, self.repository_link, self.image)
        page = self.page(title, self.site.plain(guide["line"]), [(title, guide_path(guide))], esc(title), "",
                         renderer.render(blocks(body.split("\n"))))
        return title, page, left_out

    def module(self, module):
        types = self.modules[module]
        rows = [(type_path(module, name), f"<code>{esc(name)}</code>", esc(self.type_line(module, name))) for name in types]
        line = self.module_lines[module]
        return self.page(f"{module} API", f"{module}: {self.site.plain(line)}", [(module, module_path(module))],
                         f"<code>{module}</code>", f'<p class="lead">{self.site.md(line, CONTENT)}</p>', self.topics(rows))

    def type_line(self, module, name):
        own = self.modules[module][name]["own"]
        return summary(own["doc"]) if own else self.site.plain(self.raw["additions"]).replace("{module}", module)

    def type(self, module, name):
        entry = self.modules[module][name]
        own, parts, intro = entry["own"], [], ""
        if own:
            parts += self.entry(module, own)
            intro = f'<p class="text-small text-muted">{self.t("declared", path=own["path"])}</p>'
        else:
            intro = f'<p class="lead">{self.t("additions", module=module)}</p>'
        if entry["members"]:
            parts.append(f'<h2 id="members">{self.t("members")}</h2>')
        for member, anchor in zip(entry["members"], anchors(entry["members"])):
            parts.append(f'<h3 id="{anchor}"><code>{esc(member["name"].split("/", 1)[1].replace("/", "."))}</code></h3>')
            parts += self.entry(module, member)
        crumbs = [(module, module_path(module)), (name, type_path(module, name))]
        return self.page(f"{name} · {module}", f"{name} in {module}: {self.type_line(module, name)}", crumbs,
                         f"<code>{esc(name)}</code>", intro, "\n".join(parts), DECLARATION_SUFFIX)

    def entry(self, module, item):
        renderer = Renderer(lambda symbol: self.resolve(module, item["name"], symbol), lambda href: href)
        parts = [code_block("swift", item["declaration"], ' class="declaration"')]
        if item["conforms"]:
            parts.append(f'<p class="text-small text-muted">{esc(conformance(item))}</p>')
        try:
            return parts + [renderer.render(blocks(item["doc"].split("\n")))]
        except ApiError as error:
            raise ApiError(f"docs/api/{module}.md, {item['name']}: {error}") from error

    def build(self):
        """({address: page}, the guides whose license paragraph was left out)."""
        titles, pages, waiting = {}, {}, []
        for guide in self.guides:
            titles[guide["folder"]], pages[guide_path(guide)], left_out = self.guide(guide)
            waiting += [guide["source"]] * bool(left_out)
        pages[HOME] = self.home(titles)
        for module, types in self.modules.items():
            for name in types:
                pages[type_path(module, name)] = self.type(module, name)
            pages[module_path(module)] = self.module(module)
        color_blocks(pages, self.site.color_code)
        return pages, waiting


def build(site, out, version, content):
    """Builds the pages. Returns (pages, overview addresses, declaration addresses, waiting guides)."""
    try:
        reference = Reference(site, out, version, content)
        pages, waiting = reference.build()
    except ApiError as error:
        site.fail(f"the API reference: {error}")
    return pages, *addresses(reference.modules, reference.guides), waiting
