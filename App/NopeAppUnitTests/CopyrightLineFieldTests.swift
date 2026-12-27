import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The example in the empty Copyright Line field (`CopyrightLineField`).
@MainActor
struct CopyrightLineFieldTests {
    /// The example names the year it is read in, so it never suggests last year's, and the year has no
    /// grouping separator.
    @Test func theExampleNamesTheCurrentYear() {
        #expect(CopyrightLineField.example(inYear: 2026) == "Example: © 2026 Your Name")
        #expect(CopyrightLineField.example(inYear: 2027) == "Example: © 2027 Your Name")
    }

    /// The example to copy is the line alone, without "Example:", so that it can be pasted as it
    /// is, and it names the current year too.
    @Test func theExampleToCopyIsTheLineAlone() {
        #expect(CopyrightLineField.sample(inYear: 2027) == "© 2027 Your Name")
        #expect(CopyrightLineField.example(inYear: 2027).hasSuffix(CopyrightLineField.sample(inYear: 2027)))
        #expect(CopyrightLineField.sampleHint == "To start from the example, touch and hold it, then tap Copy:")
    }

    /// The example to copy shows only under an empty field, never beside the person's own line.
    @Test func theExampleToCopyShowsOnlyUnderAnEmptyField() {
        #expect(CopyrightLineField.showsSample(under: ""))
        #expect(!CopyrightLineField.showsSample(under: "©"))
        #expect(!CopyrightLineField.showsSample(under: " "))
    }

    /// The field's prompt is that example for today's year.
    @Test func thePromptIsTheExampleForThisYear() {
        let year = CopyrightNotice.year(of: Date())
        #expect(CopyrightLineField.prompt == Text(verbatim: CopyrightLineField.example(inYear: year)))
    }
}
