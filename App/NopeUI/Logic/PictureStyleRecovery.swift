import Foundation

// The word that starts the name of a picture style recovered after its library's index was
// damaged (issue #362). App logic under the coverage gate (App/NopeUI/Logic/).

/// Text the app passes to the picture style store.
public enum PictureStyleRecovery {
    /// The start of a recovered style's name, such as "LUT" in "LUT 2", in the person's
    /// language. The store adds the number (`PictureStyleFileStore.recoveredName`).
    public static var name: String {
        String(
            localized: "LUT", bundle: .module,
            comment: "Start of the name given to a LUT recovered after the list of LUTs was damaged; the app adds a number, as in \"LUT 2\". The person can rename it.")
    }
}
