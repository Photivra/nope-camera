# Group FL: two front cameras, and the iPhone Duo's front cameras (items 33 and 34)

Branch `n110f-FL`, on top of `n110f-LL` (`f153140a`), because both change `LensCatalog.swift`,
`CameraDeviceDescription.swift` and `Lens.swift`. Design: Fable's front lens design of
2026-12-09 with the owner's decisions 1 to 6 (summarized below). Evidence: the front lens probe
of an iPad Air (5th generation), 2026-12-09, and the crop check below.

## What the probe found

- Discovery asked for the wide angle, ultra wide and telephoto types at any position, and every
  chooser took the first front lens, so on the iPad Air (5th generation) the app always used
  'Front Camera' (the wide angle device: 3088 × 2316 at most, `videoFieldOfView` 62.84°,
  `displayVideoZoomFactorMultiplier` 1.0). 'Front Ultra Wide Camera' (4032 × 3024, 83.32°,
  multiplier 0.5) couldn't be reached from any control. Both are physical, f/2.4, fixed focus,
  without RAW.
- iPhone Duo: Apple's article "Choosing a camera by the direction it faces" says the wide angle
  and ultra wide types return the *virtual* front camera there (`isVirtualDevice` true), and the
  physical front cameras are `builtInOuterUltraWideCamera` and `builtInInnerUltraWideCamera`
  (iOS 27.1, `AVCaptureDevice.h`). The app asked for neither and drops virtual devices, so by
  that documentation it found no front camera on the Duo. Checked by reading the code and the
  documentation (decision 4): the Simulator has no camera and no Duo was available.

## The owner's decisions

1. Offer both front lenses where the hardware reports two or more physical front cameras with
   different system names; decided from what the device reports, with no model table.
2. The default front lens stays 1×.
3. Confirm the crop with two photos on the iPad before the manual says "crop"; otherwise it says
   only "smaller photo".
4. iPhone Duo: verify, then fix discovery in 1.1 with the outer and inner types; Fable decides
   whether following the direction each camera faces fits 1.1.
5. Siri and Shortcuts get a Front Ultra Wide lens choice; existing shortcuts with Front keep
   meaning the default front lens.
6. The manual's Lenses topic explains which devices show two front cameras, why, and how they
   differ; Quick Start and Help search follow.

## What was built

- **Capture:** `CameraDeviceDescription` carries `displayVideoZoomFactorMultiplier` and two new
  device types, `outerUltraWide` and `innerUltraWide`, compared by raw value so the app, which
  supports iOS 26, needs no availability check outside `SystemCaptureHardware`.
  `DeviceType.discoveryTypes(includesDuoTypes:)` lists the types to discover; the hardware adds
  the Duo types from iOS 27.1.
- **Catalog:** `LensCatalog.frontMagnifications(_:)` names front lenses by their own multiplier,
  rounded to 0.1, only with two or more front cameras whose multipliers are present, finite,
  above 0 and different; a rear virtual camera never names a front lens. Front lenses sort after
  the rear ones, by name. The Duo's outer and inner cameras are front lenses whatever position
  they report.
- **Rules in `NopeCore`:** `Lens.frontChoices(in:)`, `Lens.defaultFront(in:)` (the 1× front
  lens), `Lens.frontUltraWide(in:)`, `Lens.isFrontUltraWide`, and `CameraSwitch`: Switch Camera
  goes to the front lens last used (1× at first) and back to the rear lens last used, and the lens
  group shows the front lenses while one is in use. `DeviceCapabilities.defaultLens` never starts
  on the front ultra wide. Presets already matched by the nearest magnification within a kind; a
  preset without a front magnification is read as 1 and lands on 1×.
- **Siri and Shortcuts:** `ShortcutLens` replaces `Lens.Kind` in the requests and in
  `ShortcutOutcome.lensSelected`; `.front` is the default front lens and `.frontUltraWide` the
  wider one. `PhotoLens.frontUltraWide` ("Front Ultra Wide") is added after the existing cases,
  whose stored raw values don't change, with its question phrase ("the front ultra wide camera")
  and answer ("Now using the front ultra wide camera."). Every request still goes through the
  Assistant Access check.
