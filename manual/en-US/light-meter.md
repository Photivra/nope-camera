---
id: light-meter
title: Light Meter
summary: Read the light with the camera's own exposure meter, see how far a manual exposure is from it, and work out settings for another camera.
kind: task
keywords: light meter, exposure meter, ev, exposure value, meter, film camera, reflected light, incident meter, spot, spot meter
index: Light Meter > #open; Meter scale > #scale; For This Photo > #this; Another camera, settings for > #another; Hold, on the Light Meter > #open; Spot, moving it > #spot; Exposure value (see); Incident meter (see)
screens: sheet.lightMeter
since: 1.1.0
related: pro-tools, manual-exposure, manual-controls
tests: LightMeterTests, LightMeterUITests
---

The Light Meter shows the exposure value the camera's own meter reads,
{ui:at ISO 100 · reflected light}.

## Open it {#open}

1. Open [Pro Tools](topic:pro-tools) and tap **{ui:Light Meter}**.
2. Read the value under the picture, which outlines the metered area.
3. Tap **{ui:Hold}** to keep the reading, and **{ui:Resume}** to read live again.

At the end of the camera's range it shows **{ui:Too dark to meter}** or
**{ui:Too bright to meter}**.

## Meter a spot {#spot}

1. Set **{ui:Metering}** to **{ui:Spot}**.
2. Tap the picture where you want to meter. Focus doesn't move.

The spot stays until you change **{ui:Metering}** or the lens, or close the page. A held reading
takes no taps. In Spot, a tap on the camera's picture meters that point too.

## For This Photo {#this}

With the shutter or ISO set by hand, each line changes one value so the meter reads 0. Tap
**{ui:Use}** to set it.

## Work out settings for another camera {#another}

Choose the **{ui:Film or Sensor ISO}** and whether to **{ui:Calculate}** the shutter or the
aperture. The result is rounded to the nearest third of a stop, above the exact value.

## The meter scale {#scale}

With the shutter or ISO set by hand, a scale under the readouts shows the stops between the
exposure and the meter.

## Good to know {#notes}

- {ui:The light reflected from the scene, as the camera's own exposure meter reads it through the selected lens. It assumes an average scene: snow, backlight or a dark stage can mislead it. It is not an incident meter and is not calibrated against a reference. Flash isn't measured.}
- {ui:Readings are approximate.}
