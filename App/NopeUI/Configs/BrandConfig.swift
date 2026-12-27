import Foundation
import NopeCore

// Photivra Nope Camera's names: the one place the package takes them from (issue #206, part 2;
// docs/plans/1.2.0-developer-base.md, section 5.2, decisions 178 and 212). Identifiers that Xcode
// needs before any Swift runs are in Brand.xcconfig beside this file. To build another app on the
// package, change these values to your own.

extension NopeBrand {
    /// Photivra Nope Camera's brand, which the app passes to the package's capture, signing,
    /// Photos and logging code.
    ///
    /// The names written into files are the ones 1.1.0 wrote, so a photo's `Software` tag and its
    /// Content Credentials' claim generator, certificate name and recorded sentences stay the same
    /// byte for byte. The subsystem stays `com.photivra.nope` (decision 179), so saved Instruments
    /// setups keep working. For another app: every name, including the log subsystem.
    static let app = NopeBrand(
        fullName: "Photivra Nope Camera",
        signerName: "Photivra Nope Camera",
        certificateName: "Photivra Nope Camera anonymous signer",
        softwareName: "Photivra Nope Camera",
        logSubsystem: "com.photivra.nope")
}
