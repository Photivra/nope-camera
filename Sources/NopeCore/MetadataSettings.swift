import Foundation

/// One optional metadata item a person can switch on or off.
///
/// Stability: stable since 1.2.
///
/// Each case is a row of the "Switches" table in `docs/PRIVACY.md` ("Metadata plan"). Removing
/// any of them never breaks the photo. Items the photo can't work without are locked and have no
/// case here (``MetadataField/Group/locked(_:)``). The Content Credentials signature has its own
/// switch outside this list (``MetadataSettings/signsPhotos``).
public enum MetadataItem: String, CaseIterable, Codable, Hashable, Sendable {
    /// Where the photo was taken: latitude, longitude and altitude (the EXIF GPS directory,
    /// ``MetadataField/gpsFields``). Written only while the person has allowed location access,
    /// from ``LocationTagging`` (issue #43). Direction and speed are never written.
    case location
    /// The date and time the photo was taken.
    case dateAndTime
    /// The fraction of a second of each timestamp.
    case subSecondTime
    /// The time zone offset of each timestamp.
    case timeZone
    /// The camera's make and model, such as the phone model.
    case cameraMakeAndModel
    /// The lens's make and model, and its focal length and aperture range.
    case lensMakeAndModel
    /// The exact camera model for RAW editors (DNG `UniqueCameraModel`). The DNG standard
    /// requires the tag, so when this item is off the app writes
    /// the app's ``MetadataTextOptions/genericCameraModel`` instead of removing it.
    case exactCameraModel
    /// The lens correction instructions in a DNG (opcode lists). The pixels are never corrected
    /// either way.
    case lensCorrections
    /// iOS's figures for the noise in a DNG (`NoiseProfile` and `NoiseReductionApplied`; DNG 1.7,
    /// chapter 4), which a RAW editor can start its noise reduction from. Both tags are optional
    /// in the DNG standard, and the pixels are the same either way.
    case noiseData
    /// The exposure settings: shutter speed, ISO, aperture, focal length and related EXIF tags.
    case exposureSettings
    /// The phone's system version, which the system writes as the software name.
    case systemVersion
    /// The camera maker's private notes. Apple's hold the time since the device restarted and
    /// per-photo identifiers, which can link photos.
    case makerNotes
    /// The photographer's name and copyright notice, written only when the person enters them
    /// (``MetadataSettings/ownerName`` and ``MetadataSettings/copyrightNotice``).
    case nameAndCopyright
    /// The app's name and version: the app's ``NopeBrand/softwareName`` and its version number.
    case appNameAndVersion
}

/// The person's metadata choices: the master switch, one switch per optional item, and the
/// signature switch.
///
/// Stability: stable since 1.2.
///
/// This is the settings model the Settings screens are built on, and the only input the
/// metadata allowlist takes (``MetadataPlan``). It holds the rules of `docs/PRIVACY.md`,
/// "Metadata plan", so an interface only shows the values and calls the mutating methods:
///
/// - "Remove all optional details" (``removesAllOptionalDetails``) is on by default, and then
///   every item is off.
/// - Turning any item on turns the master off; the interface then shows "Custom" (``isCustom``).
/// - Turning the master back on turns every item off again.
/// - Turning the master off turns on exactly the app's choice of items
///   (``NopeConfiguration/itemsOnWhenCustomizing``).
/// - Signing (``signsPhotos``) is outside the master switch and off by default (issue #80).
///
/// ```swift
/// var settings = MetadataSettings()          // master on, every item off
/// settings.set(.location, isOn: true)        // master off ("Custom"), location on
/// settings.setRemovesAllOptionalDetails(true) // every item off again
/// ```
///
/// The type is `Codable`, so an interface can store it; nothing in `NopeCore` writes it to disk.
public struct MetadataSettings: Equatable, Codable, Sendable {
    /// Whether "Remove all optional details" is on. When it is, ``enabledItems`` holds only
    /// details the app keeps outside the master switch (``NopeConfiguration/itemsOutsideRemoveAll``).
    public private(set) var removesAllOptionalDetails: Bool

