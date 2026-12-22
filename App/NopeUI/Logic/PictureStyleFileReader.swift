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

    /// Reads each picked file, in the order picked.
    ///
    /// Each file's security-scoped access, which the Files picker grants, is held only while
    /// it is read. A file that can't be opened or read becomes a file with no bytes, which the
    /// library refuses like any other file it can't use, so the person still hears about it.
    ///
    /// - Parameters:
    ///   - urls: The picked files.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: One file per URL, named by the URL's last path component.
    static func files(
        at urls: [URL], read: (URL, Int) throws -> Data = Self.readPrefix
    ) -> [PictureStyleFile] {
        urls.map { url in
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            let data = (try? read(url, readLimit)) ?? Data()
            return PictureStyleFile(fileName: url.lastPathComponent, data: data)
        }
    }

    /// The folder iOS copies a file into when another app opens it in this one: `Inbox` in the
    /// app's Documents folder, as the app doesn't open documents in place
    /// (`LSSupportsOpeningDocumentsInPlace` is `NO` in its Info.plist).
    static var inbox: URL {
        URL.documentsDirectory.appending(path: "Inbox", directoryHint: .isDirectory)
    }

    /// Reads the files another app opened in this one, then deletes the copies iOS made of them.
    ///
    /// Privacy (AGENTS.md, "Photos never linger", applied to every file the app is handed): the
    /// copies are read once, as ``files(at:read:)`` reads a picked file, and the whole inbox is
    /// deleted at once, so nothing opened stays in the app's container, including a copy left
    /// by an earlier opening that the app quit before importing.
    ///
    /// - Parameters:
    ///   - urls: The opened files.
    ///   - inbox: The folder iOS copies opened files into; tests pass a temporary one.
    ///   - read: Reads at most a number of bytes from a file; tests pass a fake.
    /// - Returns: One file per URL.
    static func openedFiles(
        at urls: [URL], inbox: URL = Self.inbox, read: (URL, Int) throws -> Data = Self.readPrefix
    ) -> [PictureStyleFile] {
        let files = files(at: urls, read: read)
        try? FileManager.default.removeItem(at: inbox)
        return files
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
