import AVFoundation
import NopeCore

/// One camera as the hardware reported it, copied into plain values.
///
/// ``SystemCaptureHardware`` fills it from `AVCaptureDevice`, its active photo format and the
/// photo output; ``LensCatalog`` turns a list of them into `NopeCore` lenses. Keeping the
/// values plain lets the catalog be tested without a camera.
struct CameraDeviceDescription: Equatable, Sendable {
    /// The kind of camera, from `AVCaptureDevice.DeviceType`.
    enum DeviceType: Equatable, Sendable {
        /// `builtInWideAngleCamera`.
        case wideAngle
        /// `builtInUltraWideCamera`.
        case ultraWide
        /// `builtInTelephotoCamera`.
        case telephoto
        /// `builtInOuterUltraWideCamera` (iOS 27.1): on iPhone Duo, the physical camera above
        /// the outer display, one of its two front cameras (`AVCaptureDevice.h`; Apple,
        /// "Choosing a camera by the direction it faces").
        case outerUltraWide
        /// `builtInInnerUltraWideCamera` (iOS 27.1): on iPhone Duo, the physical camera above
        /// the inner display, the other of its two front cameras.
        case innerUltraWide
        /// Any other type, including virtual multi-camera, TrueDepth and LiDAR devices.
        case other

        /// Converts an AVFoundation device type.
        ///
        /// - Parameter type: The device's `deviceType`.
        init(_ type: AVCaptureDevice.DeviceType) {
            switch type {
            case .builtInWideAngleCamera: self = .wideAngle
            case .builtInUltraWideCamera: self = .ultraWide
            case .builtInTelephotoCamera: self = .telephoto
            case Self.outerUltraWideType: self = .outerUltraWide
            case Self.innerUltraWideType: self = .innerUltraWide
            default: self = .other
            }
        }

        /// `AVCaptureDevice.DeviceType.builtInOuterUltraWideCamera`, named by its raw value so
        /// that the app, which supports iOS 26, can compare with it without an availability
        /// check; the type exists from iOS 27.1 on (`AVCaptureDevice.h`). A unit test checks the
        /// raw value against the SDK's constant.
        static let outerUltraWideType = AVCaptureDevice.DeviceType(rawValue: "AVCaptureDeviceTypeBuiltInOuterUltraWideCamera")

        /// `AVCaptureDevice.DeviceType.builtInInnerUltraWideCamera`, named by its raw value as
        /// ``outerUltraWideType`` is.
        static let innerUltraWideType = AVCaptureDevice.DeviceType(rawValue: "AVCaptureDeviceTypeBuiltInInnerUltraWideCamera")

        /// The physical camera types the app discovers (`AVCaptureDevice.DiscoverySession`), in
        /// the order it asks for them. Virtual multi-camera devices are never asked for.
        ///
        /// On iPhone Duo the wide angle and ultra wide types return the *virtual* front camera at
        /// the front, which the app drops; the physical front cameras are the outer and inner
        /// ultra wide types (Apple, "Choosing a camera by the direction it faces";
        /// `AVCaptureDevice.h`).
        ///
        /// - Parameter includesDuoTypes: Whether to ask for the iPhone Duo's outer and inner ultra
        ///   wide types: `true` only from iOS 27.1 on, where they exist (``SystemCaptureHardware``
        ///   decides).
        /// - Returns: The types to discover.
        static func discoveryTypes(includesDuoTypes: Bool) -> [AVCaptureDevice.DeviceType] {
            let types: [AVCaptureDevice.DeviceType] = [
                .builtInWideAngleCamera, .builtInUltraWideCamera, .builtInTelephotoCamera,
            ]
            return includesDuoTypes ? types + [outerUltraWideType, innerUltraWideType] : types
        }
    }

    /// Which side of the device the camera faces.
    enum Position: Equatable, Sendable {
        /// The rear of the device.
        case back
        /// The screen side.
        case front
        /// Not reported, or a value added in a later iOS.
        case unspecified

        /// Converts an AVFoundation position.
        ///
        /// - Parameter position: The device's `position`.
        init(_ position: AVCaptureDevice.Position) {
            switch position {
            case .back: self = .back
            case .front: self = .front
            default: self = .unspecified
            }
        }
    }

