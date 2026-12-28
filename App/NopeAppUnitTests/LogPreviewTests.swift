import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// Normal Contrast LUT: the switch, what it says, and when the camera shows Normal Contrast (issue #393,
/// decision V25).
@MainActor
struct LogPreviewTests {
    @Test func theSwitchIsKeptInTheVideoSettings() {
        var video = VideoConfig.settings
        #expect(!video.showsNormalContrast)
        video.showsNormalContrast = true
        #expect(video.viewfinderLook == .normalContrast)
        #expect(video.showsNormalContrast)
        video.showsNormalContrast = false
        #expect(video == VideoConfig.settings)
    }

    /// Test builds up to build 26 could import tables; a chosen one becomes Normal Contrast.
    @Test func anImportedTableBecomesNormalContrast() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.changeVideo {
            $0.viewfinderLook = .ownTable
            $0.viewfinderTable = ViewfinderTableID(rawValue: UUID())
        }
        #expect(settings.video.showsNormalContrast)
        let preview = LogPreview(settings: settings, isInVideo: true, plan: VideoControlsTests.plan(.appleLogProRes))
        #expect(preview?.curve == .appleLog)
        settings.changeVideo { $0.showsNormalContrast = true }
        #expect(settings.video.normalContrast == .normalContrast && settings.video.viewfinderTable == nil)
    }

    @Test func theImportedTablesAreDeletedAndNothingElse() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let kept = folder.appending(path: PictureStylesConfig.folderName, directoryHint: .isDirectory)
        let tables = folder.appending(path: "Viewfinder Tables", directoryHint: .isDirectory)
        for url in [kept, tables] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try Data([1]).write(to: url.appending(path: "a.table"))
        }
        ImportedViewfinderTables.delete(in: folder)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [PictureStylesConfig.folderName])
        #expect(FileManager.default.fileExists(atPath: kept.appending(path: "a.table").path))
        // Nothing to delete is no problem.
        ImportedViewfinderTables.delete(in: folder)
    }

    @Test func theCameraShowsNormalContrastOnlyWhileItRecordsLog() {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        let log = VideoControlsTests.plan(.appleLogProRes)
        let curve = { LogPreview(settings: settings, isInVideo: $0, plan: $1)?.curve }
        #expect(curve(true, log) == nil)
        settings.changeVideo { $0.showsNormalContrast = true }
        #expect(curve(true, log) == .appleLog)
        #expect(curve(true, VideoControlsTests.plan(.appleLog2HEVC)) == .appleLog2)
        #expect(curve(false, log) == nil)
        #expect(curve(true, nil) == nil)
        for format in [VideoFormat.standard, .proResRAW] {
            #expect(curve(true, VideoControlsTests.plan(format)) == nil)
        }
    }

    @Test func redViewfinderWinsOverTheTable() throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.changeVideo { $0.showsNormalContrast = true }
        let preview = try #require(LogPreview(settings: settings, isInVideo: true, plan: VideoControlsTests.plan(.appleLogProRes)))
        #expect(ViewfinderTableChoice.showsPreview(drawsInRed: false, preview: preview))
        #expect(!ViewfinderTableChoice.showsPreview(drawsInRed: true, preview: preview))
        #expect(!ViewfinderTableChoice.showsPreview(drawsInRed: false, preview: nil))
    }

    @Test func theTextsSayItIsNotRecorded() {
        #expect(String(localized: SettingsText.videoNormalContrast) == "Normal Contrast LUT")
        #expect(String(localized: NormalContrastText.label) == "Preview: normal contrast. Not recorded.")
    }
}
