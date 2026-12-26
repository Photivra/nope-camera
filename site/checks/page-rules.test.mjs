// Unit tests of the browser checks' WCAG rules (page-rules.mjs): a passing and a failing case for
// each rule. Run by scripts/test-check-site.sh with Node's test runner and its coverage gate.
import assert from "node:assert/strict";
import { test } from "node:test";
import {
  currentPageFailures, focusFailures, motionFailures, overflowFailures, readerParagraphSpacing,
  readerTextSpacing, targetSizeFailures,
} from "./page-rules.mjs";

const box = (label, left, top, width, height, inText = false) =>
  ({ label, left, top, right: left + width, bottom: top + height, inText });

test("a target of 24 by 24 px or more passes wherever it is", () => {
  assert.deepEqual(targetSizeFailures([box("a", 0, 0, 24, 24), box("b", 24, 0, 44, 44)]), []);
});

test("a small target clear of a large one passes", () => {
  assert.deepEqual(targetSizeFailures([box("Q", 0, 0, 13, 34), box("big", 30, 0, 44, 44)]), []);
});

test("a small target in a line of text passes (the inline exception)", () => {
  assert.deepEqual(targetSizeFailures([box("a", 0, 0, 30, 19, true), box("b", 31, 0, 30, 19, true)]), []);
});

test("small targets far enough apart pass (the spacing exception)", () => {
  // Centers 27 px apart, as list items 19 px tall with 8 px between them.
  assert.deepEqual(targetSizeFailures([box("a", 0, 0, 100, 19), box("b", 0, 27, 100, 19)]), []);
});

test("a small target whose circle reaches another target fails", () => {
  const failures = targetSizeFailures([box("Q", 0, 0, 13, 34), box("big", 15, 0, 44, 44)]);
  assert.deepEqual(failures, ['target "Q" is 13.0 x 34.0 px and too close to another (WCAG 2.5.8)']);
});

test("two small targets whose circles meet both fail", () => {
  const failures = targetSizeFailures([box("a", 0, 0, 100, 19), box("b", 0, 22, 100, 19)]);
  assert.equal(failures.length, 2);
});

test("a small target beside a small link in text is judged by the link's box only", () => {
  // The link in text has no circle of its own; its box is 30 px from the target's center.
  assert.deepEqual(targetSizeFailures([box("a", 0, 0, 20, 20), box("in text", 40, 0, 20, 20, true)]), []);
});

const sample = (over = {}) => ({
  label: "Help", focusVisible: true, outlineStyle: "solid", outlineWidth: 3, inWindow: true, onTop: true, ...over,
});

test("a visible 3 px outline on an element in view passes", () => {
  assert.deepEqual(focusFailures([sample()]), []);
});

test("focus that isn't visible fails 2.4.7", () => {
  for (const over of [{ focusVisible: false }, { outlineStyle: "none" }, { outlineWidth: 1 }]) {
    assert.deepEqual(focusFailures([sample(over)]), ['"Help" shows no 3 px focus outline (WCAG 2.4.7)']);
  }
});

test("a focused element out of the window or covered fails 2.4.11", () => {
  for (const over of [{ inWindow: false }, { onTop: false }]) {
    assert.deepEqual(focusFailures([sample(over)]), ['"Help" is hidden while it has focus (WCAG 2.4.11)']);
  }
});

test("a current-page bar drawn whole passes, and one with skip-ink fails", () => {
  assert.deepEqual(currentPageFailures([{ label: "Support", skipInk: "none" }]), []);
  assert.deepEqual(currentPageFailures([{ label: "Support", skipInk: "auto" }]), [
    'current-page link "Support" has text-decoration-skip-ink auto, so its bar breaks (#215)',
  ]);
});

test("still elements pass, and a transition or an animation fails", () => {
  const still = { label: "a", transitionDurations: [0, 0], animationName: "none" };
  assert.deepEqual(motionFailures([still]), []);
  assert.equal(motionFailures([{ ...still, transitionDurations: [0, 0.2] }]).length, 1);
  assert.deepEqual(motionFailures([{ ...still, animationName: "spin" }]), [
    '"a" has a transition or animation; the site has no motion',
  ]);
});

test("no sideways scrolling passes, and any fails", () => {
  assert.deepEqual(overflowFailures("at 640 px", 0), []);
  assert.deepEqual(overflowFailures("with text spacing", 38), ["scrolls sideways by 38 px with text spacing"]);
});

test("the reader's text spacing is WCAG 1.4.12's", () => {
  assert.deepEqual(Object.fromEntries(readerTextSpacing),
    { "line-height": "1.5", "letter-spacing": "0.12em", "word-spacing": "0.16em" });
  assert.deepEqual(readerParagraphSpacing, ["margin-bottom", "2em"]);
});
