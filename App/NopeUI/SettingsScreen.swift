import NopeCore
import SwiftUI

extension EnvironmentValues {
    /// Whether the device shows Live Activities and the person allows them for the app, so
    /// Settings offers the Live Activity switch (issue #64). `false` by default, as in the Lock
    /// Screen capture extension and previews; the app sets it from ActivityKit.
    @Entry public var offersLiveActivity = false
}

/// The settings: a search field, then Presets and seven groups in an inset grouped list in a
/// navigation stack, opened from the camera (`docs/design/BUILD-SPEC.md`, 3.10;
/// `docs/design/SETTINGS-PLAN.md`):
///
/// - Presets, always shown where the app has presets, with Factory Defaults inside;
/// - Photos: Format, Save To, then All Photo Settings, a page with HEIF and JPEG
///   Copies, Photo Size and Mirror Front Camera;
/// - Video (issue #22), under Photos, where the camera records video: Format, Save To, then All
///   Video Settings, the Video page with the rest;
/// - Privacy: Details in Each File, Sign Each File, When Sharing (issue #132), Assistant Access
///   (issue #82), last in the group;
/// - Camera: the rows photos and videos both use, Focus on Faces, Camera Modes (where the
///   camera records video), Pinch (with two or more rear lenses), Camera Control and Distortion Correction; the rows only
///   photos use (Shooting Modes, issue #172, Shutter Sound, Optical Stabilization, Fast Shutter)
///   are on All Photo Settings;
/// - Screen: Start in Clean View, Last Photo Opens (issue #263; not in the Lock Screen camera),
///   Viewfinder Overlays, Night Mode, Keep Night Mode After Astro (where the device offers Astro), Red Viewfinder, Keep Screen On and
///   Dim After (not in the Lock Screen camera); Show Processed Marker, Show No RAW on Lens
///   Buttons (issue #267), Show Steady Hint (issue #178) and Live Activity, which are about photos only, are on All Photo
///   Settings;
/// - Light Meter: Calibration (issue #391), where the camera reports exposure readings;
/// - More: Quick Start (issues #117, #237), Help (`docs/design/manual-1.1.md`), Accessibility,
///   Honesty, About and Licenses.
///
/// A row is shown or not by the device only; no row appears or disappears when a setting
/// changes, so focus never moves by itself. Every row with a value or a choice follows one
/// alignment rule (``SettingsValueRow``, issue #173): the value and its mark on the title's first
/// line, and a value that doesn't fit beside its title goes under it. Each switch has a
/// one-sentence explanation (two where honesty needs it). No page is more than two levels
/// below Settings. Search (``SettingsSearch``) finds every row by its name or a keyword, and
/// answers a search for a camera control with where it is.
///
/// The screen renders a `NopeSettings` and changes it only through its methods, which hold the
/// rules (AGENTS.md, "One direction of flow"). It is dark, whatever the device's light or dark
/// setting (`ScreenAppearance`), and red on black in night mode.
///
/// ```swift
/// .sheet(isPresented: $showsSettings) {
///     SettingsScreen(settings: settings, deviceSupportsBayerRAW: true)
/// }
/// ```
public struct SettingsScreen: View {
    /// The settings to show and change.
    private let settings: NopeSettings

    /// Whether any camera on the device gives Bayer RAW. When `false`, the RAW format is shown
    /// as unavailable, with the reason.
    private let deviceSupportsBayerRAW: Bool

    /// Whether the device has a front camera, so the mirroring switch applies.
    private let deviceHasFrontCamera: Bool

    /// Location tagging, or `nil` to hide the Location switch.
    private let location: LocationTagging?

    /// The device's lenses, for the Photo Size row (shown only when a lens offers a choice) and
    /// the Show Processed Marker switch (shown only when a lens has no Bayer RAW).
    private let lenses: [Lens]

    /// The saved settings presets, or `nil` to hide the Presets row (the Lock Screen camera).
    private let presets: SettingsPresets?

    /// The camera, whose lens and exposure a preset saves and sets, or `nil`.
    private let camera: CameraModel?

    /// The navigation the presenter keeps, or `nil` to keep one here.
    private let sharedNavigation: SettingsNavigation?

    /// The navigation kept here when the presenter keeps none.
    @State private var ownNavigation = SettingsNavigation()

    /// The size of the Settings panel on iPad (issue #220, finding 3.7; design section 4): 480 × 720
    /// points, or at the accessibility text sizes the page sizing, the window less 64 points on
    /// each side, so the larger text has room. Never smaller than 480 × 720, and never larger than
    /// the window.
    ///
    /// The presenter gives it to the panel as its ideal size; on iPhone Settings is a sheet and
    /// takes the screen.
    ///
    /// - Parameters:
    ///   - window: The window's size, or zero while it is not known.
    ///   - textSize: The window's text size.
    /// - Returns: The panel's ideal size.
    public static func panelSize(in window: CGSize, textSize: DynamicTypeSize) -> CGSize {
        let regular = CGSize(width: 480, height: 720)
        guard textSize.isAccessibilitySize, window.width > 0, window.height > 0 else { return regular }
        let margin = 2 * NopeSpace.panelMargin
        return CGSize(
            width: min(window.width, max(regular.width, window.width - margin)),
            height: min(window.height, max(regular.height, window.height - margin)))
    }

    /// Whether the Quick Start guide, opened from its row in More, is shown.
    @State private var showsGuide = false

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Whether to offer the Live Activity switch.
    @Environment(\.offersLiveActivity) private var offersLiveActivity

    /// Whether Settings shows in iPad's popover, which Night Mode replaces with a sheet.
    @Environment(\.isPresentedInPopover) private var isPresentedInPopover

    /// Whether a change of Night Mode scrolls the Settings list back to the Night Mode row: only
    /// when the change moves Settings from iPad's popover to a sheet, whose list is a new one at
    /// its top. Everywhere else the list is the same one before and after and keeps its scroll
    /// position, so nothing is scrolled.
    ///
    /// - Parameters:
    ///   - isInPopover: Whether Settings shows in a popover.
    ///   - isOnList: Whether the Settings list shows, not one of its pages.
    ///   - isSearching: Whether a search is in progress.
    /// - Returns: `true` in the popover, on the list, without a search.
    nonisolated static func scrollsBackToNightMode(isInPopover: Bool, isOnList: Bool, isSearching: Bool) -> Bool {
        isInPopover && isOnList && !isSearching
    }

