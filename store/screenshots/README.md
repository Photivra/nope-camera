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

## How the tool tells files apart

The App Asset Library keeps no checksum of an uploaded file, so the tool names each asset it
uploads `<file name> sha256:<the file's SHA-256>`. A compare reads those names back: a row is the
same when App Store Connect shows the same files, by name and SHA-256, in the same order. A
picture placed by hand has no such name, so its row shows as different until it is published
from here.
