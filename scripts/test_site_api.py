#!/usr/bin/env python3
"""Unit tests of the API reference's builder, scripts/site_api.py (decision 197). Run by
scripts/test-check-site.sh. Standard library only."""
import importlib.util
import pathlib
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("site_api", ROOT / "scripts" / "site_api.py")
api = importlib.util.module_from_spec(spec)
spec.loader.exec_module(api)


def entry(name, doc="Does it.", access="public", declaration="func f()", conforms=""):
    line = f"Conforms to: {conforms}.\n\n" if conforms else ""
    return f"## `{name}`\n\n{access}, declared in `Sources/A/A.swift`\n\n{line}```swift\n{declaration}\n```\n\n{doc}\n\n"


def html(markdown, symbol=lambda name: None, link=lambda href: href, image=None):
    return api.Renderer(symbol, link, image).render(api.blocks(markdown.split("\n")))


class Export(unittest.TestCase):
    def test_an_entry_holds_its_parts(self):
        lens, focus = api.entries("# A API\n\n" + entry("Lens", "One lens.\n\nMore.", conforms="`Sendable`, `Hashable`") + entry("Lens/focus()"))
        self.assertEqual((lens["name"], lens["access"], lens["path"]), ("Lens", "public", "Sources/A/A.swift"))
        self.assertEqual((lens["conforms"], lens["doc"]), (["Sendable", "Hashable"], "One lens.\n\nMore."))
        self.assertEqual((focus["conforms"], focus["doc"]), ([], "Does it."))

    def test_only_the_stable_tier_is_kept(self):
        text = (entry("Lens") + entry("Lens/focus()") + entry("Lens/secret()", access="internal")
                + entry("Lens/spi()", access="public (SPI, not promised)")
                + entry("Lens/Hidden", access="internal") + entry("Lens/Hidden/member")
                + entry("Inner", access="internal") + entry("Inner/member") + entry("View/table(_:)", access="open"))
        found = api.stable_types(api.entries(text))
        self.assertEqual(list(found), ["Lens", "View"])
        self.assertEqual([m["name"] for m in found["Lens"]["members"]], ["Lens/focus()"])
        self.assertIsNone(found["View"]["own"])

    def test_a_promised_overload_keeps_its_name_in_the_tier(self):
        text = entry("f(_:)", access="internal") + entry("f(_:)")
        self.assertEqual(list(api.stable_types(api.entries(text))), ["f(_:)"])

    def load(self, files):
        with tempfile.TemporaryDirectory() as root:
            folder = pathlib.Path(root) / "docs/api"
            folder.mkdir(parents=True)
            for name, text in files.items():
                (folder / name).write_text(text, encoding="utf-8")
            return api.load(root)

    def test_load_reads_every_module(self):
        self.assertEqual(list(self.load({"B.md": entry("B"), "A.md": entry("A")})), ["A", "B"])

    def test_load_refuses_what_it_cannot_publish(self):
        for files, message in (({}, "no files"), ({"A.md": "# A API\n"}, "no stable declaration"),
                               ({"A.md": entry("Lens") + entry("lens")}, "the same address")):
            with self.assertRaisesRegex(api.ApiError, message):
                self.load(files)

    def test_addresses(self):
        modules = self.load({"NopeCore.md": entry("Lens") + entry("makeKey()")})
        overview, declarations = api.addresses(modules, [{"folder": "guide"}])
        self.assertEqual(overview, ["/developers/api/", "/developers/api/guide/", "/developers/api/nopecore/"])
        self.assertEqual(declarations, ["/developers/api/nopecore/lens/", "/developers/api/nopecore/makekey/"])

    def test_anchors_are_unique_and_leave_the_page_its_own_ids(self):
        names = ["A/f(_:)", "A/f(_:)", "A/f(_:)", "A/main", "A/Group/title", "A/==(_:_:)", "A/+"]
        self.assertEqual(api.anchors([{"name": n} for n in names]),
                         ["f", "f-2", "f-3", "main-2", "Group-title", "operator", "operator-2"])


