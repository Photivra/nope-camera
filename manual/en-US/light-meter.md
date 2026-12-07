---
id: light-meter
title: Light Meter
summary: Read the light with the camera's own exposure meter, see how far a manual exposure is from it, and work out settings for another camera.
kind: task
keywords: light meter, exposure meter, ev, exposure value, meter, film camera, reflected light, incident meter
index: Light Meter > #open; Meter scale > #scale; For This Photo > #this; For Another Camera > #another; Hold, on the Light Meter > #open; Exposure value (see); Incident meter (see)
screens: sheet.lightMeter
since: 1.1.0
related: pro-tools, manual-exposure, manual-controls
tests: LightMeterTests, LightMeterUITests
---

The Light Meter shows the exposure value the camera's own meter reads through the selected
lens, {ui:at ISO 100 · reflected light}.

## Open it {#open}

1. Open [Pro Tools](topic:pro-tools) and tap **{ui:Light Meter}**.
2. Read the value under the live picture, which outlines where the camera meters.
3. Tap **{ui:Hold}** to keep the reading, and **{ui:Resume}** to read live again.

At the end of the camera's range it shows **{ui:Too dark to meter}** or
**{ui:Too bright to meter}**, with no number.

## For This Photo {#this}

With the shutter or ISO set by hand:
{ui:Each line changes one manual value so the meter reads 0. A value this lens can't reach is shown without Use.}
Tap **{ui:Use}** to set that value.

## For Another Camera {#another}

Choose the **{ui:Film or Sensor ISO}** and whether to **{ui:Calculate}** the shutter or the
aperture. The result is rounded to the nearest third of a stop, with the exact value under
it. The choices last until the app closes.

## The meter scale {#scale}

With the shutter or ISO set by hand, a scale under the readouts shows how many stops the
exposure is from the meter. When they match, it shows 0, teal in the Standard theme.

## Good to know {#notes}

- {ui:The light reflected from the scene, as the camera's own exposure meter reads it through the selected lens. It assumes an average scene: snow, backlight or a dark stage can mislead it. It is not an incident meter and is not calibrated against a reference. Flash isn't measured.}
- {ui:Readings are approximate.}
