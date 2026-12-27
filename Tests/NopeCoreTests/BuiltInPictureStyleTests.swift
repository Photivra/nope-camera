import Foundation
import Testing

@testable import NopeCore

/// The styles an app makes itself: a style for a store of its own, the styles it comes with, and
/// reading a store again after something else wrote it.
@MainActor
struct BuiltInPictureStyleTests {
    typealias FakeStore = PictureStyleStoreTests.FakeStore

    /// A style the app comes with.
    static func builtIn(_ name: String, _ number: Int, isEnabled: Bool = true) throws -> PictureStyle {
        let table = try PictureStyleStoreTests.table()
        return try #require(
            PictureStyle.builtIn(named: name, id: PictureStyleLibraryTests.id(number), isEnabled: isEnabled, table: table))
    }

    /// A style the person imported.
    static func imported(_ name: String, _ number: Int) throws -> PictureStyle {
        PictureStyleStoreTests.style(try PictureStyleStoreTests.table(), name: name, number: number)
    }

    // MARK: Making a style

    @Test func anAppMakesAStyleForAStoreOfItsOwn() throws {
        let table = try PictureStyleStoreTests.table()
        let id = PictureStyleLibraryTests.id(7)
        let style = try #require(PictureStyle(named: "  Warm\n", id: id, table: table))
        #expect(style.id == id && style.name == "Warm" && style.isEnabled && !style.isBuiltIn && style.table == table)
        #expect(style == PictureStyle(id: id, name: "Warm", isEnabled: true, table: table))
        #expect(PictureStyle(named: "Off", id: id, isEnabled: false, table: table)?.isEnabled == false)
        // A name with nothing left of it makes no style.
        #expect(PictureStyle(named: " \n", id: id, table: table) == nil)
    }

    @Test func anAppMakesAStyleItComesWith() throws {
        let table = try PictureStyleStoreTests.table()
        let id = PictureStyleLibraryTests.id(8)
        let style = try #require(PictureStyle.builtIn(named: " Warm ", id: id, table: table))
        #expect(style.name == "Warm" && style.isEnabled && style.isBuiltIn && style.table == table)
        #expect(PictureStyle.builtIn(named: "Off", id: id, isEnabled: false, table: table)?.isEnabled == false)
        #expect(PictureStyle.builtIn(named: "", id: id, table: table) == nil)
        // The same values as an imported style are another style.
        #expect(style != PictureStyle(id: id, name: "Warm", isEnabled: true, table: table))
    }

    // MARK: The library's rules

    @Test func aBuiltInStyleTakesNoRoomAndIsNeitherRenamedNorDeleted() throws {
        let warm = try Self.builtIn("Warm", 1), cool = try Self.builtIn("Cool", 2)
        let mine = try Self.imported("Mine", 3), other = try Self.imported("Other", 4)
        var library = PictureStyleLibrary(styles: [warm, mine, cool, other], capacity: 1)
        // Capacity counts the imported styles only, and never drops one of the app's.
        #expect(library.styles == [warm, mine, cool])
        #expect(library.room == 0)
        #expect(PictureStyleLibrary(styles: [warm, cool], capacity: 2).room == 2)

        let renamedBuiltIn = library.rename(warm.id, to: "Hot")
        library.delete(warm.id)
        #expect(!renamedBuiltIn && library.styles == [warm, mine, cool])
        let renamedMine = library.rename(mine.id, to: "Yours")
        #expect(renamedMine)
        library.delete(mine.id)
        #expect(library.styles == [warm, cool])

        // It can be turned off and moved, as the person's own styles can.
        library.setEnabled(warm.id, false)
        library.move(warm.id, to: 1)
        #expect(library.styles.map(\.id) == [cool.id, warm.id])
        #expect(library.enabledStyles == [cool])
    }

    @Test func aBackupHoldsOnlyThePersonsStyles() throws {
        let library = PictureStyleLibrary(
            styles: [try Self.builtIn("Warm", 1), try Self.imported("Mine", 2)], capacity: 5)
        let files = PictureStyleBackup.files(of: library)
        #expect(files.map(\.fileName) == ["Mine.cube", PictureStyleBackup.settingsFileName])
        let settingsFile = try #require(files.last)
        let settings = try #require(PictureStyleBackup.settings(from: settingsFile.data))
        #expect(settings.styles.map(\.name) == ["Mine"])
    }

    // MARK: The model

    @Test func aNewLibraryListsTheAppsStylesInTheAppsOrder() throws {
        let warm = try Self.builtIn("Warm", 1), cool = try Self.builtIn("Cool", 2)
        let store = FakeStore()
        let styles = PictureStyles(store: store, capacity: 2, builtIn: [warm, cool, warm, try Self.imported("Not built in", 9)])
        #expect(styles.library.styles == [warm, cool])
        #expect(styles.library.room == 2)
        #expect(store.saves == 0)
        // Without any, the library is the store's, as before.
        #expect(PictureStyles(store: store, capacity: 2, builtIn: []).library.styles.isEmpty)
    }

    @Test func thePersonsOrderAndSwitchesOfTheAppsStylesAreKept() throws {
        let warm = try Self.builtIn("Warm", 1), cool = try Self.builtIn("Cool", 2)
        let mine = try Self.imported("Mine", 3)
        let store = FakeStore([mine])
        let styles = PictureStyles(store: store, capacity: 2, builtIn: [warm, cool])
        // The app's styles the store doesn't hold come first, in the app's order.
        #expect(styles.library.styles == [warm, cool, mine])
        styles.setEnabled(cool.id, false)
        styles.move(warm.id, to: 2)
        let renamedBuiltIn = styles.rename(warm.id, to: "Hot")
        #expect(!renamedBuiltIn)
        styles.delete(warm.id)
        #expect(styles.library.styles.map(\.id) == [cool.id, mine.id, warm.id])
        #expect(store.stored.map(\.id) == [cool.id, mine.id, warm.id])

        // The next launch: the app's names and tables, the person's order and switches. A new
        // style of the app's is listed after the app's style before it.
        let renamed = try Self.builtIn("Cooler", 2), added = try Self.builtIn("Soft", 4), first = try Self.builtIn("First", 5)
        let next = PictureStyles(store: store, capacity: 2, builtIn: [first, renamed, added, warm])
        #expect(next.library.styles.map(\.name) == ["First", "Cooler", "Soft", "Mine", "Warm"])
        #expect(next.library.styles.map(\.isEnabled) == [true, false, true, true, true])
        #expect(next.library.styles.map(\.isBuiltIn) == [true, true, true, false, true])
    }

    @Test func aStyleTheAppNoLongerHasIsLeftOut() throws {
        let warm = try Self.builtIn("Warm", 1), mine = try Self.imported("Mine", 3)
        let store = FakeStore([warm, mine])
        #expect(PictureStyles(store: store, capacity: 2).library.styles == [mine])
        // A stored style that isn't built in but has the identifier of one of the app's gives
        // way to the app's.
        let clash = FakeStore([try Self.imported("Clash", 1), mine])
        #expect(PictureStyles(store: clash, capacity: 2, builtIn: [warm]).library.styles == [warm, mine])
    }

    // MARK: The file store

    @Test func theFileStoreKeepsThePlaceAndSwitchOfABuiltInStyleButNotItsTable() throws {
        let folder = PictureStyleStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PictureStyleFileStore(folder: folder)
        let warm = try Self.builtIn("Warm", 1, isEnabled: false), mine = try Self.imported("Mine", 3)
        try store.save([mine, warm])
        #expect(!FileManager.default.fileExists(atPath: store.tableURL(warm.id).path))
        #expect(FileManager.default.fileExists(atPath: store.tableURL(mine.id).path))
        #expect(store.readIndex()?.map(\.isBuiltIn) == [nil, true])

        let loaded = store.load()
        #expect(loaded.map(\.id) == [mine.id, warm.id])
        #expect(loaded.map(\.isBuiltIn) == [false, true])
        // The stored place has no table of its own.
        #expect(loaded.last?.table == nil && loaded.last?.isEnabled == false && loaded.last?.name == "Warm")

        let styles = PictureStyles(store: store, capacity: 2, builtIn: [try Self.builtIn("Warm", 1)])
        #expect(styles.library.styles.map(\.id) == [mine.id, warm.id])
        #expect(styles.library.styles.last?.table == warm.table && styles.library.styles.last?.isEnabled == false)

        // Saving again removes nothing of the person's, and an index written before 1.3 reads
        // as imported styles.
        try store.save(styles.library.styles)
        #expect(store.load().first?.table == mine.table)
        let written = try JSONEncoder().encode(PictureStyleFileStore.Entry(id: mine.id, name: "Mine", isEnabled: true))
        #expect(!String(decoding: written, as: UTF8.self).contains("isBuiltIn"))
        let entry = try JSONDecoder().decode(PictureStyleFileStore.Entry.self, from: written)
        #expect(entry.isBuiltIn == nil)
    }

    // MARK: Reading the store again

    @Test func reloadReadsWhatSomethingElseWroteToTheStore() throws {
        let warm = try Self.builtIn("Warm", 1), mine = try Self.imported("Mine", 3), synced = try Self.imported("Synced", 4)
        let store = FakeStore([mine])
        let styles = PictureStyles(store: store, capacity: 1, builtIn: [warm])
        #expect(styles.library.styles == [warm, mine])
        store.stored = [synced, warm, mine]
        styles.reload()
        // The store's order, the app's style in its place, and no more imported styles than fit.
        #expect(styles.library.styles == [synced, warm])
        #expect(styles.isLoaded && store.saves == 0)
    }

    @Test func reloadWaitsWhileTheStoreCannotBeRead() throws {
        let mine = try Self.imported("Mine", 3)
        let store = PictureStyleHardeningTests.LockedStore([mine])
        let styles = PictureStyles(store: store, capacity: 2)
        styles.reload()
        #expect(!styles.isLoaded && styles.library.styles.isEmpty)
        store.isReadable = true
        styles.reloadIfNeeded()
        #expect(styles.isLoaded && styles.library.styles == [mine])
        // Already read: only `reload()` reads again.
        store.stored = []
        styles.reloadIfNeeded()
        #expect(styles.library.styles == [mine])
        styles.reload()
        #expect(styles.library.styles.isEmpty)
    }
}
