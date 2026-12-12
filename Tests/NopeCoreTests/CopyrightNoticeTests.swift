import Foundation
import Testing

@testable import NopeCore

/// The copyright years and holder read from the notice's line (issue #209;
/// `docs/design/release-1.1.md`, section 43): "© 2026" while the last year is 2026, "© 2026–2027"
/// after it, and a line in any other form shown as written. What an interface shows runs to the
/// current year, from a clock the tests pass in, so no test depends on the real date. The
/// repository's `NOTICE` (which the app bundles unchanged, by `AboutScreenTests`) must be in the
/// expected form, so a notice the app can't read can't ship.
struct CopyrightNoticeTests {
    /// The repository's root, three folders above this file.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    @Test func oneYear() throws {
        let notice = try #require(CopyrightNotice(line: "Copyright (C) 2026 Example Holder, LLC"))
        #expect(notice.firstYear == 2026)
        #expect(notice.lastYear == 2026)
        #expect(notice.holder == "Example Holder, LLC")
        #expect(notice.years == "2026")
        #expect(notice.displayLine == "© 2026 Example Holder, LLC")
        #expect(notice.noticeLine == "Copyright (C) 2026 Example Holder, LLC")
    }

    @Test func aRangeHasAnEnDashOnScreenAndAHyphenInTheNotice() throws {
        let notice = try #require(CopyrightNotice(line: "Copyright (C) 2026-2027 Example Holder, LLC"))
        #expect(notice.firstYear == 2026)
        #expect(notice.lastYear == 2027)
        #expect(notice.years == "2026\u{2013}2027")
        #expect(notice.displayLine == "\u{00A9} 2026\u{2013}2027 Example Holder, LLC")
        #expect(notice.noticeLine == "Copyright (C) 2026-2027 Example Holder, LLC")
    }

    @Test(arguments: [
        "Copyright (C) 2026-2026 Holder",  // a range that ends where it starts
        "Copyright (C) 2027-2026 Holder",  // a range that runs backward
        "Copyright (C) 2026\u{2013}2027 Holder",  // an en dash in the plain-text notice
        "Copyright (C) 2026 - 2027 Holder",  // spaces around the hyphen
        "Copyright (C) 2026 2027 Holder",  // two years with no hyphen
        "Copyright (C) 26 Holder",  // a two-digit year
        "Copyright (C) 2026-27 Holder",  // a two-digit last year
        "Copyright (C) 2026-2027-2028 Holder",  // three years
        "Copyright (C) 2026- Holder",  // no last year
        "Copyright (C) 2O26 Holder",  // a letter for a digit
        "Copyright (C) ٢٠٢٦ Holder",  // digits that aren't ASCII
        "Copyright (C) 2026",  // no holder
        "Copyright (C) 2026 ",  // an empty holder
        "Copyright (C) 2026  ",  // a holder of spaces
        "© 2026 Holder",  // the display form, not the notice's
        "Copyright 2026 Holder",  // no (C)
        "",
    ])
    func aLineInAnotherFormIsRefused(line: String) {
        #expect(CopyrightNotice(line: line) == nil)
    }

    @Test func theParts() throws {
        #expect(CopyrightNotice(firstYear: 2027, lastYear: 2026, holder: "Holder") == nil)
        #expect(CopyrightNotice(firstYear: 2026, lastYear: 2026, holder: " ") == nil)
        let notice = try #require(CopyrightNotice(firstYear: 2026, lastYear: 2028, holder: " Holder "))
        #expect(notice.holder == "Holder")
        #expect(notice.displayLine == "© 2026–2028 Holder")
    }

    @Test func theLineIsFoundInTheNotice() throws {
        let text = "Photivra Nope Camera\n  Copyright (C) 2026-2027 Holder  \n\nCopyright (C) 2030 Other\n"
        #expect(CopyrightNotice.copyrightLine(in: text) == "Copyright (C) 2026-2027 Holder")
        let notice = try #require(CopyrightNotice(notice: text))
        #expect(notice.lastYear == 2027)
        #expect(notice.holder == "Holder")
        #expect(CopyrightNotice.displayLine(forNotice: text, inYear: 2027) == "© 2026–2027 Holder")
    }

    @Test func aNoticeLineThatCantBeReadIsShownAsWritten() {
        let text = "Photivra Nope Camera\nCopyright (C) 2026, 2027 Holder\n"
        #expect(CopyrightNotice(notice: text) == nil)
        #expect(CopyrightNotice.displayLine(forNotice: text, inYear: 2028) == "Copyright (C) 2026, 2027 Holder")
    }

    @Test func aNoticeWithoutACopyrightLine() {
        #expect(CopyrightNotice.copyrightLine(in: "Photivra Nope Camera\n\nNo line here.") == nil)
        #expect(CopyrightNotice(notice: "Photivra Nope Camera") == nil)
        #expect(CopyrightNotice.displayLine(forNotice: "", inYear: 2027) == nil)
    }

    /// The shown years run from the first year to the clock's year, whatever the notice's last
    /// year (the release's): "© 2026" in 2026, "© 2026–<year>" after it, and "© 2026" on a clock
    /// set before 2026.
    @Test(arguments: [
        (2026, "© 2026 Holder"),
        (2027, "© 2026\u{2013}2027 Holder"),
        (2031, "© 2026\u{2013}2031 Holder"),
        (2025, "© 2026 Holder"),
        (1970, "© 2026 Holder"),
    ])
    func theShownYearsRunToTheClocksYear(year: Int, line: String) throws {
        for text in ["Copyright (C) 2026 Holder\n", "Copyright (C) 2026-2027 Holder\n"] {
            #expect(CopyrightNotice.displayLine(forNotice: text, inYear: year) == line)
            let notice = try #require(CopyrightNotice(notice: text)).through(year: year)
            #expect(notice.firstYear == 2026)
            #expect(notice.lastYear == max(2026, year))
            #expect(notice.holder == "Holder")
        }
    }

    /// The year is the Gregorian year in the given time zone, so it turns at local midnight.
    @Test func theYearOfADate() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let berlin = try #require(TimeZone(identifier: "Europe/Berlin"))
        let losAngeles = try #require(TimeZone(identifier: "America/Los_Angeles"))
        // 2026-12-31 23:30 UTC: still 2026 in UTC and Los Angeles, already 2027 in Berlin.
        let newYearsEve = Date(timeIntervalSince1970: 1_798_759_800)
        #expect(CopyrightNotice.year(of: newYearsEve, in: utc) == 2026)
        #expect(CopyrightNotice.year(of: newYearsEve, in: losAngeles) == 2026)
        #expect(CopyrightNotice.year(of: newYearsEve, in: berlin) == 2027)
        #expect(CopyrightNotice.year(of: Date(timeIntervalSince1970: 0), in: utc) == 1970)
        #expect(CopyrightNotice.year(of: newYearsEve) == CopyrightNotice.year(of: newYearsEve, in: .current))
    }

    /// The repository's notice is in the expected form and starts in 2026. Its last year is the
    /// year of the newest dated release in `CHANGELOG.md`, which `scripts/check-repo.sh` holds.
    @Test func theRepositoryNoticeIsInTheExpectedForm() throws {
        let text = try String(contentsOf: Self.repositoryRoot.appending(path: "NOTICE"), encoding: .utf8)
        let notice = try #require(CopyrightNotice(notice: text))
        #expect(notice.firstYear == CopyrightNotice.projectFirstYear)
        #expect(notice.noticeLine == CopyrightNotice.copyrightLine(in: text))
    }
}
