import Foundation
import Testing

/// Holds docs/STORED-DATA.md to the code: every key the package stores is in its tables, and every
/// key in its tables is one the package has.
struct StoredKeysDocumentTests {
    /// The repository's root.
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The keys written as constants in the package's sources: a quoted `Nope….…` name, or the
    /// one key from before the prefix existed.
    static func keysInTheCode() throws -> Set<String> {
        let folder = root.appending(path: "Sources")
        let files = try #require(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
        var keys: Set<String> = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            for match in text.matches(of: /static let \w+ = "(Nope\w+\.[\w.]+|manualControlsEnabled)"/) {
                keys.insert(String(match.1))
            }
        }
        return keys
    }

    /// The keys in the first column of the document's tables.
    static func keysInTheDocument() throws -> Set<String> {
        let text = try String(contentsOf: root.appending(path: "docs/STORED-DATA.md"), encoding: .utf8)
        return Set(
            text.split(separator: "\n").compactMap { line in
                line.firstMatch(of: /^\| `(Nope\w+\.[\w.]+|manualControlsEnabled)` \|/).map { String($0.1) }
            })
    }

    @Test func theDocumentListsEveryKeyTheCodeStores() throws {
        let code = try Self.keysInTheCode()
        let document = try Self.keysInTheDocument()
        #expect(code.contains("NopeSettings.save"), "the search still finds the keys")
        #expect(code.subtracting(document).sorted() == [], "add these keys to docs/STORED-DATA.md")
        #expect(document.subtracting(code).sorted() == [], "these keys are no longer in the code")
    }
}
