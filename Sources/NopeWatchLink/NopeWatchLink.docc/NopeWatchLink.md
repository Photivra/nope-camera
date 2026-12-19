# ``NopeWatchLink``

Both ends of the Apple Watch link over WatchConnectivity.

## Overview

``PhoneWatchSession`` is the iPhone app's end: it implements `NopeCore`'s `WatchLink`, answers
the watch's commands through the camera screen's `WatchCommandServer`, and sends the camera's
status. ``WatchSessionLink`` is the watch app's end: it implements `PhoneLink` for `WatchRemote`.
Both only carry bytes; what the messages mean is in `NopeCore` (`WatchMessageCoding`).

Both ends talk to the system through ``WatchConnectivitySession``. ``SystemWatchSession`` is
`WCSession.default`; tests pass a fake. On a device without WatchConnectivity (iPad) the
system session does nothing.

An app adds its own typed messages beside the package's with each end's `appMessages`
(`WatchAppMessages` and `WatchAppChannel` in `NopeCore`). The package's own messages keep their
bytes.

It is a module of its own, not part of `NopeCapture`, because the watch app can't link
`NopeCapture`: watchOS has no PhotoKit.

Privacy rule (issue #63): only commands and short status cross the link, never image data or
metadata.

Related documentation: `docs/ARCHITECTURE.md` in the repository, section "Apple Watch remote shutter".

## Topics

### The two ends

- ``PhoneWatchSession``
- ``WatchSessionLink``

### The session

- ``WatchConnectivitySession``
- ``WatchSessionEvents``
- ``SystemWatchSession``
