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

/// A picture style: a named color table that changes the copies and the viewfinder (plan
/// decision PS2), never the RAW data.
///
/// A style the person imported is made by ``PictureStyleLibrary/importFiles(_:newID:)`` from a
/// checked `.cube` file, restored from a backup, or read back from the app's store, which reads a
/// table only when it is first needed (``table``). The package has no style of its own (PS4,
/// PS11). An app can make styles itself, from tables it has checked as ``ColorLookupTable``:
/// ``init(named:id:isEnabled:table:)`` for a store of its own (``PictureStyleStoring``), and
/// ``builtIn(named:id:isEnabled:table:)`` for the styles it comes with.
public struct PictureStyle: Identifiable, Equatable, Sendable {
    /// The style's identifier.
    public let id: PictureStyleID
    /// The style's name, cleaned by ``PictureStyleName``.
    public internal(set) var name: String
    /// Whether the style is one of the steps of the viewfinder's swipe and the format menu
    /// (PS5).
    public internal(set) var isEnabled: Bool
    /// Whether the style is one the app comes with (``builtIn(named:id:isEnabled:table:)``),
    /// not one the person imported. Such a style can be turned off and moved, but not renamed
    /// or deleted, takes none of the library's room, and is in no backup.
    ///
    /// Stability: stable since 1.3.
    public let isBuiltIn: Bool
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

    /// Creates a style from a table the app has, for a store of the app's own
    /// (``PictureStyleStoring``), such as one that keeps the person's styles in step between
    /// their devices.
    ///
    /// Stability: stable since 1.3.
    ///
    /// The table is a ``ColorLookupTable``, so it has passed the same checks as a picked file.
    ///
    /// - Parameters:
    ///   - name: The style's name. It is cleaned as a picked file's is (``PictureStyleName``).
    ///   - id: The identifier, the same each time the style is read.
    ///   - isEnabled: Whether the style is enabled; `true` by default.
    ///   - table: The table.
    /// - Returns: The style, or `nil` when nothing is left of the name.
    public init?(named name: String, id: PictureStyleID, isEnabled: Bool = true, table: ColorLookupTable) {
        guard let cleaned = PictureStyleName.cleaned(name) else { return nil }
        self.init(id: id, name: cleaned, isEnabled: isEnabled, source: PictureStyleTableSource(table: table))
    }

    /// A style the app comes with, passed to ``PictureStyles/init(store:capacity:builtIn:)``.
    ///
    /// Stability: stable since 1.3.
    ///
    /// ```swift
    /// let warm = PictureStyle.builtIn(named: "Warm", id: warmID, table: warmTable)
    /// let styles = PictureStyles(store: store, capacity: 25, builtIn: [warm].compactMap(\.self))
    /// ```
    ///
    /// - Parameters:
    ///   - name: The style's name, in the person's language. It is cleaned
    ///     (``PictureStyleName``).
    ///   - id: The identifier: a fixed value of the app's, the same in every version, because
    ///     the person's choice, order and switch are kept under it.
    ///   - isEnabled: Whether the style is enabled until the person changes it; `true` by
    ///     default.
    ///   - table: The table.
    /// - Returns: The style, or `nil` when nothing is left of the name.
    public static func builtIn(
        named name: String, id: PictureStyleID, isEnabled: Bool = true, table: ColorLookupTable
    ) -> PictureStyle? {
        PictureStyleName.cleaned(name).map {
            PictureStyle(id: id, name: $0, isEnabled: isEnabled, source: PictureStyleTableSource(table: table), isBuiltIn: true)
        }
    }

    /// Creates a style whose table comes from a source.
    ///
    /// - Parameters:
    ///   - id: The identifier.
    ///   - name: The cleaned name.
    ///   - isEnabled: Whether the style is enabled.
    ///   - source: Where the table comes from.
    ///   - isBuiltIn: Whether the app comes with the style; `false` by default.
    init(id: PictureStyleID, name: String, isEnabled: Bool, source: PictureStyleTableSource, isBuiltIn: Bool = false) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.source = source
        self.isBuiltIn = isBuiltIn
    }

    /// The place a store keeps for a style the app comes with: its identifier and switch, with
    /// no table of its own. ``PictureStyles`` puts the app's style in its place, or leaves it
    /// out when the app no longer has the style.
    ///
    /// - Parameters:
    ///   - id: The built-in style's identifier.
    ///   - name: The name it was stored with.
    ///   - isEnabled: Whether the person has it enabled.
    /// - Returns: A built-in style without a table.
    static func builtInPlace(id: PictureStyleID, name: String, isEnabled: Bool) -> PictureStyle {
        PictureStyle(
            id: id, name: name, isEnabled: isEnabled, source: PictureStyleTableSource(reading: { .damaged }), isBuiltIn: true)
    }

    /// Whether two styles are the same: identifier, name, switch, kind and table. Two styles with the
    /// same source are equal without reading it.
    ///
    /// - Parameters:
    ///   - lhs: A style.
    ///   - rhs: Another style.
    /// - Returns: Whether they are equal.
    public static func == (lhs: PictureStyle, rhs: PictureStyle) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.isEnabled == rhs.isEnabled && lhs.isBuiltIn == rhs.isBuiltIn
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
