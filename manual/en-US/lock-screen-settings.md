---
id: lock-screen-settings
title: When the Lock Screen camera hasn't received a changed setting
summary: What the notice at the top of Settings means, what Try Again does, and which settings the Lock Screen camera uses meanwhile.
kind: problem
keywords: lock screen, lock screen camera, settings not applied, notice, try again, settings copy, warning
index: Lock Screen camera, its settings > #what; Try Again, in Settings > #try; Notice, at the top of Settings > #what
screens: screen.lockScreenNotice
since: 1.1.0
claims: C6, C9
related: open-the-camera, details-in-each-photo, shutter-sound
tests: LockScreenCopyTests, LockScreenCopyTextTests, LockScreenCopyUITests
---

The Lock Screen camera can't read the app's settings itself. Each time you change a setting,
the app hands it a copy of your settings.

## What you see {#what}

When the app finds that the copy didn't arrive, a notice with a warning triangle shows at
the top of Settings, with **{ui:Lock Screen copy: Try Again}**. It says one of these:

- {ui:The Lock Screen camera hasn't received this change. It is still using your earlier settings.}
- {ui:The Lock Screen camera hasn't received your settings. It is using its first-launch settings.}
- {ui:The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is still using your earlier settings.}
- {ui:The Lock Screen camera can't receive these settings: together they are too large for iOS to pass on. It is using its first-launch settings.}

You can go on changing settings while the notice shows.

## Try again {#try}

1. Tap **{ui:Lock Screen copy: Try Again}**. It reads **{ui:Lock Screen copy: Trying…}**
   while it runs.
2. When the Lock Screen camera has your settings, the notice goes.

The app also tries again when you come back to it, and with your next change.

## Good to know {#notes}

- Until the notice goes, the Lock Screen camera uses the settings the notice names, also for
  which details each photo holds.
- Its first-launch settings remove every optional detail and leave signing off.
- The Lock Screen camera itself shows nothing about this.
