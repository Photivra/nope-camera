import Foundation
import NopeCore

/// Turns the cameras the hardware reports into the lenses `NopeCore` publishes.
///
/// Rules (capability survey, item 1, and AGENTS.md, "Honesty"):
/// - only physical cameras: virtual multi-camera devices and unknown types are dropped;
/// - a lens's RAW format is the first of the app's preferred Bayer formats it lists, otherwise
///   its first Bayer RAW format (``bayerFormat(of:preferred:)``); Apple ProRAW never counts;
/// - a lens's processed photo is HEIF where it offers HEVC, otherwise JPEG, unless the app asks
///   for JPEG (``processedFallback(of:container:)``);
/// - a rear lens is named by the zoom factor the system's own virtual camera assigns it,
///   relative to the wide camera, as the built-in Camera app names it; from the fields of view
///   when the system reports none;
/// - a front lens is named by its own `displayVideoZoomFactorMultiplier` (0.5×, 1×), and only
///   when the device has two or more front cameras with different multipliers; otherwise front
///   lenses have no name (docs/plans/notes-1.1/FL.md);
/// - lenses are ordered rear ultra wide, wide, telephoto (by magnification), then front lenses
///   (by magnification);
/// - the iPhone Duo's outer and inner ultra wide cameras are front lenses, each marked with the
///   display it sits beside;
/// - the front camera gets no flash modes: the app uses no screen flash (issue #38);
/// - where the front camera offers more than one view, the app's `CaptureOptions/frontLenses`
///   decides whether all are offered or only the uncropped one (`Lens/offered(_:front:)`,
///   issue #297).
enum LensCatalog {
    /// Builds the lens list.
    ///
    /// - Parameters:
    ///   - devices: The cameras the hardware reported.
    ///   - virtualCameras: The system's rear virtual cameras, read only for their zoom factors.
    ///     Defaults to none.
    ///   - options: The app's capture options: its preferred Bayer formats and processed file
    ///     (decision 211, items A9 and A10), and which front lenses it offers (issue #297).
    /// - Returns: The usable lenses, in display order.
    static func lenses(
        from devices: [CameraDeviceDescription], virtualCameras: [VirtualCameraDescription] = [], options: CaptureOptions
    ) -> [Lens] {
        let physical = devices.filter { !$0.isVirtual && $0.deviceType != .other }
        let wide = physical.first { $0.position != .front && $0.deviceType == .wideAngle }
        let systemNames = systemMagnifications(wideID: wide?.uniqueID, virtualCameras: virtualCameras)
        let frontNames = frontMagnifications(physical.filter { kind(of: $0) == .front })
        let lenses = physical.map {
            lens(
                from: $0, options: options, referenceFieldOfView: wide?.fieldOfViewDegrees,
                // A rear virtual camera never names a front lens; only its own multiplier does.
                systemName: kind(of: $0) == .front ? frontNames[$0.uniqueID] : systemNames[$0.uniqueID])
        }
        let sorted = lenses.enumerated().sorted { left, right in
            let leftKey = sortKey(left.element)
            let rightKey = sortKey(right.element)
            return leftKey == rightKey ? left.offset < right.offset : leftKey < rightKey
        }.map(\.element)
        return Lens.offered(sorted, front: options.frontLenses)
    }

    /// The names of the front lenses on a device with more than one: each camera's
    /// `displayVideoZoomFactorMultiplier`, rounded to 0.1, the scale the system's own interfaces
    /// use (`AVCaptureDevice.h`). On the iPad Air (5th generation) that is 0.5 for 'Front Ultra
    /// Wide Camera' and 1 for 'Front Camera' (device probe, 2026-12-09).
    ///
    /// No front lens is named, so the camera offers no choice of front lens, when there are fewer
    /// than two front cameras, or when any multiplier is missing, not finite and above 0, or the
    /// same as another's after rounding: the names would not tell the lenses apart.
    ///
    /// - Parameter fronts: The physical front cameras.
    /// - Returns: The magnification by camera `uniqueID`, or an empty dictionary.
    static func frontMagnifications(_ fronts: [CameraDeviceDescription]) -> [String: Double] {
        guard fronts.count > 1 else { return [:] }
        var names: [String: Double] = [:]
        for front in fronts {
            guard let multiplier = front.displayVideoZoomFactorMultiplier, multiplier.isFinite, multiplier > 0 else {
                return [:]
            }
            names[front.uniqueID] = (multiplier * 10).rounded() / 10
        }
        return Set(names.values).count == fronts.count ? names : [:]
    }

