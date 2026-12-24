# Picture styles are called LUTs (issue #362)

The maintainer's decision of 2026-12-24, for 1.3.0. 1.2.0 ships with "Picture Styles".

## What keeps the old name, on purpose

- Every name in the code and in the package's stable interface (`PictureStyle`, `PictureStyles`,
  `SaveSettings.storesPictureStyleInRAW`), and `ChoosePictureStyleIntent`, whose name existing
  shortcuts refer to.
- The folder in Application Support, `Picture Styles`: another name would lose the LUTs imported in
  1.2.0. The stored settings' keys, for the same reason.
- `Picture Styles.json`, the settings file of a 1.2.0 backup, is still read. New ones are `LUTs.json`.
- The identifiers of Help topics and headings, because the website's addresses are made from them.

## Two lists

"LUTs" in Settings is for photos. Viewfinder Look keeps its name and says "tables" for its own list,
which previews Log video only (decision V33).

## For group VP (LUTs in HEVC recordings, decision V10)

No recording takes a LUT yet: `VideoFormat.takesPictureStyles` has no caller in the app, and
`NopeApp.viewfinderStyle` is `nil` in Video. The texts say so. When VP is built, change with it:
`PictureStyleVideoNote` and its two sentences in `PictureStylesSettingsView`, the Help topic
`luts-photos-video`, the question about LUTs in `site/content/support.json`, and the Honesty
statement "LUTs Only When You Choose".

## Not compiled yet

Written without a compiler for Apple's platforms, except the `NopeCore` tests named in the commit.
