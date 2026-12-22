// The WCAG 2.2 AA rules the browser checks apply to what they measure in each page (#322, #215).
// The measuring runs in headless Chrome (browser-checks.mjs, `measurePage`); the decisions are here,
// as plain functions of the measured values, so each rule is unit tested with a passing and a
// failing case (page-rules.test.mjs) without a browser.

/** The smallest target, in CSS px, that needs no spacing (WCAG 2.2, 2.5.8 Target Size (Minimum)). */
export const minimumTargetSize = 24;

/** The thinnest focus outline, in CSS px, the site's design promises (docs/design/nope-site.md, 9). */
export const minimumFocusOutline = 3;

/**
 * The text spacing WCAG 2.2, 1.4.12 (Text Spacing) says a reader may set without loss: line height
 * 1.5 times the font size, paragraph spacing 2 times, letter spacing 0.12 times and word spacing
 * 0.16 times. The checks set it on every element, then look for sideways scrolling.
 */
export const readerTextSpacing = [
  ["line-height", "1.5"],
  ["letter-spacing", "0.12em"],
  ["word-spacing", "0.16em"],
];
/** The paragraph spacing of 1.4.12, set on paragraphs only. */
export const readerParagraphSpacing = ["margin-bottom", "2em"];

/**
 * Targets smaller than 24 by 24 CSS px that fail 2.5.8. A small target passes when it sits in a
 * line of text (the inline exception) or when a 24 px circle centered on it meets no other target
 * and no other small target's circle (the spacing exception).
 * @param {{label: string, left: number, top: number, right: number, bottom: number, inText: boolean}[]} targets
 *   Each focusable target's box in page coordinates (CSS px), and whether it is a link inside a
 *   sentence or block of other text.
 * @returns {string[]} One message for each failing target.
 */
export function targetSizeFailures(targets) {
  const radius = minimumTargetSize / 2;
  const isSmall = (t) => t.right - t.left < minimumTargetSize || t.bottom - t.top < minimumTargetSize;
  const centre = (t) => ({ x: (t.left + t.right) / 2, y: (t.top + t.bottom) / 2 });
  const failures = [];
  for (const target of targets) {
    if (!isSmall(target) || target.inText) continue;
    const c = centre(target);
    const crowded = targets.some((other) => {
      if (other === target) return false;
      const dx = Math.max(other.left - c.x, 0, c.x - other.right);
      const dy = Math.max(other.top - c.y, 0, c.y - other.bottom);
      if (dx * dx + dy * dy < radius * radius) return true;
      if (!isSmall(other) || other.inText) return false;
      const o = centre(other);
      return Math.hypot(o.x - c.x, o.y - c.y) < minimumTargetSize;
    });
    if (crowded) {
      const width = (target.right - target.left).toFixed(1);
      const height = (target.bottom - target.top).toFixed(1);
      failures.push(`target "${target.label}" is ${width} x ${height} px and too close to another (WCAG 2.5.8)`);
    }
  }
  return failures;
}

/**
 * Focusable elements whose keyboard focus can't be seen (WCAG 2.2, 2.4.7 and 2.4.11): no
 * `:focus-visible` match, an outline thinner than the design's 3 px, or no part of the element in
 * the window or not on top once the browser has scrolled it into view.
 * @param {{label: string, focusVisible: boolean, outlineStyle: string, outlineWidth: number, inWindow: boolean, onTop: boolean}[]} samples
 *   One sample per element, taken while it had keyboard focus; `outlineWidth` is in CSS px.
 * @returns {string[]} One message for each failing element.
 */
export function focusFailures(samples) {
  const failures = [];
  for (const s of samples) {
    if (!s.focusVisible || s.outlineStyle === "none" || s.outlineWidth < minimumFocusOutline) {
      failures.push(`"${s.label}" shows no ${minimumFocusOutline} px focus outline (WCAG 2.4.7)`);
    }
    if (!s.inWindow || !s.onTop) failures.push(`"${s.label}" is hidden while it has focus (WCAG 2.4.11)`);
  }
  return failures;
}

/**
 * Current-page links whose bar breaks around descenders (#215): the bar is drawn whole only with
 * `text-decoration-skip-ink: none`.
 * @param {{label: string, skipInk: string}[]} links The links marked `aria-current="page"`.
 * @returns {string[]} One message for each link drawn with skip-ink.
 */
export function currentPageFailures(links) {
  return links
    .filter((link) => link.skipInk !== "none")
    .map((link) => `current-page link "${link.label}" has text-decoration-skip-ink ${link.skipInk}, so its bar breaks (#215)`);
}

/**
 * Elements that move: the site has no motion (docs/design/nope-site.md, 9), so any transition or
 * animation is a failure until it is placed behind `prefers-reduced-motion`.
 * @param {{label: string, transitionDurations: number[], animationName: string}[]} elements
 *   Each element's transition durations in seconds and its animation name.
 * @returns {string[]} One message for each element that moves.
 */
export function motionFailures(elements) {
  return elements
    .filter((e) => e.animationName !== "none" || e.transitionDurations.some((d) => d > 0))
    .map((e) => `"${e.label}" has a transition or animation; the site has no motion`);
}

/**
 * Sideways scrolling after a change that must not cause it (WCAG 2.2, 1.4.10 and 1.4.12).
 * @param {string} what What was changed, for the message, such as "640 px wide".
 * @param {number} overflow The page's scroll width minus its client width, in CSS px.
 * @returns {string[]} A message if the page scrolls sideways, otherwise none.
 */
export function overflowFailures(what, overflow) {
  return overflow > 0 ? [`scrolls sideways by ${overflow} px ${what}`] : [];
}
