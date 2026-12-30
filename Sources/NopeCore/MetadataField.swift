import Foundation

/// A metadata group the photo can't work without, so it has no switch.
///
/// Stability: stable since 1.2.
///
/// Each case is a row of the "Locked" table in `docs/PRIVACY.md`. None of them identifies the
/// person or links their photos.
public enum LockedMetadata: String, CaseIterable, Codable, Hashable, Sendable {
    /// Image size, bit depth, compression, data layout, crop and resolution. Without them the
    /// file can't be read at all.
    case imageStructure
    /// The color filter pattern: which sensor pixels are red, green and blue. Without it the RAW
    /// has no color.
    case colorFilterPattern
    /// Black and white levels and baseline exposure. Without them shadows and highlights come out
    /// wrong.
    case levels
    /// Color matrices, calibration illuminants and the as-shot white balance. Without them
    /// colors are wrong.
    case colorCalibration
    /// The DNG version. Editors refuse a DNG without it.
    case dngVersion
    /// Orientation. Without it the photo shows sideways or upside down.
    case orientation
    /// The color profile of a HEIF or JPEG. Without it colors look washed out or oversaturated.
    case colorProfile
}

/// Where ImageIO puts a value in a property dictionary: a sub-dictionary such as `{Exif}` and a
/// key such as `ExposureTime`, or a top-level key.
///
/// Stability: stable since 1.2.
///
/// The strings are the values of ImageIO's `kCGImageProperty…` constants
/// (`ImageIO/CGImageProperties.h`); `NopeDevelopTests` checks each one against the constant.
public struct ImageIOKey: Hashable, Sendable, CustomStringConvertible {
    /// The sub-dictionary, such as `{Exif}`, or `nil` for a top-level key.
    public let dictionary: String?
    /// The key.
    public let key: String

    /// Creates a key.
    ///
    /// - Parameters:
    ///   - dictionary: The sub-dictionary, or `nil` for a top-level key.
    ///   - key: The key.
    public init(_ dictionary: String?, _ key: String) {
        self.dictionary = dictionary
        self.key = key
    }

    /// The key as `{Exif}.ExposureTime`, or the bare key at the top level.
    public var description: String {
        dictionary.map { "\($0).\(key)" } ?? key
    }
}

/// One tag on the allowlist: where it lives in the file, its ImageIO names, which switch (or
/// lock) controls it, and which formats may carry it.
///
/// Stability: stable since 1.2.
///
/// ``MetadataField/catalog`` lists every one of the documented policy (``MetadataPolicy/documented``);
/// nothing outside an app's policy is ever written or accepted.
public struct MetadataField: Hashable, Sendable {
    /// What controls a field.
    public enum Group: Hashable, Sendable {
        /// Written when any of these optional items is on.
        case optional(Set<MetadataItem>)
        /// Always written where the format has it.
        case locked(LockedMetadata)
    }

    /// The tag's name in its specification, such as `ExposureTime`.
    public let name: String
    /// The TIFF directory the tag is in.
    public let directory: TIFFDirectory
    /// The tag number.
    public let tag: UInt16
    /// The tag's ImageIO keys. Values are copied from the system's metadata under each key that
    /// is present; the read-back accepts each one.
    public let imageIOKeys: [ImageIOKey]
    /// The switch or lock that controls the field.
    public let group: Group
    /// The formats that may carry the field.
    public let formats: Set<PhotoFormat>

