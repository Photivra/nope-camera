import NopeCore
import SwiftUI
import UniformTypeIdentifiers

extension EnvironmentValues {
    /// The person's picture styles (issue #362), or `nil` where they aren't offered: the Lock
    /// Screen camera applies no style (plan decision PS22), and the LUTs row is hidden.
    @Entry public var pictureStyles: PictureStyles?

    /// A folder of the app's own, emptied at each launch, where the backup ZIP is made before the
    /// person saves it (plan section 4.6), or `nil` when export isn't offered.
    @Entry public var pictureStyleStaging: URL?
}

/// Settings > LUTs (issue #362, plan section 4.3): the style in use, the person's
/// styles (turn each on or off, rename, delete, reorder), importing .cube files with the system
/// Files picker, the backup export, and the two copy options, Tone Curve with LUTs and Also
/// Save Unmodified.
///
/// The rules are in `PictureStyleLibrary`, `PictureStyles` and `NopeSettings`; this view only
/// shows them. The app bundles no style (plan decision PS11): the list starts empty.
///
/// Privacy and safety (plan decision PS3): files come in only through the Files picker, read as
/// data with a size cap (``PictureStyleFileReader``) and validated by the package before
/// anything is kept. Messages count files by outcome and never show a file's name.
struct PictureStylesSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// The person's styles.
    let styles: PictureStyles

    /// Where the backup ZIP is made, or `nil` when export isn't offered.
    let staging: URL?

    /// What the page says about video, or `nil` where the camera offers none.
    let videoNote: PictureStyleVideoNote?

    /// Where Settings is, to scroll to a row search opened, or `nil`.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?
    /// Whether the app shows the swipe hint at all (its configuration, PS19): Show Swipe Hint is
    /// offered only then.
    @Environment(\.showsNoPictureStyleHint) private var showsNoPictureStyleHint

    /// Whether the Files picker is shown.
    @State private var isImporting = false

    /// The last import's outcome, shown in an alert until the person closes it.
    @State private var importSummary: PictureStyleImportSummary?

    /// The style being renamed, and the name being typed.
    @State private var renaming: PictureStyle?

    /// The name typed in the rename alert.
    @State private var newName = ""

    /// The backup ZIP waiting to be saved, while the save panel is shown.
    @State private var exportFile: URL?

    /// Whether the save panel for the backup is shown.
    @State private var isExporting = false

    /// Whether the backup couldn't be made.
    @State private var exportFailed = false

    /// Whether the backup ZIP is being made.
    @State private var isMakingBackup = false

    /// The types the Files picker offers: .cube tables, and the style settings file of a backup
    /// (plan section 4.6). A .cube file has no system type, so its extension names one.
    static let importTypes: [UTType] = [UTType(filenameExtension: PictureStyleName.cubeExtension) ?? .data, .json]

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - styles: The person's styles.
    ///   - staging: Where the backup ZIP is made, or `nil`.
    ///   - videoNote: What the page says about video, or `nil`.
    init(settings: NopeSettings, styles: PictureStyles, staging: URL?, videoNote: PictureStyleVideoNote?) {
        self.settings = settings
        self.styles = styles
        self.staging = staging
        self.videoNote = videoNote
    }

    /// The form.
    var body: some View {
        NopeForm {
            // With only the RAW saved, Photos shows no style: say first where the style goes, or
            // that none is used, with or without styles (issue #362).
            if !settings.savesDevelopedFormat {
                Section {
                    Text(PictureStyleHintCard.rawOnlyMessage(storesStyle: settings.save.storesPictureStyleInRAW))
                        .accessibilityIdentifier("settings.pictureStyles.rawOnly")
                }
            }
            // Nothing to choose until a style is imported (the maintainer's request of 2026-12-22).
            if !styles.library.styles.isEmpty { inUseSection }
            stylesSection
            filesSection
            if let videoNote { videoSection(videoNote) }
            optionsSection
        }
        .navigationTitle(Text(SettingsText.pictureStyles))
        .toolbar {
            if !styles.library.styles.isEmpty { EditButton() }
        }
        .modifier(SettingsScrollTarget(navigation: navigation, page: .pictureStyles))
        .fileImporter(
            isPresented: $isImporting, allowedContentTypes: Self.importTypes, allowsMultipleSelection: true
        ) { result in
            guard case .success(let urls) = result else { return }
            Task { importSummary = PictureStyleImportSummary(await PictureStyleFileReader.importFiles(at: urls, into: styles)) }
        }
        // The ZIP is deleted when the person cancels too: `onCompletion` isn't called then
        // (`fileMover(isPresented:file:onCompletion:onCancellation:)`).
        .fileMover(isPresented: $isExporting, file: exportFile, onCompletion: { _ in finishExport() }, onCancellation: { finishExport() })
        // .cube files another app opened in this one (issue #362): imported as picked files are,
        // with the same summary, then the copies iOS made are deleted. Files that arrive during
        // an import wait for it to end.
        .onChange(of: ScreenRequest.shared.pictureStylesCount, initial: true) { importOpenedFiles() }
        .onChange(of: styles.isImporting) { importOpenedFiles() }
        .alert(
            Text("Import Finished", bundle: .module, comment: "Title of the alert after the person imports LUT files."),
            isPresented: Binding(get: { importSummary != nil }, set: { if !$0 { importSummary = nil } }),
            presenting: importSummary
        ) { _ in
            Button(role: .cancel) {} label: { Text("OK", bundle: .module, comment: "Closes the import alert.") }
        } message: { summary in
            Text(Self.message(for: summary))
        }
        .alert(
            Text("Rename LUT", bundle: .module, comment: "Title of the alert that renames a LUT."),
            isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
            presenting: renaming
        ) { style in
            TextField(text: $newName) {
                Text("Name", bundle: .module, comment: "Placeholder of the text field that renames a LUT.")
            }
            Button(role: .cancel) {} label: { Text("Cancel", bundle: .module, comment: "Closes the rename alert without renaming.") }
            Button {
                styles.rename(style.id, to: newName)
            } label: {
                Text("Rename", bundle: .module, comment: "Renames the LUT to the typed name.")
            }
        }
        .alert(
            Text("The Backup Couldn't Be Made", bundle: .module, comment: "Title of the alert when the LUT backup ZIP couldn't be made."),
            isPresented: $exportFailed
        ) {
            Button(role: .cancel) {} label: { Text("OK", bundle: .module, comment: "Closes the export alert.") }
        } message: {
            Text("Try again. If there isn't enough free space on this device, free some first.", bundle: .module, comment: "Message of the alert when the LUT backup couldn't be made.")
        }
    }

    /// Imports the files another app opened in this one, unless an import is reading files: they
    /// then wait, and this runs again when it ends.
    private func importOpenedFiles() {
        guard !styles.isImporting else { return }
        let urls = ScreenRequest.shared.takePictureStyleFiles()
        guard !urls.isEmpty else { return }
        Task {
            importSummary = PictureStyleImportSummary(
                await PictureStyleFileReader.importFiles(at: urls, into: styles, opened: true))
        }
    }

    // MARK: - Sections

    /// The style the copies use now: None, or one of the enabled styles.
    private var inUseSection: some View {
        Section {
            PictureStylePicker(settings: settings, styles: styles)
                .settingsContainerRow(.pictureStyleInUse)
        } footer: {
            Text("Swipe left or right on the camera to change the LUT.", tableName: "Honesty", bundle: .module, comment: "Footer under the LUT picker on the LUTs page in Settings. Approved by the maintainer, 2026-12-28.")
        }
    }

    /// The person's styles, each with its switch, in the order the swipe steps through them.
    private var stylesSection: some View {
        Section {
            if styles.library.styles.isEmpty {
                Text("No LUTs yet. Import .cube files to add some below.", bundle: .module, comment: "Shown in LUTs while the person has imported none. .cube is a file name extension; keep it unchanged.")
                    .accessibilityIdentifier("settings.pictureStyles.empty")
            }
            ForEach(styles.library.styles) { style in
                Toggle(isOn: Binding(get: { style.isEnabled }, set: { styles.setEnabled(style.id, $0) })) {
                    Text(verbatim: style.name)
                }
                // As tall as with the system's switch, so the swipe buttons are round.
                .environment(\.switchReachesIntoRowInset, true)
                .modifier(NopeSwipeActions {
                    // The last style: the empty text takes the row's place at once.
                    NopeSwipeButton(
                        Text("Delete", bundle: .module, comment: "Deletes a LUT."), systemImage: "trash", role: .destructive,
                        keepsRow: styles.library.styles.count == 1
                    ) { styles.delete(style.id) }
                    NopeSwipeButton(Text("Rename", bundle: .module, comment: "Renames a LUT."), systemImage: "pencil") {
                        startRenaming(style)
                    }
                })
                .contextMenu {
                    NopeMenuButton(Text("Rename", bundle: .module, comment: "Renames a LUT."), systemImage: "pencil") {
                        startRenaming(style)
                    }
                    NopeMenuButton(
                        Text("Delete", bundle: .module, comment: "Deletes a LUT."), systemImage: "trash", role: .destructive
                    ) { styles.delete(style.id) }
                }
            }
            .onMove { sources, destination in
                guard let source = sources.first else { return }
                let id = styles.library.styles[source].id
                styles.move(id, to: PictureStyleListMove.index(from: source, to: destination))
            }
            .onDelete { offsets in
                for id in offsets.map({ styles.library.styles[$0].id }) { styles.delete(id) }
            }
            if styles.lastSaveFailed {
                Label {
                    Text("The last change couldn't be saved on this device. It applies until the app closes.", bundle: .module, comment: "Shown in LUTs when a change to the LUTs couldn't be written to the device.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            }
        } header: {
            Text("Your LUTs", bundle: .module, comment: "Section header above the person's LUTs.")
        } footer: {
            Text("\(styles.library.styles.count) of \(styles.library.capacity) LUTs. Swiping skips the ones you turn off.", bundle: .module, comment: "Footer under the LUT list: how many LUTs there are, of the most allowed, and what turning one off does: a swipe on the camera passes over it. Approved by the maintainer, 2026-12-28.")
        }
    }

    /// Which photos and videos get the LUT, one short row each (``PictureStyleUse``).
    ///
    /// - Parameter note: What to say on this device.
    private func videoSection(_ note: PictureStyleVideoNote) -> some View {
        Section {
            ForEach(note.uses, id: \.self) { use in
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    Self.title(of: use).nopeRowLabel()
                    Self.explanation(of: use)
                        .font(.footnote)
                        .foregroundStyle(CameraStyle.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("settings.pictureStyles.use.\(use.rawValue)")
            }
        } header: {
            Text("Photos and Video", bundle: .module, comment: "Section header on the LUTs page in Settings, above a list of the kinds of photos and videos and what a LUT does to each.")
        }
    }

    /// The name of a kind of file in Photos and Video.
    ///
    /// - Parameter use: The kind of file.
    /// - Returns: The text.
    private static func title(of use: PictureStyleUse) -> Text {
        switch use {
        case .copies:
            Text("HEIF and JPEG copies", tableName: "Honesty", bundle: .module, comment: "Row on the LUTs page in Settings, under Photos and Video, with what a LUT does to this kind of file below it. HEIF and JPEG are file format names; copies are the photos the app develops from a RAW. Approved by the maintainer, 2026-12-28.")
        case .rawPhotos:
            Text("RAW photos", tableName: "Honesty", bundle: .module, comment: "Row on the LUTs page in Settings, under Photos and Video, with what a LUT does to this kind of file below it. RAW is a kind of photo file. Approved by the maintainer, 2026-12-28.")
        case .processedVideo:
            Text("HEVC · Processed video", tableName: "Honesty", bundle: .module, comment: "Row on the LUTs page in Settings, under Photos and Video, with what a LUT does to this kind of file below it. HEVC · Processed is the name of a video format; use its translation. “It” is the LUT. Approved by the maintainer, 2026-12-28.")
        case .logAndRAWVideo:
            Text("Log and ProRes RAW video", tableName: "Honesty", bundle: .module, comment: "Row on the LUTs page in Settings, under Photos and Video, with what a LUT does to this kind of file below it. Log is a kind of video signal and ProRes RAW a format name. Viewfinder Look and All Video Settings are rows in Settings; use their translations. Approved by the maintainer, 2026-12-28.")
        }
    }

    /// What a LUT does to a kind of file, under its name.
    ///
    /// - Parameter use: The kind of file.
    /// - Returns: The text.
    private static func explanation(of use: PictureStyleUse) -> Text {
        switch use {
        case .copies:
            Text("Saved with the LUT.", tableName: "Honesty", bundle: .module, comment: "On the LUTs page in Settings, under \"HEIF and JPEG copies\": what a LUT does to it. HEIF and JPEG are file format names; copies are the photos the app develops from a RAW. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
        case .rawPhotos:
            Text("The RAW data is never changed.", tableName: "Honesty", bundle: .module, comment: "On the LUTs page in Settings, under \"RAW photos\": what a LUT does to it. RAW is a kind of photo file. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
        case .processedVideo:
            Text("Recorded with the LUT. It can't be removed.", tableName: "Honesty", bundle: .module, comment: "On the LUTs page in Settings, under \"HEVC · Processed video\": what a LUT does to it. HEVC · Processed is the name of a video format; use its translation. “It” is the LUT. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
        case .logAndRAWVideo:
            Text("Never changed by a LUT. To preview a look in Log, use Viewfinder Look in All Video Settings.", tableName: "Honesty", bundle: .module, comment: "On the LUTs page in Settings, under \"Log and ProRes RAW video\": what a LUT does to it. Log is a kind of video signal and ProRes RAW a format name. Viewfinder Look and All Video Settings are rows in Settings; use their translations. Must not claim more than the English. Approved by the maintainer, 2026-12-28.")
        }
    }

    /// Import and the backup export.
    private var filesSection: some View {
        Section {
            Button { isImporting = true } label: { Text(SettingsText.importPictureStyles) }
                .disabled(styles.library.room == 0 || styles.isImporting)
                .settingsRow(.importPictureStyles)
            if styles.isImporting {
                ProgressView {
                    Text("Importing LUTs…", bundle: .module, comment: "Shown under Import in LUTs while the picked .cube files are read and checked.")
                }
            }
            Button { export() } label: { Text(SettingsText.exportPictureStyles) }
                .disabled(styles.library.styles.isEmpty || staging == nil || isMakingBackup)
                .settingsRow(.exportPictureStyles)
            if isMakingBackup {
                ProgressView {
                    Text("Making Backup…", bundle: .module, comment: "Shown under Export Backup in LUTs while the backup ZIP of the LUTs is made.")
                }
            }
        } footer: {
            Text("Import .cube files or a backup. A backup is one ZIP of your LUTs.", bundle: .module, comment: "Footer under Import and Export Backup in LUTs. .cube and ZIP are file name extensions or formats; keep them unchanged. Approved by the maintainer, 2026-12-28.")
        }
    }

    /// Show LUT Name, Show Swipe Hint, Tone Curve with LUTs, Also Save Unmodified and LUT
    /// in RAW Files.
    private var optionsSection: some View {
        Section {
            ExplainedToggle(
                isOn: Binding(get: { settings.save.showsPictureStyleName }, set: { settings.setShowsPictureStyleName($0) }),
                title: Text(SettingsText.showStyleName),
                explanation: Text(
                    "Shows the LUT's name beside the photo format.",
                    bundle: .module,
                    comment: "Explains the Show LUT Name switch on LUTs: when on, the camera shows the name of the LUT in use next to the photo format, such as RAW + HEIF. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.showStyleName)
            if showsNoPictureStyleHint {
                ExplainedToggle(
                    isOn: Binding(
                        get: { settings.save.showsPictureStyleSwipeHint }, set: { settings.setShowsPictureStyleSwipeHint($0) }),
                    title: Text(SettingsText.showSwipeHint),
                    explanation: Text(
                        "Shows a hint when you swipe with no LUT turned on.",
                        bundle: .module,
                        comment: "Explains the Show Swipe Hint switch on LUTs: when on, a sideways swipe on the camera while no LUT is turned on shows a hint that leads to LUTs. Approved by the maintainer, 2026-12-28."))
                .settingsRow(.showSwipeHint)
            }
            ExplainedToggle(
                isOn: Binding(get: { settings.save.toneCurveWithStyles }, set: { settings.setToneCurveWithStyles($0) }),
                title: Text(SettingsText.toneCurveWithStyles),
                explanation: Text(
                    "Applies Apple's standard tone curve before the LUT, as most LUTs expect.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Explains the Tone Curve with LUTs switch: when on, a copy with a LUT is first developed with Apple's standard contrast curve. Off, the LUT is applied to the copy developed with no curve. Must not claim more than the English. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.toneCurveWithStyles)
            ExplainedToggle(
                isOn: Binding(get: { settings.save.alsoSaveUnmodified }, set: { settings.setAlsoSaveUnmodified($0) }),
                title: Text(SettingsText.alsoSaveUnmodified),
                explanation: Text(
                    "Also saves the copy without the LUT, as a separate photo.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Explains the Also Save Unmodified switch: when on and a LUT is in use, the HEIF or JPEG copy without the LUT is saved too, as its own photo. Must not claim more than the English. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.alsoSaveUnmodified)
            ExplainedToggle(
                isOn: Binding(
                    get: { settings.save.storesPictureStyleInRAW }, set: { settings.setStoresPictureStyleInRAW($0) }),
                title: Text(SettingsText.pictureStyleInRAW),
                explanation: Text(
                    "RAW editors can apply the LUT or turn it off. A LUT only you have can link those RAW files to each other and to your device.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Explains the LUT in RAW Files switch: the RAW file holds the LUT as settings. A LUT only you have is a .cube color look nobody else uses. Must not claim more than the English. Approved by the maintainer, 2026-12-28."))
            .settingsRow(.pictureStyleInRAW)
        } footer: {
            // Under the section's last row, LUT in RAW Files: why an editor doesn't show
            // the name the person gave the style.
            if settings.save.storesUnnamedPictureStyleInRAW {
                Text(
                    "RAW editors list it as “LUT”. To show its own name there, turn on LUT Name in Details in Each File.",
                    bundle: .module,
                    comment: "Under the LUT in RAW Files switch while it is on and the LUT Name switch is off. “LUT” in quotation marks is the fixed English name a RAW editor shows: don't translate it. LUT Name is a switch on the Details in Each File page in Settings.")
            }
        }
    }

    // MARK: - Actions

    /// Opens the rename alert with the style's name.
    ///
    /// - Parameter style: The style.
    private func startRenaming(_ style: PictureStyle) {
        newName = style.name
        renaming = style
    }

    /// Makes the backup ZIP and shows the save panel, or says it couldn't be made.
    private func export() {
        guard let staging, !isMakingBackup else { return }
        isMakingBackup = true
        let library = styles.library
        Task {
            let file = await PictureStyleBackup.makeArchiveInBackground(of: library, in: staging, archiver: SystemFolderArchiver())
            isMakingBackup = false
            exportFile = file
            if file == nil { exportFailed = true } else { isExporting = true }
        }
    }

    /// Deletes what the export left, whether the person saved the ZIP or not.
    private func finishExport() {
        exportFile = nil
        if let staging { PictureStyleBackup.removeStaging(staging) }
    }

    // MARK: - Text

    /// The import alert's message: what was added, what was restored and what couldn't be used,
    /// counted, one sentence per outcome.
    ///
    /// - Parameter summary: The import's outcome.
    /// - Returns: The message.
    static func message(for summary: PictureStyleImportSummary) -> String {
        var sentences: [String] = []
        if let overflow = summary.notEnoughRoom {
            sentences.append(String(localized: "You picked \(overflow.selected) files, but there is room for \(overflow.room) more LUTs. Nothing was imported.", bundle: .module, comment: "Import alert: the person picked more LUT files than the library has room for. The first number is how many files, the second how many more LUTs fit."))
            return sentences.joined(separator: " ")
        }
        if summary.added > 0 {
            sentences.append(String(localized: "LUTs added: \(summary.added).", bundle: .module, comment: "Import alert: how many LUTs were added."))
        }
        if summary.restoredSettings {
            sentences.append(String(localized: "The backup's names, order and switches were restored.", bundle: .module, comment: "Import alert: the LUT settings file of a backup was read and applied."))
        }
        if summary.refusedSettings {
            sentences.append(String(localized: "The backup's settings file didn't match the picked LUTs, so it wasn't used.", bundle: .module, comment: "Import alert: a LUT settings file was picked but couldn't be applied."))
        }
        return (sentences + refusals(in: summary)).joined(separator: " ")
    }

    /// The import alert's sentences about files that couldn't be used, one per reason; Viewfinder
    /// Look's alert shows them too.
    ///
    /// - Parameter summary: The import's outcome.
    /// - Returns: The sentences.
    static func refusals(in summary: PictureStyleImportSummary) -> [String] {
        var sentences: [String] = []
        if summary.notCubeFiles > 0 {
            sentences.append(String(localized: "Not .cube files: \(summary.notCubeFiles).", bundle: .module, comment: "Import alert: how many picked files weren't .cube files. .cube is a file name extension; keep it unchanged."))
        }
        if summary.tooLarge > 0 {
            sentences.append(String(localized: "Too large: \(summary.tooLarge).", bundle: .module, comment: "Import alert: how many picked files were over the size limit."))
        }
        if summary.unsupportedTableSizes > 0 {
            sentences.append(String(localized: "Table size not supported: \(summary.unsupportedTableSizes).", bundle: .module, comment: "Import alert: how many picked .cube files had a table size the app doesn't accept."))
        }
        if summary.malformed > 0 {
            sentences.append(String(localized: "Not a .cube table the app can read: \(summary.malformed). The file may be damaged, or written in a way the app doesn't support; see Help.", bundle: .module, comment: "Import alert: how many picked files couldn't be read as a .cube color table, with what may be wrong. .cube is a file name extension; keep it unchanged. Help is the app's Help, opened with the question mark button."))
        }
        return sentences
    }

    /// The Settings row's value: the style in use, None, or Add when no style has been imported
    /// yet (the maintainer's request of 2026-12-22).
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - library: The person's styles.
    /// - Returns: The value.
    static func summary(of settings: NopeSettings, library: PictureStyleLibrary) -> Text {
        if library.styles.isEmpty { return Text(SettingsText.addPictureStyles) }
        if let id = settings.save.chosenPictureStyle, let style = library.style(id), style.isEnabled {
            return Text(verbatim: style.name)
        }
        return Text(SettingsText.noPictureStyle)
    }
}

/// The style in use: None, or one of the enabled styles (plan section 4.4). Settings › LUTs
/// and the camera's Photo Format sheet both show it.
struct PictureStylePicker: View {
    /// The person's settings, which keep the choice.
    let settings: NopeSettings

    /// The person's styles.
    let styles: PictureStyles

    /// Creates the picker.
    ///
    /// - Parameters:
    ///   - settings: The person's settings, which keep the choice.
    ///   - styles: The person's styles.
    init(settings: NopeSettings, styles: PictureStyles) {
        self.settings = settings
        self.styles = styles
    }

    /// The picker.
    var body: some View {
        Picker(selection: Binding(get: { chosenEnabledStyle }, set: { settings.setChosenPictureStyle($0) })) {
            Text(SettingsText.noPictureStyle).tag(PictureStyleID?.none)
            ForEach(styles.library.enabledStyles) { style in
                Text(verbatim: style.name).tag(Optional(style.id))
            }
        } label: {
            Text(SettingsText.pictureStyleInUse)
        }
    }

    /// The chosen style while it is enabled, or `nil`: a chosen style that is turned off or
    /// deleted shows as None, as the next photo saves no style.
    private var chosenEnabledStyle: PictureStyleID? {
        guard let id = settings.save.chosenPictureStyle, styles.library.style(id)?.isEnabled == true else { return nil }
        return id
    }
}
