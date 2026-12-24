import Foundation

/// A file on disk with one position for reading and writing: the signed copy of a recording.
///
/// A recording is too large for memory, so it is the one thing that is signed on disk (AGENTS.md,
/// "Photos never linger"; docs/plans/1.3.0.md, 3.2). The file stays open from the first byte
/// written to the last, because its folder's protection lets a file that is open be used after the
/// screen locks, but not opened again. It seeks as ``InMemoryFile`` does.
final class DiskFile {
    /// Why bytes can't be replaced.
    enum Failure: Error {
        /// The new bytes are more or fewer than the old, or their place can't be reached.
        case notReplaceable
    }

    /// The open file.
    private let handle: FileHandle

    /// Told how many bytes each read gave, for the progress of hashing.
    private let didRead: (Int) -> Void

    /// Creates an empty file and opens it. It takes the file protection of its folder.
    ///
    /// - Parameters:
    ///   - url: Where. Nothing may be there yet.
    ///   - didRead: Called after each read with the number of bytes.
    /// - Throws: The system's error, also when something is there already.
    init(creating url: URL, didRead: @escaping (Int) -> Void = { _ in }) throws {
        try Data().write(to: url, options: .withoutOverwriting)
        handle = try FileHandle(forUpdating: url)
        self.didRead = didRead
    }

    deinit {
        try? handle.close()
    }

    /// Writes at the position and moves past it.
    ///
    /// - Parameter data: The bytes.
    /// - Throws: The system's error, for example for a full disk (``isOutOfSpace(_:)``).
    func write(_ data: some DataProtocol) throws {
        try handle.write(contentsOf: data)
    }

    /// Writes over bytes in the middle of the file.
    ///
    /// - Parameters:
    ///   - count: How many bytes there are to replace.
    ///   - offset: Where they start.
    ///   - data: The new bytes, as many: more would write over what follows, and fewer would leave
    ///     some of the old.
    /// - Throws: ``Failure/notReplaceable``, or the system's error.
    func replace(_ count: Int, at offset: Int, with data: Data) throws {
        guard data.count == count, offset >= 0, seek(by: offset, from: InMemoryFile.SeekOrigin.start.rawValue) == offset
        else {
            throw Failure.notReplaceable
        }
        try write(data)
    }

    /// Moves the position to the first byte.
    ///
    /// - Throws: The system's error, for example for a file that was closed.
    func rewind() throws {
        try handle.seek(toOffset: 0)
    }

    /// Closes the file. Nothing can be read or written afterwards.
    ///
    /// - Throws: The system's error, which can be that of an earlier write.
    func close() throws {
        try handle.close()
    }

    /// Reads from the position and moves past what was read.
    ///
    /// - Parameter count: The most bytes to read.
    /// - Returns: The bytes, empty at the end of the file.
    /// - Throws: The system's error.
    func read(upTo count: Int) throws -> Data {
        let data = try handle.read(upToCount: count) ?? Data()
        didRead(data.count)
        return data
    }

    /// Moves the position.
    ///
    /// - Parameters:
    ///   - offset: The offset in bytes, which may be negative.
    ///   - rawOrigin: The library's seek mode (``InMemoryFile/SeekOrigin``).
    /// - Returns: The new position, or ``InMemoryFile/failure`` for an unknown mode, a position before
    ///   the start and a seek the system refuses.
    func seek(by offset: Int, from rawOrigin: Int) -> Int {
        guard let origin = InMemoryFile.SeekOrigin(rawValue: rawOrigin) else { return InMemoryFile.failure }
        do {
            let base =
                switch origin {
                case .start: 0
                case .current: Int(try handle.offset())
                case .end: Int(try handle.seekToEnd())
                }
            let (target, overflow) = base.addingReportingOverflow(offset)
            guard !overflow, target >= 0 else { return InMemoryFile.failure }
            try handle.seek(toOffset: UInt64(target))
            return target
        } catch {
            return InMemoryFile.failure
        }
    }

    /// Whether an error means that the disk is full: `CocoaError.fileWriteOutOfSpace`, or POSIX
    /// `ENOSPC`, itself or as the underlying error.
    ///
    /// - Parameter error: The error.
    /// - Returns: `true` for a full disk.
    static func isOutOfSpace(_ error: any Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain, error.code == CocoaError.Code.fileWriteOutOfSpace.rawValue { return true }
        if error.domain == NSPOSIXErrorDomain, error.code == Int(ENOSPC) { return true }
        return (error.userInfo[NSUnderlyingErrorKey] as? any Error).map(isOutOfSpace) ?? false
    }
}
