import Foundation

/// The software named in each manifest as the claim generator: the app's name and version.
///
/// Stability: stable since 1.2.
///
/// The C2PA specification requires `claim_generator_info.name` (C2PA 2.2, §10.2). The name comes
/// from the app's brand (`NopeBrand.signerName`); the library names no app. Privacy rule: the
/// name and version are the same for everyone running that version of the app; no device,
/// operating system or user detail is added.
public struct ClaimGenerator: Equatable, Sendable {
    /// The generator's name, the app's `NopeBrand.signerName`.
    @_spi(NopeInternals) public let name: String

    /// The app's marketing version, for example `0.1.0`.
    @_spi(NopeInternals) public let version: String

    /// Creates the claim generator for a version of an app.
    ///
    /// - Parameters:
    ///   - name: The name every manifest gives: the app's `NopeBrand.signerName`.
    ///   - version: The app's marketing version (`CFBundleShortVersionString`), for example
    ///     `0.1.0`.
    public init(name: String, version: String) {
        self.name = name
        self.version = version
    }
}
