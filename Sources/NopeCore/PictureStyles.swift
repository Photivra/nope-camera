import Foundation

/// The person's picture style library as an interface uses it: the library, its intents, and
/// saving each change (plan groups PL and PU).
///
/// The interface shows ``library`` and calls the intents; the rules are in
/// ``PictureStyleLibrary``. After each change the library is written to the store; when that
/// fails, ``lastSaveFailed`` is set so the interface can say the change wasn't saved. It sets
/// ``CameraModel/pictureStyles`` from ``library`` so the next photo uses the chosen style.
///
/// ```swift
/// let styles = PictureStyles(store: PictureStyleFileStore(folder: folder), capacity: 25)
/// let result = await styles.importFiles(named: names) { index, limit in
///     PictureStyleFile(fileName: names[index], data: read(index, limit))
/// }
/// model.pictureStyles = styles.library
/// ```
@MainActor
@Observable
public final class PictureStyles {
    /// The person's styles.
    public private(set) var library: PictureStyleLibrary

    /// Whether files are being read for an import (``importFiles(named:read:newID:)``): an
    /// interface shows that it is busy and offers no second import meanwhile.
    public private(set) var isImporting = false

    /// Whether the last change couldn't be written to the store. The change still applies until
    /// the app quits.
    public private(set) var lastSaveFailed = false

    /// Where the styles are kept.
    private let store: any PictureStyleStoring

    /// What the imported tables are for.
    private let use: CubeTableUse

    /// The styles the app comes with, in the app's order.
    private let builtIn: [PictureStyle]

    /// Creates the model and reads the stored styles.
    ///
    /// - Parameters:
    ///   - store: Where the styles are kept.
    ///   - capacity: The most styles the library holds: the app's configuration (decision 211).
    public convenience init(store: any PictureStyleStoring, capacity: Int) {
        self.init(store: store, capacity: capacity, use: .pictureStyle)
    }

    /// Creates the model with styles the app comes with, and reads the stored styles.
    ///
    /// Stability: stable since 1.3.
    ///
    /// The library lists the app's styles with the person's: each of the app's keeps the place
    /// and the switch the store holds for it, and one the store doesn't know yet is listed
    /// after the app's style before it, or first. The person can turn such a style off and move
    /// it, but not rename or delete it, and it takes none of `capacity`. The store is given
    /// every style when a change is saved; ``PictureStyleFileStore`` keeps only the place and
    /// switch of the app's styles, never their tables. A style the app no longer passes is
    /// left out.
    ///
    /// - Parameters:
    ///   - store: Where the styles are kept.
    ///   - capacity: The most imported styles the library holds.
    ///   - builtIn: The app's styles, each made by
    ///     ``PictureStyle/builtIn(named:id:isEnabled:table:)``, in the order a new library
    ///     lists them. A style made another way, or one that repeats an identifier, is ignored.
    public convenience init(store: any PictureStyleStoring, capacity: Int, builtIn: [PictureStyle]) {
        self.init(store: store, capacity: capacity, use: .pictureStyle, builtIn: builtIn)
    }

    /// Creates the model for a use and reads the stored tables. ``ViewfinderTables`` keeps its
    /// list with one of its own, so both kinds of file are imported and stored under the same
    /// checks.
    ///
    /// - Parameters:
    ///   - store: Where the tables are kept.
    ///   - capacity: The most tables the library holds.
    ///   - use: What the tables are for.
    ///   - builtIn: The styles the app comes with; none by default.
    init(store: any PictureStyleStoring, capacity: Int, use: CubeTableUse, builtIn: [PictureStyle] = []) {
        self.store = store
        self.use = use
        var seen: Set<PictureStyleID> = []
        self.builtIn = builtIn.filter { $0.isBuiltIn && seen.insert($0.id).inserted }
        let isReadable = store.isReadable
        isLoaded = isReadable
        library = PictureStyleLibrary(
            styles: Self.listed(isReadable ? store.load() : [], builtIn: self.builtIn), capacity: capacity)
    }

