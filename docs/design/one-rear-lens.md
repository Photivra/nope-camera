# The camera screen on a device with one rear lens

Status: accepted 2026-12-25 (the maintainer's decision), for 1.3.0. It replaces the lens label of 1.2.0 (issue 302, decision 172) and the rule that the one rear lens is a button while the front camera is in use.

Evidence note: everything below about the code was read from the code. Nothing here was built or tried on a device; section 5 lists the checks.

## 1. The problem

Seen in 1.2.0 on an iPad with one rear lens:

- While the rear lens was in use, the lens group's place showed "1×" as text on a backing. On a theme's colored control column the backing reads as a faint button, although it is information.
- While the front camera was in use, the same place showed "1×" as a button, not selected, that returned to the rear lens. Switch Camera does the same, so the place changed shape for a second way to do one thing.
- The app has no digital zoom ([pinch-lens.md](pinch-lens.md)), and a lens's number compares it with the rear wide lens. With one rear lens, "1×" compares the lens with itself.

## 2. The rule

A device with one rear lens shows **nothing in the lens group's place**, while the rear lens is in use and while the front camera is in use (`LensGroupContent`).

- **Switch Camera is the one camera control.** It goes to the front camera and back, and is selected while the front camera is in use, as before (issue 295).
- **Two or more rear lenses:** unchanged. The lens buttons are shown, and stay, none selected, while the front camera is in use.
- **A choice of front lenses** (`Lens.frontChoices`): unchanged; that group has two or more lenses.
- **Before the lenses are known:** unchanged.

What the label said is still said elsewhere:

| Fact | Where it is |
| --- | --- |
| The lens in use | The viewfinder's VoiceOver value ("Lens: Wide. ..."), unchanged |
| The lens has no RAW | The format status at the top of the camera and the Processed marker, unchanged |

## 3. The layouts

- **Column (iPad, the iPhone Duo's inner display, wide windows):** the group takes no place. Manual Controls follows Settings, with the column's usual 8 points between them.
- **Stacked (iPhone), upright and sideways:** the lens row keeps its height, so the picture keeps its size. Manual Controls is at the leading end and Switch Camera at the trailing end; the middle is empty. With more room, Manual Controls keeps its full capsule where it shortened before.
- **Stacked, with the Photo and Video button:** Switch Camera sits 8 points (`NopeSize.targetGap`) before the Photo and Video button at the trailing end (`VideoLensRow.origins`), instead of halfway between the row's middle and that button.
- **Scrolling (accessibility text sizes):** unchanged. The lens rows list the rear lens and the front camera.

Nothing changes place between the rear and the front camera.

## 4. Accessibility

- No element is added. The static text "Wide, 1×" of 1.2.0 is removed with the label; VoiceOver reads the lens from the viewfinder.
- Manual Controls and Switch Camera keep their 44-point targets and their names.
- Show No RAW on Lens Buttons (issue 267) has nothing to change on the camera of such a device, except in the lens rows at the accessibility text sizes.

## 5. Tests and checks

- Unit: `LensGroupContentTests` (the rule), `VideoControlsTests` (the row with the Photo and Video button).
- UI: `testOneRearLensShowsNoLensGroup`, `testOneRearLensInNightModeAndRightToLeft` (the `noRAW` scenario), each with the audit.
- To check on a device: an iPad and an iPhone with one rear lens, both orientations, a theme with a colored column, and the row with the Photo and Video button.
