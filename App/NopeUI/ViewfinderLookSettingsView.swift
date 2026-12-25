import NopeCore
import SwiftUI
import UniformTypeIdentifiers

extension EnvironmentValues {
    /// The person's tables for previewing Log video (issue #393), or `nil` where they aren't
    /// offered: the Lock Screen camera, whose folder doesn't hold them.
    @Entry public var viewfinderTables: ViewfinderTables?
}

/// The words of Viewfinder Look (issue #393; decisions V25 and V33). Claims are in
/// `Honesty.xcstrings`.
public enum ViewfinderLookText {
    /// The start of a recovered table's name, such as "Table" in "Table 2".
    public static var recoveredName: String {
        String(localized: "Table", bundle: .module, comment: "Name given to a color table whose own name was lost, followed by a number, such as \"Table 2\" (issue #393).")
    }

    /// "As Recorded" (string VT86).
    static var asRecorded: Text {
        Text("As Recorded", bundle: .module, comment: "Choice of Viewfinder Look on the Video page in Settings: the camera shows Log video as it is recorded, flat (issue #22, string VT86).")
    }

    /// "Normal Contrast" (string VT86).
    static var normalContrast: Text {
        Text("Normal Contrast", bundle: .module, comment: "Choice of Viewfinder Look on the Video page in Settings: the camera shows Log video with the contrast and colors of ordinary video (issue #22, string VT86).")
    }

    /// What Normal Contrast does.
    static var normalContrastExplanation: Text {
        Text(
            "Normal Contrast shows Apple Log as Rec. 709 video, through a table made from ACES 2.0. It is an approximation: an editor may show the video differently.",
            tableName: "Honesty", bundle: .module,
            comment: "Explains Normal Contrast on Viewfinder Look in Settings: a color table of the app's own that shows Apple Log as ordinary video, for the screen only (issue #393). The table is made from ACES 2.0, a color standard of the film industry. ACES and Rec. 709 are names. Must not claim more than the English, nor that the table is an official ACES product. Approved by the maintainer, 2026-12-24.")
    }