    /// The optional items that are on. While ``removesAllOptionalDetails`` is on, only details
    /// the app keeps outside the master switch.
    public private(set) var enabledItems: Set<MetadataItem>

    /// Whether each photo is signed with Content Credentials. Outside the master switch; off by
    /// default (owner decision, issue #80): a signed photo names the app and its version as its
    /// maker (the manifest's claim generator, `docs/PRIVACY.md`, "Content Credentials"), so
    /// signing is the person's choice. A stored value is kept as saved.
    public var signsPhotos: Bool

    /// The name written as the photo's artist when ``MetadataItem/nameAndCopyright`` is on.
    /// Empty means nothing is written.
    public var ownerName: String

    /// The copyright notice written when ``MetadataItem/nameAndCopyright`` is on. Empty means
    /// nothing is written. ``NopeSettings/setCopyrightNotice(_:)`` stores what a person types,
    /// cleaned; an app that sets the text itself cleans it with ``CopyrightLine/cleaned(_:)``.
    public var copyrightNotice: String

    /// Whether files carry the standard file tags. Stored as an optional so settings saved before
    /// it existed still decode; read ``writesStandardFileTags``.
    private var storedWritesStandardFileTags: Bool?

    /// Whether files carry the tags the Exif standard requires that say nothing about the photo,
    /// the device or the person ("Standard File Tags", owner decision 2026-11-16): on by default,
    /// and outside the master switch, like ``signsPhotos``.
    ///
    /// When on, ``MetadataPlan`` writes into HEIF and JPEG files the EXIF `ExifVersion` (2.32),
    /// `ComponentsConfiguration` (Y, Cb, Cr), `FlashpixVersion` (1.0) and `ColorSpace` (sRGB, or
    /// uncalibrated for Display P3), into every file with a location the GPS `GPSVersionID`
    /// (2.3.0.0), and into a DNG whose date switch is off a `DateTime` of blanks and colons,
    /// the Exif standard's "unknown" form, instead of an empty string. Off writes the minimal set
    /// the app wrote before. None of the values identifies anything.
    public var writesStandardFileTags: Bool {
        get { storedWritesStandardFileTags ?? true }
        set { storedWritesStandardFileTags = newValue ? nil : false }
    }

    /// Whether a RAW file gets its preview. Stored as an optional so settings saved before it
    /// existed still decode; read ``writesRAWPreview``.
    private var storedWritesRAWPreview: Bool?

    /// Whether a saved DNG gets the small preview for file browsers the app's configuration asks
    /// for (``NopeConfiguration/dngPreview``, issue #131): on by default, and outside the master
    /// switch, because the preview is a picture and holds no details of its own.
    ///
    /// Off, ``MetadataPlan/dngPreview`` is ``DNGPreviewOptions/none``: no preview is made, and a
    /// DNG with one fails the read-back. An app that asks for no preview never gets one.
    public var writesRAWPreview: Bool {
        get { storedWritesRAWPreview ?? true }
        set { storedWritesRAWPreview = newValue ? nil : false }
    }

    /// Whether a styled photo names its picture style. Stored as an optional so settings saved
    /// before it existed still decode; read ``namesPictureStyle``.
    private var storedNamesPictureStyle: Bool?

    /// Whether a photo saved with a picture style names the style (plan decision PS8): off by
    /// default, and outside the master switch, like ``signsPhotos``. Off, a signed photo's
    /// Content Credentials record only that a picture style was applied (PS9); on, they name
    /// it too. A style's name is the person's own text, so it stays out of files unless they
    /// turn this on.
    public var namesPictureStyle: Bool {
        get { storedNamesPictureStyle ?? false }
        set { storedNamesPictureStyle = newValue ? true : nil }
    }

    /// The details outside the master switch whose setting has been chosen. Stored as an optional
    /// so settings saved before it existed still decode; read ``chosenOutsideItems``.
    private var storedChosenOutsideItems: Set<MetadataItem>?

