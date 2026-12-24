import Foundation

/// What the app saves for each photo: the file formats, the metadata choices, and the picture style
/// and file options of the HEIF and JPEG copies.
///
/// Stability: stable since 1.2.
///
/// ``CameraModel/saveSettings`` holds the current value. The format rule from issue #1,
/// "Formats", lives here: RAW only by default (issue #80), any combination of RAW, HEIF and JPEG, and
/// never none. A lens without Bayer RAW always saves its labeled processed fallback instead.
public struct SaveSettings: Equatable, Codable, Sendable {
    /// The formats saved for a photo taken with a Bayer RAW lens. Never empty.
    public private(set) var formats: Set<PhotoFormat>

    /// The metadata choices, including the signature switch.
    public var metadata: MetadataSettings

    /// The settings on first launch and for Factory Defaults: RAW only and ``MetadataSettings/init()``
    /// (signing off). Stored settings are decoded as saved, so a person's own choices are kept.
    ///
    /// Settings saved before 1.2.0 also hold `developedLook` ("standard" or "flat"), the Look
    /// setting that issue #353 removed (decisions 206 and 207). Decoding ignores it, so a stored
    /// or preset Standard is read as the app's own development (`DevelopmentOptions`) and nothing
    /// else in it resets.
    public init() {
        formats = PhotoFormat.defaultSelection
        metadata = MetadataSettings()
    }

    /// Which processed copy is paired with the RAW in Photos when RAW, HEIF and JPEG are all
    /// saved. Stored as an optional so settings saved before it existed still decode; read
    /// ``rawPairing``.
    private var storedRAWPairing: RAWPairing?

    /// Whether front camera photos are saved mirrored. Stored as an optional so settings saved
    /// before it existed still decode; read ``mirrorsFrontCamera``.
    private var storedMirrorsFrontCamera: Bool?

    /// How the HEIF and JPEG copies are encoded. Stored as an optional so settings saved before
    /// it existed still decode; read ``fileOptions``.
    private var storedFileOptions: DevelopedFileOptions?

    /// Whether a styled copy gets the standard tone curve first. Stored as an optional so
    /// settings saved before it existed still decode; read ``toneCurveWithStyles``.
    private var storedToneCurveWithStyles: Bool?

    /// Whether an unmodified copy is saved beside a styled one. Stored as an optional so
    /// settings saved before it existed still decode; read ``alsoSaveUnmodified``.
    private var storedAlsoSaveUnmodified: Bool?

    /// Whether a RAW file holds the style in use. Stored as an optional so settings saved before
    /// it existed still decode, as off; read ``storesPictureStyleInRAW``.
    private var storedStoresPictureStyleInRAW: Bool?

    /// Whether the camera names the active style. Stored as an optional so settings saved
    /// before it existed still decode; read ``showsPictureStyleName``.
    private var storedShowsPictureStyleName: Bool?

    /// Whether a swipe with no style turned on shows the hint. Stored as an optional so settings
    /// saved before it existed still decode; read ``showsPictureStyleSwipeHint``.
    private var storedShowsPictureStyleSwipeHint: Bool?

    /// The chosen picture style itself, with its table: set by the model from the person's
    /// library whenever the library or ``chosenPictureStyle`` changes, and never encoded, so no
    /// preset or stored setting holds a table (plan section 4.6). `nil` when no style is chosen,
    /// or the chosen one is no longer in the library or is disabled.
    public var pictureStyle: PictureStyle?

    /// Whether every name the app gives a saved photo in Photos is random (Neutral File Names,
    /// issue #133; ``ExportFileName``). `false` unless set.
    ///
    /// It travels with the other save settings to ``CameraModel/saveSettings``, but it is never
    /// encoded (`CodingKeys`): ``NopeSettings`` stores it under its own key and sets it here, so
    /// no preset, which holds the encoded save settings, stores or changes it (docs/plans/
    /// 1.1.0.md, 3.10).
    public var neutralFileNames = false

    /// What Share… in the Last Photo viewer shares (When Sharing, issue #132). As Saved unless
    /// set. Like ``neutralFileNames`` it travels to ``CameraModel/saveSettings`` and is never
    /// encoded: ``NopeSettings`` stores it under its own key.
    public var whenSharing = WhenSharing.asSaved

    /// Whether the camera may show "Hold it steady or use a tripod." (Show Steady Hint, issue
    /// #178; ``NopeSettings/showsSteadyHint``). On unless set. It isn't about the file: it rides
    /// with the save settings only because they are the settings the app already passes to the
    /// camera, so ``CameraModel/showsSteadyHint`` can read it without ``NopeSettings``. Like
    /// ``neutralFileNames`` it is never encoded: ``NopeSettings`` stores it under its own key.
    public var showsSteadyHint = true