    /// The styles a library lists: the stored ones in their order, with each of the app's styles
    /// in the place the store keeps for it, and the app's styles the store doesn't hold yet.
    ///
    /// - A stored place of a built-in style takes the app's style, with the stored switch; one
    ///   the app no longer has is left out, and so is a stored style that isn't built in but has
    ///   the identifier of one of the app's.
    /// - Each of the app's styles the store doesn't hold is put after the app's style before
    ///   it, or first.
    ///
    /// - Parameters:
    ///   - stored: What the store read.
    ///   - builtIn: The app's styles, each identifier once.
    /// - Returns: The styles, in order.
    static func listed(_ stored: [PictureStyle], builtIn: [PictureStyle]) -> [PictureStyle] {
        let own = Dictionary(uniqueKeysWithValues: builtIn.map { ($0.id, $0) })
        var styles: [PictureStyle] = stored.compactMap { style in
            guard style.isBuiltIn else { return own[style.id] == nil ? style : nil }
            guard var mine = own[style.id] else { return nil }
            mine.isEnabled = style.isEnabled
            return mine
        }
        var place = 0
        for style in builtIn {
            if let index = styles.firstIndex(where: { $0.id == style.id }) {
                place = index + 1
            } else {
                styles.insert(style, at: place)
                place += 1
            }
        }
        return styles
    }

    /// Whether ``library`` was read from the store. `false` when the store couldn't be read at
    /// launch, as while the device is locked: the library then shows no styles until
    /// ``reloadIfNeeded()`` reads it, and nothing is written over the stored one meanwhile.
    public private(set) var isLoaded: Bool

    /// Reads the stored styles when they couldn't be read before and can be now, as after the
    /// device is unlocked. The app calls it when it becomes active, and every intent calls it
    /// first, so a change is never made to, or saved from, a library that wasn't read.
    public func reloadIfNeeded() {
        guard !isLoaded else { return }
        reload()
    }

    /// Reads the stored styles again, replacing ``library``, when the store can be read now.
    ///
    /// Stability: stable since 1.3.
    ///
    /// For a store that something else writes, such as one of the app's own that keeps the
    /// styles in step between the person's devices: call it when the store's contents changed.
    /// A change the person made here was saved before, so nothing of it is lost. Give
    /// ``CameraModel/pictureStyles`` the new ``library`` afterwards, as after any change. While
    /// the store can't be read, as while the device is locked, nothing changes.
    public func reload() {
        guard store.isReadable else { return }
        isLoaded = true
        library = PictureStyleLibrary(styles: Self.listed(store.load(), builtIn: builtIn), capacity: library.capacity)
    }

    /// Imports picked files (``PictureStyleLibrary/importFiles(_:newID:)``) and saves the
    /// library when any was added.
    ///
    /// - Parameters:
    ///   - files: The picked files, in the order picked.
    ///   - newID: Makes each new style's identifier; tests pass a fixed sequence.
    /// - Returns: What happened to each file, or that the selection didn't fit.
    public func importFiles(
        _ files: [PictureStyleFile], newID: () -> PictureStyleID = PictureStyleID.random
    ) -> PictureStyleImportResult {
        reloadIfNeeded()
        return finish(library.importFiles(files, newID: newID))
    }

    /// Imports picked files the way an interface should: the count of `.cube` files is checked
    /// against the room first, before any file is read; which files to read is decided by name,
    /// so a file that is neither a `.cube` file nor the first settings file is never read; then
    /// the files are read and checked one at a time off the main thread, each file's bytes let
    /// go once its table is read. A settings file is read only up to
    /// ``PictureStyleBackup/maximumSettingsFileSize`` plus one byte. The library is saved, off the
    /// main thread too, when any style was added.
    ///
    /// While the files are read and saved, ``isImporting`` is `true`, and a second import is
    /// refused as not fitting (`room` 0) without reading anything.
    ///
    /// - Parameters:
    ///   - fileNames: The picked files' names, in the order picked.
    ///   - read: Reads at most a number of bytes of the file at a place in `fileNames`; called at
    ///     most once per file, off the main thread, in order.
    ///   - newID: Makes each new style's identifier; tests pass a fixed sequence.
    /// - Returns: What happened to each file, or that the selection didn't fit.
    public func importFiles(
        named fileNames: [String], read: @escaping @Sendable (_ index: Int, _ limit: Int) -> PictureStyleFile,
        newID: () -> PictureStyleID = PictureStyleID.random
    ) async -> PictureStyleImportResult {
        reloadIfNeeded()
        let cubeCount = PictureStyleLibrary.cubeFileCount(fileNames)
        let room = isImporting ? 0 : library.room
        guard cubeCount <= room else { return .notEnoughRoom(selected: cubeCount, room: room) }
        isImporting = true
        defer { isImporting = false }
        let use = use
        let limits = Self.readLimits(fileNames, use: use)
        let readFiles = await Task.detached(priority: .userInitiated) {
            fileNames.indices.map { index in
                guard let limit = limits[index] else {
                    // Not read: a later settings file is refused, any other file isn't a style.
                    let content: PictureStyleLibrary.ReadFile.Content =
                        use.readsSettingsFile(fileNames[index]) ? .settings(Data()) : .refused(.notCubeFile)
                    return PictureStyleLibrary.ReadFile(fileName: fileNames[index], content: content)
                }
                return PictureStyleLibrary.read(read(index, limit), use: use)
            }
        }.value
        let result = library.add(readFiles, newID: newID)
        guard Self.addedAny(result) else { return result }
        let saved = library.styles
        let store = store
        let failed = await Task.detached(priority: .userInitiated) {
            do {
                try store.save(saved)
                return false
            } catch {
                return true
            }
        }.value
        lastSaveFailed = failed
        // A change made while the import was saved is saved again, so the store ends with it.
        if library.styles != saved { save() }
        return result
    }

