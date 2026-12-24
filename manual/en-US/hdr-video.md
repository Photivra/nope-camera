---
id: hdr-video
title: HDR Video
summary: Record video that plays in HDR without editing, and know where it can look wrong.
kind: reference
keywords: HDR, HLG, Dolby Vision, HEVC, video, bright, highlights, washed out, quality, data rate, bitrate, file size
index: HDR video; Dolby Vision; HLG; HEVC, file size > #size
needs: offersVideo
since: 1.3.0
related: video-settings, luts-photos-video, viewfinder-look
tests: VideoFormatTests, VideoPlanTests, VideoCatalogTests, HonestyVideoRowTests
---

Choose **{ui:HEVC HDR · Processed}** in [Format](settings:settings.video.format), on a lens that has it.
On an HDR screen, highlights look brighter than in ordinary video.

- {ui:Plays in HDR without editing. The camera can combine several exposures in each frame, and the app can't turn that off.}
- It never gets a [LUT](topic:luts-photos-video): LUTs are for standard colors.
- Some apps, websites and older screens can show it too bright or washed out. Use **{ui:HEVC · Processed}** there.
- To make the HDR look yourself, record Apple Log and edit it.

## File size {#size}

Every HEVC format is recorded at a high data rate, to keep more detail. In 4K at 30 fps, a minute
takes about 750 MB. There is no setting for it.
