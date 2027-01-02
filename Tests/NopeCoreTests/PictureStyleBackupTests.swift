import Foundation
import Testing

@testable import NopeCore

/// The picture style backup and its restore (plan decisions PS12 and PS13, section 4.6).
struct PictureStyleBackupTests {
    /// A library of three styles named and enabled as given.
    static func library(_ names: [String], disabled: Set<String> = []) -> PictureStyleLibrary {
        var library = PictureStyleLibrary(capacity: 25)
        let ids = PictureStyleLibraryTests.IDSequence()
        _ = library.importFiles(
            names.map { _ in PictureStyleFile(fileName: "x.cube", data: CubeText.data(CubeText.threeDimensional(size: 2, header: []))) },
            newID: ids.make)
        for (style, name) in zip(library.styles, names) {
            library.rename(style.id, to: name)
            library.setEnabled(style.id, !disabled.contains(name))
        }
        return library
    }

    @Test func aBackupHoldsEachTableAndTheSettingsFile() throws {
        let library = Self.library(["Warm", "Café", "Warm"], disabled: ["Café"])
        let files = PictureStyleBackup.files(of: library)
        #expect(files.map(\.fileName) == ["Warm.cube", "Café.cube", "Warm 2.cube", "LUTs.json"])
        // The ASCII name is the TITLE line; the other is left out but kept in the settings.
        #expect(String(decoding: files[0].data, as: UTF8.self).hasPrefix("TITLE \"Warm\"\nLUT_3D_SIZE 2\n"))
        #expect(String(decoding: files[1].data, as: UTF8.self).hasPrefix("LUT_3D_SIZE 2\n"))
        let settings = try #require(PictureStyleBackup.settings(from: files[3].data))
        #expect(
            settings
                == PictureStyleBackup.Settings(
                    version: 1,
                    styles: [
                        .init(name: "Warm", file: "Warm.cube", enabled: true),
                        .init(name: "Café", file: "Café.cube", enabled: false),
                        .init(name: "Warm", file: "Warm 2.cube", enabled: true),
                    ]))
    }

    @Test func fileNamesLoseUnsafeCharactersAndNeverRepeat() {
        var taken: Set<String> = []
        #expect(PictureStyleBackup.uniqueFileName(for: "a/b:c*?\"<>|\\d", taken: &taken) == "abcd.cube")
        #expect(PictureStyleBackup.uniqueFileName(for: ". Dots .", taken: &taken) == "Dots.cube")
        #expect(PictureStyleBackup.uniqueFileName(for: "///", taken: &taken) == "LUT.cube")
        #expect(PictureStyleBackup.uniqueFileName(for: "Lut", taken: &taken) == "Lut 2.cube")
        #expect(PictureStyleBackup.uniqueFileName(for: "lut", taken: &taken) == "lut 3.cube")
        var withSettings: Set<String> = ["luts.json"]
        #expect(PictureStyleBackup.uniqueFileName(for: "LUTs", taken: &withSettings) == "LUTs.cube")
    }

    @Test func aSettingsFileIsReadOnlyWhenSmallValidAndNotNewer() {
        #expect(PictureStyleBackup.settings(from: Data("{\"version\":1,\"styles\":[],\"extra\":true}".utf8)) != nil)
        #expect(PictureStyleBackup.settings(from: Data("{\"version\":2,\"styles\":[]}".utf8)) == nil)
        #expect(PictureStyleBackup.settings(from: Data("{\"version\":0,\"styles\":[]}".utf8)) == nil)
        #expect(PictureStyleBackup.settings(from: Data("{\"version\":-1,\"styles\":[]}".utf8)) == nil)
        #expect(PictureStyleBackup.settings(from: Data("nope".utf8)) == nil)
        #expect(PictureStyleBackup.settings(from: Data(count: PictureStyleBackup.maximumSettingsFileSize + 1)) == nil)
        #expect(PictureStyleBackup.isSettingsFile("luts.JSON"))
        #expect(!PictureStyleBackup.isSettingsFile("LUTs.cube"))
    }

    /// A backup made by 1.2.0, whose settings file has that release's name, restores the names, the
    /// order and the switches.
    @Test func aBackupOfRelease120IsRestored() throws {
        let files = PictureStyleBackup.files(of: Self.library(["Warm", "Cold"], disabled: ["Cold"]))
        let former = try #require(files.last)
        #expect(former.fileName == "LUTs.json")
        var library = PictureStyleLibrary(capacity: 25)
        _ = library.importFiles(
            [files[1], files[0], PictureStyleFile(fileName: "Picture Styles.json", data: former.data)])
        #expect(library.styles.map(\.name) == ["Warm", "Cold"])
        #expect(library.styles.map(\.isEnabled) == [true, false])
    }

    @Test func aBackupRestoresNamesOrderAndEnabledStates() {
        let original = Self.library(["First", "Second", "Third"], disabled: ["Second"])
        var files = PictureStyleBackup.files(of: original)
        // The person picks the files in another order, settings first.
        files = [files[3], files[2], files[0], files[1]]
        var restored = PictureStyleLibrary(capacity: 25)
        let result = restored.importFiles(files)
        guard case .finished(let items) = result else {
            Issue.record("expected the import to finish")
            return
        }
        #expect(items.last == .restoredSettings)
        #expect(restored.styles.map(\.name) == ["First", "Second", "Third"])
        #expect(restored.styles.map(\.isEnabled) == [true, false, true])
        // The colors come back exactly; the tables now carry the backup's TITLE lines.
        #expect(restored.styles.map(\.table?.entries) == original.styles.map(\.table?.entries))
        #expect(restored.styles.map(\.table?.title) == ["First", "Second", "Third"])
    }

    @Test func aRestoreKeepsStylesAlreadyInTheLibraryInPlace() {
        var library = Self.library(["Existing"])
        let backup = PictureStyleBackup.files(of: Self.library(["A", "B"]))
        _ = library.importFiles([backup[1], backup[0], backup[2]])
        #expect(library.styles.map(\.name) == ["Existing", "A", "B"])
    }

    @Test func aMismatchedOrDamagedSettingsFileIsRefusedAndTheTablesStillImport() {
        let backup = PictureStyleBackup.files(of: Self.library(["A", "B"]))
        var missing = PictureStyleLibrary(capacity: 25)
        guard case .finished(let items) = missing.importFiles([backup[0], backup[2]]) else {
            Issue.record("expected the import to finish")
            return
        }
        #expect(items.last == .refusedSettings)
        #expect(missing.styles.map(\.name) == ["A"])

        var damaged = PictureStyleLibrary(capacity: 25)
        let broken = PictureStyleFile(fileName: PictureStyleBackup.settingsFileName, data: Data("{".utf8))
        guard case .finished(let damagedItems) = damaged.importFiles([backup[0], broken]) else {
            Issue.record("expected the import to finish")
            return
        }
        #expect(damagedItems.last == .refusedSettings)

        let twice = try! JSONEncoder().encode(
            PictureStyleBackup.Settings(
                version: 1, styles: [.init(name: "X", file: "A.cube", enabled: true), .init(name: "Y", file: "a.CUBE", enabled: true)]))
        var repeated = PictureStyleLibrary(capacity: 25)
        guard
            case .finished(let repeatedItems) = repeated.importFiles([
                backup[0], PictureStyleFile(fileName: PictureStyleBackup.settingsFileName, data: twice),
            ])
        else {
            Issue.record("expected the import to finish")
            return
        }
        #expect(repeatedItems.last == .refusedSettings)
        #expect(repeated.styles.map(\.name) == ["A"])
    }

    @Test func onlyTheFirstSettingsFileIsReadAndABlankNameKeepsTheImportedOne() throws {
        let blank = try JSONEncoder().encode(
            PictureStyleBackup.Settings(version: 1, styles: [.init(name: "\u{202E}", file: "A.cube", enabled: false)]))
        let settings = PictureStyleFile(fileName: PictureStyleBackup.settingsFileName, data: blank)
        let backup = PictureStyleBackup.files(of: Self.library(["A"]))
        var library = PictureStyleLibrary(capacity: 25)
        guard case .finished(let items) = library.importFiles([backup[0], settings, settings]) else {
            Issue.record("expected the import to finish")
            return
        }
        #expect(items.suffix(2) == [.restoredSettings, .refusedSettings])
        #expect(library.styles.first?.name == "A")
        #expect(library.styles.first?.isEnabled == false)
    }

    // MARK: Archive

    @Test func theSystemArchivesTheBackupAsAZip() throws {
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent("BackupTests-" + UUID().uuidString)
        defer { PictureStyleBackup.removeStaging(staging) }
        let zip = try PictureStyleBackup.makeArchive(
            of: Self.library(["A", "B"]), in: staging, archiver: SystemFolderArchiver())
        #expect(zip.lastPathComponent == PictureStyleBackup.archiveName)
        let data = try Data(contentsOf: zip)
        // A ZIP file starts with a local file header, "PK\u{3}\u{4}" (APPNOTE.TXT, section 4.3.7).
        #expect(Array(data.prefix(4)) == [0x50, 0x4B, 0x03, 0x04])
        PictureStyleBackup.removeStaging(staging)
        #expect(!FileManager.default.fileExists(atPath: staging.path))
    }

    @Test func theArchiverFailsForAMissingFolderOrAnUnwritableDestination() throws {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("Missing-" + UUID().uuidString)
        #expect(throws: PictureStyleExportError.failed) {
            try SystemFolderArchiver().archive(missing, to: missing.appendingPathExtension("zip"))
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Small-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: folder.appendingPathComponent("a.txt"))
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: PictureStyleExportError.failed) {
            try SystemFolderArchiver().archive(folder, to: missing.appendingPathComponent("nested/out.zip"))
        }
    }

    /// Fails every archive.
    struct FailingArchiver: PictureStyleArchiving {
        func archive(_ folder: URL, to destination: URL) throws(PictureStyleExportError) { throw .failed }
    }

    @Test func theBackupIsMadeOffTheMainThreadToo() async throws {
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent("BackupTests-" + UUID().uuidString)
        defer { PictureStyleBackup.removeStaging(staging) }
        let zip = await PictureStyleBackup.makeArchiveInBackground(
            of: Self.library(["A"]), in: staging, archiver: SystemFolderArchiver())
        #expect(zip?.lastPathComponent == PictureStyleBackup.archiveName)
        let failed = await PictureStyleBackup.makeArchiveInBackground(
            of: Self.library(["A"]), in: staging, archiver: FailingArchiver())
        #expect(failed == nil)
    }

    @Test func aBackupFailsWhenAFileOrTheArchiveCantBeMade() throws {
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent("BackupTests-" + UUID().uuidString)
        defer { PictureStyleBackup.removeStaging(staging) }
        #expect(throws: PictureStyleExportError.failed) {
            try PictureStyleBackup.makeArchive(of: Self.library(["A"]), in: staging, archiver: FailingArchiver())
        }
        // A staging path that is a file can't hold the folder.
        let file = staging.appendingPathExtension("file")
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(throws: PictureStyleExportError.failed) {
            try PictureStyleBackup.makeArchive(
                of: Self.library(["A"]), in: file.appendingPathComponent("inside"), archiver: SystemFolderArchiver())
        }
    }
}
