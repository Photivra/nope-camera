import NopeCore
import SwiftUI

/// A page of Help, pushed onto the navigation stack that shows Help (`docs/design/manual-1.1.md`,
/// sections 3 and 20.1). The host registers its destinations once, with
/// ``SwiftUICore/View/manualDestinations(_:)``.
enum ManualPage: Hashable {
    /// Help's home page.
    case home
    /// A task group's page.
    case group(String)
    /// A topic, at a heading or at its top.
    case topic(ManualTopicID, anchor: String?)
    /// The A to Z.
    case index
}

extension EnvironmentValues {
    /// What this device and screen offer, which decides the settings Help search lists, the
    /// Open in Settings buttons, and which topics are about a feature the device lacks. The host
    /// of Help sets it as Settings computes it.
    @Entry var manualAvailability = SettingsSearch.Availability()

    /// The screen identifier whose "?" or Learn More opened the topic at the root of Help, or
    /// `nil` when Help was opened at its home page (5.2): such a topic has the All Help Topics row,
    /// and no button for the setting it was opened from.
    @Entry var manualOpenedFrom: String?

    /// How Help draws a picture of the manual (``ManualImageProvider``). Without a provider from
    /// the host, which decodes the bundled files (``ManualImageProvider/bundled(decode:)``), each
    /// picture draws its alternative text.
    @Entry public var manualImages = ManualImageProvider.none
}

extension SettingsSearch.Availability {
    /// What this device offers, from the camera's capabilities, as Settings computes it: the
    /// availability Help is drawn with outside Settings (``ManualReader`` and the topics the
    /// camera's sheets open), so a topic says the device lacks its feature only when it does.
    ///
    /// - Parameters:
    ///   - camera: The camera, for this device's capabilities, or `nil`.
    ///   - presets: The saved presets, or `nil` where there are none (the Lock Screen camera).
    ///   - offersLiveActivity: Whether the Live Activity switch is offered.
    ///   - offersKeepScreenOn: Whether Keep Screen On is offered.
    ///   - offersAssistantAccessPage: Whether the Assistant Access page can be opened.
    ///   - canPairAppleWatch: Whether an Apple Watch can be paired with this device.
    /// - Returns: The availability, without the Help row.
    @MainActor
    static func device(
        _ camera: CameraModel?, presets: SettingsPresets?, offersLiveActivity: Bool,
        offersKeepScreenOn: Bool = true, offersAssistantAccessPage: Bool = true, canPairAppleWatch: Bool = false
    ) -> Self {
        let lenses = camera?.capabilities?.lenses ?? []
        let supportsBayerRAW = camera?.capabilities?.supportsBayerRAW ?? true
        return Self(
            hasPresets: presets != nil,
            offersPhotoSize: !PhotoSizeSettingsView.lensesWithChoices(lenses).isEmpty,
            hasFrontCamera: camera?.capabilities?.hasFrontCamera ?? true,
            offersLocation: camera?.location != nil,
            offersProcessedMarker: !supportsBayerRAW || lenses.contains { !$0.supportsBayerRAW },
            offersDistortionCorrection: Self.offersDistortionCorrection(on: lenses),
            offersLiveActivity: offersLiveActivity,
            offersAstro: camera?.deviceOffersAstro ?? false,
            offersKeepScreenOn: offersKeepScreenOn,
            offersPinch: LensPinch.isOffered(on: lenses),
            offersAssistantAccessPage: offersAssistantAccessPage,
            offersShutterSoundRow: camera?.capabilities?.allowsSilentCapture ?? true,
            offersLightMeter: camera?.manual.isSupported ?? true,
            offersPhotoDrives: camera?.video.drives.isSupported ?? false,
            offersOpticalStabilization: Self.offersOpticalStabilization(on: lenses),
            offersCameraControl: camera?.captureControls.isSupported ?? false,
            offersTooCloseHint: Self.offersTooCloseHint(on: lenses),
            offersLensFocalLengths: LensFocalLength.isOffered(on: lenses)
        )
        .withVideo(
            camera.flatMap { $0.videoChoices($0.video.settings) }, canPairAppleWatch: canPairAppleWatch,
            offersDrives: camera?.video.drives.isSupported ?? false,
            hasReservedStorage: camera?.video.reservedStorage != nil,
            runsOverLockScreen: camera?.video.runsOverLockScreen ?? false,
            reportsFlicker: lenses.contains(where: \.reportsFlicker),
            smoothsFocus: Self.offersSmoothFocus(on: lenses),
            withoutUncompressedSound: camera?.video.sound.formatsWithoutUncompressedSound ?? [],
            showsMonitorPicture: CleanMonitorRule.isOffered(),
            switchesLowLightNoiseReduction: LowLightNoiseReductionRule.isOffered())
    }
}

