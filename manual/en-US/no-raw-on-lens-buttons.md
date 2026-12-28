---
id: no-raw-on-lens-buttons
title: Show No RAW on Lens Buttons
summary: Show or hide the words No RAW under a lens button whose lens can't save RAW.
kind: reference
keywords: no raw, lens labels, lens buttons, processed, raw
index: Show No RAW on Lens Buttons = settings.showNoRAWOnLensButtons; No RAW, hide (see); Lens labels (see)
settings: settings.showNoRAWOnLensButtons
screens: settings.showNoRAWOnLensButtons
needs: offersProcessedMarker
since: 1.2.0
claims: C2
related: lenses, processed-marker
tests: LensNoRAWLabelTests, NopeSettingsTests/theNoRAWOnLensButtonsSwitchIsSavedAndReloaded, LensNoRAWUITests
---

A lens that can't save RAW says **{ui:No RAW}** under its button; with the iPhone on its side,
the button shows RAW struck through instead. This switch decides whether either is shown.

## Where it is {#where}

In [All Photo Settings](settings:settings.showNoRAWOnLensButtons), under Photos in Settings. The switch is there only on a device
with a lens that can't save RAW.

## Choices {#choices}

- **On**: the lens button shows **{ui:No RAW}** under the lens.
- **Off**: the lens button looks like the others.

It is {fact:noRAWOnLensButtons.default} until you turn it off.

## Good to know {#notes}

- With it off, the format status at the top of the camera still says when a photo won't be
  RAW. See [When a lens says Processed](topic:processed-marker).
- VoiceOver still reads why a lens can't save RAW.
- In Video no lens says it: it is about photos.
- The pinch label and the lens rows at the largest text sizes follow the switch too.