    /// Plays haptics on the Apple Watch, or `nil` where none can be paired, which has no Watch
    /// Haptics.
    @Environment(\.watchHapticTrial) private var watchHapticTrial

    /// Whether to offer Keep Screen On: not in the Lock Screen camera.
    @Environment(\.offersKeepScreenOn) private var offersKeepScreenOn

    /// What assistants did since the app opened, or `nil` in the Lock Screen camera, where
    /// Assistant Access is read only.
    @Environment(\.assistantSession) private var assistantSession

    /// The app's App Store ID, or `nil`: without one, About has no Rate or Review link and search
    /// doesn't list it.
    @Environment(\.appStoreID) private var appStoreID

    /// Whether Help is offered: not in the Lock Screen camera.
    @Environment(\.offersHelp) private var offersHelp

    /// Opens the Photos app, or `nil` in the Lock Screen camera, which can't: Last Photo Opens is
    /// offered only where it can (issue #263).
    @Environment(\.openPhotosApp) private var openPhotosApp

    /// The person's picture styles, or `nil` in the Lock Screen camera, which applies no style
    /// (plan decision PS22): the LUTs row is then not shown.
    @Environment(\.pictureStyles) private var pictureStyles

    /// Where the picture style backup is made, or `nil`.
    @Environment(\.pictureStyleStaging) private var pictureStyleStaging

    /// The manual, or `nil` when its file can't be read: Help's row, "?" and Learn More are then
    /// not drawn.
    private var manual: Manual? { ManualLibrary.bundled }

    /// Creates the settings screen.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW
    ///     (`DeviceCapabilities/supportsBayerRAW`). Pass `true` when it isn't known yet.
    ///   - deviceHasFrontCamera: Whether the device has a front camera
    ///     (`DeviceCapabilities/hasFrontCamera`), which shows the "Mirror Front Camera" switch.
    ///     Pass `true` when it isn't known yet.
    ///   - location: Location tagging (`CameraModel/location`), or `nil` when the app has no
    ///     location service, which hides the Location switch.
    ///   - lenses: The device's lenses (`DeviceCapabilities/lenses`), which show the Photo Size
    ///     row when one offers a choice (`Lens/photoSizeChoices`), and the Show Processed Marker
    ///     switch when one has no Bayer RAW. Defaults to none.
    ///   - presets: The saved settings presets (issue #72), or `nil` to hide the Presets row.
    ///   - camera: The camera, whose lens and exposure presets save and set, or `nil`.
    public init(
        settings: NopeSettings, deviceSupportsBayerRAW: Bool, deviceHasFrontCamera: Bool = true,
        location: LocationTagging? = nil, lenses: [Lens] = [], presets: SettingsPresets? = nil,
        camera: CameraModel? = nil
    ) {
        self.init(
            settings: settings, deviceSupportsBayerRAW: deviceSupportsBayerRAW, deviceHasFrontCamera: deviceHasFrontCamera,
            location: location, lenses: lenses, presets: presets, camera: camera, navigation: nil)
    }

    /// Creates the settings screen with a navigation the presenter keeps, so the screen stays
    /// on its page when the presentation changes.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW.
    ///   - deviceHasFrontCamera: Whether the device has a front camera.
    ///   - location: Location tagging, or `nil`.
    ///   - lenses: The device's lenses.
    ///   - presets: The saved settings presets, or `nil`.
    ///   - camera: The camera, or `nil`.
    ///   - navigation: The navigation, or `nil` to keep one in the screen.
    init(
        settings: NopeSettings, deviceSupportsBayerRAW: Bool, deviceHasFrontCamera: Bool, location: LocationTagging?,
        lenses: [Lens], presets: SettingsPresets?, camera: CameraModel?, navigation: SettingsNavigation?
    ) {
        self.presets = presets
        self.camera = camera
        self.settings = settings
        self.deviceSupportsBayerRAW = deviceSupportsBayerRAW
        self.deviceHasFrontCamera = deviceHasFrontCamera
        self.location = location
        self.lenses = lenses
        sharedNavigation = navigation
    }

    /// The navigation in use.
    private var navigation: SettingsNavigation {
        sharedNavigation ?? ownNavigation
    }

    /// What this device and screen offer, for the rows and for search.
    private var availability: SettingsSearch.Availability {
        SettingsSearch.Availability(
            hasPresets: presets != nil,
            offersPhotoSize: !PhotoSizeSettingsView.lensesWithChoices(lenses).isEmpty,
            hasFrontCamera: deviceHasFrontCamera,
            offersLocation: location != nil,
            offersProcessedMarker: !deviceSupportsBayerRAW || lenses.contains { !$0.supportsBayerRAW },
            offersDistortionCorrection: SettingsSearch.Availability.offersDistortionCorrection(on: lenses),
            offersLiveActivity: offersLiveActivity,
            offersAstro: camera?.deviceOffersAstro ?? false,
            offersKeepScreenOn: offersKeepScreenOn,
            offersPinch: LensPinch.isOffered(on: lenses),
            offersAssistantAccessPage: assistantSession != nil,
            offersRateOrReview: AboutScreen.rateURL(appStoreID: appStoreID) != nil,
            offersHelp: offersHelp && manual != nil,
            offersShutterSoundRow: allowsSilentCapture,
            offersLastPhotoOpens: openPhotosApp != nil,
            offersLightMeter: camera?.manual.isSupported ?? true,
            offersPictureStyles: pictureStyles != nil,
            hasPictureStyles: !(pictureStyles?.library.styles.isEmpty ?? true),
            offersPhotoDrives: camera?.video.drives.isSupported ?? false,
            offersOpticalStabilization: SettingsSearch.Availability.offersOpticalStabilization(on: lenses),
            offersCameraControl: camera?.captureControls.isSupported ?? false,
            offersTooCloseHint: SettingsSearch.Availability.offersTooCloseHint(on: lenses),
            offersLensFocalLengths: LensFocalLength.isOffered(on: lenses)
        )
        .withVideo(
            camera?.videoChoices(settings.video), canPairAppleWatch: watchHapticTrial != nil,
            offersDrives: camera?.video.drives.isSupported ?? false,
            hasReservedStorage: camera?.video.reservedStorage != nil,
            runsOverLockScreen: camera?.video.runsOverLockScreen ?? false,
            reportsFlicker: lenses.contains(where: \.reportsFlicker),
            smoothsFocus: SettingsSearch.Availability.offersSmoothFocus(on: lenses),
            withoutUncompressedSound: camera?.video.sound.formatsWithoutUncompressedSound ?? [],
            showsMonitorPicture: CleanMonitorRule.isOffered())
    }

