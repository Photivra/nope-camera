import Foundation
import Testing

/// The Honesty entries of Photo Details' summary of a RAW photo (`PhotoDetailsSummary.swift`), read
/// from `Honesty.xcstrings`: each key the code asks for is an entry of the catalog, so its
/// translator comment and any translation are used. The two with copies once asked for a key with a
/// period the catalog doesn't have, and English showed only because the key is the text
/// (docs/plans/notes-1.1/INT-W0.md, "A bug found and fixed").
struct PhotoDetailsSummaryCatalogTests {
    /// The keys `PhotoDetailsSummary` asks the Honesty table for, as the compiler writes them: the
    /// interpolated formats as `%@`.
    static let keys = [
        "RAW: one frame of sensor data",
        "RAW: one frame of sensor data, and a %@ copy developed by Photivra Nope Camera",
        "RAW: one frame of sensor data, and %@ copies developed by Photivra Nope Camera",
    ]

    @Test(arguments: keys)
    func theSummaryKeyIsAnHonestyEntry(key: String) throws {
        #expect(try !HonestyLimitsCatalogTests.texts(key).isEmpty)
    }
}
