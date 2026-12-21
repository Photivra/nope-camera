// Which pages the browser checks load. Every page of the site, except that the package's API
// reference (/developers/api/, decision 197) has several hundred pages of one template, one for each
// declaration, whose text scripts/site_checks.py compares with its source: of those, a sample.

const api = "/developers/api/";

/** How many of each module's declaration pages are loaded: its largest ones. */
export const largestPerModule = 2;

/**
 * The pages to load: all but the declarations' pages, and of each module's declarations the
 * largest pages (the most kinds of content) and the one with the longest name (the likeliest to
 * be too wide for a phone).
 * @param {string[]} pages Every page's address, such as "/help/" or "/developers/api/nopecore/lens/".
 * @param {Map<string, number>} sizes Each page's size in bytes.
 * @returns {string[]} The addresses to load, in the order given.
 */
export function pagesToCheck(pages, sizes) {
  const modules = new Map();
  for (const address of pages) {
    const parts = address.startsWith(api) ? address.slice(api.length, -1).split("/") : [];
    if (parts.length === 2) modules.set(parts[0], [...(modules.get(parts[0]) || []), address]);
  }
  const skipped = new Set();
  for (const addresses of modules.values()) {
    const bySize = [...addresses].sort((a, b) => sizes.get(b) - sizes.get(a));
    const longest = [...addresses].sort((a, b) => b.length - a.length)[0];
    const kept = new Set([...bySize.slice(0, largestPerModule), longest]);
    for (const address of addresses) if (!kept.has(address)) skipped.add(address);
  }
  return pages.filter((address) => !skipped.has(address));
}
