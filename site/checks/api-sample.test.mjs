// Unit tests of the browser checks' choice of pages (api-sample.mjs). Run by scripts/test-check-site.sh.
import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { test } from "node:test";
import { pagesToCheck } from "./api-sample.mjs";
import { builtPages, pageSizes } from "./serve.mjs";

const core = "/developers/api/nopecore/";

test("every page outside the declarations is loaded", () => {
  const pages = ["/", "/help/lenses/", "/developers/api/", core, "/developers/api/building-an-interface/", "/no-such-page/"];
  assert.deepEqual(pagesToCheck(pages, new Map()), pages);
});

test("of a module's declarations, the two largest and the longest name are loaded, in the pages' order", () => {
  const sizes = new Map([[`${core}a/`, 5], [`${core}b/`, 30], [`${core}c/`, 20], [`${core}longname/`, 1]]);
  assert.deepEqual(pagesToCheck([...sizes.keys()], sizes), [`${core}b/`, `${core}c/`, `${core}longname/`]);
});

test("each module has its own sample", () => {
  const pages = [`${core}a/`, "/developers/api/nopesigning/a/"];
  assert.deepEqual(pagesToCheck(pages, new Map(pages.map((address) => [address, 1]))), pages);
});

test("a build's pages have their sizes, but the not-found address has none", () => {
  const root = mkdtempSync(path.join(tmpdir(), "api-sample-"));
  try {
    mkdirSync(path.join(root, "support"));
    writeFileSync(path.join(root, "index.html"), "12345");
    writeFileSync(path.join(root, "support/index.html"), "123");
    const pages = builtPages(root);
    assert.deepEqual(pages, ["/", "/support/", "/no-such-page/"]);
    assert.deepEqual([...pageSizes(root, pages)], [["/", 5], ["/support/", 3]]);
  } finally {
    rmSync(root, { recursive: true });
  }
});
