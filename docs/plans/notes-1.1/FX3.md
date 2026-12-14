# Group FX3: the last fixes of 1.1.0

Branch `n110-FX3`, from `int-1.1.0` at `6260c6ab`, after groups FX1 and FX2.

## What changed

1. **Take Photo first** (owner, 2026-12-07). In the shutter row the shutter has an accessibility
   sort priority inside the row's container, so VoiceOver reaches Take Photo before the photos
   button (Open Photos or Last Photo) and Q. Nothing visible moves; the control column (iPad,
   landscape) already reads the shutter before the photos button. The accessibility tree on
   `int-1.1.0` already listed Take Photo first (checked by running the new test on a build
   without the change), so the priority makes the order explicit rather than changing it. Test:
   `testVoiceOverReadsTakePhotoBeforeThePhotosButton` (default and largest text size, after a
   photo, Lock Screen camera).
2. **One "Settings" with Q open.** While Q's panel is open beside the column layout's gear
   button, the gear is named "App Settings" (VoiceOver and Voice Control); Q's row keeps
   "Settings", the word it shows. The gear shows no text, so nothing visible changes. "Open
   Settings" was not used: it names the buttons that open the system Settings app. Test:
   `testQuickMenuOpenNamesOneControlSettings`.
3. **Picture tests.** The 37 iPhone and 5 watch picture tests of the pictures FX2 removed are
   deleted, with their 37 lines in `scripts/ui-test-shards.txt`. `underMinimumTargets` keeps its
   four controls (owner: 1.2), but no picture 1.1.0 keeps names one, so none is measured now.
4. **Share: background only** (owner, 2026-12-07). The share ends when the app goes to the
   background, not when it becomes inactive; a brief inactive state (Control Center, a system
   alert, a share extension's prompt) leaves the share open, and the privacy cover still covers
   the share step. Tests: `testTheShareSheetClosesWhenTheAppGoesToTheBackground` (in place of
   `testTheShareSheetClosesWhenTheSceneIsNotActive`) and `testABriefInactiveSceneDoesNotEndTheShare`.
   No manual topic described the old behavior.
5. **Shortcut waits.** Every test of a request's whole wait runs the model on `ManualClock`
   and expects the exact capped length (20 s, or 19 s after a 1 s countdown).
6. CHANGELOG, README status, `docs/PRIVACY.md` and `docs/TESTING.md` (the two gallery launch
   arguments, the picture test count) as the coordinator listed.
