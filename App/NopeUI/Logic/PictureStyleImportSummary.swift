import NopeCore

// What Settings > Picture Styles says after an import (issue #362, plan 4.2). App logic under the
// coverage gate (App/NopeUI/Logic/). The summary counts files by outcome and never names a file:
// interface text shows no file name (AGENTS.md, "Security checks").

/// The outcome of one import, counted for the message Picture Styles shows.
struct PictureStyleImportSummary: Equatable {
    /// How many styles were added.
    var added = 0

    /// How many files weren't .cube files.
    var notCubeFiles = 0

    /// How many files were over the size limit.
    var tooLarge = 0

    /// How many tables had a size the app doesn't accept.
    var unsupportedTableSizes = 0

    /// How many files couldn't be read as a table.
    var malformed = 0

    /// Whether a style settings file from a backup was read and applied.
    var restoredSettings = false

    /// Whether a style settings file was picked but couldn't be used.
    var refusedSettings = false

    /// A selection that didn't fit.
    struct Overflow: Equatable {
        /// How many files were picked.
        var selected: Int
        /// How many more styles the library has room for.
        var room: Int

        /// Creates the overflow.
        ///
        /// - Parameters:
        ///   - selected: How many files were picked.
        ///   - room: How many more styles the library has room for.
        init(selected: Int, room: Int) {
            self.selected = selected
            self.room = room
        }
    }

    /// When the selection didn't fit, how many files were picked and how many styles there is
    /// room for. Nothing was imported then.
    var notEnoughRoom: Overflow?

    /// Counts an import's result.
    ///
    /// - Parameter result: What `PictureStyles/importFiles(_:newID:)` returned.
    init(_ result: PictureStyleImportResult) {
        switch result {
        case .notEnoughRoom(let selected, let room):
            notEnoughRoom = Overflow(selected: selected, room: room)
        case .finished(let items):
            for item in items { count(item) }
        }
    }

    /// The number of files that couldn't be used, for every reason.
    var refused: Int {
        notCubeFiles + tooLarge + unsupportedTableSizes + malformed
    }

    /// Counts one file's outcome.
    ///
    /// - Parameter item: The outcome.
    private mutating func count(_ item: PictureStyleImportItem) {
        switch item {
        case .added: added += 1
        case .restoredSettings: restoredSettings = true
        case .refusedSettings: refusedSettings = true
        case .refused(_, let reason):
            switch reason {
            case .notCubeFile: notCubeFiles += 1
            case .tooLarge: tooLarge += 1
            case .unsupportedTableSize: unsupportedTableSizes += 1
            case .malformed: malformed += 1
            }
        }
    }
}

/// Where a style lands when the person drags it in the Picture Styles list (issue #362).
enum PictureStyleListMove {
    /// The style's new place for `PictureStyles/move(_:to:)`.
    ///
    /// SwiftUI's `onMove` gives the destination as a place in the list before the style is
    /// taken out of it, so a style moved down lands one place higher than that.
    ///
    /// - Parameters:
    ///   - source: The style's place before the move, counted from 0.
    ///   - destination: SwiftUI's destination.
    /// - Returns: The style's place after the move, counted from 0.
    static func index(from source: Int, to destination: Int) -> Int {
        destination > source ? destination - 1 : destination
    }
}
