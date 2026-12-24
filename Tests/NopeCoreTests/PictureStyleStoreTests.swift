import Foundation
import Testing

@testable import NopeCore

/// Writing styles as `.cube` text, the file store, the library model and the chosen style's
/// resolution (plan groups PL and PE).
@MainActor
struct PictureStyleStoreTests {
    typealias Color = ColorLookupTable.Color

    /// A table whose entries are each a different value, so a round trip is checked exactly.
    static func table(size: Int = 3, domain: (Color, Color)? = nil, title: String? = nil) throws -> ColorLookupTable {
        let count = size * size * size
        let entries = (0..<count).map { index in
            let value = Float(index) / Float(count)
            return Color(red: value, green: 1 - value, blue: value * value + 1e-6)
        }
        return try ColorLookupTable(
            size: size, entries: entries, domainMinimum: domain?.0 ?? ColorLookupTable.defaultDomainMinimum,
            domainMaximum: domain?.1 ?? ColorLookupTable.defaultDomainMaximum, title: title)
    }

    /// A style made by importing a table.
    static func style(_ table: ColorLookupTable, name: String, number: Int) -> PictureStyle {
        PictureStyle(id: PictureStyleLibraryTests.id(number), name: name, isEnabled: true, table: table)
    }

    /// A new empty folder in the temporary directory.
    static func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("PictureStyleStoreTests-" + UUID().uuidString)
    }

    // MARK: Writing `.cube` text

    @Test func writtenTextReadsBackToTheSameTable() throws {
        let plain = try Self.table()
        #expect(try ColorLookupTable(cubeFile: Data(plain.cubeText(title: nil).utf8)) == plain)
        let ranged = try Self.table(domain: (Color(red: -0.5, green: 0, blue: 0), Color(red: 1, green: 2, blue: 1)))
        let text = ranged.cubeText(title: "Ranged")
        #expect(text.hasPrefix("TITLE \"Ranged\"\nDOMAIN_MIN -0.5 0.0 0.0\nDOMAIN_MAX 1.0 2.0 1.0\nLUT_3D_SIZE 3\n"))
        let read = try ColorLookupTable(cubeFile: Data(text.utf8))
        #expect(read.entries == ranged.entries)
        #expect(read.domainMinimum == ranged.domainMinimum)
        #expect(read.title == "Ranged")
    }

    @Test func onlyAPrintableASCIITitleWithoutQuotesIsWritten() {
        #expect(ColorLookupTable.isWritableTitle("Warm Film 2"))
        #expect(!ColorLookupTable.isWritableTitle(""))
        #expect(!ColorLookupTable.isWritableTitle("Café"))
        #expect(!ColorLookupTable.isWritableTitle("Say \"hi\""))
        #expect(!ColorLookupTable.isWritableTitle("Tab\there"))
        let longest = CubeFile.maximumLineLength - "TITLE \"\"".utf8.count
        #expect(ColorLookupTable.isWritableTitle(String(repeating: "a", count: longest)))
        #expect(!ColorLookupTable.isWritableTitle(String(repeating: "a", count: longest + 1)))
    }

    @Test func anUnwritableTitleIsLeftOut() throws {
        #expect(try Self.table().cubeText(title: "Café").hasPrefix("LUT_3D_SIZE 3\n"))
    }

    // MARK: File store

    @Test func theStoreKeepsStylesInOrderAndRemovesDeletedTables() throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PictureStyleFileStore(folder: folder)
        #expect(store.load().isEmpty)
        var first = Self.style(try Self.table(), name: "First", number: 1)
        first.isEnabled = false
        let second = Self.style(try Self.table(size: 2), name: "Second", number: 2)
        try store.save([second, first])
        #expect(store.load() == [second, first])
        try store.save([first])
        #expect(store.load() == [first])
        #expect(!FileManager.default.fileExists(atPath: store.tableURL(second.id).path))
        // A stored table is never rewritten: its identifier names one table for good.
        try store.save([first, second])
        #expect(store.load() == [first, second])
    }

    @Test func aDamagedEntryIsLeftOutAndADamagedIndexKeepsTheTables() throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PictureStyleFileStore(folder: folder)
        let kept = Self.style(try Self.table(), name: "Kept", number: 1)
        let missing = Self.style(try Self.table(), name: "Missing", number: 2)
        let broken = Self.style(try Self.table(), name: "Broken", number: 3)
        let unnamed = Self.style(try Self.table(), name: "Unnamed", number: 4)
        try store.save([kept, missing, broken, unnamed])
        try FileManager.default.removeItem(at: store.tableURL(missing.id))
        try Data("LUT_3D_SIZE 2\n".utf8).write(to: store.tableURL(broken.id))
        let index = folder.appendingPathComponent(PictureStyleFileStore.indexName)
        let entries = try JSONDecoder().decode([PictureStyleFileStore.Entry].self, from: Data(contentsOf: index))
        var renamed = entries
        renamed[3].name = "\u{202E}"
        try JSONEncoder().encode(renamed).write(to: index)
        #expect(store.load() == [kept])
        // A damaged index: the styles whose tables are readable come back, unnamed and off.
        try Data(count: PictureStyleFileStore.maximumIndexSize + 1).write(to: index)
        #expect(store.load().map(\.id) == [kept.id, broken.id, unnamed.id].filter { store.tableSource($0) != nil })
        try Data("not json".utf8).write(to: index)
        #expect(store.load().allSatisfy { !$0.isEnabled })
    }

    @Test func aFolderThatCantBeWrittenFails() throws {
        let file = Self.folder()
        defer { try? FileManager.default.removeItem(at: file) }
        try Data().write(to: file)
        let store = PictureStyleFileStore(folder: file)
        #expect(throws: PictureStyleStoreError.writeFailed) {
            try store.save([Self.style(try Self.table(), name: "A", number: 1)])
        }
    }

    // MARK: Library model

    /// Keeps styles in memory, or fails every save.
    final class FakeStore: PictureStyleStoring, @unchecked Sendable {
        var stored: [PictureStyle]
        var fails = false
        var saves = 0

        init(_ stored: [PictureStyle] = []) {
            self.stored = stored
        }

        func load() -> [PictureStyle] { stored }

        func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {
            saves += 1
            if fails { throw .writeFailed }
            stored = styles
        }
    }

    @Test func theModelLoadsAndSavesEachChange() throws {
        let existing = Self.style(try Self.table(), name: "Existing", number: 1)
        let store = FakeStore([existing])
        let styles = PictureStyles(store: store, capacity: 3)
        #expect(styles.library.styles == [existing])
        let ids = PictureStyleLibraryTests.IDSequence()
        ids.next = 1
        let refused = styles.importFiles([PictureStyleFile(fileName: "a.txt", data: Data())], newID: ids.make)
        #expect(refused == .finished([.refused(fileName: "a.txt", reason: .notCubeFile)]))
        #expect(styles.importFiles([PictureStyleFile(fileName: "a.cube", data: Data())] + Array(repeating: PictureStyleFile(fileName: "b.cube", data: Data()), count: 2)) == .notEnoughRoom(selected: 3, room: 2))
        #expect(store.saves == 0)
        let added = styles.importFiles(
            [PictureStyleFile(fileName: "New.cube", data: CubeText.data(CubeText.threeDimensional(size: 2)))],
            newID: ids.make)
        #expect(added == .finished([.added(PictureStyleLibraryTests.id(2))]))
        #expect(store.saves == 1)
        #expect(styles.rename(existing.id, to: "Renamed"))
        #expect(!styles.rename(existing.id, to: "\u{200B}"))
        #expect(store.saves == 2)
        styles.setEnabled(existing.id, false)
        styles.move(existing.id, to: 1)
        #expect(store.stored.map(\.id) == [PictureStyleLibraryTests.id(2), existing.id])
        #expect(store.stored.last?.isEnabled == false)
        #expect(store.stored.last?.name == "Renamed")
        styles.delete(existing.id)
        #expect(store.stored.map(\.id) == [PictureStyleLibraryTests.id(2)])
        #expect(!styles.lastSaveFailed)
    }

    @Test func importedStylesGetRandomIdentifiersByDefault() {
        let styles = PictureStyles(store: FakeStore(), capacity: 2)
        let file = PictureStyleFile(fileName: "A.cube", data: CubeText.data(CubeText.threeDimensional(size: 2)))
        _ = styles.importFiles([file, file])
        let ids = styles.library.styles.map(\.id)
        #expect(ids.count == 2)
        #expect(ids[0] != ids[1])
    }

    @Test func aFailedSaveIsReportedAndClearedByTheNextGoodOne() throws {
        let existing = Self.style(try Self.table(), name: "Existing", number: 1)
        let store = FakeStore([existing])
        let styles = PictureStyles(store: store, capacity: 3)
        store.fails = true
        styles.setEnabled(existing.id, false)
        #expect(styles.lastSaveFailed)
        #expect(styles.library.styles.first?.isEnabled == false)
        store.fails = false
        styles.setEnabled(existing.id, true)
        #expect(!styles.lastSaveFailed)
    }

    // MARK: The chosen style

    @Test func aStyleWhoseStoredTableIsDamagedIsNeverApplied() {
        let damaged = PictureStyle(
            id: PictureStyleLibraryTests.id(1), name: "Damaged", isEnabled: true, source: PictureStyleTableSource { nil })
        #expect(CameraModel.pictureStyle(damaged.id, in: PictureStyleLibrary(styles: [damaged], capacity: 1)) == nil)
    }

    @Test func theChosenStyleReachesTheSaveSettingsOnlyWhileItIsEnabled() async throws {
        let model = await SessionPhotosTests.model()
        let style = Self.style(try Self.table(), name: "A", number: 1)
        #expect(CameraModel.pictureStyle(nil, in: PictureStyleLibrary(styles: [style], capacity: 1)) == nil)
        model.pictureStyles = PictureStyleLibrary(styles: [style], capacity: 1)
        #expect(model.saveSettings.pictureStyle == nil)
        var settings = model.saveSettings
        settings.chosenPictureStyle = style.id
        // With only the RAW saved by an app that can't write a style into it, no style applies,
        // whatever the setting says; the choice is kept.
        settings.storesPictureStyleInRAW = true
        #expect(!model.savesStyleInRAW)
        settings.setFormat(.raw, isSelected: true)
        settings.setFormat(.heif, isSelected: false)
        settings.setFormat(.jpeg, isSelected: false)
        model.saveSettings = settings
        #expect(model.saveSettings.pictureStyle == nil)
        #expect(model.saveSettings.chosenPictureStyle == style.id)
        settings.setFormat(.heif, isSelected: true)
        model.saveSettings = settings
        #expect(model.saveSettings.pictureStyle == style)
        var library = model.pictureStyles
        library.setEnabled(style.id, false)
        model.pictureStyles = library
        #expect(model.saveSettings.pictureStyle == nil)
        library.setEnabled(style.id, true)
        library.delete(style.id)
        model.pictureStyles = library
        #expect(model.saveSettings.pictureStyle == nil)
    }

    /// An app that writes the style into the RAW applies it with RAW as the only format, and the
    /// saved DNG holds it (issue #362). A model that can't save writes none.
    @Test func withTheStyleInTheRAWAStyleAppliesToRAWAlone() async throws {
        let library = FakeLibrary()
        let model = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens),
            saver: DNGLookSaveTests.saver(library: library), sleep: { _ in })
        // Off by default: with RAW alone no style applies, though the saver could write it.
        #expect(!model.savesStyleInRAW)
        let style = Self.style(try Self.table(), name: "A", number: 1)
        model.pictureStyles = PictureStyleLibrary(styles: [style], capacity: 1)
        var settings = model.saveSettings
        settings.chosenPictureStyle = style.id
        settings.setFormat(.raw, isSelected: true)
        settings.setFormat(.heif, isSelected: false)
        settings.setFormat(.jpeg, isSelected: false)
        model.saveSettings = settings
        #expect(model.saveSettings.pictureStyle == nil)
        #expect(model.saveSettings.chosenPictureStyle == style.id)
        settings.storesPictureStyleInRAW = true
        model.saveSettings = settings
        #expect(model.savesStyleInRAW)
        #expect(model.saveSettings.pictureStyle == style)
        // Off again: the choice is kept, and no style applies.
        settings.storesPictureStyleInRAW = false
        model.saveSettings = settings
        #expect(!model.savesStyleInRAW)
        #expect(model.saveSettings.pictureStyle == nil)
        settings.storesPictureStyleInRAW = true
        settings.chosenPictureStyle = nil
        model.saveSettings = settings
        #expect(model.saveSettings.pictureStyle == nil)
        let viewer = CameraModel(
            driveOptions: .test, timingOptions: .test, backend: ScriptedBackend(capabilities: CameraModelTests.oneLens),
            saver: nil, sleep: { _ in })
        viewer.saveSettings = settings
        #expect(!viewer.savesStyleInRAW)
    }

    @Test func theSettingsSaveTheStyleChoices() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .test)
        let id = PictureStyleLibraryTests.id(5)
        settings.setChosenPictureStyle(id)
        settings.setToneCurveWithStyles(true)
        settings.setAlsoSaveUnmodified(true)
        settings.setNamesPictureStyle(true)
        settings.setStoresPictureStyleInRAW(true)
        #expect(settings.save.storesPictureStyleInRAW)
        #expect(settings.save.chosenPictureStyle == id)
        #expect(settings.save.metadata.namesPictureStyle)
        #expect(settings.save.toneCurveWithStyles)
        #expect(settings.save.alsoSaveUnmodified)
    }

    /// Show Style Name is on unless turned off, is kept, and goes with the encoded settings, so
    /// presets keep it (issue #362).
    @Test func showStyleNameIsOnAndIsKept() throws {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(settings.save.showsPictureStyleName)
        settings.setShowsPictureStyleName(false)
        #expect(!settings.save.showsPictureStyleName)
        #expect(!NopeSettings(store: store, configuration: .test).save.showsPictureStyleName)
        let encoded = try JSONEncoder().encode(settings.save)
        #expect(try !JSONDecoder().decode(SaveSettings.self, from: encoded).showsPictureStyleName)
        settings.setShowsPictureStyleName(true)
        #expect(settings.save.showsPictureStyleName)
        // On is the default, so it isn't stored: settings saved before it existed read as on.
        #expect(try !String(decoding: JSONEncoder().encode(settings.save), as: UTF8.self).contains("ShowsPictureStyleName"))
    }

    /// The note about the general name shows only while RAW files hold the style without its name.
    @Test func aStyleInRAWFilesIsUnnamedUntilItsNameIsOn() {
        var settings = SaveSettings()
        #expect(!settings.storesUnnamedPictureStyleInRAW)
        settings.storesPictureStyleInRAW = true
        #expect(settings.storesUnnamedPictureStyleInRAW)
        settings.metadata.namesPictureStyle = true
        #expect(!settings.storesUnnamedPictureStyleInRAW)
        settings.storesPictureStyleInRAW = false
        #expect(!settings.storesUnnamedPictureStyleInRAW)
    }

    /// Picture Style in RAW Files is off unless turned on, is kept, and goes with the encoded
    /// settings, so presets keep it; settings and presets stored before it existed read as off.
    @Test func pictureStyleInRAWFilesIsOffAndIsKept() throws {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(!SaveSettings().storesPictureStyleInRAW)
        #expect(!settings.save.storesPictureStyleInRAW)
        // Off isn't stored, so these bytes are what an earlier version wrote.
        let earlier = try JSONEncoder().encode(settings.save)
        #expect(!String(decoding: earlier, as: UTF8.self).contains("InRAW"))
        #expect(try !JSONDecoder().decode(SaveSettings.self, from: earlier).storesPictureStyleInRAW)
        settings.setStoresPictureStyleInRAW(true)
        #expect(NopeSettings(store: store, configuration: .test).save.storesPictureStyleInRAW)
        let encoded = try JSONEncoder().encode(settings.save)
        #expect(try JSONDecoder().decode(SaveSettings.self, from: encoded).storesPictureStyleInRAW)
        settings.setStoresPictureStyleInRAW(false)
        #expect(!settings.save.storesPictureStyleInRAW)
        #expect(!NopeSettings(store: store, configuration: .test).save.storesPictureStyleInRAW)
    }

    /// Show Swipe Hint is on unless turned off, is kept, and goes with the encoded settings, so
    /// presets keep it (issue #362).
    @Test func showSwipeHintIsOnAndIsKept() throws {
        let store = InMemorySettingsStore()
        let settings = NopeSettings(store: store, configuration: .test)
        #expect(settings.save.showsPictureStyleSwipeHint)
        settings.setShowsPictureStyleSwipeHint(false)
        #expect(!settings.save.showsPictureStyleSwipeHint)
        #expect(!NopeSettings(store: store, configuration: .test).save.showsPictureStyleSwipeHint)
        let encoded = try JSONEncoder().encode(settings.save)
        #expect(try !JSONDecoder().decode(SaveSettings.self, from: encoded).showsPictureStyleSwipeHint)
        settings.setShowsPictureStyleSwipeHint(true)
        #expect(settings.save.showsPictureStyleSwipeHint)
        // On is the default, so it isn't stored: settings saved before it existed read as on.
        #expect(try !String(decoding: JSONEncoder().encode(settings.save), as: UTF8.self).contains("SwipeHint"))
    }
}
