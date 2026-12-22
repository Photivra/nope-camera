import Foundation

/// Cleans the name of a picture style, from a `.cube` file's `TITLE` line, its file name, or the
/// person's own rename.
///
/// A name comes from a file the person chose, so nothing in it is trusted (issue #357). The
/// cleaning removes what could make the name misleading or unreadable where it is shown, as
/// engine issue #965 and apps issue #412 found for other names:
/// - control characters, and format characters such as bidirectional overrides (U+202E) and
///   zero-width characters (U+200B), which can reorder or hide text;
/// - private-use and unassigned code points;
/// - runs of spaces, tabs and line breaks, which become one space; and spaces at either end.
///
/// The result is at most ``maximumLength`` characters.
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

    /// The file name extension of a `.cube` file, compared without regard to case.
    public static let cubeExtension = "cube"

    /// Cleans a name.
    ///
    /// - Parameter raw: The name as written in the file or typed by the person.
    /// - Returns: The cleaned name, or `nil` when nothing readable is left.
    public static func cleaned(_ raw: String) -> String? {
        var scalars = String.UnicodeScalarView()
        var endsInSpace = true
        for scalar in raw.unicodeScalars {
            switch kind(of: scalar) {
            case .removed:
                continue
            case .space:
                if !endsInSpace { scalars.append(" ") }
                endsInSpace = true
            case .kept:
                scalars.append(scalar)
                endsInSpace = false
            }
        }
        var name = String(scalars)
        if name.count > maximumLength { name = String(name.prefix(maximumLength)) }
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
        /// The scalar is kept.
        case kept
    }

    /// Classifies a scalar by its Unicode general category.
    ///
    /// - Parameter scalar: The scalar.
    /// - Returns: What the cleaning does with it.
    static func kind(of scalar: Unicode.Scalar) -> ScalarKind {
        if scalar.properties.isWhitespace { return .space }
        switch scalar.properties.generalCategory {
        case .control, .format, .privateUse, .surrogate, .unassigned: return .removed
        default: return .kept
        }
    }
}
