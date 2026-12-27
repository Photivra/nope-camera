import Foundation

/// A file the person picked to import as a picture style: its name and bytes, read once by the
/// interface under the file's security scope (plan section 4.2). No path or bookmark is kept.
public struct PictureStyleFile: Equatable, Sendable {
    /// The file's name, such as `Warm.cube`. Only its last path component is used.
    public var fileName: String
    /// The file's bytes. The interface reads at most ``CubeFile/maximumFileSize`` plus one byte,
    /// so a larger file is refused without being read whole.
    public var data: Data

    /// Creates a picked file.
    ///
    /// - Parameters:
    ///   - fileName: The file's name.
    ///   - data: The file's bytes.
    public init(fileName: String, data: Data) {
        self.fileName = fileName
        self.data = data
    }
}

/// Why a picked file didn't become a picture style. An interface shows one plain sentence for
/// each, never a path or a system error's text (AGENTS.md, "Security checks").
public enum PictureStyleRefusal: Equatable, Sendable {
    /// The file's name doesn't end in `.cube`.
    case notCubeFile
    /// The file is larger than ``CubeFile/maximumFileSize``.
    case tooLarge
    /// The table's size isn't one the app takes: a three-dimensional size outside
    /// ``ColorLookupTable/sizeRange``, or a one-dimensional size outside
    /// ``OneDimensionalColorLookupTable/sizeRange``.
    case unsupportedTableSize
    /// The file isn't a valid `.cube` file: a malformed line or number, a value out of range,
    /// a wrong number of entries, an unknown keyword, or characters the format doesn't allow.
    case malformed

    /// The refusal for an error of the `.cube` reader.
    ///
    /// - Parameter error: The reader's error.
    init(_ error: ColorLookupTableError) {
        switch error {
        case .fileTooLarge: self = .tooLarge
        case .sizeOutOfRange: self = .unsupportedTableSize
        case .lineTooLong, .invalidCharacter, .malformedLine, .numberOutOfRange, .unsupportedKeyword,
            .repeatedKeyword, .keywordAfterTableData, .conflictingTableKinds, .tableDataBeforeSize, .missingSize,
            .invalidDomain, .tooManyEntries, .wrongEntryCount, .invalidEntry, .oneDimensionalTable:
            self = .malformed
        }
    }
}

/// What happened to one picked file.
public enum PictureStyleImportItem: Equatable, Sendable {
    /// The file became the style with this identifier.
    case added(PictureStyleID)
    /// The file was refused. `fileName` is the file's name cleaned by ``PictureStyleName``
    /// (an empty string when nothing readable is left), for the summary.
    case refused(fileName: String, reason: PictureStyleRefusal)
    /// A backup's settings file was read, and its names, order and enabled states applied to
    /// the styles imported with it (plan section 4.6).
    case restoredSettings
    /// A backup's settings file was refused: it is too large, doesn't decode, is of a later
    /// version, names a file that wasn't imported with it, or is a second settings file. The
    /// `.cube` files imported anyway.
    case refusedSettings
}

/// The outcome of importing a selection of files (plan section 4.2).
public enum PictureStyleImportResult: Equatable, Sendable {
    /// The selection has more `.cube` files than the library has room for, so nothing was
    /// added. The message says how many fit: `room`.
    case notEnoughRoom(selected: Int, room: Int)
    /// Each file was read on its own: one item per file, in the order picked.
    case finished([PictureStyleImportItem])
}

/// What an imported table is for, which decides the files it can come from.
enum CubeTableUse: Sendable {
    /// A picture style, for the copies and the viewfinder: the files of the Cube LUT
    /// Specification, and a backup's settings file.
    case pictureStyle
    /// A viewfinder table, for previewing log video only (decision V33): those files and DaVinci
    /// Resolve's (``ShapedCubeFile``). It has no backup, so a settings file isn't one of its
    /// files.
    case viewfinder

    /// Whether a file is read as a backup's settings.
    ///
    /// - Parameter fileName: The file's name.
    /// - Returns: Whether it is.
    func readsSettingsFile(_ fileName: String) -> Bool {
        self == .pictureStyle && PictureStyleBackup.isSettingsFile(fileName)
    }

