---
id: assistant-access
title: Assistant Access
summary: Choose whether Siri, Shortcuts and other assistants may use the app's actions, and when the app asks first.
kind: reference
keywords: siri, shortcuts, assistant, automation, voice, ai, intelligence, ask, confirm, permission
index: Assistant Access = settings.assistantAccess; Assistant Access, switch = settings.assistantAccess.switch; Ask First = settings.assistantAccess.ask; Every Action, Ask First; Only Before a Photo, Ask First; Never, Ask First; This Session, assistant requests
settings: settings.assistantAccess, settings.assistantAccess.switch, settings.assistantAccess.ask
screens: settings.assistantAccess
since: 1.0.0
related: siri-and-shortcuts, honesty-screen
tests: AssistantAccessTests, AssistantAccessUITests
---

{ui:Lets Siri, Shortcuts and other assistants on this device use Photivra Nope Camera's actions, such as taking a photo or switching lenses. While this is off, the app refuses its actions.}

## Where it is {#where}

In [Settings](settings:settings.assistantAccess).

## Choices {#choices}

**{ui:Assistant Access}** is {fact:assistantAccess.default} until you turn it on.

**{ui:Ask First}** decides when the app asks you before an action runs:

- **{ui:Every Action}**. {ui:Photivra Nope Camera names each action and asks before it runs.}
- **{ui:Only Before a Photo}**. {ui:Changes run without asking. Photivra Nope Camera asks before an action that takes photos or records video.}
- **{ui:Ask First: Never}**. {ui:Actions run without asking.}

The default is {fact:assistantAsk.default}. {ui:An automation that runs with no one there can’t answer, so it stops at the question.}

## What assistants get {#get}

- {ui:After an action, the assistant gets one sentence about what happened, such as “Photo saved.” It never gets a photo, a video, a location or a file’s details from Photivra Nope Camera.}
- {ui:This covers Photivra Nope Camera’s own actions. The shutter, the volume buttons, Camera Control, the Apple Watch app and the Control Center controls are not affected. Photos saved to Photos, and what Siri or other apps can see or do outside the app, are up to iOS.}

## This Session {#session}

**{ui:This Session}** lists each request since the app opened. {ui:Kept in memory only. Cleared when Photivra Nope Camera closes.}

## Good to know {#notes}

- On the Lock Screen camera, the setting can't be changed: its row says **{ui:Unlock to change.}**
- To see what each action does, see [Siri and Shortcuts](topic:siri-and-shortcuts).
