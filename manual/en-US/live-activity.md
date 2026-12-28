---
id: live-activity
title: Follow or stop a series from the Lock Screen
summary: Turn on Live Activity to see a series' progress on the Lock Screen, and in the Dynamic Island where there is one, and stop it there.
kind: task
keywords: live activity, lock screen, dynamic island, progress, stop, series, interval, astro
index: Live Activity = settings.liveActivity; Dynamic Island (see); Stop, on the Lock Screen > #stop
settings: settings.liveActivity
screens: settings.liveActivity
since: 1.0.0
related: interval, astro, burst, self-timer
tests: LiveActivityTests, LiveActivityUITests, LiveActivityStaleTests
---

{ui:Shows a series' progress on the Lock Screen, and in the Dynamic Island on iPhones that have one, when you leave Photivra Nope Camera. Counts only; the app sends nothing.}

## Turn it on {#on}

1. Open [All Photo Settings](settings:settings.liveActivity), under Photos in Settings, and turn on **{ui:Live Activity}**.

It is {fact:liveActivity.default} until you turn it on.

## Follow a series {#follow}

1. Start an [interval series](topic:interval), [Astro](topic:astro) frames or a focus
   bracket.
2. Leave the app or lock the iPhone. The Lock Screen, and the Dynamic Island on iPhones that
   have one, show how far it has got.

## Stop a series {#stop}

1. On the Lock Screen, tap **{ui:Stop}**. Every photo already taken is saved.

## Good to know {#notes}

- **{ui:Stop}** is shown for an interval series, Astro frames and a focus bracket, once
  the frames have started.
- Leaving the app cancels the self-timer; no photo is taken.
- The camera doesn't run while the app is in the background, so a series there is
  mostly paused. An interval series or Astro frames go on when you open the app again.
- The switch is shown only when iOS allows Live Activities for the app.
- If the app is no longer running to update it, the Live Activity says it may be out of
  date, with the last count it had and no **{ui:Stop}**. Open the app to see what happened.
