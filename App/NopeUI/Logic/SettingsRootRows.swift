import Foundation

// The groups and rows of the Settings list, in the order the list draws them (issue #273). The
// list (`SettingsScreen`) draws each group's rows from here, so the order, and which rows this
// device and screen show, are values a unit test reads instead of a UI test that scrolls the
// list. App logic under the coverage gate (App/NopeUI/Logic/).

/// The groups and rows of the Settings list, in order.
///
/// A row is shown when ``SettingsSearch/Availability/offers(_:)`` says this device and screen
/// offer it, the same answer search uses, so the list and search never disagree. The rows
/// depend on the availability alone, which holds what the device and the screen offer and no
/// setting, so no switch in Settings makes a row appear or disappear (the rows that used to come
/// and go; issue #77 moved Manual Controls out of Settings).
///
/// To add a row, add its identifier here, where it is drawn, and draw it in its group's builder
/// in `SettingsScreen`.
enum SettingsRootRows {
    /// A group of the list: its header, or none for the Presets group, and its rows.
    struct Group: Equatable {
        /// The group's header, or `nil` for the Presets group at the top, which has none.
        let header: SettingsID?

        /// The group's rows, in order.
        let rows: [SettingsID]

        /// Creates a group.
        ///
        /// - Parameters:
        ///   - header: The group's header, or `nil` for the Presets group.
        ///   - rows: The group's rows, in order.
        init(header: SettingsID?, rows: [SettingsID]) {
            self.header = header
            self.rows = rows
        }
    }

    /// Every group with every row it can hold, in order (`docs/design/BUILD-SPEC.md`, 3.10).
    static let all: [Group] = [
        Group(header: nil, rows: [.presets]),
        Group(
            header: .photos,
            rows: [.formats, .savePhotosTo, .copies, .pictureStyles, .photoSize, .mirrorFrontCamera, .distortionCorrection]),
        // The Assistant Access row is shown everywhere: a page where it can be opened, read only
        // in the Lock Screen camera (`SettingsScreen`).
        Group(header: .privacy, rows: [.details, .signEachPhoto, .whenSharing, .assistantAccess]),
        Group(
            header: .camera,
            rows: [
                .fastShutter, .opticalStabilization, .focusOnFaces, .smoothPhotoFocus, .shootingModes, .video, .pinch,
                .cameraControl, .showNoRAWOnLensButtons, .shutterSound,
            ]),
        Group(
            header: .screen,
            rows: [
                .startInCleanView, .lastPhotoOpens, .overlays, .showProcessedMarker, .showSteadyHint, .nightMode,
                .keepNightModeAfterAstro, .redViewfinder, .keepScreenOn, .dimAfter, .liveActivity,
            ]),
        // Calibration, in a group of its own after Screen, where the camera reports
        // exposure readings (issue #391).
        Group(header: .lightMeter, rows: [.matchYourMeter]),
        Group(header: .more, rows: [.howToUse, .help, .accessibility, .honesty, .about]),
    ]

    /// The rows the Assistant Access row stands for even where its page can't be opened: the
    /// Lock Screen camera shows the row read only, with the note "Unlock to change.", so a person
    /// holding a locked phone sees the setting but can't turn access on.
    static let shownWithoutTheirPage: Set<SettingsID> = [.assistantAccess]

    /// The groups this device and screen show, each with the rows it offers, in order. A group
    /// with no row left is left out.
    ///
    /// - Parameter availability: What this device and screen offer.
    /// - Returns: The groups, in the list's order.
    static func groups(availability: SettingsSearch.Availability) -> [Group] {
        all.compactMap { group in
            let rows = group.rows.filter { shownWithoutTheirPage.contains($0) || availability.offers($0) }
            return rows.isEmpty ? nil : Group(header: group.header, rows: rows)
        }
    }

    /// The rows of one group this device and screen show, in order.
    ///
    /// - Parameters:
    ///   - header: The group's header, or `nil` for the Presets group.
    ///   - availability: What this device and screen offer.
    /// - Returns: The group's rows; none when the group isn't shown.
    static func rows(in header: SettingsID?, availability: SettingsSearch.Availability) -> [SettingsID] {
        groups(availability: availability).first { $0.header == header }?.rows ?? []
    }
}
