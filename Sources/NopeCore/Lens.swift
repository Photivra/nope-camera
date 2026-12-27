import Foundation

/// One physical camera on the device, described as plain data.
///
/// Stability: stable since 1.2.
///
/// Lenses are discovered at run time by a ``CaptureBackend``; an interface renders them without
/// knowing the hardware (AGENTS.md, "Capabilities are data"). Every range is what the camera
/// reported for the format the app uses, so it can differ between devices and iOS versions.
public struct Lens: Identifiable, Equatable, Sendable {
    /// Where a lens sits and how wide it sees.
    public enum Kind: Equatable, Sendable, CaseIterable {
        /// The rear ultra wide camera.
        case ultraWide
        /// The rear wide (main) camera.
        case wide
        /// A rear telephoto camera.
        case telephoto
        /// The front camera.
        case front
    }

    /// Which of a foldable iPhone's two displays a front camera sits beside: on the iPhone Duo,
    /// 'builtInOuterUltraWideCamera' faces the person using the outer display and
    /// 'builtInInnerUltraWideCamera' the person using the inner one (`AVCaptureDevice.h`, iOS
    /// 27.1; docs/plans/notes-1.1/FL.md). An interface passes the display its camera screen is
    /// shown on (``CameraIntent/setDisplay(_:)``) so the front camera matches it.
    public enum Display: Equatable, Sendable, CaseIterable {
        /// The outer display, used while the device is closed.
        case outer
        /// The inner display, used while the device is open.
        case inner
    }

    /// A stable identifier for this lens on this device, supplied by the backend.
    ///
    /// It identifies the lens only within the app and is never written to a photo.
    public let id: String

    /// Where the lens sits and how wide it sees.
    public let kind: Kind

    /// The four-character code of the lens's single-frame Bayer RAW pixel format, such as
    /// `bgg4`, or `nil` when the lens has no Bayer RAW format.
    ///
    /// When it's `nil`, the lens can only give ``processedFallback``, which has some device
    /// processing, and the interface must say so (issue #1, "No-RAW fallback").
    public let bayerRAWFormat: String?

    /// The least-processed format the lens can give when it has no Bayer RAW.
    public let processedFallback: ProcessedFallback

    /// The formats the app added that this lens offers (``AddedPhotoFormat``), in the app's order;
    /// empty for an app that adds none, and on a lens its formats don't cover. The app's capture
    /// code reports them (`AddedPhotoCapturing` in NopeCapture), and the app chooses one with
    /// ``CameraIntent/setAddedFormat(_:)``. New in 1.3.
    public let addedFormats: [AddedPhotoFormat]

    /// The lens's name on the system camera's zoom scale, relative to the rear wide camera: 0.5
    /// for a typical ultra wide, 1 for the wide camera, 5 for a 5× telephoto. `nil` when unknown.
    ///
    /// A front lens has no rear wide camera to compare with. It is `nil` when the device has one
    /// front camera; on a device with two or more front cameras, it is each one's own name on the
    /// system's scale, such as 0.5 for 'Front Ultra Wide Camera' and 1 for 'Front Camera' on the
    /// iPad Air (5th generation), so the camera can offer them as a choice (``frontChoices(in:)``).
    ///
    /// It is a nominal name, not a measurement: it comes from the zoom factors the system's
    /// virtual cameras assign, as the built-in Camera app names lenses, and from each camera's
    /// field of view when the system reports none. It is for labels only: the app never zooms
    /// digitally.
    public let magnification: Double?

    /// The ISO values the lens supports in its photo format, or `nil` when unknown.
    public let isoRange: ClosedRange<Double>?

    /// The exposure durations the lens supports in its photo format, in seconds, or `nil` when
    /// unknown.
    public let exposureDurationRange: ClosedRange<Double>?

    /// The lens's aperture, as f-numbers. A fixed aperture has one stop.
    public let aperture: ApertureRange?

    /// The most frames one bracketed capture may contain on this lens; 0 when bracketing isn't
    /// supported or the value is unknown.
    public let maxBracketedPhotoCount: Int

    /// The photo sizes the lens's format supports, smallest first.
    public let photoDimensions: [PhotoDimensions]

    /// The manual controls the lens supports. ``ManualCapabilities/none`` when unknown.
    public let manualControls: ManualCapabilities

    /// The lens's focal length as it would be on a 35 mm film camera with the same angle of
    /// view, in millimeters, or `nil` when unknown. Computed from the field of view, so it is
    /// approximate. Full auto uses it for the handheld shutter rule (``AutoShutter``).
    public let equivalentFocalLength: Double?

