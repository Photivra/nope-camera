---
id: clean-monitor-picture
title: Clean Picture on a Monitor
summary: Show only the camera's picture, without the controls, on a monitor plugged into the iPhone.
kind: task
keywords: monitor, external display, TV, television, HDMI, USB-C, clean feed, clean HDMI, mirror, mirroring, output, field monitor, AirPlay
index: Clean Picture on Monitor = settings.video.cleanMonitor; Monitor, picture on a; External display (see); HDMI (see)
settings: settings.video.cleanMonitor
needs: offersCleanMonitor
since: 1.3.0
related: video-settings, normal-contrast-lut, headphone-monitoring, luts-photos-video
tests: CleanMonitorTests, MonitorPictureTests, PreviewFramesTests
---

A monitor or television plugged into the iPhone normally shows the iPhone's whole screen, with the
controls. With this switch on, in Video it shows only the camera's picture.

## Turn it on {#turn-on}

1. Plug the monitor into the iPhone, for example with a USB-C to HDMI cable or adapter.
2. In Settings, under Video, open **{ui:All Video Settings}** and turn on
   [Clean Picture on Monitor](settings:settings.video.cleanMonitor).
3. Switch the camera to Video.

The switch can stay on: without a monitor it changes nothing.

## What the monitor shows {#shows}

- The whole picture, turned the way the video will lie. Hold the iPhone sideways to fill a wide monitor.
- Nothing that is drawn over the picture on the iPhone: no controls, histogram, zebras, focus peaking,
  false color or frame guides, and never Night Mode's red picture.
- A LUT that is recorded into the video, because the video holds it.
- Log video as it is recorded, flat, or with normal contrast while
  [Normal Contrast LUT](topic:normal-contrast-lut) is on, as on the iPhone.
- The front camera's picture as it is recorded, not mirrored.

## Good to know {#notes}

- It needs iOS 27 or later.
- In Photo, and with the switch off, the monitor shows the iPhone's screen.
- Plugging the monitor in or pulling it out doesn't stop a recording.
- The monitor's picture is at most 1080p, and may be a moment behind the iPhone's.
- It changes only what the monitor shows. Nothing about it is recorded.
