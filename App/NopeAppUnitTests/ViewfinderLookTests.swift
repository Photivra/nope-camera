import Foundation
@testable import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Viewfinder Look: what it offers, imports and says, and when the camera shows a table (issue
/// #393, decision V33).
@MainActor
struct ViewfinderLookTests {
    /// A store that keeps nothing.
    struct NoStore: PictureStyleStoring {
        func load() -> [PictureStyle] { [] }
        func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {}
    }

    /// A store with one table whose file can't be read.
    struct UnreadableTable: PictureStyleStoring {
        let id: PictureStyleID
        func load() -> [PictureStyle] { [PictureStyle(id: id, name: "Gone", isEnabled: true, source: PictureStyleTableSource(read: { nil }))] }
        func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {}
    }

    /// A list with one table, "Film", imported through the app's own file reader.
    static func oneTable() async throws -> (tables: ViewfinderTables, table: ViewfinderTable) {
        let tables = ViewfinderTables(store: NoStore(), capacity: 2)
        let cube = PictureStylesTextTests.identityCube
        let result = await PictureStyleFileReader.importFiles(at: [URL(filePath: "/picked/Film.cube")], into: tables) { _, _ in cube }
        guard case .finished(let items) = result, case .added = items.first else {
            Issue.record("The table wasn't imported.")
            throw CancellationError()
        }
        return (tables, try #require(tables.tables.first))
    }

    @Test func aPickedFileThatIsNoTableIsRefused() async {
        let tables = ViewfinderTables(store: NoStore(), capacity: 2)
        let result = await PictureStyleFileReader.importFiles(at: [URL(filePath: "/picked/Gone.cube")], into: tables)
        #expect(PictureStyleImportSummary(result).malformed == 1)
        #expect(tables.tables.isEmpty)
    }

    @Test func aChoiceIsKeptInTheVideoSettings() async throws {
        let (tables, table) = try await Self.oneTable()
        var video = VideoConfig.settings
        #expect(ViewfinderLookChoice(video, tables: tables) == .asRecorded)
        ViewfinderLookChoice.table(table.id).apply(to: &video)
        #expect(video.viewfinderLook == .ownTable && video.viewfinderTable == table.id)
        #expect(ViewfinderLookChoice(video, tables: tables) == .table(table.id))
        #expect(ViewfinderLookText.value(of: video, tables: tables) == Text(verbatim: table.name))
        #expect(ViewfinderLookText.value(of: video, tables: nil) == ViewfinderLookText.asRecorded)
        ViewfinderLookChoice.normalContrast.apply(to: &video)
        #expect(video.viewfinderLook == .normalContrast && video.viewfinderTable == nil)
        #expect(ViewfinderLookChoice(video, tables: tables) == .normalContrast)
        #expect(ViewfinderLookText.value(of: video, tables: tables) == ViewfinderLookText.normalContrast)
        ViewfinderLookChoice.asRecorded.apply(to: &video)
        #expect(video == VideoConfig.settings)
        #expect(ViewfinderLookText.value(of: video, tables: tables) == ViewfinderLookText.asRecorded)
    }

    @Test func aDeletedOrUnreadableTableShowsAsRecorded() async throws {
        let (tables, table) = try await Self.oneTable()
        var video = VideoConfig.settings
        ViewfinderLookChoice.table(table.id).apply(to: &video)
        tables.delete(table.id)
        #expect(ViewfinderLookChoice(video, tables: tables) == .asRecorded)
        let id = UUID()
        let unreadable = ViewfinderTables(store: UnreadableTable(id: PictureStyleID(rawValue: id)), capacity: 2)
        ViewfinderLookChoice.table(ViewfinderTableID(rawValue: id)).apply(to: &video)
        #expect(ViewfinderLookChoice(video, tables: unreadable) == .asRecorded)
    }

    @Test func theCameraShowsATableOnlyWhileItRecordsLog() async throws {
        let (tables, table) = try await Self.oneTable()
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        let log = VideoControlsTests.plan(.appleLogProRes)
        let preview = { LogPreview(settings: settings, tables: $0, isInVideo: $1, plan: $2) }
        #expect(preview(tables, true, log) == nil)
        settings.changeVideo { ViewfinderLookChoice.table(table.id).apply(to: &$0) }
        #expect(preview(tables, true, log) == .table(table))
        #expect(preview(nil, true, log) == nil)
        settings.changeVideo { ViewfinderLookChoice.normalContrast.apply(to: &$0) }
        #expect(preview(tables, true, log) == .normalContrast(.appleLog))
        #expect(preview(nil, true, VideoControlsTests.plan(.appleLog2HEVC)) == .normalContrast(.appleLog2))
        #expect(preview(tables, false, log) == nil)
        #expect(preview(tables, true, nil) == nil)
        for format in [VideoFormat.standard, .proResRAW] {
            #expect(preview(tables, true, VideoControlsTests.plan(format)) == nil)
        }
    }

    @Test func redViewfinderWinsOverTheTable() async throws {
        let (_, table) = try await Self.oneTable()
        #expect(ViewfinderTableChoice.showsPreview(drawsInRed: false, preview: .table(table)))
        #expect(!ViewfinderTableChoice.showsPreview(drawsInRed: true, preview: .table(table)))
        #expect(!ViewfinderTableChoice.showsPreview(drawsInRed: false, preview: nil))
    }

    @Test func theLabelSaysItIsNotRecorded() async throws {
        let (_, table) = try await Self.oneTable()
        #expect(String(localized: ViewfinderLookText.label(.table(table))) == "Preview: \(table.name). Not recorded.")
        #expect(String(localized: ViewfinderLookText.label(.normalContrast(.appleLog))) == "Preview: normal contrast. Not recorded.")
        #expect(ViewfinderLookText.recoveredName == "Table")
    }

    @Test func theImportAlertCountsEachOutcome() {
        let id = PictureStyleID(rawValue: UUID())
        #expect(
            ViewfinderLookText.message(for: PictureStyleImportSummary(.notEnoughRoom(selected: 30, room: 25)))
                == "You picked 30 files, but there is room for 25 more tables. Nothing was imported.")
        #expect(
            ViewfinderLookText.message(
                for: PictureStyleImportSummary(.finished([.added(id), .refused(fileName: "a", reason: .tooLarge)])))
                == "Tables added: 1. Too large: 1.")
        #expect(
            ViewfinderLookText.message(for: PictureStyleImportSummary(.finished([.refused(fileName: "a", reason: .notCubeFile)])))
                == "Not .cube files: 1.")
    }

    @Test func thePickerOffersCubeFilesOnly() {
        #expect(ViewfinderLookSettingsView.importTypes.count == 1)
        #expect(!ViewfinderLookSettingsView.importTypes.contains(.json))
    }
}
