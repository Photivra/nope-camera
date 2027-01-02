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
    /// Reads the stored styles, in order. A style whose table file is missing or damaged is left
    /// out, or has no table (``PictureStyle/table``), so a damaged library still opens.
    ///
    /// - Returns: The styles.
    func load() -> [PictureStyle]

    /// Writes the styles, replacing what was stored.
    ///
    /// - Parameter styles: The styles, in order.
    /// - Throws: ``PictureStyleStoreError/writeFailed`` when a file couldn't be written.
    func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError)

    /// Whether the stored styles can be read now. `false` while the device is locked and the
    /// files' data protection keeps them closed: ``load()`` then reads nothing, and that must not
    /// be taken for an empty library (``PictureStyles/reloadIfNeeded()``).
    var isReadable: Bool { get }
}

extension PictureStyleStoring {
    /// A store that is always readable, such as one in memory.
    public var isReadable: Bool { true }
}

/// Stores picture styles in a folder: one table file per style, named by its identifier, and an
/// index with each style's name, enabled state and place.
///
/// Privacy: the folder is in the app's own container, and every file is written with complete
/// file protection (AGENTS.md, "Photos never linger": tables hold colors only, never a photo or
/// a location). Nothing stored is trusted: the index and each table are size-checked before
/// they are read, and a table goes through the same value checks as a picked file.
/// The Lock Screen camera never reads the folder (plan decision PS22).
///
/// Tables are kept in the binary form of ``ColorLookupTable/storedData`` and read only when a
/// style is first used (``PictureStyle/table``), so a launch reads the index alone. A library
/// written by an earlier build keeps each table as `.cube` text; such a table is read once, the
/// first time it is used, and kept in the binary form from then on.
public struct PictureStyleFileStore: PictureStyleStoring {
    /// The folder the styles are kept in. It is made on the first save.
    public let folder: URL

    /// The largest index read, in bytes: a style of a name of at most
    /// ``PictureStyleName/maximumByteCount`` bytes (escaped in JSON, at most six bytes each), an
    /// identifier and a flag take under 1.6 KB, so 1 MB leaves room for a library of hundreds,
    /// whatever capacity an app chooses, and stops a damaged file from being read whole.
    public static let maximumIndexSize = 1024 * 1024

    /// The index's file name.
    static let indexName = "styles.json"

    /// The extension of a table in the binary form.
    static let tableExtension = "table"

    /// One style in the index.
    struct Entry: Codable, Equatable {
        /// The style's identifier, which names its table file.
        var id: PictureStyleID
        /// The style's name.
        var name: String
        /// Whether the style is enabled.
        var isEnabled: Bool
        /// `true` for a style the app comes with (``PictureStyle/isBuiltIn``), which has no table
        /// file; `nil` for an imported style, as in an index written before 1.3.
        var isBuiltIn: Bool?

        /// Creates an entry.
        ///
        /// - Parameters:
        ///   - id: The style's identifier.
        ///   - name: The style's name.
        ///   - isEnabled: Whether the style is enabled.
        ///   - isBuiltIn: Whether the app comes with the style; `false` by default.
        init(id: PictureStyleID, name: String, isEnabled: Bool, isBuiltIn: Bool = false) {
            self.id = id
            self.name = name
            self.isEnabled = isEnabled
            self.isBuiltIn = isBuiltIn ? true : nil
        }
    }

    /// An index entry that may fail to decode, so one damaged entry leaves the others readable.
    struct LossyEntry: Decodable {
        /// The entry, or `nil` when it didn't decode.
        let entry: Entry?

        /// Decodes an entry, or keeps `nil`.
        ///
        /// - Parameter decoder: The decoder.
        init(from decoder: any Decoder) {
            entry = try? Entry(from: decoder)
        }
    }

    /// The start of a recovered style's name (``recovered()``), followed by a space and a
    /// number: the app's own word, in the person's language.
    public let recoveredName: String

    /// Creates a store.
    ///
    /// - Parameters:
    ///   - folder: The folder, in the app's own container.
    ///   - recoveredName: The start of a recovered style's name, such as "LUT", localized by
    ///     the app. It is cleaned as any style name is; when nothing is left, "LUT" is used.
    public init(folder: URL, recoveredName: String = "LUT") {
        self.folder = folder
        self.recoveredName = PictureStyleName.cleaned(recoveredName) ?? PictureStyleBackup.fallbackFileName
    }

    /// The file a style's table is kept in, in the binary form.
    ///
    /// - Parameter id: The style's identifier.
    /// - Returns: The file's URL.
    func tableURL(_ id: PictureStyleID) -> URL {
        folder.appendingPathComponent(id.rawValue.uuidString + "." + Self.tableExtension)
    }

