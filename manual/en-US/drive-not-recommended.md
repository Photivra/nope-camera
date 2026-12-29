---
id: drive-not-recommended
title: iOS doesn't recommend a drive
summary: What each line under a drive's name in Save To means, and what Apple asks of a drive for ProRes.
kind: problem
keywords: drive not recommended, slow drive, too slow, encrypted, exFAT, APFS, format, file system, cable, SSD, USB-C, write speed
index: Drive, not recommended; exFAT; Encrypted drive; Slow drive
needs: offersDrives
since: 1.3.0
related: record-to-a-drive, save-photos-to-a-drive, dropped-frames, video-formats
tests: ExternalDriveTests, ExternalDriveTextTests, DriveConcernTests
---

Save To, of photos and of videos, says under a drive's name when iOS doesn't recommend it for
recording, with iOS's reason where it gives one (iOS 27 and later). You can still choose the drive.

- **{ui:This drive is encrypted. iOS doesn't recommend it for recording.}** Apple doesn't support
  drives encrypted with a password for ProRes.
- **{ui:iOS doesn't recommend this drive's format for recording. Apple asks for exFAT.}** Formatting
  a drive erases it.
- **{ui:iOS finds this drive too slow for recording.}** A video can
  [lose frames](topic:dropped-frames). Try the drive's own cable first.
- **{ui:iOS can't tell whether this drive is fast enough for recording.}** Record a short video and
  look for dropped frames before you rely on it.
- **{ui:iOS doesn't recommend this drive for recording.}** iOS gave no reason.

For ProRes in 4K at 60 fps, Apple asks for a drive that writes at least 220 MB a second, on a cable
made for 10 Gbit a second. The drive may draw at most 4.5 W. Before each session in 4K at 120 fps,
Apple says to reformat the drive, which erases it.
