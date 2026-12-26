# App Store screenshots and app previews

The pictures of the App Store page, which the `store page` workflow compares with App Store
Connect and publishes (`docs/RELEASING.md`, "The store page from CI"; issue #161). What each
picture shows, its caption and how it is captured are in `docs/store/STORE-PAGE-PLAN.md`
(sections 3 to 7); only pictures that follow that plan go here.

## Layout

```
store/screenshots/<locale>/<placement group>/<NN-name>.png
```

- **`<locale>`** is the App Store locale, as in `store/metadata/` (`en-US`).
- **`<placement group>`** is the App Store Connect API's name for a device family, exactly as the
  API spells it, for example `IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE` (iPhone with Dynamic Island,
  large display: 1320 × 2868, 1290 × 2796 or 1260 × 2736). The tool's reference mode (`store-page
  reference`, or the workflow with mode "reference") lists every group and the sizes it accepts;
  the iPad 13-inch and Apple Watch groups are added from that list.
- **Files** show in the order of their names, so name them `01-…`, `02-…`. A PNG or JPEG is a
  screenshot (at most 10 per group, no transparency); a `.mov`, `.mp4` or `.m4v` is an app preview
  (at most 3 per group, 15 to 30 seconds).
- `source/` (if the maintainer adds it) holds the stills the pictures are made from
  (`docs/store/STORE-PAGE-PLAN.md`, section 5); it is not uploaded.

`scripts/check-store.sh` checks every pull request: each folder is a known placement group, each
screenshot is a size its group accepts, and no group holds more than the store allows. The sizes
it accepts are cited in the script.

## Making the iPhone, iPhone Duo and iPad pictures

The captions and the order of these pictures come from one file,
`captions/en-US.json`: each picture's `id`, its `caption`, an optional `second` line, whether it
carries the `wordmark`, and the `sets` it belongs to (`iphone`, `ipad`, `duo`). The site
reads the same file. `scripts/check-store.sh` checks it (the Honesty wording rules included) and checks that each
of those placement groups holds exactly `NN-<id>.png`, in the file's order. The Apple Watch
pictures are the bare screen and have no caption.

1. Capture each screen in the Simulator from the release commit, with the scripted launch
   arguments of `docs/store/STORE-PAGE-PLAN.md`. Wait for the camera screen to show its shutter
   enabled before the first tap (#279). Save each capture with its alpha mask, so the device's
   corners stay round, under the picture's id:

   ```sh
   xcrun simctl io <device> screenshot --mask=alpha <id>.png
   ```

2. Compose each set: the caption band in Inter (`site/assets/fonts`), the wordmark on the first
   picture, and the screen scaled to fill the height under the captions:

   ```sh
   store/screenshots/tools/compose.py --set iphone-large --raw <iPhone captures folder> \
       --out store/screenshots/en-US/IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE
   store/screenshots/tools/compose.py --set ipad-13 --raw <iPad captures folder> \
       --out store/screenshots/en-US/IPAD_13_PROFILE
   ```

   The iPhone Duo's pictures are part of every release from 1.2.0 on (#289). Both displays share
   one group, `IPHONE_DUO_PROFILE`, which holds at most 10 pictures: the five of the captions'
   `duo` set on the outer display (`duo-outer`, 1398 × 2034, 01 to 05), then the same five on the
   inner display (`duo-inner`, 2007 × 2853, 06 to 10). They use the iPad layout. Capture them on
   the iPhone Duo Simulator, closed and then open, and compose both sets into the same folder.

   An alternate capture named `<id>@<variant>.png` is composed into `alternates/` under `--out`, for
   comparison; don't commit that folder.
   The script needs Pillow. Its layout reproduces the 1.1.0 pictures to within a few pixels.

3. Look at every picture before committing it, and run `scripts/check-store.sh`.

The script's tests need Pillow and coverage.py and run at 100% line and branch coverage:
`scripts/test-compose-screenshots.sh`. They are not part of CI.

## How the tool tells files apart

The App Asset Library keeps no checksum of an uploaded file, so the tool names each asset it
uploads `<file name> sha256:<the file's SHA-256>`. A compare reads those names back: a row is the
same when App Store Connect shows the same files, by name and SHA-256, in the same order. A
picture placed by hand has no such name, so its row shows as different until it is published
from here.