/// Finds a picture of the manual by its file name, for ``ManualFigure``.
///
/// The app's pictures are in the module's `Manual/images/` folder, written by group MP's capture
/// script (`docs/design/manual-1.1.md`, 11.2). A Debug launch argument can give pictures of its
/// own (``ManualReader``), so the picture states can be tested before any picture is captured.
public struct ManualImageProvider: Sendable {
    /// The picture for a file name, or `nil` when there is none.
    public let image: @MainActor @Sendable (String) -> Image?

    /// Creates a provider.
    ///
    /// - Parameter image: Returns the picture for a file name, such as `camera-lens-row.heic`, or
    ///   `nil` when it can't be shown; called on the main actor.
    public init(image: @escaping @MainActor @Sendable (String) -> Image?) {
        self.image = image
    }

    /// No pictures: each figure draws its alternative text in their place (20.1).
    public static let none = ManualImageProvider { _ in nil }

    /// The pictures bundled with the app: a file of the module's resources, drawn as `decode`
    /// makes it, or `nil` when the file is missing or `decode` can't read it, so its alternative
    /// text is drawn instead (20.1).
    ///
    /// The host decodes the file. `Image(_:bundle:)` didn't find the loose HEIC files of
    /// `Manual/images/`, and the figure drew as an empty black square (item 43 of the 1.1 bug
    /// list), while `UIImage` read the same file (780 by 132 pixels for
    /// `camera-format-status.heic`, iOS 27.2 Simulator). This module imports SwiftUI
    /// only, so the app gives the decoder, for example
    /// `ManualImageProvider.bundled { url in UIImage(contentsOfFile: url.path)?.cgImage.map { Image(decorative: $0, scale: 2) } }`.
    ///
    /// - Parameter decode: Returns the picture of a bundled file's URL, or `nil` when it can't be
    ///   read; called on the main actor.
    /// - Returns: The provider.
    public static func bundled(decode: @escaping @MainActor @Sendable (URL) -> Image?) -> ManualImageProvider {
        ManualImageProvider { name in bundledFile(named: name).flatMap(decode) }
    }

    /// The URL of a picture of the manual in the module's resources, at their root (as the build
    /// copies them) or in `images/`, or `nil` when there is no such file.
    ///
    /// - Parameter name: The file name, such as `camera-lens-row.heic`.
    /// - Returns: The file's URL, or `nil`.
    public static func bundledFile(named name: String) -> URL? {
        Bundle.module.url(forResource: name, withExtension: nil)
            ?? Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "images")
    }
}

/// The manual the app bundles, decoded once, the first time Help needs it, and kept while the app
/// runs (20.1, "Loading").
@MainActor
enum ManualLibrary {
    /// The bundled manual, or `nil` when its file is missing or can't be read.
    static let bundled: Manual? = bundledData().flatMap(decode)

    /// The bytes of the bundled file: `manual.json` in the module's localized resources.
    ///
    /// - Returns: The bytes, or `nil` when the file is missing.
    nonisolated static func bundledData() -> Data? {
        let bundle = Bundle.module
        let url =
            bundle.url(forResource: "manual", withExtension: "json")
            ?? bundle.url(forResource: "manual", withExtension: "json", subdirectory: "Manual")
        return url.flatMap { try? Data(contentsOf: $0) }
    }

    /// Decodes a manual's file.
    ///
    /// - Parameter data: The file's bytes.
    /// - Returns: The manual, or `nil` when the bytes aren't a manual this version reads.
    nonisolated static func decode(_ data: Data) -> Manual? {
        try? Manual.decode(from: data)
    }
}

