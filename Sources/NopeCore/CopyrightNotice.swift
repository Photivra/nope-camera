import Foundation

/// The copyright years and holder (issue #209; `docs/design/release-1.1.md`, section 43).
///
/// Stability: stable since 1.2.
///
/// `NOTICE` and its bundled copy hold one line in plain text, with a plain hyphen:
/// "Copyright (C) 2026 <holder>" while the last year is the first, and
/// "Copyright (C) 2026-2027 <holder>" after it. That last year is the year of the release, a
/// committed value that `scripts/set-copyright-year.sh` writes and `scripts/check-repo.sh` holds.
/// An interface shows the years up to the current year instead, from the device's clock when the
/// text is shown: ``through(year:)`` with ``year(of:in:)``, or ``displayLine(forNotice:inYear:)``.
/// The display form has the sign and an en dash with no spaces: "© 2026" or "© 2026–2027", then
/// the holder.
///
/// ```swift
/// let year = CopyrightNotice.year(of: Date())
/// CopyrightNotice.displayLine(forNotice: text, inYear: year) // "© 2026–2027 Holder" in 2027
/// ```
public struct CopyrightNotice: Equatable, Sendable {
    /// The year the project's copyright starts. It never changes.
    public static let projectFirstYear = 2026

    /// What starts the line in `NOTICE`.
    public static let noticePrefix = "Copyright (C) "

    /// The first year.
    public let firstYear: Int

    /// The last year: the first year when the notice has one year.
    public let lastYear: Int

    /// The holder, as the notice names it.
    public let holder: String

    /// Creates a notice from its parts.
    ///
    /// - Parameters:
    ///   - firstYear: The first year.
    ///   - lastYear: The last year, not before the first.
    ///   - holder: The holder, starting with a letter.
    /// - Returns: `nil` when the last year is before the first or the holder doesn't start with a
    ///   letter (it is empty, or a stray year or dash was taken for it).
    public init?(firstYear: Int, lastYear: Int, holder: String) {
        let holder = holder.trimmingCharacters(in: .whitespaces)
        guard lastYear >= firstYear, holder.first?.isLetter == true else { return nil }
        self.firstYear = firstYear
        self.lastYear = lastYear
        self.holder = holder
    }

    /// Creates a notice from parts already checked.
    private init(first: Int, last: Int, holder: String) {
        firstYear = first
        lastYear = last
        self.holder = holder
    }

    /// Reads one line in the notice's form: "Copyright (C) 2026 <holder>" or
    /// "Copyright (C) 2026-2027 <holder>", with four-digit years, a plain hyphen, and a last year
    /// after the first.
    ///
    /// - Parameter line: The line, without its line break.
    /// - Returns: `nil` when the line is in any other form, such as "2026-2026", an en dash, a
    ///   two-digit year or no holder.
    public init?(line: String) {
        guard line.hasPrefix(Self.noticePrefix) else { return nil }
        let rest = line.dropFirst(Self.noticePrefix.count)
        guard let space = rest.firstIndex(of: " ") else { return nil }
        let years = rest[..<space].split(separator: "-", omittingEmptySubsequences: false)
        guard (1...2).contains(years.count),
            years.allSatisfy({ $0.count == 4 && $0.allSatisfy { $0.isASCII && $0.isNumber } }),
            let first = Int(years[0]), let last = Int(years[years.count - 1]),
            years.count == 1 || last > first
        else { return nil }
        self.init(firstYear: first, lastYear: last, holder: String(rest[rest.index(after: space)...]))
    }

    /// Reads the copyright line of a notice: its first line that starts with ``noticePrefix``.
    ///
    /// - Parameter notice: The notice's text.
    /// - Returns: `nil` when the notice has no such line, or the line isn't in the expected form.
    public init?(notice: String) {
        guard let line = Self.copyrightLine(in: notice) else { return nil }
        self.init(line: line)
    }

    /// The notice's first line that starts with "Copyright", as written.
    ///
    /// - Parameter notice: The notice's text.
    /// - Returns: The line, or `nil` when there is none.
    public static func copyrightLine(in notice: String) -> String? {
        notice.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { $0.hasPrefix("Copyright") }
    }

    /// The years for display: "2026", or "2026–2027" with an en dash and no spaces.
    public var years: String {
        firstYear == lastYear ? "\(firstYear)" : "\(firstYear)\u{2013}\(lastYear)"
    }

    /// The display line: "© 2026–2027" and the holder.
    public var displayLine: String {
        "\u{00A9} \(years) \(holder)"
    }

    /// The line as `NOTICE` writes it, with a plain hyphen: "Copyright (C) 2026-2027" and the
    /// holder.
    public var noticeLine: String {
        let years = firstYear == lastYear ? "\(firstYear)" : "\(firstYear)-\(lastYear)"
        return "\(Self.noticePrefix)\(years) \(holder)"
    }

    /// The notice as shown in a given year: the same first year and holder, and `year` as the last
    /// year, or the first year alone when `year` is not after it: for the project's notice, a
    /// clock set before 2026 shows "© 2026".
    ///
    /// - Parameter year: The current year, usually ``year(of:in:)`` of the device's clock.
    /// - Returns: The notice up to that year.
    public func through(year: Int) -> CopyrightNotice {
        CopyrightNotice(first: firstYear, last: max(firstYear, year), holder: holder)
    }

    /// The year of a date in the Gregorian calendar, in a time zone, so a device set to another
    /// calendar still shows the year the notice's years are counted in.
    ///
    /// - Parameters:
    ///   - date: The date, usually the device's clock when the text is shown.
    ///   - timeZone: The time zone; the device's by default, so the year turns at local midnight.
    /// - Returns: The year.
    public static func year(of date: Date, in timeZone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.year, from: date)
    }

    /// The line an interface shows for a notice in a given year: the display line up to that year
    /// (``through(year:)``) when the notice's copyright line is in the expected form, otherwise
    /// that line as written, so a notice that can't be read is still shown truthfully (a unit test
    /// over the bundled file keeps that from shipping).
    ///
    /// - Parameters:
    ///   - notice: The notice's text.
    ///   - year: The current year, usually ``year(of:in:)`` of the device's clock.
    /// - Returns: The line, or `nil` when the notice has no copyright line.
    public static func displayLine(forNotice notice: String, inYear year: Int) -> String? {
        CopyrightNotice(notice: notice)?.through(year: year).displayLine ?? copyrightLine(in: notice)
    }
}
