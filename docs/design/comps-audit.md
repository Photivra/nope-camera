# Design figures against the app, 1.3.0

Issue 254: each figure in `docs/design/` shows the app as it is, or is marked as superseded. This file is the list. First made 2026-12-20 for 1.2.0; brought up to date 2026-12-24 for 1.3.0, which is in development. On 2027-01-01, 79 more figures were marked as superseded ("Marked on 2027-01-01", below).

## Result

| | Figures |
| --- | --- |
| In the set | 512 |
| Redrawn for 1.3.0 | 117 |
| Simulator screenshot, added or replaced for 1.3.0 | 15 |
| Match without a change | 30 |
| Superseded | 350 |

- **Redrawn.** On 2026-12-24, every figure with the camera's control rows, except at the largest text size: on iPhone (upright, sideways, small and large), iPad and iPhone Duo. 1.3.0 changes the lens row for photos too: Manual Controls shows the letter A or M, the lenses are centered, and the Photo and Video button is at the end. On iPad and the inner display of the iPhone Duo that button is above Switch Camera, and Q, the shutter and Last Photo are together in the middle of the column. The drive strip has no Astro word, and the Q panel has the Light Meter and Appearance tiles. The Photo and Video button is dimmed during a series, a burst and while a photo is being taken.
- **Screenshots.** Appearance and the Light Meter had no figure; they are in [appearance-light-meter.html](appearance-light-meter.html). Three Quick Start pages are replaced.
- **Superseded.** Settings and its pages, the sheets, the viewer, What's in This Photo, the launch screen options, the App Store and site pages, and the states no screenshot shows. They stay as a record of the design. Each one says so on its own page and in the gallery that shows it; the pictures of the site's pages say so in the gallery only. In some, the camera behind a sheet is redrawn and only the sheet is superseded.

## Marked on 2027-01-01

Four later changes in 1.3.0 made 79 figures differ from the app. They are marked, not redrawn:

