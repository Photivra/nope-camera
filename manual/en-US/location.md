---
id: location
title: Location
summary: Save where each photo was taken, a switch that is off until you turn it on.
kind: reference
keywords: gps, gps version, geotag, geotagging, coordinates, latitude, longitude, altitude, where, place, map
index: Location = settings.details.location; GPS (see); Geotag (see); Location, allowing access > #access
settings: settings.details.location
screens: settings.details.location
since: 1.0.0
claims: C7
related: warnings
tests: FileLocationMirrorTests, MetadataPlanTests, SettingsUITests/testSettingsSearchFindsLocationByKeyword, PhotoDetailsUITests/testDetailsLocationHiddenUntilShown
---

{ui:Latitude, longitude and altitude, while the camera is open. Off: nothing is lost.}

## Where it is {#where}

Under **{ui:Details in each photo: Location}** on
[Details in Each File](settings:settings.details.location).

## Choices {#choices}

- **Off**: photos are saved with no location.
- **On**: each new photo gets the latest location iOS reports while the camera is open.
  A photo taken before the first location arrives is saved without one.

It is {fact:location.default} until you turn it on.

## Location access {#access}

The first time you turn Location on, iOS asks whether the app may use your location while
you use the app. If you don't allow it, the switch stays off.

- {ui:Location access is off for nope., so photos and videos can't include a location. To add one, allow location access in Settings.}
  Tap **{ui:Open Settings}** to go there.
- {ui:Location access isn't allowed on this device, so photos and videos can't include a location.}

## Good to know {#notes}

- While Location is on, the camera shows **{ui:Location On}**. Tap it to read what it
  means. See [What a warning means](topic:warnings).
- {ui:With Location on, iOS works out where you are from GPS, nearby Wi-Fi networks and cell towers, and it may exchange data with Apple to do that. Photivra Nope Camera receives only the location iOS reports.}
- A photo with a location also gets the version of the location tags, which the photo file
  standard asks for: **GPSVersionID**, always 2.3.0.0.
- Turning on [Remove All Optional Details](topic:remove-all-details) turns Location off.