    /// Builds one lens.
    ///
    /// - Parameters:
    ///   - device: The camera.
    ///   - options: The app's capture options.
    ///   - referenceFieldOfView: The rear wide camera's field of view in degrees, or `nil`.
    ///   - systemName: The lens's magnification from the system's virtual cameras (a rear lens)
    ///     or from ``frontMagnifications(_:)`` (a front lens), or `nil`.
    /// - Returns: The lens description.
    private static func lens(
        from device: CameraDeviceDescription, options: CaptureOptions, referenceFieldOfView: Double?, systemName: Double?
    ) -> Lens {
        let kind = kind(of: device)
        let bayer = bayerFormat(of: device, preferred: options.preferredBayerFormats)
        let named = systemName.flatMap { fits($0, kind) ? $0 : nil }
        // A front lens has no rear wide camera to compare with: it is named only by its own
        // multiplier, when the device has two or more front lenses.
        let magnification = kind == .front ? systemName : named ?? referenceFieldOfView.flatMap {
            magnification(fieldOfView: device.fieldOfViewDegrees, reference: $0)
        }
        return Lens(
            id: device.uniqueID,
            kind: kind,
            bayerRAWFormat: bayer,
            processedFallback: processedFallback(of: device, container: options.processedContainer),
            magnification: magnification,
            isoRange: device.isoRange,
            exposureDurationRange: device.exposureDurationRange,
            aperture: device.aperture,
            maxBracketedPhotoCount: device.maxBracketedPhotoCount,
            photoDimensions: device.photoDimensions.sorted { $0.pixelCount < $1.pixelCount },
            manualControls: device.manualControls.capabilities,
            equivalentFocalLength: equivalentFocalLength(
                fieldOfView: device.fieldOfViewDegrees, photoSize: device.photoDimensions.max { $0.pixelCount < $1.pixelCount }),
            flashModes: kind == .front ? [] : device.flashModes,
            hasTorch: device.hasTorch,
            distortionCorrection: device.canTurnOffDistortionCorrection ? .turnedOff : .notSwitchable,
            // −1 means unknown (`AVCaptureDevice.minimumFocusDistance`).
            minimumFocusDistance: device.minimumFocusDistance >= 0 ? Double(device.minimumFocusDistance) : nil,
            reportsStabilization: device.reportsStabilization,
            reportsFlicker: device.reportsFlicker,
            display: display(of: device),
            addedFormats: addedFormats(of: device)
        )
    }

    /// The formats the app's capture step offers with a camera, each identifier once: a second
    /// format with an identifier already listed is dropped, so a choice names one format.
    ///
    /// - Parameter device: A physical camera.
    /// - Returns: The formats, in the step's order.
    static func addedFormats(of device: CameraDeviceDescription) -> [AddedPhotoFormat] {
        var seen: Set<AddedPhotoFormat.ID> = []
        return device.addedFormats.filter { seen.insert($0.id).inserted }
    }

    /// A camera's Bayer RAW format (decision 211, item A9): the first of the app's preferred codes
    /// that the camera lists as a Bayer format, otherwise the first Bayer format it lists. Only
    /// Bayer formats are looked at, so a preferred code of Apple ProRAW or any other format never
    /// matches (AGENTS.md, "The package's guarantees").
    ///
    /// - Parameters:
    ///   - device: A physical camera.
    ///   - preferred: The app's `CaptureOptions/preferredBayerFormats`, in order of preference.
    /// - Returns: The four-character code, or `nil` when the camera lists no Bayer format.
    static func bayerFormat(of device: CameraDeviceDescription, preferred: [String]) -> String? {
        let bayer = device.rawPixelFormats.filter(\.isBayer).map { FourCharacterCode.string($0.code) }
        return preferred.first { bayer.contains($0) } ?? bayer.first
    }