    /// The flash modes the lens supports, as the photo output reported them for this camera.
    /// Empty, or only ``FlashMode/off``, when the lens has no flash. Always empty for the front
    /// camera: the app uses no screen flash (issue #38).
    public let flashModes: [FlashMode]

    /// Whether the lens has a torch: a light that can stay on while framing and taking photos.
    public let hasTorch: Bool

    /// Whether the app can turn off the camera's geometric distortion correction on this lens,
    /// as the camera reports it (issue #80): ``DistortionCorrection/turnedOff`` where it can,
    /// ``DistortionCorrection/notSwitchable`` where it can't. What a processed photo actually
    /// gets also depends on the app's choice
    /// (``DistortionCorrection/applying(correctsDistortion:)``,
    /// ``CameraModel/selectedLensDistortionCorrection``). It affects only the processed photo: RAW
    /// never has the correction applied (``DistortionCorrection``).
    public let distortionCorrection: DistortionCorrection

    /// The closest distance the lens can focus at, in millimeters, as the camera reports it
    /// (`AVCaptureDevice.minimumFocusDistance`), or `nil` when the camera reports it as unknown
    /// (−1). Used only to compare lenses for the close-up hint (``CameraModel/closeUpLens``); it
    /// is never shown: no device check has confirmed a value yet (docs/design/BRACKETING.md,
    /// check D5).
    public let minimumFocusDistance: Double?

    /// Whether the camera reports lens stabilization for this lens: the photo output's
    /// `isLensStabilizationDuringBracketedCaptureSupported` with this lens selected, the only
    /// public signal found (docs/design/device-feedback-1.0.md, section 4). `false` when it
    /// isn't reported. Whether it is true for each lens is a device check (docs/TESTING.md,
    /// checks S1 and S2). A photo is taken stabilized only when its request asks
    /// (``CaptureRequest/stabilizesLens``), and only then does it move the steady hint's limit
    /// (``AutoShutter/steadyLimit(for:stabilizes:)``).
    public let reportsStabilization: Bool

    /// Whether the camera says when it finds light that flickers (``ExposureReading/findsFlicker``):
    /// `AVCaptureDevice.supportedExposureSignals` holds `flicker`, from iOS 27 on. `false` when it
    /// isn't reported. Which cameras do is a device check (docs/TESTING.md).
    public let reportsFlicker: Bool

    /// The display this front camera sits beside on a device with two displays (``Display``), or
    /// `nil` for every other camera, including the front camera of a device with one display.
    public let display: Display?

    /// Creates a lens description.
    ///
    /// - Parameters:
    ///   - id: A stable identifier for the lens within the app.
    ///   - kind: Where the lens sits and how wide it sees.
    ///   - bayerRAWFormat: The four-character code of the Bayer RAW pixel format, or `nil` when
    ///     the lens has none.
    ///   - processedFallback: The least-processed format without RAW. Defaults to HEIF.
    ///   - magnification: The lens's name on the system camera's zoom scale, relative to the rear
    ///     wide camera, or `nil`.
    ///   - isoRange: The supported ISO values, or `nil` when unknown.
    ///   - exposureDurationRange: The supported exposure durations in seconds, or `nil`.
    ///   - aperture: The aperture range, or `nil` when unknown.
    ///   - maxBracketedPhotoCount: The most frames in one bracketed capture, or 0.
    ///   - photoDimensions: The supported photo sizes, smallest first.
    ///   - manualControls: The manual controls the lens supports. Defaults to none.
    ///   - equivalentFocalLength: The 35 mm-equivalent focal length in millimeters, or `nil`.
    ///   - flashModes: The flash modes the lens supports. Defaults to none.
    ///   - hasTorch: Whether the lens has a torch. Defaults to `false`.
    ///   - distortionCorrection: Whether the app can turn off the camera's geometric distortion
    ///     correction. Defaults to ``DistortionCorrection/notSwitchable``, which claims least.
    ///   - minimumFocusDistance: The closest focus distance in millimeters, or `nil` when
    ///     unknown. Defaults to `nil`.
    ///   - reportsStabilization: Whether the camera reports lens stabilization for the lens.
    ///     Defaults to `false`, which claims least.
    ///   - reportsFlicker: Whether the camera says when it finds light that flickers. Defaults to
    ///     `false`, which claims least.
    ///   - display: The display a front camera sits beside on a device with two displays, or
    ///     `nil`. Defaults to `nil`.
    ///   - addedFormats: The formats the app added that the lens offers. Defaults to none.
    public init(
        id: String,
        kind: Kind,
        bayerRAWFormat: String?,
        processedFallback: ProcessedFallback = .heif,
        magnification: Double? = nil,
        isoRange: ClosedRange<Double>? = nil,
        exposureDurationRange: ClosedRange<Double>? = nil,
        aperture: ApertureRange? = nil,
        maxBracketedPhotoCount: Int = 0,
        photoDimensions: [PhotoDimensions] = [],
        manualControls: ManualCapabilities = .none,
        equivalentFocalLength: Double? = nil,
        flashModes: [FlashMode] = [],
        hasTorch: Bool = false,
        distortionCorrection: DistortionCorrection = .notSwitchable,
        minimumFocusDistance: Double? = nil,
        reportsStabilization: Bool = false,
        reportsFlicker: Bool = false,
        display: Display? = nil,
        addedFormats: [AddedPhotoFormat] = []
    ) {
        self.id = id
        self.kind = kind
        self.bayerRAWFormat = bayerRAWFormat
        self.processedFallback = processedFallback
        self.magnification = magnification
        self.isoRange = isoRange
        self.exposureDurationRange = exposureDurationRange
        self.aperture = aperture
        self.maxBracketedPhotoCount = maxBracketedPhotoCount
        self.photoDimensions = photoDimensions
        self.manualControls = manualControls
        self.equivalentFocalLength = equivalentFocalLength
        self.flashModes = flashModes
        self.hasTorch = hasTorch
        self.distortionCorrection = distortionCorrection
        self.minimumFocusDistance = minimumFocusDistance
        self.reportsStabilization = reportsStabilization
        self.reportsFlicker = reportsFlicker
        self.display = display
        self.addedFormats = addedFormats
    }

