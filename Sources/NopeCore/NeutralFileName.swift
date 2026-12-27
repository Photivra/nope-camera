import Foundation

/// A random file name: eight characters from capital letters and digits that are not easily
/// confused, with nothing that names the app, such as `8F3K2QXD` (issue #133; docs/plans/
/// 1.1.0.md, decision 41).
///
/// Stability: stable since 1.2.
///
/// Privacy rule (docs/design/release-1.1.md, section 8): a name adds nothing the file doesn't
/// hold. A random name is new for every file or copy, so two copies of one photo can't be
/// matched by their names, and it holds no counter, which would show how many photos were taken.
/// The alphabet has no 0 or 1, so a name can't hold a year of this century, a month from 10 to 12,
/// or most days and times written in digits.
public enum NeutralFileName {
    /// The characters a name is made of: the digits 2 to 9 and the capital letters without I, L
    /// and O, which are easily confused with 1 and 0 (decision 41).
    static let alphabet = Array("23456789ABCDEFGHJKMNPQRSTUVWXYZ")

    /// How many characters a name has: eight (decision 41). With 31 characters that is about
    /// 8.5 × 10¹¹ names, so two names repeat about once in a million draws of 1,300.
    static let length = 8

    /// A new random name, from the system's random number generator
    /// (`SystemRandomNumberGenerator`, which Apple documents as cryptographically secure).
    ///
    /// - Returns: The name, without an extension.
    public static func make() -> String {
        var generator = SystemRandomNumberGenerator()
        return make(using: &generator)
    }

    /// A new random name from a given generator, for tests.
    ///
    /// - Parameter generator: The random number generator.
    /// - Returns: The name.
    static func make<Generator: RandomNumberGenerator>(using generator: inout Generator) -> String {
        String((0..<length).map { _ in alphabet[Int.random(in: alphabet.indices, using: &generator)] })
    }
}
