import Foundation
import Testing

/// Zebras and false color in the app's interface (issue #207; docs/design/release-1.1-final.md,
/// section 12.1): the two files that draw them use no table indexed by brightness. The package's
/// own file is checked by the same rule in `Tests/NopeCoreTests/ExposureBandsTests.swift`; these
/// two moved out of the package with the interface (decision 209).
struct ExposureAidsTableTests {
    /// The repository root, found from this file's path.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    @Test(arguments: ["App/NopeUI/ExposureAidsOverlay.swift", "App/NopeUI/FalseColorLegend.swift"])
    func noTableIndexedByBrightnessIsBuiltOrUsed(path: String) throws {
        // Each cell is classified by comparing its own value with the thresholds, on every path
        // that draws it. A lookup table would be an array of 256 entries, or an array subscripted
        // by a cell's brightness.
        let source = try String(contentsOf: Self.repositoryRoot.appending(path: path), encoding: .utf8)
        let code = source.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
        for pattern in [#"count:\s*256"#, #"\[\s*Int\(\s*(luma|value|brightness|\$0)"#, #"0\s*\.\.[.<]\s*25[56]"#, #"\[\s*(luma|value|brightness)\s*\]"#] {
            #expect(code.range(of: pattern, options: .regularExpression) == nil, "\(path) matches \(pattern)")
        }
    }
}