    /// A camera's processed photo (decision 211, item A10): HEIF where the camera offers HEVC and
    /// the app takes it, otherwise JPEG.
    ///
    /// - Parameters:
    ///   - device: A physical camera.
    ///   - container: The app's `CaptureOptions/processedContainer`.
    /// - Returns: The processed format.
    static func processedFallback(of device: CameraDeviceDescription, container: ProcessedContainerPreference)
        -> ProcessedFallback
    {
        container == .heifWhereAvailable && device.supportsHEVC ? .heif : .jpeg
    }

    /// The display a front camera sits beside on the iPhone Duo: the outer ultra wide camera
    /// beside the outer display and the inner one beside the inner display (`AVCaptureDevice.h`,
    /// iOS 27.1); `nil` for every other camera.
    ///
    /// - Parameter device: A physical camera.
    static func display(of device: CameraDeviceDescription) -> Lens.Display? {
        switch device.deviceType {
        case .outerUltraWide: .outer
        case .innerUltraWide: .inner
        case .wideAngle, .ultraWide, .telephoto, .other: nil
        }
    }

    /// The diagonal of a 35 mm film frame (36 × 24 mm), in millimeters: the reference for a
    /// 35 mm-equivalent focal length (CIPA DC-008, `FocalLengthIn35mmFilm`, compares angles of
    /// view on this frame).
    static let filmDiagonal = (36.0 * 36.0 + 24.0 * 24.0).squareRoot()

    /// The 35 mm-equivalent focal length of a lens: the focal length that gives a 35 mm film
    /// frame the same diagonal angle of view, `(diagonal / 2) / tan(diagonal angle / 2)`. The
    /// diagonal angle comes from the horizontal angle and the photo's shape:
    /// `tan(diagonal / 2) = tan(horizontal / 2) × diagonal / width`.
    ///
    /// - Parameters:
    ///   - fieldOfView: The horizontal field of view, in degrees (`videoFieldOfView`).
    ///   - photoSize: The largest photo size, for its shape; 4:3 when `nil`.
    /// - Returns: The focal length in millimeters, or `nil` if the angle isn't between 0 and
    ///   180 degrees.
    static func equivalentFocalLength(fieldOfView: Double, photoSize: PhotoDimensions?) -> Double? {
        guard fieldOfView > 0, fieldOfView < 180 else { return nil }
        let width = Double(photoSize?.width ?? 4)
        let height = Double(photoSize?.height ?? 3)
        let shape = width > 0 && height > 0 ? (width * width + height * height).squareRoot() / max(width, height) : 1.25
        return (filmDiagonal / 2) / (tan(fieldOfView * .pi / 360) * shape)
    }

    /// The `NopeCore` kind: any front camera, and the iPhone Duo's outer and inner ultra wide
    /// cameras (its two physical front cameras), are ``Lens/Kind/front``; rear cameras follow
    /// their device type.
    ///
    /// - Parameter device: A physical camera (not ``CameraDeviceDescription/DeviceType/other``).
    private static func kind(of device: CameraDeviceDescription) -> Lens.Kind {
        if device.position == .front { return .front }
        switch device.deviceType {
        case .ultraWide: return .ultraWide
        case .telephoto: return .telephoto
        case .outerUltraWide, .innerUltraWide: return .front
        case .wideAngle, .other: return .wide
        }
    }

    /// How much closer a lens sees than the reference, from both horizontal fields of view:
    /// `tan(reference / 2) / tan(fieldOfView / 2)`, rounded for labels: to 0.1 below 1×, and to
    /// the nearest 0.5 from 1× up (for example 0.5×, 1×, 2.5×, 5×).
    ///
    /// - Parameters:
    ///   - fieldOfView: The lens's horizontal field of view, in degrees.
    ///   - reference: The rear wide camera's horizontal field of view, in degrees.
    /// - Returns: The magnification, or `nil` if either angle isn't between 0 and 180 degrees.
    static func magnification(fieldOfView: Double, reference: Double) -> Double? {
        let valid = 0.0..<180.0
        guard valid.contains(fieldOfView), valid.contains(reference), fieldOfView > 0, reference > 0 else {
            return nil
        }
        let ratio = tan(reference * .pi / 360) / tan(fieldOfView * .pi / 360)
        return ratio < 0.95 ? (ratio * 10).rounded() / 10 : (ratio * 2).rounded() / 2
    }