    /// Reads and checks a file's table, as one three-dimensional table.
    ///
    /// - Parameter data: The file's bytes.
    /// - Returns: The table.
    /// - Throws: A ``ColorLookupTableError`` for a file this use doesn't take.
    func table(from data: Data) throws(ColorLookupTableError) -> ColorLookupTable {
        switch self {
        case .viewfinder: return try ShapedCubeFile(data: data).viewfinderTable()
        case .pictureStyle:
            switch try CubeFile(data: data) {
            case .threeDimensional(let table): return table
            case .oneDimensional(let table): return ColorLookupTable(expanding: table)
            }
        }
    }
}

/// Which way the viewfinder's swipe steps through the styles (PS6).
public enum PictureStyleStep: Equatable, Sendable {
    /// To the next style in library order.
    case next
    /// To the previous style in library order.
    case previous
}

/// The person's picture styles: an ordered library of at most ``capacity`` styles, each
/// enabled or disabled, renamed and deleted on its own (plan decisions PS5 to PS7, PS10).
///
/// It holds the rules; an interface only shows it and calls it. It reads no file and keeps no
/// path: the interface passes each picked file's bytes (``PictureStyleFile``).
///
/// ```swift
/// var library = PictureStyleLibrary(capacity: 25)
/// let result = library.importFiles([PictureStyleFile(fileName: "Warm.cube", data: data)])
/// let next = library.step(.next, from: nil)   // the first enabled style
/// ```
public struct PictureStyleLibrary: Equatable, Sendable {
    /// The styles, in the person's order.
    public private(set) var styles: [PictureStyle]
    /// The most styles the library holds. App configuration with no package default (plan
    /// decision 211); the repository's app sets its value in `App/NopeUI/Configs/`.
    public let capacity: Int

    /// Creates a library.
    ///
    /// - Parameters:
    ///   - styles: The styles, in order. Imported styles beyond `capacity` are dropped; the
    ///     styles the app comes with (``PictureStyle/isBuiltIn``) are all kept.
    ///   - capacity: The most imported styles the library holds; a negative value is read as 0.
    public init(styles: [PictureStyle] = [], capacity: Int) {
        self.capacity = max(capacity, 0)
        var left = self.capacity
        self.styles = styles.filter { style in
            guard !style.isBuiltIn else { return true }
            left -= 1
            return left >= 0
        }
    }

    /// How many more styles fit. The styles the app comes with take no room.
    public var room: Int { capacity - styles.count { !$0.isBuiltIn } }

    /// The enabled styles, in library order: the steps of the swipe after None.
    public var enabledStyles: [PictureStyle] { styles.filter(\.isEnabled) }

    /// The style with an identifier.
    ///
    /// - Parameter id: The identifier.
    /// - Returns: The style, or `nil` when the library has none with it.
    public func style(_ id: PictureStyleID) -> PictureStyle? {
        styles.first { $0.id == id }
    }

    /// Imports picked files, each read and checked on its own (plan section 4.2, issue #357).
    ///
    /// A valid file becomes an enabled style at the end of the library, named from its `TITLE`
    /// line or else its file name. A one-dimensional table is expanded to three dimensions
    /// (PS17). When the selection has more `.cube` files than ``room``, nothing is added.
    ///
    /// This reads every file on the calling thread; an interface imports with
    /// ``PictureStyles/importFiles(named:read:newID:)``, which checks the count before reading any
    /// file and reads them off the main thread.
    ///
    /// - Parameters:
    ///   - files: The picked files, in the order picked.
    ///   - newID: Makes the identifier of each new style; tests pass a fixed sequence.
    /// - Returns: What happened to each file, or that the selection didn't fit.
    public mutating func importFiles(
        _ files: [PictureStyleFile], newID: () -> PictureStyleID = PictureStyleID.random
    ) -> PictureStyleImportResult {
        let cubeCount = Self.cubeFileCount(files.map(\.fileName))
        guard cubeCount <= room else { return .notEnoughRoom(selected: cubeCount, room: room) }
        return add(files.map(Self.read), newID: newID)
    }

    /// How many of a selection's files are `.cube` files, each of which takes a place in the
    /// library.
    ///
    /// - Parameter fileNames: The files' names.
    /// - Returns: The count.
    public static func cubeFileCount(_ fileNames: [String]) -> Int {
        fileNames.filter(PictureStyleName.isCubeFileName).count
    }

