// Unit tests of the code samples' coloring (code-colors.mjs). Run by scripts/test-check-site.sh
// with Node's test runner and its coverage gate.
import assert from "node:assert/strict";
import { test } from "node:test";
import { colorCode } from "./code-colors.mjs";

test("a Swift declaration's keywords, name and types are colored", () => {
  assert.equal(
    colorCode("swift", "@MainActor func viewfinderColorTable(_ table: ColorLookupTable?) -> some View"),
    '<span class="ck">@MainActor</span> <span class="ck">func</span> <span class="cf">viewfinderColorTable</span>'
    + '(<span class="ck">_</span> table: <span class="ct">ColorLookupTable</span>?) -&gt; '
    + '<span class="ck">some</span> <span class="ct">View</span>');
});

test("strings, numbers, literals and comments are colored", () => {
  assert.equal(
    colorCode("swift", 'let a = "b" // c\nlet d = 1\nlet e = true'),
    '<span class="ck">let</span> a = <span class="cs">&quot;b&quot;</span> <span class="cc">// c</span>\n'
    + '<span class="ck">let</span> d = <span class="cn">1</span>\n'
    + '<span class="ck">let</span> e = <span class="ck">true</span>');
});

test("a part without a color inside one with a color keeps the spans paired", () => {
  const html = colorCode("swift", '"a \\(b) c"');
  assert.equal(html.match(/<span/g).length, html.match(/<\/span>/g).length);
  assert.equal(html.replace(/<[^>]+>/g, ""), "&quot;a \\(b) c&quot;");
});

test("shell commands, JSON and XML are colored", () => {
  assert.match(colorCode("sh", "cd 'a b'"), /<span class="cs">'a b'<\/span>|<span class="cs">&#x27;a b&#x27;<\/span>/);
  assert.match(colorCode("json", '{"a": 1}'), /<span class="cn">1<\/span>/);
  assert.match(colorCode("xml", "<a>b</a>"), /<span class="ck">/);
});

test("text and a block that names no language are only escaped", () => {
  for (const language of ["", "text"]) assert.equal(colorCode(language, "a < b && c > func"), "a &lt; b &amp;&amp; c &gt; func");
});

test("an unknown language stops the build", () => {
  assert.throws(() => colorCode("cobol", "x"), /doesn't color: cobol/);
});