    /// Creates a field, for an app's own ``MetadataPolicy``.
    ///
    /// ```swift
    /// // The EXIF `Contrast` tag (Exif 3.0, 0xA408), written with the exposure settings.
    /// let contrast = MetadataField(
    ///     "Contrast", .exif, 0xA408, [ImageIOKey("{Exif}", "Contrast")], .optional([.exposureSettings]),
    ///     [.raw, .heif, .jpeg])
    /// let policy = MetadataPolicy(fields: MetadataPolicy.documented.fields + [contrast])
    /// ```
    ///
    /// - Parameters:
    ///   - name: The tag's name in its specification, shown in the photo's details.
    ///   - directory: The TIFF directory the tag is in.
    ///   - tag: The tag number.
    ///   - imageIOKeys: The ImageIO keys whose values are copied from the system's metadata and
    ///     accepted on read-back (`ImageIO/CGImageProperties.h`).
    ///   - group: The switch that allows it, or the lock that always writes it.
    ///   - formats: The formats that may carry it.
    public init(
        _ name: String, _ directory: TIFFDirectory, _ tag: UInt16, _ imageIOKeys: [ImageIOKey], _ group: Group,
        _ formats: Set<PhotoFormat>
    ) {
        self.name = name
        self.directory = directory
        self.tag = tag
        self.imageIOKeys = imageIOKeys
        self.group = group
        self.formats = formats
    }
}

extension MetadataField {
    /// ImageIO's TIFF dictionary, `kCGImagePropertyTIFFDictionary`.
    static let tiff = "{TIFF}"
    /// ImageIO's EXIF dictionary, `kCGImagePropertyExifDictionary`.
    static let exif = "{Exif}"
    /// ImageIO's auxiliary EXIF dictionary, `kCGImagePropertyExifAuxDictionary`.
    static let exifAux = "{ExifAux}"
    /// ImageIO's DNG dictionary, `kCGImagePropertyDNGDictionary`.
    static let dng = "{DNG}"
    /// ImageIO's GPS dictionary, `kCGImagePropertyGPSDictionary`.
    static let gps = "{GPS}"
    /// ImageIO's Apple maker note dictionary, `kCGImagePropertyMakerAppleDictionary`.
    static let makerApple = "{MakerApple}"

    /// Tags the package knows and no switch turns on: each can tie a file to a person, a device or
    /// another file. By their names in Exif 2.32 (4.6.5 and 4.6.6), TIFF 6.0 and DNG 1.7:
    /// `UserComment`, `ImageUniqueID`, `CameraOwnerName`, `BodySerialNumber` and `LensSerialNumber`
    /// in the Exif directory; `DocumentName`, `HostComputer`, the IPTC and Photoshop resource tags,
    /// `CameraSerialNumber`, `DNGPrivateData`, `RawDataUniqueID`, `OriginalRawFileName` and
    /// `OriginalRawFileData` in the first directory.
    ///
    /// Added after reading Apple's ImageIO key lists (Exif, TIFF and DNG dictionary keys, read
    /// 2026-12-30), each by its tag number in the standard: `SubjectDistance`, `ImageNumber`,
    /// `SecurityClassification`, `ImageHistory`, `RelatedSoundFile`, `SubjectLocation`,
    /// `DeviceSettingDescription`, `SubjectDistanceRange` and the three `CompositeImage` tags in the
    /// Exif directory; `ImageDescription`, `PageName`, the XMP packet tag, `LocalizedCameraModel`,
    /// `MakerNoteSafety`, the two calibration signatures, the profile's names and copyright, the
    /// preview's program, settings and date, and the three digests of the RAW data in the first
    /// directory. Added from the names of ExifTool's EXIF tag table (exiftool.org/TagNames/EXIF.html,
    /// read 2026-12-30): the people and programs of Exif 3.0 (`Photographer`, `ImageEditor`,
    /// `CameraFirmware` and the three software tags), the surroundings (`AmbientTemperature` to
    /// `CameraElevationAngle`), and `ProcessingSoftware`, `ImageID`, the five Windows `XP` text
    /// tags, `OriginalFileName` and `ReelName` in the first directory.
    ///
    /// **Assumption:** the list holds what the standards name; which of them a camera writes is
    /// settled by the device sweep (docs/TESTING.md, "Entry sweep").
    public static let knownIdentifiers: Set<MetadataAllowlist.TagID> = Set(
        [
            0x9286, 0xA420, 0xA430, 0xA431, 0xA435, 0x9206, 0x9211, 0x9212, 0x9213, 0xA004, 0xA214, 0xA40B, 0xA40C, 0xA460,
            0xA461, 0xA462, 0xA213, 0xA437, 0xA438, 0xA439, 0xA43A, 0xA43B, 0xA43C, 0x9400, 0x9401, 0x9402, 0x9403, 0x9404,
            0x9405,
        ].map { MetadataAllowlist.TagID(.exif, $0) }
            + [
                0x010D, 0x013C, 0x83BB, 0x8649, 0xC62F, 0xC634, 0xC65D, 0xC68B, 0xC68C, 0x010E, 0x011D, 0x02BC, 0xC615, 0xC635,
                0xC6F3, 0xC6F4, 0xC6F6, 0xC6F8, 0xC6FE, 0xC716, 0xC717, 0xC718, 0xC719, 0xC71B, 0xC71C, 0xC71D, 0xC7A7,
                0x000B, 0x800D, 0x9C9B, 0x9C9C, 0x9C9D, 0x9C9E, 0x9C9F, 0xC573, 0xC789,
            ].map { MetadataAllowlist.TagID(.primary, $0) })
    /// ImageIO's IPTC dictionary, `kCGImagePropertyIPTCDictionary`. ImageIO mirrors the artist
    /// and copyright into it when it writes a HEIF.
    static let iptc = "{IPTC}"

