import NopeCore

// Which entries the Honesty screen's Video section shows on a device (issue #22;
// docs/design/release-1.3.md, section 7). The section (`HonestyVideoSection`) draws them from
// here, so which entries a device shows is a value a unit test reads. App logic under the coverage
// gate (App/NopeUI/Logic/).

/// An entry of the Honesty screen's Video section, "What Video Formats Still Process".
enum HonestyVideoRow: String, CaseIterable, Identifiable {
    /// What ProRes RAW keeps, and that the file keeps the lens's correction data.
    case proResRAW
    /// What the camera still does to Apple Log video.
    case appleLog
    /// What the camera still does to Apple Log 2 video.
    case appleLog2
    /// What the camera does to standard video.
    case standard
    /// Stabilization is off unless the person turns it on.
    case stabilization
    /// No video HDR, and no frames merged by the app.
    case noHDR
    /// What happens to the sound.
    case sound
    /// When the app uses the microphone.
    case microphone
    /// The temporary file of a recording.
    case temporaryFile
    /// A recording made with the Lock Screen camera.
    case lockScreen
    /// A recording to an external drive.
    case drive

    /// The entry itself.
    var id: Self { self }

    /// The entry on a format.
    ///
    /// - Parameter format: The format.
    init(_ format: VideoFormat) {
        switch (format.logCurve, format) {
        case (.appleLog, _): self = .appleLog
        case (.appleLog2, _): self = .appleLog2
        case (nil, .proResRAW): self = .proResRAW
        case (nil, _): self = .standard
        }
    }

    /// The entries a device shows, in order. An entry on a format is shown only where a lens has
    /// that format, and the one on drives only where the device can record to one.
    ///
    /// - Parameters:
    ///   - capabilities: What the device can record.
    ///   - offersDrives: Whether the device can record to an external drive.
    /// - Returns: The entries; none on a device that can't record, which has no Video section.
    static func rows(capabilities: VideoCapabilities, offersDrives: Bool) -> [HonestyVideoRow] {
        guard capabilities.canRecord else { return [] }
        let formats = Set(capabilities.options.values.joined().map { HonestyVideoRow($0.format) })
        return allCases.filter { row in
            switch row {
            case .proResRAW, .appleLog, .appleLog2, .standard: formats.contains(row)
            case .drive: offersDrives
            case .stabilization, .noHDR, .sound, .microphone, .temporaryFile, .lockScreen: true
            }
        }
    }
}
