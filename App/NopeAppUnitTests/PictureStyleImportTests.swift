import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Reading the picked files and counting an import's outcome for Settings > Picture Styles
/// (issue #362, plan 4.2).
struct PictureStyleImportTests {
    /// An error for the fake reader.
    struct ReadFailure: Error {}

    // MARK: - Reading

    @Test func eachFileIsReadUpToTheLimitPlusOneByte() {
        var limits: [Int] = []
        let urls = [URL(filePath: "/picked/One.cube"), URL(filePath: "/picked/Two.CUBE")]
        let files = PictureStyleFileReader.files(at: urls) { url, limit in
            limits.append(limit)
            return Data(url.lastPathComponent.utf8)
        }
        #expect(files == [
            PictureStyleFile(fileName: "One.cube", data: Data("One.cube".utf8)),
            PictureStyleFile(fileName: "Two.CUBE", data: Data("Two.CUBE".utf8)),
        ])
        #expect(limits == [CubeFile.maximumFileSize + 1, CubeFile.maximumFileSize + 1])
    }

    @Test func aFileThatCantBeReadHasNoBytes() {
        let files = PictureStyleFileReader.files(at: [URL(filePath: "/picked/Gone.cube")]) { _, _ in
            throw ReadFailure()
        }
        #expect(files == [PictureStyleFile(fileName: "Gone.cube", data: Data())])
    }

    @Test func theRealReaderStopsAtTheLimit() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PictureStyleImportTests-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "Long.cube")
        try Data(repeating: 65, count: 10).write(to: file)
        #expect(try PictureStyleFileReader.readPrefix(file, limit: 4) == Data(repeating: 65, count: 4))
        #expect(try PictureStyleFileReader.readPrefix(file, limit: 20) == Data(repeating: 65, count: 10))
        let empty = folder.appending(path: "Empty.cube")
        try Data().write(to: empty)
        #expect(try PictureStyleFileReader.readPrefix(empty, limit: 4) == Data())
        #expect(throws: (any Error).self) { try PictureStyleFileReader.readPrefix(folder.appending(path: "Missing.cube"), limit: 4) }
    }

    // MARK: - Opened from another app

    /// Counts reads from any thread.
    final class Reads: @unchecked Sendable {
        private let lock = NSLock()
        private var limits: [Int] = []
        var all: [Int] { lock.withLock { limits } }
        func add(_ limit: Int) { lock.withLock { limits.append(limit) } }
    }

    /// A store that keeps nothing.
    struct NoStore: PictureStyleStoring {
        func load() -> [PictureStyle] { [] }
        func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {}
    }

    @MainActor
    @Test func openedFilesAreImportedThenTheirCopiesAreDeleted() async throws {
        let inbox = FileManager.default.temporaryDirectory.appending(path: "PictureStyleImportTests-Inbox-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: inbox) }
        let file = inbox.appending(path: "Warm.cube")
        try Data("LUT_3D_SIZE 2\n0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n".utf8).write(to: file)
        // A file opened meanwhile, still waiting to be imported, is kept.
        let waiting = inbox.appending(path: "Waiting.cube")
        try Data("x".utf8).write(to: waiting)
        let styles = PictureStyles(store: NoStore(), capacity: 2)
        let result = await PictureStyleFileReader.importFiles(at: [file], into: styles, opened: true)
        guard case .finished(let items) = result, case .added = items.first else {
            Issue.record("The opened file wasn't imported.")
            return
        }
        #expect(styles.library.styles.map(\.name) == ["Warm"])
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(FileManager.default.fileExists(atPath: waiting.path))
    }

    @MainActor
    @Test func pickedFilesUseTheReaderAndASelectionThatDoesntFitReadsNothing() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PictureStyleImportTests-Picked-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let styles = PictureStyles(store: NoStore(), capacity: 1)
        let reads = Reads()
        let urls = [folder.appending(path: "A.cube"), folder.appending(path: "B.cube")]
        try Data("x".utf8).write(to: urls[0])
        let refused = await PictureStyleFileReader.importFiles(at: urls, into: styles) { _, limit in
            reads.add(limit)
            return Data()
        }
        #expect(refused == .notEnoughRoom(selected: 2, room: 1))
        #expect(reads.all.isEmpty)
        let read = await PictureStyleFileReader.importFiles(at: [urls[0]], into: styles) { _, limit in
            reads.add(limit)
            return Data()
        }
        #expect(read == .finished([.refused(fileName: "A", reason: .malformed)]))
        #expect(reads.all == [PictureStyleFileReader.readLimit])
        // A picked file is never deleted.
        #expect(FileManager.default.fileExists(atPath: urls[0].path))
    }

    @Test func theInboxIsInTheAppsDocuments() {
        #expect(PictureStyleFileReader.inbox == URL.documentsDirectory.appending(path: "Inbox", directoryHint: .isDirectory))
    }

    @Test func theDefaultReaderReadsTheFile() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "PictureStyleImportTests-" + UUID().uuidString + ".cube")
        try Data("LUT_3D_SIZE 2".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(PictureStyleFileReader.files(at: [file]).first?.data == Data("LUT_3D_SIZE 2".utf8))
    }

    // MARK: - Summary

    @Test func aFinishedImportIsCountedByOutcome() {
        let id = PictureStyleID(rawValue: UUID())
        let summary = PictureStyleImportSummary(.finished([
            .added(id), .added(id),
            .refused(fileName: "a", reason: .notCubeFile),
            .refused(fileName: "b", reason: .tooLarge),
            .refused(fileName: "c", reason: .unsupportedTableSize),
            .refused(fileName: "d", reason: .malformed), .refused(fileName: "e", reason: .malformed),
            .restoredSettings, .refusedSettings,
        ]))
        var expected = PictureStyleImportSummary(.finished([]))
        expected.added = 2
        expected.notCubeFiles = 1
        expected.tooLarge = 1
        expected.unsupportedTableSizes = 1
        expected.malformed = 2
        expected.restoredSettings = true
        expected.refusedSettings = true
        #expect(summary == expected)
        #expect(summary.refused == 5)
        #expect(summary.notEnoughRoom == nil)
    }

    @Test func aSelectionThatDoesntFitImportsNothing() {
        let summary = PictureStyleImportSummary(.notEnoughRoom(selected: 30, room: 25))
        #expect(summary.notEnoughRoom == PictureStyleImportSummary.Overflow(selected: 30, room: 25))
        #expect(summary.added == 0 && summary.refused == 0)
        #expect(!summary.restoredSettings && !summary.refusedSettings)
    }
}

