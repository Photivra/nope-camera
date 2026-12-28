---
id: manual-exposure
title: ISO, shutter and exposure
summary: What the exposure compensation, ISO, shutter and aperture readouts set, and the range each has on this lens.
kind: reference
keywords: iso, shutter speed, exposure time, ev, exposure compensation, aperture, f-stop, brighter, darker, meter
index: Exposure Compensation; EV (see); ISO; Shutter, in Manual Controls; Shutter speed (see); Aperture; Meter, on a manual dial > #notes
since: 1.0.0
related: manual-controls, manual-tools, fast-shutter, light-meter
tests: ManualControlsUITests/testManualDialForEachControl, ManualControlsUITests/testManualFixedApertureDial, ManualValueTests, ManualControlSupportTests
---

These are four [Manual Controls](topic:manual-controls) readouts. Tap one to
open its dial. This lens's range is under the slider.

## The controls {#controls}

- **{ui:Exposure Compensation}** makes the camera's own exposure brighter or darker, within
  {fact:manual.compensationLimit} either way.
- **ISO** sets the sensor's sensitivity. Higher is brighter, with more noise.
- **{ui:Shutter}** sets how long each photo or video frame is exposed. Longer is brighter, with more
  motion blur. In Video: [180°](topic:keep-shutter-angle#matching).
- **{ui:Aperture}** sets the lens opening, on a lens that can change it. With ISO and the
  shutter both set, an aperture on Auto is held and shows **H**.

ISO, the shutter and exposure compensation move in steps of {fact:manual.exposureStep}. ISO and
the shutter end exactly at the lens's limits.

## Good to know {#notes}

- Beside the value, the dial shows the meter: how far your exposure is from the camera's
  reading, in EV.
- {ui:Exposure compensation works only while ISO or the shutter is on Auto.}
- On a lens that can't set ISO and the shutter separately, setting one also fixes the other
  at the value in use.
- On a lens with a fixed aperture, its dial says
  **{ui:This lens has a fixed aperture.}**
- A readout this lens can't set shows **{ui:n/a}**, and its dial says
  **{ui:Not available on this lens.}**
- They work in [Video](topic:photo-and-video) too, also while you record. A video format's
  range can be narrower; the dial shows it.
- Photo and Video each keep their own ISO, shutter and aperture.
- To lock the camera's exposure instead, see [Manual Tools](topic:manual-tools).
