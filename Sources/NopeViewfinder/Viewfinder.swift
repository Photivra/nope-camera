import NopeCapture
import NopeCore
import SwiftUI

/// The live viewfinder for a camera's preview source (decision 183): the session's preview layer
/// for the AVFoundation backend (``CameraPreviewView``), and a placeholder for any other source,
/// such as the simulated backend.
///
/// Pass it to `CameraScreen` as the viewfinder:
///
/// ```swift
/// CameraScreen(model: model, settings: settings) { source in
///     Viewfinder(source: source)
/// }
/// ```
///
/// It is a module of its own because `NopeUI` may import only `NopeCore` and SwiftUI, and
/// `NopeCapture` may not import UIKit (AGENTS.md, "Architecture").
public struct Viewfinder<Placeholder: View>: View {
    /// The preview handle from the camera model.
    let source: any CameraPreviewSource

    /// What is shown for a source without video.
    let placeholder: Placeholder

    /// Creates the viewfinder with a placeholder of the app's own.
    ///
    /// - Parameters:
    ///   - source: The preview handle from the camera model.
    ///   - placeholder: What to show for a source without video.
    public init(source: any CameraPreviewSource, @ViewBuilder placeholder: () -> Placeholder) {
        self.source = source
        self.placeholder = placeholder()
    }

    /// The preview layer, or the placeholder when there is no video.
    public var body: some View {
        if let capture = Self.captureSource(source) {
            CameraPreviewView(source: capture)
        } else {
            placeholder
        }
    }

    /// The capture session's preview handle, when the source has one.
    ///
    /// - Parameter source: The preview handle from the camera model.
    /// - Returns: The AVFoundation preview handle, or `nil` for any other source.
    static func captureSource(_ source: any CameraPreviewSource) -> CaptureSessionPreviewSource? {
        source as? CaptureSessionPreviewSource
    }
}

extension Viewfinder where Placeholder == ViewfinderPlaceholder {
    /// Creates the viewfinder with the standard placeholder.
    ///
    /// - Parameter source: The preview handle from the camera model.
    public init(source: any CameraPreviewSource) {
        self.init(source: source) { ViewfinderPlaceholder() }
    }
}

/// The standard placeholder for a source without video: a plain dark gray area.
public struct ViewfinderPlaceholder: View {
    /// The placeholder's gray: dark, so the controls over it keep the contrast they have over a
    /// dark scene. A literal, because `NopeUI`'s color tokens aren't public in this release.
    static let gray = 0.12

    /// Creates the placeholder.
    public init() {}

    /// The dark gray area.
    public var body: some View {
        Color(white: Self.gray)
    }
}