/// The Picture Styles list's drag destination (issue #362).
struct PictureStyleListMoveTests {
    @Test func aStyleMovedDownLandsAboveTheDestination() {
        #expect(PictureStyleListMove.index(from: 0, to: 3) == 2)
    }

    @Test func aStyleMovedUpLandsAtTheDestination() {
        #expect(PictureStyleListMove.index(from: 3, to: 1) == 1)
        #expect(PictureStyleListMove.index(from: 2, to: 2) == 2)
    }
}

/// The words of Settings > Picture Styles: the import alert's message and the Settings row's
/// value (issue #362).
@MainActor
struct PictureStylesTextTests {
    /// A 2-point identity table, as a .cube file.
    static let identityCube = Data(
        (["TITLE \"Warm\"", "LUT_3D_SIZE 2"]
            + ["0 0 0", "1 0 0", "0 1 0", "1 1 0", "0 0 1", "1 0 1", "0 1 1", "1 1 1"]).joined(separator: "\n").utf8)

    @Test func anOverflowSaysNothingWasImported() {
        let message = PictureStylesSettingsView.message(for: PictureStyleImportSummary(.notEnoughRoom(selected: 30, room: 25)))
        #expect(message == "You picked 30 files, but there is room for 25 more styles. Nothing was imported.")
    }

    @Test func everyOutcomeHasItsSentenceInOrder() {
        let id = PictureStyleID(rawValue: UUID())
        let summary = PictureStyleImportSummary(.finished([
            .added(id), .restoredSettings, .refusedSettings,
            .refused(fileName: "a", reason: .notCubeFile), .refused(fileName: "b", reason: .tooLarge),
            .refused(fileName: "c", reason: .unsupportedTableSize), .refused(fileName: "d", reason: .malformed),
        ]))
        #expect(PictureStylesSettingsView.message(for: summary) == [
            "Styles added: 1.", "The backup's names, order and switches were restored.",
            "The backup's settings file didn't match the picked styles, so it wasn't used.",
            "Not .cube files: 1.", "Too large: 1.", "Table size not supported: 1.", "Not a .cube table the app can read: 1. The file may be damaged, or written in a way the app doesn't support; see Help.",
        ].joined(separator: " "))
    }

    @Test func anEmptyImportSaysNothing() {
        #expect(PictureStylesSettingsView.message(for: PictureStyleImportSummary(.finished([]))).isEmpty)
    }

    @Test func theRowShowsTheEnabledStyleInUseOrNone() {
        var library = PictureStyleLibrary(capacity: 25)
        let id = PictureStyleID(rawValue: UUID())
        // With no style imported yet, the row offers to add one.
        let empty = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        #expect(PictureStylesSettingsView.summary(of: empty, library: library) == Text(SettingsText.addPictureStyles))
        _ = library.importFiles([PictureStyleFile(fileName: "Warm.cube", data: Self.identityCube)]) { id }
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        let none = Text(SettingsText.noPictureStyle)
        #expect(PictureStylesSettingsView.summary(of: settings, library: library) == none)
        settings.setChosenPictureStyle(id)
        #expect(PictureStylesSettingsView.summary(of: settings, library: library) == Text(verbatim: "Warm"))
        library.setEnabled(id, false)
        #expect(PictureStylesSettingsView.summary(of: settings, library: library) == none)
        settings.setChosenPictureStyle(PictureStyleID(rawValue: UUID()))
        #expect(PictureStylesSettingsView.summary(of: settings, library: library) == none)
    }
}

/// The name a recovered picture style starts with (issue #362).
struct PictureStyleRecoveryTests {
    @Test func aRecoveredStyleIsCalledStyleInEnglish() {
        #expect(PictureStyleRecovery.name == "Style")
    }
}
