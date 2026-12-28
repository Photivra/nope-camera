import Foundation
import Synchronization
import Testing

@testable import NopeCore

/// The person's viewfinder tables (issue #393, decision V33): imported and stored as safely as
/// picture styles, never one of them, and shown only while the camera records Log.
@MainActor
struct ViewfinderTablesTests {
    /// The bytes of a file DaVinci Resolve could write, titled.
    nonisolated static func log(_ title: String) -> Data {
        CubeText.data("TITLE \"\(title)\"\n" + ShapedCubeFileTests.shaped { (1 - $0, $1, $2) })
    }

    /// The bytes of a plain table, which needs no folding.
    nonisolated static func plain(_ title: String) -> Data {
        CubeText.data(CubeText.threeDimensional(size: 2, header: ["TITLE \"\(title)\""]))
    }

    /// Imports files by name, each with the same bytes unless given its own.
    ///
    /// - Parameters:
    ///   - files: The names and bytes.
    ///   - tables: The list to import into.
    /// - Returns: The result, and which files were read.
    func importing(_ files: [(String, Data)], into tables: ViewfinderTables) async -> (PictureStyleImportResult, [Int]) {
        let read = Mutex<[Int]>([])
        let result = await tables.importFiles(named: files.map(\.0)) { index, limit in
            read.withLock { $0.append(index) }
            return PictureStyleFile(fileName: files[index].0, data: files[index].1.prefix(limit))
        }
        return (result, read.withLock { $0 })
    }

