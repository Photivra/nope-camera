import Foundation

/// Why the picture style library couldn't be written. An interface says plainly that the change
/// wasn't saved, never a path or the system's error text.
public enum PictureStyleStoreError: Error, Equatable, Sendable {
    /// A file couldn't be written or removed.
    case writeFailed
}

/// Keeps the person's picture styles between launches (plan section 4.3).
///
/// ``PictureStyleFileStore`` keeps them in a folder of the app's own container; tests pass a
/// fake.
public protocol PictureStyleStoring: Sendable {
    /// Reads the stored styles, in order. A style whose file is missing or fails the `.cube`
    /// reader's checks is left out, so a damaged library still opens.
    ///
    /// - Returns: The styles.
    func load() -> [PictureStyle]

    /// Writes the styles, replacing what was stored.
    ///
    /// - Parameter styles: The styles, in order.
    /// - Throws: ``PictureStyleStoreError/writeFailed`` when a file couldn't be written.
    func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError)
}

/// Stores picture styles in a folder: one `.cube` file per style, named by its identifier, and
/// an index with each style's name, enabled state and place.
///
/// Privacy: the folder is in the app's own container, and every file is written with complete
/// file protection (AGENTS.md, "Photos never linger": tables hold colors only, never a photo or
/// a location). The tables are written re-serialised (``ColorLookupTable/cubeText(title:)``),
/// and read back through the same checks as a picked file, so nothing stored is trusted.
/// The Lock Screen camera never reads the folder (plan decision PS22).
public struct PictureStyleFileStore: PictureStyleStoring {
    /// The folder the styles are kept in. It is made on the first save.
    public let folder: URL

    /// The largest index read, in bytes: 25 styles of a 60-character name, an identifier and a
    /// flag take under 8 KB, so 64 KB leaves room for any library the app allows and stops a
    /// damaged file from being read whole.
    public static let maximumIndexSize = 64 * 1024

    /// The index's file name.
    static let indexName = "styles.json"

    /// One style in the index.
    struct Entry: Codable, Equatable {
        /// The style's identifier, which names its `.cube` file.
        var id: PictureStyleID
        /// The style's name.
        var name: String
        /// Whether the style is enabled.
        var isEnabled: Bool

        /// Creates an entry.
        ///
        /// - Parameters:
        ///   - id: The style's identifier.
        ///   - name: The style's name.
        ///   - isEnabled: Whether the style is enabled.
        init(id: PictureStyleID, name: String, isEnabled: Bool) {
            self.id = id
            self.name = name
            self.isEnabled = isEnabled
        }
    }

    /// Creates a store.
    ///
    /// - Parameter folder: The folder, in the app's own container.
    public init(folder: URL) {
        self.folder = folder
    }

    /// The file a style's table is kept in.
    ///
    /// - Parameter id: The style's identifier.
    /// - Returns: The file's URL.
    func tableURL(_ id: PictureStyleID) -> URL {
        folder.appendingPathComponent(id.rawValue.uuidString + "." + PictureStyleName.cubeExtension)
    }

    /// Reads the index and each style's table. An index larger than ``maximumIndexSize`` or
    /// that doesn't decode reads as no styles; an entry whose name cleans to nothing, or whose
    /// table is missing or fails the `.cube` reader's checks, is left out.
    ///
    /// - Returns: The styles, in order.
    public func load() -> [PictureStyle] {
        let indexURL = folder.appendingPathComponent(Self.indexName)
        guard let index = try? Data(contentsOf: indexURL), index.count <= Self.maximumIndexSize,
            let entries = try? JSONDecoder().decode([Entry].self, from: index)
        else { return [] }
        return entries.compactMap { entry in
            guard let name = PictureStyleName.cleaned(entry.name), let data = try? Data(contentsOf: tableURL(entry.id)),
                let table = try? ColorLookupTable(cubeFile: data)
            else { return nil }
            return PictureStyle(id: entry.id, name: name, isEnabled: entry.isEnabled, table: table)
        }
    }

    /// Writes each style's table that isn't stored yet (a table never changes under its
    /// identifier), then the index, then removes the tables of styles no longer in the list.
    /// Every file is written atomically with complete file protection.
    ///
    /// - Parameter styles: The styles, in order.
    /// - Throws: ``PictureStyleStoreError/writeFailed`` when the folder, a table or the index
    ///   couldn't be written, or an old table couldn't be removed.
    public func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {
        let files = FileManager.default
        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            for style in styles where !files.fileExists(atPath: tableURL(style.id).path) {
                try Data(style.table.cubeText(title: nil).utf8).write(
                    to: tableURL(style.id), options: [.atomic, .completeFileProtection])
            }
            let entries = styles.map { Entry(id: $0.id, name: $0.name, isEnabled: $0.isEnabled) }
            try JSONEncoder().encode(entries).write(
                to: folder.appendingPathComponent(Self.indexName), options: [.atomic, .completeFileProtection])
            let kept = Set(styles.map { tableURL($0.id).lastPathComponent })
            for name in try files.contentsOfDirectory(atPath: folder.path)
            where name.hasSuffix("." + PictureStyleName.cubeExtension) && !kept.contains(name) {
                try files.removeItem(at: folder.appendingPathComponent(name))
            }
        } catch {
            throw .writeFailed
        }
    }
}
