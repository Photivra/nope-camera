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

"LUTs" in Settings is for photos and standard video (HEVC · Processed). Viewfinder Look keeps its name
and says "tables" for its own list, which previews Log video only (decision V33).

## Texts that rest on group VP (LUTs in HEVC recordings, decision V10)

`PictureStyleVideoNote` and its two sentences in `PictureStylesSettingsView`, the Help topic
`luts-photos-video`, two texts in `site/content/support.json`, the Honesty statement "LUTs Only When
You Choose", and "Only RAW is saved, so photos don't get the LUT". Checked by reading against
`RecordingSaver` and `CameraModel+Video` on 2026-12-24; not tried on an iPhone.

The maintainer approved the LUT texts of the Honesty table, Siri, the signed sentences and the privacy
policy draft on 2026-12-24.

## Not compiled yet

Written without a compiler for Apple's platforms, except the `NopeCore` tests named in the commit.