class Markdown(unittest.TestCase):
    def test_paragraphs_headings_and_code(self):
        self.assertEqual(html("One\ntwo.\n## A title\n```swift\nlet a = b < c\n\nf()\n```\nThree."),
                         '<p>One two.</p>\n<h2 id="a-title">A title</h2>\n<pre><code data-language="swift">let a = b &lt; c\n\nf()</code></pre>\n<p>Three.</p>')

    def test_code_blocks_are_colored_in_one_call(self):
        calls = []

        def color(samples):
            calls.append(samples)
            return [f'<span class="ck">{api.esc(text)}</span>' for _, text in samples]
        pages = {n: {"main": html("```swift\na < \"b\"\n```\n\nA `c`.\n```\nd\n```")} for n in "xy"}
        api.color_blocks(pages, color)
        self.assertEqual(calls, [[("swift", 'a < "b"'), ("", "d")]])
        for page in pages.values():
            self.assertEqual(page["main"], '<pre><code><span class="ck">a &lt; &quot;b&quot;</span></code></pre>\n<p>A <code>c</code>.</p>\n'
                                           '<pre><code><span class="ck">d</span></code></pre>')

    def test_coloring_that_changes_the_text_is_refused(self):
        with self.assertRaisesRegex(api.ApiError, "changed the text of a code block: 'a'"):
            api.color_blocks({"/": {"main": html("```\na\n```")}}, lambda samples: ["b"])

    def test_lists(self):
        self.assertEqual(html("- Parameters:\n  - a: The first,\n    continued.\n  - b: The second.\n- Returns: It\nlazily."),
                         "<ul><li>Parameters:\n<ul><li>a: The first, continued.</li><li>b: The second.</li></ul></li>"
                         "<li>Returns: It lazily.</li></ul>")
        self.assertEqual(html("Steps:\n1. One.\n\n2. Two.\n\n   More.\n\nAfter."),
                         "<p>Steps:</p>\n<ol><li>One.</li><li>Two.\n<p>More.</p></li></ol>\n<p>After.</p>")

    def test_a_list_of_the_other_kind_starts_a_new_list(self):
        self.assertEqual(html("- a\n1. b"), "<ul><li>a</li></ul>\n<ol><li>b</li></ol>")

    def test_an_item_that_starts_with_code(self):
        self.assertEqual(html("- ```\n  x\n  ```"), '<ul><li><pre><code data-language="">x</code></pre></li></ul>')

    def test_a_number_inside_a_paragraph_is_text(self):
        self.assertEqual(html("Since iOS\n26. Later."), "<p>Since iOS 26. Later.</p>")

    def test_tables(self):
        self.assertEqual(html("| `A` | B |\n| --- | :-: |\n| 1 | **2** |"),
                         '<table><thead><tr><th scope="col"><code>A</code></th><th scope="col">B</th></tr></thead>'
                         '<tbody><tr><td data-label="A">1</td><td data-label="B"><strong>2</strong></td></tr></tbody></table>')

    def test_inline(self):
        address = {"Lens/focus()": "/x/#focus"}.get
        self.assertEqual(html("``Lens/focus()``, ``Gone``, `a<b`, **so `c`**, [an `e`](https://a.b/f(g:)) & <h>", address),
                         '<p><a href="/x/#focus"><code>Lens.focus()</code></a>, <code>Gone</code>, <code>a&lt;b</code>, '
                         '<strong>so <code>c</code></strong>, <a href="https://a.b/f(g:)">an <code>e</code></a> &amp; &lt;h&gt;</p>')
        self.assertEqual(html("![An app](a.png)", image=lambda src, alt: f"[{src}|{alt}]"), "<p>[a.png|An app]</p>")

    def test_unknown_markdown_is_refused(self):
        for text, message in (("```\nx", "doesn't end"), ("> a quote", "doesn't know"), ("an odd ` mark", "unmatched"),
                              ("![a](b.png)", "an image in a documentation comment"), ("| a |", "without a header"),
                              ("| a |\n| - |\n| b | c |", "uneven"), ("| a |\n| b |", "without a header")):
            with self.assertRaisesRegex(api.ApiError, message):
                html(text)

    def test_the_source_text_is_the_pages_text(self):
        markdown = ("One ``A/b`` and\n[a link](https://a.b).\n\n- **Two** `c`\n  1. three\n\n| H | I |\n| --- | --- |\n| j | ![k](l.png) |\n"
                    "```swift\n// `kept` **too**\n```\n## Four")
        page = api.re.sub(r"<[^>]+>", "", html(markdown, image=lambda src, alt: "<img>"))
        self.assertEqual(api.squeeze(page), api.squeeze(api.source_text(markdown)))

    def test_summary_is_the_first_sentence_as_plain_text(self):
        self.assertEqual(api.summary("Sends ``A/b`` to **[it](https://a.b)**, e.g. now. Then more."), "Sends A.b to it, e.g. now.")
        self.assertEqual(api.summary("- a list"), "")
        self.assertEqual(api.plain("![a](b.png)c"), "c")

    def test_descriptions_are_70_to_160_characters(self):
        self.assertTrue(api.description("Lens in NopeCore: One lens.").endswith("is built on."))
        long = api.description("word, " * 40)
        self.assertLessEqual(len(long), 160)
        self.assertTrue(long.endswith("word…"))
        self.assertEqual(api.description("x" * 100), "x" * 100)