    /// The list or the search results, in the navigation stack.
    public var body: some View {
        @Bindable var navigation = navigation
        NavigationStack(path: Binding(get: { navigation.stack }, set: { navigation.stackChanged(to: $0) })) {
            Group {
                // The same search in both modes: the system field, or the red field in Night Mode
                // (``SettingsSearchField``).
                if SettingsSearch.words(of: navigation.searchText).isEmpty {
                    list
                } else {
                    SettingsSearchResults(
                        query: navigation.searchText, availability: availability, offer: settings.cameraModeOffer
                    ) { id in
                        navigation.openSearchResult(id)
                    }
                }
            }
            // Under the bar of the list and the search results while the Lock Screen camera
            // hasn't received a change (issue #134); the pages get it below.
            .lockScreenCopyNotice()
            .navigationTitle(Text("Settings", bundle: .module, comment: "Title of the settings screen, and the camera button that opens it."))
            .navigationBarTitleDisplayMode(.inline)
            .modifier(SettingsSearchField(text: $navigation.searchText))
            .onChange(of: settings.isNightModeOn) { _, _ in
                // The field changes between the system's and the red one, in the same place, and
                // the list stays as it is, at its scroll position (``NightSearchable``). A search
                // in progress is kept, with its results (decision 7); the keyboard closes with
                // the field that had focus.
                //
                // Only on iPad, where Night Mode turned on in the popover moves Settings to a
                // sheet (``AdaptivePresentation``), the sheet's list is a new one, at its top: the
                // Night Mode row, whose switch was just used, is scrolled back into view there.
                guard
                    Self.scrollsBackToNightMode(
                        isInPopover: isPresentedInPopover, isOnList: navigation.stack.isEmpty,
                        isSearching: !SettingsSearch.words(of: navigation.searchText).isEmpty)
                else { return }
                // After this update, so the sheet's list takes the target.
                Task { @MainActor in navigation.scrollTarget = .nightMode }
            }
            .toolbar {
                // The list's "?" opens Help's home page; it is the item before Done (20.4).
                HelpToolbarItem(screen: nil, isNightMode: settings.isNightModeOn)
                ToolbarItem(placement: .confirmationAction) {
                    // The system checkmark, as iOS shows for a sheet's confirm button.
                    DoneButton { dismiss() }
                }
            }
            .navigationDestination(for: SettingsPage.self) { page in
                destination(page)
                    // Pushed pages keep the inline title (issue #285). Set here for every page: when
                    // Settings opens on a page (Assistant Access from its card), the page has no
                    // list before it to take the inline title from, and in Night Mode on the
                    // iPhone Duo's inner display the large title was drawn over the first rows.
                    .navigationBarTitleDisplayMode(.inline)
                    .environment(\.isPushedPage, true)
                    .nightBarBack()
                    .toolbar { HelpToolbarItem(screen: page.rawValue, isNightMode: settings.isNightModeOn) }
                    .lockScreenCopyNotice()
            }
            // Save Preset and Rename Preset, as values in the stack, so they and the typed name
            // stay when Settings moves from the iPad popover to the Night Mode sheet (item 42).
            .navigationDestination(for: PresetNamePage.self) { page in
                if let presets {
                    let editing = page.editing.flatMap { id in presets.saved.first { $0.id == id } }
                    if page.editing == nil || editing != nil {
                        PresetNameScreen(presets: presets, camera: camera, editing: editing, draft: $navigation.presetNameDraft)
                            .withoutLockScreenCopyCard()
                            .nightBarBack()
                    }
                }
            }
            .settingsHelpDestinations(manual)
        }
        .lockScreenCopyAnnouncements()
        .guideSheet(isPresented: $showsGuide, lenses: lenses)
        // Open Quick Start from Siri and Shortcuts (issue #195): the guide, as its row opens it.
        .onChange(of: navigation.opensGuide, initial: true) { _, opens in
            guard opens else { return }
            navigation.guideOpened()
            showsGuide = true
        }
        .environment(navigation)
        // Help inside Settings is pushed (`docs/design/manual-1.1.md`, 5.2), and a topic's Open in
        // Settings moves to the setting in this stack. The availability is this screen's, so
        // Help's search lists the settings shown here.
        .environment(\.pushHelpTopic, manual == nil ? nil : PushHelpTopicAction { topic, screen in
            navigation.pushHelpTopic(topic, from: screen)
        })
        .environment(\.openHelpHome, manual == nil ? nil : OpenHelpHomeAction { search in
            navigation.pushHelpHome(search: search)
        })
        .environment(\.openSettingsAt, OpenSettingsAction { id in navigation.open(id) })
        .environment(\.manualAvailability, helpAvailability)
    }

    /// The availability Help's search lists settings with: this screen's, without the Help row,
    /// which would only reopen Help (`docs/design/manual-1.1.md`, 20.3).
    private var helpAvailability: SettingsSearch.Availability {
        var shown = availability
        shown.offersHelp = false
        return shown
    }

    /// Whether the list starts with its section without a heading: where Presets or LUTs is
    /// offered and has its model.
    private var showsTopSection: Bool {
        let top = rows(in: nil)
        return (presets != nil && top.contains(.presets)) || (pictureStyles != nil && top.contains(.pictureStyles))
    }

    /// The Settings list.
    private var list: some View {
        NopeForm {
            // Presets and LUTs, which are for photos and videos alike, under no heading. Each row is
            // drawn only where its model is passed, so the section is left out with neither.
            if showsTopSection {
                Section {
                    ForEach(rows(in: nil), id: \.self) { id in
                        if id == .presets, let presets {
                            pageRow(.presets, value: PresetText.savedCount(presets.saved.count))
                        } else if id == .pictureStyles {
                            photosRow(id)
                        }
                    }
                }
            }
            photosSection
            if !rows(in: .video).isEmpty {
                videoSection
            }
            privacySection
            cameraSection
            screenSection
            if !rows(in: .lightMeter).isEmpty {
                lightMeterSection
            }
            moreSection
        }
        .modifier(SettingsScrollTarget(navigation: navigation, page: nil))
    }

