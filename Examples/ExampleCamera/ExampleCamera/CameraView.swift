import NopeCore
import NopeViewfinder
import SwiftUI

/// The camera screen: the live viewfinder through the example's color table, a lens picker, the
/// format line, the last result and the shutter. It reads the model's state and sends intents;
/// every rule stays in the package.
struct CameraView: View {
    /// The camera.
    let model: CameraModel

    var body: some View {
        content
            .task { await model.send(.start) }
            .task { await model.observeEvents() }
    }

    /// What the camera's state allows.
    @ViewBuilder private var content: some View {
        switch model.state {
        case .starting:
            ProgressView("Starting the camera…")
        case .needsPermission:
            VStack(spacing: 16) {
                Text("Example Camera needs camera access to take photos.")
                Button("Allow Camera Access") { Task { await model.send(.requestPermission) } }
                    .buttonStyle(.borderedProminent)
            }
            .padding()
        case .permissionDenied:
            Text("Camera access is off. You can allow it in the Settings app.").padding()
        case .unavailable:
            Text("No camera is available.").padding()
        case .ready(let capabilities):
            ready(lenses: capabilities.lenses)
        }
    }

    /// The camera, once it is ready.
    ///
    /// - Parameter lenses: The lenses the device published.
    /// - Returns: The viewfinder and the controls.
    private func ready(lenses: [Lens]) -> some View {
        VStack(spacing: 12) {
            if let source = model.previewSource {
                Viewfinder(source: source, background: .black)
                    .viewfinderColorTable(ExampleConfiguration.viewfinderTable)
                    .accessibilityHidden(true)
            }
            Picker("Lens", selection: Binding(
                get: { model.selectedLensID },
                set: { id in if let id { Task { await model.send(.selectLens(id)) } } }
            )) {
                ForEach(lenses) { lens in Text(Self.name(of: lens.kind)).tag(Optional(lens.id)) }
            }
            .pickerStyle(.segmented)
            .disabled(model.lensChangeBlocker != nil)
            .padding(.horizontal)
            if let format = model.captureFormat { Text(Self.text(for: format)) }
            if let result = Self.text(for: model.captureStatus) {
                Text(result).accessibilityAddTraits(.updatesFrequently)
            }
            Button { Task { await model.send(.capture) } } label: {
                Image(systemName: "circle.inset.filled").font(.system(size: 72))
            }
            .accessibilityLabel("Take Photo")
            .disabled(!model.canPressShutter)
            .padding(.bottom)
        }
    }

    /// A lens's name in the picker.
    static func name(of kind: Lens.Kind) -> LocalizedStringResource {
        switch kind {
        case .ultraWide: "Ultra Wide"
        case .wide: "Wide"
        case .telephoto: "Telephoto"
        case .front: "Front"
        }
    }

    /// The format line: RAW, or the processed fallback said plainly.
    static func text(for format: CaptureFormat) -> LocalizedStringResource {
        switch format {
        case .bayerRAW: "Format: RAW, one frame"
        case .processedFallback(.heif): "Format: HEIF, processed by the camera"
        case .processedFallback(.jpeg): "Format: JPEG, processed by the camera"
        // A format the app adds itself (`AddedPhotoFormat`): say what its own capture step does.
        case .added: "Format: added by the app"
        }
    }

    /// The last result, as `CaptureStatus` says to present it, or `nil` when there is none yet.
    static func text(for status: CaptureStatus) -> LocalizedStringResource? {
        switch status {
        case .idle: nil
        case .capturing: "Taking the photo…"
        case .saving: "Saving…"
        case .saved(let photo): text(for: photo.signature)
        case .savedBracket(let photos), .savedBurst(let photos):
            photos.allSatisfy { $0.signature == .signed }
                ? "Photos saved: \(photos.count). All signed."
                : "Photos saved: \(photos.count). Not all signed."
        case .failed(let error): text(for: error)
        }
    }

    /// Whether a saved photo is signed, and why not.
    static func text(for signature: SignatureStatus) -> LocalizedStringResource {
        switch signature {
        case .signed: "Saved and signed."
        case .unsigned(.turnedOff): "Saved. Not signed: signing is off."
        case .unsigned(.unavailable): "Saved. Not signed: signing isn't available on this device."
        case .unsigned(.failed): "Saved. Not signed: the photo couldn't be signed."
        case .unsigned(.signedFileFailedCheck): "Saved. Not signed: the signed file didn't pass its check."
        }
    }

    /// A fixed sentence for each error, as its documentation says to present it.
    static func text(for error: CaptureError) -> LocalizedStringResource {
        switch error {
        case .notRunning: "No photo was taken: the camera is paused."
        case .configurationFailed: "The camera couldn't start. Try another lens."
        case .captureFailed: "The photo wasn't taken. You can try again."
        case .blankPicture: "No photo was taken: the camera sent a blank picture."
        case .developmentFailed, .saveFailed: "The photo wasn't saved. You can try again."
        case .metadataNotAllowed: "The photo wasn't saved: its details couldn't be confirmed as only the ones you chose."
        case .photosAccessDenied: "The photo wasn't saved: adding photos isn't allowed. You can allow it in the Settings app."
        case .bracketNotReady: "No photos were taken: the camera wasn't ready for the bracket. You can try again."
        case .savingUnavailable: "The photo wasn't saved."
        }
    }
}
