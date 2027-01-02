---
id: too-close-hint
title: Too Close to Focus
summary: What the hint about a subject that is too close means, and how to turn it off.
kind: reference
keywords: too close, macro, near, blurry, minimum focus distance, notice, warning, nag
index: Too Close Hint > #hint = settings.tooCloseHint
settings: settings.tooCloseHint
screens: settings.tooCloseHint
needs: offersTooCloseHint
since: 1.3.0
related: focus-aids, lenses
tests: AutoControlsTests, NopeSettingsTests, ShootingModesSettingsTests, DeviceFeedbackUITests
---

Every lens has a closest distance it can focus at.

## The hint {#hint}

In Photo and in Video, when the subject seems too close for the main or a telephoto lens, the
camera may suggest the ultra wide lens, with a button that switches to it. The app never switches by
itself.

- Tap × to close the hint for at least {fact:tooCloseHint.quietTime}, or until the app is
  restarted. After that, it can come back once you change lenses.
- To hide it always, turn off [Too Close Hint](settings:settings.tooCloseHint). Presets hold this switch.
