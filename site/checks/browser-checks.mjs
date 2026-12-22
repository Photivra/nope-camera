// A real page load and the automated accessibility check (docs/design/nope-site.md, 14.3), in
// headless Chrome against the built site on 127.0.0.1. Fails on: any request to another host, a
// cookie, storage written, a console error or a CSP violation, sideways scrolling, and any axe-core
// violation at WCAG 2.2 A or AA, for every page at 1280 and 320 px wide, and a page ground that isn't
// black: the site has one theme, dark, so it is checked with the reader's setting at light (1.1.0).
// Also the WCAG 2.2 AA rules axe doesn't check (#322; the rules are in page-rules.mjs): every
// focusable element shows its focus outline and isn't hidden while focused, targets are big enough
// or far enough apart, the current page's bar is unbroken (#215), nothing moves, and no sideways
// scrolling at 640 px (200% zoom of a 1280 px window) or with the reader's text spacing at 320 px.
// The pages are every index.html of the build, so each help page is checked as it is added, but a
// sample of the API reference's declarations (api-sample.mjs); --all loads every one of those too.
//   node site/checks/browser-checks.mjs _site [--all]
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import path from "node:path";
import { Launcher } from "chrome-launcher";
import puppeteer from "puppeteer-core";
import {
  currentPageFailures, focusFailures, motionFailures, overflowFailures, readerParagraphSpacing,
  readerTextSpacing, targetSizeFailures,
} from "./page-rules.mjs";
import { pagesToCheck } from "./api-sample.mjs";
import { builtPages, pageSizes, serve } from "./serve.mjs";

const require = createRequire(import.meta.url);
const axeSource = readFileSync(require.resolve("axe-core/axe.min.js"), "utf8");
const root = path.resolve(process.argv[2] || "_site");
const built = builtPages(root);
const pages = process.argv.includes("--all") ? built : pagesToCheck(built, pageSizes(root, built));
const server = await serve(root);
const executablePath = process.env.CHROME_PATH || Launcher.getInstallations()[0];
if (!executablePath) { console.error("browser checks: no Chrome found (set CHROME_PATH)"); process.exit(1); }
const browser = await puppeteer.launch({ executablePath, headless: true, args: ["--no-first-run"] });
const failures = [];
const views = [
  { name: "1280 px, setting light", scheme: "light", width: 1280, height: 900, narrower: 640 },
  { name: "320 px, setting light", scheme: "light", width: 320, height: 640, textSpacing: true },
];

// Measures, in the page, what page-rules.mjs judges. Runs after one Tab press, so focus() gives
// keyboard focus and :focus-visible matches as it does for a keyboard user.
function measurePage() {
  const label = (e) => (e.getAttribute("aria-label") || e.textContent || e.getAttribute("href") || e.tagName).trim().replace(/\s+/g, " ").slice(0, 60);
  const focusable = [...document.querySelectorAll("a[href], button, input, select, textarea, [tabindex]")]
    .filter((e) => e.tabIndex >= 0 && e.getClientRects().length);
  const inText = (e) => {
    const block = e.closest("p, li, dd, td, figcaption");
    if (!block) return false;
    const linkText = [...block.querySelectorAll("a")].reduce((sum, a) => sum + a.textContent.trim().length, 0);
    return block.textContent.trim().length > linkText + 3;
  };
  const targets = focusable.filter((e) => !e.classList.contains("sr-only")).map((e) => {
    const r = e.getBoundingClientRect();
    return { label: label(e), left: r.left + scrollX, top: r.top + scrollY, right: r.right + scrollX, bottom: r.bottom + scrollY, inText: inText(e) };
  });
  const focus = focusable.map((e) => {
    e.focus({ focusVisible: true });
    const style = getComputedStyle(e);
    const r = e.getBoundingClientRect();
    const x = Math.min(Math.max(r.left + Math.min(r.width, 8) / 2, 0), innerWidth - 1);
    const y = Math.min(Math.max(r.top + r.height / 2, 0), innerHeight - 1);
    const top = document.elementFromPoint(x, y);
    return {
      label: label(e), focusVisible: e.matches(":focus-visible"), outlineStyle: style.outlineStyle,
      outlineWidth: parseFloat(style.outlineWidth), inWindow: r.bottom > 0 && r.top < innerHeight && r.right > 0 && r.left < innerWidth,
      onTop: !!top && (top === e || e.contains(top) || top.contains(e)),
    };
  });
  document.activeElement?.blur();
  const current = [...document.querySelectorAll('a[aria-current="page"]')]
    .map((e) => ({ label: label(e), skipInk: getComputedStyle(e).textDecorationSkipInk }));
  const motion = [...document.querySelectorAll("*")].map((e) => {
    const style = getComputedStyle(e);
    return { label: `${e.tagName.toLowerCase()}.${e.classList[0] || ""}`, transitionDurations: style.transitionDuration.split(",").map(parseFloat), animationName: style.animationName };
  });
  return { targets, focus, current, motion };
}

