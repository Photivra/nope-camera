#if DEBUG
// Device check D5 probe (issue #307), never merged: writes the probe's lines to a file in the
// app's own container, Library/Caches/d5probe.log, so they can be copied off the device later
// (devicectl device copy from) without the Mac watching. No photo data; only metering values.

import Foundation

/// The D5 probe's log file.
public enum D5ProbeLog {
    /// Serializes writes from the capture queue and the main actor.
    private static let lock = NSLock()

    /// The file: Library/Caches/d5probe.log in the app's container.
    private static let url: URL? = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
        .appending(path: "d5probe.log")

    /// Appends a line with the time.
    ///
    /// - Parameter line: The line.
    public static func write(_ line: String) {
        guard let url else { return }
        let stamp = Date().formatted(.iso8601.time(includingFractionalSeconds: true))
        let data = Data("\(stamp) \(line)\n".utf8)
        lock.lock()
        defer { lock.unlock() }
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }
}
#endif