    /// One RAW pixel format the photo output offers with this camera.
    struct RAWPixelFormat: Equatable, Sendable {
        /// The pixel format code, such as `'bgg4'`.
        let code: UInt32
        /// Whether it is Bayer RAW (`AVCapturePhotoOutput.isBayerRAWPixelFormat(_:)`), rather
        /// than Apple ProRAW.
        let isBayer: Bool

        /// Creates a RAW format description.
        ///
        /// - Parameters:
        ///   - code: The pixel format code.
        ///   - isBayer: Whether it is Bayer RAW.
        init(code: UInt32, isBayer: Bool) {
            self.code = code
            self.isBayer = isBayer
        }
    }

    /// The device's `uniqueID`. Used only to reopen the device; never written to a photo.
    let uniqueID: String

    /// The kind of camera.
    let deviceType: DeviceType

    /// Which side the camera faces.
    let position: Position

    /// Whether the device is a virtual device built from several cameras. Never opened or
    /// captured with: it can fuse frames (AGENTS.md, "Honesty").
    let isVirtual: Bool

    /// The RAW pixel formats the photo output offers with this camera, Apple ProRAW off.
    let rawPixelFormats: [RAWPixelFormat]

    /// Whether the photo output offers HEVC (HEIF) encoding with this camera.
    let supportsHEVC: Bool

    /// The ISO range of the active photo format.
    let isoRange: ClosedRange<Double>

    /// The exposure duration range of the active photo format, in seconds.
    let exposureDurationRange: ClosedRange<Double>

    /// The aperture, as f-numbers.
    let aperture: ApertureRange

    /// The most frames in one bracketed capture (`maxBracketedCapturePhotoCount`).
    let maxBracketedPhotoCount: Int

    /// The active format's `supportedMaxPhotoDimensions`, in the order reported.
    let photoDimensions: [PhotoDimensions]

    /// The active format's horizontal field of view, in degrees (`videoFieldOfView`).
    let fieldOfViewDegrees: Double

    /// Whether the camera lets apps turn its geometric distortion correction off
    /// (`isGeometricDistortionCorrectionSupported`); the app then does (issue #80).
    let canTurnOffDistortionCorrection: Bool

    /// The camera's answers about manual control.
    let manualControls: ManualControlSupport

    /// The flash modes the photo output supports with this camera attached
    /// (`AVCapturePhotoOutput.supportedFlashModes`).
    let flashModes: [FlashMode]

    /// Whether the camera has a torch that can be turned on (`hasTorch` and
    /// `isTorchModeSupported(.on)`).
    let hasTorch: Bool

    /// The camera's `minimumFocusDistance`, in millimeters; −1 or any negative value when the
    /// camera reports it as unknown.
    let minimumFocusDistance: Int

    /// Whether the photo output supports lens stabilization with this camera attached
    /// (`isLensStabilizationDuringBracketedCaptureSupported`), the only public signal of lens
    /// stabilization found (docs/design/device-feedback-1.0.md, section 4).
    let reportsStabilization: Bool

    /// Whether the camera's `supportedExposureSignals` holds `flicker` (iOS 27): it then says when it
    /// finds light that flickers.
    let reportsFlicker: Bool

    /// The camera's `displayVideoZoomFactorMultiplier`: the ratio by which the system's own
    /// interfaces show its zoom factor ("if the videoZoomFactor property value is 1.0 and the
    /// displayVideoZoomFactorMultiplier property value is 0.5, then multiplying 1.0 and 0.5
    /// produces 0.5", `AVCaptureDevice.h`), or `nil` when not read. On the iPad Air (5th
    /// generation) 'Front Ultra Wide Camera' reports 0.5 and 'Front Camera' 1.0 (device probe,
    /// 2026-12-09). ``LensCatalog`` names front lenses with it when a device has two or more.
    let displayVideoZoomFactorMultiplier: Double?

    /// The photo formats the app's capture step offers with this camera (``AddedPhotoCapturing``),
    /// in its order; empty for an app that adds none.
    let addedFormats: [AddedPhotoFormat]