    /// Every format.
    private static let all: Set<PhotoFormat> = [.raw, .heif, .jpeg]
    /// DNG only.
    private static let rawOnly: Set<PhotoFormat> = [.raw]
    /// HEIF and JPEG.
    private static let processed: Set<PhotoFormat> = [.heif, .jpeg]

    /// A locked field.
    private static func locked(
        _ name: String, _ directory: TIFFDirectory, _ tag: UInt16, _ keys: [ImageIOKey], _ lock: LockedMetadata,
        _ formats: Set<PhotoFormat>
    ) -> MetadataField {
        MetadataField(name, directory, tag, keys, .locked(lock), formats)
    }

    /// A field controlled by one optional item.
    private static func item(
        _ name: String, _ directory: TIFFDirectory, _ tag: UInt16, _ keys: [ImageIOKey], _ item: MetadataItem,
        _ formats: Set<PhotoFormat>
    ) -> MetadataField {
        MetadataField(name, directory, tag, keys, .optional([item]), formats)
    }

    /// An EXIF exposure field, written by every format when exposure settings are on.
    private static func exposure(_ name: String, _ tag: UInt16, key: String? = nil) -> MetadataField {
        item(name, .exif, tag, [ImageIOKey(exif, key ?? name)], .exposureSettings, all)
    }

    /// The `Software` tag (`0x0131`), shared by the system version and the app name switches.
    public static let software = MetadataField(
        "Software", .primary, 0x0131, [ImageIOKey(tiff, "Software")], .optional([.systemVersion, .appNameAndVersion]),
        all)

    /// The `DateTime` tag (`0x0132`), the date and time the file was written.
    public static let dateTime = item(
        "DateTime", .primary, 0x0132, [ImageIOKey(tiff, "DateTime")], .dateAndTime, all)

    /// The `Make` tag (`0x010F`), the camera's manufacturer.
    public static let make = item("Make", .primary, 0x010F, [ImageIOKey(tiff, "Make")], .cameraMakeAndModel, all)

    /// The `Model` tag (`0x0110`), the camera's model name.
    public static let model = item("Model", .primary, 0x0110, [ImageIOKey(tiff, "Model")], .cameraMakeAndModel, all)

    /// The DNG `UniqueCameraModel` tag (`0xC614`). Required by DNG, so a DNG always carries it;
    /// its value is generic when ``MetadataItem/exactCameraModel`` is off.
    public static let uniqueCameraModel = item(
        "UniqueCameraModel", .primary, 0xC614, [ImageIOKey(dng, "UniqueCameraModel")], .exactCameraModel, rawOnly)