    /// The details outside the master switch whose switch has a chosen setting: one the app's
    /// factory settings or the person set through ``set(_:isOn:outsideRemoveAll:)``, or one
    /// ``adoptFactoryChoices(of:outside:)`` took over. Settings saved before a detail moved
    /// outside the master switch don't list it, which is how an update tells "never chosen" from
    /// "turned off" (the maintainer's decision of 2026-12-21: Lens Correction Instructions takes
    /// the app's factory setting for everyone who updates from 1.1.0).
    var chosenOutsideItems: Set<MetadataItem> {
        get { storedChosenOutsideItems ?? [] }
        set { storedChosenOutsideItems = newValue }
    }

    /// The settings on first launch: every optional detail removed, photos not signed, and no
    /// name or copyright entered.
    public init() {
        removesAllOptionalDetails = true
        enabledItems = []
        signsPhotos = false
        ownerName = ""
        copyrightNotice = ""
        storedWritesStandardFileTags = nil
        storedWritesRAWPreview = nil
        storedNamesPictureStyle = nil
        storedChosenOutsideItems = nil
    }

    /// Whether the interface should show "Custom": the master switch is off.
    public var isCustom: Bool {
        !removesAllOptionalDetails
    }

    /// Whether an optional item is on.
    ///
    /// - Parameter item: The item.
    /// - Returns: `true` when the item will be written.
    public func isOn(_ item: MetadataItem) -> Bool {
        enabledItems.contains(item)
    }

    /// Turns "Remove all optional details" on or off. Details outside the master switch keep
    /// their setting.
    ///
    /// - Parameters:
    ///   - isOn: `true` turns every item off; `false` turns on exactly `items`.
    ///   - items: The items that come on when the master is turned off: the app's choice.
    ///     ``NopeSettings`` passes its configuration's ``NopeConfiguration/itemsOnWhenCustomizing``.
    ///   - outside: The items outside the master switch, which keep their setting.
    ///     ``NopeSettings`` passes its configuration's ``NopeConfiguration/itemsOutsideRemoveAll``.
    ///     Defaults to none.
    public mutating func setRemovesAllOptionalDetails(
        _ isOn: Bool, customizing items: Set<MetadataItem>, keeping outside: Set<MetadataItem> = []
    ) {
        let kept = enabledItems.intersection(outside)
        removesAllOptionalDetails = isOn
        enabledItems = (isOn ? [] : items).union(kept)
    }

    /// Turns one optional item on or off. Turning an item on turns the master switch off, unless
    /// the item is outside it.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - isOn: Whether it is written.
    ///   - outsideRemoveAll: The items outside the master switch
    ///     (``NopeConfiguration/itemsOutsideRemoveAll``). Defaults to none.
    public mutating func set(_ item: MetadataItem, isOn: Bool, outsideRemoveAll: Set<MetadataItem> = []) {
        if outsideRemoveAll.contains(item) { chosenOutsideItems.insert(item) }
        if isOn {
            enabledItems.insert(item)
            if !outsideRemoveAll.contains(item) { removesAllOptionalDetails = false }
        } else {
            enabledItems.remove(item)
        }
    }

    /// Gives each detail outside the master switch that has no chosen setting yet the factory
    /// settings' value, and marks it chosen. ``NopeSettings`` calls it on stored settings, so
    /// settings saved before a detail got its own switch (1.1.0's, or a preset's) take the app's
    /// factory value for it once, and a switch the person has set is never changed.
    ///
    /// Privacy: this can turn a detail on, but only one the app's own factory settings turn on
    /// for a new install, and never one inside the master switch.
    ///
    /// - Parameters:
    ///   - factory: The app's factory metadata settings.
    ///   - outside: The details outside the master switch
    ///     (``NopeConfiguration/itemsOutsideRemoveAll``).
    mutating func adoptFactoryChoices(of factory: MetadataSettings, outside: Set<MetadataItem>) {
        for item in outside.subtracting(chosenOutsideItems) {
            set(item, isOn: factory.isOn(item), outsideRemoveAll: outside)
        }
    }
}
