import Foundation
import NopeCore
import Testing

@_spi(NopeInternals) @testable import NopeCapture

/// The files a share hands to the share sheet (issue #132; docs/plans/1.1.0.md, 3.9): written
/// under their export name with complete protection in the share folder, and removed after a
/// finished, a canceled and a failed share, each in a temporary directory of the test's own.
struct ShareStagingTests {
    static let name = ExportFileName(base: "8F3K2QXD", isDated: false)
    static let pair = [PhotoFile(format: .raw, data: Data([1, 2])), PhotoFile(format: .heif, data: Data([3]))]

    @Test func eachFileIsWrittenUnderItsNameInAFolderOfItsOwn() throws {
        let files = TemporaryFiles(root: try LeftBehindTests.root())
        let staging = ShareStaging(files: files)
        let urls = try staging.stage(Self.pair, name: Self.name)

        #expect(urls.map(\.lastPathComponent) == ["8F3K2QXD.dng", "8F3K2QXD.heic"])
        #expect(try urls.map { try Data(contentsOf: $0) } == Self.pair.map(\.data))
        let folder = try #require(urls.first?.deletingLastPathComponent())
        #expect(urls.allSatisfy { $0.deletingLastPathComponent() == folder })
        #expect(
            folder.deletingLastPathComponent().resolvingSymlinksInPath()
                == files.url(of: .share).resolvingSymlinksInPath())
        #expect(UUID(uuidString: folder.lastPathComponent) != nil, "the folder's name is random")
        #expect(files.reservedCount == 1)
    }

    @Test func theFilesHaveCompleteProtection() throws {
        #expect(ShareStaging.protection == .completeFileProtection)
        let staging = ShareStaging(files: TemporaryFiles(root: try LeftBehindTests.root()))
        for url in try staging.stage(Self.pair, name: Self.name) {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            // The Simulator may not report a protection class; a device does.
            if let protection = attributes[.protectionKey] as? FileProtectionType {
                #expect(protection == .complete)
            }
        }
    }

    @Test func aFinishedOrCanceledShareRemovesEverything() throws {
        let files = TemporaryFiles(root: try LeftBehindTests.root())
        let staging = ShareStaging(files: files)
        let urls = try staging.stage(Self.pair, name: Self.name)
        staging.remove(urls)
        #expect(urls.allSatisfy { !LeftBehindTests.exists($0) })
        #expect(files.leftovers().isEmpty)
        #expect(files.reservedCount == 0)
        staging.remove(urls)  // a second removal does nothing
    }

    @Test func twoSharesOfOnePhotoDontCollide() throws {
        let files = TemporaryFiles(root: try LeftBehindTests.root())
        let staging = ShareStaging(files: files)
        let first = try staging.stage(Self.pair, name: Self.name)
        let second = try staging.stage(Self.pair, name: Self.name)
        #expect(first != second)
        staging.remove(first)
        #expect(second.allSatisfy(LeftBehindTests.exists))
    }

    @Test func aStagedShareSurvivesEmptyingButNotTheSweepOfTheNextLaunch() throws {
        let root = try LeftBehindTests.root()
        let staging = ShareStaging(files: TemporaryFiles(root: root))
        let urls = try staging.stage(Self.pair, name: Self.name)
        TemporaryFiles(root: root).sweep()  // the next launch: nothing is reserved there
        #expect(urls.allSatisfy { !LeftBehindTests.exists($0) })
    }

    @Test func aFailedWriteLeavesNothing() throws {
        let files = TemporaryFiles(root: try LeftBehindTests.root())
        let staging = ShareStaging(files: files)
        // Two files with the same name: the second write refuses to overwrite the first.
        let twins = [PhotoFile(format: .jpeg, data: Data([1])), PhotoFile(format: .jpeg, data: Data([2]))]
        #expect(throws: (any Error).self) { try staging.stage(twins, name: Self.name) }
        #expect(files.leftovers().isEmpty)
        #expect(files.reservedCount == 0)
    }

    @Test func aShareFolderThatCantBeCreatedFails() {
        let staging = ShareStaging(files: TemporaryFiles(root: URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)")))
        #expect(throws: (any Error).self) { try staging.stage(Self.pair, name: Self.name) }
    }

    @Test func theAppsStagingUsesTheAppsFolders() {
        #expect(ShareStaging().files === TemporaryFiles.app)
    }
}