    /// The `Artist` tag (`0x013B`), which ImageIO also reports as IPTC `Byline`.
    public static let artist = item(
        "Artist", .primary, 0x013B, [ImageIOKey(tiff, "Artist"), ImageIOKey(iptc, "Byline")], .nameAndCopyright, all)

    /// The `Copyright` tag (`0x8298`), which ImageIO also reports as IPTC `CopyrightNotice`.
    public static let copyright = item(
        "Copyright", .primary, 0x8298, [ImageIOKey(tiff, "Copyright"), ImageIOKey(iptc, "CopyrightNotice")],
        .nameAndCopyright, all)

    /// The `Orientation` tag (`0x0112`), also ImageIO's top-level `Orientation`.
    public static let orientation = locked(
        "Orientation", .primary, 0x0112, [ImageIOKey(tiff, "Orientation"), ImageIOKey(nil, "Orientation")],
        .orientation, all)

    /// The EXIF directory pointer (`0x8769`).
    static let exifPointer = locked("ExifIFD", .primary, 0x8769, [], .imageStructure, all)

    /// The GPS directory pointer (`0x8825`). The GPS directory may hold only ``gpsFields``.
    static let gpsPointer = item("GPSInfoIFD", .primary, 0x8825, [], .location, all)

    /// The GPS tags a photo may carry when location is on (issue #43; EXIF 3.0, 4.6.6): the
    /// latitude, longitude and altitude with their reference tags, and the directory's version,
    /// which EXIF requires in a GPS directory, so a writer may add it (``PhotoLocation/versionKey``). Nothing else from the GPS directory
    /// (speed, direction, accuracy, time, date) is ever written or accepted. `MetadataPlan`
    /// writes their values from a ``PhotoLocation`` (``PhotoLocation/gpsProperties``).
    public static let gpsFields: [MetadataField] = [
        item("GPSVersionID", .gps, 0x0000, [ImageIOKey(gps, PhotoLocation.versionKey)], .location, all),
        item("GPSLatitudeRef", .gps, 0x0001, [ImageIOKey(gps, PhotoLocation.latitudeRefKey)], .location, all),
        item("GPSLatitude", .gps, 0x0002, [ImageIOKey(gps, PhotoLocation.latitudeKey)], .location, all),
        item("GPSLongitudeRef", .gps, 0x0003, [ImageIOKey(gps, PhotoLocation.longitudeRefKey)], .location, all),
        item("GPSLongitude", .gps, 0x0004, [ImageIOKey(gps, PhotoLocation.longitudeKey)], .location, all),
        item("GPSAltitudeRef", .gps, 0x0005, [ImageIOKey(gps, PhotoLocation.altitudeRefKey)], .location, all),
        item("GPSAltitude", .gps, 0x0006, [ImageIOKey(gps, PhotoLocation.altitudeKey)], .location, all),
    ]

    /// The maker note (`0x927C`). ImageIO shows Apple's as the `{MakerApple}` dictionary.
    static let makerNote = item("MakerNote", .exif, 0x927C, [], .makerNotes, all)

    /// Every field the app may write, with its switch or lock and its formats. Built from the
    /// device tag check (`docs/PRIVACY.md`, "Tag check") and the TIFF 6.0, EXIF 3.0 and DNG 1.7
    /// tag tables. A tag that isn't here is never written and fails the read-back.
    public static let catalog: [MetadataField] = structure + raw + capture + [
        software, uniqueCameraModel, artist, copyright, orientation, exifPointer, gpsPointer, makerNote,
    ] + gpsFields + preview

