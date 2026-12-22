import Foundation

/// Identifies a picture style in the library, in settings and in presets.
///
/// It is a random UUID made when the style is imported. It says nothing about the file the
/// style came from or the person: it is never written into a photo.
public struct PictureStyleID: Hashable, Codable, Sendable, RawRepresentable {
    /// The identifier's UUID.
    public let rawValue: UUID

    /// Creates an identifier.
    ///
    /// - Parameter rawValue: The UUID.
    public init(rawValue: UUID) {
        self.rawValue = rawValue
    }

    /// A new random identifier.
    public static func random() -> PictureStyleID {
        PictureStyleID(rawValue: UUID())
    }
}

/// A picture style the person imported: a named color table that changes the copies, the
/// viewfinder and the DNG's embedded look (plan decision PS2), never the RAW data.
///
/// The app adds no style of its own (PS4, PS11). A style is made only by
/// ``PictureStyleLibrary/importFiles(_:newID:)`` from a checked `.cube` file, or restored from a
/// backup.
public struct PictureStyle: Identifiable, Equatable, Sendable {
    /// The style's identifier.
    public let id: PictureStyleID
    /// The style's name, cleaned by ``PictureStyleName``.
    public internal(set) var name: String
    /// Whether the style is one of the steps of the viewfinder's swipe and the format menu
    /// (PS5).
    public internal(set) var isEnabled: Bool
    /// The style's three-dimensional table. A one-dimensional file is stored expanded
    /// (``ColorLookupTable/init(expanding:)``, PS17).
    public let table: ColorLookupTable

    /// Creates a style. Only the library and a restore make one, from a name it has cleaned.
    ///
    /// - Parameters:
    ///   - id: The identifier.
    ///   - name: The cleaned name.
    ///   - isEnabled: Whether the style is enabled.
    ///   - table: The table.
    init(id: PictureStyleID, name: String, isEnabled: Bool, table: ColorLookupTable) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.table = table
    }
}
