import Foundation

/// The file name of a recording: by scene and take on a drive, otherwise as a photo's.
///
/// Stability: stable since 1.3.
///
/// Privacy rule: a scene's name is the person's own text. It is only ever the file's name, never
/// written inside the file (docs/design/release-1.3.md, section 4a).
public enum ClipName {
    /// The longest scene in a file name, in bytes: with the take, a number and the extension the
    /// name stays under the 255 bytes a file system allows.
    static let maximumSceneBytes = 200

    /// The name of a scene's take, without an extension: `Kitchen_T3`, or `T3` without a scene.
    ///
    /// - Parameters:
    ///   - scene: The scene as the person typed it. Characters a file name can't hold become `-`.
    ///   - take: The take.
    /// - Returns: The name.
    public static func base(scene: String, take: Int) -> String {
        let cleaned = fileSafe(scene)
        return cleaned.isEmpty ? "T\(take)" : "\(cleaned)_T\(take)"
    }

    /// The name with a number added while a file of that name exists: `Kitchen_T3 2`.
    ///
    /// - Parameters:
    ///   - base: The name wanted.
    ///   - isTaken: Whether a file of a name exists.
    /// - Returns: The first free name.
    public static func free(_ base: String, isTaken: (String) -> Bool) -> String {
        guard isTaken(base) else { return base }
        var number = 2
        while isTaken("\(base) \(number)") { number += 1 }
        return "\(base) \(number)"
    }

    /// The name of a recording that isn't named by scene and take, by the rule for photos
    /// (``ExportFileName``): the date and time the file holds, or a random name.
    ///
    /// - Parameters:
    ///   - inventory: The finished file's read-back.
    ///   - neutral: Whether Neutral File Names is on.
    ///   - random: Makes a random name.
    /// - Returns: The name, without an extension.
    @_spi(NopeInternals) public static func base(
        for inventory: MovieInventory, neutral: Bool, random: () -> String = NeutralFileName.make
    ) -> String {
        let key = MovieMetadataField.creationDate.inventoryKey
        guard !neutral, let date = inventory.items.first(where: { $0.key == key })?.text?.prefix(19), date.count == 19
        else { return random() }
        // The app wrote the text, and the read-back compared it: `2026-12-23T14:03:07`.
        return date.replacingOccurrences(of: "T", with: " ").replacingOccurrences(of: ":", with: ".")
    }

    /// A text as part of a file name: no path separators, control characters or leading dots, and
    /// at most ``maximumSceneBytes`` long.
    ///
    /// - Parameter text: The text.
    /// - Returns: The text to use, which may be empty.
    private static func fileSafe(_ text: String) -> String {
        // iOS and drives formatted as exFAT refuse different characters; these are both lists.
        // The control characters include Unicode's format characters; the two joiners among them
        // stay, because emoji and some scripts are written with them.
        let controls = CharacterSet.controlCharacters.subtracting(CharacterSet(charactersIn: "\u{200C}\u{200D}"))
        let refused = CharacterSet(charactersIn: "/\\:*?\"<>|").union(controls).union(.newlines)
        let joined = text.components(separatedBy: refused).joined(separator: "-")
        // Spaces and dots are dropped together, so that a dot behind a space isn't left to lead the
        // name and hide the file.
        var result = String(joined.drop { $0 == "." || $0.isWhitespace })
        while result.utf8.count > maximumSceneBytes { result.removeLast() }
        return result.trimmingCharacters(in: .whitespaces)
    }
}

extension VideoSettings {
    /// The timecode sources an app can offer now. A MIDI source is left out until device check
    /// VS10 shows that a recording can follow one.
    public static let offeredTimecodeSources: [TimecodeSource] = [.timeOfDay, .fromZero, .recordRun]

    /// The next clip's name, without an extension.
    public var nextClipName: String {
        ClipName.base(scene: clipScene, take: clipTake)
    }

    /// Changes the scene; a new scene starts again at take 1.
    ///
    /// - Parameter scene: The scene as typed.
    public mutating func setClipScene(_ scene: String) {
        let scene = String(scene.prefix(Self.maximumSceneLength))
        guard scene != clipScene else { return }
        clipScene = scene
        clipTake = Self.clipTakeRange.lowerBound
    }

    /// Moves on to the next take, after a recording named by scene and take was saved.
    ///
    /// - Parameter name: The name the recording was saved with (``SavedRecordingPlace/savedClipName``).
    ///   Nothing changes for `nil`, or when the scene or take was changed meanwhile.
    public mutating func advanceClipTake(after name: String?) {
        guard name == nextClipName else { return }
        clipTake = min(clipTake + 1, Self.clipTakeRange.upperBound)
    }
}
