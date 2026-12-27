---
id: about-and-licenses
title: About and Licenses
summary: The app's version, its license, the notices it carries, and where its source code is.
kind: reference
keywords: about, version, build number, license, gpl, open source, free software, source code, github, notices, rate, review, app store, ai, claude, how it was made
index: About and Licenses = settings.about; Version number > #shows; Built from Commit > #shows; Commit, source > #shows; License = settings.about.license; GPL (see); Open source (see); Notices and Trademarks = settings.about.notices; Source Code > #shows; AI, how the app was written > #shows; Claude (see); Rate or Review = settings.about.rateOrReview
settings: settings.about, settings.about.license, settings.about.notices, settings.about.rateOrReview
screens: settings.about
since: 1.0.0
claims: C4, C12
related: devices, honesty-screen, no-connections, get-help
tests: NopeUITests, AboutBuildUITests, BuildInfoTests, RateOrReviewUITests/testRateOrReviewIsALinkLastOnAbout, NopeAppUITests/testSourceCodeIsAnHTTPSLink, GuideUITests/testGuideOpensFromSettingsAndNotFromAbout
---

**{ui:About and Licenses}** is about Photivra Nope Camera itself: its version, its license
and where its source code is. Open it in [Settings](settings:settings.about).

## What it shows {#shows}

- **{ui:Version}**: the version number, then the build number in parentheses.
- **Built from Commit**: the source commit this build was made from. Tap it to open it on
  GitHub. It isn't proof that the app on your device matches that source.
- **{ui:GNU General Public License, version 3 only (GPL-3.0-only)}**: opens the full text of
  the license. {ui:Photivra Nope Camera is free software: you can redistribute it and modify it under the terms of this license.}
- **{ui:Third-Party Notices}**: the notice for the DNG format, and
  **{ui:Notices and Trademarks}**, which opens the full text of the notices the app carries.
- **{ui:Privacy Policy}**: {ui:Opens in your browser.}
- **{ui:Source Code}**: the address of the app's source code.
  {ui:Opens in your browser. Photivra Nope Camera itself makes no network connections.}
- How its code was written: mostly with Claude, an AI model by Anthropic. The app itself adds
  no AI image processing to your photos.
- **{ui:Send Feedback}** and **{ui:Report a Problem on GitHub}**: write to the project, or report a
  problem in your browser. See [Report a problem or ask a question](topic:get-help).
- **{ui:Rate or Review}**, last: {ui:Opens the App Store. Ratings and reviews there are public.}

## Good to know {#notes}

- A link here leaves the app only when you tap it.
- What the app does and doesn't do is on the Honesty page. See
  [The Honesty screen](topic:honesty-screen).