    /// The DNG's preview for file browsers (issue #131): the `SubIFDs` pointer (`0x014A`) in IFD0,
    /// and the preview's own directory, which holds only what a JPEG picture needs to open: its
    /// kind, size, sample layout and compression (TIFF 6.0, sections 3 and 8; TIFF Technical
    /// Note 2; DNG 1.7, chapter 4). No date, device, location
    /// or other detail. A DNG may lack all of them, because a file whose preview can't be made
    /// or fails the read-back is saved without one; ``MetadataVerifier`` checks the values.
    /// They are listed after every other field, so a lookup by tag number alone finds IFD0's
    /// field of the same number first.
    static let preview: [MetadataField] = [
        locked("SubIFDs", .primary, 0x014A, [], .imageStructure, rawOnly),
        locked("NewSubfileType (preview)", .subImage, 0x00FE, [], .imageStructure, rawOnly),
        locked("ImageWidth (preview)", .subImage, 0x0100, [], .imageStructure, rawOnly),
        locked("ImageLength (preview)", .subImage, 0x0101, [], .imageStructure, rawOnly),
        locked("BitsPerSample (preview)", .subImage, 0x0102, [], .imageStructure, rawOnly),
        locked("Compression (preview)", .subImage, 0x0103, [], .imageStructure, rawOnly),
        locked("PhotometricInterpretation (preview)", .subImage, 0x0106, [], .imageStructure, rawOnly),
        locked("StripOffsets (preview)", .subImage, 0x0111, [], .imageStructure, rawOnly),
        locked("SamplesPerPixel (preview)", .subImage, 0x0115, [], .imageStructure, rawOnly),
        locked("RowsPerStrip (preview)", .subImage, 0x0116, [], .imageStructure, rawOnly),
        locked("StripByteCounts (preview)", .subImage, 0x0117, [], .imageStructure, rawOnly),
        locked("PlanarConfiguration (preview)", .subImage, 0x011C, [], .imageStructure, rawOnly),
    ]

    /// The locked image structure fields.
    private static let structure: [MetadataField] = [
        locked("NewSubfileType", .primary, 0x00FE, [], .imageStructure, rawOnly),
        locked("ImageWidth", .primary, 0x0100, [], .imageStructure, rawOnly),
        locked("ImageLength", .primary, 0x0101, [], .imageStructure, rawOnly),
        locked("BitsPerSample", .primary, 0x0102, [], .imageStructure, rawOnly),
        locked("Compression", .primary, 0x0103, [ImageIOKey(tiff, "Compression")], .imageStructure, rawOnly),
        locked(
            "PhotometricInterpretation", .primary, 0x0106, [ImageIOKey(tiff, "PhotometricInterpretation")],
            .imageStructure, rawOnly),
        locked("StripOffsets", .primary, 0x0111, [], .imageStructure, rawOnly),
        locked("SamplesPerPixel", .primary, 0x0115, [], .imageStructure, rawOnly),
        locked("RowsPerStrip", .primary, 0x0116, [], .imageStructure, rawOnly),
        locked("StripByteCounts", .primary, 0x0117, [], .imageStructure, rawOnly),
        locked("XResolution", .primary, 0x011A, [ImageIOKey(tiff, "XResolution")], .imageStructure, processed),
        locked("YResolution", .primary, 0x011B, [ImageIOKey(tiff, "YResolution")], .imageStructure, processed),
        locked("PlanarConfiguration", .primary, 0x011C, [], .imageStructure, rawOnly),
        locked("ResolutionUnit", .primary, 0x0128, [ImageIOKey(tiff, "ResolutionUnit")], .imageStructure, processed),
        locked("TileWidth", .primary, 0x0142, [ImageIOKey(tiff, "TileWidth")], .imageStructure, [.raw, .heif]),
        locked("TileLength", .primary, 0x0143, [ImageIOKey(tiff, "TileLength")], .imageStructure, [.raw, .heif]),
        locked("TileOffsets", .primary, 0x0144, [], .imageStructure, rawOnly),
        locked("TileByteCounts", .primary, 0x0145, [], .imageStructure, rawOnly),
        locked("YCbCrPositioning", .primary, 0x0213, [], .imageStructure, processed),
        locked("ExifVersion", .exif, 0x9000, [ImageIOKey(exif, "ExifVersion")], .imageStructure, all),
        locked(
            "ComponentsConfiguration", .exif, 0x9101, [ImageIOKey(exif, "ComponentsConfiguration")], .imageStructure,
            processed),
        locked("FlashpixVersion", .exif, 0xA000, [ImageIOKey(exif, "FlashPixVersion")], .imageStructure, processed),
        locked("ColorSpace", .exif, 0xA001, [ImageIOKey(exif, "ColorSpace")], .colorProfile, processed),
        locked("PixelXDimension", .exif, 0xA002, [ImageIOKey(exif, "PixelXDimension")], .imageStructure, all),
        locked("PixelYDimension", .exif, 0xA003, [ImageIOKey(exif, "PixelYDimension")], .imageStructure, all),
    ]

