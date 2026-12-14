---
id: no-connections
title: Check that the app makes no connections
summary: Use App Privacy Report in the Settings app to see for yourself that the app contacts no domains.
kind: task
keywords: internet, online, offline, wifi, cellular, data, domains, app privacy report, analytics, ads
index: App Privacy Report; Internet, no connection (see); Offline, using the app; Check It Yourself > #check
since: 1.0.0
claims: C4, C5
related: honesty-screen, where-photos-go
tests: scripts/check-no-networking.sh
---

{ui:Photivra Nope Camera contains no networking code and makes no network connections.} It needs no account and works with no connection. You can check this with App Privacy Report, a feature of iOS.

## Check it yourself {#check}

1. Open the Settings app, the one that comes with iOS.
2. Tap Privacy & Security, then App Privacy Report.
3. Turn on App Privacy Report.
4. Use the camera as you normally do.
5. Come back to App Privacy Report later. The app should list no domains.

The Honesty screen says the same in its **{ui:Check It Yourself}** entry: {ui:Turn on App Privacy Report (Settings › Privacy & Security). It lists every domain an app contacts during the last 7 days, starting from when you turn it on. Photivra Nope Camera should list none.}

## Good to know {#notes}

- {ui:iOS itself, for example iCloud Photos, makes its own connections.} Those are the system's, not the app's. See [The Honesty screen](topic:honesty-screen).
- {ui:When you ask Siri to use Photivra Nope Camera, Siri may send your request to Apple.}
