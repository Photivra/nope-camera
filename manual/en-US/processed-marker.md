---
id: processed-marker
title: When a lens says Processed
summary: Why some lenses can't save unprocessed RAW, what they save instead, and the Show Processed Marker and Distortion Correction switches.
kind: concept
keywords: processed, no raw, fallback, front camera, heif, jpeg, warning, triangle, distortion, lens correction, geometric
index: Processed, marker; No RAW, under a lens; Show Processed Marker > #marker = settings.showProcessedMarker; Distortion Correction > #distortion = settings.distortionCorrection; Lens distortion > #distortion
settings: settings.showProcessedMarker, settings.distortionCorrection
screens: settings.showProcessedMarker, settings.distortionCorrection
needs: offersProcessedMarker
since: 1.0.0
claims: C1, C2
related: shoot-raw, unprocessed, whats-in-this-photo, photo-size
tests: ProcessedMarkerUITests, StatusLineTests, DistortionCorrectionSettingTests, AppConfigurationTests
---

Not every lens gives apps unprocessed RAW. On such a lens, the device processes the photo
before the app receives it, and the app can't turn that processing off.

## Before you shoot {#before}

On such a lens, the lens button shows **{ui:No RAW}** under its name, and the format status
at the top of the camera shows **{ui:Processed}** with a warning triangle. The marker stays
even when the controls are hidden. Tap it to see what the phone does on this lens, what the app
does, and the one file the lens saves.

## What is saved {#saved}

A lens without RAW saves one file: HEIF, or JPEG on a lens that has no HEIF, at maximum quality
({fact:processed.quality}).
{ui:Photo Format sheet: choices are for the other lenses} To shoot RAW, switch to a lens
that doesn't show the marker. See [Shoot RAW](topic:shoot-raw).

## Show Processed Marker {#marker}

The switch is in [Settings](settings:settings.showProcessedMarker). It is
{fact:processedMarker.default} until you turn it off. With it off, the format status names
only the file, such as HEIF, with no triangle. VoiceOver still reads
**{ui:Processed marker: spoken value}**, and the photo's details still say so.

## Distortion Correction {#distortion}

On a lens without RAW that lets apps choose, the {ui:Distortion Correction} switch in
[Settings](settings:settings.distortionCorrection) lets the camera straighten lines the lens
bends. It is {fact:distortionCorrection.default} until you turn it on. RAW is never corrected: it
keeps the lens correction instructions, so editors can correct it, while
[Lens Correction Instructions](settings:settings.details.lensCorrections) is on.
