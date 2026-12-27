import Foundation
import NopeCore

/// LUTs an app comes with, and a store of its own, with plain imports only
/// (docs/STORED-DATA.md, "LUTs and viewfinder tables").
@MainActor
enum ConsumerStyles {
    /// The identifier of the app's own style: a fixed value, the same in every version, because
    /// the person's order and switch are kept under it.
    static let fadedID = PictureStyleID(rawValue: UUID(uuidString: "5F0C1E52-6C1B-4A52-9F0B-0B8B6E3A9D11") ?? UUID())

    /// A table made in code: every color moved a tenth of the way to mid gray.
    nonisolated static func fadedTable() -> ColorLookupTable? {
        let size = 2
        let steps = (0..<size).map { Float($0) / Float(size - 1) }
        var entries: [ColorLookupTable.Color] = []
        // Red changes fastest, as in a `.cube` file.
        for blue in steps {
            for green in steps {
                for red in steps {
                    entries.append(
                        ColorLookupTable.Color(
                            red: red * 0.9 + 0.05, green: green * 0.9 + 0.05, blue: blue * 0.9 + 0.05))
                }
            }
        }
        return try? ColorLookupTable(size: size, entries: entries)
    }

    /// The styles the app comes with.
    static func builtIn() -> [PictureStyle] {
        [fadedTable().flatMap { PictureStyle.builtIn(named: "Faded", id: fadedID, table: $0) }].compactMap(\.self)
    }

    /// The styles model: the app's own styles listed with the person's, kept in the app's store.
    static func makeStyles(store: SharedStyleStore) -> PictureStyles {
        PictureStyles(store: store, capacity: 25, builtIn: builtIn())
    }

    /// Reads the store again after something else wrote it, and gives the camera the new list.
    static func storeChanged(_ styles: PictureStyles, model: CameraModel) {
        styles.reload()
        model.pictureStyles = styles.library
    }
}

/// A store of the app's own, such as one kept in step between the person's devices: it holds
/// what it is given, and makes each style again from a name, an identifier and a table.
final class SharedStyleStore: PictureStyleStoring, @unchecked Sendable {
    /// One stored style.
    struct Record {
        /// The style's identifier.
        var id: PictureStyleID
        /// The style's name.
        var name: String
        /// Whether the style is enabled.
        var isEnabled: Bool
        /// The table, or `nil` for a style the app comes with.
        var table: ColorLookupTable?
    }

    private let lock = NSLock()
    private var records: [Record] = []

    /// The stored styles; one the app comes with is given back as its place only.
    func load() -> [PictureStyle] {
        lock.withLock { records }.compactMap { record in
            guard let table = record.table else {
                // The model puts the app's style in this place: only its switch is used.
                return ConsumerStyles.fadedTable().flatMap {
                    PictureStyle.builtIn(named: record.name, id: record.id, isEnabled: record.isEnabled, table: $0)
                }
            }
            return PictureStyle(named: record.name, id: record.id, isEnabled: record.isEnabled, table: table)
        }
    }

    /// Keeps the styles; the table of a style the app comes with is not stored.
    func save(_ styles: [PictureStyle]) throws(PictureStyleStoreError) {
        let new = styles.map {
            Record(id: $0.id, name: $0.name, isEnabled: $0.isEnabled, table: $0.isBuiltIn ? nil : $0.table)
        }
        lock.withLock { records = new }
    }
}