    /// The rows of one group that this device and screen show, in order (``SettingsRootRows``).
    ///
    /// - Parameter header: The group's header, or `nil` for the Presets group.
    private func rows(in header: SettingsID?) -> [SettingsID] {
        SettingsRootRows.rows(in: header, availability: availability)
    }

    /// A row that opens a page (``SettingsPageRow``), with its value beside or under its title,
    /// the chevron on the title's first line, and a note under both: where the setting is used
    /// only in some state of the camera (3.16), or the row's explanation.
    ///
    /// - Parameters:
    ///   - page: The page.
    ///   - value: The row's value, or `nil` for a row without one.
    ///   - note: The note or explanation, or `nil`.
    private func pageRow(_ page: SettingsPage, value: Text?, note: Text? = nil) -> some View {
        SettingsPageRow(page: page, value: value, note: note)
    }

    /// The modes this device offers in the camera's row, for Shooting Modes: Single, Timer, Burst
    /// and Interval, with Bracket where a lens supports it; the four without a camera.
    private var offeredShootingModes: [ShootingMode] {
        camera?.offeredShootingModes ?? ShootingMode.allCases.filter { $0 != .bracket }
    }

    /// A page.
    ///
    /// - Parameter page: The page.
    @ViewBuilder
    private func destination(_ page: SettingsPage) -> some View {
        switch page {
        case .presets:
            if let presets {
                PresetsScreen(presets: presets, settings: settings, camera: camera)
            }
        case .formats:
            FormatsSettingsView(settings: settings, deviceSupportsBayerRAW: deviceSupportsBayerRAW)
        case .savePhotosTo:
            if let camera {
                SavePhotosToSettingsView(settings: settings, camera: camera)
            }
        case .copies:
            CopiesSettingsView(settings: settings)
        case .allPhotoSettings:
            allPhotoSettingsPage
        case .pictureStyles:
            if let pictureStyles {
                PictureStylesSettingsView(settings: settings, styles: pictureStyles, staging: pictureStyleStaging)
            }
        case .photoSize:
            PhotoSizeSettingsView(settings: settings, lenses: lenses, camera: camera)
        case .details:
            PrivacySettingsView(settings: settings, location: location)
        case .whenSharing:
            WhenSharingSettingsView(settings: settings)
        case .assistantAccess:
            AssistantAccessSettingsView(settings: settings, session: assistantSession)
        case .fastShutter:
            // The camera's own state, which Astro also turns on; the stored option where there
            // is no camera.
            FastShutterSettingsView(
                settings: settings, manualControlsAreOn: camera?.manual.isEnabled ?? settings.showsManualControls)
        case .shootingModes:
            ShootingModesSettingsView(settings: settings, offered: offeredShootingModes, camera: camera)
        case .cameraControl:
            CameraControlSettingsView(settings: settings, offered: CameraControlOffer.items(on: lenses))
        case .manualControls:
            ManualControlsSettingsView(settings: settings, camera: camera)
        case .video:
            if let camera {
                VideoSettingsView(settings: settings, camera: camera, availability: availability)
            }
        case .videoFormat:
            if let camera {
                VideoFormatSettingsView(settings: settings, camera: camera, availability: availability)
            }
        case .videoMicrophone:
            MicrophoneSettingsView(settings: settings, camera: camera)
        case .videoMonitoring:
            HeadphoneMonitoringView(settings: settings, camera: camera)
        case .videoRecordTo:
            if let camera {
                RecordToSettingsView(settings: settings, camera: camera)
            }
        case .videoTimeLapse:
            TimeLapseSettingsView(settings: settings, camera: camera)
        case .videoWatchHaptics:
            WatchHapticsSettingsView(settings: settings)
        case .overlays:
            OverlaySettingsView(settings: settings)
        case .overlayOpacity:
            OverlayOpacitySettingsView(settings: settings)
        case .accessibility:
            AccessibilitySettingsView(
                offersPinch: availability.offersPinch, settings: settings, allowsSilentCapture: allowsSilentCapture)
        case .honesty:
            HonestyScreen(
                closeUpLensLabel: DeviceCapabilities(lenses: lenses).closeUpFocusLens.flatMap(LensName.magnificationLabel(for:)),
                allowsSilentCapture: allowsSilentCapture,
                videoRows: camera.map {
                    HonestyVideoRow.rows(capabilities: $0.video.capabilities, offersDrives: $0.video.drives.isSupported)
                } ?? [],
                offersPhotoDrives: availability.offersPhotoDrives)
        case .about:
            AboutScreen()
        }
    }

    /// The explanation under the Distortion Correction switch (decision 211, item A7): what it
    /// changes, and that RAW files are never corrected. Only processed
    /// photos get the camera's correction (AVCaptureDevice.h, `geometricDistortionCorrectionEnabled`:
    /// RAW captures never have it), and a DNG's instructions follow only the Lens Correction
    /// Instructions detail.
    static let distortionCorrectionExplanation = Text(
        "Lets the camera correct lens distortion in processed photos and in videos, on lenses that allow it. RAW files are never corrected.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Distortion Correction switch: when on, the camera straightens the bending of lines that the lens causes, in processed photos (HEIF or JPEG from a lens without RAW) and in videos, where the lens lets apps turn it off. RAW (DNG) files are never corrected. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release. The 1.3 text without the sentence 1.2 took out: the maintainer approved the two on 2026-12-23 and 2026-12-24.")

    /// What the Optical Stabilization switch does, from `Honesty.xcstrings`. It says only what is
    /// documented: the camera holds the lens steady for the photo
    /// (`AVCapturePhotoBracketSettings.isLensStabilizationEnabled`), and the app does nothing to the
    /// picture. It promises no sharp photo.
    static let opticalStabilizationExplanation = Text(
        "The lens moves to counter hand shake while a photo is taken. The picture isn't processed.",
        tableName: "Honesty", bundle: .module,
        comment: "Explains the Optical Stabilization switch in the Camera group in Settings: when on, the camera moves its lens (or the sensor behind it) to counter the shake of the hands during the exposure of a photo. Nothing is done to the picture afterwards. Must not claim more than the English: it must not promise a sharp photo, and must not say the photo is processed less or more. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-27.")

    /// Format and Save To, the photo settings used most, then All Photo Settings, the
    /// page with the rest (``allPhotoSettingsPage``): what each photo is saved as, and where.
    private var photosSection: some View {
        Section {
            ForEach(rows(in: .photos), id: \.self) { id in
                photosRow(id)
            }
        } header: {
            Text(SettingsText.photos)
        }
    }

