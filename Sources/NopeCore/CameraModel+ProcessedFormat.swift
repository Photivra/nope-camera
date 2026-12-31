import Foundation

extension Lens {
    /// The file a photo of this lens has when the lens gives no Bayer RAW: the processed format the
    /// person chose where they chose only one of the two, and the lens's own otherwise
    /// (``processedFallback``; the maintainer's decision of 2026-12-31, "give the user what they
    /// choose"). The lens saves one file, so HEIF and JPEG together are one file too.
    ///
    /// - Parameter formats: The selected formats (``SaveSettings/formats``).
    /// - Returns: JPEG when it is selected and HEIF isn't; otherwise ``processedFallback``.
    func processedFormat(choosing formats: Set<PhotoFormat>) -> ProcessedFallback {
        formats.contains(.jpeg) && !formats.contains(.heif) ? .jpeg : processedFallback
    }

    /// The lens with the processed format of the person's choice, for a photo's request.
    ///
    /// - Parameter formats: The selected formats.
    /// - Returns: The lens itself where the choice changes nothing, or a copy that differs only in
    ///   ``processedFallback``.
    func choosing(_ formats: Set<PhotoFormat>) -> Lens {
        let format = processedFormat(choosing: formats)
        guard format != processedFallback else { return self }
        return Lens(
            id: id, kind: kind, bayerRAWFormat: bayerRAWFormat, processedFallback: format,
            magnification: magnification, isoRange: isoRange, exposureDurationRange: exposureDurationRange,
            aperture: aperture, maxBracketedPhotoCount: maxBracketedPhotoCount, photoDimensions: photoDimensions,
            manualControls: manualControls, equivalentFocalLength: equivalentFocalLength, flashModes: flashModes,
            hasTorch: hasTorch, distortionCorrection: distortionCorrection, minimumFocusDistance: minimumFocusDistance,
            reportsStabilization: reportsStabilization, reportsFlicker: reportsFlicker, display: display,
            addedFormats: addedFormats)
    }
}

extension CameraModel {
    /// Whether the selected formats ask the running camera for another file than it was started for:
    /// only in Photo, with a selected lens whose next photo is processed.
    var formatChoiceRestartsCamera: Bool {
        guard sessionStatus != .stopped, !video.isOn, let lens = selectedLens else { return false }
        guard captureRequest(for: lens).format.isProcessedFallback else { return false }
        return lens.processedFormat(choosing: saveSettings.formats) != lens.processedFormat(choosing: requestedFormats)
    }

    /// Uses the selected formats for the next photo's request, and restarts the camera where they
    /// change what it is asked for: the photo output is prepared for one file format.
    ///
    /// While ``canChangePhotoSize`` is false or the app is in the background, one wait applies the
    /// newest choice when the camera is free, as ``setPhotoSizes(_:)`` does; so a photo already asked
    /// for is taken in the format it was asked in. A choice that restarts nothing is used at once.
    ///
    /// Side effects: may start a task on the main actor that restarts the camera.
    func formatsDidChange() {
        guard formatChoiceRestartsCamera else {
            requestedFormats = saveSettings.formats
            return
        }
        guard formatChoiceWait == nil else { return }
        formatChoiceWait = Task { @MainActor in
            _ = await ChangeWaiter.wait(timeoutSeconds: nil, sleep: self.drive.sleep) {
                self.canChangePhotoSize && self.isInForeground
            }
            self.formatChoiceWait = nil
            let restarts = self.formatChoiceRestartsCamera
            self.requestedFormats = self.saveSettings.formats
            if restarts { await self.startSession() }
        }
    }
}
