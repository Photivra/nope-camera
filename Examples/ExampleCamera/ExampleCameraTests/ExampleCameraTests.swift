import Foundation
import NopeCore
import Testing

@testable import ExampleCamera

/// The example's two extension points, each used once: the in-memory settings store and the
/// folder save destination.
@MainActor
struct ExampleCameraTests {
    /// The launch argument keeps the settings in memory, so a change is stored nowhere else.
    @Test func theLaunchArgumentKeepsTheSettingsInMemory() {
        let store = ExampleConfiguration.settingsStore(arguments: ["ExampleCamera", "-ExampleCameraInMemorySettings"])
        #expect(store is InMemorySettingsStore)
        let settings = NopeSettings(store: store, configuration: ExampleConfiguration.configuration)
        #expect(settings.formats == [.heif])
        settings.setSignsPhotos(true)
        #expect(NopeSettings(store: store, configuration: ExampleConfiguration.configuration).signsPhotos)
    }

    /// The folder destination writes each file of each asset into its folder, with the
    /// extension of its format.
    @Test func theFolderDestinationWritesEveryFile() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let raw = PhotoFile(format: .raw, data: Data("raw".utf8))
        let heif = PhotoFile(format: .heif, data: Data("heif".utf8))
        let jpeg = PhotoFile(format: .jpeg, data: Data("jpeg".utf8))
        try await FolderLibrary(folder: folder).add([
            PhotoLibraryAsset(primary: raw, alternate: heif), PhotoLibraryAsset(primary: jpeg),
        ])
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(names.map { ($0 as NSString).pathExtension }.sorted() == ["dng", "heic", "jpg"])
        let contents = try names.map { try Data(contentsOf: folder.appending(path: $0)) }
        #expect(Set(contents) == [raw.data, heif.data, jpeg.data])
        // A folder that can't be made (a file is in its place) is a failed save.
        let blocked = FolderLibrary(folder: folder.appending(path: names[0]).appending(path: "Photos"))
        await #expect(throws: CaptureError.saveFailed) { try await blocked.add([PhotoLibraryAsset(primary: heif)]) }
    }
}
