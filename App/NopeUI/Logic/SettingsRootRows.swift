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
    /// A group of the list: its header, or none for the group at the top (Presets and LUTs), and
    /// its rows.
    struct Group: Equatable {
        /// The group's header, or `nil` for the group at the top, Presets and LUTs, which has none. The Video
        /// group's header is ``SettingsID/video``, the identifier of its one row too.
        let header: SettingsID?

        /// The group's rows, in order.
        let rows: [SettingsID]

        /// Creates a group.
        ///
        /// - Parameters:
        ///   - header: The group's header, or `nil` for the group at the top.
        ///   - rows: The group's rows, in order.
        init(header: SettingsID?, rows: [SettingsID]) {
            self.header = header
            self.rows = rows
        }
    }

    /// Every group with every row it can hold, in order (`docs/design/BUILD-SPEC.md`, 3.10).
    static let all: [Group] = [
        // Presets, then LUTs: what applies to photos and videos alike. LUTs was in Photos; the LUT
        // chosen there is used for photos and for video (the maintainer's decision of 2026-12-28).
        Group(header: nil, rows: [.presets, .pictureStyles]),
        Group(
            header: .photos,
            // The rows used most, then All Photo Settings, the page with the rest (the maintainer's
            // decision of 2026-12-28): ``allPhotoSettings``.
            rows: [.formats, .savePhotosTo, .allPhotoSettings]),
        // Video, in a group of its own directly under Photos (the maintainer's decision of
        // 2026-12-27): what a recording is saved as, as Photos is for a photo. It has the heading
        // "Video", as Photos has its own, and the same shape (the maintainer's decisions of
        // 2026-12-28): what is recorded and where, then All Video Settings, the page with the rest.
        Group(header: .video, rows: [.videoFormat, .videoRecordTo, .video]),
        // The Assistant Access row is shown everywhere: a page where it can be opened, read only
        // in the Lock Screen camera (`SettingsScreen`).
        Group(header: .privacy, rows: [.details, .signEachPhoto, .whenSharing, .assistantAccess]),
        Group(
            header: .camera,
            // Only the rows photos and videos both use. The rows only photos use are on All Photo
            // Settings (the maintainer's decision of 2026-12-28): ``allPhotoSettingsSections``.
            rows: [.focusOnFaces, .cameraModes, .pinch, .cameraControl, .manualControls, .lockControls, .distortionCorrection]),
        Group(
            header: .screen,
            // What the screen shows for photos only (the Processed marker, "No RAW", the steady
            // hint, the Live Activity of a photo series) is on All Photo Settings. Too Close Hint is
            // here because that hint shows in Photo and in Video, and so is Lens Buttons in mm: the lens buttons are the same
            // in both. Keep
            // Night Mode After Astro stays under Night Mode, which it belongs to.
            rows: [
                .startInCleanView, .lastPhotoOpens, .overlays, .overlayOpacity, .tooCloseHint, .lensButtonsInMillimeters, .nightMode, .keepNightModeAfterAstro,
                .redViewfinder, .keepScreenOn, .dimAfter,
            ]),
        // Calibration, in a group of its own after Screen, where the camera reports
        // exposure readings (issue #391).
        Group(header: .lightMeter, rows: [.matchYourMeter]),
        Group(header: .more, rows: [.howToUse, .help, .accessibility, .honesty, .about]),
    ]

    /// Every row the All Photo Settings page can hold, in order: the photo settings that aren't on
    /// the list.
    static let allPhotoSettings: [SettingsID] = allPhotoSettingsSections.flatMap { $0 }

    /// The rows of the All Photo Settings page in its sections, which have no headings but the last: what a
    /// photo is saved as, how a photo is taken, and what the screen shows for photos. The second
    /// holds the rows that were in the Camera group and the third those that were in the Screen
    /// group, each of which changes nothing in a video (the maintainer's decision of 2026-12-28).
    /// Show No RAW on Lens Buttons is beside Show Processed Marker: both are what the screen says
    /// about a lens without RAW.
    static let allPhotoSettingsSections: [[SettingsID]] = [
        [.copies, .photoSize, .mirrorFrontCamera],
        [.shootingModes, .shutterSound, .opticalStabilization, .fastShutter],
        [.showProcessedMarker, .showNoRAWOnLensButtons, .showSteadyHint, .liveActivity],
        cleanView,
    ]

    /// The last section of the All Photo Settings page, the only one with a heading, "When controls are
    /// hidden" (issue #447): what stays on the camera in clean view. The Video page has its own.
    static let cleanView: [SettingsID] = [.cleanViewScopes, .cleanViewGuides]

    /// The sections of the All Photo Settings page that this device shows, in order.
    ///
    /// - Parameter availability: What this device and screen offer.
    /// - Returns: The sections with their rows; a section with no row is left out. HEIF and JPEG
    ///   Copies, Fast Shutter and Show Steady Hint are on every device.
    static func allPhotoSettings(availability: SettingsSearch.Availability) -> [[SettingsID]] {
        allPhotoSettingsSections.map { $0.filter(availability.offers) }.filter { !$0.isEmpty }
    }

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

    /// The rows under one header that this device and screen show, in order.
    ///
    /// - Parameters:
    ///   - header: The group's header, or `nil` for the Presets group.
    ///   - availability: What this device and screen offer.
    /// - Returns: The rows; none when no group with that header is shown.
    static func rows(in header: SettingsID?, availability: SettingsSearch.Availability) -> [SettingsID] {
        groups(availability: availability).filter { $0.header == header }.flatMap(\.rows)
    }
}
