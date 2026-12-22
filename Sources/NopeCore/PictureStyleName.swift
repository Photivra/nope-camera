import Foundation

/// Cleans the name of a picture style, from a `.cube` file's `TITLE` line, its file name, or the
/// person's own rename.
///
/// A name comes from a file the person chose, so nothing in it is trusted (issue #357). The
/// cleaning removes what could make the name misleading or unreadable where it is shown, as
/// engine issue #965 and apps issue #412 found for other names:
/// - control characters, and format characters such as bidirectional overrides (U+202E) and
///   zero-width characters (U+200B), which can reorder or hide text;
/// - private-use and unassigned code points, and characters that draw nothing (Unicode's
///   default-ignorable code points, such as the Hangul filler U+3164);
/// - combining marks beyond ``maximumMarksPerCharacter`` on one character, which would draw
///   over the rows around it;
/// - runs of spaces, tabs and line breaks, and blank characters such as the braille blank
///   U+2800, which become one space; and spaces at either end.
///
/// A name with no visible character left reads as nothing. The result is at most
/// ``maximumLength`` characters and ``maximumByteCount`` bytes, so no name can make the style
/// index, a backup or a signed file grow.
///
/// ```swift
/// PictureStyleName.cleaned("  Warm\u{202E} Film\t ")   // "Warm Film"
/// PictureStyleName.cleaned(fileName: "Teal Orange.CUBE") // "Teal Orange"
/// ```
public enum PictureStyleName {
    /// The longest name kept, in characters (grapheme clusters). Sixty fits a Settings row and
    /// the viewfinder's style label at the largest text sizes, where it wraps; a longer name is
    /// cut at this length.
    public static let maximumLength = 60

    /// The longest name kept, in UTF-8 bytes: 240, four bytes for each of ``maximumLength``
    /// characters. A longer name is cut at a whole character.
    public static let maximumByteCount = 240

    /// The most combining marks kept on one character: 3, enough for every language's accents
    /// and tone marks; more are dropped.
    public static let maximumMarksPerCharacter = 3

    /// The file name extension of a `.cube` file, compared without regard to case.
    public static let cubeExtension = "cube"

    /// Cleans a name.
    ///
    /// - Parameter raw: The name as written in the file or typed by the person.
    /// - Returns: The cleaned name, or `nil` when nothing readable is left.
    public static func cleaned(_ raw: String) -> String? {
        var scalars = String.UnicodeScalarView()
        var endsInSpace = true
        var marks = 0
        for scalar in raw.unicodeScalars {
            switch kind(of: scalar) {
            case .removed:
                continue
            case .space:
                if !endsInSpace { scalars.append(" ") }
                endsInSpace = true
                marks = 0
            case .mark:
                // A mark after a space or at the start has nothing to sit on, and too many draw
                // over the rows around the name.
                guard !endsInSpace, marks < maximumMarksPerCharacter else { continue }
                scalars.append(scalar)
                marks += 1
            case .kept:
                scalars.append(scalar)
                endsInSpace = false
                marks = 0
            }
        }
        var name = String(scalars)
        if name.count > maximumLength { name = String(name.prefix(maximumLength)) }
        while name.utf8.count > maximumByteCount { name.removeLast() }
        while name.last == " " { name.removeLast() }
        return name.isEmpty ? nil : name
    }

    /// Cleans the name of a file, without its `.cube` extension.
    ///
    /// - Parameter fileName: The file's name, such as `Warm.cube`. Only the last path component
    ///   is used, so no folder name is kept.
    /// - Returns: The cleaned name, or `nil` when nothing readable is left.
    public static func cleaned(fileName: String) -> String? {
        var name = fileName
        if let slash = name.lastIndex(of: "/") { name = String(name[name.index(after: slash)...]) }
        let suffix = "." + cubeExtension
        if name.lowercased().hasSuffix(suffix) { name = String(name.dropLast(suffix.count)) }
        return cleaned(name)
    }

    /// Whether a file name ends in the `.cube` extension, in any case.
    ///
    /// - Parameter fileName: The file's name.
    /// - Returns: Whether it names a `.cube` file.
    public static func isCubeFileName(_ fileName: String) -> Bool {
        fileName.lowercased().hasSuffix("." + cubeExtension)
    }

    /// What the cleaning does with one Unicode scalar.
    enum ScalarKind: Equatable {
        /// The scalar is dropped.
        case removed
        /// The scalar separates words and becomes at most one space.
        case space
        /// The scalar is a combining mark, kept on the character before it up to
        /// ``maximumMarksPerCharacter``.
        case mark
        /// The scalar is kept.
        case kept
    }

    /// Characters that are letters to Unicode but draw nothing, beyond the default-ignorable
    /// ones: the braille pattern blank U+2800, and the halfwidth Hangul filler U+FFA0. They become
    /// a space.
    static let blankCharacters: Set<UInt32> = [0x2800, 0xFFA0]

    /// Characters that draw nothing on their own but shape the character before them, kept as
    /// marks so an emoji keeps its look: the zero width joiner U+200D, which joins emoji into one
    /// (Unicode Technical Standard #51, "Emoji ZWJ Sequences"), and the variation selectors
    /// U+FE00 to U+FE0F, such as the emoji presentation selector U+FE0F. As marks they count
    /// toward ``maximumMarksPerCharacter`` and are dropped with nothing before them.
    static let emojiJoiners: Set<UInt32> = Set([0x200D] + Array(0xFE00...0xFE0F))

    /// Classifies a scalar by its Unicode general category.
    ///
    /// - Parameter scalar: The scalar.
    /// - Returns: What the cleaning does with it.
    static func kind(of scalar: Unicode.Scalar) -> ScalarKind {
        if scalar.properties.isWhitespace || blankCharacters.contains(scalar.value) { return .space }
        if emojiJoiners.contains(scalar.value) { return .mark }
        if scalar.properties.isDefaultIgnorableCodePoint { return .removed }
        switch scalar.properties.generalCategory {
        case .control, .format, .privateUse, .surrogate, .unassigned: return .removed
        case .nonspacingMark, .spacingMark, .enclosingMark: return .mark
        default: return .kept
        }
    }
}