    /// The DNG fields that describe the RAW data.
    private static let raw: [MetadataField] = [
        locked("CFARepeatPatternDim", .primary, 0x828D, [], .colorFilterPattern, rawOnly),
        locked("CFAPattern", .primary, 0x828E, [ImageIOKey(exif, "CFAPattern")], .colorFilterPattern, rawOnly),
        locked("DNGVersion", .primary, 0xC612, [ImageIOKey(dng, "DNGVersion")], .dngVersion, rawOnly),
        locked("DNGBackwardVersion", .primary, 0xC613, [ImageIOKey(dng, "DNGBackwardVersion")], .dngVersion, rawOnly),
        locked("CFAPlaneColor", .primary, 0xC616, [ImageIOKey(dng, "CFAPlaneColor")], .colorFilterPattern, rawOnly),
        locked("CFALayout", .primary, 0xC617, [ImageIOKey(dng, "CFALayout")], .colorFilterPattern, rawOnly),
        locked("BlackLevelRepeatDim", .primary, 0xC619, [ImageIOKey(dng, "BlackLevelRepeatDim")], .levels, rawOnly),
        locked("BlackLevel", .primary, 0xC61A, [ImageIOKey(dng, "BlackLevel")], .levels, rawOnly),
        locked("WhiteLevel", .primary, 0xC61D, [ImageIOKey(dng, "WhiteLevel")], .levels, rawOnly),
        locked("DefaultCropOrigin", .primary, 0xC61F, [ImageIOKey(dng, "DefaultCropOrigin")], .imageStructure, rawOnly),
        locked("DefaultCropSize", .primary, 0xC620, [ImageIOKey(dng, "DefaultCropSize")], .imageStructure, rawOnly),
        locked("ColorMatrix1", .primary, 0xC621, [ImageIOKey(dng, "ColorMatrix1")], .colorCalibration, rawOnly),
        locked("ColorMatrix2", .primary, 0xC622, [ImageIOKey(dng, "ColorMatrix2")], .colorCalibration, rawOnly),
        locked("AsShotNeutral", .primary, 0xC628, [ImageIOKey(dng, "AsShotNeutral")], .colorCalibration, rawOnly),
        locked("BaselineExposure", .primary, 0xC62A, [ImageIOKey(dng, "BaselineExposure")], .levels, rawOnly),
        locked(
            "CalibrationIlluminant1", .primary, 0xC65A, [ImageIOKey(dng, "CalibrationIlluminant1")],
            .colorCalibration, rawOnly),
        locked(
            "CalibrationIlluminant2", .primary, 0xC65B, [ImageIOKey(dng, "CalibrationIlluminant2")],
            .colorCalibration, rawOnly),
        locked("ActiveArea", .primary, 0xC68D, [ImageIOKey(dng, "ActiveArea")], .imageStructure, rawOnly),
        item(
            "NoiseReductionApplied", .primary, 0xC6F7, [ImageIOKey(dng, "NoiseReductionApplied")], .noiseData, rawOnly),
        item("NoiseProfile", .primary, 0xC761, [ImageIOKey(dng, "NoiseProfile")], .noiseData, rawOnly),
        item("OpcodeList1", .primary, 0xC740, [ImageIOKey(dng, "OpcodeList1")], .lensCorrections, rawOnly),
        // ImageIO names these two `DNGOpcodeList2` and `DNGOpcodeList3` (the values of
        // kCGImagePropertyDNGOpcodeList2 and 3), unlike OpcodeList1.
        item("OpcodeList2", .primary, 0xC741, [ImageIOKey(dng, "DNGOpcodeList2")], .lensCorrections, rawOnly),
        item("OpcodeList3", .primary, 0xC74E, [ImageIOKey(dng, "DNGOpcodeList3")], .lensCorrections, rawOnly),
        item("LensInfo", .primary, 0xC630, [ImageIOKey(dng, "LensInfo")], .lensMakeAndModel, rawOnly),
    ]