    @Test func aLogTableIsImportedKeptRenamedAndDeleted() async throws {
        let folder = PictureStyleStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PictureStyleFileStore(folder: folder)
        let tables = ViewfinderTables(store: store, capacity: 3)
        #expect(tables.tables.isEmpty && tables.capacity == 3 && tables.room == 3 && !tables.isImporting)
        let (result, _) = await importing([("a.cube", Self.log("Log A")), ("b.cube", CubeText.data("LUT_1D_SIZE 2\n"))], into: tables)
        let first = try #require(tables.tables.first)
        #expect(result == .finished([
            .added(PictureStyleID(rawValue: first.id.rawValue)), .refused(fileName: "b", reason: .malformed),
        ]))
        #expect(first.name == "Log A" && tables.room == 2 && !tables.lastSaveFailed)
        let expected = try ShapedCubeFile(data: Self.log("Log A")).viewfinderTable()
        #expect(first.table?.entries == expected.entries)

        // Another launch reads the same list.
        let again = ViewfinderTables(store: store, capacity: 3).tables
        #expect(again.map(\.id) == [first.id] && again.map(\.name) == ["Log A"])
        #expect(again.first?.table?.entries == expected.entries)
        #expect(tables.rename(first.id, to: " Studio\u{202E} "))
        #expect(!tables.rename(first.id, to: "\u{200B}"))
        #expect(tables.tables.map(\.name) == ["Studio"])
        tables.delete(first.id)
        #expect(tables.tables.isEmpty)
        #expect(ViewfinderTables(store: store, capacity: 3).tables.isEmpty)
    }

    /// Only `.cube` files are read: a list of its own has no backup, so a settings file is refused
    /// unread, and a selection that doesn't fit reads nothing.
    @Test func otherFilesAreRefusedUnread() async {
        let tables = ViewfinderTables(store: PictureStyleStoreTests.FakeStore(), capacity: 1)
        let (result, read) = await importing(
            [("Picture Styles.json", Data("{}".utf8)), ("notes.txt", Data()), ("a.cube", Self.plain("A"))], into: tables)
        #expect(read == [2])
        guard case .finished(let items) = result else { Issue.record("nothing finished"); return }
        #expect(items.count == 3)
        #expect(items[1] == .refused(fileName: "notes.txt", reason: .notCubeFile))
        guard case .refused(_, reason: .notCubeFile) = items[0] else { Issue.record("a settings file was taken"); return }
        let (full, unread) = await importing([("b.cube", Self.plain("B"))], into: tables)
        #expect(full == .notEnoughRoom(selected: 1, room: 0) && unread.isEmpty)
    }

    /// A settings file is no viewfinder table's, also when its bytes are handed over.
    @Test func whichFilesEachUseTakes() {
        let settings = PictureStyleFile(fileName: PictureStyleBackup.settingsFileName, data: Data("{}".utf8))
        guard case .refused(.notCubeFile) = PictureStyleLibrary.read(settings, use: .viewfinder).content else {
            Issue.record("a settings file was read")
            return
        }
        guard case .settings = PictureStyleLibrary.read(settings).content else { Issue.record("not settings"); return }
        let log = PictureStyleFile(fileName: "a.cube", data: Self.log("A"))
        guard case .table = PictureStyleLibrary.read(log, use: .viewfinder).content else { Issue.record("no table"); return }
        // A log table never becomes a picture style (decision V33).
        guard case .refused(.malformed) = PictureStyleLibrary.read(log).content else { Issue.record("a style"); return }
    }

    @Test func theTableShowsOnlyWithLogAndOnlyWhenChosen() async throws {
        let tables = ViewfinderTables(store: PictureStyleStoreTests.FakeStore(), capacity: 2)
        _ = await importing([("a.cube", Self.plain("A")), ("b.cube", Self.plain("B"))], into: tables)
        let second = tables.tables[1]
        var settings = VideoSettings()
        settings.viewfinderTable = second.id
        #expect(tables.selected(in: settings) == nil, "as recorded")
        settings.viewfinderLook = .normalContrast
        #expect(tables.selected(in: settings) == nil)
        settings.viewfinderLook = .ownTable
        #expect(tables.selected(in: settings) == second)
        for format in VideoFormat.allCases {
            #expect(tables.preview(for: settings, recording: format) == (format.logCurve == nil ? nil : second))
        }
        #expect(tables.preview(for: settings, recording: nil) == nil, "not in Video")
        settings.viewfinderTable = nil
        #expect(tables.selected(in: settings) == nil && tables.preview(for: settings, recording: .appleLogProRes422) == nil)
        settings.viewfinderTable = second.id
        tables.delete(second.id)
        #expect(tables.selected(in: settings) == nil)
    }

    /// A stored table that can't be read shows nothing, and is still in the list to delete.
    @Test func aDamagedTableShowsNothing() throws {
        let damaged = PictureStyle(
            id: PictureStyleLibraryTests.id(1), name: "Damaged", isEnabled: true, source: PictureStyleTableSource { nil })
        let tables = ViewfinderTables(store: PictureStyleStoreTests.FakeStore([damaged]), capacity: 2)
        var settings = VideoSettings()
        settings.viewfinderLook = .ownTable
        settings.viewfinderTable = tables.tables.first?.id
        #expect(tables.selected(in: settings)?.table == nil && tables.tables.count == 1)
        #expect(tables.preview(for: settings, recording: .appleLogProRes422) == nil)
    }

    @Test func tablesThatCouldntBeReadAtLaunchAreReadLater() throws {
        /// A store that is closed until it is opened.
        final class LockedStore: PictureStyleStoring, @unchecked Sendable {
            var isReadable = false
            let styles: [PictureStyle]
            init(_ styles: [PictureStyle]) { self.styles = styles }
            func load() -> [PictureStyle] { styles }
            func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {}
        }
        let table = try ShapedCubeFile(data: Self.plain("A")).viewfinderTable()
        let store = LockedStore([PictureStyle(id: PictureStyleLibraryTests.id(1), name: "A", isEnabled: true, table: table)])
        let tables = ViewfinderTables(store: store, capacity: 2)
        #expect(tables.tables.isEmpty)
        store.isReadable = true
        tables.reloadIfNeeded()
        #expect(tables.tables.map(\.name) == ["A"])
    }
}