    /// One picked file, read and checked, before it is added (``read(_:)``).
    public struct ReadFile: Sendable {
        /// What the file holds.
        enum Content: Sendable {
            /// A valid table.
            case table(ColorLookupTable)
            /// A backup's settings file.
            case settings(Data)
            /// A refused file.
            case refused(PictureStyleRefusal)
        }

        /// The file's name.
        let fileName: String
        /// What it holds.
        let content: Content

        /// Creates a read file.
        ///
        /// - Parameters:
        ///   - fileName: The file's name.
        ///   - content: What it holds.
        init(fileName: String, content: Content) {
            self.fileName = fileName
            self.content = content
        }
    }

    /// Reads and checks one picked file: the slow part of an import, which needs no library and
    /// so can run off the main thread. The file's bytes aren't kept.
    ///
    /// - Parameter file: The picked file.
    /// - Returns: The file's table, its settings or why it was refused.
    public static func read(_ file: PictureStyleFile) -> ReadFile {
        read(file, use: .pictureStyle)
    }

    /// Reads and checks one picked file for a use (``read(_:)``).
    ///
    /// - Parameters:
    ///   - file: The picked file.
    ///   - use: What the table is for.
    /// - Returns: The file's table, its settings or why it was refused.
    static func read(_ file: PictureStyleFile, use: CubeTableUse) -> ReadFile {
        if use.readsSettingsFile(file.fileName) {
            return ReadFile(fileName: file.fileName, content: .settings(file.data))
        }
        guard PictureStyleName.isCubeFileName(file.fileName) else {
            return ReadFile(fileName: file.fileName, content: .refused(.notCubeFile))
        }
        do throws(ColorLookupTableError) {
            return ReadFile(fileName: file.fileName, content: .table(try use.table(from: file.data)))
        } catch {
            return ReadFile(fileName: file.fileName, content: .refused(PictureStyleRefusal(error)))
        }
    }

    /// Adds read files to the library, as ``importFiles(_:newID:)`` does once each file is read.
    /// When the files hold more tables than ``room``, nothing is added: the library may have
    /// changed while they were read.
    ///
    /// - Parameters:
    ///   - files: The read files, in the order picked.
    ///   - newID: Makes the identifier of each new style.
    /// - Returns: What happened to each file, or that the selection didn't fit.
    public mutating func add(_ files: [ReadFile], newID: () -> PictureStyleID) -> PictureStyleImportResult {
        let cubeCount = Self.cubeFileCount(files.map(\.fileName))
        guard cubeCount <= room else { return .notEnoughRoom(selected: cubeCount, room: room) }
        var items: [PictureStyleImportItem] = []
        var addedByFileName: [String: PictureStyleID] = [:]
        var settingsFiles: [Data] = []
        for file in files {
            let shownName = PictureStyleName.cleaned(fileName: file.fileName) ?? ""
            switch file.content {
            case .settings(let data):
                settingsFiles.append(data)
            case .refused(let reason):
                items.append(.refused(fileName: shownName, reason: reason))
            case .table(let table):
                // A file name with nothing readable in it (" .cube") and no usable title: the
                // style still gets a name, or the store would drop it at the next launch.
                let name =
                    table.title.flatMap { PictureStyleName.cleaned($0) }
                    ?? PictureStyleName.cleaned(fileName: file.fileName) ?? PictureStyleBackup.fallbackFileName
                let style = PictureStyle(id: newID(), name: name, isEnabled: true, table: table)
                styles.append(style)
                items.append(.added(style.id))
                addedByFileName[file.fileName.lowercased()] = style.id
            }
        }
        for (index, data) in settingsFiles.enumerated() {
            let restored = index == 0 && restore(PictureStyleBackup.settings(from: data), to: addedByFileName)
            items.append(restored ? .restoredSettings : .refusedSettings)
        }
        return .finished(items)
    }