extension SettingsSearch.Availability {
    /// Whether this device has a capability a topic needs (`Manual/Topic/needs`): a property of
    /// the availability, by its name.
    ///
    /// - Parameter need: The property's name, such as `offersAstro`.
    /// - Returns: Its value; `true` for a name that isn't a property, so that a topic is never
    ///   marked as missing for a name the check (`scripts/check-manual.sh`) would refuse.
    func has(_ need: String) -> Bool {
        switch need {
        case "hasPresets": hasPresets
        case "offersPhotoSize": offersPhotoSize
        case "hasFrontCamera": hasFrontCamera
        case "offersLocation": offersLocation
        case "offersProcessedMarker": offersProcessedMarker
        case "offersDistortionCorrection": offersDistortionCorrection
        case "offersLiveActivity": offersLiveActivity
        case "offersAstro": offersAstro
        case "offersKeepScreenOn": offersKeepScreenOn
        case "offersPinch": offersPinch
        case "offersAssistantAccessPage": offersAssistantAccessPage
        case "offersRateOrReview": offersRateOrReview
        case "offersHelp": offersHelp
        case "offersPictureStyles": offersPictureStyles
        case "hasPictureStyles": hasPictureStyles
        case "offersVideo": offersVideo
        case "offersSlowMotion": offersSlowMotion
        case "offersDrives": offersDrives
        case "offersPhotoDrives": offersPhotoDrives
        case "offersReservedStorage": offersReservedStorage
        case "offersWatchHaptics": offersWatchHaptics
        case "offersVideoSmoothFocus": offersVideoSmoothFocus
        case "offersLowLightNoiseReduction": offersLowLightNoiseReduction
        case "offersOpticalStabilization": offersOpticalStabilization
        case "offersCameraControl": offersCameraControl
        case "offersTooCloseHint": offersTooCloseHint
        case "offersLensFocalLengths": offersLensFocalLengths
        case "offersFlickerHint": offersFlickerHint
        case "offersCleanMonitor": offersCleanMonitor
        default: true
        }
    }

    /// The capabilities of a manual's topics that this device lacks, for `ManualSearch`.
    ///
    /// - Parameter manual: The manual.
    /// - Returns: The names of the needs this device doesn't have.
    func lacking(in manual: Manual) -> Set<String> {
        Set(manual.topics.compactMap(\.needs).filter { !has($0) })
    }

    /// Whether this device lacks a topic's feature.
    ///
    /// - Parameter topic: The topic.
    /// - Returns: `true` when the topic needs a capability the device doesn't have.
    func lacks(_ topic: Manual.Topic) -> Bool {
        topic.needs.map { !has($0) } ?? false
    }
}

extension View {
    /// Registers the pages of Help on the navigation stack the view is in. Call it once, on the
    /// root of the stack that shows Help.
    ///
    /// - Parameter manual: The manual.
    func manualDestinations(_ manual: Manual) -> some View {
        navigationDestination(for: ManualPage.self) { page in
            ManualPageView(manual: manual, page: page)
                .nightBarBack()
        }
    }
}

/// One page of Help.
struct ManualPageView: View {
    /// The manual.
    let manual: Manual

    /// The page.
    let page: ManualPage

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - manual: The manual.
    ///   - page: The page.
    init(manual: Manual, page: ManualPage) {
        self.manual = manual
        self.page = page
    }

    /// The page's view; a group or topic that isn't in the file shows Help's home page.
    var body: some View {
        switch page {
        case .home:
            ManualHomeView(manual: manual)
        case .group(let id):
            if let group = manual.group(id) {
                ManualGroupView(manual: manual, group: group)
            } else {
                ManualHomeView(manual: manual)
            }
        case .topic(let id, let anchor):
            if let topic = manual.topic(id) {
                ManualTopicView(manual: manual, topic: topic, anchor: anchor)
            } else {
                ManualHomeView(manual: manual)
            }
        case .index:
            ManualIndexView(manual: manual)
        }
    }
}

/// Help's home page (`docs/design/manual-1.1.md`, 3.1 and 20.1): the search field, Start here,
/// the task groups under "What do you want to do?", the A to Z, and at the foot Quick Start and
/// the sentence that says Help works without a connection.
///
/// While searching, the results take the place of the list (``ManualSearchResults``). The search
/// text is view state only: it is gone when the page leaves the stack or Help closes, and when
/// Night Mode changes (4.4).
struct ManualHomeView: View {
    /// The manual.
    let manual: Manual

