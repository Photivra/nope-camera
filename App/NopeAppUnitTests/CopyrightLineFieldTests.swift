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

    /// The field's prompt is that example for today's year.
    @Test func thePromptIsTheExampleForThisYear() {
        let year = CopyrightNotice.year(of: Date())
        #expect(CopyrightLineField.prompt == Text(verbatim: CopyrightLineField.example(inYear: year)))
    }
}
