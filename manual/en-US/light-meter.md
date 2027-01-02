---
id: light-meter
title: Light Meter
summary: Read the light with the camera's own exposure meter, see how far a manual exposure is from it, and work out settings for another camera.
kind: task
keywords: light meter, exposure meter, ev, exposure value, meter, film camera, reflected light, incident meter, spot, spot meter
index: Light Meter > #open; Light Meter, in Q > #open = q.lightMeter; Meter scale > #scale; For This Photo > #this; Another camera, settings for > #another; Hold, on the Light Meter > #open; Calibration > #notes = settings.lightMeter.matchYourMeter; Spot, moving it > #spot; Metering, with Manual Controls off > #spot; Exposure value (see); Incident meter (see)
settings: settings.lightMeter.matchYourMeter
screens: sheet.lightMeter, sheet.lightMeterTile
controls: q.lightMeter
since: 1.1.0
related: manual-tools, manual-exposure, manual-controls, open-the-camera
tests: LightMeterTests, LightMeterUITests, OpenLightMeterIntentUITests
---

It shows the camera meter's exposure value, {ui:at ISO 100 · reflected light}.

## Open it {#open}

1. In **Q** or [Manual Tools](topic:manual-tools), tap **{ui:Light Meter}**.
2. Read the value.
3. **{ui:Hold}** keeps the reading; **{ui:Resume}** reads live again.

[Siri](topic:siri-and-shortcuts) opens it too.

Past its range it shows **{ui:Too dark to meter}** or **{ui:Too bright to meter}**.

## Meter a spot {#spot}

1. Set **{ui:Metering}** to **{ui:Spot}**.
2. Tap the picture to meter there. Focus stays.

Changing **{ui:Metering}** or the lens, or closing the page, resets the spot.

With Manual Controls off, **{ui:Metering}** applies, photos included, only while the page is open.
Closing it returns the camera to **{ui:Center}**.

## For This Photo {#this}

With a manual shutter or ISO, each line changes one value so the meter reads 0;
**{ui:Use}** sets it.

## Settings for another camera {#another}

**{ui:Calculate}** the shutter, aperture or ISO from the other two, to a third of a stop.

## The meter scale {#scale}

A scale above the manual controls counts the stops between a manual exposure and the meter. It shows
while you set ISO or the shutter.

## Good to know {#notes}

- {ui:The light reflected from the scene, as the camera's own exposure meter reads it through the selected lens. It assumes an average scene: snow, backlight or a dark stage can mislead it. It is not an incident meter and is not calibrated against a reference. Flash isn't measured.}
- {ui:Readings are approximate.}
- To match a meter of your own, add the difference in
  [Settings](settings:settings.lightMeter.matchYourMeter).
- The page keeps your choices until the app closes.