    /// The search text.
    @State private var searchText: String

    /// Whether Night Mode is on, which clears the search.
    @Environment(\.isNightMode) private var isNightMode

    /// Whether the guide is shown.
    @State private var showsGuide = false

    /// Creates the home page.
    ///
    /// - Parameters:
    ///   - manual: The manual.
    ///   - searchText: The search to show at first; none by default.
    init(manual: Manual, searchText: String = "") {
        self.manual = manual
        _searchText = State(initialValue: searchText)
    }

    /// The list, or the results of a search.
    var body: some View {
        Group {
            if ManualSearch.words(of: searchText).isEmpty {
                list
            } else {
                ManualSearchResults(manual: manual, query: searchText)
            }
        }
        .navigationTitle(Text(ManualText.help))
        .navigationBarTitleDisplayMode(.inline)
        .modifier(ManualSearchField(text: $searchText))
        .onChange(of: isNightMode) { _, _ in searchText = "" }
        .guideSheet(isPresented: $showsGuide, lenses: [])
    }

    /// Start here, the groups, the A to Z and the foot.
    private var list: some View {
        NopeForm {
            if let start = manual.groups.first(where: { $0.id == Self.startHere }) {
                Section {
                    ForEach(start.topics.compactMap(manual.topic), id: \.id) { topic in
                        ManualTopicRow(topic: topic)
                    }
                } header: {
                    Text(verbatim: start.title)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            let groups = manual.groups.filter { $0.id != Self.startHere }
            if !groups.isEmpty {
                Section {
                    ForEach(groups) { group in
                        NavigationLink(value: ManualPage.group(group.id)) {
                            ManualRowLabel(
                                title: Text(verbatim: group.title),
                                lines: [group.subtitle.isEmpty ? nil : Text(verbatim: group.subtitle)])
                        }
                        .accessibilityIdentifier("help.group.\(group.id)")
                    }
                } header: {
                    Text(ManualText.whatDoYouWantToDo)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            Section {
                NavigationLink(value: ManualPage.index) {
                    ManualRowLabel(title: Text(ManualText.aToZ), lines: [Text(ManualText.everyFeature)])
                }
                .accessibilityIdentifier("help.aToZ")
            }
            Section {
                ManualGuideRow { showsGuide = true }
            } footer: {
                Text(ManualText.foot(version: Self.appVersion))
                    .accessibilityIdentifier("help.foot")
            }
        }
    }

    /// The identifier of the Start here group, whose topics the home page lists itself.
    static let startHere = "start-here"

    /// The app's version, which the file was built for: the bundle's `CFBundleShortVersionString`.
    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}

/// The row "Quick Start", with "A short tour of the camera" under it (issue #237, decision 123):
/// opens the guide, as the row of Settings › More does.
struct ManualGuideRow: View {
    /// Opens the guide.
    let action: () -> Void

    /// Creates the view.
    ///
    /// - Parameter action: Opens the guide.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// The row.
    var body: some View {
        Button(action: action) {
            ManualRowLabel(title: Text(SettingsText.howToUse), lines: [Text(ManualText.shortTour)], showsChevron: true)
        }
        .foregroundStyle(.primary)
        .accessibilityHint(Text(GuideText.opensGuide))
        .accessibilityIdentifier("help.howToUse")
    }
}

/// A topic's row in a list: its title and summary, and, for a feature this device lacks, the line
/// "Not on this iPhone".
struct ManualTopicRow: View {
    /// The topic.
    let topic: Manual.Topic

    /// What the device offers.
    @Environment(\.manualAvailability) private var availability

    /// Creates the view.
    ///
    /// - Parameter topic: The topic.
    init(topic: Manual.Topic) {
        self.topic = topic
    }

    /// The row, which opens the topic.
    var body: some View {
        NavigationLink(value: ManualPage.topic(topic.id, anchor: nil)) {
            ManualRowLabel(
                title: Text(verbatim: topic.title),
                lines: [Text(verbatim: topic.summary), availability.lacks(topic) ? Text(ManualText.notOnThisDevice) : nil])
        }
        .accessibilityIdentifier("help.topic.\(topic.id.rawValue)")
    }
}

/// A row's words: the title, and under it lines in the footnote size and the secondary color,
/// read by VoiceOver as one element. Nothing is truncated at any text size.
struct ManualRowLabel: View {
    /// The first line.
    let title: Text

    /// The lines under it.
    let lines: [Text]

    /// Whether to draw a chevron, for a button row that opens something as a link row does.
    var showsChevron = false

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - title: The first line.
    ///   - lines: The lines under it; a `nil` line (an empty subtitle, a line that doesn't apply)
    ///     is left out.
    ///   - showsChevron: Whether to draw a chevron.
    init(title: Text, lines: [Text?], showsChevron: Bool = false) {
        self.title = title
        self.lines = lines.compactMap { $0 }
        self.showsChevron = showsChevron
    }

    /// The words.
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                title
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    line
                        .font(.footnote)
                        .foregroundStyle(CameraStyle.secondaryText)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if showsChevron {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CameraStyle.secondaryText)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Where ``ManualReader`` opens Help, read from the Debug launch argument `-NopeSimulatedHelp`.
public struct ReaderStart: Hashable, Sendable {
    /// Where Help opens.
    enum Place: Hashable, Sendable {
        /// The home page, with a search.
        case home(search: String)
        /// The A to Z.
        case index
        /// A topic pushed above the home page.
        case topic(ManualTopicID, anchor: String?)
        /// A topic at the root, as a "?" or Learn More on a screen opens it.
        case link(ManualTopicID, screen: String)
    }

    /// Where Help opens.
    let place: Place

    /// Reads a start from the Debug argument's value: `home`, `a-z`, `search:<text>`,
    /// `<topic id>`, `<topic id>#<anchor>`, or `link:<topic id>` (as from a "?").
    ///
    /// - Parameter value: The argument's value.
    public init(argument value: String) {
        if value == "home" || value.isEmpty {
            place = .home(search: "")
        } else if value == "a-z" {
            place = .index
        } else if value.hasPrefix("search:") {
            place = .home(search: String(value.dropFirst("search:".count)))
        } else if value.hasPrefix("link:") {
            place = .link(ManualTopicID(rawValue: String(value.dropFirst("link:".count))), screen: "debug")
        } else {
            let parts = value.split(separator: "#", maxSplits: 1).map(String.init)
            place = .topic(ManualTopicID(rawValue: parts[0]), anchor: parts.count > 1 ? parts[1] : nil)
        }
    }
}

/// Help as a sheet of its own, in its own navigation stack, with Done: how the Debug launch
/// argument `-NopeSimulatedHelp` shows it over the camera until group ML adds Help's entry points
/// (`docs/design/manual-1.1.md`, 20.8; `docs/TESTING.md`, "The manual").
///
/// It draws what Help draws inside Settings: the system's light or dark appearance, Night Mode's
/// red on black, Settings' availability for this device, and a setting opened from a topic in
/// Settings, over Help. It holds no rules of its own.
public struct ManualReader: View {
    /// The person's settings, for Night Mode and the settings a topic opens.
    private let settings: NopeSettings

    /// The camera, for this device's capabilities, or `nil`.
    private let camera: CameraModel?

    /// The saved presets, or `nil`.
    private let presets: SettingsPresets?

    /// Where Help opens.
    private let start: ReaderStart

    /// The manual, or `nil` when its file can't be read.
    private let manual: Manual?

    /// The pages pushed above the root.
    @State private var path: [ManualPage] = []

    /// Whether Settings is open over Help, at a setting a topic opened.
    @State private var showsSettings = false

    /// Where Settings is when it opens.
    @State private var settingsNavigation = SettingsNavigation()

    /// Whether Live Activities are offered, for the availability.
    @Environment(\.offersLiveActivity) private var offersLiveActivity

    /// Plays haptics on the Apple Watch, or `nil` where none can be paired, for the availability.
    @Environment(\.watchHapticTrial) private var watchHapticTrial

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Creates Help.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - camera: The camera, for this device's capabilities, or `nil`.
    ///   - presets: The saved presets, or `nil`.
    ///   - start: Where Help opens.
    ///   - file: The bytes of a manual's file to read in place of the bundled one (Debug
    ///     fixtures), or `nil` for the bundled file.
    @MainActor
    public init(
        settings: NopeSettings, camera: CameraModel?, presets: SettingsPresets?, start: ReaderStart, file: Data? = nil
    ) {
        self.settings = settings
        self.camera = camera
        self.presets = presets
        self.start = start
        manual = file.map(ManualLibrary.decode) ?? ManualLibrary.bundled
        if case .topic(let id, let anchor) = start.place {
            _path = State(initialValue: [.topic(id, anchor: anchor)])
        }
    }

    /// What this device offers, as Settings computes it.
    private var availability: SettingsSearch.Availability {
        SettingsSearch.Availability.device(
            camera, presets: presets, offersLiveActivity: offersLiveActivity, canPairAppleWatch: watchHapticTrial != nil)
    }

    /// Help, in its navigation stack.
    public var body: some View {
        NavigationStack(path: $path) {
            root
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        DoneButton { dismiss() }
                    }
                }
        }
        .environment(\.manualAvailability, availability)
        .environment(\.openSettingsAt, OpenSettingsAction { id in
            settingsNavigation.open(id)
            showsSettings = true
        })
        .sheet(isPresented: $showsSettings, onDismiss: { settingsNavigation.reset() }) {
            SettingsScreen(
                settings: settings, deviceSupportsBayerRAW: camera?.capabilities?.supportsBayerRAW ?? true,
                deviceHasFrontCamera: camera?.capabilities?.hasFrontCamera ?? true, location: camera?.location,
                lenses: camera?.capabilities?.lenses ?? [], presets: presets, camera: camera, navigation: settingsNavigation)
                .nightSheetStyle(settings.isNightModeOn)
                .screenAppearance(isNightMode: settings.isNightModeOn)
                .presentationBackground(NopeColor.pageStyle)
        }
        .nightModeStyle(settings.isNightModeOn)
        .screenAppearance(isNightMode: settings.isNightModeOn)
        .presentationBackground(NopeColor.pageStyle)
    }

    /// The first page.
    @ViewBuilder private var root: some View {
        if let manual {
            switch start.place {
            case .home, .topic:
                homeOrTopicRoot(manual, search: search(of: start.place))
            case .index:
                ManualIndexView(manual: manual)
                    .manualDestinations(manual)
            case .link(let id, let screen):
                if let topic = manual.topic(id) {
                    ManualTopicView(manual: manual, topic: topic, anchor: nil)
                        .manualDestinations(manual)
                        .environment(\.manualOpenedFrom, screen)
                } else {
                    homeOrTopicRoot(manual, search: "")
                }
            }
        } else {
            ManualUnreadableView()
        }
    }

    /// The home page at the root of the stack.
    ///
    /// - Parameters:
    ///   - manual: The manual.
    ///   - search: The search to show.
    private func homeOrTopicRoot(_ manual: Manual, search: String) -> some View {
        ManualHomeView(manual: manual, searchText: search)
            .manualDestinations(manual)
    }

    /// The search a start shows.
    ///
    /// - Parameter place: The start.
    /// - Returns: Its search text, or none.
    private func search(of place: ReaderStart.Place) -> String {
        if case .home(let search) = place { search } else { "" }
    }
}

/// What Help shows when its file can't be read (20.1): "Help Couldn't Be Opened", the line under
/// it, and Quick Start.
struct ManualUnreadableView: View {
    /// Whether the guide is shown.
    @State private var showsGuide = false

    /// Creates the view. It holds no state.
    init() {}

    /// The message and the guide's row.
    var body: some View {
        NopeForm {
            Section {
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    Text(ManualText.couldNotOpen)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text(ManualText.updateOrReadOnline)
                        .foregroundStyle(CameraStyle.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("help.unreadable")
            }
            Section {
                ManualGuideRow { showsGuide = true }
            }
        }
        .navigationTitle(Text(ManualText.help))
        .navigationBarTitleDisplayMode(.inline)
        .guideSheet(isPresented: $showsGuide, lenses: [])
    }
}
