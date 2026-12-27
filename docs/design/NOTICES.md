# Notices and error messages

Issue 221. Design: [release-1.1-final.md](release-1.1-final.md), section 3, with the figure [release-1.1-final/notices.html](release-1.1-final/notices.html) on branch `plan-1.1.0-final`; plan: `docs/plans/1.1.0-final.md`, 3.3 (groups NF, NA and NS). Decisions 92 (a) (three severities) and 101 (a) (the Settings notice is the first group of the list).

This is the specification of every notice Photivra Nope Camera shows: what a person needs at that moment, the form that answers the need, and the shared parts every form is built from. Keep the inventory current: a pull request that adds, removes or moves a notice changes this file.

**Status (1.1.0's final build, group NF).** The shared parts and the forms are built (`App/NopeUI/Notices.swift`, `App/NopeUI/NoticeForms.swift`) and audited in the Debug gallery (`-NopeNoticeGallery`, `NoticeGalleryUITests`). The app's own notices use the forms since groups NA (the camera) and NS (Settings and sheets) were merged in wave 1; the mode cards (MC) and the viewer (VW) use them in their own files. The "Built as" column names the view that draws each form.

## Choosing a form for a new notice

1. Find the need in the first column of the inventory below. The form is chosen by the need, not to make every case look alike: two cases with the same need use the same form; cases with different needs use different forms that share their parts.
2. Choose the severity by what happened, not by how urgent it feels: **information** when nothing went wrong, **warning** when something may go wrong or a limit applies, **failure** when something did not happen or was not kept ("not saved" and "not taken" are failures).
3. If no need in the inventory fits, describe the need and propose a form, in an issue, before anything is built.
4. Write a title that says what happened (title case, no period) and a sentence that says what it means or what to do. Wording that states a fact about photos, files, signing or privacy goes in `Honesty.xcstrings` and to the Honesty review.

## The inventory

"Blocks" means no photo can be taken until it clears.

| Need | Cases | Blocks | Must act | Stays | Where | Form |
| --- | --- | --- | --- | --- | --- | --- |
| A. A condition that lasts and may matter for coming photos | The five warning chips: Not Signed, Storage Low or Full, Battery Low, Light Unavailable, Location On; the "Processed" marker on the format chip; "Highlights clipped", "Shadows clipped" (lines of the live aids panel, with the warning mark) | No (Storage Full says the next photo will not fit) | No | While the condition lasts | Camera, top of the picture | 1. Status chip |
| B. Something happened to a photo and the person should know | Ten "not saved" and "not taken" messages, "N of M photos were not saved", "Bracket stopped"; "Video Saved With Dropped Frames" (issue #22); "Photos couldn't be opened."; the viewer's "Photo Not Saved" (a banner without actions) | No | Sometimes (Try Again, Open Settings) | Until dismissed or the next photo saves | Camera, over the picture; viewer | 2. Camera banner |
| C. Advice for this moment | Steady hint, Compare hint, Close-Up suggestion, the viewer's zoom hint, the Siri or Shortcuts line, the Assistant Access card | No | No (Close-Up and the Assistant Access card offer one action) | Until the moment passes, or dismissed | Camera and viewer, over the picture | 3. Hint |
| D. The camera cannot take a photo | Seven session messages (in use elsewhere, too hot, paused, could not start, and others), Camera Access Is Off, No Camera Available, Nothing to Compare | Yes | Sometimes | Until the condition clears | In the picture's place, or the whole screen | 4. Blocking state |
| E. A lasting problem with a setting, needing an action | The Lock Screen camera has not received the settings: "Lock Screen Camera Not Updated" and one of four sentences; on a page without a list (Honesty, the search's empty state) the card is above the page | No | Yes (Try Again) | Until it clears | Settings | 5. Notice card |
| F. A limit or a result that belongs to one control | Interval and Astro storage estimates, the bracket frame limit, "not used now" notes, "Unlock to change.", "At least one format is required.", location access notes, the preset result and name problems, the share failure, the "no longer holds this photo's file" line, the Light Meter's out-of-range line, "Mail didn't open." | No | No | With its control | Settings, sheets, viewer | 6. Note line |
| G. What the remote camera is doing | The watch's status line (8 plain, 6 warning), the last result | n/a | Sometimes, on the phone | While true | Watch | Watch status (unchanged in form; the same three symbols and color tokens) |
| H. A question before something that cannot be undone | Delete a preset; share files that include their location | n/a | Yes | Until answered | System dialog | `confirmationDialog` (unchanged) |

## The shared parts (`Notices.swift`)

Every form is built only from these. No view outside `Notices.swift` and `NoticeForms.swift` draws a severity mark or builds an action row of its own (acceptance check 3).

### Severity: `NoticeSeverity`

| Severity | Symbol | Color with Standard | Fill in a theme | VoiceOver says first | On arrival |
| --- | --- | --- | --- | --- | --- |
| Information | `info.circle` | The text color | none: the text color in every theme | nothing | Announced once, at low priority, where the form announces |
| Warning | `exclamationmark.triangle.fill` | `NopeColor.warning` | `warningFill` | "Warning" | Announced once, at low priority, where the form announces |
| Failure | `exclamationmark.octagon.fill` | `NopeColor.destructive` | `stopFill` | "Not done" (string 416) | Takes VoiceOver focus; `NopeHaptic.notSaved`, played where the failure is reported |

Three shapes, so a severity never rests on color. The mark (`NoticeMark`) is drawn by the warning mark's rules (`WarningMark` in `CameraStyle.swift`): with Standard the symbol in its color; in another theme the black symbol (`markInk`) on a small square of its fill, the symbol's size plus 4 points each side, 4-point corners, with a 1-point outline in the text color under Increase Contrast; in Night Mode the night red, where the three shapes still differ. The mark is hidden from VoiceOver; its word is read with the text.

### Text: `NoticeText`

- **Title**: what happened. `NopeFont.status` (subheadline semibold), title case, no period.
- **Sentence**: what it means or what to do. Subheadline; footnote inside a Settings row or a card.
- A form with room for one line uses the sentence alone. Both wrap; neither is truncated.
- One VoiceOver element: the severity's word and the title as the label ("Not done. Photo Not Saved"), the sentence as the value. Whole strings with a placeholder, never joined fragments.

### Actions: `NoticeActions`, `NoticeAction`

- At most two. The **primary** action first, a compact capsule (`NopeCapsuleStyle(isCompact: true)`, 36 points in a 44-point target). **Learn More** second (`LearnMoreLink`), underlined, in the sentence's size, drawn only where Help is offered.
- Side by side, 12 points apart, when their natural widths fit; one per line at the same leading edge when they don't, and at every accessibility text size (`NoticeActionRow.stacks`, laid out by `NoticeActionRowLayout`).
- While an action runs (Try Again), its label is its running words ("Trying…") and it is disabled, in place, at the width of the wider label.
- **Dismiss**, where the case allows it, is the round close button at the notice's top trailing corner (`NoticeDismissButton`), never in the action row. Its name is "Dismiss".

### Spacing

16 points of padding (`NopeSpace.m`); 8 between the mark and the text (`xs`); 4 between the title and the sentence (`xxs`); 12 between the text and the actions (`s`). The text and the actions share one leading edge, after the mark. In right-to-left layout the mark leads (at the right) and Dismiss trails.

### Reading order

The severity's word, the title, the sentence, the primary action, Learn More, Dismiss.

### Arrival: who announces a notice

A new notice is announced once (design 3.2): a failure takes VoiceOver focus; a warning or information notice is announced at low priority with its spoken label (the severity's word and the title; the sentence is the element's value, read when focus lands on it). `NoticeArrival` does this, once per identity (the title and the sentence): appearing again with the same words, as a row of a lazy list does each time it scrolls back into view, is not a new arrival (`NoticeArrival.arrives`, tested in `NoticeTests`). That memory lasts as long as the notice's view.

| Form | Announced by | Default |
| --- | --- | --- |
| Status chip | Nobody: it is a lasting condition, read when found | — |
| Camera banner | The banner, when it appears and when its words change | `announces: true` (as `FailureBanner` today); `false` when its owner announces it |
| Hint | The hint, as `HintLabel` today | `announces: true`; `false` when its owner announces it |
| Blocking state | Its own view, unchanged | — |
| Notice card | Its owner, which knows when the problem is new: the card is shown again each time Settings opens, and a view can't tell that from a new problem. The Lock Screen card's owner is `LockScreenCopyNotice` (`LockScreenCopyAnnouncements`, group NS) | `announces: false`; `true` only for a card whose owner doesn't announce it |
| Note line | Nobody: it changes with its control, which is read with it | — |

## The forms (`NoticeForms.swift`)

| Form | For need | Built as | Look |
| --- | --- | --- | --- |
| 1. Status chip | A | `NoticeChip` (today's `WarningChip`) | 28-point chip in a 44-point target at the top of the picture: the mark and the title on the backing, outline `warningOutline` in the severity's color; a filled mark in another theme. A tap opens a popover with the shared title, sentence and Learn More. Label: the severity's word and the title; value: the sentence; Voice Control name: the title. |
| 2. Camera banner | B | `NoticeBanner` | The mark, then the title and sentence in one column; the actions under the text at its leading edge; Dismiss at the top trailing corner. Solid backing (`NopeMaterial.solid`), `NopeRadius.large`, outline `warningOutline` in the severity's color with Standard; the text color with Increase Contrast and in another theme, where the mark's filled square carries the severity (the failure red measured 1.16:1 on Hot Pink's panel); night red in Night Mode. Full width of the picture less 16 points each side. At accessibility sizes the camera always uses the scrolling layout, where the banner sits above the picture, not over it, and takes the height it needs (`testFailureBannerOnThePicture`); `maxHeight` (the words scroll inside it) is for a place with a fixed limit, the gallery's. Failure for a photo not saved or not taken; warning for "Photos Couldn't Be Opened". |
| 3. Hint | C | `NoticeHint` (today's `HintLabel`) | One line of `NopeFont.status` with the hint's own symbol on the backing, `NopeRadius.small`; no severity mark, no title. A hint with an action puts the action row under its sentence; Dismiss is the shared close button: a hint shorter than its 44-point target is centered on it, a taller one keeps it at the top corner. Announced when it appears unless its owner announces it. |
| 4. Blocking state | D | `StatusMessageView`, `SessionStatusView` | Layout unchanged: centered, large symbol, title, sentence, one prominent action at the bottom, because here it is the screen's one action. Symbols that are severity marks come from `NoticeSeverity`. |
| 5. Notice card | E | `NoticeCard` | The first group of the Settings list (a `Section` of its own at the top of a `NopeForm` or `NopeList`): the grouped row's fill, radius, inset and the standard gap to the next group, no outline; it scrolls with the list. The mark, title, footnote sentence, then the primary action and Learn More in one row. Never taller than half the page before its words scroll (`maxHeight`); while they scroll the mark is aligned with the words' top edge, since a scroll view has no text baseline. |
| 6. Note line | F | `NoticeLine` | Footnote text at the row's or sheet's text width in the secondary text color, with a severity mark only when something is limited or failed. On the picture or a dark screen (`placement: .picture`) the same line on the backing, in the text color, at most `NopeSize.noticeLineMaxWidth` (480 points) wide. Not announced. |

## Tokens

The notice parts use existing tokens: the spacing scale (above), `NopeFont.status`, `NopeRadius.small` and `large`, `NopeMaterial.solid` and `backing`, `NopeSize.warningOutline` (1.5 points), `NopeColor.warning`, `destructive`, `warningFill`, `stopFill`, `markInk` and `label`. One size is added: `NopeSize.noticeLineMaxWidth` (480). See [tokens.md](tokens.md), "Notices".

## States and accessibility

- Light and dark, the provided themes, Night Mode, Increase Contrast, right-to-left, and every text size up to the largest accessibility size: the gallery shows the forms in them (with Increase Contrast, the marks, a chip and a banner: see below), and `NoticeGalleryUITests` audits contrast, clipped text, hit regions and Dynamic Type. The tests launch the gallery in light and dark (Settings page), Hot Pink, Night Mode, right-to-left and the largest text size.
- Increase Contrast has no launch argument, so the camera page has an "Increase Contrast" section drawn in that look (the marks, a chip and a banner; `EnvironmentValues.drawsIncreasedContrast`, which the app never sets), as the button gallery draws "Show Controls, Increase Contrast". It is audited on every camera-page launch. The sample draws the outlines and the mark's square; the backing under it stays the one the system setting gives, so the solid backing Increase Contrast also brings to the chip is not shown there (the banner's backing is solid anyway).
- The height limit (`maxHeight`, design 3.5): the camera page has a banner, and the Settings page a card, limited to 120 points. The tests check that the banner never grows past its limit and fills it at the largest text size, and that the card's action stays under its words within the limit.
- Contrast: 3:1 for marks and outlines, 4.5:1 for text. The failure red on the solid backing is 7.8:1 by calculation (`NoticeTests`); the failure mark and the banner's outline, in the plain banner and in the Increase Contrast sample, are measured from the screen in `AppearanceMeasuredUITests` (`testNoticeFailureMarkAndBannerOutlineAreMeasured`) with Standard, each provided theme and Night Mode.
- Nothing disappears on a timer except a hint whose moment has passed, and a hint is announced before it goes.
- Voice Control names match the visible words: "Try Again", "Learn More", "Dismiss", and a chip's title.

## Wording that changes

The banner has a title, so the sentences that began with one are split (strings 400 to 415, all for the Honesty review; design 3.4). The facts stated do not change. Every other notice keeps its words. The strings are added to the catalogs at integration.

## Out of scope

New notices; the wording of any notice not listed in design 3.4; the Live Activity's layout.
