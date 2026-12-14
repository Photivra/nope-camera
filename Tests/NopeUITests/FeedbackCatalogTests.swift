import Foundation
import Testing

/// The iPad variants of the Feedback strings (issue #144), read from the String Catalogs: the
/// draft's system line says "iPadOS" on iPad, and so does the footer under Send Feedback
/// (string 136); on iPhone and other devices both are the key. Without this the iPad variants are
/// checked only by the iPad UI test of string 136.
struct FeedbackCatalogTests {
    static let resources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "Sources/NopeUI/Resources")

    /// The English device variants of a key in a catalog.
    static func deviceVariants(_ key: String, in table: String) throws -> [String: String] {
        let data = try Data(contentsOf: resources.appending(path: "\(table).xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: Any])
        let entry = try #require(strings[key] as? [String: Any], "\(key) is in \(table)")
        let english = try #require((entry["localizations"] as? [String: Any])?["en"] as? [String: Any])
        let device = try #require((english["variations"] as? [String: Any])?["device"] as? [String: Any])
        return device.compactMapValues { (($0 as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String }
    }

    @Test func theSystemLineSaysIPadOSOnIPad() throws {
        let variants = try Self.deviceVariants("iOS %@", in: "Localizable")
        #expect(variants == ["ipad": "iPadOS %@", "iphone": "iOS %@", "other": "iOS %@"])
    }

    @Test func theFooterSaysIPadOSOnIPad() throws {
        let key =
            "Opens Mail with a message to hello@photivra.com. It starts with the app's version and your iOS version; you can edit or delete them. Photivra Nope Camera sends nothing itself."
        let variants = try Self.deviceVariants(key, in: "Honesty")
        #expect(variants["iphone"] == key)
        #expect(variants["other"] == key)
        #expect(variants["ipad"] == key.replacingOccurrences(of: "your iOS version", with: "your iPadOS version"))
        #expect(variants.count == 3)
    }
}
