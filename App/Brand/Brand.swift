import Foundation
import NopeCore

// The app's names and addresses: the one place the libraries take them from (issue #206, part 2;
// docs/plans/1.2.0-developer-base.md, section 5.2, decision 178). Identifiers that Xcode needs
// before any Swift runs are in Brand.xcconfig beside this file. An app built on this package
// replaces both files with its own.

extension NopeBrand {
    /// Photivra Nope Camera's brand.
    ///
    /// The names written into files are the ones 1.1.0 wrote, so a photo's `Software` tag and its
    /// Content Credentials' claim generator, certificate name and recorded sentences stay the same
    /// byte for byte. The subsystem stays `com.photivra.nope` (decision 179), so saved Instruments
    /// setups keep working.
    static let app = NopeBrand(
        fullName: "Photivra Nope Camera",
        signerName: "Photivra Nope Camera",
        certificateName: "Photivra Nope Camera anonymous signer",
        softwareName: "Photivra Nope Camera",
        logSubsystem: "com.photivra.nope")
}