class Guides(unittest.TestCase):
    def test_a_license_paragraph_awaiting_review_is_left_out(self):
        text = f"# A guide\n\nOne.\n\n{api.AWAITING_REVIEW.replace('to be', 'to' + chr(10) + 'be')}\n\nTwo.\n"
        self.assertEqual(api.guide_source(text), ("A guide", "One.\n\nTwo.", 1))
        self.assertEqual(api.guide_text(text), "One.Two.")

    def test_a_written_license_paragraph_is_kept(self):
        self.assertEqual(api.guide_source("# A\n\nLicense: written.")[1:], ("License: written.", 0))

    def test_a_guide_that_cannot_be_published_is_refused(self):
        for text, message in (("No title", "# title"), ("# A\n\nTerms are awaiting\nlegal review.", "awaiting legal review")):
            with self.assertRaisesRegex(api.ApiError, message):
                api.guide_source(text)


PNG = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + (402).to_bytes(4, "big") + (874).to_bytes(4, "big")


class FakeSite:
    """The parts of scripts/build-site.py the builder uses."""
    DOC = "doc"

    def __init__(self, root):
        self.ROOT = root

    def load_json(self, path):
        return {"repository": "https://github.com/Photivra/nope-camera"}

    def read(self, path):
        return (self.ROOT / path).read_text(encoding="utf-8")

    def md(self, text, source, **values):
        for key, value in values.items():
            text = {"md": text["md"].replace("{" + key + "}", value)}
        return text["md"]

    def plain(self, text):
        return text["md"]

    @staticmethod
    def color_code(samples):
        return [f'<span class="ck">{api.esc(text)}</span>' for _, text in samples]

    def fill(self, name, values):
        return "\n".join([values["crumbs"], values["heading"], values["intro"], values["body"]])

    def hashed(self, file, out, name):
        return f"/assets/{name}"

    def fail(self, message):
        raise SystemExit(message)