    /// The file an earlier build kept a style's table in, as `.cube` text.
    ///
    /// - Parameter id: The style's identifier.
    /// - Returns: The file's URL.
    func legacyTableURL(_ id: PictureStyleID) -> URL {
        folder.appendingPathComponent(id.rawValue.uuidString + "." + PictureStyleName.cubeExtension)
    }

    /// The index's URL.
    var indexURL: URL { folder.appendingPathComponent(Self.indexName) }

    /// Whether the index can be opened, or there is none yet. A stored index that can't be
    /// opened, as while the device is locked (complete file protection), means the library
    /// can't be read now, not that it is empty.
    public var isReadable: Bool {
        guard FileManager.default.fileExists(atPath: indexURL.path) else { return true }
        guard let handle = try? FileHandle(forReadingFrom: indexURL) else { return false }
        try? handle.close()
        return true
    }

    /// Reads the index, and checks that each style's table is there, without reading the tables.
    ///
    /// While the library can't be read (``isReadable`` is `false`, as while the device is locked)
    /// this returns no styles, and ``save(_:)`` refuses to write; a caller that keeps what
    /// `load()` returned must read again once ``isReadable`` is `true`, before it saves, as
    /// ``PictureStyles`` does.
    ///
    /// An index that is missing, larger than ``maximumIndexSize`` or that isn't a JSON list
    /// reads as the styles of the table files in the folder (``recovered()``).
    /// An entry that doesn't decode, repeats an identifier, has a name that cleans to nothing,
    /// or whose table file is missing or has the wrong length, is left out. A table whose values
    /// fail the checks when it is first read leaves its style without a table
    /// (``PictureStyle/table``).
    ///
    /// - Returns: The styles, in order.
    public func load() -> [PictureStyle] {
        guard isReadable else { return [] }
        guard let entries = readIndex() else { return recovered() }
        var seen: Set<PictureStyleID> = []
        return entries.compactMap { entry in
            guard seen.insert(entry.id).inserted, let name = PictureStyleName.cleaned(entry.name) else { return nil }
            // A style the app comes with has no table file: only its place and switch are kept.
            if entry.isBuiltIn == true { return .builtInPlace(id: entry.id, name: name, isEnabled: entry.isEnabled) }
            guard let source = tableSource(entry.id) else { return nil }
            return PictureStyle(id: entry.id, name: name, isEnabled: entry.isEnabled, source: source)
        }
    }