- The manual controls and their dials (#442). Their design is [manual-controls-1.3.md](manual-controls-1.3.md).
- Manual Controls is a round A or M wherever the controls stand beside the picture: on iPad and on the inner display of the iPhone Duo (#439).
- Show Controls, in clean view, is a round C (#439).
- No lens button says "No RAW" (the maintainer's decision of 2026-12-31).

They were found by what each mockup draws. The other camera figures were not compared again: #439 also shares the space between the rows evenly, and C, A and M are now as large and bold as Q, so places and sizes in them can differ from the app's.

## What the figures were checked against

- The code of the 1.3.0 branch: `CameraReadyView.swift`, `VideoLensRow.swift`, `VideoControls.swift`, `CameraLayout.swift`, `DriveStrip.swift`, `DriveControls.swift` and `QuickControls.swift`.
- Screenshots from the UI tests of 1.2.0 on the iPhone and iPad Simulators, for everything the camera's rows share with 1.2.0.
- **Not checked:** no UI test run has kept a screenshot of the 1.3.0 camera taking photos, so the new lens row and the iPad column are drawn from the code. No run covers the iPhone Duo. Compare these figures with screenshots of the first full run of 1.3.0.

A mockup draws its symbols by hand and in a free font, so symbols and letter shapes differ slightly from the app's.

## Open points

1. `q-menu`, `ipad-q-menu`: the app shows the system's menu; the figure draws its own. The content is the same.
2. `rtl-camera`: the figure's "Saved" text is drawn with English order; check the count's place on a device in a right-to-left language.
3. `camera-night-redvf`: drawn from the red table's rule; the cap (0.5) and the shadow lift (0.8) wait for a check on a device.
4. `lock-camera`: its note names the "Open nope." control; the control's shipped name was not checked.
5. A lens that can't bracket has no Bracket word in the strip; the figures show a lens that can.

## The list

| Figure | Device | Result | What to know |
| --- | --- | --- | --- |
| `appearance-custom` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `appearance-dark` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `appearance-largest` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `appearance-light` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `appearance-night` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `assistant-answers` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-camera-night` | iPhone | Redrawn, 1.3.0 |  |
| `assistant-camera-notice` | iPhone | Redrawn, 1.3.0 |  |
| `assistant-camera-refused` | iPhone | Redrawn, 1.3.0 |  |
| `assistant-confirm` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-lock-row` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-page-largest` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-page-light` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-page-night` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-page-off` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-page-on` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-page-rtl` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-root` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `assistant-tip` | iPhone | Redrawn, 1.3.0 |  |
| `ax-camera` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `ax-q` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `bracket-countdown` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-details` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `bracket-focus-countdown` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-details` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `bracket-focus-done` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-idle` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-ipad` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `bracket-focus-ipad-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `bracket-focus-largest` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `bracket-focus-lens-without` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `bracket-focus-night` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-paused` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-rtl` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-running` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-set-nearest` | iPhone | Superseded | The dial is redesigned (#442). |
| `bracket-focus-settings` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `bracket-focus-settings-night` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `bracket-focus-sideways` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-stopped` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-focus-viewer` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `bracket-idle` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-idle-delay` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-idle-manual` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `bracket-ipad-idle` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `bracket-ipad-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `bracket-largest` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `bracket-lens-without` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-night` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-not-saved` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-pro-tools` | iPhone | Superseded | "Pro Tools" is named Manual Tools in the app; sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `bracket-rtl` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-saved` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-saving` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-settings` | iPhone | Superseded | The sheet’s top bar differs. The camera behind it is redrawn. |
| `bracket-settings-full` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `bracket-settings-largest` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `bracket-settings-limited` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `bracket-settings-rtl` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `bracket-settings-type` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `bracket-sideways` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-small` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-taking` | iPhone | Redrawn, 1.3.0 |  |
| `bracket-viewer` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `bracket-voiceover` | iPhone | Redrawn, 1.3.0 |  |
| `burst-holding` | iPhone | Redrawn, 1.3.0 |  |
| `burst-holding-no-buffer` | iPhone | Redrawn, 1.3.0 |  |
| `burst-idle` | iPhone | Redrawn, 1.3.0 |  |
| `burst-idle-slow` | iPhone | Redrawn, 1.3.0 |  |
| `burst-ipad-holding` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `burst-ipad-idle` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `burst-ipad-summary` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `burst-largest` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `burst-largest-idle` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `burst-latched` | iPhone | Redrawn, 1.3.0 |  |
| `burst-limit` | iPhone | Redrawn, 1.3.0 |  |
| `burst-night` | iPhone | Redrawn, 1.3.0 |  |
| `burst-rtl` | iPhone | Redrawn, 1.3.0 |  |
| `burst-saving` | iPhone | Redrawn, 1.3.0 |  |
| `burst-sideways` | iPhone | Redrawn, 1.3.0 |  |
| `burst-slowed` | iPhone | Redrawn, 1.3.0 |  |
| `burst-small` | iPhone | Redrawn, 1.3.0 |  |
| `burst-speed-menu` | iPhone | Redrawn, 1.3.0 |  |
| `burst-storage-full` | iPhone | Redrawn, 1.3.0 |  |
| `burst-summary` | iPhone | Redrawn, 1.3.0 |  |
| `burst-voiceover` | iPhone | Redrawn, 1.3.0 |  |
| `camera-auto` | iPhone | Redrawn, 1.3.0 |  |
| `camera-bright` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `camera-capturing` | iPhone | Redrawn, 1.3.0 |  |
| `camera-clean` | iPhone | Superseded | Show Controls is a round C (#439). |
| `camera-closeup` | iPhone | Redrawn, 1.3.0 |  |
| `camera-denied` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `camera-exposure` | iPhone | Superseded | The dial is redesigned (#442). |
| `camera-failure` | iPhone | Redrawn, 1.3.0 |  |
| `camera-failure-photos` | iPhone | Redrawn, 1.3.0 |  |
| `camera-first-photo` | iPhone | Redrawn, 1.3.0 |  |
| `camera-flash` | iPhone | Redrawn, 1.3.0 |  |
| `camera-focus-lock` | iPhone | Redrawn, 1.3.0 |  |
| `camera-front` | iPhone | Redrawn, 1.3.0 |  |
| `camera-light` | iPhone | Redrawn, 1.3.0 |  |
| `camera-manual` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `camera-night` | iPhone | Redrawn, 1.3.0 |  |
| `camera-night-redvf` | iPhone | Redrawn, 1.3.0 |  |
| `camera-overlays` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `camera-paused` | iPhone | Redrawn, 1.3.0 |  |
| `camera-pills` | iPhone | Redrawn, 1.3.0 |  |
| `camera-processed` | iPhone | Superseded | The lens without RAW has "No RAW" under its number, which 1.3.0 removed from every lens button. |
| `camera-processed-hidden` | iPhone | Superseded | The lens without RAW has "No RAW" under its number, which 1.3.0 removed from every lens button. |
| `camera-saved-signed` | iPhone | Redrawn, 1.3.0 |  |
| `camera-saved-unsigned` | iPhone | Redrawn, 1.3.0 |  |
| `camera-small` | iPhone | Redrawn, 1.3.0 |  |
| `camera-starting` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `camera-too-close` | iPhone | Redrawn, 1.3.0 |  |
| `camera-unavailable` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `camera-warnings` | iPhone | Redrawn, 1.3.0 |  |
| `controls` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `dim-after-menu` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `dim-after-never` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `dim-after-night` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `dim-after-row` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `drive-astro` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `drive-astro-countdown` | iPhone | Redrawn, 1.3.0 |  |
| `drive-astro-paused` | iPhone | Redrawn, 1.3.0 |  |
| `drive-astro-running` | iPhone | Redrawn, 1.3.0 |  |
| `drive-interval` | iPhone | Redrawn, 1.3.0 |  |
| `drive-interval-dimmed` | iPhone | Redrawn, 1.3.0 |  |
| `drive-interval-paused` | iPhone | Redrawn, 1.3.0 |  |
| `drive-interval-running` | iPhone | Redrawn, 1.3.0 |  |
| `drive-interval-time-running` | iPhone | Redrawn, 1.3.0 |  |
| `drive-strip-languages` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `drive-timer` | iPhone | Redrawn, 1.3.0 |  |
| `drive-timer-menu` | iPhone | Superseded | The selected word opens the Self-Timer sheet; there is no menu. |
| `drive-timer-running` | iPhone | Redrawn, 1.3.0 |  |
| `duo-fold-astro` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-fold-camera` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-fold-compare` | iPhone Duo | Superseded | Camera rows are the 1.0.0 drawing; sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `duo-fold-dial` | iPhone Duo | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `duo-fold-first-run` | iPhone Duo | Superseded | Camera rows are the 1.0.0 drawing; text has the short name "nope." where the app's texts use the full name. |
| `duo-fold-format` | iPhone Duo | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `duo-fold-interval` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-fold-permission` | iPhone Duo | Superseded | Camera rows are the 1.0.0 drawing; text has the short name "nope." where the app's texts use the full name. |
| `duo-fold-photo-details` | iPhone Duo | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `duo-fold-q` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-fold-settings-fold` | iPhone Duo | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `duo-fold-settings-unfold` | iPhone Duo | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `duo-fold-timer` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-fold-viewer` | iPhone Duo | Superseded | Camera rows are the 1.0.0 drawing. |
| `duo-half-open` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner-astro` | iPhone Duo | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner-ax` | iPhone Duo | Superseded | No screenshot of this state to redraw it from; not compared. |
| `duo-inner-format` | iPhone Duo | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `duo-inner-interval-running` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner-manual` | iPhone Duo | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner-photo-details` | iPhone Duo | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `duo-inner-q` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner-rtl` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner-settings` | iPhone Duo | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `duo-inner-turned` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner-turned-q` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `duo-inner-viewer` | iPhone Duo | Superseded | No screenshot of this state to redraw it from; not compared. |
| `duo-live-activity-closed` | iPhone Duo | Superseded | Camera rows are the 1.0.0 drawing. |
| `duo-outer-auto` | iPhone Duo | Redrawn, 1.3.0 |  |
| `duo-outer-manual` | iPhone Duo | Superseded | The manual controls are redesigned (#442). |
| `duo-outer-q` | iPhone Duo | Redrawn, 1.3.0 |  |
| `duo-outer-settings` | iPhone Duo | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `example-about` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `example-camera` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `example-settings` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `feedback-accessibility` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `feedback-focus-locked` | iPhone | Redrawn, 1.3.0 |  |
| `feedback-focus-tap` | iPhone | Redrawn, 1.3.0 |  |
| `feedback-focus-tap-night` | iPhone | Redrawn, 1.3.0 |  |
| `feedback-honesty` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `feedback-photos-button` | iPhone | Redrawn, 1.3.0 |  |
| `feedback-photos-button-ipad` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `feedback-photos-button-lock` | iPhone | Redrawn, 1.3.0 |  |
| `feedback-photos-button-night` | iPhone | Redrawn, 1.3.0 |  |
| `feedback-steady-hint` | iPhone | Redrawn, 1.3.0 |  |
| `feedback-too-close` | iPhone | Redrawn, 1.3.0 |  |
| `feedback-whole-range` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `feedback-whole-range-night` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `first-run` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `first-run-light` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `guide-invite` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-invite-night` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-page-1` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-page-2` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-page-3` | iPhone | Superseded | The page’s text now says “each photo and video”. |
| `guide-page-4` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-page-5` | iPhone | Screenshot, 1.3.0 | Replaced by the current Simulator screenshot. |
| `guide-page-5-largest` | iPhone | Superseded | The page’s text is shorter. |
| `guide-page-5-night` | iPhone | Superseded | The page’s text is shorter. |
| `guide-page-6` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-page-7` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-page-8` | iPhone | Superseded | Page 8 is now Picture Styles; Q and Settings is page 9. |
| `guide-page-9` | iPhone | Screenshot, 1.3.0 | Replaced by the current Simulator screenshot. |
| `guide-page-9-largest` | iPhone | Screenshot, 1.3.0 | Replaced by the current Simulator screenshot. |
| `guide-page-9-night` | iPhone | Superseded | Page 9 is now Q and Settings, with a link to Help. |
| `guide-page-largest` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-page-night` | iPhone | Matches | The page is the same in 1.3.0 as in the screenshot. |
| `guide-settings-row` | iPhone | Superseded | The text of the Live Activity row above it has changed. |
| `interval-start-behind` | iPhone | Redrawn, 1.3.0 |  |
| `interval-start-settings` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `ipad-astro` | iPad | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `ipad-astro-countdown` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-astro-paused` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-astro-running` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-astro-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-auto` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-ax-camera` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `ipad-ax-q` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `ipad-ax-settings` | iPad | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `ipad-camera-denied` | iPad | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `ipad-camera-unavailable` | iPad | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `ipad-capturing` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-clean` | iPad | Superseded | Show Controls is a round C (#439). |
| `ipad-closeup` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-compare` | iPad | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `ipad-dial-focus` | iPad | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `ipad-dial-wb` | iPad | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `ipad-exposure` | iPad | Superseded | The dial is redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `ipad-failure` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-first-run` | iPad | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `ipad-focus-lock` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-format` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-front` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-interval` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-interval-dimmed` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-interval-paused` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-interval-running` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-interval-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-live-activity` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `ipad-manual` | iPad | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `ipad-more-menu` | iPad | Superseded | The last button of the readout row opens the Manual Tools sheet; there is no menu. |
| `ipad-night` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-paused` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-permission-camera` | iPad | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `ipad-permission-location` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-permission-photos` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-photo-details` | iPad | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `ipad-pills` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-portrait-auto` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-portrait-manual` | iPad | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `ipad-portrait-q` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-portrait-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-preset-delete` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-preset-save` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-presets` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-presets-light` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-pro-tools` | iPad | Superseded | "Pro Tools" is named Manual Tools in the app; sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `ipad-processed` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-processed-hidden` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-processing-note` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-q` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-q-manual` | iPad | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `ipad-q-menu` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-q-night` | iPad | Superseded | The manual controls are redesigned (#442). Manual Controls is a round A or M beside the picture (#439). |
| `ipad-rtl` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-rtl-q` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-rtl-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-saved-signed` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-settings-light` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-settings-night` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-settings-night-on` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-settings-page` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-settings-search` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-slide-over` | iPad | Redrawn, 1.3.0 |  |
| `ipad-split-half` | iPad | Redrawn, 1.3.0 |  |
| `ipad-split-half-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-split-third` | iPad | Redrawn, 1.3.0 |  |
| `ipad-stage-small` | iPad | Redrawn, 1.3.0 |  |
| `ipad-stage-small-settings` | iPad | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `ipad-starting` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `ipad-timer-menu` | iPad | Superseded | The selected word opens the Self-Timer sheet; there is no menu. |
| `ipad-timer-running` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-too-close` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `ipad-viewer` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `ipad-viewer-fallback` | iPad | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `ipad-viewer-portrait` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `keep-screen-dimmed` | iPhone | Redrawn, 1.3.0 |  |
| `keep-screen-dimmed-night` | iPhone | Redrawn, 1.3.0 |  |
| `keep-screen-row` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `keep-screen-row-night` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `landscape-astro` | iPhone | Redrawn, 1.3.0 |  |
| `landscape-auto` | iPhone | Redrawn, 1.3.0 |  |
| `landscape-manual` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `landscape-q` | iPhone | Redrawn, 1.3.0 |  |
| `landscape-settings` | iPhone | Superseded | Camera rows are the 1.0.0 drawing with an Astro word in the strip; sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `landscape-sheet` | iPhone | Superseded | Camera rows are the 1.0.0 drawing with an Astro word in the strip. |
| `launch-a` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-appearance` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-b` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-b-duo-inner` | iPhone Duo | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-b-duo-outer` | iPhone Duo | Superseded | Camera rows are the 1.0.0 drawing. |
| `launch-b-ipad-landscape` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-b-ipad-portrait` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-b-sideways` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-b-small` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-c` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-handoff-a` | iPhone | Redrawn, 1.3.0 |  |
| `launch-handoff-b` | iPhone | Redrawn, 1.3.0 |  |
| `launch-handoff-c` | iPhone | Superseded | Shows an option for the launch screen that was not chosen. |
| `launch-handoff-first-run` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-handoff-lock` | iPhone | Redrawn, 1.3.0 |  |
| `launch-handoff-night` | iPhone | Redrawn, 1.3.0 |  |
| `launch-mark` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-pair-duo-inner` | iPhone Duo | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `launch-pair-duo-outer` | iPhone Duo | Redrawn, 1.3.0 |  |
| `launch-pair-ipad-landscape` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `launch-pair-ipad-portrait` | iPad | Superseded | Manual Controls is a round A or M beside the picture (#439). |
| `launch-pair-largest` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `launch-pair-sideways` | iPhone | Redrawn, 1.3.0 |  |
| `launch-pair-small` | iPhone | Redrawn, 1.3.0 |  |
| `launch-today` | iPhone | Superseded | Shows the launch before the launch screen was designed. |
| `light-meter-calibration` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `light-meter-held` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `light-meter-iso` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `light-meter-live` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `light-meter-setting` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `light-meter-spot` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `light-meter-too-dark` | iPhone | Screenshot, 1.3.0 | Added: Simulator screenshot. |
| `live-activity-island` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `live-activity-lock` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `live-activity-night` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `lock-camera` | iPhone | Redrawn, 1.3.0 |  |
| `lock-settings` | iPhone | Superseded | The camera behind it is redrawn; the sheet or Settings page on top differs from the app’s. |
| `manual-aperture` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `manual-focus` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `manual-iso` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `manual-more` | iPhone | Superseded | The last button of the readout row opens the Manual Tools sheet; there is no menu. |
| `manual-night` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `manual-pro-tools` | iPhone | Superseded | "Pro Tools" is named Manual Tools in the app; sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `manual-shutter` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `manual-wb` | iPhone | Superseded | The manual controls are redesigned (#442). |
| `night-search-empty` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `night-search-largest` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `night-search-rest` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `night-search-rtl` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `night-search-states` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `night-search-typing` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `permission-camera` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `permission-location` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `permission-photos` | iPhone | Redrawn, 1.3.0 |  |
| `q-auto` | iPhone | Redrawn, 1.3.0 |  |
| `q-fewer` | iPhone | Redrawn, 1.3.0 |  |
| `q-long-language` | iPhone | Superseded | The app ships in English only, and the Quick Menu has other tiles. |
| `q-manual` | iPhone | Redrawn, 1.3.0 |  |
| `q-menu` | iPhone | Redrawn, 1.3.0 |  |
| `q-night` | iPhone | Redrawn, 1.3.0 |  |
| `q-states` | iPhone | Redrawn, 1.3.0 |  |
| `rtl-camera` | iPhone | Redrawn, 1.3.0 |  |
| `rtl-q` | iPhone | Redrawn, 1.3.0 |  |
| `scope-camera` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `scope-camera-auto` | iPhone | Redrawn, 1.3.0 |  |
| `scope-camera-largest` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `scope-camera-light` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `scope-camera-long` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `scope-camera-manual` | iPhone | Redrawn, 1.3.0 |  |
| `scope-camera-night` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `scope-camera-rtl` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `scope-camera-voiceover` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `scope-page` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `scope-page-largest` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `scope-page-manual` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `scope-page-night` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `scope-page-rtl` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `scope-pattern` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `scope-q-auto` | iPhone | Redrawn, 1.3.0 |  |
| `scope-q-manual` | iPhone | Redrawn, 1.3.0 |  |
| `scope-settings-root` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-about` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-accessibility` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-changed` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-copies` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-copies-none` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-details` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-details-default` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-details-largest` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-fast-shutter` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-formats` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-honesty` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-largest` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-light` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-location-denied` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-long-language` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-long-language-page` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-night` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-overlays` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-photo-size` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-root` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-rtl` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `settings-search` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-search-camera` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-search-empty` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `settings-search-reset` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `sheet-astro` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-compare` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn; text has the short name "nope." where the app's texts use the full name. |
| `sheet-format` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `sheet-format-copy` | iPhone | Superseded | Sheet bar (close or back circle, centered title, Help circle, checkmark Done) is not drawn. |
| `sheet-interval` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `sheet-interval-time` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-expanded` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-full` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-largest` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-location` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `sheet-photo-details-middle` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-night` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-processed` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-rtl` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-sideways` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-signature` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-tags` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-tags-heif` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-photo-details-tags-open` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `sheet-preset-delete` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `sheet-preset-save` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `sheet-presets` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `sheet-presets-applied` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `sheet-processing-note` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `siri-results` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `site-404` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-accessibility` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-home` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-home-before` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-home-large-text` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-home-light` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-home-phone` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-privacy` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-privacy-dark` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-privacy-print` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-support` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `site-support-dark` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `spacing-pro-max` | iPhone | Redrawn, 1.3.0 |  |
| `spacing-small` | iPhone | Redrawn, 1.3.0 |  |
| `spacing-standard` | iPhone | Redrawn, 1.3.0 |  |
| `store-ipad-01` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-ipad-02` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-ipad-03` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-ipad-04` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-ipad-05` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-ipad-06` | iPad | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-01` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-02` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-03` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-04` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-05` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-06` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-07` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-08` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-09` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-iphone-10` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-watch-01` | Apple Watch | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-watch-02` | Apple Watch | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-watch-03` | Apple Watch | Superseded | No screenshot of this state to redraw it from; not compared. |
| `store-watch-04` | Apple Watch | Superseded | No screenshot of this state to redraw it from; not compared. |
| `summary-largest` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `summary-night` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `summary-processed` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `summary-raw` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `summary-rtl` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-controls-hidden` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-details` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `viewer-fallback` | iPhone | Superseded | Text has the short name "nope." where the app's texts use the full name. |
| `viewer-largest` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-lock` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-new-photo` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-night` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-not-saved` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-paging` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-processed` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-rtl` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-several` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-sideways` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-transition` | iPhone | Redrawn, 1.3.0 |  |
| `viewer-transition-reduce-motion` | iPhone | Redrawn, 1.3.0 |  |
| `viewer-unsigned` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `viewer-zoomed` | iPhone | Superseded | No screenshot of this state to redraw it from; not compared. |
| `watch-40mm` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-40mm-warning` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-49mm` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-access-off` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-always-on` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-busy` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-cancelled` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-connecting` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-countdown` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-delay` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-failed` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-german` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-german-delay` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-german-warning` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-largest` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-largest-countdown` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-largest-delay` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-no-access` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-no-camera` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-not-running` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-not-taken` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-ready` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-rtl` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-rtl-delay` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-saved` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-several-signed` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-several-unsigned` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-signed` | Apple Watch | Superseded | The watch app was redesigned (see the redrawn watch figures). |
| `watch-taking` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-unreachable` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
| `watch-update` | Apple Watch | Matches | Redrawn for 1.2.0 from the watch UI tests; the watch’s screens for photos are the same in 1.3.0. |
