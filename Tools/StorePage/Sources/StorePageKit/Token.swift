import CryptoKit
import Foundation

/// An App Store Connect API key: its ID, its issuer ID and its private key.
///
/// The private key is the `.p8` file's text, read from the environment by the command
/// (`ASC_KEY_P8`); it is never written to a file or printed.
public struct APIKey: Sendable {
    /// The key ID.
    public let keyID: String
    /// The issuer ID of the team.
    public let issuerID: String
    let privateKey: P256.Signing.PrivateKey

    /// Reads a key.
    /// - Parameters:
    ///   - keyID: the key ID shown in App Store Connect, Users and Access, Integrations.
    ///   - issuerID: the issuer ID shown on the same page.
    ///   - pem: the `.p8` file's text (a PKCS #8 P-256 private key in PEM).
    /// - Throws: `CryptoKitError` when `pem` isn't a P-256 private key.
    public init(keyID: String, issuerID: String, pem: String) throws {
        self.keyID = keyID
        self.issuerID = issuerID
        privateKey = try P256.Signing.PrivateKey(pemRepresentation: pem)
    }

    /// Creates a key from a private key, for tests.
    init(keyID: String, issuerID: String, privateKey: P256.Signing.PrivateKey) {
        self.keyID = keyID
        self.issuerID = issuerID
        self.privateKey = privateKey
    }
}

/// The signed token (JWT) the App Store Connect API takes in the `Authorization` header.
///
/// Apple, "Generating Tokens for API Requests": header `alg` ES256, `kid` the key ID, `typ` JWT;
/// payload `iss` the issuer ID, `iat` and `exp` in seconds since 1970, `aud`
/// `appstoreconnect-v1`; a lifetime of at most 20 minutes. The signature is the raw 64-byte
/// ECDSA P-256 signature (r and s), as JWS (RFC 7515, appendix A.3) requires.
/// https://developer.apple.com/documentation/appstoreconnectapi/generating-tokens-for-api-requests
public enum Token {
    /// The lifetime of each token: 15 minutes, under Apple's 20-minute limit.
    public static let lifetime: TimeInterval = 15 * 60

    /// Makes a token valid from `now` for ``lifetime``.
    /// - Throws: `CryptoKitError` when signing fails.
    public static func make(key: APIKey, now: Date) throws -> String {
        let issuedAt = Int(now.timeIntervalSince1970)
        let header: JSONValue = .object([
            "alg": .string("ES256"), "kid": .string(key.keyID), "typ": .string("JWT"),
        ])
        let payload: JSONValue = .object([
            "aud": .string("appstoreconnect-v1"),
            "exp": .integer(issuedAt + Int(lifetime)),
            "iat": .integer(issuedAt),
            "iss": .string(key.issuerID),
        ])
        let signingInput = try base64URL(header.data()) + "." + base64URL(payload.data())
        let signature = try key.privateKey.signature(for: Data(signingInput.utf8))
        return signingInput + "." + base64URL(signature.rawRepresentation)
    }

    /// Base64url without padding (RFC 7515, section 2).
    static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
