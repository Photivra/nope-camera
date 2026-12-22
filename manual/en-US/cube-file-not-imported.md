---
id: cube-file-not-imported
title: A .cube file wasn't imported
summary: What the Import Finished message says about files that were left out, and what to try.
kind: problem
keywords: LUT, import failed, refused, too large, not supported, picture style
index: Import Finished, what it says > #lines; Cube files, not imported
since: 1.2.0
related: get-cube-files
tests: PictureStyleImportTests, PictureStyleLibraryTests, ColorLookupTableTests
---

**{ui:Import Finished}** counts the files that were left out, by reason. Your other styles don't
change.

## What to try {#lines}

- **Not .cube files:** the name doesn't end in .cube. Open a ZIP in Files, and pick the .cube
  files in it.
- **Too large:** the file is over {fact:pictureStyles.fileLimit}. Export the look with a smaller
  table; 33 is common.
- **Table size not supported:** a table can have {fact:pictureStyles.tableSizes} steps for each
  color.
- **Not a .cube table the app can read:** the file is damaged, or uses something the app doesn't
  support. Download or export it again as a 3D .cube file.

If you pick more files than the library has room for, nothing is imported. Pick fewer, or delete
[styles](topic:picture-styles#choose).

If a backup's settings file wasn't used, pick it together with all of its .cube files.
