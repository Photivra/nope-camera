---
id: light-meter
title: Light Meter
summary: Read the light with the camera's own exposure meter, see how far a manual exposure is from it, and work out settings for another camera.
kind: task
keywords: light meter, exposure meter, ev, exposure value, meter, film camera, reflected light, incident meter, spot, spot meter
index: Light Meter > #open; Light Meter, in Q > #open = q.lightMeter; Meter scale > #scale; For This Photo > #this; Another camera, settings for > #another; Hold, on the Light Meter > #open; Spot, moving it > #spot; Exposure value (see); Incident meter (see)
screens: sheet.lightMeter, sheet.lightMeterTile
controls: q.lightMeter
since: 1.1.0
related: manual-tools, manual-exposure, manual-controls
tests: LightMeterTests, LightMeterUITests
---

The Light Meter shows the exposure value the camera's meter reads,
{ui:at ISO 100 · reflected light}.

## Open it {#open}

1. Tap **Q**, then **{ui:Light Meter}**, or tap **{ui:Light Meter}** in
   [Manual Tools](topic:manual-tools).
2. Read the value under the picture, which outlines the metered area.
3. Tap **{ui:Hold}** to keep the reading, and **{ui:Resume}** to read live again.

Past the camera's range it shows **{ui:Too dark to meter}** or
**{ui:Too bright to meter}**.

## Meter a spot {#spot}

1. Set **{ui:Metering}** to **{ui:Spot}**.
2. Tap the picture where you want to meter. Focus stays.

The spot stays until you change **{ui:Metering}** or the lens, or close the page. A held reading
takes no taps. A tap on the camera's picture moves it too.

## For This Photo {#this}

With a manual shutter or ISO, each line changes one value so the meter reads 0;
**{ui:Use}** sets it.

## Settings for another camera {#another}

Choose the **{ui:Film or Sensor ISO}** and whether to **{ui:Calculate}** the shutter or
aperture. The result, rounded to a third of a stop, sits above the exact value. Choices last
until the app closes.

## The meter scale {#scale}

A scale under the readouts shows how many stops a manual exposure is from the meter.

## Good to know {#notes}

- {ui:The light reflected from the scene, as the camera's own exposure meter reads it through the selected lens. It assumes an average scene: snow, backlight or a dark stage can mislead it. It is not an incident meter and is not calibrated against a reference. Flash isn't measured.}
- {ui:Readings are approximate.}
