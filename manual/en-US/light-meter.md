---
id: light-meter
title: Light Meter
summary: Read the light with the camera's own exposure meter, see how far a manual exposure is from it, and work out settings for another camera.
kind: task
keywords: light meter, exposure meter, ev, exposure value, meter, film camera, reflected light, incident meter
index: Light Meter > #open; Meter scale > #scale; For This Photo > #this; For Another Camera > #another; Exposure value (see); EV (see); Incident meter (see)
since: 1.1.0
gate: light-meter
related: pro-tools, manual-exposure, manual-controls
tests: LightMeterTests, LightMeterUITests
---

> **Draft.** Written from the design before group LM was built. Confirm against the built group, then ship the gate.

The Light Meter shows the light reflected from the scene, as the camera's own exposure meter
reads it through the selected lens, as an exposure value at ISO 100.

## Open it {#open}

1. In [Pro Tools](topic:pro-tools), tap **Light Meter**, under Metering.
2. Read the value over the live picture, such as "EV 8.9". Metering's choices apply.
3. Tap **Hold** to keep the reading, and **Resume** to read live again.

At the end of the camera's range it says "Too dark to meter" or "Too bright to meter", with no
number.

## For This Photo {#this}

With the shutter or ISO set by hand: one line for each manual value that would bring the
exposure to the meter by changing that value alone. Tap **Use** to set it. A value this lens
can't reach has no Use.

## For Another Camera {#another}

Choose the film or sensor ISO, and whether to work out the shutter or the aperture. The page
shows it to the nearest third of a stop, with the exact value under it, for this session.

## The meter scale {#scale}

With the shutter or ISO set by hand, a scale under the readouts shows how many stops the
exposure is from the meter, from −3 to +3. When they match, it shows 0, in teal.

## Good to know {#notes}

- It assumes an average scene: snow, backlight or a dark stage can mislead it. It isn't an
  incident meter, isn't calibrated against a reference, and doesn't measure flash.
- Readings are approximate.
