# The site's WCAG 2.2 AA pass (#322)

The pass asked for by #322 and by section 9 of [`docs/design/nope-site.md`](../design/nope-site.md):
each page template of the public site checked against the WCAG 2.2 AA success criteria that
automated tools can't fully judge, with fixes and new automated checks.

**Date and build:** 2026-12-21, the site built from `int-1.2.0` (`dc25e187`) with this change,
in Chromium 1243 (headless, through Playwright and through `site/checks/browser-checks.mjs`).

**What it is and isn't.** A keyboard walk, zoom, reflow, text spacing, target size, motion, forced
colors and print measured in a browser, page by page. It is not a screen reader pass: VoiceOver
in Safari on an iPhone and on a Mac (section 9) needs a person and a device, and is still to do.
It is recorded below as not done, not as passed.

## Page templates and the page used for each

| Template | Page checked |
| --- | --- |
| Landing (`home.html`) | `/` |
| Privacy policy (`privacy.html`) | `/privacy/` |
| Help and support (`support.html`) | `/support/` |
| Accessibility (`accessibility.html`) | `/accessibility/` |
| Help home (`help-home.html`) | `/help/` |
| Help A to Z (`help-index.html`) | `/help/a-z/` |
| Every topic on one page (`help-all.html`) | `/help/all/` |
| Help topic (`help-topic.html`) | `/help/take-a-photo/` (the automated checks cover all 80 topics) |
| Not found (`404.html`) | `/no-such-page/` |

`help-removed.html` has no page in the current build (no topic id has been removed yet); it uses
the help topic's header, landmarks and styles.

Each page was checked at 1280, 640 (200% zoom of 1280) and 320 CSS px wide (400% zoom).

## Results by success criterion

| Criterion | How it was checked | Result |
| --- | --- | --- |
| 1.1.1 Non-text Content | Every `img` has `alt`; the header mark is `aria-hidden`; axe | Pass, every template |
| 1.3.1 Info and Relationships | One `h1`, headings in order with none skipped, `header`, `nav`, `main`, `footer` landmarks; every `nav` named (Site, Breadcrumb, Letters, Help topics, More topics; the privacy contents by its heading); axe | Pass, every template |
| 1.4.3 Contrast (Minimum) | axe on every page; the token table of section 9 (lowest text pair 7.7:1). The site has one theme, dark, whatever the reader's setting, so light and dark are the same page | Pass, every template |
| 1.4.4 Resize Text | 200% (640 px) and 400% (320 px) widths: no text cut, no sideways scrolling | Pass, every template |
| 1.4.10 Reflow | No sideways scrolling at 320 px; now also at 640 px in the automated checks | Pass, every template |
| 1.4.11 Non-text Contrast | Focus outline in the `focus` token, 10.6:1 on the ground (section 9); no other control is drawn | Pass |
| 1.4.12 Text Spacing | WCAG's spacing set on every element at 320 px | **Failed on `/privacy/`, fixed.** The GitHub address in "Questions" didn't wrap and the page scrolled sideways by 38 px. The body now breaks long words (`overflow-wrap: break-word`). Every page passes after the fix |
| 2.1.1 Keyboard | Tab through every page; everything is a link, reached in reading order; no script, so no trap | Pass, every template |
| 2.3.3 Animation from Interactions, and Reduced Motion | No element has a transition or an animation | Pass, every template |
| 2.4.1 Bypass Blocks | "Skip to content" is the first Tab stop, visible when focused, and its target `#main` exists | Pass, every template |
| 2.4.3 Focus Order | Tab order follows the reading order: skip link, home link, site navigation, page content, footer | Pass, every template |
| 2.4.4 Link Purpose (In Context) | Link text names where it goes; axe | Pass |
| 2.4.7 Focus Visible | Every focusable element matches `:focus-visible` with a 3 px solid outline, also with forced colors (Windows High Contrast) | Pass, every template |
| 2.4.11 Focus Not Obscured (Minimum) | Each focused element is in the window and on top at its centre once scrolled to; the site has no sticky or fixed content | Pass, every template |
| 2.5.8 Target Size (Minimum) | Every target under 24 by 24 px is a link in a line of text, or a 24 px circle on it meets no other target (the spacing exception). Small targets found: list links 19 px tall with 27 px between centres, the Help crumb 22.5 px tall, "EV" and "Q" in the A to Z list (13 to 23 px wide, 34 px tall) | Pass by the spacing and inline exceptions, every template |
| 3.1.1 Language of Page | `lang="en-US"` | Pass, every template |
| Print (section 9) | Print media at Letter and A4 widths: black on white, no sideways scrolling | Pass, every template |
| Current-page link (#215) | The current page's bar is drawn with `text-decoration-skip-ink: none` | **Failed, fixed.** The bar broke around descenders ("Support", "Accessibility"). It is now whole, with a 0.3 em offset to clear them |
| VoiceOver in Safari on iPhone and Mac (1.3.1, 2.4.4, 1.1.1 as heard) | Needs a person and a device | **Not done** |

## Checks added

`site/checks/browser-checks.mjs` now also checks, on every page of the build, the rules above that
can be automated; the rules themselves are in `site/checks/page-rules.mjs`, unit tested in
`site/checks/page-rules.test.mjs` with a passing and a failing case each:

- focus visible and not hidden for every focusable element (2.4.7, 2.4.11);
- target size, with the inline and spacing exceptions (2.5.8);
- the current page's bar drawn whole (#215);
- no transition or animation;
- no sideways scrolling at 640 px (200% zoom) and with the reader's text spacing at 320 px
  (1.4.10, 1.4.12).

Run against the build before the two fixes, the checks fail with nine problems: the current-page
bar on four pages at both widths, and the privacy page's text spacing at 320 px.
