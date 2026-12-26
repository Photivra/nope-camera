import Foundation
import Testing

@testable import NopeCore

/// The brand an app passes to the libraries (issue #206, part 2): every name is the app's, kept
/// as given, and labels form under the subsystem. A second brand, not this app's, is used
/// throughout, so nothing here depends on the app's own values.
struct NopeBrandTests {
    /// A brand that is not this app's.
    static let example = NopeBrand(
        fullName: "Example Camera", signerName: "Example Signer", certificateName: "Example Certificate",
        softwareName: "Example Software", logSubsystem: "org.example.camera")

    @Test func everyValueGivenIsKept() {
        let brand = Self.example
        #expect(brand.fullName == "Example Camera")
        #expect(brand.signerName == "Example Signer")
        #expect(brand.certificateName == "Example Certificate")
        #expect(brand.softwareName == "Example Software")
        #expect(brand.logSubsystem == "org.example.camera")
    }

    @Test func thePackageFormsNoNameOfItsOwn() {
        let brand = NopeBrand(fullName: "A", signerName: "B", certificateName: "C", softwareName: "D", logSubsystem: "e")
        #expect(brand.signerName == "B")
        #expect(brand.certificateName == "C")
        #expect(brand.softwareName == "D")
        #expect(brand != Self.example)
    }

    @Test func labelsFormUnderTheSubsystem() {
        #expect(Self.example.label("capture") == "org.example.camera.capture")
        #expect(Self.example.label("live-analysis") == "org.example.camera.live-analysis")
        #expect(Self.example.label("") == "org.example.camera")
    }
}
