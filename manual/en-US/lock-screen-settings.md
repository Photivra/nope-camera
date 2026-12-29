---
id: lock-screen-settings
title: When the Lock Screen camera hasn't received a changed setting
summary: What the notice at the top of Settings means, what Try Again does, and which settings the Lock Screen camera uses meanwhile.
kind: problem
keywords: lock screen, lock screen camera, settings not applied, notice, try again, settings copy, warning
index: Lock Screen camera, its settings > #what; Lock Screen Camera Not Updated > #what; Try Again, in Settings > #try; Notice, at the top of Settings > #what
screens: screen.lockScreenNotice
since: 1.1.0
claims: C6, C9
related: open-the-camera, details-in-each-photo, shutter-sound
tests: LockScreenCopyTests, LockScreenCopyTextTests, LockScreenCopyUITests
---

The Lock Screen camera can't read the app's settings itself. Each time you change a setting,
the app hands it a copy of your settings.

## What you see {#what}

When the copy didn't arrive, Settings starts with a notice with a warning triangle:
**{ui:Lock Screen Camera Not Updated}**. Under the title is one of these:

- {ui:It hasn't received this change and is still using your earlier settings.}
- {ui:It hasn't received your settings and is using its first-launch settings.}
- {ui:These settings are too large for iOS to pass on. It is still using your earlier settings.}
- {ui:These settings are too large for iOS to pass on. It is using its first-launch settings.}

Under the sentence is **{ui:Lock Screen copy: Try Again}**, with a link to this page beside
it (under it at accessibility text sizes).

You can go on changing settings while the notice shows.

## Try again {#try}

1. Tap **{ui:Lock Screen copy: Try Again}**. It reads **{ui:Lock Screen copy: Trying…}**
   while it runs.
2. When the Lock Screen camera has your settings, the notice goes.

The app also tries again when you come back to it, and with your next change.

If the notice stays, restart your device, wait a few minutes, then tap
**{ui:Lock Screen copy: Try Again}**. iOS can refuse the settings until then.

## Good to know {#notes}

- Until the notice goes, the Lock Screen camera uses the settings the notice names, also for
  which details each photo holds.
- Its first-launch settings remove every optional detail and leave signing off.
- The Lock Screen camera itself shows nothing about this.
