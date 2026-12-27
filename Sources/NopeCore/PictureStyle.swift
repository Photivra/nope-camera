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

/// A picture style the person imported: a named color table that changes the copies and the
/// viewfinder (plan decision PS2), never the RAW data.
///
/// The app adds no style of its own (PS4, PS11). A style is made only by
/// ``PictureStyleLibrary/importFiles(_:newID:)`` from a checked `.cube` file, restored from a
/// backup, or read back from the app's own store, which reads a table only when it is first
/// needed (``table``).
public struct PictureStyle: Identifiable, Equatable, Sendable {
    /// The style's identifier.
    public let id: PictureStyleID
    /// The style's name, cleaned by ``PictureStyleName``.
    public internal(set) var name: String
    /// Whether the style is one of the steps of the viewfinder's swipe and the format menu
    /// (PS5).
    public internal(set) var isEnabled: Bool
    /// Where the table comes from.
    let source: PictureStyleTableSource

    /// The style's three-dimensional table, or `nil` when its stored file can no longer be read
    /// or fails the table's checks. A one-dimensional file is stored expanded
    /// (``ColorLookupTable/init(expanding:)``, PS17).
    ///
    /// A style read from the store reads its table here the first time, once, and keeps it; a
    /// style that is never chosen never reads its table. A style without a table is never
    /// applied (``CameraModel``).
    public var table: ColorLookupTable? { source.table }

    /// Creates a style with its table. Only the library and a restore make one, from a name it
    /// has cleaned.
    ///
    /// - Parameters:
    ///   - id: The identifier.
    ///   - name: The cleaned name.
    ///   - isEnabled: Whether the style is enabled.
    ///   - table: The table.
    init(id: PictureStyleID, name: String, isEnabled: Bool, table: ColorLookupTable) {
        self.init(id: id, name: name, isEnabled: isEnabled, source: PictureStyleTableSource(table: table))
    }

    /// Creates a style whose table comes from a source.
    ///
    /// - Parameters:
    ///   - id: The identifier.
    ///   - name: The cleaned name.
    ///   - isEnabled: Whether the style is enabled.
    ///   - source: Where the table comes from.
    init(id: PictureStyleID, name: String, isEnabled: Bool, source: PictureStyleTableSource) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.source = source
    }

    /// Whether two styles are the same: identifier, name, switch and table. Two styles with the
    /// same source are equal without reading it.
    ///
    /// - Parameters:
    ///   - lhs: A style.
    ///   - rhs: Another style.
    /// - Returns: Whether they are equal.
    public static func == (lhs: PictureStyle, rhs: PictureStyle) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.isEnabled == rhs.isEnabled
            && (lhs.source === rhs.source || lhs.table == rhs.table)
    }
}

/// Where a picture style's table comes from: a table in memory, or a stored file read the first
/// time the table is asked for (issue #362, so a launch reads no table it doesn't use).
///
/// It is shared by the copies of a style, so a table is read at most once. A lock makes it safe
/// to ask from any thread.
final class PictureStyleTableSource: @unchecked Sendable {
    /// What one attempt to read a stored table found.
    enum Reading: Equatable {
        /// The table, checked.
        case table(ColorLookupTable)
        /// The file is missing or fails the checks: it never will be read.
        case damaged
        /// The file is there but can't be opened now, as while the device is locked: the next
        /// ask tries again.
        case unavailable
    }

    /// What the source holds.
    private enum State {
        /// The table.
        case loaded(ColorLookupTable)
        /// A file not read yet, and how to read it.
        case stored(@Sendable () -> Reading)
        /// A file that couldn't be read.
        case failed
    }

    /// Guards ``state``.
    private let lock = NSLock()

    /// What the source holds; read and written under ``lock``.
    private var state: State

    /// A source that holds a table.
    ///
    /// - Parameter table: The table.
    init(table: ColorLookupTable) {
        state = .loaded(table)
    }

    /// A source that reads its table the first time it is asked for; `nil` reads as damaged.
    ///
    /// - Parameter read: Reads and checks the table, or returns `nil`; called at most once.
    convenience init(read: @escaping @Sendable () -> ColorLookupTable?) {
        self.init(reading: { read().map(Reading.table) ?? .damaged })
    }

    /// A source that reads its table when it is asked for, until a reading is the table or
    /// finds it damaged.
    ///
    /// - Parameter reading: Reads and checks the table.
    init(reading: @escaping @Sendable () -> Reading) {
        state = .stored(reading)
    }

    /// The table, read now if it wasn't yet, or `nil` when it is damaged or can't be read now.
    var table: ColorLookupTable? {
        lock.withLock {
            switch state {
            case .loaded(let table):
                return table
            case .failed:
                return nil
            case .stored(let read):
                switch read() {
                case .table(let table):
                    state = .loaded(table)
                    return table
                case .damaged:
                    state = .failed
                    return nil
                case .unavailable:
                    return nil
                }
            }
        }
    }

    /// Whether the table has been read: for tests.
    var isLoaded: Bool {
        lock.withLock {
            if case .loaded = state { return true }
            return false
        }
    }
}