// Sets the reader's text spacing of WCAG 1.4.12 on every element, through the CSS object model
// (the site's CSP blocks an added style sheet), and returns the sideways overflow it causes.
function overflowWithTextSpacing(spacing, paragraph) {
  for (const e of document.querySelectorAll("body, body *")) {
    for (const [name, value] of spacing) e.style.setProperty(name, value, "important");
    if (e.tagName === "P") e.style.setProperty(paragraph[0], paragraph[1], "important");
  }
  return document.documentElement.scrollWidth - document.documentElement.clientWidth;
}

for (const address of pages) {
  for (const view of views) {
    const context = await browser.createBrowserContext();
    const page = await context.newPage();
    const where = `${address} (${view.name})`;
    page.on("request", (request) => {
      const url = new URL(request.url());
      if (!["http:", "data:"].includes(url.protocol) || url.host !== new URL(server.origin).host) {
        if (url.protocol !== "data:") failures.push(`${where}: a request to another host: ${request.url()}`);
      }
    });
    page.on("console", (message) => {
      if (message.type() === "error" && !(address === "/no-such-page/" && /404/.test(message.text()))) {
        failures.push(`${where}: console error: ${message.text()}`);
      }
    });
    page.on("pageerror", (error) => failures.push(`${where}: page error: ${error.message}`));
    await page.setViewport({ width: view.width, height: view.height });
    await page.emulateMediaFeatures([{ name: "prefers-color-scheme", value: view.scheme }]);
    await page.goto(server.origin + address, { waitUntil: "networkidle0" });
    const state = await page.evaluate(() => ({
      local: localStorage.length, session: sessionStorage.length, cookie: document.cookie,
      overflow: document.documentElement.scrollWidth - document.documentElement.clientWidth,
      scripts: [...document.scripts].filter((s) => s.type !== "application/ld+json").length,
      ground: getComputedStyle(document.body).backgroundColor,
    }));
    if (state.ground !== "rgb(0, 0, 0)") failures.push(`${where}: the page ground is ${state.ground}, not the dark theme's black`);
    const cookies = await page.cookies();
    if (cookies.length || state.cookie) failures.push(`${where}: a cookie was set`);
    if (state.local || state.session) failures.push(`${where}: storage was written`);
    if (state.scripts) failures.push(`${where}: a script that isn't the JSON-LD block`);
    if (state.overflow > 0) failures.push(`${where}: scrolls sideways by ${state.overflow} px`);
    await page.evaluate(axeSource);
    const result = await page.evaluate(() => window.axe.run(document, {
      runOnly: { type: "tag", values: ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22a", "wcag22aa"] },
      resultTypes: ["violations"],
    }));
    for (const violation of result.violations) {
      const targets = violation.nodes.map((n) => n.target.join(" ")).slice(0, 3).join("; ");
      failures.push(`${where}: axe ${violation.id} (${violation.impact}): ${violation.help} at ${targets}`);
    }
    await page.keyboard.press("Tab");
    const measured = await page.evaluate(measurePage);
    const ruleFailures = [
      ...targetSizeFailures(measured.targets), ...focusFailures(measured.focus),
      ...currentPageFailures(measured.current), ...motionFailures(measured.motion),
    ];
    if (view.narrower) {
      await page.setViewport({ width: view.narrower, height: view.height });
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      ruleFailures.push(...overflowFailures(`at ${view.narrower} px wide (200% zoom)`, overflow));
    }
    if (view.textSpacing) {
      const overflow = await page.evaluate(overflowWithTextSpacing, readerTextSpacing, readerParagraphSpacing);
      ruleFailures.push(...overflowFailures("with the reader's text spacing (WCAG 1.4.12)", overflow));
    }
    for (const failure of ruleFailures) failures.push(`${where}: ${failure}`);
    await context.close();
  }
}
await browser.close();
server.close();
if (failures.length) {
  for (const failure of failures) console.error(`site: browser: ${failure}`);
  console.error(`browser checks failed: ${failures.length} problem(s)`);
  process.exit(1);
}
console.log(`browser checks passed: ${pages.length} of ${built.length} pages x ${views.length} views, no outside requests, cookies, storage, console errors or axe violations (WCAG 2.2 A and AA); focus, target size, current-page bar, motion, 640 px and text spacing rules hold`);