    /// The styles whose table files are in the folder when the index is missing or can't be
    /// read, so a damaged index loses the names, order and switches but not the tables. Each is
    /// named ``recoveredName`` and a number, in the order of its identifier, and is turned off, so nothing
    /// changes on the camera until the person looks at them; the next save writes a new index.
    /// At most ``maximumRecoveredStyles`` are read.
    ///
    /// - Returns: The recovered styles.
    func recovered() -> [PictureStyle] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let ids = Set(names.compactMap { name -> PictureStyleID? in
            let url = URL(fileURLWithPath: name)
            guard [Self.tableExtension, PictureStyleName.cubeExtension].contains(url.pathExtension),
                let uuid = UUID(uuidString: url.deletingPathExtension().lastPathComponent)
            else { return nil }
            return PictureStyleID(rawValue: uuid)
        })
        let sorted = ids.sorted { $0.rawValue.uuidString < $1.rawValue.uuidString }.prefix(Self.maximumRecoveredStyles)
        let found = sorted.compactMap { id in tableSource(id).map { (id: id, source: $0) } }
        return found.enumerated().map { number, style in
            PictureStyle(
                id: style.id, name: "\(recoveredName) \(number + 1)", isEnabled: false,
                source: style.source)
        }
    }

    /// The most styles recovered from table files: more than any library the app allows.
    static let maximumRecoveredStyles = 100

    /// The index's entries, or `nil` when it is missing, too large or not a JSON list.
    ///
    /// - Returns: The entries that decoded, in order.
    func readIndex() -> [Entry]? {
        guard let index = Self.read(indexURL, atMost: Self.maximumIndexSize),
            let entries = try? JSONDecoder().decode([LossyEntry].self, from: index)
        else { return nil }
        return entries.compactMap(\.entry)
    }

    /// Where a style's table comes from: its binary file, when it is a regular file whose header
    /// and length are right, or else an earlier build's `.cube` file, when it is a regular file
    /// that isn't too large. A link or folder is never read.
    ///
    /// - Parameter id: The style's identifier.
    /// - Returns: The source, or `nil` when neither file is usable.
    func tableSource(_ id: PictureStyleID) -> PictureStyleTableSource? {
        let url = tableURL(id)
        if Self.isRegularFile(url), let header = Self.read(url, atMost: ColorLookupTable.storageHeaderLength, prefixOnly: true),
            let size = ColorLookupTable.storedSize(header: header),
            Self.fileSize(url) == ColorLookupTable.storedLength(size: size)
        {
            let length = ColorLookupTable.storedLength(size: size)
            return PictureStyleTableSource {
                guard let data = Self.read(url, atMost: length) else { return Self.missingOrUnavailable(url) }
                return (try? ColorLookupTable(storedData: data)).map(PictureStyleTableSource.Reading.table) ?? .damaged
            }
        }
        let legacy = legacyTableURL(id)
        guard Self.isRegularFile(legacy), let size = Self.fileSize(legacy), size <= CubeFile.maximumFileSize
        else { return nil }
        return PictureStyleTableSource { () -> PictureStyleTableSource.Reading in
            guard let data = Self.read(legacy, atMost: CubeFile.maximumFileSize) else {
                return Self.missingOrUnavailable(legacy)
            }
            guard let table = try? ColorLookupTable(cubeFile: data) else { return .damaged }
            // Kept in the binary form from now on; if that fails, the `.cube` file stays.
            if (try? table.storedData.write(to: url, options: [.atomic, .completeFileProtection])) != nil {
                try? FileManager.default.removeItem(at: legacy)
            }
            return .table(table)
        }
    }

    /// Writes each style's table that isn't stored yet (a table never changes under its
    /// identifier), then the index, then removes the table files of styles no longer in the
    /// list. Every file is written atomically with complete file protection.
    ///
    /// A table file is removed only when the index stored before this save could be read, and
    /// only for a style it listed: a damaged index never leads to removing the library's tables.
    /// A style whose table can't be read and has no file is left out of the index.
    ///
    /// - Parameter styles: The styles, in order.
    /// - Throws: ``PictureStyleStoreError/writeFailed`` when the stored library can't be read
    ///   now (``isReadable``), or the folder, a table or the index couldn't be written, or an old
    ///   table couldn't be removed.
    public func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {
        // A library that can't be read now is never written over.
        guard isReadable else { throw .writeFailed }
        let files = FileManager.default
        let previous = files.fileExists(atPath: indexURL.path) ? readIndex() : []
        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            var kept: [PictureStyle] = []
            for style in styles {
                // The table of a style the app comes with stays the app's: it is never stored.
                if !style.isBuiltIn, !files.fileExists(atPath: tableURL(style.id).path)
                    && !files.fileExists(atPath: legacyTableURL(style.id).path)
                {
                    guard let table = style.table else { continue }
                    try table.storedData.write(to: tableURL(style.id), options: [.atomic, .completeFileProtection])
                }
                kept.append(style)
            }
            let entries = kept.map { Entry(id: $0.id, name: $0.name, isEnabled: $0.isEnabled, isBuiltIn: $0.isBuiltIn) }
            try JSONEncoder().encode(entries).write(to: indexURL, options: [.atomic, .completeFileProtection])
            let keptIDs = Set(kept.map(\.id))
            for id in Set((previous ?? []).map(\.id)).subtracting(keptIDs) {
                for url in [tableURL(id), legacyTableURL(id)] where files.fileExists(atPath: url.path) {
                    try files.removeItem(at: url)
                }
            }
        } catch {
            throw .writeFailed
        }
    }

    /// A table file that couldn't be read: damaged when it is gone, unavailable when it is there,
    /// as while the device is locked, so it is tried again later.
    ///
    /// - Parameter url: The file.
    /// - Returns: The reading.
    static func missingOrUnavailable(_ url: URL) -> PictureStyleTableSource.Reading {
        FileManager.default.fileExists(atPath: url.path) ? .unavailable : .damaged
    }

    /// Whether a path is a regular file, not a link or a folder.
    ///
    /// - Parameter url: The path.
    /// - Returns: Whether it is a regular file.
    static func isRegularFile(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType == .typeRegular
    }

    /// A file's size in bytes.
    ///
    /// - Parameter url: The file.
    /// - Returns: The size, or `nil` when the file is missing.
    static func fileSize(_ url: URL) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int
    }

    /// Reads at most a number of bytes of a file, never the whole of a larger one.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - limit: The most bytes read.
    ///   - prefixOnly: Whether the first `limit` bytes of a larger file are wanted; otherwise a
    ///     larger file reads as `nil`.
    /// - Returns: The bytes, or `nil` when the file is missing or larger than `limit`.
    static func read(_ url: URL, atMost limit: Int, prefixOnly: Bool = false) -> Data? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: limit + 1)) ?? Data()
        if data.count <= limit { return data }
        return prefixOnly ? data.prefix(limit) : nil
    }
}
