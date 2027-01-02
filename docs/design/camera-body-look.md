# Camera Body Look

Status: design accepted 2027-01-01 (the maintainer's decisions, issue 449), for 1.3.0 (planned for 1.4.0 until the maintainer moved it on 2027-01-01). The Simulator pictures of iPhone, iPad and iPhone Duo are approved (2027-01-01); nothing is checked on a device (section 7).

Camera Body Look draws the camera screen as a camera's body, in the chosen theme's colors: brushed metal, a textured area under the main controls, and buttons set flush into it. It starts on for new installs, and off for a person who updates. It changes only how the camera screen looks: no control moves, and nothing about a photo or video changes.

## 1. The switches

Both are at the top of the Appearance sheet.

| Switch | At first | Shown |
| --- | --- | --- |
| Camera Body Look | On for a new install; off after an update | Always |
| Show Logo | On | While Camera Body Look is on |

Presets save both. A preset saved before 1.3.0 leaves them as they are (`SettingsPresets.olderPresetsKeep(_:)`). Factory Defaults turns both on, as on a new install.

A person who updates keeps the flat screen until they turn the look on: the app stores that choice once (`NopeStoredDataUpdates`). So does the Lock Screen camera while its copy of the settings is still an earlier version's.

## 2. The surfaces

- **The plate** is brushed metal: everything outside the picture that isn't the main controls' area.
- **The grip** is the texture: the rows under the picture on an upright iPhone, and the column beside the picture on an iPad and an iPhone Duo. The texture is pebbled leather: rounded pebbles about 7.5 points wide, packed together, with darker creases between them. The only text directly on it is Video's format line on an upright iPhone.
- **The picture, and everything over it, stays flat**, selected controls included.
- An iPhone held sideways is the upright screen turned, so its surfaces turn with it.

Where the plate ends there is a polished line and a dark gap, 0.67 points each (two pixels at three pixels a point). Where the grip touches the picture there is a soft seam. On an iPad the plate goes on for 7 points between the picture and the grip, which keeps the shutter clear of the grip's edge.

`NopeSkinLayout` works the surfaces out from the picture's frame and the place of the controls.

## 3. The controls on the body

- A button is a brushed-metal face in a recess of 1 point, with an even edge. Selected, it has the metal's color; otherwise the theme's button fill, brushed at half strength.
- The lenses and the drive modes lie in a track. Only the selected one has a face. It lies on top of the track: its edge meets the track with no gap, and a soft shadow shows under its lower edge (the maintainer's decision of 2027-01-02).
- The shutter has a metal ring and a disc brushed in circles. The record disc stays flat red in the metal ring; recorded in the theme's color, it is metal.
- A disabled control keeps the flat disabled colors.
- Nothing follows the device's motion, and nothing is animated that wasn't before.

## 4. Colors and contrast

The colors are worked out from the theme (`NopeSkinPalette`), and unit tests check them for every theme the app provides: 7:1 for text on the plate, on the grip and on metal, worked out at the lightest and darkest place of the light with the strongest line of the grain on it, so no pixel behind a letter falls below it. For that the metal's grain is cut off at 1.5 standard deviations (`METAL_LIMIT` in `scripts/build-skin-textures.py`) and the leather's amounts are held to full light and full shade; a strength in `SkinConfig.swift` is the opacity of the strongest line. The UI test of the metal buttons measures every pixel of the face around the letter, without leaving a line out. In the themes between light and dark the plate, and a little more the grip, are moved away from the text color for it (`gripBody`): the grip's grain is the stronger one. Where the theme's own background isn't dark or light enough as a label on metal, the label is moved toward black or white until it is. Custom colors are drawn as chosen and not checked.

**Night Mode and Increase Contrast draw the flat screen.** The switch stays on.

## 5. The logo

The wordmark is etched into the plate where a row or a band has free room, and is left out everywhere else. Nothing moves or shrinks for it, a state pill in its row takes its place, it stays where it is when an iPhone is turned in Photo, it keeps out of an iPad's row with the time and the signal bars, and there is at most one on a screen. Where the controls start right at the picture (iPhone Duo), it keeps 8 points from them. On the open iPhone Duo, turned, it ends left of the system's time. It reads the same way in right-to-left layouts. It is decoration: assistive technologies don't see it, and the contrast rules for text don't apply to it.

## 6. Room for other skins

The look is the first skin. A skin is a description (`NopeSkinMaterials`, in `App/NopeUI/Configs/SkinConfig.swift`): textures, light, recesses, edges and color rules. The flat screen is the skin without materials. The theme gives the colors, the skin the materials, and the camera screen says only which part lies on the body (`drawsSkin()`). What is stored is the skin's name, and a name that the app doesn't know draws the flat screen. A skin can't move a control.

The textures are three pictures drawn by `scripts/build-skin-textures.py`, which CI draws again and compares.

## 7. Still to check

- An open iPhone Duo and a closed one held sideways: the accessibility audit. The closed one held upright passes.
- On a device: the look itself, frame rate and energy with the look on and off.
- The accessibility pass by hand with the look on.