    /// Creates a camera description.
    ///
    /// - Parameters:
    ///   - uniqueID: The device's `uniqueID`.
    ///   - deviceType: The kind of camera.
    ///   - position: Which side the camera faces.
    ///   - isVirtual: Whether it is a virtual multi-camera device.
    ///   - rawPixelFormats: The RAW pixel formats offered, Apple ProRAW off.
    ///   - supportsHEVC: Whether HEVC (HEIF) encoding is offered.
    ///   - isoRange: The ISO range of the photo format.
    ///   - exposureDurationRange: The exposure duration range, in seconds.
    ///   - aperture: The aperture, as f-numbers.
    ///   - maxBracketedPhotoCount: The most frames in one bracketed capture.
    ///   - photoDimensions: The supported maximum photo sizes, as reported.
    ///   - fieldOfViewDegrees: The horizontal field of view, in degrees.
    ///   - canTurnOffDistortionCorrection: Whether the camera lets apps turn its geometric
    ///     distortion correction off. Defaults to `false`.
    ///   - manualControls: The camera's answers about manual control. Defaults to none.
    ///   - flashModes: The supported flash modes. Defaults to none.
    ///   - hasTorch: Whether the camera has a torch. Defaults to `false`.
    ///   - minimumFocusDistance: The minimum focus distance in millimeters, or −1 when unknown.
    ///     Defaults to −1.
    ///   - reportsStabilization: Whether the photo output supports lens stabilization with this
    ///     camera. Defaults to `false`.
    ///   - reportsFlicker: Whether the camera says when it finds light that flickers. Defaults to
    ///     `false`.
    ///   - displayVideoZoomFactorMultiplier: The camera's display zoom multiplier, or `nil`.
    ///     Defaults to `nil`.
    ///   - addedFormats: The formats the app's capture step offers with this camera. Defaults to
    ///     none.
    init(
        uniqueID: String, deviceType: DeviceType, position: Position, isVirtual: Bool,
        rawPixelFormats: [RAWPixelFormat], supportsHEVC: Bool, isoRange: ClosedRange<Double>,
        exposureDurationRange: ClosedRange<Double>, aperture: ApertureRange, maxBracketedPhotoCount: Int,
        photoDimensions: [PhotoDimensions], fieldOfViewDegrees: Double, canTurnOffDistortionCorrection: Bool = false,
        manualControls: ManualControlSupport = .none,
        flashModes: [FlashMode] = [], hasTorch: Bool = false, minimumFocusDistance: Int = -1,
        reportsStabilization: Bool = false, reportsFlicker: Bool = false,
        displayVideoZoomFactorMultiplier: Double? = nil, addedFormats: [AddedPhotoFormat] = []
    ) {
        self.uniqueID = uniqueID
        self.deviceType = deviceType
        self.position = position
        self.isVirtual = isVirtual
        self.rawPixelFormats = rawPixelFormats
        self.supportsHEVC = supportsHEVC
        self.isoRange = isoRange
        self.exposureDurationRange = exposureDurationRange
        self.aperture = aperture
        self.maxBracketedPhotoCount = maxBracketedPhotoCount
        self.photoDimensions = photoDimensions
        self.fieldOfViewDegrees = fieldOfViewDegrees
        self.canTurnOffDistortionCorrection = canTurnOffDistortionCorrection
        self.manualControls = manualControls
        self.flashModes = flashModes
        self.hasTorch = hasTorch
        self.minimumFocusDistance = minimumFocusDistance
        self.reportsStabilization = reportsStabilization
        self.reportsFlicker = reportsFlicker
        self.displayVideoZoomFactorMultiplier = displayVideoZoomFactorMultiplier
        self.addedFormats = addedFormats
    }
}

/// One of the system's virtual multi-camera devices, read only for the zoom factors it assigns
/// its cameras (``LensCatalog/systemMagnifications(wideID:virtualCameras:)``). Never opened or
/// captured with (AGENTS.md, "Honesty").
struct VirtualCameraDescription: Equatable, Sendable {
    /// The `uniqueID` of each constituent camera, in `constituentDevices` order.
    let constituentIDs: [String]

    /// `virtualDeviceSwitchOverVideoZoomFactors`: the zoom factor at which each constituent
    /// after the first takes over, one fewer than ``constituentIDs`` and in the same order.
    let switchOverZoomFactors: [Double]

    /// Creates a virtual camera description.
    ///
    /// - Parameters:
    ///   - constituentIDs: The constituent cameras' `uniqueID`s, in order.
    ///   - switchOverZoomFactors: The switch-over zoom factors, in order.
    init(constituentIDs: [String], switchOverZoomFactors: [Double]) {
        self.constituentIDs = constituentIDs
        self.switchOverZoomFactors = switchOverZoomFactors
    }
}