    /// What the page changes, and what it doesn't.
    static var screenOnly: Text {
        Text(
            "This changes only what the camera shows while it records Log. The recording stays as the camera made it.",
            tableName: "Honesty", bundle: .module,
            comment: "Footer under the choices of Viewfinder Look in Settings: the look is only a preview, and is never recorded (issue #393). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
    }

    /// Which files to import.
    static var importExplanation: Text {
        Text(
            "Import picks .cube tables, such as those of DaVinci Resolve. Choose one made for the Log format you record, with Rec. 709 output. The file doesn't say what it was made for, so the app can't check it.",
            tableName: "Honesty", bundle: .module,
            comment: "Footer under Import .cube Tables on Viewfinder Look in Settings (issue #393). .cube is a file name extension; DaVinci Resolve, Log and Rec. 709 are names: keep them unchanged. Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
    }

    /// The label on the picture while a table is drawn (string VT87).
    ///
    /// - Parameter preview: The preview, with a table's name, the person's own text.
    /// - Returns: Such as "Preview: Film. Not recorded."
    static func label(_ preview: LogPreview) -> LocalizedStringResource {
        switch preview {
        case .normalContrast:
            LocalizedStringResource(
                "Preview: normal contrast. Not recorded.", table: "Honesty", bundle: SettingsText.bundle,
                comment: "On the camera's picture while Log video is shown with the contrast of ordinary video: only the picture on the screen is changed (issue #22, string VT87). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
        case .table(let table):
            label(tableName: table.name)
        }
    }

    /// The label with a table's name.
    ///
    /// - Parameter tableName: The table's name.
    /// - Returns: The label.
    private static func label(tableName: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "Preview: \(tableName). Not recorded.", table: "Honesty", bundle: SettingsText.bundle,
            comment: "On the camera's picture while Log video is shown through a color table the person imported: only the picture on the screen is changed (issue #393). The value is the table's name. Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
    }

    /// The import alert's message, one sentence per outcome.
    ///
    /// - Parameter summary: The import's outcome.
    /// - Returns: The message.
    @MainActor
    static func message(for summary: PictureStyleImportSummary) -> String {
        if let overflow = summary.notEnoughRoom {
            return String(localized: "You picked \(overflow.selected) files, but there is room for \(overflow.room) more tables. Nothing was imported.", bundle: .module, comment: "Import alert on Viewfinder Look: the person picked more color table files than the list has room for (issue #393). The first number is how many files, the second how many more tables fit.")
        }
        var sentences: [String] = []
        if summary.added > 0 {
            sentences.append(String(localized: "Tables added: \(summary.added).", bundle: .module, comment: "Import alert on Viewfinder Look: how many color tables were added (issue #393)."))
        }
        return (sentences + PictureStylesSettingsView.refusals(in: summary)).joined(separator: " ")
    }

    /// The name of the choice in use: the row's value on Settings › Video.
    ///
    /// - Parameters:
    ///   - settings: The video settings.
    ///   - tables: The person's tables, or `nil`.
    /// - Returns: The name.
    @MainActor
    static func value(of settings: VideoSettings, tables: ViewfinderTables?) -> Text {
        guard let tables else { return asRecorded }
        switch ViewfinderLookChoice(settings, tables: tables) {
        case .asRecorded: return asRecorded
        case .normalContrast: return normalContrast
        case .table: return tables.selected(in: settings).map { Text(verbatim: $0.name) } ?? asRecorded
        }
    }
}

/// Settings › Video › Viewfinder Look (issue #393, decision V33): how the camera shows Log video,
/// as recorded, with normal contrast or through a `.cube` table the person imported, and importing, renaming and
/// deleting those tables. It is never recorded.
///
/// Privacy and safety (AGENTS.md, "Prevention first"): files come in only through the system Files
/// picker, read as data with a size cap (``PictureStyleFileReader``) and checked by the package
/// (`ViewfinderTables`) before anything is kept. Messages count files and never show a file's name.
struct ViewfinderLookSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// The person's tables.
    let tables: ViewfinderTables

    /// Whether the Files picker is shown.
    @State private var isPicking = false

    /// The last import's outcome, shown in an alert until the person closes it.
    @State private var importSummary: PictureStyleImportSummary?

    /// The table being renamed.
    @State private var renaming: ViewfinderTable?

    /// The name typed in the rename alert.
    @State private var newName = ""

    /// The types the Files picker offers: `.cube` tables. The extension names the type, as the
    /// system has none.
    static let importTypes: [UTType] = [UTType(filenameExtension: PictureStyleName.cubeExtension) ?? .data]

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - tables: The person's tables.
    init(settings: NopeSettings, tables: ViewfinderTables) {
        self.settings = settings
        self.tables = tables
    }

    /// The choices, then the import.
    var body: some View {
        NopeForm {
            choicesSection
            importSection
        }
        .navigationTitle(Text(SettingsText.videoViewfinderLook))
        .fileImporter(
            isPresented: $isPicking, allowedContentTypes: Self.importTypes, allowsMultipleSelection: true
        ) { result in
            guard case .success(let urls) = result else { return }
            Task { importSummary = PictureStyleImportSummary(await PictureStyleFileReader.importFiles(at: urls, into: tables)) }
        }
        .alert(
            Text("Import Finished", bundle: .module, comment: "Title of the alert after the person imports LUT files."),
            isPresented: Binding(get: { importSummary != nil }, set: { if !$0 { importSummary = nil } }),
            presenting: importSummary
        ) { _ in
            Button(role: .cancel) {} label: { Text("OK", bundle: .module, comment: "Closes the import alert.") }
        } message: { summary in
            Text(verbatim: ViewfinderLookText.message(for: summary))
        }
        .alert(
            Text("Rename Table", bundle: .module, comment: "Title of the alert that renames an imported color table (issue #393)."),
            isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
            presenting: renaming
        ) { table in
            TextField(text: $newName) {
                Text("Name", bundle: .module, comment: "Placeholder of the text field that renames an imported color table.")
            }
            Button(role: .cancel) {} label: { Text("Cancel", bundle: .module, comment: "Closes the rename alert without renaming.") }
            Button {
                tables.rename(table.id, to: newName)
            } label: {
                Text("Rename", bundle: .module, comment: "Renames an imported color table.")
            }
        }
    }

    /// As Recorded, Normal Contrast and the person's tables, with the checkmark on the one in use.
    private var choicesSection: some View {
        let selection = ViewfinderLookChoice(settings.video, tables: tables)
        return Section {
            row(.asRecorded, name: ViewfinderLookText.asRecorded, isSelected: selection == .asRecorded)
                .accessibilityIdentifier("\(SettingsID.videoViewfinderLook.rawValue).asRecorded")
            row(.normalContrast, name: ViewfinderLookText.normalContrast, isSelected: selection == .normalContrast)
                .accessibilityIdentifier("\(SettingsID.videoViewfinderLook.rawValue).normalContrast")
            ForEach(tables.tables) { table in
                row(.table(table.id), name: Text(verbatim: table.name), isSelected: selection == .table(table.id))
                    .modifier(NopeSwipeActions {
                        NopeSwipeButton(
                            Text("Delete", bundle: .module, comment: "Deletes an imported color table."), systemImage: "trash",
                            role: .destructive
                        ) { tables.delete(table.id) }
                        NopeSwipeButton(
                            Text("Rename", bundle: .module, comment: "Renames an imported color table."), systemImage: "pencil"
                        ) { startRenaming(table) }
                    })
                    .contextMenu {
                        NopeMenuButton(
                            Text("Rename", bundle: .module, comment: "Renames an imported color table."), systemImage: "pencil"
                        ) { startRenaming(table) }
                        NopeMenuButton(
                            Text("Delete", bundle: .module, comment: "Deletes an imported color table."), systemImage: "trash",
                            role: .destructive
                        ) { tables.delete(table.id) }
                    }
            }
            if tables.lastSaveFailed {
                Label {
                    Text("The last change couldn't be saved on this device. It applies until the app closes.", bundle: .module, comment: "Shown in LUTs when a change to the LUTs couldn't be written to the device.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            }
        } footer: {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                ViewfinderLookText.screenOnly
                ViewfinderLookText.normalContrastExplanation
            }
        }
    }

    /// The import button and which files it takes.
    private var importSection: some View {
        Section {
            Button { isPicking = true } label: {
                Text("Import .cube Tables", bundle: .module, comment: "Button on Viewfinder Look in Settings: opens the system Files picker to import color tables (issue #393). .cube is a file name extension; keep it unchanged.")
            }
            .disabled(tables.room == 0 || tables.isImporting)
            .accessibilityIdentifier("\(SettingsID.videoViewfinderLook.rawValue).import")
            if tables.isImporting {
                ProgressView {
                    Text("Importing Tables…", bundle: .module, comment: "Shown under Import .cube Tables while the picked files are read and checked (issue #393).")
                }
            }
        } footer: {
            ViewfinderLookText.importExplanation
        }
    }

    /// One choice's row.
    ///
    /// - Parameters:
    ///   - choice: The choice.
    ///   - name: Its name.
    ///   - isSelected: Whether it is in use.
    private func row(_ choice: ViewfinderLookChoice, name: Text, isSelected: Bool) -> some View {
        Button {
            settings.changeVideo { choice.apply(to: &$0) }
        } label: {
            HStack {
                name
                    .nopeRowLabel()
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .nopeRowLabel(enabledStyle: AnyShapeStyle(.tint))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(NopeRowButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Opens the rename alert with the table's name.
    ///
    /// - Parameter table: The table.
    private func startRenaming(_ table: ViewfinderTable) {
        newName = table.name
        renaming = table
    }
}

/// Viewfinder Look as one menu, among Manual Tools' live aids (decision V21): As Recorded, Normal
/// Contrast and the person's tables. Shown only while the camera records Log; importing is in Settings.
struct ViewfinderLookPicker: View {
    /// The camera.
    let model: CameraModel

    /// The person's settings, which keep the choice.
    let settings: NopeSettings

    /// The person's tables, or `nil` where they aren't offered.
    @Environment(\.viewfinderTables) private var tables

    /// Creates the menu.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - settings: The person's settings.
    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    /// The menu, or nothing.
    var body: some View {
        if let tables, model.video.isOn, model.video.plan?.format.logCurve != nil {
            Picker(
                selection: Binding(
                    get: { ViewfinderLookChoice(settings.video, tables: tables) },
                    set: { choice in settings.changeVideo { choice.apply(to: &$0) } })
            ) {
                ViewfinderLookText.asRecorded.tag(ViewfinderLookChoice.asRecorded)
                ViewfinderLookText.normalContrast.tag(ViewfinderLookChoice.normalContrast)
                ForEach(tables.tables) { table in
                    Text(verbatim: table.name).tag(ViewfinderLookChoice.table(table.id))
                }
            } label: {
                Text(SettingsText.videoViewfinderLook)
            }
            .accessibilityIdentifier("manualTools.viewfinderLook")
        }
    }
}

/// "Preview: Film. Not recorded.", on the camera's picture while Log video is drawn through a
/// table (issue #393), so nobody takes the picture on the screen for the recording.
struct ViewfinderPreviewLabel: View {
    /// The camera.
    let model: CameraModel

    /// The person's settings.
    let settings: NopeSettings

    /// The person's tables, or `nil` where they aren't offered.
    @Environment(\.viewfinderTables) private var tables

    /// Creates the label.
    ///
    /// - Parameters:
    ///   - model: The camera.
    ///   - settings: The person's settings.
    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    /// The label, or nothing while no table is drawn: Red Viewfinder's table replaces it.
    var body: some View {
        let drawsInRed = settings.isNightModeOn && settings.tintsViewfinderInNightMode
        let preview = LogPreview(settings: settings, tables: tables, isInVideo: model.video.isOn, plan: model.video.plan)
        if let preview, ViewfinderTableChoice.showsPreview(drawsInRed: drawsInRed, preview: preview) {
            Text(ViewfinderLookText.label(preview))
                .font(NopeFont.status)
                .foregroundStyle(NopeColor.label)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, NopeSpace.s)
                .padding(.vertical, NopeSpace.xs)
                .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
                .accessibilityIdentifier("viewfinderPreviewLabel")
        }
    }
}
