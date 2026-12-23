import Foundation

/// Identifies an imported viewfinder table, in the list and in settings.
///
/// Stability: stable since 1.3.
///
/// It is a random UUID made when the table is imported. It says nothing about the file or the
/// person, and is never written into a recording. It is a type of its own so that a viewfinder
/// table can't be chosen where a picture style is meant (decision V33).
public struct ViewfinderTableID: Hashable, Codable, Sendable, RawRepresentable {
    /// The identifier's UUID.
    public let rawValue: UUID

    /// Creates an identifier.
    ///
    /// - Parameter rawValue: The UUID.
    public init(rawValue: UUID) {
        self.rawValue = rawValue
    }
}

/// A table the person imported to preview log video through (issue #393).
///
/// Stability: stable since 1.3.
public struct ViewfinderTable: Identifiable, Equatable, Sendable {
    /// The table's identifier.
    public let id: ViewfinderTableID
    /// The table's name, cleaned by ``PictureStyleName``.
    public let name: String
    /// Where the table comes from.
    private let style: PictureStyle

    /// The table, over inputs from 0 to 1, or `nil` when its stored file can no longer be read or
    /// fails the table's checks. It is read from the store the first time it is asked for.
    public var table: ColorLookupTable? { style.table }

    /// Creates a table from its stored form.
    ///
    /// - Parameter style: The stored name and table.
    init(_ style: PictureStyle) {
        id = ViewfinderTableID(rawValue: style.id.rawValue)
        name = style.name
        self.style = style
    }
}

/// The tables the person imported to preview log video through, such as DaVinci Resolve's log
/// tables (issue #393): their list, and the intents that change it.
///
/// Stability: stable since 1.3.
///
/// These tables change only what the viewfinder shows. They are never recorded, and they are not
/// picture styles (decision V33): they have a list, a folder and an identifier type of their own.
///
/// Safety: a file goes through the same importer and store as a picture style
/// (``PictureStyles/importFiles(named:read:newID:)``, ``PictureStyleFileStore``): the count is
/// checked before a file is read, each file's size before it is parsed, every number before it
/// is kept, and a stored table again when it is read back. ``ShapedCubeFile`` reads the file.
///
/// ```swift
/// let tables = ViewfinderTables(store: PictureStyleFileStore(folder: folder), capacity: 25)
/// _ = await tables.importFiles(named: names) { index, limit in read(index, limit) }
/// let preview = tables.preview(for: settings.video, recording: .appleLogProRes)
/// ```
@MainActor
@Observable
public final class ViewfinderTables {
    /// The list, kept as picture styles are, under the same checks. Private, so nothing can take
    /// one of its tables for a picture style.
    private let list: PictureStyles

    /// Creates the list and reads the stored tables.
    ///
    /// - Parameters:
    ///   - store: Where the tables are kept: a folder no picture style is kept in.
    ///   - capacity: The most tables the list holds: the app's configuration.
    public init(store: any PictureStyleStoring, capacity: Int) {
        list = PictureStyles(store: store, capacity: capacity, use: .viewfinder)
    }

    /// The tables, in the order they were imported.
    public var tables: [ViewfinderTable] { list.library.styles.map(ViewfinderTable.init) }

    /// The most tables the list holds.
    public var capacity: Int { list.library.capacity }

    /// How many more tables fit.
    public var room: Int { list.library.room }

    /// Whether files are being read for an import; an interface offers no second one meanwhile.
    public var isImporting: Bool { list.isImporting }

    /// Whether the last change couldn't be written to the store. The change still applies until
    /// the app quits.
    public var lastSaveFailed: Bool { list.lastSaveFailed }

    /// Reads the stored tables when they couldn't be read before and can be now, as after the
    /// device is unlocked. The app calls it when it becomes active.
    public func reloadIfNeeded() {
        list.reloadIfNeeded()
    }

    /// Imports picked files, as ``PictureStyles/importFiles(named:read:newID:)`` does: the count is
    /// checked first, then each `.cube` file is read and checked off the main thread, one at a
    /// time. Any other file is refused unread.
    ///
    /// - Parameters:
    ///   - fileNames: The picked files' names, in the order picked.
    ///   - read: Reads at most a number of bytes of the file at a place in `fileNames`; called at
    ///     most once per file, off the main thread, in order.
    /// - Returns: What happened to each file, or that the selection didn't fit. An added file's
    ///   identifier has the same raw value as its ``ViewfinderTable/id``.
    public func importFiles(
        named fileNames: [String], read: @escaping @Sendable (_ index: Int, _ limit: Int) -> PictureStyleFile
    ) async -> PictureStyleImportResult {
        await list.importFiles(named: fileNames, read: read)
    }

    /// Renames a table and saves the change.
    ///
    /// - Parameters:
    ///   - id: The table's identifier.
    ///   - name: The new name, cleaned by ``PictureStyleName/cleaned(_:)``.
    /// - Returns: Whether the table was renamed: `false` when the list has no such table or
    ///   nothing readable is left of the name.
    @discardableResult
    public func rename(_ id: ViewfinderTableID, to name: String) -> Bool {
        list.rename(PictureStyleID(rawValue: id.rawValue), to: name)
    }

    /// Deletes a table and saves the change. Settings that chose it then show the video as
    /// recorded (``selected(in:)``).
    ///
    /// - Parameter id: The table's identifier.
    public func delete(_ id: ViewfinderTableID) {
        list.delete(PictureStyleID(rawValue: id.rawValue))
    }

    /// The person's table that a choice of settings shows, whatever is being recorded.
    ///
    /// - Parameter settings: The video settings.
    /// - Returns: The table, or `nil` when the look isn't ``VideoSettings/ViewfinderLook/ownTable``,
    ///   no table is chosen, or the chosen one was deleted.
    public func selected(in settings: VideoSettings) -> ViewfinderTable? {
        guard settings.viewfinderLook == .ownTable, let id = settings.viewfinderTable else { return nil }
        return tables.first { $0.id == id }
    }

    /// The table the viewfinder draws the video through, with its name for the "Not recorded"
    /// label: only while the camera records Log, whose signal these tables are made for. ProRes RAW
    /// and standard video are shown as they are (docs/design/release-1.3.md, section 5).
    ///
    /// - Parameters:
    ///   - settings: The video settings.
    ///   - format: What the camera is set to record (``VideoPlan``), or `nil` when it isn't in Video.
    /// - Returns: The table, or `nil` when none applies or its stored file can't be read.
    public func preview(for settings: VideoSettings, recording format: VideoFormat?) -> ViewfinderTable? {
        guard format?.logCurve != nil, let selected = selected(in: settings), selected.table != nil else { return nil }
        return selected
    }
}