    /// The most bytes to read of each picked file, or `nil` for a file not to read: a `.cube`
    /// file's limit is ``CubeFile/maximumFileSize`` plus one byte, the first settings file's
    /// ``PictureStyleBackup/maximumSettingsFileSize`` plus one byte.
    ///
    /// - Parameters:
    ///   - fileNames: The files' names, in the order picked.
    ///   - use: What the tables are for.
    /// - Returns: One limit or `nil` per file.
    static func readLimits(_ fileNames: [String], use: CubeTableUse = .pictureStyle) -> [Int?] {
        var sawSettings = false
        return fileNames.map { name in
            if use.readsSettingsFile(name) {
                defer { sawSettings = true }
                return sawSettings ? nil : PictureStyleBackup.maximumSettingsFileSize + 1
            }
            return PictureStyleName.isCubeFileName(name) ? CubeFile.maximumFileSize + 1 : nil
        }
    }

    /// Whether an import added a style.
    ///
    /// - Parameter result: The import's result.
    /// - Returns: Whether any item is ``PictureStyleImportItem/added(_:)``.
    static func addedAny(_ result: PictureStyleImportResult) -> Bool {
        guard case .finished(let items) = result else { return false }
        return items.contains { if case .added = $0 { true } else { false } }
    }

    /// Saves the library when an import added a style.
    ///
    /// - Parameter result: The import's result.
    /// - Returns: The result.
    private func finish(_ result: PictureStyleImportResult) -> PictureStyleImportResult {
        if Self.addedAny(result) { save() }
        return result
    }

    /// Renames a style and saves the change (``PictureStyleLibrary/rename(_:to:)``).
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - name: The new name.
    /// - Returns: Whether the style was renamed.
    @discardableResult
    public func rename(_ id: PictureStyleID, to name: String) -> Bool {
        reloadIfNeeded()
        guard library.rename(id, to: name) else { return false }
        save()
        return true
    }

    /// Enables or disables a style and saves the change.
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - isEnabled: Whether it is enabled.
    public func setEnabled(_ id: PictureStyleID, _ isEnabled: Bool) {
        reloadIfNeeded()
        library.setEnabled(id, isEnabled)
        save()
    }

    /// Turns on exactly the styles in a set, as a settings preset saved them, and saves the
    /// change when any switch changed (``PictureStyleLibrary/setEnabledStyles(_:)``).
    ///
    /// - Parameter ids: The styles to turn on.
    public func setEnabledStyles(_ ids: Set<PictureStyleID>) {
        reloadIfNeeded()
        if library.setEnabledStyles(ids) { save() }
    }

    /// Deletes a style and saves the change. A preset or setting that chose it then saves no
    /// style (``CameraModel/pictureStyles``).
    ///
    /// - Parameter id: The style's identifier.
    public func delete(_ id: PictureStyleID) {
        reloadIfNeeded()
        library.delete(id)
        save()
    }

    /// Moves a style to a new place and saves the change.
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - index: Its new place, counted from 0.
    public func move(_ id: PictureStyleID, to index: Int) {
        reloadIfNeeded()
        library.move(id, to: index)
        save()
    }

    /// Writes the library to the store, and records whether that failed.
    private func save() {
        do {
            try store.save(library.styles)
            lastSaveFailed = false
        } catch {
            lastSaveFailed = true
        }
    }
}