    /// The encoded properties: every stored property except ``neutralFileNames``,
    /// ``whenSharing`` and ``showsSteadyHint``.
    private enum CodingKeys: String, CodingKey {
        /// ``formats``.
        case formats
        /// ``metadata``.
        case metadata
        /// ``rawPairing``'s stored value.
        case storedRAWPairing
        /// ``mirrorsFrontCamera``'s stored value.
        case storedMirrorsFrontCamera
        /// ``fileOptions``' stored value.
        case storedFileOptions
        /// ``chosenPictureStyle``.
        case chosenPictureStyle
        /// ``toneCurveWithStyles``' stored value.
        case storedToneCurveWithStyles
        /// ``alsoSaveUnmodified``'s stored value.
        case storedAlsoSaveUnmodified
        /// ``storesPictureStyleInRAW``'s stored value.
        case storedStoresPictureStyleInRAW
        /// ``showsPictureStyleName``'s stored value.
        case storedShowsPictureStyleName
        /// ``showsPictureStyleSwipeHint``'s stored value.
        case storedShowsPictureStyleSwipeHint
    }

    /// Which processed copy Photos keeps with the RAW when RAW, HEIF and JPEG are all saved
    /// (issue #50). ``RAWPairing/heif`` by default. Applies only while
    /// ``offersRAWPairingChoice`` is `true`; otherwise the one processed copy is paired.
    public var rawPairing: RAWPairing {
        get { storedRAWPairing ?? .heif }
        set { storedRAWPairing = newValue == .heif ? nil : newValue }
    }

    /// Whether a choice of ``rawPairing`` applies: RAW, HEIF and JPEG are all selected.
    public var offersRAWPairingChoice: Bool {
        formats.isSuperset(of: [.raw, .heif, .jpeg])
    }

    /// Whether photos from the front camera are saved mirrored, as the viewfinder shows them
    /// (issue #45). Off by default (owner decision): photos are saved as others see you, so
    /// text reads correctly. The mirroring is an orientation value only; no pixel of the RAW
    /// changes (``MetadataPlan/mirroredOrientation(_:)``).
    public var mirrorsFrontCamera: Bool {
        get { storedMirrorsFrontCamera ?? false }
        set { storedMirrorsFrontCamera = newValue ? true : nil }
    }

    /// The picture style chosen for the HEIF and JPEG copies, or `nil` for None, the default
    /// (plan decisions PS4 and PS7). Presets save it by identifier, never the table (PS13).
    public var chosenPictureStyle: PictureStyleID?

    /// Whether a styled copy is developed with the decoder's standard tone curve before the
    /// style (Tone Curve with Styles, plan decision PS24). Off by default: the style goes on the
    /// no-curve development.
    public var toneCurveWithStyles: Bool {
        get { storedToneCurveWithStyles ?? false }
        set { storedToneCurveWithStyles = newValue ? true : nil }
    }

    /// Whether the unmodified copy is saved too, as its own item in Photos, when a style is
    /// applied (Also Save Unmodified, plan decision PS23). Off by default: one copy per photo.
    public var alsoSaveUnmodified: Bool {
        get { storedAlsoSaveUnmodified ?? false }
        set { storedAlsoSaveUnmodified = newValue ? true : nil }
    }

    /// Whether a RAW file holds the picture style in use as develop settings (Picture Style in RAW
    /// Files, issue #362), in an app whose saver can write them (``PhotoSaver/canStoreStyleInRAW``).
    ///
    /// Off by default, the private choice (the maintainer's decision of 2026-12-23): the same style
    /// is stored as the same bytes in every RAW, so it can link those photos to each other. Off, a
    /// DNG is written as if no style were in use, and with RAW as the only format no style applies.
    ///
    /// Stability: stable since 1.2.
    public var storesPictureStyleInRAW: Bool {
        get { storedStoresPictureStyleInRAW ?? false }
        set { storedStoresPictureStyleInRAW = newValue ? true : nil }
    }

    /// Whether the camera shows the active picture style's name beside the photo format (Show
    /// Style Name, issue #362). On by default. It changes no file: it rides with the picture
    /// style settings so that presets keep it with them.
    public var showsPictureStyleName: Bool {
        get { storedShowsPictureStyleName ?? true }
        set { storedShowsPictureStyleName = newValue ? nil : false }
    }

    /// Whether a sideways swipe on the camera with no picture style turned on shows the hint
    /// that leads to Picture Styles (Show Swipe Hint, issue #362, plan decision PS19). On by
    /// default. It changes no file: it rides with the picture style settings so that presets
    /// keep it with them. The app's configuration can still leave the hint out altogether.
    public var showsPictureStyleSwipeHint: Bool {
        get { storedShowsPictureStyleSwipeHint ?? true }
        set { storedShowsPictureStyleSwipeHint = newValue ? nil : false }
    }

    /// How the HEIF and JPEG copies are encoded (issue #57). ``DevelopedFileOptions/init()``
    /// by default. Never affects the RAW.
    public var fileOptions: DevelopedFileOptions {
        get { storedFileOptions ?? DevelopedFileOptions() }
        set { storedFileOptions = newValue.isDefault ? nil : newValue }
    }

    /// Selects or deselects a format. Deselecting the last selected format does nothing, so at
    /// least one format is always saved.
    ///
    /// - Parameters:
    ///   - format: The format.
    ///   - isSelected: Whether it is saved.
    /// - Returns: `false` if the change was refused because it would leave no format.
    @discardableResult
    public mutating func setFormat(_ format: PhotoFormat, isSelected: Bool) -> Bool {
        if isSelected {
            formats.insert(format)
            return true
        }
        guard formats != [format] else { return false }
        formats.remove(format)
        return true
    }
}
