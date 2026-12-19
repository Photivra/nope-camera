import Foundation
import Testing

@testable import NopeCore

/// The brand an app passes to the libraries (issue #206, part 2): the names written into files
/// default to forms of the full name, every value given is kept, and labels form under the
/// subsystem. A second brand, not this app's, is used throughout, so nothing here depends on the
/// app's own values.
struct NopeBrandTests {
    /// A brand made from its three required values.
    static let minimal = NopeBrand(fullName: "Example Camera", shortName: "Example", logSubsystem: "org.example.camera")

    @Test func theNamesWrittenIntoFilesDefaultToFormsOfTheFullName() {
        let brand = Self.minimal
        #expect(brand.fullName == "Example Camera")
        #expect(brand.shortName == "Example")
        #expect(brand.signerName == "Example Camera")
        #expect(brand.certificateName == "Example Camera anonymous signer")
        #expect(brand.softwareName == "Example Camera")
        #expect(brand.logSubsystem == "org.example.camera")
    }

    @Test func aMinimalBrandHasNoAddressesNoFeedbackAndNoNotices() {
        let brand = Self.minimal
        #expect(brand.addresses == NopeBrand.Addresses())
        #expect(brand.addresses.source == nil)
        #expect(brand.addresses.issues == nil)
        #expect(brand.addresses.privacyPolicy == nil)
        #expect(brand.addresses.helpSite == nil)
        #expect(brand.feedbackAddress == nil)
        #expect(brand.notices == NopeBrand.Notices())
        #expect(brand.notices.licenceSummary == nil)
        #expect(brand.notices.trademark == nil)
        #expect(brand.notices.pronunciation == nil)
    }

    @Test func everyValueGivenIsKept() throws {
        let source = try #require(URL(string: "https://example.org/source"))
        let issues = try #require(URL(string: "https://example.org/issues"))
        let privacy = try #require(URL(string: "https://example.org/privacy"))
        let help = try #require(URL(string: "https://example.org/help"))
        let brand = NopeBrand(
            fullName: "Example Camera", shortName: "Example", signerName: "Example Signer",
            certificateName: "Example Certificate", softwareName: "Example Software",
            addresses: .init(source: source, issues: issues, privacyPolicy: privacy, helpSite: help),
            feedbackAddress: "feedback@example.org", logSubsystem: "org.example.camera",
            notices: .init(licenceSummary: "Licence.", trademark: "Trademark.", pronunciation: "ex-AM-pul"))
        #expect(brand.signerName == "Example Signer")
        #expect(brand.certificateName == "Example Certificate")
        #expect(brand.softwareName == "Example Software")
        #expect(brand.addresses.source == source)
        #expect(brand.addresses.issues == issues)
        #expect(brand.addresses.privacyPolicy == privacy)
        #expect(brand.addresses.helpSite == help)
        #expect(brand.feedbackAddress == "feedback@example.org")
        #expect(brand.notices.licenceSummary == "Licence.")
        #expect(brand.notices.trademark == "Trademark.")
        #expect(brand.notices.pronunciation == "ex-AM-pul")
        #expect(brand != Self.minimal)
    }

    @Test func labelsFormUnderTheSubsystem() {
        #expect(Self.minimal.label("capture") == "org.example.camera.capture")
        #expect(Self.minimal.label("live-analysis") == "org.example.camera.live-analysis")
        #expect(Self.minimal.label("") == "org.example.camera")
    }
}
