import Foundation

/// The viewfinder tools that stay on the screen while the controls are hidden, in clean view, one
/// choice for Photo and one for Video (issue #447).
///
/// Stability: stable since 1.3.
///
/// Each tool stays only while it is turned on itself. The package stores the person's choice
/// (``NopeSettings/cleanViewTools``) and says what to show (``CameraModel/shownTools(keeping:)``); an
/// interface draws only those, and asks the live analysis only for them
/// (``LiveAnalysisNeeds/needed(for:showing:)``), so a hidden tool costs no battery. Controls are never
/// among them.
///
/// ```swift
/// let shown = model.shownTools(keeping: settings.cleanViewTools)
/// if shown.contains(.guides), settings.overlays.showsGrid { GridOverlay() }
/// ```
public struct CleanViewTools: Equatable, Hashable, Sendable {
    /// A set of the two groups of tools.
    ///
    /// Stability: stable since 1.3.
    public struct Groups: OptionSet, Hashable, Sendable {
        /// The groups as bits.
        public let rawValue: Int

        /// Creates a set from its bits.
        ///
        /// - Parameter rawValue: The bits; ones that name no group are dropped.
        public init(rawValue: Int) {
            self.rawValue = rawValue & 0b11
        }

        /// The histogram, the waveform, the vectorscope and the live camera readout, with the zebra
        /// level and the false-color legend; in Video also the sound meter and the line with the format
        /// and the time left.
        public static let scopes = Groups(rawValue: 0b01)

        /// What lies on the picture itself: the grid, the level, the frame guide and the safe area,
        /// focus peaking, zebras and false color.
        public static let guides = Groups(rawValue: 0b10)

        /// Both groups, as while the controls show.
        public static let all: Groups = [.scopes, .guides]
    }

    /// What stays in Photo.
    public var photo: Groups

    /// What stays in Video.
    public var video: Groups

    /// Creates a choice.
    ///
    /// - Parameters:
    ///   - photo: What stays in Photo; nothing by default.
    ///   - video: What stays in Video; nothing by default.
    public init(photo: Groups = [], video: Groups = []) {
        self.photo = photo
        self.video = video
    }

    /// Nothing stays: the value where neither the person nor the app chose.
    public static let none = CleanViewTools()

    /// The choice as one number to store: Photo's bits, then Video's.
    var storedValue: Int { photo.rawValue | video.rawValue << 2 }

    /// Reads a stored choice; bits a later version could add are dropped.
    ///
    /// - Parameter storedValue: The number.
    init(storedValue: Int) {
        self.init(photo: Groups(rawValue: storedValue), video: Groups(rawValue: storedValue >> 2))
    }
}

extension CameraModel {
    /// The groups of viewfinder tools to show now: both while the controls show, and in clean view
    /// what the person keeps in the mode in use.
    ///
    /// - Parameter tools: The person's choice (``NopeSettings/cleanViewTools``).
    /// - Returns: The groups. A tool of a group in it shows only while it is turned on.
    public func shownTools(keeping tools: CleanViewTools) -> CleanViewTools.Groups {
        guard isCleanView else { return .all }
        return video.isOn ? tools.video : tools.photo
    }
}
