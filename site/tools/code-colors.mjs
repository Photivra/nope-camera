// Colors a code sample while the site is built (scripts/site_api.py), with highlight.js: its spans
// are in the page's HTML, so the site still serves no JavaScript. highlight.js's many classes
// become the few that site/styles/site.css colors; what has none of them stays the text's color.
import hljs from "highlight.js/lib/core";
import bash from "highlight.js/lib/languages/bash";
import json from "highlight.js/lib/languages/json";
import swift from "highlight.js/lib/languages/swift";
import xml from "highlight.js/lib/languages/xml";

for (const [name, language] of Object.entries({ bash, json, swift, xml })) hljs.registerLanguage(name, language);

/** Languages a code block may name that have nothing to color. */
const PLAIN = new Set(["", "text"]);

/** highlight.js's class (its first word) and the site's: keyword, type, function name, string, number, comment. */
const CLASSES = {
  keyword: "ck", meta: "ck", literal: "ck", built_in: "ck", tag: "ck", name: "ck",
  type: "ct", "title class_": "ct", attr: "ct",
  "title function_": "cf",
  string: "cs", regexp: "cs",
  number: "cn", symbol: "cn",
  comment: "cc",
};

const escape = (text) => text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");

function siteClass(names) {
  const [first, second] = names.replace("hljs-", "").split(" ");
  return CLASSES[`${first} ${second}`] ?? CLASSES[first];
}

/**
 * A code sample as HTML.
 * @param {string} language The language its Markdown fence names, or "".
 * @param {string} code The sample's text.
 * @returns {string} Its text, escaped, with a span around each colored part.
 * @throws {Error} When the site doesn't know the language.
 */
export function colorCode(language, code) {
  if (PLAIN.has(language)) return escape(code);
  if (!hljs.getLanguage(language)) throw new Error(`a code block in a language the site doesn't color: ${language}`);
  const open = [];
  return hljs.highlight(code, { language, ignoreIllegals: true }).value
    .replace(/<span class="([^"]+)">|<\/span>/g, (_, names) => {
      if (names === undefined) return open.pop();
      const name = siteClass(names);
      open.push(name ? "</span>" : "");
      return name ? `<span class="${name}">` : "";
    });
}
