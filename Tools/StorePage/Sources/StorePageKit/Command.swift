import Foundation

/// The command line: `store-page <compare|publish|reference> [--version X.Y.Z] [--send
/// text|screenshots|both] [--locale en-US] [--root <repository>]`.
///
/// The key is read from the environment only: `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8`
/// (the `.p8` file's text), the `app-store` environment's secrets. Nothing the tool prints
/// contains the key or a token.
public enum Command {
    /// The usage text.
    public static let usage = """
        usage: store-page compare|publish --version X.Y.Z [--send text|screenshots|both] [--locale en-US] [--root .]
               store-page reference
        environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8
        """

    /// Parses the arguments (without the program name).
    /// - Throws: ``StorePageError`` with the usage for anything it doesn't understand.
    public static func parse(_ arguments: [String], currentDirectory: URL) throws -> Options {
        guard let first = arguments.first, let mode = Mode(rawValue: first) else {
            throw StorePageError(usage)
        }
        var version = ""
        var send = Send.both
        var locale = "en-US"
        var root = currentDirectory
        var rest = arguments.dropFirst()
        while let flag = rest.popFirst() {
            guard let value = rest.popFirst() else { throw StorePageError("\(flag) needs a value\n" + usage) }
            switch flag {
            case "--version": version = value
            case "--send":
                guard let parsed = Send(rawValue: value) else { throw StorePageError("--send is text, screenshots or both\n" + usage) }
                send = parsed
            case "--locale": locale = value
            case "--root": root = URL(fileURLWithPath: value, relativeTo: currentDirectory)
            default: throw StorePageError("unknown option \(flag)\n" + usage)
            }
        }
        if mode != .reference && version.isEmpty {
            throw StorePageError("--version is required\n" + usage)
        }
        guard locale.range(of: "^[a-z]{2,3}(-[A-Za-z0-9]{2,4})?$", options: .regularExpression) != nil else {
            throw StorePageError("\(locale) isn't an App Store locale")
        }
        return Options(mode: mode, version: version, send: send, root: root, locale: locale)
    }

    /// Reads the key from the environment.
    /// - Throws: ``StorePageError`` naming the missing variable; `CryptoKitError` for a key that
    ///   isn't a P-256 private key.
    public static func key(from environment: [String: String]) throws -> APIKey {
        func value(_ name: String) throws -> String {
            guard let value = environment[name], !value.isEmpty else {
                throw StorePageError("\(name) is not set (an app-store environment secret)")
            }
            return value
        }
        return try APIKey(keyID: value("ASC_KEY_ID"), issuerID: value("ASC_ISSUER_ID"), pem: value("ASC_KEY_P8"))
    }
}
