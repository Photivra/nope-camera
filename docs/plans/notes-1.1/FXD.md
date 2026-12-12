# Group FX-D: three UI tests that failed on a real iPad

Branch `n110f-FXD`, from `int-1.1.0` at `1857e02f`. Items 37, 38 and 39 of the 1.1 device
findings: three tests that failed on a real iPad Air (5th generation, 820 × 1180 points, the
size of the iPad Air 11-inch (M4) Simulator) and were not recorded as failing on the Simulator.
Run there at `1857e02f`, items 38 and 39 fail on the Simulator too. All three were test defects;
no app code changed, so there is no CHANGELOG line and no manual change.

## What changed

1. **Closing the share sheet (item 37, `ShareCopyUITests.closeShareSheet`).** The test tapped
   the app at a fixed point, 22% down the screen, to close the sheet, with Escape as a fallback.
   The share popover on iPad is centered on Share…; on the device the system's people row makes
   it taller, so its top edge was at 259.5 points, 22% of 1180, and the tap landed on the
   popover. Escape needs a hardware keyboard. Six share tests failed there; the same six passed
   on a real iPhone at `1857e02f`, so the cause is the iPad's popover. On the iPad Simulator,
   without the people row, the popover's top is at 337 points, below the old tap.
   - The tap point is now computed from the sheet's own frame: the share sheet's debug record
     (`ShareSheetAnchor`) sits at the top-left corner of the sheet's view, and the tap goes 44
     points above it, mid-width, or, when that would be in the status bar's strip, beside it.
     With no room either way the test fails and logs both frames; it doesn't guess.
   - Measured on the device: the record's corner at (320, 259.5), the popover's top-left corner
     in the device's screenshot; the tap at (410, 215.5) closed the sheet on the first try in
     every test.
   - Escape is gone. After the tap the test asserts that the record is gone, that no popover's
     dismiss region is left, that Share… is hittable again and that the viewer is still open.
   - The location confirmation's popover, which on iOS 27.2 has no Cancel on iPad or on iPhone,
     is closed by a tap computed the same way from the frame of its title and Share button.
2. **The height-limited banner's action (item 38, `NoticeGalleryUITests`).**
   `scrollNoticeGallery` stops once an element is hittable, which needs only its middle on
   screen. On the device the gallery's scrolling banner was found with no swipe at all, its top
   at about 1103 of 1180 points, so Try Again, under its words, was below the screen's edge.
   - Not a layout fault: the banner draws its words and its action inside one scroll view of
     height `min(content, limit)` (`NoticeForms.swift`), so the action is either inside the box
     or reached by scrolling the words, as design 3.5 says. Only the Debug gallery uses the
     limit (docs/design/NOTICES.md). Whether the words fit depends on the width too: at the
     default size they fit on the iPad, and on the iPhone 18 Pro Simulator they need about 133
     points, so the banner fills its limit with Try Again partly below the box until scrolled.
   - The new `scrollNoticeGalleryWhole` scrolls until the whole banner is on screen, with held
     drags of the missing distance plus 16 points (the page's pan took about 14 points of each
     drag before it moved, measured on the device), at least 30 points long, started away from
     the banner so its own scroll view doesn't take them. Where the banner fills its limit, the
     test scrolls the words inside it. Then, on every device and text size, it checks that Try
     Again is wholly inside the banner's frame and hittable. `scrollNoticeGallery`'s comment now
     says "hittable", which is what it checks.
3. **The drive words during a countdown (item 39, `DisabledContrastUITests`).** On iPad, and
   wherever the switch is drawn over the picture, it is set aside while a countdown or series
   runs and the running card takes its place (decision 107 (a), `CameraReadyView`, in the
   column layout). The test, written before that change, looked for three disabled drive words
   and found none.
   - The column layout is chosen by the window's size, so the iPad Simulator takes the same
     branch. At `1857e02f` the test fails on the iPad Air 11-inch (M4) Simulator as on the
     device (0 words, not 3), and so does item 38's test, at the same line as on the device.
   - iPhone: unchanged, plus a check that the switch is shown.
   - iPad: the switch is gone, the countdown's card is 8 points above the picture's lower edge
     with "Photo in" and an enabled, hittable Cancel on it, and Cancel is held to the text floor,
     4.5:1, and in Night Mode to red and black only. Disabled drive words stay measured in the
     button gallery on iPad (`testDisabledButtonTypesMeetTheFloor`).

## Tests

The nine tests that close the share sheet (eight in `ShareCopyUITests`, and
`testNothingIsLeftAfterAShare`), both notice gallery tests and
`testDisabledLensesMeetTheFloorDuringACountdown`:

- **Real iPad Air (5th generation), iPadOS 27,** with this group's final test code before the
  merge of `int-1.1.0` at `7082fc28` (the merge changes the viewer; not yet run on the device
  after it): 11 passed. `testNothingIsLeftAfterAShare` closed the sheet and then failed its
  container scan on a file, `tmp/dvprobe.log`, that an earlier on-device probe left in the app's
  container on 2026-12-09, before this change. Cancel Timer measured 13.76:1, and 5.10:1 in
  Night Mode.
- **iPad Air 11-inch (M4) Simulator, iOS 27.2,** after the merge: 12 of 12 passed.
- **iPhone 18 Pro Simulator, iOS 27.2,** after the merge: 12 of 12 passed.
