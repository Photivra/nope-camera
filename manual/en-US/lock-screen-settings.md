---
id: lock-screen-settings
title: When the Lock Screen camera hasn't got a changed setting
summary: What the notice at the top of Settings means, what Try Again does, and which settings the Lock Screen camera uses meanwhile.
kind: problem
keywords: lock screen, lock screen camera, settings not applied, notice, try again, settings copy, warning
index: Lock Screen camera, its settings > #what; Try Again, in Settings > #try; Notice, at the top of Settings > #what
since: 1.1.0
gate: lock-screen-settings
claims: C6, C9
related: open-the-camera, details-in-each-photo, shutter-sound
tests: LockScreenCopyTests, LockScreenCopyUITests
---

> **Draft.** Written from the design before group H was built. Confirm against the built group, then ship the gate.

The Lock Screen camera can't read the app's settings itself. Each time you change a setting,
the app hands it a copy of them.

## What you see {#what}

At the top of Settings, a warning triangle with this sentence, and **Try Again**:
"The Lock Screen camera hasn't received this change. It is still using your earlier
settings."

When your settings together are too large for iOS to pass on, the sentence says so instead.
You can go on changing settings while the notice shows.

## Try again {#try}

1. Tap **Try Again**. It reads **Trying…** while it runs.
2. When the Lock Screen camera has your settings, the notice goes.

The app also tries again when you come back to it, and with your next change.

## Good to know {#notes}

- Until the notice goes, the Lock Screen camera uses your earlier settings, such as which
  details each photo holds.
- With no copy at all, it uses the settings of a new install: every optional detail removed,
  signing off and Shutter Sound off.
- The Lock Screen camera itself shows nothing about this.
