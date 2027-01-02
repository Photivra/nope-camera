import NopeCore
import SwiftUI

/// Details in Each File: the metadata switches and the locked items, as in `docs/PRIVACY.md`,
/// "Metadata plan" (`docs/design/BUILD-SPEC.md`, 3.10; it replaces Choose Details and the
/// master switch that was also on the Settings list).
///
/// Sections, in order: Remove All Optional Details with its explanation; Location, with the
/// access notice and Open Settings under it when access is refused; Date and Time, the switches
/// about when the file was made, then Neutral File Names (issue #133; docs/plans/1.1.0.md,
/// decision 40); Other Details, one switch per other optional item with what turning it off
/// costs; Color Space Tags (outside the
/// master switch, on by default); Always Saved, the items every file keeps, each locked with the
/// reason. The signing switch is on the Settings list itself, outside the master switch. All wording is a privacy claim, so it lives in
/// `Honesty.xcstrings` (AGENTS.md, "Honesty wording is kept apart"). The rules are in
/// `MetadataSettings`; this view only shows them.
struct PrivacySettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// Location tagging, or `nil` when the app has no location service; the Location switch is
    /// shown only with it (issue #43).
    let location: LocationTagging?

    /// Opens the app's page in the Settings app, where location access can be allowed.
    @Environment(\.openAppSettings) private var openAppSettings

    /// Where Settings is, to scroll to a row search opened, or `nil`.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// The person's picture styles, or `nil` in the Lock Screen camera, which applies no style
    /// (plan decision PS22): the LUT Name switch is then not shown.
    @Environment(\.pictureStyles) private var pictureStyles

    /// Creates the privacy settings.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - location: Location tagging, or `nil` to hide the Location switch.
    init(settings: NopeSettings, location: LocationTagging? = nil) {
        self.settings = settings
        self.location = location
    }

    /// The form.
    var body: some View {
        NopeForm {
            masterSection
            if location != nil {
                locationSection
            }
            dateAndTimeSection
            itemsSection
            outsideItemsSection
            rawPreviewSection
            colorSpaceTagsSection
            if pictureStyles != nil { pictureStyleNameSection }
            unrecognizedEntriesSection
            lockedSection
        }
        .navigationTitle(Self.title)
        .modifier(SettingsScrollTarget(navigation: navigation, page: .details))
        .task { await location?.refreshAccess() }
    }

    /// The details about when a file was made, which Settings shows together under Date and Time.
    nonisolated static let timeItems: Set<MetadataItem> = [.dateAndTime, .subSecondTime, .timeZone]

    /// The items under Date and Time: the offered ones of ``timeItems``.
    ///
    /// - Parameter outside: The details with a switch of their own, outside Remove All Optional
    ///   Details, which have their own sections.
    /// - Returns: The items, in the order of `MetadataItem`.
    nonisolated static func dateAndTimeItems(outside: Set<MetadataItem>) -> [MetadataItem] {
        MetadataItem.offeredInSettings.filter { timeItems.contains($0) && !outside.contains($0) }
    }

    /// The items under Other Details: every offered item but Location and the ones under Date and
    /// Time, which have their own sections.
    ///
    /// - Parameter outside: The details with a switch of their own, outside Remove All Optional
    ///   Details, which have their own sections.
    /// - Returns: The items, in the order of `MetadataItem`.
    nonisolated static func otherItems(outside: Set<MetadataItem>) -> [MetadataItem] {
        MetadataItem.offeredInSettings.filter { $0 != .location && !timeItems.contains($0) && !outside.contains($0) }
    }

    /// The details with a switch of their own, outside Remove All Optional Details
    /// (`NopeSettings.itemsOutsideRemoveAll`, which the app sets in its configuration).
    private var outsideItems: [MetadataItem] {
        MetadataItem.offeredInSettings.filter(settings.itemsOutsideRemoveAll.contains)
    }

    /// One section per detail outside the master switch, such as Lens Correction Instructions:
    /// on or off whatever the master switch says.
    @ViewBuilder private var outsideItemsSection: some View {
        ForEach(outsideItems, id: \.self) { item in
            Section { itemToggle(item) }
        }
    }

    /// Turns an item on or off. Location is turned on through ``LocationTagging/turnOn(in:)``,
    /// which asks for location access first and leaves the switch off if access isn't allowed.
    ///
    /// - Parameters:
    ///   - item: The item.
    ///   - isOn: Whether it is written.
    private func set(_ item: MetadataItem, isOn: Bool) {
        if item == .location, isOn, let location {
            let settings = settings
            Task { await location.turnOn(in: settings) }
            return
        }
        settings.setMetadataItem(item, isIncluded: isOn)
    }

    /// Why Location can't be turned on, as a note line with the warning mark (a limit applies;
    /// need F, form 6, docs/design/NOTICES.md), with a button to the Settings app.
    ///
    /// - Parameter access: The location access, denied or restricted.
    @ViewBuilder
    private func locationAccessRows(_ access: LocationAccess) -> some View {
        if access == .restricted {
            NoticeLine(
                severity: .warning,
                sentence: String(
                    localized: "Location access isn't allowed on this device, so photos and videos can't include a location.", table: "Honesty",
                    bundle: .module, comment: "Shown under the Location switch when a restriction, such as Screen Time, doesn't allow location access. Must not claim more than the English. Approved by the maintainer, 2026-12-23."))
            .accessibilityIdentifier("settings.details.locationAccess")
        } else {
            NoticeLine(
                severity: .warning,
                sentence: String(
                    localized: "Location access is off for nope., so photos and videos can't include a location. To add one, allow location access in Settings.",
                    table: "Honesty", bundle: .module,
                    comment: "Shown under the Location switch when the person declined location access. Must not claim more than the English. Approved by the maintainer, 2026-12-23."))
            .accessibilityIdentifier("settings.details.locationAccess")
            if let openAppSettings {
                Button {
                    openAppSettings()
                } label: {
                    Text("Open Settings", bundle: .module, comment: "Button that opens the app's page in the system Settings app, where camera or photo library access can be allowed.")
                }
                // Primary text: the tinted text of a form button failed the contrast audit on
                // the dark grouped background.
                .foregroundStyle(.primary)
            }
            }
    }

    /// The settings row and screen title, "Details in Each File".
    static var title: Text {
        Text(SettingsText.details)
    }

    /// "Remove all optional details".
    private var masterSection: some View {
        Section {
            Toggle(
                isOn: Binding(
                    get: { settings.metadata.removesAllOptionalDetails },
                    set: { settings.setRemovesAllOptionalDetails($0) })
            ) {
                Text(SettingsText.removeAll)
            }
            .settingsRow(.detailsRemoveAll)
        } footer: {
            Text(
                "On: each photo and video keeps what it needs to open, plus what the separate switches below add. An entry the app doesn't recognize is kept and marked. Off: choose each item below.", tableName: "Honesty", bundle: .module,
                comment: "Explains the master switch. \"The separate switches below\" are Lens Correction Instructions, Noise Data, Preview in RAW Files and Color Space Tags, which are outside it. Must not claim more than the English. Approved by the maintainer, 2026-12-30: it now says that an entry the app doesn't recognize is kept and marked (1.3).")
        }
    }

    /// An optional item's switch, with what turning it off costs.
    ///
    /// - Parameter item: The item.
    private func itemToggle(_ item: MetadataItem) -> some View {
        Toggle(
            isOn: Binding(
                get: { settings.metadata.isOn(item) },
                set: { set(item, isOn: $0) })
        ) {
            SettingLabel(title: Text(Self.title(of: item)), explanation: Text(Self.explanation(of: item)))
        }
        .accessibilityIdentifier(SettingsID.details(item)?.rawValue ?? "")
        .id(SettingsID.details(item))
    }

    /// The Location switch in its own section, with why it can't be turned on and how to allow
    /// it right under it.
    private var locationSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 0) {
                itemToggle(.location)
                LearnMoreLink(screen: SettingsID.detailsLocation.rawValue)
                    .font(.footnote)
            }
            .id(SettingsID.detailsLocation)
            if let location, location.access == .denied || location.access == .restricted {
                locationAccessRows(location.access)
            }
        } header: {
            Text(
                String(
                    localized: "Details in each photo: Location", defaultValue: "Location", table: "Honesty", bundle: .module,
                    comment: "Section header above the Location switch on Details in Each File (its own key: Location is also the switch's name)."))
        }
    }

    /// The switches about time, together: when the file was made, to what precision and in which
    /// time zone, then Neutral File Names, which keeps the date and time out of file names.
    private var dateAndTimeSection: some View {
        Section {
            ForEach(Self.dateAndTimeItems(outside: settings.itemsOutsideRemoveAll), id: \.self) { item in
                itemToggle(item)
            }
            neutralFileNamesToggle
        } header: {
            Text("Date and Time", tableName: "Honesty", bundle: .module, comment: "Section header on Details in Each File, above Date and Time Taken, Sub-Second Time, Time Zone and Neutral File Names. Approved by the maintainer, 2026-12-25. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// One switch per other optional item, each with what turning it off costs, and the copyright
    /// line's text under its switch while that is on.
    private var itemsSection: some View {
        Section {
            ForEach(Self.otherItems(outside: settings.itemsOutsideRemoveAll), id: \.self) { item in
                itemToggle(item)
                if item == .nameAndCopyright, settings.metadata.isOn(item) {
                    CopyrightLineField(settings: settings)
                }
            }
        } header: {
            Text("Other Details", tableName: "Honesty", bundle: .module, comment: "Section header on Details in Each File, above the switches for the optional details other than Location and those under Date and Time. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// Neutral File Names (issue #133; docs/design/release-1.1.md, section 8): every name the app
    /// gives a file random, also when the file holds its date and time. It is not a detail in the
    /// file, so it is shown whether Date and Time Taken is on or off, and Remove All Optional Details
    /// leaves it as it is. Its explanation is string 292, which says the app names its saves to
    /// Photos and that Photos may show or keep its own name (plan, 4.5, row R7).
    private var neutralFileNamesToggle: some View {
        ExplainedToggle(
            isOn: Binding(get: { settings.neutralFileNames }, set: { settings.setNeutralFileNames($0) }),
            title: Text(SettingsText.neutralFileNames),
            explanation: Text(
                "A copy's name includes the date and time only when the file itself holds them. With this on, every shared copy gets a random name, and the app gives each photo and video it saves to Photos a random name too. Photos may show or keep a name of its own.",
                tableName: "Honesty", bundle: .module,
                comment: "Explains the Neutral File Names switch (issue #133, string 292). Photos is the system photo library app. Must not claim more than the English: the app gives the name; Photos may show or keep its own. Approved by the maintainer, 2026-12-23."))
        .settingsRow(.detailsNeutralFileNames)
    }

    /// The Preview in RAW Files switch (`MetadataSettings.writesRAWPreview`, issue #131): on by
    /// default and outside the master switch, because the preview is a picture, not a detail.
    private var rawPreviewSection: some View {
        Section {
            Toggle(
                isOn: Binding(
                    get: { settings.metadata.writesRAWPreview },
                    set: { settings.setWritesRAWPreview($0) })
            ) {
                SettingLabel(
                    title: Text(SettingsText.rawPreview),
                    explanation: Text(
                        "A small processed picture made from the same RAW data, so file browsers can show a thumbnail. Off: some apps may show none for a RAW file. The RAW data is the same either way.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Explains the Preview in RAW Files switch. RAW is a file format name. Must not claim more than the English: the preview is processed, the RAW data is not. Approved by the maintainer, 2026-12-24."))
            }
            .settingsRow(.detailsRAWPreview, learnMore: nil)
        }
    }

    /// The Note Unrecognized Entries switch (`NopeSettings.notesUnrecognizedEntries`; the
    /// maintainer's decisions of 2026-12-30): on by default. Off hides only the note after saving;
    /// the entry stays marked in What's in This Photo and What's in This Video.
    private var unrecognizedEntriesSection: some View {
        Section {
            Toggle(
                isOn: Binding(
                    get: { settings.notesUnrecognizedEntries },
                    set: { settings.setNotesUnrecognizedEntries($0) })
            ) {
                SettingLabel(
                    title: Text(SettingsText.noteUnrecognizedEntries),
                    explanation: Text(
                        "After saving, says when a file holds an entry Photivra Nope Camera doesn't recognize, once for each new entry. The entry is marked in What's in This Photo and What's in This Video either way.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Explains the Note Unrecognized Entries switch. What's in This Photo and What's in This Video are the names of the app's own screens; use their translations. Must not claim more than the English. Approved by the maintainer, 2026-12-30."))
            }
            .settingsRow(.detailsNoteUnrecognizedEntries, learnMore: nil)
        }
    }

    /// The Color Space Tags switch (`MetadataSettings.writesColorSpaceTags`): on by default and
    /// outside the master switch, like Preview in RAW Files. The color profile is not part of it.
    private var colorSpaceTagsSection: some View {
        Section {
            Toggle(
                isOn: Binding(
                    get: { settings.metadata.writesColorSpaceTags },
                    set: { settings.setWritesColorSpaceTags($0) })
            ) {
                SettingLabel(
                    title: Text(SettingsText.colorSpaceTags),
                    explanation: Text(
                        "The tags that name the color space and the order of the color channels in HEIF and JPEG copies. Off: the app doesn't add them, though the photo file standard asks for them. The color profile is always saved.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Explains the Color Space Tags switch. Approved by the maintainer, 2026-12-28. HEIF and JPEG are file format names. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release."))
            }
            .settingsRow(.detailsColorSpaceTags, learnMore: nil)
        }
    }

    /// The LUT Name switch (plan decision PS8): off by default and outside the master
    /// switch, like Sign Each File. A style's name is the person's own text, so it goes into a
    /// file's Content Credentials only while this is on.
    private var pictureStyleNameSection: some View {
        Section {
            Toggle(
                isOn: Binding(
                    get: { settings.metadata.namesPictureStyle },
                    set: { settings.setNamesPictureStyle($0) })
            ) {
                SettingLabel(
                    title: Text(SettingsText.pictureStyleName),
                    explanation: Text(
                        "Names the LUT in use in the Content Credentials when Sign Each File is on, and in the RAW file when LUT in RAW Files is on. Off, they say only that a LUT was applied. A unique name can link your photos and videos to each other and to your device.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Explains the LUT Name switch. Content Credentials is the name of the signature standard; Sign Each File is a switch in Settings. Must not claim more than the English. LUT in RAW Files is a switch in Settings. Approved by the maintainer, 2026-12-24."))
            }
            .settingsRow(.detailsPictureStyleName, learnMore: nil)
        }
    }

    /// The items every file keeps, each locked with its reason.
    private var lockedSection: some View {
        Section {
            ForEach(LockedMetadataItem.allCases, id: \.self) { item in
                HStack {
                    SettingLabel(title: Text(Self.title(of: item)), explanation: Text(Self.explanation(of: item)))
                    Spacer()
                    Image(systemName: "lock.fill")
                        .foregroundStyle(CameraStyle.secondaryText)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text("Locked", tableName: "Honesty", bundle: .module, comment: "VoiceOver: this detail is always saved and can't be turned off. Honesty wording: a fluent speaker must review every translation before release."))
            }
        } header: {
            Text(SettingsText.alwaysSaved)
                .id(SettingsID.detailsAlwaysSaved)
                .accessibilityIdentifier(SettingsID.detailsAlwaysSaved.rawValue)
        } footer: {
            Text(
                "Except for the version numbers, a photo can't be opened or shown correctly without these. They describe the file and the camera's sensor and color, not you.",
                tableName: "Honesty", bundle: .module, comment: "Explains why the locked details are always saved. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release. Don't say these details can't identify a device or link photos: whether any value differs between two devices of the same model hasn't been checked. Approved by the maintainer, 2026-12-28.")
        }
    }

    /// The settings row's value: "Fewest Details", "Custom, Location On" or "Custom", so the list
    /// answers whether a location is written without opening the page. "Fewest Details" replaced
    /// "Required Only" in 1.2, because Lens Correction Instructions is kept outside the master
    /// switch; "Required Only" (string 420, decision 108) had replaced "All Optional Removed" so
    /// that the title and the value fit on one line of a 402-point iPhone at the default size
    /// (issue #220, finding 3.4).
    ///
    /// - Parameter metadata: The metadata settings.
    /// - Returns: The summary text.
    static func summary(of metadata: MetadataSettings) -> Text {
        if metadata.removesAllOptionalDetails {
            Text(
                "Fewest Details", tableName: "Honesty", bundle: .module,
                comment: "Row value: the master switch is on, so no optional detail from the list is saved; the separate switches (Lens Correction Instructions, Noise Data, Preview in RAW Files, Color Space Tags) may still add theirs. Replaces \"Required Only\" (the maintainer's decision of 2026-12-21); must not say more than it. Approved by the maintainer, 2026-12-21.")
        } else if metadata.isOn(.location) {
            Text("Custom, Location On", tableName: "Honesty", bundle: .module, comment: "Value of the Details in Each File row in Settings: the details are chosen one by one, and Location is on, so photos include where they were taken. One whole value, not Custom joined to another phrase; use the translations of Custom and Location On. Honesty wording: a fluent speaker must review every translation before release.")
        } else {
            Text("Custom", tableName: "Honesty", bundle: .module, comment: "Settings row value: the person chose the optional details one by one. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// An optional item's name.
    ///
    /// - Parameter item: The item.
    /// - Returns: A localized title from `Honesty.xcstrings`.
    nonisolated static func title(of item: MetadataItem) -> LocalizedStringResource {
        switch item {
        case .location: LocalizedStringResource("Location", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: where the photo was taken. Honesty wording: a fluent speaker must review every translation before release.")
        case .dateAndTime: LocalizedStringResource("Date and Time Taken", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item. Honesty wording: a fluent speaker must review every translation before release.")
        case .subSecondTime: LocalizedStringResource("Sub-Second Time", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: fractions of a second in the time taken. Honesty wording: a fluent speaker must review every translation before release.")
        case .timeZone: LocalizedStringResource("Time Zone", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item. Honesty wording: a fluent speaker must review every translation before release.")
        case .cameraMakeAndModel: LocalizedStringResource("Camera Make and Model", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: which device took the photo. Honesty wording: a fluent speaker must review every translation before release.")
        case .lensMakeAndModel: LocalizedStringResource("Lens Make and Model", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: which lens took the photo. Honesty wording: a fluent speaker must review every translation before release.")
        case .exactCameraModel: LocalizedStringResource("Exact Model for RAW Editors", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: the exact device model, used by RAW editing apps to pick a color profile. RAW is a file format name. Honesty wording: a fluent speaker must review every translation before release.")
        case .lensCorrections: LocalizedStringResource("Lens Correction Instructions", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: instructions editors can use to correct the lens's vignetting (darker corners). Honesty wording: a fluent speaker must review every translation before release.")
        case .noiseData: LocalizedStringResource("Noise Data", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: the figures iOS writes into a RAW file about the noise in it. Approved by the maintainer, 2026-12-24.")
        case .exposureSettings: LocalizedStringResource("Exposure Settings", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: shutter speed, ISO, aperture and focal length. Honesty wording: a fluent speaker must review every translation before release.")
        case .systemVersion: LocalizedStringResource("iOS Version", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: the operating system version. iOS is a product name; keep it unchanged. Honesty wording: a fluent speaker must review every translation before release.")
        case .makerNotes: LocalizedStringResource("Maker Notes", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: the camera maker's private notes in the file. Honesty wording: a fluent speaker must review every translation before release.")
        case .nameAndCopyright: LocalizedStringResource("Copyright Line", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: a line of text the person enters, such as © and their name, written into each file. Approved by the maintainer, 2026-12-26. Honesty wording: a fluent speaker must review every translation before release.")
        case .appNameAndVersion: LocalizedStringResource("App Name and Version", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item: records that the app made the file. Honesty wording: a fluent speaker must review every translation before release.")
        case .viewingEnvironment: LocalizedStringResource("Room Light", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Metadata item, for videos: the light of the room a video is meant to be seen in, which iOS writes into a ProRes video. Approved by the maintainer, 2026-12-30.")
        }
    }

    /// What an optional item is for, and what turning it off costs (`docs/PRIVACY.md`).
    ///
    /// - Parameter item: The item.
    /// - Returns: A localized explanation from `Honesty.xcstrings`.
    static func explanation(of item: MetadataItem) -> LocalizedStringResource {
        switch item {
        case .location: LocalizedStringResource("Latitude, longitude and altitude, while the camera is open. Off: nothing is lost.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What the Location item writes into each photo, and what turning it off costs. Must not claim more than the English.")
        case .dateAndTime: LocalizedStringResource("Off: Photos sorts it by the date it was saved instead.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What turning off the date costs. Photos is the system photo library app. Honesty wording: a fluent speaker must review every translation before release.")
        case .subSecondTime: LocalizedStringResource("Off: nothing visible changes.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What turning off a metadata item costs: nothing the person can see. Honesty wording: a fluent speaker must review every translation before release.")
        case .timeZone: LocalizedStringResource("Off: the file's local time can't be converted to other time zones.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What turning off the time zone costs. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-23.")
        case .cameraMakeAndModel: LocalizedStringResource("Off: the file doesn't name the device.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What turning off the camera model costs. Honesty wording: a fluent speaker must review every translation before release. Says what the file holds, not what software can infer from it. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        case .lensMakeAndModel: LocalizedStringResource("Off: the file doesn't name the lens.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What turning off the lens model costs. Honesty wording: a fluent speaker must review every translation before release. Says what the file holds, not what software can infer from it. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        case .exactCameraModel: LocalizedStringResource("Off: some RAW editors can't choose their color profile for this camera and use the file's own color data instead. The DNG standard requires this item, so Photivra Nope Camera writes a generic value instead.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What turning off the exact model costs. RAW and DNG are file format names. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release.")
        case .lensCorrections: LocalizedStringResource("Hold values for this camera's lens, which might help link your RAW files. Off: editors can't use them to correct vignetting (darker corners). The RAW's pixels are never corrected either way.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why lens correction instructions are off by default, and what turning them off costs. Must not claim more than the English: it is not known whether the values identify a device. Honesty wording: a fluent speaker must review every translation before release. Scoped to the RAW: on a lens without RAW the device may correct its processed file. \"Them\" is the Lens Correction Instructions. Approved by the maintainer, 2026-12-25.")
        case .noiseData: LocalizedStringResource("The figures iOS gives for the noise in a RAW file. Off: RAW editors can't use them to set their noise reduction. The RAW's pixels are the same either way.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What the Noise Data item is, and what turning it off costs. RAW is a file format name. Must not claim more than the English. Approved by the maintainer, 2026-12-24.")
        case .exposureSettings: LocalizedStringResource("Shutter speed, ISO, aperture and focal length. Off: you can't see later how the photo was taken.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What the exposure settings are, and what turning them off costs. Honesty wording: a fluent speaker must review every translation before release.")
        case .systemVersion: LocalizedStringResource("Off: nothing visible changes.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What turning off a metadata item costs: nothing the person can see. Honesty wording: a fluent speaker must review every translation before release.")
        case .makerNotes: LocalizedStringResource("Hold the time since the device restarted and IDs for each photo, which can link your photos. Off: nothing visible changes.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What maker notes contain, and what turning them off costs. Honesty wording: a fluent speaker must review every translation before release.")
        case .nameAndCopyright: LocalizedStringResource("Writes the text you enter into every photo and video you save, or nothing while it's empty. Usually ©, the year and your name. It can link your files to you. Off: nothing is lost.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What the Copyright Line switch does, and what turning it off costs. Must not claim more than the English: the app only writes the text, and doesn't register or protect a copyright. Approved by the maintainer, 2026-12-26. Honesty wording: a fluent speaker must review every translation before release.")
        case .appNameAndVersion: LocalizedStringResource("Off: the file doesn't name the app that made it.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What turning off the app name costs. Honesty wording: a fluent speaker must review every translation before release. Says what the file holds; Photos keeps its own record of which app added a photo. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        case .viewingEnvironment: LocalizedStringResource("The room light a ProRes video is meant to be seen in. Off: only iOS's standard value is kept, and the app asks before keeping a video with any other. On: saved as iOS writes it.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "What the Room Light item is, what off keeps and what on saves. ProRes is a video format name. The standard value is one fixed value iOS writes into every such video. Must not claim more than the English. Approved by the maintainer, 2026-12-30.")
        }
    }

    /// A locked item's name.
    ///
    /// - Parameter item: The item.
    /// - Returns: A localized title from `Honesty.xcstrings`.
    static func title(of item: LockedMetadataItem) -> LocalizedStringResource {
        switch item {
        case .imageLayout: LocalizedStringResource("Image Size and Layout", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Locked metadata item: image size, bit depth, compression and data layout. Honesty wording: a fluent speaker must review every translation before release.")
        case .colorFilterPattern: LocalizedStringResource("Color Filter Pattern", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Locked metadata item: the sensor's red, green and blue pixel pattern. Honesty wording: a fluent speaker must review every translation before release.")
        case .blackAndWhiteLevels: LocalizedStringResource("Black and White Levels", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Locked metadata item. Honesty wording: a fluent speaker must review every translation before release.")
        case .colorCalibration: LocalizedStringResource("Color Data and White Balance", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Locked metadata item: color matrices and the as-shot white balance. Honesty wording: a fluent speaker must review every translation before release.")
        case .dngVersion: LocalizedStringResource("DNG Version", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Locked metadata item. DNG is a file format name. Honesty wording: a fluent speaker must review every translation before release.")
        case .orientation: LocalizedStringResource("Orientation", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Locked metadata item: which way up the photo is. Honesty wording: a fluent speaker must review every translation before release.")
        case .colorProfile: LocalizedStringResource("Color Profile (HEIF and JPEG)", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Locked metadata item. HEIF and JPEG are file format names. Honesty wording: a fluent speaker must review every translation before release.")
        case .versionNumbers: LocalizedStringResource("Version Numbers (HEIF and JPEG)", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Always saved: the version numbers of the photo file standard (Exif) in HEIF and JPEG files. HEIF and JPEG are file format names. Approved by the maintainer, 2026-12-28. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// Why a locked item can't be removed (`docs/PRIVACY.md`, "Locked").
    ///
    /// - Parameter item: The item.
    /// - Returns: A localized explanation from `Honesty.xcstrings`.
    static func explanation(of item: LockedMetadataItem) -> LocalizedStringResource {
        switch item {
        case .imageLayout: LocalizedStringResource("Without it, the file can't be read at all.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why the image size and layout are always saved. Honesty wording: a fluent speaker must review every translation before release.")
        case .colorFilterPattern: LocalizedStringResource("Tells editors which pixels are red, green and blue. Without it, the RAW has no color.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why the color filter pattern is always saved. RAW is a file format name. Honesty wording: a fluent speaker must review every translation before release.")
        case .blackAndWhiteLevels: LocalizedStringResource("Without them, shadows and highlights come out wrong.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why the black and white levels are always saved. Honesty wording: a fluent speaker must review every translation before release.")
        case .colorCalibration: LocalizedStringResource("Without them, colors are wrong.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why the color data and white balance are always saved. Honesty wording: a fluent speaker must review every translation before release.")
        case .dngVersion: LocalizedStringResource("Required by the DNG standard. Editors refuse the file without it.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why the DNG version is always saved. DNG is a file format name. Honesty wording: a fluent speaker must review every translation before release.")
        case .orientation: LocalizedStringResource("Without it, the photo shows sideways or upside down.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why the orientation is always saved. Honesty wording: a fluent speaker must review every translation before release.")
        case .colorProfile: LocalizedStringResource("Without it, colors look washed out or oversaturated.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why the color profile is always saved. Honesty wording: a fluent speaker must review every translation before release.")
        case .versionNumbers: LocalizedStringResource("Two numbers the photo file standard asks for. A photo opens without them.", table: "Honesty", bundle: .atURL(Bundle.module.bundleURL), comment: "Why the version numbers are always saved. Must not claim that a photo needs them to open. Approved by the maintainer, 2026-12-28. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }
}

/// A setting's name with its explanation below it, both wrapping onto as many lines as the
/// text size needs.
struct SettingLabel: View {
    /// The setting's name.
    let title: Text

    /// What the setting does, and what turning it off costs.
    let explanation: Text

    /// Creates the label.
    ///
    /// - Parameters:
    ///   - title: The setting's name.
    ///   - explanation: What the setting does, and what turning it off costs.
    init(title: Text, explanation: Text) {
        self.title = title
        self.explanation = explanation
    }

    /// The name above the explanation.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            title
            explanation
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
