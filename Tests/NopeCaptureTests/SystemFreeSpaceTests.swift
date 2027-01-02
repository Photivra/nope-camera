import Foundation
import Testing

@testable import NopeCapture

/// The free space read before something large is written.
struct SystemFreeSpaceTests {
    /// The system says how much is free where a file is, and nothing for a folder that isn't there.
    @Test func theFreeSpaceIsRead() throws {
        let folder = FileManager.default.temporaryDirectory
        #expect(try #require(SystemFreeSpace.bytes(at: folder.appendingPathComponent("a.mov"))) > 0)
        #expect(SystemFreeSpace.bytes(at: folder.appendingPathComponent(UUID().uuidString).appendingPathComponent("a.mov")) == nil)
    }
}
