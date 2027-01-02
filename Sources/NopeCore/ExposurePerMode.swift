import Foundation

/// The exposure values set by hand that Photo and Video each keep
/// (``VideoOptions/keepsExposurePerMode``): the three a shutter chosen for motion and one chosen to
/// freeze it pull apart. `nil` is Auto.
struct ManualExposure: Equatable, Sendable {
    /// The ISO.
    var iso: Double?

    /// The exposure duration, in seconds.
    var shutter: Double?

    /// The aperture, as an f-number.
    var aperture: Double?

    /// Creates the values, each on Auto when it is left out.
    ///
    /// - Parameters:
    ///   - iso: The ISO, or `nil` for Auto.
    ///   - shutter: The exposure duration, in seconds, or `nil` for Auto.
    ///   - aperture: The aperture, as an f-number, or `nil` for Auto.
    init(iso: Double? = nil, shutter: Double? = nil, aperture: Double? = nil) {
        self.iso = iso
        self.shutter = shutter
        self.aperture = aperture
    }

    /// Every value on Auto, what a mode starts with.
    static let automatic = ManualExposure()
}

extension ManualSettings {
    /// The values that belong to one mode. Setting them ends an exposure lock, which is for an
    /// exposure the camera sets whole, unless all three are on Auto.
    var exposure: ManualExposure {
        get { ManualExposure(iso: iso, shutter: shutter, aperture: aperture) }
        set {
            iso = newValue.iso
            shutter = newValue.shutter
            aperture = newValue.aperture
            if newValue != .automatic { exposureLocked = false }
        }
    }
}

extension ManualControlsModel {
    /// Puts the values of the mode being left aside and takes those of the mode being entered: Auto the
    /// first time. ``CameraModel`` calls it before it starts the camera in the new mode, and the start
    /// applies them (``sessionDidStart()``).
    ///
    /// The values are kept in memory only, and aren't cut to the camera's range here:
    /// ``value(of:)`` and ``DeviceControls`` do that.
    func swapExposureOfModes() {
        let left = settings.exposure
        settings.exposure = exposureOfOtherMode
        exposureOfOtherMode = left
    }

    /// Stores the values of the mode not in use, as a preset has them. Only while manual controls are
    /// on: without them every value is on Auto.
    ///
    /// - Parameter exposure: The values.
    func setExposureOfOtherMode(_ exposure: ManualExposure) {
        guard isEnabled else { return }
        exposureOfOtherMode = exposure
    }
}

extension CameraModel {
    /// Whether Photo and Video have exposure values of their own; `false` in an app without video.
    var keepsExposurePerMode: Bool { video.options?.keepsExposurePerMode ?? false }

    /// Changes the mode, with the exposure values that belong to it. The camera isn't restarted here.
    ///
    /// - Parameter mode: The new mode; the current one changes nothing.
    func enterCameraMode(_ mode: CameraMode) {
        guard mode != video.mode else { return }
        video.mode = mode
        guard keepsExposurePerMode else { return }
        if mode == .photo { video.planOfWaitingShutter = video.plan }
        manual.swapExposureOfModes()
    }
}