    /// The format the app added with an identifier, when this lens offers it.
    ///
    /// - Parameter id: The format's identifier, or `nil`.
    /// - Returns: The format, or `nil` when the lens doesn't offer it.
    public func addedFormat(withID id: AddedPhotoFormat.ID?) -> AddedPhotoFormat? {
        addedFormats.first { $0.id == id }
    }

    /// Whether this lens delivers single-frame Bayer RAW.
    public var supportsBayerRAW: Bool {
        bayerRAWFormat != nil
    }

    /// The 24 MP size AVFoundation delivers only through deferred photo delivery, which the app
    /// turns off: "The maxPhotoDimensions setting for 24MP (5712, 4284), when supported, is only
    /// serviced as 24MP via deferred photo delivery" (`AVCapturePhotoOutput.h`).
    static let deferredOnlySize = PhotoDimensions(width: 5712, height: 4284)

    /// The photo sizes a person can choose between on this lens, smallest first (issue #57), or
    /// an empty list when there is no choice.
    ///
    /// - A lens with Bayer RAW has no choice: its RAW is always the sensor's binned 12 MP readout,
    ///   whatever the photo size (capability survey, item 1), and its HEIF and JPEG are developed
    ///   from that RAW (their size is ``OutputSize``).
    /// - A lens without Bayer RAW offers the sizes its format reports
    ///   (`supportedMaxPhotoDimensions`) for its processed fallback, without the deferred-only
    ///   24 MP size.
    /// - Fewer than two sizes is no choice.
    public var photoSizeChoices: [PhotoDimensions] {
        guard !supportsBayerRAW else { return [] }
        let choices = photoDimensions.filter { $0 != Self.deferredOnlySize }.sorted { $0.pixelCount < $1.pixelCount }
        return choices.count > 1 ? choices : []
    }

    /// The default photo size: the smallest the lens reports, the camera's own default
    /// (`AVCapturePhotoSettings.maxPhotoDimensions`) and the size the app has always used.
    public var defaultPhotoSize: PhotoDimensions? {
        photoDimensions.min { $0.pixelCount < $1.pixelCount }
    }

    /// Whether this is a front lens that sees wider than the default front lens: one with a
    /// magnification below 1, such as the iPad Air (5th generation)'s 'Front Ultra Wide Camera'.
    /// Interfaces name it "Front Ultra Wide".
    public var isFrontUltraWide: Bool {
        kind == .front && (magnification ?? 1) < 1
    }

    /// The front lenses a camera offers as a choice: every front lens, in display order, when
    /// there are two or more and each has a magnification (``magnification``); otherwise none.
    /// While one of them is in use, the lens buttons show these in place of the rear lenses.
    ///
    /// - Parameter lenses: The device's lenses, in display order.
    /// - Returns: The front lenses to offer, or an empty array.
    public static func frontChoices(in lenses: [Lens]) -> [Lens] {
        let fronts = lenses.filter { $0.kind == .front }
        guard fronts.count > 1, fronts.allSatisfy({ $0.magnification != nil }) else { return [] }
        return fronts
    }

