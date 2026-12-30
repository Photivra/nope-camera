import Foundation

extension MetadataField {
    /// The name of each tag of ``knownIdentifiers``, as its specification writes it: EXIF 3.0
    /// (4.6.5, the Exif directory), TIFF 6.0 and TIFF/EP for the first directory's general tags, and
    /// DNG 1.7.1 for the DNG tags. The published list of what the app leaves out
    /// (`docs/file-data.json`) names each tag from here, and What's in This Photo can.
    ///
    /// Three tags have no name in those documents and carry the name ExifTool's EXIF tag table gives
    /// them (exiftool.org/TagNames/EXIF.html, read 2026-12-30): `ProcessingSoftware`,
    /// `OriginalFileName` and `ReelName`; the five `XP` tags are Windows' own.
    public static let knownIdentifierNames: [MetadataAllowlist.TagID: String] = {
        let exif: [UInt16: String] = [
            0x9206: "SubjectDistance", 0x9211: "ImageNumber", 0x9212: "SecurityClassification", 0x9213: "ImageHistory",
            0x9286: "UserComment", 0x9400: "AmbientTemperature", 0x9401: "Humidity", 0x9402: "Pressure",
            0x9403: "WaterDepth", 0x9404: "Acceleration", 0x9405: "CameraElevationAngle", 0xA004: "RelatedSoundFile",
            0xA213: "ImageHistory", 0xA214: "SubjectLocation", 0xA40B: "DeviceSettingDescription",
            0xA40C: "SubjectDistanceRange", 0xA420: "ImageUniqueID", 0xA430: "CameraOwnerName",
            0xA431: "BodySerialNumber", 0xA435: "LensSerialNumber", 0xA437: "Photographer", 0xA438: "ImageEditor",
            0xA439: "CameraFirmware", 0xA43A: "RAWDevelopingSoftware", 0xA43B: "ImageEditingSoftware",
            0xA43C: "MetadataEditingSoftware", 0xA460: "CompositeImage", 0xA461: "SourceImageNumberOfCompositeImage",
            0xA462: "SourceExposureTimesOfCompositeImage",
        ]
        let primary: [UInt16: String] = [
            0x000B: "ProcessingSoftware", 0x010D: "DocumentName", 0x010E: "ImageDescription", 0x011D: "PageName",
            0x013C: "HostComputer", 0x02BC: "XMP", 0x800D: "ImageID", 0x83BB: "IPTC", 0x8649: "Photoshop",
            0x9C9B: "XPTitle", 0x9C9C: "XPComment", 0x9C9D: "XPAuthor", 0x9C9E: "XPKeywords", 0x9C9F: "XPSubject",
            0xC573: "OriginalFileName", 0xC615: "LocalizedCameraModel", 0xC62F: "CameraSerialNumber",
            0xC634: "DNGPrivateData", 0xC635: "MakerNoteSafety", 0xC65D: "RawDataUniqueID",
            0xC68B: "OriginalRawFileName", 0xC68C: "OriginalRawFileData", 0xC6F3: "CameraCalibrationSignature",
            0xC6F4: "ProfileCalibrationSignature", 0xC6F6: "AsShotProfileName", 0xC6F8: "ProfileName",
            0xC6FE: "ProfileCopyright", 0xC716: "PreviewApplicationName", 0xC717: "PreviewApplicationVersion",
            0xC718: "PreviewSettingsName", 0xC719: "PreviewSettingsDigest", 0xC71B: "PreviewDateTime",
            0xC71C: "RawImageDigest", 0xC71D: "OriginalRawFileDigest", 0xC789: "ReelName", 0xC7A7: "NewRawImageDigest",
        ]
        var names: [MetadataAllowlist.TagID: String] = [:]
        for (tag, name) in exif { names[MetadataAllowlist.TagID(.exif, tag)] = name }
        for (tag, name) in primary { names[MetadataAllowlist.TagID(.primary, tag)] = name }
        return names
    }()
}