    /// The fields that describe the capture: dates, camera, lens and exposure.
    private static let capture: [MetadataField] = [
        dateTime,
        item("DateTimeOriginal", .exif, 0x9003, [ImageIOKey(exif, "DateTimeOriginal")], .dateAndTime, all),
        item("DateTimeDigitized", .exif, 0x9004, [ImageIOKey(exif, "DateTimeDigitized")], .dateAndTime, all),
        item("SubSecTime", .exif, 0x9290, [ImageIOKey(exif, "SubsecTime")], .subSecondTime, all),
        item("SubSecTimeOriginal", .exif, 0x9291, [ImageIOKey(exif, "SubsecTimeOriginal")], .subSecondTime, all),
        item("SubSecTimeDigitized", .exif, 0x9292, [ImageIOKey(exif, "SubsecTimeDigitized")], .subSecondTime, all),
        item("OffsetTime", .exif, 0x9010, [ImageIOKey(exif, "OffsetTime")], .timeZone, all),
        item("OffsetTimeOriginal", .exif, 0x9011, [ImageIOKey(exif, "OffsetTimeOriginal")], .timeZone, all),
        item("OffsetTimeDigitized", .exif, 0x9012, [ImageIOKey(exif, "OffsetTimeDigitized")], .timeZone, all),
        make,
        model,
        item("HostComputer", .primary, 0x013C, [ImageIOKey(tiff, "HostComputer")], .cameraMakeAndModel, all),
        item(
            "LensSpecification", .exif, 0xA432, [ImageIOKey(exif, "LensSpecification"), ImageIOKey(exifAux, "LensInfo")],
            .lensMakeAndModel, all),
        item("LensMake", .exif, 0xA433, [ImageIOKey(exif, "LensMake")], .lensMakeAndModel, all),
        item(
            "LensModel", .exif, 0xA434, [ImageIOKey(exif, "LensModel"), ImageIOKey(exifAux, "LensModel")],
            .lensMakeAndModel, all),
        exposure("ExposureTime", 0x829A),
        exposure("FNumber", 0x829D),
        exposure("ExposureProgram", 0x8822),
        exposure("PhotographicSensitivity", 0x8827, key: "ISOSpeedRatings"),
        exposure("SensitivityType", 0x8830),
        exposure("ShutterSpeedValue", 0x9201),
        exposure("ApertureValue", 0x9202),
        exposure("BrightnessValue", 0x9203),
        exposure("ExposureBiasValue", 0x9204),
        exposure("MaxApertureValue", 0x9205),
        exposure("MeteringMode", 0x9207),
        exposure("Flash", 0x9209),
        exposure("FocalLength", 0x920A),
        exposure("SubjectArea", 0x9214),
        exposure("SensingMethod", 0xA217),
        exposure("SceneType", 0xA301),
        exposure("ExposureMode", 0xA402),
        exposure("WhiteBalance", 0xA403),
        exposure("FocalLengthIn35mmFilm", 0xA405, key: "FocalLenIn35mmFilm"),
        exposure("SceneCaptureType", 0xA406),
        // The light the camera took the photo in, and the flash's energy: exposure facts like the
        // ones above, so they follow the same switch (Exif 2.32, 4.6.5, tags 37384 and 41483).
        exposure("LightSource", 0x9208),
        exposure("FlashEnergy", 0xA20B),
    ]
}