    /// The lenses a device offers under a front lens choice (issue #297): all of them, or, with
    /// ``FrontLensOffer/uncroppedOnly`` on a device whose front camera offers more than one view
    /// (``frontChoices(in:)`` of the front lenses not beside a display), only the view that is not
    /// a crop of another: the widest, the one with the lowest ``magnification``. It keeps its
    /// magnification, so it is still the front ultra wide lens (``isFrontUltraWide``) where it is
    /// one, and it is the device's only front lens, so Switch Camera goes to it. Rear lenses and
    /// front lenses beside a display are always kept.
    ///
    /// Why the widest: a crop of a camera's picture always sees less of the scene than the
    /// picture it is cut from. On the iPad Air (5th generation) both front views report a 1.65 mm
    /// focal length, and 1× is 28 mm and 0.5× 19 mm in 35 mm terms, with 1× at most 3088 and
    /// 0.5× 4032 pixels wide, so 1× is a crop of the 0.5× view (measured on the device on
    /// 2026-12-11; docs/TESTING.md, "Two front cameras on a device"). That both are one camera
    /// rests on Apple's technical specifications, which list one front camera.
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses, in display order.
    ///   - offer: Which front lenses are offered.
    /// - Returns: The lenses offered, in display order.
    public static func offered(_ lenses: [Lens], front offer: FrontLensOffer) -> [Lens] {
        guard offer == .uncroppedOnly else { return lenses }
        let views = frontChoices(in: lenses.filter { $0.display == nil })
        // frontChoices(in:) returns only lenses with a magnification, or none.
        let magnified = views.compactMap { view in view.magnification.map { (lens: view, magnification: $0) } }
        guard let widest = magnified.min(by: { $0.magnification < $1.magnification })?.lens else { return lenses }
        return lenses.filter { lens in lens.id == widest.id || !views.contains { $0.id == lens.id } }
    }

    /// The front lens the camera uses unless the person chose another: on a device with two
    /// displays, the front camera beside the display the camera is shown on
    /// (``frontBeside(_:in:)``); otherwise the front lens named 1× (docs/plans/notes-1.1/FL.md:
    /// the default front lens stays 1×), else the first front lens without a magnification below
    /// 1, else the first front lens. `nil` without a front lens.
    ///
    /// On a device with one front camera this is that camera, as before.
    ///
    /// - Parameters:
    ///   - lenses: The device's lenses, in display order.
    ///   - display: The display the camera is shown on, or `nil` when it isn't known or the
    ///     device has one display.
    /// - Returns: The default front lens.
    public static func defaultFront(in lenses: [Lens], display: Display? = nil) -> Lens? {
        if let beside = frontBeside(display, in: lenses) { return beside }
        let fronts = lenses.filter { $0.kind == .front }
        return fronts.first { $0.magnification == 1 } ?? fronts.first { !$0.isFrontUltraWide } ?? fronts.first
    }

    /// The front lens beside a display (``display``), or `nil` when the display isn't known or
    /// no front lens sits beside it.
    ///
    /// - Parameters:
    ///   - display: The display the camera is shown on, or `nil`.
    ///   - lenses: The device's lenses, in display order.
    /// - Returns: The front lens beside that display.
    public static func frontBeside(_ display: Display?, in lenses: [Lens]) -> Lens? {
        guard let display else { return nil }
        return lenses.first { $0.kind == .front && $0.display == display }
    }

    /// The front ultra wide lens (``isFrontUltraWide``), the widest when there are several, or
    /// `nil` when the device offers none.
    ///
    /// - Parameter lenses: The device's lenses, in display order.
    /// - Returns: The front ultra wide lens.
    public static func frontUltraWide(in lenses: [Lens]) -> Lens? {
        var widest: (lens: Lens, magnification: Double)?
        for lens in lenses where lens.kind == .front {
            guard let magnification = lens.magnification, magnification < 1 else { continue }
            if magnification < widest?.magnification ?? 1 { widest = (lens, magnification) }
        }
        return widest?.lens
    }

    /// The photo size to configure for a person's choice: the choice when the lens offers it
    /// (``photoSizeChoices``), otherwise ``defaultPhotoSize``.
    ///
    /// - Parameter choice: The size the person chose for this lens, or `nil`.
    /// - Returns: The size, or `nil` when the lens reported none.
    public func photoSize(for choice: PhotoDimensions?) -> PhotoDimensions? {
        guard let choice, photoSizeChoices.contains(choice) else { return defaultPhotoSize }
        return choice
    }
}
