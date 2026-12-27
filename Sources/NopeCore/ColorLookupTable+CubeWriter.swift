import Foundation

extension ColorLookupTable {
    /// The table as the text of a `.cube` file (Cube LUT Specification 1.0), which
    /// ``CubeFile/init(data:)`` reads back to an equal table.
    ///
    /// Picture styles are stored and exported in this form, re-serialised from the checked
    /// table, never as the bytes of the file the person picked (plan section 4.3). Each number
    /// is written in Swift's shortest form that reads back to the same 32-bit float, which the
    /// format's decimal grammar accepts (section 5.4); every value is finite, because the table
    /// was checked when it was made.
    ///
    /// - Parameter title: The `TITLE` line's text, or `nil` for none. It is written only when
    ///   it is printable ASCII without a double quote (section 5.6, and the reader's own rule,
    ///   ``ColorLookupTableError/invalidCharacter(line:)``); otherwise the line is left out.
    /// - Returns: The file's text, each line ending in a newline.
    public func cubeText(title: String?) -> String {
        var lines: [String] = []
        if let title, Self.isWritableTitle(title) { lines.append("TITLE \"\(title)\"") }
        if !hasDefaultDomain {
            lines.append("DOMAIN_MIN \(Self.text(domainMinimum))")
            lines.append("DOMAIN_MAX \(Self.text(domainMaximum))")
        }
        lines.append("LUT_3D_SIZE \(size)")
        lines.reserveCapacity(lines.count + entries.count)
        for entry in entries { lines.append(Self.text(entry)) }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Whether a title can be written on a `TITLE` line: not empty, printable ASCII (0x20 to
    /// 0x7E), no double quote, and no longer than leaves the line within
    /// ``CubeFile/maximumLineLength``.
    ///
    /// - Parameter title: The title.
    /// - Returns: Whether it can be written.
    static func isWritableTitle(_ title: String) -> Bool {
        let overhead = "TITLE \"\"".utf8.count
        return !title.isEmpty && title.utf8.count + overhead <= CubeFile.maximumLineLength
            && title.utf8.allSatisfy { (0x20...0x7E).contains($0) && $0 != UInt8(ascii: "\"") }
    }

    /// A color as three numbers separated by spaces.
    ///
    /// - Parameter color: The color.
    /// - Returns: The text.
    static func text(_ color: Color) -> String {
        "\(color.red.description) \(color.green.description) \(color.blue.description)"
    }
}
