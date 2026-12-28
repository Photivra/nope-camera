# Clean Picture on Monitor (1.3.0)

Notes of the branch that adds a clean picture on a connected monitor. Removed with this folder before
the release pull request; what stays is in docs/ARCHITECTURE.md ("A connected monitor"),
docs/PRIVACY.md ("Clean Picture on Monitor") and docs/TESTING.md ("A clean picture on a monitor").

## The design

- **What it is.** One switch, Settings › Video › Clean Picture on Monitor, off by default. On, a
  monitor connected to the device shows the camera's picture alone while the camera is in Video.
  Off, or in Photo, iOS mirrors the device's screen, as before.
- **Why the frames and not a second preview layer.** The app has one `AVCaptureVideoPreviewLayer`
  per session on purpose: a second one adds a connection to the running session, and attaching one
  froze the camera (`CameraPreviewView`). Whether adding one ends a recording is not documented;
  adding an output does (`LiveVideoOutputRule`). In Video the video data output is always in the
  session, so the monitor's picture is drawn from its frames and nothing about the session changes
  when a monitor comes or goes.
- **What the monitor shows.** What the video holds: as recorded; a LUT that is recorded into the
  video; Log flat, or through Normal Contrast LUT while that switch is on, so the iPhone and the
  monitor agree. Never Red Viewfinder's picture or a live aid. Turned by the capture angle, never
  mirrored, whole, over black.
- **Cost.** Drawn on a queue of its own, one frame at a time, at most 60 a second (30 in Low Power
  Mode or when hot) and at most 1920 pixels along the longer side, since the live frames in Video
  are no larger than about that.
- **iOS 27 only.** `UISceneAccessory` is how an app built with the iOS 27 SDK gets a scene for a
  connected display. The automatic scene of iOS 26 is not used: there is no device to check it on.
  The switch is offered from iOS 27 (`CleanMonitorRule.isOffered`).
- **Another app compared.** Final Cut Camera offers HDMI Mirror and HDMI Clean, at the display's
  native size or 1080p ("Use an external display with Final Cut Camera", Apple Support, read on
  2026-12-28).

## Left out, on purpose

- **Matching the monitor's frame rate and color** (`AVCaptureExternalDisplayConfigurator`, iOS 26).
  It needs the camera device and a new configurator for each lens; to be decided after the first
  check with a monitor shows how 24 fps looks.
- **Photo mode.** There the video output would be added to the session when a monitor connects.
- **The Lock Screen camera and the example app.**

## Not compiled, not run

Written without a compiler for Apple's platforms. To run on the Mac: `NopeCoreTests`
(`VideoSettingsTests`, `SharedSettingsTests`), `NopeCaptureTests` (`PreviewFramesTests`),
`NopeViewfinderTests` (`MonitorPictureTests`, `ColorTableModeTests`), and the app's
`CleanMonitorTests`, `VideoSettingsRowsTests`, `AppConfigurationTests`, `SettingsRootRowsTests`,
`SettingsSearchTests`, `ManualCoverageTests` and `ManualViewsTests`. `docs/api` and
`scripts/package-api-baseline.txt` have to be regenerated. The Lock Screen settings copy grows by
the stored name `cleanMonitor`; its size test has to be run.

The maintainer approved the name of the switch and the line under it on 2026-12-28, and chose off
as its factory value. `AGENTS.md`'s module table still says what `NopeViewfinder` holds without the monitor's picture.