    /// The magnification the system's virtual cameras give each rear camera: the zoom factor at
    /// which the camera takes over, divided by the rear wide camera's, rounded to 0.1. This is the
    /// scale the built-in Camera app names lenses by (`AVCaptureDevice.h`,
    /// `displayVideoZoomFactorMultiplier`: zoom 1.0 times 0.5 is shown as 0.5, "to stay
    /// consistent with Apple's system UIs").
    ///
    /// A constituent's factor is 1 for the first and `virtualDeviceSwitchOverVideoZoomFactors[i - 1]`
    /// for the others; the header says each is the zoom factor at which that camera's field of
    /// view matches, so the values are absolute, not products. Virtual cameras with the most
    /// constituents are read first, then in reported order, and the first one that names a camera
    /// wins. One is skipped when it lacks the rear wide camera, has a factor count other than its
    /// constituents minus one, or has a factor that isn't finite and above 0.
    ///
    /// - Parameters:
    ///   - wideID: The rear wide camera's `uniqueID`, or `nil` when there is none.
    ///   - virtualCameras: The system's virtual cameras.
    /// - Returns: The magnification by camera `uniqueID`; empty without a rear wide camera.
    static func systemMagnifications(wideID: String?, virtualCameras: [VirtualCameraDescription]) -> [String: Double] {
        guard let wideID else { return [:] }
        let ordered = virtualCameras.enumerated().sorted { left, right in
            let leftCount = left.element.constituentIDs.count
            let rightCount = right.element.constituentIDs.count
            return leftCount == rightCount ? left.offset < right.offset : leftCount > rightCount
        }.map(\.element)
        var names: [String: Double] = [:]
        for virtual in ordered {
            let ids = virtual.constituentIDs
            let switchOvers = virtual.switchOverZoomFactors
            guard switchOvers.count == ids.count - 1, switchOvers.allSatisfy({ $0.isFinite && $0 > 0 }),
                let wideIndex = ids.firstIndex(of: wideID)
            else { continue }
            let factors = [1] + switchOvers
            for (index, id) in ids.enumerated() where names[id] == nil {
                names[id] = (factors[index] / factors[wideIndex] * 10).rounded() / 10
            }
        }
        return names
    }

    /// Whether a system name agrees with the lens's kind: an ultra wide is above 0× and below 1×,
    /// the wide exactly 1× and a telephoto above 1×.
    ///
    /// - Parameters:
    ///   - magnification: The system name.
    ///   - kind: The lens's kind.
    private static func fits(_ magnification: Double, _ kind: Lens.Kind) -> Bool {
        switch kind {
        case .ultraWide: magnification > 0 && magnification < 1
        case .wide: magnification == 1
        case .telephoto: magnification > 1
        case .front: false
        }
    }

    /// Display order: rear lenses by magnification (unknown last among rear lenses), then
    /// front lenses by magnification (unknown last, in the order reported).
    ///
    /// - Parameter lens: A lens.
    /// - Returns: A key that sorts lenses into display order: the group (0 rear, 1 front), then
    ///   the magnification.
    private static func sortKey(_ lens: Lens) -> SortKey {
        SortKey(group: lens.kind == .front ? 1 : 0, magnification: lens.magnification ?? .greatestFiniteMagnitude)
    }

    /// A lens's place in display order (``sortKey(_:)``).
    private struct SortKey: Comparable {
        /// 0 for rear lenses, 1 for front lenses.
        let group: Int
        /// The magnification, or the largest finite value when unknown.
        let magnification: Double

        static func < (left: SortKey, right: SortKey) -> Bool {
            (left.group, left.magnification) < (right.group, right.magnification)
        }
    }
}
