import Foundation
import Testing

@testable import NopeCore

/// The picture style library's stored form and import under hostile or damaged input (issue
/// #362): the binary table form, a damaged index, tables read when first used, a library written
/// by an earlier build, and importing with the count checked before any file is read.
@MainActor
struct PictureStyleHardeningTests {
    typealias Color = ColorLookupTable.Color

    /// A table of a size whose entries all differ.
    static func table(size: Int = 3) throws -> ColorLookupTable {
        try PictureStyleStoreTests.table(size: size)
    }

    /// A style numbered `number` holding `table`.
    static func style(_ table: ColorLookupTable, name: String = "Style", number: Int) -> PictureStyle {
        PictureStyleStoreTests.style(table, name: name, number: number)
    }

    /// A store in a new temporary folder.
    static func store() -> PictureStyleFileStore {
        PictureStyleFileStore(folder: PictureStyleStoreTests.folder())
    }

    /// Writes an index of entries.
    static func writeIndex(_ entries: [PictureStyleFileStore.Entry], in store: PictureStyleFileStore) throws {
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(entries).write(to: store.indexURL)
    }

    // MARK: Stored form

    @Test func theStoredFormReadsBackToTheSameTable() throws {
        let table = try Self.table(size: 4)
        let data = table.storedData
        #expect(data.count == ColorLookupTable.storedLength(size: 4))
        #expect(Array(data.prefix(4)) == Array("NPLT".utf8))
        let read = try ColorLookupTable(storedData: data)
        #expect(read.entries == table.entries)
        #expect(read.domainMinimum == table.domainMinimum)
        #expect(read.domainMaximum == table.domainMaximum)
        #expect(read.title == nil)
    }

    @Test func aStoredTableWithAWrongHeaderOrLengthIsRefused() throws {
        let data = try Self.table(size: 2).storedData
        #expect(ColorLookupTable.storedSize(header: data) == 2)
        #expect(ColorLookupTable.storedSize(header: data.prefix(10)) == nil)
        var magic = data
        magic[0] = 0x58
        #expect(ColorLookupTable.storedSize(header: magic) == nil)
        var version = data
        version[4] = 2
        #expect(ColorLookupTable.storedSize(header: version) == nil)
        var size = data
        size[8] = 1
        #expect(ColorLookupTable.storedSize(header: size) == nil)
        size[8] = 0xFF
        #expect(ColorLookupTable.storedSize(header: size) == nil)
        #expect(throws: ColorLookupTableError.malformedLine(line: 0)) { try ColorLookupTable(storedData: data.dropLast()) }
        #expect(throws: ColorLookupTableError.malformedLine(line: 0)) { try ColorLookupTable(storedData: data + Data([0])) }
        #expect(throws: ColorLookupTableError.malformedLine(line: 0)) { try ColorLookupTable(storedData: magic) }
        // A value that isn't a finite number fails the table's own checks.
        var notANumber = data
        let nan = Float.nan.bitPattern
        let offset = ColorLookupTable.storageHeaderLength
        for (index, byte) in [UInt8(nan & 0xFF), UInt8(nan >> 8 & 0xFF), UInt8(nan >> 16 & 0xFF), UInt8(nan >> 24)].enumerated() {
            notANumber[offset + index] = byte
        }
        #expect(throws: ColorLookupTableError.self) { try ColorLookupTable(storedData: notANumber) }
    }

    // MARK: Reading tables when first used

    @Test func aSourceReadsItsTableOnceAndRemembersAFailure() throws {
        let table = try Self.table()
        let reads = Counter()
        let source = PictureStyleTableSource {
            reads.increment()
            return table
        }
        #expect(!source.isLoaded)
        #expect(source.table == table)
        #expect(source.table == table)
        #expect(source.isLoaded)
        #expect(reads.value == 1)
        let failing = PictureStyleTableSource {
            reads.increment()
            return nil
        }
        #expect(failing.table == nil)
        #expect(failing.table == nil)
        #expect(!failing.isLoaded)
        #expect(reads.value == 2)
    }

