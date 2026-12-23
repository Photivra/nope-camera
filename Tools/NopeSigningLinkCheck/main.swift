// A minimal program that links NopeSigning the way the app does (statically, with dead-code
// stripping) and calls its signer and the C2PA reader path, so the linked binary contains
// everything signing can reach. CI builds it for iOS and runs scripts/check-no-networking.sh on
// it (docs/SECURITY_AUDIT.md; c2pa-swift-offline's docs/NETWORK-FREE.md). It is never shipped or run.
import Foundation
import NopeCore
import NopeSigning

let signer = ContentCredentialsSigner(
    keyProvider: platformKeyProvider(), generator: ClaimGenerator(name: "Link check", version: "0"),
    certificateName: "Link check")
let input = FileHandle.standardInput.readDataToEndOfFile()
let semaphore = DispatchSemaphore(value: 0)
Task {
    for format in PhotoFormat.allCases {
        for isProcessedByDevice in [false, true] {
            _ = try? await signer.sign(PhotoFile(format: format, data: input, isProcessedByDevice: isProcessedByDevice))
        }
    }
    semaphore.signal()
}
semaphore.wait()
