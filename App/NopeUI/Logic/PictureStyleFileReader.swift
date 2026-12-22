import Foundation
import NopeCore

// Reading the files the person picks in Settings > Picture Styles (issue #362, plan 4.2). App
// logic under the coverage gate (App/NopeUI/Logic/).
//
// Privacy and safety (AGENTS.md, "Every file a user supplies is validated"; plan decision PS3):
// files come in only through the system Files picker, as data, never by path afterwards. At most
// the parser's limit plus one byte is read from each, so a huge file is refused without being
// loaded, and nothing is kept: the package's `PictureStyleLibrary` validates the bytes and
// stores its own copy of a table it accepts.

/// Reads picked files into `PictureStyleFile` values for `PictureStyles/importFiles(_:newID:)`.
enum PictureStyleFileReader {
    /// The most bytes read from one file: `CubeFile.maximumFileSize` plus one, so the library
    /// can tell a file over the limit from one exactly at it.
    static let readLimit = CubeFile.maximumFileSize + 1

    /// Imports picked or opened files into the library the safe way
    /// (`PictureStyles/importFiles(named:read:newID:)`): the count is checked before any file is
    /// read, then each file is read off the main thread, one at a time. Files another app opened
    /// pass `inbox`, which is deleted once the import ends, whatever its result.
    ///
    /// - Parameters:
    ///   - urls: The files, in the order picked or opened.
    ///   - styles: The person's styles.
    ///   - inbox: The folder iOS copied opened files into, or `nil` for picked files.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: The import's result.
    @MainActor
    static func importFiles(
        at urls: [URL], into styles: PictureStyles, inbox: URL? = nil,
        read: @escaping @Sendable (URL, Int) throws -> Data = Self.readPrefix
    ) async -> PictureStyleImportResult {
        let result = await styles.importFiles(named: urls.map(\.lastPathComponent)) { index in
            file(at: urls[index], read: read)
        }
        if let inbox { try? FileManager.default.removeItem(at: inbox) }
        return result
    }

    /// Reads each picked file, in the order picked (``file(at:read:)``).
    ///
    /// - Parameters:
    ///   - urls: The picked files.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: One file per URL, named by the URL's last path component.
    static func files(
        at urls: [URL], read: (URL, Int) throws -> Data = Self.readPrefix
    ) -> [PictureStyleFile] {
        urls.map { file(at: $0, read: read) }
    }

    /// Reads one picked file.
    ///
    /// The file's security-scoped access, which the Files picker grants, is held only while it
    /// is read. A file that can't be opened or read becomes a file with no bytes, which the
    /// library refuses like any other file it can't use, so the person still hears about it.
    ///
    /// - Parameters:
    ///   - url: The picked file.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: The file, named by the URL's last path component.
    static func file(at url: URL, read: (URL, Int) throws -> Data = Self.readPrefix) -> PictureStyleFile {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        let data = (try? read(url, readLimit)) ?? Data()
        return PictureStyleFile(fileName: url.lastPathComponent, data: data)
    }

    /// The folder iOS copies a file into when another app opens it in this one: `Inbox` in the
    /// app's Documents folder, as the app doesn't open documents in place
    /// (`LSSupportsOpeningDocumentsInPlace` is `NO` in its Info.plist).
    ///
    /// Privacy (AGENTS.md, "Photos never linger", applied to every file the app is handed): the
    /// whole folder is deleted after each import of opened files
    /// (``importFiles(at:into:inbox:read:)``) and when the app leaves the foreground with
    /// nothing waiting (`ScreenRequest.discardOpenedFiles(whileImporting:)`), so nothing opened
    /// stays in the app's container.
    static var inbox: URL {
        URL.documentsDirectory.appending(path: "Inbox", directoryHint: .isDirectory)
    }

    /// Reads at most `limit` bytes from the start of a file.
    ///
    /// - Parameters:
    ///   - url: The file.
    ///   - limit: The most bytes to read.
    /// - Returns: The bytes read; fewer than `limit` when the file is shorter.
    /// - Throws: The file system's error when the file can't be opened or read.
    static func readPrefix(_ url: URL, limit: Int) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try handle.read(upToCount: limit) ?? Data()
    }
}