    /// Applies a backup's settings to the styles imported with it: their names, enabled states
    /// and order (plan section 4.6). Nothing is applied unless every entry names a file that was
    /// imported. An entry's name is cleaned as an imported name is; one that cleans to nothing
    /// keeps the imported name.
    ///
    /// - Parameters:
    ///   - settings: The settings, or `nil` when the file couldn't be read.
    ///   - addedByFileName: The styles just imported, by their file names, lowercased.
    /// - Returns: Whether the settings were applied.
    private mutating func restore(
        _ settings: PictureStyleBackup.Settings?, to addedByFileName: [String: PictureStyleID]
    ) -> Bool {
        guard let settings else { return false }
        let ids = settings.styles.compactMap { addedByFileName[$0.file.lowercased()] }
        guard ids.count == settings.styles.count, Set(ids).count == ids.count else { return false }
        for (entry, id) in zip(settings.styles, ids) {
            rename(id, to: entry.name)
            setEnabled(id, entry.enabled)
        }
        // The restored styles take the settings' order, in the places the import gave them.
        let places = styles.indices.filter { ids.contains(styles[$0].id) }
        let ordered = ids.compactMap { style($0) }
        for (place, style) in zip(places, ordered) { styles[place] = style }
        return true
    }

    /// Renames a style.
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - name: The new name, cleaned by ``PictureStyleName/cleaned(_:)``.
    /// - Returns: Whether the style was renamed: `false` when the library has no such style or
    ///   nothing readable is left of the name.
    @discardableResult
    public mutating func rename(_ id: PictureStyleID, to name: String) -> Bool {
        guard let index = styles.firstIndex(where: { $0.id == id }), !styles[index].isBuiltIn,
            let cleaned = PictureStyleName.cleaned(name)
        else { return false }
        styles[index].name = cleaned
        return true
    }

    /// Enables or disables a style. Nothing happens when the library has no such style.
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - isEnabled: Whether it is enabled.
    public mutating func setEnabled(_ id: PictureStyleID, _ isEnabled: Bool) {
        guard let index = styles.firstIndex(where: { $0.id == id }) else { return }
        styles[index].isEnabled = isEnabled
    }

    /// Turns on exactly the styles in a set and turns off every other one, as a settings preset
    /// saved them (plan section 4.6). An identifier of a style that was deleted is ignored.
    ///
    /// - Parameter ids: The styles to turn on.
    /// - Returns: Whether any style's switch changed.
    @discardableResult
    public mutating func setEnabledStyles(_ ids: Set<PictureStyleID>) -> Bool {
        var changed = false
        for index in styles.indices where styles[index].isEnabled != ids.contains(styles[index].id) {
            styles[index].isEnabled.toggle()
            changed = true
        }
        return changed
    }

    /// Deletes a style. Nothing happens when the library has no such style.
    ///
    /// - Parameter id: The style's identifier.
    public mutating func delete(_ id: PictureStyleID) {
        styles.removeAll { $0.id == id && !$0.isBuiltIn }
    }

    /// Moves a style to a new place in the order.
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - index: Its new place, counted from 0; a place past the end moves it to the end, and a
    ///     negative one to the start.
    public mutating func move(_ id: PictureStyleID, to index: Int) {
        guard let from = styles.firstIndex(where: { $0.id == id }) else { return }
        let style = styles.remove(at: from)
        styles.insert(style, at: min(max(index, 0), styles.count))
    }

    /// The style a swipe steps to (PS6, PS7): the steps are None, then the enabled styles in
    /// library order, and the swipe wraps around. A style whose stored table can't be read
    /// (``PictureStyle/table``) is passed over.
    ///
    /// - Parameters:
    ///   - direction: Which way the swipe went.
    ///   - current: The chosen style, or `nil` for None. A style that is deleted or disabled is
    ///     read as None.
    /// - Returns: The style to choose, or `nil` for None. With no enabled style it is `nil`;
    ///   the interface then shows the hint when the app's configuration asks for it (PS19).
    public func step(_ direction: PictureStyleStep, from current: PictureStyleID?) -> PictureStyleID? {
        let order: [PictureStyle?] = [nil] + enabledStyles
        var index = order.firstIndex { $0?.id == current } ?? 0
        let offset = direction == .next ? 1 : order.count - 1
        repeat {
            index = (index + offset) % order.count
            // A style whose stored table can't be read is passed over: it would apply nothing.
            // Only the styles stepped onto are read.
        } while order[index].map { $0.table == nil } ?? false
        return order[index]?.id
    }
}
