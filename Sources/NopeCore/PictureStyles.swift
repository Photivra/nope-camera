import Foundation

/// The person's picture style library as an interface uses it: the library, its intents, and
/// saving each change (plan groups PL and PU).
///
/// The interface shows ``library`` and calls the intents; the rules are in
/// ``PictureStyleLibrary``. After each change the library is written to the store; when that
/// fails, ``lastSaveFailed`` is set so the interface can say the change wasn't saved. It sets
/// ``CameraModel/pictureStyles`` from ``library`` so the next photo uses the chosen style.
///
/// ```swift
/// let styles = PictureStyles(store: PictureStyleFileStore(folder: folder), capacity: 25)
/// let result = styles.importFiles(picked)
/// model.pictureStyles = styles.library
/// ```
@MainActor
@Observable
public final class PictureStyles {
    /// The person's styles.
    public private(set) var library: PictureStyleLibrary

    /// Whether the last change couldn't be written to the store. The change still applies until
    /// the app quits.
    public private(set) var lastSaveFailed = false

    /// Where the styles are kept.
    private let store: any PictureStyleStoring

    /// Creates the model and reads the stored styles.
    ///
    /// - Parameters:
    ///   - store: Where the styles are kept.
    ///   - capacity: The most styles the library holds: the app's configuration (decision 211).
    public init(store: any PictureStyleStoring, capacity: Int) {
        self.store = store
        library = PictureStyleLibrary(styles: store.load(), capacity: capacity)
    }

    /// Imports picked files (``PictureStyleLibrary/importFiles(_:newID:)``) and saves the
    /// library when any was added.
    ///
    /// - Parameters:
    ///   - files: The picked files, in the order picked.
    ///   - newID: Makes each new style's identifier; tests pass a fixed sequence.
    /// - Returns: What happened to each file, or that the selection didn't fit.
    public func importFiles(
        _ files: [PictureStyleFile], newID: () -> PictureStyleID = PictureStyleID.random
    ) -> PictureStyleImportResult {
        let result = library.importFiles(files, newID: newID)
        if case .finished(let items) = result, items.contains(where: { if case .added = $0 { true } else { false } }) {
            save()
        }
        return result
    }

    /// Renames a style and saves the change (``PictureStyleLibrary/rename(_:to:)``).
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - name: The new name.
    /// - Returns: Whether the style was renamed.
    @discardableResult
    public func rename(_ id: PictureStyleID, to name: String) -> Bool {
        guard library.rename(id, to: name) else { return false }
        save()
        return true
    }

    /// Enables or disables a style and saves the change.
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - isEnabled: Whether it is enabled.
    public func setEnabled(_ id: PictureStyleID, _ isEnabled: Bool) {
        library.setEnabled(id, isEnabled)
        save()
    }

    /// Turns on exactly the styles in a set, as a settings preset saved them, and saves the
    /// change when any switch changed (``PictureStyleLibrary/setEnabledStyles(_:)``).
    ///
    /// - Parameter ids: The styles to turn on.
    public func setEnabledStyles(_ ids: Set<PictureStyleID>) {
        if library.setEnabledStyles(ids) { save() }
    }

    /// Deletes a style and saves the change. A preset or setting that chose it then saves no
    /// style (``CameraModel/pictureStyles``).
    ///
    /// - Parameter id: The style's identifier.
    public func delete(_ id: PictureStyleID) {
        library.delete(id)
        save()
    }

    /// Moves a style to a new place and saves the change.
    ///
    /// - Parameters:
    ///   - id: The style's identifier.
    ///   - index: Its new place, counted from 0.
    public func move(_ id: PictureStyleID, to index: Int) {
        library.move(id, to: index)
        save()
    }

    /// Writes the library to the store, and records whether that failed.
    private func save() {
        do {
            try store.save(library.styles)
            lastSaveFailed = false
        } catch {
            lastSaveFailed = true
        }
    }
}
