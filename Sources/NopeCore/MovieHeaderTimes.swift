import Foundation

/// Sets the times in a movie's own headers to zero.
///
/// Privacy rule it enforces (AGENTS.md, "Metadata is allowlisted and verified"): a video holds the
/// time it was recorded only while Date and Time Taken and Time Zone are both on. iOS writes the
/// creation and modification times into the movie, track and media headers of every file made with
/// `AVAssetWriter`, `AVAssetExportSession` or `AVMutableMovie`, and none of them offers a way to leave
/// them out (measured on iOS 27.2 in the Simulator, 2026-12-24; docs/PRIVACY.md, "The headers' times").
/// So this is the one place where the project removes metadata by writing bytes instead of through a
/// system API, by the maintainer's decision.
///
/// It only writes zeros over fields that ``MovieReader`` found, which have a fixed place and length
/// (ISO/IEC 14496-12, 8.2.2, 8.3.2 and 8.4.2). Nothing moves and the file's size stays the same. Zero
/// is the earliest time the fields can hold, midnight on January 1, 1904. The caller reads the whole
/// file back afterwards and saves it only when it passes.
enum MovieHeaderTimes {
    /// Sets every creation and modification time in the headers of a movie to zero.
    ///
    /// Side effects: writes to the file, in place, and waits until it is on the disk.
    ///
    /// - Parameter url: The movie. One the reader has a problem with is left as it is.
    /// - Throws: The system's error when the file can't be read or written.
    static func blank(in url: URL) throws {
        let places = MovieReader.headerTimes(in: try MovieFile(url: url))
        let handle = try FileHandle(forUpdating: url)
        defer { try? handle.close() }
        for place in places {
            try handle.seek(toOffset: UInt64(place.lowerBound))
            try handle.write(contentsOf: Data(count: place.count))
        }
        try handle.synchronize()
    }
}