- **Interface:** the lens group shows 0.5× and 1× in the rear buttons' style, each with "No RAW"
  where it applies, while a front lens is in use; VoiceOver names "Front Ultra Wide" and "Front"
  with the zoom names as values, the selected trait and the no-RAW hint; Voice Control takes the
  number and the name; the viewfinder says "Lens: Front Ultra Wide." Switch Camera keeps its
  place. Pinch stays rear-only. The viewer and Photo Details name a front lens rather than
  showing "1×", which would read as the rear wide camera. Photo Size lists both front lenses by
  name. On a device with one front camera nothing changes (superseded on 2026-12-14: see "No
  lens buttons on a single front camera" below).
- **Quick Start:** page 4 says how to choose a front camera on a device with two.
- **Manual:** the Lenses topic, below.

## Direction tracking on the iPhone Duo (decision 4)

Ruling, proposed by the builder for Fable's sign-off at review: **out of 1.1** (backlog #268);
the front camera follows the display without it, as described below under "The front camera
follows the display". Reasons:

- `AVCaptureDeviceDirectionCoordinator` is in AVKit and reports directions relative to a
  `UIView`; it belongs in the app or interface layer and would need a new path into `NopeCore`'s
  lens choice, which `NopeCapture` can't host (it imports neither UIKit nor AVKit).
- It can't be verified: no Duo device is available, the Simulator has no camera, and on a device
  with one display the coordinator calls its handler once and never again (Apple's article), so no
  other device exercises it.

What 1.1 does without it: the Duo's two physical front cameras are discovered as front lenses,
and the one beside the display the app is shown on is used. Whether their multipliers differ
(and so whether the lens group offers both), which one Switch Camera opens on each display, and
whether it faces the person, are recorded as a device check (`docs/TESTING.md`, "iPhone Duo
(foldable) on a device"). This is an assumption until a Duo is measured.

## The front camera follows the display (owner decision, 2026-12-11)

In 1.1 the front camera matches the display the app is shown on: the outer front camera
(`builtInOuterUltraWideCamera`) on the outer display, the inner one on the inner display. The
direction coordinator stays out of 1.1 (backlog #268); the app reads its own view hierarchy
instead.

- **Which display:** `NopeUI`'s `CameraDisplay` reads the hinge of the camera screen's view
  hierarchy (SwiftUI `onHingeChange`, iOS 27.1): closed means the outer display, partly or fully
  open the inner display, no hinge a device with one display. The evidence is Apple's
  documentation: "Choosing a camera by the direction it faces" says opening or closing the
  device moves the app to the other display, and "Preparing your app for iPhone Duo" describes
  "the outer display, fully open or folded inner display". On iOS 26 to 27.0 there is no hinge
  and nothing changes. The app target applies it (`FollowsDisplay`); in Debug builds
  `-NopeSimulatedDisplay outer|inner|outer,inner` stands in for it. The Lock Screen camera
  (`NopeCaptureExtension`) doesn't follow the display.
- **The rule, in `NopeCore`:** the catalog marks the outer and inner cameras with
  `Lens.display` (`NopeCapture` passes no UIKit value). The interface sends
  `CameraIntent.setDisplay(_:)`; `CameraModel.display` holds it. `Lens.defaultFront(in:display:)`
  and `CameraSwitch.target(…display:)` take the front camera beside the display, ahead of the
  front lens used last; `CameraSwitch.lensFollowing(display:lenses:selected:)` changes a front
  lens beside the other display to the one beside this display when the display changes, when
  the lens can be changed; Siri and Shortcuts' Front uses the same rule.
- **Tests:** `FrontLensTests` (the rule, the model and Siri with fake lenses), `LensCatalogTests`
  (the display marks), `CameraDisplayTests` in `NopeUITests` (the hinge reading), and
  `DuoFrontCameraUITests` with the simulated `duo` scenario (Switch Camera on each display, and
  the front camera following a change of display). On the iPhone Duo Simulator (iOS 27.2),
  launched closed, `testOnTheDuoSimulatorTheClosedHingeTakesTheOuterFrontCamera` checks that the
  real hinge picks the outer camera; opening it there needs the Simulator's posture control.
- **Limits:** a display change while the lens can't change (`CameraModel.canChangeLens`: a
  burst, a bracket, a series, a countdown) is recorded but not followed until the next change;
  the Lock Screen camera doesn't follow the display; if the two front cameras' multipliers
  differ, the lens buttons offer both, and a front camera picked by hand stays until the next
  change of display.
- **Unverified on a real Duo:** that the hinge status matches the display the app is on in every
  pose, that the outer and inner cameras face the person using each display, and what the camera
  does while it changes. These are part of `docs/TESTING.md`, "iPhone Duo (foldable) on a device".

## No lens buttons on a single front camera (owner decision, 2026-12-14)

This supersedes "On a device with one front camera nothing changes" above. While a front lens is
in use and the device offers no choice of front lens (one front camera, or the iPhone Duo's two
unnamed ones), the lens buttons are hidden, as in the built-in Camera app; before, they kept
showing the rear lenses with none selected. With two or more front lenses the group shows them as
before; the rear is unchanged.

- **Rule:** `CameraSwitch.lensGroup(lenses:selected:)` returns `Lens.frontChoices(in:)` while a
  front lens is in use, so an empty group when there is no choice.
- **Interface:** `CameraReadyView.lensButtons(isVertical:)` keeps the group in its place, drawn
  with the rear lenses but unseen and inert, so Manual Controls, Switch Camera, the shutter and Q
  don't move. `accessibilityHidden` alone left the buttons in the tree XCTest reads in the stacked
  lens row (iPhone Simulator, iOS 27.2), so they leave it through `HiddenFromAssistiveTechnologies`,
  as the Settings button does under Q; that replaces the group when they hide or return, so a lens
  haptic on that change fires from the helper instead of the group.
- **Tests:** `FrontLensTests`; `testOneFrontCameraHidesTheLensButtons` (frames unchanged upright,
  on the iPhone sideways and at XXXL, with the audit); `testFullAutoShowsOnlyTheDefaultControls`;
  `DuoFrontCameraUITests` (simulated cameras only; not yet checked on an iPhone Duo).

## Crop check (decision 3)

Measured on 2026-12-11 on the iPad Air (5th generation), meeting the conditions above: both front
lenses report a 1.65 mm focal length, 1× is 28 mm and 0.5× 19 mm in 35 mm terms, and at the
largest sizes 1× is 3088 / 4032 = 0.766 of 0.5×'s width (docs/TESTING.md, "Two front cameras on a
device"). The Two front cameras topic now says 1× is a crop of the wider front camera's picture,
for this iPad. The plan before the measurement follows.

Not measured yet (2026-12-10). A local probe (a UI test, never committed) takes one photo with each front lens
at its largest size on the iPad Air (5th generation) and reads `FocalLength`,
`FocalLengthIn35mmFilm` and the pixel size from Photo Details. Its run on 2026-12-10 couldn't
start because the iPad was locked (Xcode: "Unlock … to Continue"). So, following decision 3, the
manual says only that 1× sees a narrower part of the scene and takes a smaller photo, from the
probe's field of view and sizes, and never "crop". If the check confirms the crop (the same
focal length, a larger 35 mm equivalent at 1×, and 1× about 0.77 of 0.5×'s width), the Two front
cameras topic may say so.

## Tests

- `FrontLensCatalogTests` (new, in `LensCatalogTests.swift`): the iPad Air's cameras give 0.5×
  then 1× of kind front after the rear lens; one front camera has no name; a virtual front
  camera is dropped; a missing, equal (also after rounding), non-finite, zero or negative
  multiplier gives no choice; rounding; a rear virtual camera never names a front lens; the Duo
  types are front lenses. `DeviceMappingTests`: the raw values match the SDK's constants, and
  discovery asks for the Duo types only when told to.
- `FrontLensTests` (new): the choice, the default front lens, the front ultra wide, the starting
  lens, Switch Camera returning to the last front and rear lens, the lens group, `ShortcutLens`,
  Switch Lens and Take Photo with Front and Front Ultra Wide, a device without a front ultra wide,
  Set Photo Size for the front ultra wide, and presets across the two front lenses including a
  1.0 preset and one without a magnification.
- `FrontLensUITests` (new, iPhone and iPad): the front buttons only on the front camera, the
  selected trait and values, Switch Camera both ways, "No RAW" upright and sideways, the largest
  text size, Siri and Shortcuts, Quick Start, each with the audit.
- Changed: `ShortcutTests`, `IntentContentTests`, `AssistantAccessTests` (`lens:` for `lensKind:`).

Before the change, the new tests don't compile against `f153140a` (138 errors: no `CameraSwitch`,
`ShortcutLens`, `displayVideoZoomFactorMultiplier` or front lens helpers).

## Strings added

App (`App/Shared/Localizable.xcstrings`): "Front Ultra Wide", "the front ultra wide camera",
"Now using the front ultra wide camera.". Interface (`Sources/NopeUI/Resources/Localizable.xcstrings`):
"Front Ultra Wide", and Quick Start's two new page 4 sentences. No new Honesty string: the
"No RAW" line and its hint are reused. The manual's new text goes through the Honesty review.
