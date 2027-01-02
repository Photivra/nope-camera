# ``NopeViewfinder``

The live viewfinder view for an interface built on the package.

## Overview

``Viewfinder`` shows the camera model's preview source: the capture session's preview layer for
the AVFoundation backend, and a placeholder for any other source, such as the simulated backend.
An interface passes it to `CameraScreen` as the viewfinder, or shows it in a screen of its own.
``CameraPreviewView`` is the layer view alone, for a picture of the session outside the camera
screen.

It is a module of its own because `NopeUI` may import only `NopeCore` and SwiftUI, and
`NopeCapture` may not import UIKit. It is the one module that imports SwiftUI, UIKit and
AVFoundation together.

Each capture session has one preview layer, whatever the number of viewfinders: the layer moves
to the viewfinder that came on screen last, and back when it leaves. No capture connection
changes when it moves.

With a color table set (``SwiftUICore/View/viewfinderColorTable(_:)``), the viewfinder draws
the live frames through a `ColorLookupTable` with Core Image instead of showing the layer, for
example a red view for night use. It reads the frames from the same video output the live
analysis uses, at a capped rate, and the table changes only the screen, never a photo. With no
table it is the preview layer, unchanged.

Related documentation: `docs/ARCHITECTURE.md` in the repository.

## Topics

### Views

- ``Viewfinder``
- ``ViewfinderPlaceholder``
- ``CameraPreviewView``

### Color tables

- ``SwiftUICore/View/viewfinderColorTable(_:)``
- ``SwiftUICore/View/viewfinderColorTable(_:input:)``
- ``ViewfinderTableInput``
