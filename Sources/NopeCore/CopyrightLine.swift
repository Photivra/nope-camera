import Foundation

/// Makes the copyright line a person types safe to store and to write into their files.
///
/// Stability: stable since 1.3.
///
/// The text is the person's: nothing is added, and its wording and format aren't checked (the
/// maintainer's decision of 2026-12-26). Only what a tag can't hold, or a file wouldn't give back
/// unchanged, is taken out, because the read-back refuses a file whose line differs from the
/// stored one (AGENTS.md, "Fail closed"):
/// - control characters. The Exif `Copyright` tag ends at a NUL and uses one to separate two
///   notices (Exif 2.32, 4.6.4), and XML, which holds the line in a HEIF, allows none of the others
///   but tabs and line breaks (XML 1.0, 2.2);
/// - line breaks and tabs, which become a space: XML may change them (XML 1.0, 2.11 and 3.3.3);
/// - U+FFFE and U+FFFF, which XML doesn't allow, and U+FEFF, which a reader may take for a byte
///   order mark;
/// - spaces at either end, which readers of a tag may drop.
///
/// ```swift
/// CopyrightLine.cleaned("  © 2026\nAda ")  // "© 2026 Ada"
/// ```
public enum CopyrightLine {
    /// The longest line, in UTF-8 bytes. The line is stored with the settings, and the copy of them
    /// the Lock Screen camera gets has little room (``NopeSettingsSnapshot/appContextLimit``). Plain
    /// English letters take one byte each, "©" two.
    public static let maximumByteCount = 150

    /// Makes a line safe to store.
    ///
    /// - Parameter typed: The line as typed.
    /// - Returns: The line to store, at most ``maximumByteCount`` bytes; empty when nothing is left.
    public static func cleaned(_ typed: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in typed.unicodeScalars {
            if scalar == "\t" || CharacterSet.newlines.contains(scalar) {
                scalars.append(" ")
            } else if scalar.properties.generalCategory != .control, !refused.contains(scalar.value) {
                scalars.append(scalar)
            }
        }
        return limited(String(scalars).trimmingCharacters(in: .whitespaces)).trimmingCharacters(in: .whitespaces)
    }

    /// What a text field shows while the person types: the text cut at a whole character once it is
    /// longer than a line may be, so nothing typed is lost later without being seen. Spaces stay,
    /// because the next word may follow.
    ///
    /// - Parameter typed: The field's text.
    /// - Returns: The text, at most ``maximumByteCount`` bytes.
    public static func limited(_ typed: String) -> String {
        var end = typed.startIndex
        var bytes = 0
        for index in typed.indices {
            bytes += typed[index].utf8.count
            guard bytes <= maximumByteCount else { break }
            end = typed.index(after: index)
        }
        return String(typed[..<end])
    }

    /// The characters other than control characters that a file can't hold or may not give back.
    private static let refused: Set<UInt32> = [0xFEFF, 0xFFFE, 0xFFFF]
}