    /// The All Photo Settings page, the photo settings that aren't on the list, in sections
    /// without headings (``SettingsRootRows/allPhotoSettings(availability:)``; the maintainer's
    /// decisions of 2026-12-28): HEIF and JPEG Copies, Photo Size and Mirror Front Camera, what a
    /// photo is saved as; then Shooting Modes, Shutter Sound, Optical Stabilization and Fast
    /// Shutter, how a photo is taken, which were in the Camera group; then Show
    /// Processed Marker, Show No RAW on Lens Buttons and Live Activity, what the screen shows for
    /// photos, which were in the Screen group. The last section, with a heading, says what stays while
    /// the controls are hidden (issue #447).
    private var allPhotoSettingsPage: some View {
        NopeForm {
            ForEach(SettingsRootRows.allPhotoSettings(availability: availability), id: \.self) { rows in
                Section {
                    ForEach(rows, id: \.self) { id in
                        allPhotoSettingsRow(id)
                    }
                    if rows == SettingsRootRows.cleanView {
                        // A row rather than a section footer, so it follows Dynamic Type at the
                        // largest sizes.
                        CleanViewToolsText.photoNote
                            .font(.footnote)
                            .foregroundStyle(CameraStyle.secondaryText)
                    }
                } header: {
                    if rows == SettingsRootRows.cleanView { Text(CleanViewToolsText.heading) }
                }
            }
        }
        .navigationTitle(Text(SettingsText.allPhotoSettings))
        .modifier(SettingsScrollTarget(navigation: navigation, page: .allPhotoSettings))
    }

    /// A row of the All Photo Settings page: one that was a row of the Photos group, or one that
    /// was a row of the Camera or the Screen group and changes nothing in a video.
    ///
    /// - Parameter id: The row, one of ``SettingsRootRows/allPhotoSettings``.
    @ViewBuilder
    private func allPhotoSettingsRow(_ id: SettingsID) -> some View {
        switch id {
        case .shootingModes, .shutterSound, .opticalStabilization, .fastShutter:
            cameraRow(id)
        case .showProcessedMarker, .showNoRAWOnLensButtons, .showSteadyHint, .liveActivity:
            screenRow(id)
        case .cleanViewScopes, .cleanViewGuides:
            CleanViewToolToggle(id, settings: settings)
        default:
            photosRow(id)
        }
    }

    /// A row of the Photos group, or of the All Photo Settings page.
    ///
    /// - Parameter id: The row, one of the group's in ``SettingsRootRows/all``.
    @ViewBuilder
    private func photosRow(_ id: SettingsID) -> some View {
        switch id {
        case .formats:
            pageRow(
                .formats,
                value: Text(verbatim: FormatsSettingsView.summary(of: settings, deviceSupportsBayerRAW: deviceSupportsBayerRAW)))
        case .savePhotosTo:
            pageRow(
                .savePhotosTo,
                value: Text(verbatim: PhotoDriveText.summary(ofChoice: settings.save.photoDriveID, connected: camera?.video.drives.connected ?? [])))
        case .allPhotoSettings:
            pageRow(.allPhotoSettings, value: nil)
        case .copies:
            pageRow(.copies, value: CopiesSettingsView.summary(of: settings))
        case .pictureStyles:
            if let pictureStyles {
                pageRow(.pictureStyles, value: PictureStylesSettingsView.summary(of: settings, library: pictureStyles.library))
            }
        case .photoSize:
            pageRow(.photoSize, value: PhotoSizeSettingsView.summary(settings: settings, lenses: lenses))
        case .mirrorFrontCamera:
            ExplainedToggle(
                isOn: Binding(get: { settings.mirrorsFrontCamera }, set: { settings.setMirrorsFrontCamera($0) }),
                title: Text(SettingsText.mirrorFrontCamera),
                explanation: Text(
                    "Saves front camera photos mirrored, as the viewfinder shows them.", tableName: "Honesty", bundle: .module,
                    comment: "Explains the Mirror Front Camera switch: when on, front camera photos are saved mirrored, as the viewfinder shows them. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Honesty wording: a fluent speaker must review every translation before release."))
            .settingsRow(.mirrorFrontCamera, learnMore: nil)
        default:
            EmptyView()
        }
    }

    /// Video (issue #22), in a group of its own under Photos (the maintainer's decision of
    /// 2026-12-27), with the heading "Video" and the shape of Photos (the maintainer's decisions of
    /// 2026-12-28): Format, with the format in use as its value, Save To where the device can
    /// record to a drive, then All Video Settings, the page with the rest.
    private var videoSection: some View {
        Section {
            ForEach(rows(in: .video), id: \.self) { id in
                videoRow(id)
            }
        } header: {
            Text(SettingsText.video)
        }
    }

    /// A row of the Video group.
    ///
    /// - Parameter id: The row, one of the group's in ``SettingsRootRows/all``.
    @ViewBuilder
    private func videoRow(_ id: SettingsID) -> some View {
        switch id {
        case .videoFormat:
            pageRow(
                .videoFormat,
                value: camera?.videoChoices(settings.video)?.plan.map { Text(verbatim: VideoText.name(of: $0.format)) })
        case .videoRecordTo:
            if let camera {
                pageRow(
                    .videoRecordTo,
                    value: Text(verbatim: ExternalDriveText.summary(of: camera.video.drives.place(for: settings.video))))
            }
        case .video:
            pageRow(.video, value: nil)
        default:
            EmptyView()
        }
    }

    /// Details in Each File, Sign Each File, When Sharing (the third row, docs/design/
    /// release-1.1.md, 7.2) and Assistant Access, last: what each photo says, what Share… shares, and
    /// what assistants may do.
    ///
    /// In the Lock Screen camera (no ``assistantSession``) the Assistant Access row is read
    /// only, with the note "Unlock to change.", so a person holding a locked phone can't turn
    /// access on.
    private var privacySection: some View {
        Section {
            ForEach(rows(in: .privacy), id: \.self) { id in
                privacyRow(id)
            }
        } header: {
            Text(SettingsText.privacy)
        }
    }

