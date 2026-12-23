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
    /// read, then each file is read off the main thread, one at a time, up to its own limit.
    /// Files another app opened pass `opened: true`: each of their copies is deleted once the
    /// import ends, whatever its result. A file opened meanwhile, still waiting, is kept; what
    /// is left is deleted when the app leaves the foreground
    /// (`ScreenRequest.discardOpenedFiles(whileImporting:)`).
    ///
    /// - Parameters:
    ///   - urls: The files, in the order picked or opened.
    ///   - styles: The person's styles.
    ///   - opened: Whether the files are copies iOS made of files another app opened.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: The import's result.
    @MainActor
    static func importFiles(
        at urls: [URL], into styles: PictureStyles, opened: Bool = false,
        read: @escaping @Sendable (URL, Int) throws -> Data = Self.readPrefix
    ) async -> PictureStyleImportResult {
        let result = await styles.importFiles(named: urls.map(\.lastPathComponent)) { index, limit in
            file(at: urls[index], limit: limit, read: read)
        }
        if opened {
            for url in urls { try? FileManager.default.removeItem(at: url) }
        }
        return result
    }

    /// Imports picked files into the list of viewfinder tables, as
    /// ``importFiles(at:into:opened:read:)`` does into the picture styles.
    ///
    /// - Parameters:
    ///   - urls: The files, in the order picked.
    ///   - tables: The person's viewfinder tables.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: The import's result.
    @MainActor
    static func importFiles(
        at urls: [URL], into tables: ViewfinderTables,
        read: @escaping @Sendable (URL, Int) throws -> Data = Self.readPrefix
    ) async -> PictureStyleImportResult {
        await tables.importFiles(named: urls.map(\.lastPathComponent)) { index, limit in
            file(at: urls[index], limit: limit, read: read)
        }
    }

    /// Reads each picked file, in the order picked (``file(at:limit:read:)``).
    ///
    /// - Parameters:
    ///   - urls: The picked files.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: One file per URL, named by the URL's last path component.
    static func files(
        at urls: [URL], read: (URL, Int) throws -> Data = Self.readPrefix
    ) -> [PictureStyleFile] {
        urls.map { file(at: $0, limit: readLimit, read: read) }
    }

    /// Reads one picked file.
    ///
    /// The file's security-scoped access, which the Files picker grants, is held only while it
    /// is read. A file that can't be opened or read becomes a file with no bytes, which the
    /// library refuses like any other file it can't use, so the person still hears about it.
    ///
    /// - Parameters:
    ///   - url: The picked file.
    ///   - limit: The most bytes read.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: The file, named by the URL's last path component.
    static func file(at url: URL, limit: Int, read: (URL, Int) throws -> Data) -> PictureStyleFile {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        let data = (try? read(url, limit)) ?? Data()
        return PictureStyleFile(fileName: url.lastPathComponent, data: data)
    }

    /// The folder iOS copies a file into when another app opens it in this one: `Inbox` in the
    /// app's Documents folder, as the app doesn't open documents in place
    /// (`LSSupportsOpeningDocumentsInPlace` is `NO` in its Info.plist).
    ///
    /// Privacy (AGENTS.md, "Photos never linger", applied to every file the app is handed): the
    /// copies are deleted after their import (``importFiles(at:into:opened:read:)``), and the
    /// whole folder when the app leaves the foreground with nothing waiting (`ScreenRequest.discardOpenedFiles(whileImporting:)`), so nothing opened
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
