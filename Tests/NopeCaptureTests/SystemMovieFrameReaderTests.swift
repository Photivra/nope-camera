import CoreGraphics
import Foundation
import NopeCore
import Testing

@testable import NopeCapture

/// Reads the first frame of a real movie file. A functional test: only AVFoundation decodes a movie,
/// so no unit test can check that the frame arrives (issue #22).
struct SystemMovieFrameReaderTests {
    @Test func theFirstFrameOfAMovieIsReadAtTheSizeAskedFor() async throws {
        let url = try await SystemMovieRewriterTests.movie([])
        defer { try? FileManager.default.removeItem(at: url) }
        let frame = try #require(await SystemMovieFrameReader().firstFrame(of: url, maximumPixelSize: 32))
        #expect(frame.width == 32 && frame.height == 32)
        #expect(frame.rgba.count == 32 * 32 * PhotoThumbnail.bytesPerPixel)
    }

    @Test func aFileThatIsNoMovieHasNoFrame() async throws {
        let url = SystemMovieRewriterTests.newFile()
        try Data("not a movie".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(await SystemMovieFrameReader().firstFrame(of: url, maximumPixelSize: 32) == nil)
    }
}