    /// A row of the Privacy group.
    ///
    /// - Parameter id: The row, one of the group's in ``SettingsRootRows/all``.
    @ViewBuilder
    private func privacyRow(_ id: SettingsID) -> some View {
        switch id {
        case .details:
            pageRow(.details, value: PrivacySettingsView.summary(of: settings.metadata))
        case .signEachPhoto:
            ExplainedToggle(
                isOn: Binding(get: { settings.signsPhotos }, set: { settings.setSignsPhotos($0) }),
                title: Text(SettingsText.signEachPhoto),
                explanation: Text(
                    "Cryptographically signs each photo and video, so anyone can check that the file hasn't changed since. The signature names the app and its version, but anyone could make a file that says the same.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Explains the signing switch (issue #139). \"Cryptographically\" is the first mention of signing on the screen. Must not claim more than the English: the signature shows changes, it doesn't prove who took the photo; it names the app and its version. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.signEachPhoto, learnMore: nil)
        case .whenSharing:
            pageRow(.whenSharing, value: WhenSharingText.name(settings.whenSharing))
        case .assistantAccess:
            if assistantSession != nil {
                pageRow(
                    .assistantAccess, value: AssistantAccessSettingsView.summary(of: settings),
                    note: Text(AssistantAccessText.rowNote))
            } else {
                SettingsValueLabel(
                    title: Text(SettingsText.assistantAccess), value: AssistantAccessSettingsView.summary(of: settings),
                    note: Text(AssistantAccessText.unlockToChange))
                .settingsRow(.assistantAccess)
            }
        default:
            EmptyView()
        }
    }

    /// Whether the system allows silence on this device (``DeviceCapabilities/allowsSilentCapture``),
    /// for the Shutter Sound row; `true` while the camera hasn't reported it, so the row is the
    /// switch, as on almost every device.
    private var allowsSilentCapture: Bool {
        camera?.capabilities?.allowsSilentCapture ?? true
    }

    /// Focus on Faces, Camera Modes, Pinch, Camera Control, Lock Controls and Distortion Correction, which photos
    /// and videos both use: how the camera focuses and exposes, whether it offers both, how it
    /// answers a pinch and a light press, and what the lens does. The rows only photos use are on
    /// All Photo Settings (``allPhotoSettingsPage``).
    private var cameraSection: some View {
        Section {
            ForEach(rows(in: .camera), id: \.self) { id in
                cameraRow(id)
            }
        } header: {
            Text(SettingsText.camera)
        }
    }

    /// A row of the Camera group, or one of the rows of All Photo Settings on how a photo is taken.
    ///
    /// - Parameter id: The row, one of the group's in ``SettingsRootRows/all``.
    @ViewBuilder
    private func cameraRow(_ id: SettingsID) -> some View {
        switch id {
        case .fastShutter:
            pageRow(.fastShutter, value: FastShutterText.name(settings.fastShutter), note: FastShutterText.scopeNote)
        case .opticalStabilization:
            // Honesty: the lens moves and the picture isn't processed, so the text says exactly
            // that; it starts off, and the photo is taken as it always was until the person asks.
            ExplainedToggle(
                isOn: Binding(get: { settings.stabilizesLens }, set: { settings.setStabilizesLens($0) }),
                title: Text(SettingsText.opticalStabilization),
                explanation: Self.opticalStabilizationExplanation)
            .settingsRow(.opticalStabilization, learnMore: nil)
        case .focusOnFaces:
            ExplainedToggle(
                isOn: Binding(get: { settings.followsFaces }, set: { settings.setFollowsFaces($0) }),
                title: Text(SettingsText.focusOnFaces),
                explanation: Text(
                    "Autofocus and auto exposure follow faces the camera finds.", bundle: .module,
                    comment: "Explains the Focus on Faces switch. It decides only whether the app's autofocus and auto exposure follow faces; don't describe it as turning face detection off."))
            .settingsRow(.focusOnFaces, learnMore: nil)
        case .cameraModes:
            // A menu on the row rather than a page: three short choices (the maintainer's decision
            // of 2026-12-28). The app passes the choice to the camera, which changes its mode once
            // nothing is being taken or recorded (decision V29).
            SettingsChoiceRow(
                title: SettingsText.cameraModes,
                selection: Binding(get: { settings.cameraModeOffer }, set: { settings.setCameraModeOffer($0) }),
                choices: [CameraModeOffer.allCases], menuName: VideoText.offerName)
            .settingsContainerRow(.cameraModes)
        case .shootingModes:
            pageRow(
                .shootingModes,
                value: ShootingModesText.summary(offered: offeredShootingModes, hidden: settings.hiddenDriveModes),
                note: ShootingModesText.rowExplanation)
        case .pinch:
            PinchSettingRow(settings: settings)
        case .cameraControl:
            pageRow(
                .cameraControl,
                value: CameraControlText.summary(settings.captureControlItems, offered: CameraControlOffer.items(on: lenses)),
                note: CameraControlText.rowExplanation)
        case .manualControls:
            pageRow(
                .manualControls, value: ManualControlsSettingsText.summary(hidden: settings.hiddenManualControls),
                note: ManualControlsSettingsText.rowExplanation)
        case .lockControls:
            ExplainedToggle(
                isOn: Binding(get: { settings.offersControlsLock }, set: { settings.setOffersControlsLock($0) }),
                title: Text(SettingsText.lockControls),
                explanation: Text(
                    "Adds Lock Controls to Q. While locked, touches do nothing until you hold the Controls Locked pill. The shutter still works.",
                    bundle: .module,
                    comment: "Explains the Lock Controls switch in Settings › Camera. Q is the camera's quick menu button. Lock Controls is the tile the switch adds; Controls Locked is the pill on the camera; use the same translations. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.lockControls)
        case .shutterSound:
            ShutterSoundSettingRow(settings: settings, allowsSilentCapture: allowsSilentCapture)
        case .distortionCorrection:
            ExplainedToggle(
                isOn: Binding(get: { settings.correctsDistortion }, set: { settings.setCorrectsDistortion($0) }),
                title: Text(SettingsText.distortionCorrection),
                explanation: Self.distortionCorrectionExplanation)
            .settingsRow(.distortionCorrection)
        default:
            EmptyView()
        }
    }

    /// Calibration (issue #391; the maintainer, 2026-12-22): a group of its own after
    /// Screen, so people who don't use the Light Meter never meet it on the Light Meter page.
    private var lightMeterSection: some View {
        Section {
            ForEach(rows(in: .lightMeter), id: \.self) { _ in
                MeterMatchSettingRow(settings: settings)
            }
        } header: {
            Text(SettingsText.lightMeter)
        }
    }

    /// What the camera screen shows: clean view, what Last Photo opens, overlays, the hint
    /// that the subject may be too close, night mode, whether night mode stays on after Astro, Red Viewfinder, and Keep
    /// Screen On with Dim After. Red Viewfinder is always shown, so it can be set before going
    /// out in the dark. The Processed marker, "No RAW" on the lens buttons and the Live Activity
    /// are drawn by ``screenRow(_:)`` on All Photo Settings.
    private var screenSection: some View {
        Section {
            ForEach(rows(in: .screen), id: \.self) { id in
                screenRow(id)
            }
        } header: {
            Text(SettingsText.screen)
        }
    }

    /// A row of the Screen group, or one of the four rows on what the screen shows for photos,
    /// which are on All Photo Settings.
    ///
    /// - Parameter id: The row, one of the group's in ``SettingsRootRows/all``.
    @ViewBuilder
    private func screenRow(_ id: SettingsID) -> some View {
        switch id {
        case .startInCleanView:
            ExplainedToggle(
                isOn: Binding(get: { settings.startsInCleanView }, set: { settings.setStartsInCleanView($0) }),
                title: Text(SettingsText.startInCleanView),
                explanation: Text(
                    "Opens with only the viewfinder and shutter. Photo warnings always show.",
                    bundle: .module, comment: "Explains the clean view switch. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.startInCleanView, learnMore: nil)
        case .lastPhotoOpens:
            LastPhotoOpensSettingRow(settings: settings)
        case .overlays:
            pageRow(.overlays, value: OverlaySettingsView.summary(of: settings.overlays))
        case .overlayOpacity:
            pageRow(.overlayOpacity, value: OverlayOpacityText.value(settings.overlayOpacity))
        case .showProcessedMarker:
            ExplainedToggle(
                isOn: Binding(get: { settings.showsProcessedMarker }, set: { settings.setShowsProcessedMarker($0) }),
                title: Text(SettingsText.showProcessedMarker),
                explanation: Text(
                    "Shows Processed on the camera when a lens can't save RAW.", tableName: "Honesty", bundle: .module,
                    comment: "Explains the Show Processed Marker switch. \"Processed\" is the marker's text on the camera; use the same word as its translation. RAW is a file format name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Honesty wording: a fluent speaker must review every translation before release."))
            .settingsRow(.showProcessedMarker)
        case .showNoRAWOnLensButtons:
            ExplainedToggle(
                isOn: Binding(get: { settings.showsNoRAWOnLensButtons }, set: { settings.setShowsNoRAWOnLensButtons($0) }),
                title: Text(SettingsText.showNoRAWOnLensButtons),
                explanation: Text(
                    "Lens buttons say No RAW on lenses that can't save a RAW file. With this off, the format on the camera still says when a photo won't be RAW.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Explains the Show No RAW on Lens Buttons switch (issue #267, string 530). \"No RAW\" is the words under a lens button; use the same translation. RAW is a file format name. Must not claim more than the English. Approved by the maintainer, 2026-12-21."))
            .settingsRow(.showNoRAWOnLensButtons)
        case .showSteadyHint:
            ExplainedToggle(
                isOn: Binding(get: { settings.showsSteadyHint }, set: { settings.setShowsSteadyHint($0) }),
                title: Text(SettingsText.showSteadyHint),
                explanation: Text(
                    "Shows “Hold it steady or use a tripod.” when the shutter is slow for hand-holding.", bundle: .module,
                    comment: "Explains the Show Steady Hint switch on All Photo Settings, in Settings (issue #178). The quoted sentence is the hint the camera shows; use the same translation as that hint."))
            .settingsRow(.showSteadyHint)
        case .tooCloseHint:
            ExplainedToggle(
                isOn: Binding(get: { settings.showsCloseUpHint }, set: { settings.setShowsCloseUpHint($0) }),
                title: Text(SettingsText.tooCloseHint),
                explanation: Text(
                    "Suggests Ultra Wide when the subject may be too close to focus.", bundle: .module,
                    comment: "Explains the Too Close Hint switch in Settings › Screen. Ultra Wide is a lens; use the same translation as the lens's name."))
            .settingsRow(.tooCloseHint)
        case .lensButtonsInMillimeters:
            ExplainedToggle(
                isOn: Binding(get: { settings.showsFocalLengths }, set: { settings.setShowsFocalLengths($0) }),
                title: Text(SettingsText.lensButtonsInMillimeters),
                explanation: Text(
                    "Shows each lens as its 35 mm equivalent focal length, such as 24, in place of 1×.", bundle: .module,
                    comment: "Explains the Lens Buttons in mm switch in Settings › Screen. 24 is a focal length in millimeters and 1× is what the lens button shows with the switch off; keep both as written."))
            .settingsRow(.lensButtonsInMillimeters)
        case .nightMode:
            ExplainedToggle(
                isOn: Binding(get: { settings.isNightModeOn }, set: { settings.setNightMode($0) }),
                title: Text(SettingsText.nightMode),
                explanation: Text(
                    "Red on black, to keep your eyes used to the dark. Doesn't change the brightness.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Explains the Night Mode switch. Night Mode is the name of the app's switch; use its translation. Must not claim more than the English: Keep Screen On and interval shooting may dim the screen, Night Mode doesn't. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.nightMode)
        case .keepNightModeAfterAstro:
            ExplainedToggle(
                isOn: Binding(
                    get: { settings.keepsNightModeAfterAstro }, set: { settings.setKeepsNightModeAfterAstro($0) }),
                title: Text(SettingsText.keepNightModeAfterAstro),
                explanation: Text(
                    "Night Mode stays on when you leave Astro, even if Astro turned it on.",
                    bundle: .module,
                    comment: "Explains the Keep Night Mode After Astro switch. Astro is the night sky drive mode; Night Mode is the name of the app's switch. Use their translations. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.keepNightModeAfterAstro)
        case .redViewfinder:
            ExplainedToggle(
                isOn: Binding(get: { settings.tintsViewfinderInNightMode }, set: { settings.setTintsViewfinderInNightMode($0) }),
                title: Text(SettingsText.redViewfinder),
                explanation: Text(
                    "In Night Mode, shows the live picture in red too. Photos and videos keep their colors.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Explains the Red Viewfinder switch, which is always shown and applies while Night Mode is on. Night Mode is the name of the app's switch; use its translation. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.redViewfinder, learnMore: SettingsID.nightMode.rawValue)
        case .keepScreenOn:
            ExplainedToggle(
                isOn: Binding(get: { settings.keepsScreenOn }, set: { settings.setKeepsScreenOn($0) }),
                title: Text(SettingsText.keepScreenOn),
                explanation: Text(
                    "Keeps the screen on in the camera, and the picture live until it dims. Auto-Lock returns after 1 hour without a touch. Uses more battery. Not used while Battery Low shows.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Explains the Keep Screen On switch (issue #260; docs/design/release-1.2.md, section 11, string 557). Battery Low is the camera's warning and Auto-Lock is Apple's name: use their translations. Must not claim more than the English: the camera stays live until the screen dims at the Dim After time chosen below, then pauses; after 1 hour the phone's Auto-Lock applies again. No battery amount is stated until it is measured (device check D4). Approved by the maintainer, 2026-12-28."))
            .settingsRow(.keepScreenOn)
        case .dimAfter:
            DimAfterSettingRow(settings: settings)
        case .liveActivity:
            ExplainedToggle(
                isOn: Binding(get: { settings.showsLiveActivity }, set: { settings.setShowsLiveActivity($0) }),
                title: Text(SettingsText.liveActivity),
                explanation: Text(SettingsText.liveActivityExplanation))
            .settingsRow(.liveActivity)
        default:
            EmptyView()
        }
    }

    /// Quick Start (issues #117, #237), Help (`docs/design/manual-1.1.md`, 6.1; not in the Lock
    /// Screen camera), Accessibility, Honesty and About.
    private var moreSection: some View {
        Section {
            ForEach(rows(in: .more), id: \.self) { id in
                moreRow(id)
            }
        } header: {
            Text(SettingsText.more)
        }
    }

    /// A row of the More group.
    ///
    /// - Parameter id: The row, one of the group's in ``SettingsRootRows/all``.
    @ViewBuilder
    private func moreRow(_ id: SettingsID) -> some View {
        switch id {
        case .howToUse:
            GuideRow(id: .howToUse, showsGuide: $showsGuide)
        case .help:
            HelpRow(id: SettingsID.help.rawValue)
        case .accessibility:
            pageRow(.accessibility, value: nil)
        case .honesty:
            pageRow(.honesty, value: nil)
        case .about:
            pageRow(.about, value: nil)
        default:
            EmptyView()
        }
    }
}

/// The Settings search field: the system's in the navigation bar's drawer, and the app's own
/// red field in Night Mode (``NightSearchField``; issue #88).
///
/// iOS draws its search field as gray glass outside the app's views, where night mode's red
/// filter (``NightModeStyle``) can't reach it, so Night Mode shows the red field in its place,
/// under the title, with the VoiceOver name "Search Settings". Both edit the same text, so the
/// search is kept when Night Mode changes.
///
/// The field is always shown, except at the accessibility text sizes in a compact height (iPhone
/// in landscape), where it scrolls away with the list (issue #220, finding 3.6): there the title
/// bar and an always-shown field took about two thirds of the screen.
struct SettingsSearchField: ViewModifier {
    /// The search text.
    @Binding var text: String

    /// The text size, for the accessibility sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The vertical size class: compact on an iPhone in landscape.
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// Whether the field scrolls away with the list.
    private var scrollsAway: Bool {
        dynamicTypeSize.isAccessibilitySize && verticalSizeClass == .compact
    }

    /// Creates the modifier.
    ///
    /// - Parameter text: The search text.
    init(text: Binding<String>) {
        _text = text
    }

    /// The content with the search field for the mode.
    ///
    /// - Parameter content: The Settings list or the search results.
    func body(content: Content) -> some View {
        content.nightSearchable(
            text: $text,
            accessibilityName: Text("Search Settings", bundle: .module, comment: "VoiceOver and Voice Control name of the search field on the Settings screen in Night Mode (issue #88)."),
            placement: .navigationBarDrawer(displayMode: scrollsAway ? .automatic : .always))
    }
}

/// A Settings row's title with its value and no mark: a ``SettingsValueRow`` for a value that
/// can't be changed from the row (Shutter Sound's "Always On", Assistant Access in the Lock
/// Screen camera) and for the Photo Format sheet's Look row. The value is beside the title when
/// both fit on one line, under it otherwise, at every text size (`docs/design/BUILD-SPEC.md`,
/// 3.10, "Values wrap"). Neither is ever truncated. VoiceOver reads the title, then the value.
///
/// A row whose setting is used only in some state of the camera has a note too, such as Fast
/// Shutter's "Used only while Manual Controls are off." (`docs/design/BUILD-SPEC.md`, 3.16;
/// `docs/design/SETTING-SCOPE.md`). The note is a line of its own under the title and the
/// value, as wide as the row, in the explanations' footnote size and secondary color. VoiceOver
/// reads it after the value, as part of the label, and Voice Control keeps the title as the
/// row's name.
struct SettingsValueLabel: View {
    /// The row's title.
    let title: Text

    /// The row's value.
    let value: Text

    /// Where the setting is used, or `nil` for a row without a note.
    let note: Text?

    /// Creates the label.
    ///
    /// - Parameters:
    ///   - title: The row's title.
    ///   - value: The row's value.
    ///   - note: Where the setting is used, shown under the title and the value, or `nil`.
    init(title: Text, value: Text, note: Text? = nil) {
        self.title = title
        self.value = value
        self.note = note
    }

    /// The row, without a mark.
    var body: some View {
        SettingsValueRow(title: title, value: value, mark: .none, details: note.map { [$0] } ?? [])
    }
}

/// The Last Photo Opens menu in Settings › Screen, after Start in Clean View (issue #263;
/// docs/design/release-1.1-final.md, 35.1; decision 147 (a)): Photos or Viewer, with the
/// explanation under the title. It applies at once. Laid out by the one rule of Settings rows
/// (``SettingsChoiceRow``, issues #173 and #220). The Lock Screen camera has no row.
struct LastPhotoOpensSettingRow: View {
    /// The settings.
    let settings: NopeSettings

    /// Creates the row.
    ///
    /// - Parameter settings: The settings.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// The menu with its label and explanation.
    var body: some View {
        SettingsChoiceRow(
            title: SettingsText.lastPhotoOpens,
            selection: Binding(get: { settings.lastPhotoOpens }, set: { settings.setLastPhotoOpens($0) }),
            choices: [LastPhotoOpens.allCases], details: [LastPhotoOpensText.explanation],
            menuName: LastPhotoOpensText.string)
        .settingsContainerRow(.lastPhotoOpens)
    }
}
