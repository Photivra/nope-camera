import Foundation

/// The picture style backup (plan decisions PS12 and PS13): each style as a `.cube` file, and a
/// style settings file with the styles' names, order and enabled state.
///
/// Export writes these to a folder that the system turns into one ZIP
/// (``PictureStyleArchiving``). Restore is an import: the person unzips the archive in the Files
/// app and picks the `.cube` files together with the settings file;
/// ``PictureStyleLibrary/importFiles(_:newID:)`` reads the settings file through ``settings(from:)``.
public enum PictureStyleBackup {
    /// The settings file's name.
    public static let settingsFileName = "LUTs.json"

    /// The name the settings file had in 1.2.0, when the app called LUTs picture styles. A backup
    /// made then is still read (``isSettingsFile(_:)``).
    static let formerSettingsFileName = "Picture Styles.json"

    /// The largest settings file read, in bytes. Twenty-five entries of a 60-character name and
    /// a file name take under 8 KB; 64 KB leaves room and stops a damaged file being read whole.
    public static let maximumSettingsFileSize = 64 * 1024

    /// The settings file's encoding version. A file of a later version is refused.
    public static let encodingVersion = 1

    /// The name of a style's file when nothing of its name can be used.
    static let fallbackFileName = "LUT"

    /// The settings file's contents: an encoding version and the styles in order. Nothing else
    /// is written, and unknown keys are ignored on reading (plan section 4.6).
    public struct Settings: Codable, Equatable, Sendable {
        /// The encoding version, ``PictureStyleBackup/encodingVersion`` when written.
        public var version: Int
        /// The styles, in the library's order.
        public var styles: [Entry]

        /// One style in the settings file.
        public struct Entry: Codable, Equatable, Sendable {
            /// The style's name.
            public var name: String
            /// The name of the style's `.cube` file in the backup.
            public var file: String
            /// Whether the style is enabled.
            public var enabled: Bool

            /// Creates an entry.
            ///
            /// - Parameters:
            ///   - name: The style's name.
            ///   - file: The style's file name.
            ///   - enabled: Whether it is enabled.
            public init(name: String, file: String, enabled: Bool) {
                self.name = name
                self.file = file
                self.enabled = enabled
            }
        }

        /// Creates settings.
        ///
        /// - Parameters:
        ///   - version: The encoding version.
        ///   - styles: The styles, in order.
        public init(version: Int, styles: [Entry]) {
            self.version = version
            self.styles = styles
        }
    }

    /// The files of a backup: each style's `.cube` file (a style whose stored table can't be
    /// read is left out), named from its name with characters that aren't safe in a file name
    /// removed and the name in its `TITLE` line where it can be written, then the settings file.
    ///
    /// This holds every file in memory at once; ``makeArchive(of:in:archiver:)`` makes and
    /// writes them one at a time instead (``eachFile(of:_:)``).
    ///
    /// - Parameter library: The person's styles.
    /// - Returns: The files, in library order, with the settings file last.
    public static func files(of library: PictureStyleLibrary) -> [PictureStyleFile] {
        var files: [PictureStyleFile] = []
        eachFile(of: library) { files.append($0) }
        return files
    }

    /// Makes the files of a backup one at a time, in the order of ``files(of:)``, handing each
    /// to `body` before the next is made, so only one table's text is in memory at once.
    ///
    /// - Parameters:
    ///   - library: The person's styles.
    ///   - body: Takes each file; an error it throws stops the backup.
    /// - Throws: What `body` throws.
    static func eachFile<Failure: Error>(
        of library: PictureStyleLibrary, _ body: (PictureStyleFile) throws(Failure) -> Void
    ) throws(Failure) {
        var taken: Set<String> = [settingsFileName.lowercased()]
        var entries: [Settings.Entry] = []
        for style in library.styles where !style.isBuiltIn {
            // A style whose stored table is damaged has nothing to back up. A style the app
            // comes with is the app's, not the person's file, and is in every copy of the app.
            guard let table = style.table else { continue }
            let fileName = uniqueFileName(for: style.name, taken: &taken)
            try body(PictureStyleFile(fileName: fileName, data: Data(table.cubeText(title: style.name).utf8)))
            entries.append(Settings.Entry(name: style.name, file: fileName, enabled: style.isEnabled))
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        // Encoding plain strings, an integer and Booleans can't fail.
        let settings = try! encoder.encode(Settings(version: encodingVersion, styles: entries))
        try body(PictureStyleFile(fileName: settingsFileName, data: settings))
    }

    /// A `.cube` file name for a style, not yet used in the backup, compared without case.
    ///
    /// The name keeps letters, digits, spaces and common punctuation; it loses `/ \ : * ? " < >
    /// |`, which Files or other systems don't allow, and leading or trailing dots and spaces.
    /// A repeated name gets " 2", " 3" and so on.
    ///
    /// - Parameters:
    ///   - name: The style's name, already cleaned by ``PictureStyleName``.
    ///   - taken: The names used so far, lowercased; the new one is added.
    /// - Returns: The file name, ending in `.cube`.
    static func uniqueFileName(for name: String, taken: inout Set<String>) -> String {
        let unsafe = Set("/\\:*?\"<>|")
        var base = String(name.filter { !unsafe.contains($0) })
        while base.first == "." || base.first == " " { base.removeFirst() }
        while base.last == "." || base.last == " " { base.removeLast() }
        if base.isEmpty { base = fallbackFileName }
        var candidate = base + "." + PictureStyleName.cubeExtension
        var number = 2
        while taken.contains(candidate.lowercased()) {
            candidate = "\(base) \(number)." + PictureStyleName.cubeExtension
            number += 1
        }
        taken.insert(candidate.lowercased())
        return candidate
    }

    /// Whether a picked file is the settings file, by its name without regard to case. The name
    /// that 1.2.0 wrote counts too.
    ///
    /// - Parameter fileName: The file's name.
    /// - Returns: Whether it is the settings file.
    public static func isSettingsFile(_ fileName: String) -> Bool {
        [settingsFileName, formerSettingsFileName].contains { $0.lowercased() == fileName.lowercased() }
    }

    /// Reads a settings file, through the system's JSON decoder.
    ///
    /// - Parameter data: The file's bytes.
    /// - Returns: The settings, or `nil` when the file is larger than
    ///   ``maximumSettingsFileSize``, doesn't decode, is of a later version, or of a version
    ///   below 1, which no build wrote.
    public static func settings(from data: Data) -> Settings? {
        guard data.count <= maximumSettingsFileSize,
            let settings = try? JSONDecoder().decode(Settings.self, from: data),
            (1...encodingVersion).contains(settings.version)
        else { return nil }
        return settings
    }
}