class Pages(unittest.TestCase):
    core = (entry("Lens", "One lens, see ``focus(at:)``, ``Mount/ring`` and ``FinderView``.", declaration="struct Lens", conforms="`Sendable`")
            + entry("Lens/focus(at:)", "Focuses ``Lens``.") + entry("Lens/focus(at:)", "Focuses otherwise.", declaration="func f(b)")
            + entry("Lens/Mount") + entry("Lens/Mount/ring", "See ``focus(at:)-4kq2``."))
    view = entry("FinderView", "Shows ``NopeCore/Lens/Mount``, ``NopeCore`` and ``NopeCore/Gone``.") + entry("View/table(_:)")

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = pathlib.Path(folder.name)
        for path, text in {"docs/api/NopeCore.md": self.core, "docs/api/NopeView.md": self.view, "docs/A.md": "# A\n\n[b](B.md#x)\n",
                           "docs/B.md": f"# B\n\n{api.AWAITING_REVIEW}\n\nText.\n", "App/a.swift": ""}.items():
            (self.root / path).parent.mkdir(parents=True, exist_ok=True)
            (self.root / path).write_text(text, encoding="utf-8")
        (self.root / "docs/a.png").write_bytes(PNG)
        keys = ("title", "lede", "guides", "modules", "tier", "members", "declared", "additions", "breadcrumbLabel", "version")
        self.content = {"text": {key: {"md": key} for key in keys},
                        "guides": [{"source": f"docs/{n}.md", "folder": n.lower(), "line": {"md": f"About {n}"}} for n in "AB"],
                        "modules": {"NopeCore": {"md": "The core"}, "NopeView": {"md": "The view"}}}
        self.content["text"]["additions"] = {"md": "Added by {module}"}

    def reference(self):
        return api.Reference(FakeSite(self.root), self.root / "out", "1.2.0", self.content)

    def build(self):
        return api.build(FakeSite(self.root), self.root / "out", "1.2.0", self.content)

    def test_build_gives_every_address_a_page_and_names_the_waiting_guide(self):
        pages, overview, declarations, waiting = self.build()
        self.assertEqual(sorted(pages), sorted(overview + declarations))
        self.assertEqual(waiting, ["docs/B.md"])
        self.assertNotIn("legal", pages["/developers/api/b/"]["main"])
        self.assertIn('href="/developers/api/b/#x"', pages["/developers/api/a/"]["main"])

    def test_a_declarations_page(self):
        pages, *_ = self.build()
        page = pages["/developers/api/nopecore/lens/"]
        self.assertEqual(page["title"], "Lens · NopeCore · NopeKit")
        self.assertIn("Conforms to Sendable.", page["main"])
        self.assertIn('<h3 id="focus-at-2"><code>focus(at:)</code></h3>', page["main"])
        self.assertIn('<h3 id="Mount-ring"><code>Mount.ring</code></h3>', page["main"])
        self.assertIn('<li aria-current="page">Lens</li>', page["main"])

    def test_a_declaration_is_colored(self):
        pages, *_ = self.build()
        self.assertIn('<pre class="declaration"><code><span class="ck">', pages["/developers/api/nopecore/lens/"]["main"])

    def test_additions_to_a_type_declared_elsewhere(self):
        pages, *_ = self.build()
        self.assertIn("Added by NopeView", pages["/developers/api/nopeview/view/"]["main"])
        self.assertIn("Added by NopeView", pages["/developers/api/nopeview/"]["main"])
        self.assertNotIn("members", pages["/developers/api/nopeview/finderview/"]["main"])

    def test_the_pages_text_is_the_sources(self):
        pages, *_ = self.build()
        for name, kind in api.load(self.root)["NopeCore"].items():
            body = pages[api.type_path("NopeCore", name)]["main"].split("</p>\n", 1)[1]
            shown = api.squeeze(api.re.sub(r"<[^>]+>", "", body)).replace("members", "Members")
            self.assertEqual(shown, api.type_text(kind))

    def test_documentation_links(self):
        resolve = self.reference().resolve
        lens = "/developers/api/nopecore/lens/"
        for context, symbol, address in (
                ("Lens", "focus(at:)", lens + "#focus-at"), ("Lens/Mount/ring", "focus(at:)-4kq2", lens + "#focus-at"),
                ("Lens", "Mount/ring", lens + "#Mount-ring"), ("", "Lens", lens), ("Lens", "FinderView", "/developers/api/nopeview/finderview/"),
                ("Lens", "NopeCore/Lens", lens), ("Lens", "NopeCore/Gone", None), ("Lens", "Gone", None)):
            self.assertEqual(resolve("NopeCore", context, symbol), address, symbol)
        self.assertEqual(resolve("NopeView", "View", "NopeCore"), "/developers/api/nopecore/")

    def test_repository_links(self):
        link = self.reference().repository_link
        blob = "https://github.com/Photivra/nope-camera/{}/v1.2.0/{}"
        for href, address in (("https://a.b/", "https://a.b/"), ("#here", "#here"), ("api/", "/developers/api/"),
                              ("api/NopeCore.md", "/developers/api/nopecore/"), ("../App/", blob.format("tree", "App")),
                              ("../App/a.swift#L1", blob.format("blob", "App/a.swift#L1"))):
            self.assertEqual(link(href), address)
        with self.assertRaisesRegex(api.ApiError, "isn't in the repository"):
            link("gone.md")

    def test_images(self):
        reference = self.reference()
        self.assertIn('src="/assets/developers/a.png" width="402" height="874" alt="An app"', reference.image("a.png", "An app"))
        for name in ("gone.png", "A.md"):
            with self.assertRaisesRegex(api.ApiError, "isn't a PNG"):
                reference.image(name, "x")

    def test_a_module_without_its_line_stops_the_build(self):
        del self.content["modules"]["NopeView"]
        with self.assertRaisesRegex(SystemExit, "must name exactly the modules"):
            self.build()

    def test_a_comment_the_build_cannot_read_is_named(self):
        (self.root / "docs/api/NopeCore.md").write_text(entry("Lens", "> quoted"), encoding="utf-8")
        with self.assertRaisesRegex(SystemExit, r"docs/api/NopeCore\.md, Lens: Markdown"):
            self.build()


if __name__ == "__main__":
    unittest.main()