    @Test func aTableThatCantBeReadNowIsTriedAgain() throws {
        let table = try Self.table()
        let readable = Counter()
        let source = PictureStyleTableSource(reading: { readable.value == 0 ? .unavailable : .table(table) })
        #expect(source.table == nil)
        readable.increment()
        #expect(source.table == table)
        // In the store: a table file that is there but can't be opened is tried again.
        let store = Self.store()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: store.tableURL(PictureStyleLibraryTests.id(1)).path)
            try? FileManager.default.removeItem(at: store.folder)
        }
        try store.save([Self.style(table, number: 1)])
        let loaded = store.load()
        #expect(PictureStyleFileStore.missingOrUnavailable(store.tableURL(PictureStyleLibraryTests.id(1))) == .unavailable)
        #expect(PictureStyleFileStore.missingOrUnavailable(store.folder.appendingPathComponent("gone")) == .damaged)
        let url = store.tableURL(PictureStyleLibraryTests.id(1))
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
        if (try? FileHandle(forReadingFrom: url)) == nil {
            #expect(loaded.first?.table == nil)
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
        #expect(loaded.first?.table == table)
    }

    @Test func stylesCompareTheirTablesOnlyWhenTheirSourcesDiffer() throws {
        let table = try Self.table()
        let source = PictureStyleTableSource { nil }
        let first = PictureStyle(id: PictureStyleLibraryTests.id(1), name: "A", isEnabled: true, source: source)
        #expect(first == first)
        #expect(!source.isLoaded)
        let second = PictureStyle(id: PictureStyleLibraryTests.id(1), name: "A", isEnabled: true, table: table)
        let third = PictureStyle(id: PictureStyleLibraryTests.id(1), name: "A", isEnabled: true, table: table)
        #expect(second == third)
        #expect(first != second)
        #expect(second != Self.style(table, name: "B", number: 1))
    }

    @Test func theStoreReadsNoTableUntilItIsUsed() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let table = try Self.table()
        try store.save([Self.style(table, number: 1)])
        let loaded = store.load()
        #expect(loaded.count == 1)
        #expect(loaded.first?.source.isLoaded == false)
        #expect(loaded.first?.table == table)
        // A stored table whose values are damaged leaves its style without a table.
        var data = table.storedData
        data[ColorLookupTable.storageHeaderLength + 3] = 0x7F
        data[ColorLookupTable.storageHeaderLength + 2] = 0xC0
        try data.write(to: store.tableURL(PictureStyleLibraryTests.id(1)))
        let damaged = store.load()
        #expect(damaged.count == 1)
        #expect(damaged.first?.table == nil)
        // Its library backs up nothing of it.
        let files = PictureStyleBackup.files(of: PictureStyleLibrary(styles: damaged, capacity: 2))
        #expect(files.map(\.fileName) == [PictureStyleBackup.settingsFileName])
        // A table file removed after the library was read leaves its style without a table.
        let removed = store.load()
        try FileManager.default.removeItem(at: store.tableURL(PictureStyleLibraryTests.id(1)))
        #expect(removed.first?.table == nil)
        // A table file of the wrong length is left out without being read.
        try data.dropLast().write(to: store.tableURL(PictureStyleLibraryTests.id(1)))
        #expect(store.load().isEmpty)
    }

    // MARK: A library written by an earlier build

    @Test func anEarlierBuildsCubeTableIsReadOnceAndKeptInTheStoredForm() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let table = try Self.table()
        let id = PictureStyleLibraryTests.id(1)
        try Self.writeIndex([.init(id: id, name: "Old", isEnabled: true)], in: store)
        try Data(table.cubeText(title: nil).utf8).write(to: store.legacyTableURL(id))
        let loaded = store.load()
        #expect(loaded.map(\.name) == ["Old"])
        #expect(!FileManager.default.fileExists(atPath: store.tableURL(id).path))
        // Saving doesn't read or rewrite it.
        try store.save(loaded)
        #expect(!loaded[0].source.isLoaded)
        #expect(loaded[0].table == table)
        #expect(FileManager.default.fileExists(atPath: store.tableURL(id).path))
        #expect(!FileManager.default.fileExists(atPath: store.legacyTableURL(id).path))
        #expect(store.load().first?.table == table)
    }

    @Test func anEarlierBuildsTableStaysWhenTheStoredFormCantBeWritten() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let table = try Self.table()
        let id = PictureStyleLibraryTests.id(1)
        try Self.writeIndex([.init(id: id, name: "Old", isEnabled: true)], in: store)
        try Data(table.cubeText(title: nil).utf8).write(to: store.legacyTableURL(id))
        // A folder where the stored form would go: it can't be read as a table or written over.
        try FileManager.default.createDirectory(at: store.tableURL(id), withIntermediateDirectories: true)
        try Data([1]).write(to: store.tableURL(id).appendingPathComponent("x"))
        #expect(store.load().first?.table == table)
        #expect(FileManager.default.fileExists(atPath: store.legacyTableURL(id).path))
    }

    @Test func anEarlierBuildsTableRemovedAfterLoadingHasNoTable() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let id = PictureStyleLibraryTests.id(1)
        try Self.writeIndex([.init(id: id, name: "Old", isEnabled: true)], in: store)
        try Data(Self.table().cubeText(title: nil).utf8).write(to: store.legacyTableURL(id))
        let loaded = store.load()
        try FileManager.default.removeItem(at: store.legacyTableURL(id))
        #expect(loaded.first?.table == nil)
    }

    @Test func anEarlierBuildsTableThatIsTooLargeOrDamagedIsLeftOut() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let large = PictureStyleLibraryTests.id(1)
        let damaged = PictureStyleLibraryTests.id(2)
        try Self.writeIndex(
            [.init(id: large, name: "Large", isEnabled: true), .init(id: damaged, name: "Damaged", isEnabled: true)],
            in: store)
        try Data(count: CubeFile.maximumFileSize + 1).write(to: store.legacyTableURL(large))
        try Data("LUT_3D_SIZE 2\n".utf8).write(to: store.legacyTableURL(damaged))
        let loaded = store.load()
        #expect(loaded.map(\.name) == ["Damaged"])
        #expect(loaded.first?.table == nil)
    }

    // MARK: A damaged index

    @Test func aDamagedEntryLeavesTheOthersAndARepeatedIdentifierIsReadOnce() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let first = Self.style(try Self.table(), name: "First", number: 1)
        let second = Self.style(try Self.table(), name: "Second", number: 2)
        try store.save([first, second])
        let entries = try JSONEncoder().encode([
            PictureStyleFileStore.Entry(id: first.id, name: "First", isEnabled: true),
            PictureStyleFileStore.Entry(id: first.id, name: "Again", isEnabled: true),
            PictureStyleFileStore.Entry(id: second.id, name: "Second", isEnabled: false),
        ])
        let index = "[{\"id\":7}," + String(decoding: entries.dropFirst(), as: UTF8.self)
        try Data(index.utf8).write(to: store.indexURL)
        #expect(store.load().map(\.name) == ["First", "Second"])
        #expect(store.load().last?.isEnabled == false)
    }

    @Test func aDamagedIndexNeverLeadsToRemovingTables() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let kept = Self.style(try Self.table(), name: "Kept", number: 1)
        try store.save([kept])
        let table = store.tableURL(kept.id)
        // Too large to read: the library opens empty, and the next save keeps the old table.
        try Data(count: PictureStyleFileStore.maximumIndexSize + 1).write(to: store.indexURL)
        #expect(store.load().map(\.name) == ["Style 1"])
        try store.save([])
        #expect(FileManager.default.fileExists(atPath: table.path))
        // Not a JSON list: the same.
        try Data("{}".utf8).write(to: store.indexURL)
        try store.save([])
        #expect(FileManager.default.fileExists(atPath: table.path))
        // A readable index lets a deleted style's table go, in either form.
        try store.save([kept])
        try Data("x".utf8).write(to: store.legacyTableURL(kept.id))
        try store.save([])
        #expect(!FileManager.default.fileExists(atPath: table.path))
        #expect(!FileManager.default.fileExists(atPath: store.legacyTableURL(kept.id).path))
    }

    @Test func aLostIndexIsRebuiltFromTheTableFiles() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        #expect(store.load().isEmpty)
        let first = Self.style(try Self.table(), name: "First", number: 1)
        let second = Self.style(try Self.table(), name: "Second", number: 2)
        let third = Self.style(try Self.table(), name: "Third", number: 3)
        try store.save([third, first, second])
        // An earlier build's table counts too; other files and a damaged table don't.
        try FileManager.default.moveItem(at: store.tableURL(second.id), to: store.legacyTableURL(second.id))
        try Data(PictureStyleStoreTests.table().cubeText(title: nil).utf8).write(to: store.legacyTableURL(second.id))
        try Data("x".utf8).write(to: store.tableURL(third.id))
        try Data("x".utf8).write(to: store.folder.appendingPathComponent("notes.table"))
        try FileManager.default.removeItem(at: store.indexURL)
        let recovered = store.load()
        #expect(recovered.map(\.id) == [first.id, second.id])
        #expect(recovered.map(\.name) == ["Style 1", "Style 2"])
        #expect(recovered.allSatisfy { !$0.isEnabled })
        try store.save(recovered)
        #expect(store.load().map(\.name) == ["Style 1", "Style 2"])
    }

    /// An index that can't be opened, as while the device is locked, reads as nothing and is
    /// never written over. File permissions stand in for data protection; a process that ignores
    /// them (root) can't run this check.
    @Test func anIndexThatCantBeOpenedIsNeitherReadNorWrittenOver() throws {
        let store = Self.store()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: store.indexURL.path)
            try? FileManager.default.removeItem(at: store.folder)
        }
        #expect(store.isReadable)
        let kept = Self.style(try Self.table(), name: "Kept", number: 1)
        try store.save([kept])
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: store.indexURL.path)
        guard (try? FileHandle(forReadingFrom: store.indexURL)) == nil else { return }
        #expect(!store.isReadable)
        #expect(store.load().isEmpty)
        #expect(throws: PictureStyleStoreError.writeFailed) { try store.save([]) }
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: store.indexURL.path)
        #expect(store.load().map(\.name) == ["Kept"])
    }

    /// A store that can't be read until it is told it can.
    final class LockedStore: PictureStyleStoring, @unchecked Sendable {
        var isReadable = false
        var stored: [PictureStyle]
        var saves = 0
        init(_ stored: [PictureStyle]) { self.stored = stored }
        func load() -> [PictureStyle] { isReadable ? stored : [] }
        func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {
            guard isReadable else { throw .writeFailed }
            saves += 1
            stored = styles
        }
    }

    @Test func aLibraryReadWhileLockedIsReadOnceUnlockedBeforeAnyChange() async throws {
        let kept = Self.style(try Self.table(), name: "Kept", number: 1)
        for change in 0..<7 {
            let store = LockedStore([kept])
            let styles = PictureStyles(store: store, capacity: 3)
            #expect(styles.library.styles.isEmpty)
            styles.reloadIfNeeded()
            #expect(styles.library.styles.isEmpty)
            store.isReadable = true
            switch change {
            case 0: styles.reloadIfNeeded()
            case 1: _ = await styles.importFiles(named: ["A.cube"]) { _, _ in Self.cubeFile("A.cube") }
            case 2: _ = styles.importFiles([Self.cubeFile("A.cube")])
            case 3: styles.rename(kept.id, to: "Renamed")
            case 4: styles.setEnabled(kept.id, false)
            case 5: styles.setEnabledStyles([])
            default: styles.move(kept.id, to: 0)
            }
            #expect(styles.library.style(kept.id) != nil, "change \(change)")
            #expect(store.stored.contains { $0.id == kept.id }, "change \(change)")
            styles.delete(kept.id)
            #expect(store.stored.isEmpty || store.stored.allSatisfy { $0.id != kept.id })
        }
    }

    @Test func aRecoveredNameIsTheAppsWord() throws {
        let store = PictureStyleFileStore(folder: PictureStyleStoreTests.folder(), recoveredName: "Stil")
        defer { try? FileManager.default.removeItem(at: store.folder) }
        #expect(store.recoveredName == "Stil")
        #expect(PictureStyleFileStore(folder: store.folder, recoveredName: "\u{200B}").recoveredName == "Style")
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        try Self.table().storedData.write(to: store.tableURL(PictureStyleLibraryTests.id(1)))
        // A link named like a table is never read.
        try FileManager.default.createSymbolicLink(
            at: store.legacyTableURL(PictureStyleLibraryTests.id(2)), withDestinationURL: store.tableURL(PictureStyleLibraryTests.id(1)))
        #expect(store.load().map(\.name) == ["Stil 1"])
    }

    @Test func aStyleWithoutATableOrAFileIsLeftOutOfTheIndex() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let lost = PictureStyle(
            id: PictureStyleLibraryTests.id(1), name: "Lost", isEnabled: true, source: PictureStyleTableSource { nil })
        let kept = Self.style(try Self.table(), name: "Kept", number: 2)
        try store.save([lost, kept])
        #expect(store.load().map(\.name) == ["Kept"])
    }

    @Test func aFileIsReadOnlyUpToItsLimit() throws {
        let store = Self.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        let file = store.folder.appendingPathComponent("f")
        try Data([1, 2, 3, 4]).write(to: file)
        #expect(PictureStyleFileStore.read(file, atMost: 4) == Data([1, 2, 3, 4]))
        #expect(PictureStyleFileStore.read(file, atMost: 3) == nil)
        #expect(PictureStyleFileStore.read(file, atMost: 3, prefixOnly: true) == Data([1, 2, 3]))
        #expect(PictureStyleFileStore.read(store.folder.appendingPathComponent("missing"), atMost: 3) == nil)
        // At the end of an empty file there is nothing to read: no bytes, not a missing file.
        let empty = store.folder.appendingPathComponent("empty")
        try Data().write(to: empty)
        #expect(PictureStyleFileStore.read(empty, atMost: 3) == Data())
        // A folder opens but can't be read: it reads as no bytes, or not at all.
        #expect((PictureStyleFileStore.read(store.folder, atMost: 3) ?? Data()).isEmpty)
        #expect(!PictureStyleFileStore.isRegularFile(store.folder))
        #expect(PictureStyleFileStore.isRegularFile(file))
        #expect(PictureStyleFileStore.fileSize(file) == 4)
        #expect(PictureStyleFileStore.fileSize(store.folder.appendingPathComponent("missing")) == nil)
    }

    // MARK: Importing

    /// Counts calls from any thread.
    final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        var value: Int { lock.withLock { count } }
        func increment() { lock.withLock { count += 1 } }
    }

    /// A picked file holding an identity table of size 2.
    nonisolated static func cubeFile(_ name: String) -> PictureStyleFile {
        PictureStyleFile(fileName: name, data: CubeText.data(CubeText.threeDimensional(size: 2)))
    }

    @Test func aSelectionThatDoesntFitIsRefusedBeforeAnyFileIsRead() async {
        let styles = PictureStyles(store: PictureStyleStoreTests.FakeStore(), capacity: 2)
        let reads = Counter()
        let names = ["A.cube", "B.cube", "C.cube", "Picture Styles.json"]
        let result = await styles.importFiles(named: names) { index, _ in
            reads.increment()
            return Self.cubeFile(names[index])
        }
        #expect(result == .notEnoughRoom(selected: 3, room: 2))
        #expect(reads.value == 0)
        #expect(!styles.isImporting)
    }

    @Test func filesAreReadOneAtATimeAndAddedInOrder() async {
        let store = PictureStyleStoreTests.FakeStore()
        let styles = PictureStyles(store: store, capacity: 3)
        let reads = Counter()
        let ids = PictureStyleLibraryTests.IDSequence()
        let names = ["A.cube", "notes.txt", "B.cube"]
        let result = await styles.importFiles(named: names, read: { index, _ in
            reads.increment()
            return Self.cubeFile(names[index])
        }, newID: ids.make)
        #expect(
            result
                == .finished([
                    .added(PictureStyleLibraryTests.id(1)), .refused(fileName: "notes.txt", reason: .notCubeFile),
                    .added(PictureStyleLibraryTests.id(2)),
                ]))
        // The file that isn't a .cube file is refused by its name, without being read.
        #expect(reads.value == 2)
        #expect(store.saves == 1)
        #expect(styles.library.styles.map(\.name) == ["A", "B"])
        // Nothing added: nothing saved.
        _ = await styles.importFiles(named: ["x.txt"]) { _, _ in PictureStyleFile(fileName: "x.txt", data: Data()) }
        #expect(store.saves == 1)
    }

    @Test func aSecondImportWhileTheFirstIsReadingIsRefused() async {
        let styles = PictureStyles(store: PictureStyleStoreTests.FakeStore(), capacity: 3)
        let gate = DispatchSemaphore(value: 0)
        let first = Task {
            await styles.importFiles(named: ["A.cube"]) { _, _ in
                gate.wait()
                return Self.cubeFile("A.cube")
            }
        }
        while !styles.isImporting { await Task.yield() }
        let reads = Counter()
        let second = await styles.importFiles(named: ["B.cube"]) { _, _ in
            reads.increment()
            return Self.cubeFile("B.cube")
        }
        #expect(second == .notEnoughRoom(selected: 1, room: 0))
        #expect(reads.value == 0)
        gate.signal()
        if case .finished(let items) = await first.value {
            #expect(items.count == 1)
        } else {
            Issue.record("The first import didn't finish.")
        }
        #expect(!styles.isImporting)
        #expect(styles.library.styles.count == 1)
    }

    @Test func onlyTheFirstSettingsFileIsReadAndOnlyUpToItsLimit() async {
        #expect(
            PictureStyles.readLimits(["A.cube", "Picture Styles.json", "picture styles.JSON", "notes.txt"])
                == [CubeFile.maximumFileSize + 1, PictureStyleBackup.maximumSettingsFileSize + 1, nil, nil])
        let styles = PictureStyles(store: PictureStyleStoreTests.FakeStore(), capacity: 2)
        let limits = Limits()
        let names = ["A.cube", "Picture Styles.json", "Picture Styles.json"]
        let settings = Data(#"{"version":1,"styles":[{"name":"Warm","file":"A.cube","enabled":false}]}"#.utf8)
        let result = await styles.importFiles(named: names) { index, limit in
            limits.add(index, limit)
            return index == 0 ? Self.cubeFile("A.cube") : PictureStyleFile(fileName: names[index], data: settings)
        }
        #expect(
            result
                == .finished([.added(styles.library.styles[0].id), .restoredSettings, .refusedSettings]))
        #expect(limits.all.map(\.0) == [0, 1])
        #expect(limits.all.map(\.1) == [CubeFile.maximumFileSize + 1, PictureStyleBackup.maximumSettingsFileSize + 1])
        #expect(styles.library.styles.map(\.name) == ["Warm"])
    }

    @Test func anImportsFailedSaveIsReported() async {
        let store = PictureStyleStoreTests.FakeStore()
        store.fails = true
        let styles = PictureStyles(store: store, capacity: 2)
        _ = await styles.importFiles(named: ["A.cube"]) { _, _ in Self.cubeFile("A.cube") }
        #expect(styles.lastSaveFailed)
        #expect(styles.library.styles.count == 1)
        store.fails = false
        _ = await styles.importFiles(named: ["B.cube"]) { _, _ in Self.cubeFile("B.cube") }
        #expect(!styles.lastSaveFailed)
        #expect(store.stored.count == 2)
    }

    /// A store whose first save waits for a gate.
    final class GatedStore: PictureStyleStoring, @unchecked Sendable {
        let gate = DispatchSemaphore(value: 0)
        private let lock = NSLock()
        private var savesSoFar = 0
        private var kept: [PictureStyle] = []
        var saves: Int { lock.withLock { savesSoFar } }
        var stored: [PictureStyle] { lock.withLock { kept } }
        func load() -> [PictureStyle] { [] }
        func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {
            let isFirst = lock.withLock {
                savesSoFar += 1
                return savesSoFar == 1
            }
            if isFirst { gate.wait() }
            lock.withLock { kept = styles }
        }
    }

    @Test func aChangeMadeWhileAnImportIsSavedIsSavedLast() async {
        let store = GatedStore()
        let styles = PictureStyles(store: store, capacity: 2)
        let ids = PictureStyleLibraryTests.IDSequence()
        let importing = Task { await styles.importFiles(named: ["A.cube"], read: { _, _ in Self.cubeFile("A.cube") }, newID: ids.make) }
        while store.saves == 0 { await Task.yield() }
        styles.setEnabled(PictureStyleLibraryTests.id(1), false)
        store.gate.signal()
        _ = await importing.value
        #expect(store.saves == 3)
        #expect(store.stored.first?.isEnabled == false)
    }

    /// Records each read's place and limit from any thread.
    final class Limits: @unchecked Sendable {
        private let lock = NSLock()
        private var reads: [(Int, Int)] = []
        var all: [(Int, Int)] { lock.withLock { reads } }
        func add(_ index: Int, _ limit: Int) { lock.withLock { reads.append((index, limit)) } }
    }

    @Test func theSwipePassesOverAStyleWithoutATable() throws {
        let good = Self.style(try Self.table(), name: "Good", number: 1)
        let lost = PictureStyle(
            id: PictureStyleLibraryTests.id(2), name: "Lost", isEnabled: true, source: PictureStyleTableSource { nil })
        let library = PictureStyleLibrary(styles: [good, lost], capacity: 2)
        #expect(library.step(.next, from: good.id) == nil)
        #expect(library.step(.previous, from: nil) == good.id)
        #expect(library.step(.next, from: nil) == good.id)
    }

    @Test func readFilesThatNoLongerFitAreNotAdded() {
        var library = PictureStyleLibrary(capacity: 1)
        let read = [Self.cubeFile("A.cube"), Self.cubeFile("B.cube")].map(PictureStyleLibrary.read)
        #expect(library.add(read, newID: PictureStyleID.random) == .notEnoughRoom(selected: 2, room: 1))
        #expect(library.styles.isEmpty)
        #expect(PictureStyleLibrary.cubeFileCount(["a.CUBE", "b.json", "c.cube"]) == 2)
    }
}
