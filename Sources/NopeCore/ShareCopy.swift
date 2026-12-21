import Foundation

/// Writes the files a share hands to the share sheet, and removes them again (issue #132).
///
/// Stability: stable since 1.2.
///
/// `NopeCapture`'s `ShareStaging` writes each file under its export name (``ExportFileName``)
/// with complete file protection, in the app's own share folder; the sweep at launch removes
/// whatever a share left (issue #135).
public protocol SharedFileStaging: Sendable {
    /// Writes one photo's files for the share sheet.
    ///
    /// - Parameters:
    ///   - files: The files: the saved files, or the copies without optional details.
    ///   - name: Their name; each file gets it with its own extension.
    /// - Returns: Where each file was written, in the order of `files`.
    /// - Throws: The file system's error, for example with no free space. Nothing is left on
    ///   disk then.
    func stage(_ files: [PhotoFile], name: ExportFileName) throws -> [URL]

    /// Removes files ``stage(_:name:)`` wrote. A file already gone is skipped.
    ///
    /// - Parameter urls: The files.
    func remove(_ urls: [URL])
}

/// One share from the Last Photo viewer, from Share… to the share sheet closing, as a pure state
/// machine (issue #132; docs/design/release-1.1.md, 7.3 and 7.7; figure
/// `release-1.1/share-copy.svg`).
///
/// Stability: stable since 1.2.
///
/// The When Sharing setting picks the first screen: As Saved goes to the share sheet (after the
/// location confirmation when a file holds a location, decision 39), Without Optional Details
/// makes the copy and shows its summary, and Ask Each Time shows the share step with neither
/// option selected. The interface renders ``screen``, sends each person's action and each
/// finished task as an ``Event``, and runs the ``Effect``s ``handle(_:)`` returns
/// (``CameraModel`` does: ``CameraModel/perform(_:)``).
///
/// Privacy rule (the honesty test of docs/plans/1.1.0.md, 3.9): the files a share without
/// optional details stages are only ever the copies of an ``ShareWithoutDetails/Outcome/copies(_:)``
/// outcome, which passed the read-back; As Saved stages the held saved files unchanged. Every
/// staged file is removed when the share ends, however it ends.
public struct ShareCopy: Equatable, Sendable {
    /// What the person shares.
    public enum Choice: Equatable, Sendable, CaseIterable {
        /// A copy with the optional details removed. Listed first in the share step.
        case withoutOptionalDetails
        /// The saved file as it is, with every detail and its signature.
        case asSaved
    }

    /// What the share shows now.
    public enum Screen: Equatable, Sendable {
        /// As Saved, when a file holds a location: "This file includes its location." (string
        /// 31b), or the plural for a pair (string 238), with Share and Cancel.
        case confirmLocation(fileCount: Int)
        /// The share step (Ask Each Time): both options, the one chosen or `nil` before a choice;
        /// Continue is unavailable until one is chosen (string 240).
        case step(selection: Choice?)
        /// The summary's screen while the copy is made: "Making the copy…" (string 239), with
        /// Continue unavailable.
        case makingCopy
        /// The summary of the copy, with Continue.
        case summary(ShareWithoutDetails.Summary)
        /// Nothing is shared, and why (string 239 or 34), with Close as the only action.
        case failed(ShareWithoutDetails.Failure)
        /// The files of a choice are being written for the share sheet; the interface shows
        /// nothing new.
        case staging(Choice)
        /// The share sheet, with the staged files.
        case sheet(SharedFiles)
        /// The share is over; the interface shows the viewer as it was.
        case ended
    }

    /// The files handed to the share sheet.
    public struct SharedFiles: Equatable, Sendable {
        /// What was chosen.
        public let choice: Choice
        /// The staged files, in the order of the photo's files.
        public let urls: [URL]

        /// Creates a record.
        ///
        /// - Parameters:
        ///   - choice: What was chosen.
        ///   - urls: The staged files.
        public init(choice: Choice, urls: [URL]) {
            self.choice = choice
            self.urls = urls
        }

        /// The files' names, as the share sheet shows them.
        public var fileNames: [String] { urls.map(\.lastPathComponent) }
    }

    /// Work the interface runs for the share, then reports back as an ``Event``.
    public enum Effect: Equatable, Sendable {
        /// Make the copies without optional details of the photo's files
        /// (``PhotoSaver/detailFreeCopies(of:metadata:)``), then send ``Event/copiesMade(_:)``.
        case makeCopies([PhotoFile])
        /// Write the files for the share sheet (``SharedFileStaging/stage(_:name:)``), then send
        /// ``Event/staged(_:)`` or ``Event/stagingFailed``.
        case stage([PhotoFile], name: ExportFileName)
        /// Remove staged files (``SharedFileStaging/remove(_:)``); nothing is sent back.
        case remove([URL])
    }

    /// What happened: a person's action or a finished effect.
    public enum Event: Equatable, Sendable {
        /// An option of the share step was chosen.
        case choose(Choice)
        /// Continue in the step or the summary.
        case proceed
        /// Share in the location confirmation.
        case confirmLocation
        /// Cancel, Back, Close or Escape: the share ends without sharing.
        case cancel
        /// The copies are made or failed.
        case copiesMade(ShareWithoutDetails.Outcome)
        /// The files are written.
        case staged([URL])
        /// The files couldn't be written.
        case stagingFailed
        /// The share sheet closed, finished or canceled. The app doesn't know which (7.7).
        case sheetClosed
        /// The app went to the background. Whatever step the share is at (the choice, the
        /// location confirmation, "Making the copy…", the summary, the staging or the system's
        /// sheet), it ends and its files are removed. Privacy: the files of a share are released
        /// when the app leaves the foreground, as every held photo file is (AGENTS.md, "Photos
        /// never linger"; issue #236).
        case wentToBackground
    }

    /// What the share shows now.
    public private(set) var screen: Screen

    /// The photo's saved files, held in memory (``SessionPhoto/holdsFiles``).
    public let files: [PhotoFile]

    /// The saved photo's signature status, for the summary's Signature row.
    public let signature: SignatureStatus

    /// The saved files' read-backs, in the order of ``files``.
    let savedInventories: [MetadataInventory]

    /// Whether Neutral File Names is on.
    let neutralFileNames: Bool

    /// The random name drawn for this share, used when the files' name is random.
    let randomBase: String

    /// The copies, once made and passed.
    private(set) var copies: [ShareWithoutDetails.Copy] = []

    /// Starts a share of one photo.
    ///
    /// - Parameters:
    ///   - files: The photo's held saved files; a share needs at least one.
    ///   - photo: The saved photo: its read-backs and signature status.
    ///   - setting: The When Sharing choice.
    ///   - neutralFileNames: Whether Neutral File Names is on.
    ///   - random: Makes the share's random name; ``NeutralFileName/make()`` unless a test gives
    ///     another.
    /// - Returns: The share and the effects to run, or `nil` when no file is held (Share… is
    ///   unavailable, string 106).
    public static func start(
        files: [PhotoFile], photo: SavedPhoto, setting: WhenSharing, neutralFileNames: Bool,
        random: () -> String = NeutralFileName.make
    ) -> (share: ShareCopy, effects: [Effect])? {
        let inventories = files.compactMap { photo.metadata[$0.format] }
        guard !files.isEmpty, inventories.count == files.count else { return nil }
        var share = ShareCopy(
            screen: .ended, files: files, signature: photo.signature, savedInventories: inventories,
            neutralFileNames: neutralFileNames, randomBase: random())
        let effects: [Effect]
        switch setting {
        case .asSaved: effects = share.begin(.asSaved)
        case .withoutOptionalDetails: effects = share.begin(.withoutOptionalDetails)
        case .askEachTime:
            share.screen = .step(selection: nil)
            effects = []
        }
        return (share, effects)
    }

    /// Creates a share in a given state.
    ///
    /// - Parameters:
    ///   - screen: The first screen.
    ///   - files: The held saved files.
    ///   - signature: The saved photo's signature status.
    ///   - savedInventories: The saved files' read-backs.
    ///   - neutralFileNames: Whether Neutral File Names is on.
    ///   - randomBase: The share's random name.
    private init(
        screen: Screen, files: [PhotoFile], signature: SignatureStatus, savedInventories: [MetadataInventory],
        neutralFileNames: Bool, randomBase: String
    ) {
        self.screen = screen
        self.files = files
        self.signature = signature
        self.savedInventories = savedInventories
        self.neutralFileNames = neutralFileNames
        self.randomBase = randomBase
    }

    /// Whether a saved file holds a location, so As Saved confirms first (string 31b).
    public var savedFilesHoldALocation: Bool {
        // The app's name tells only `Software` apart and the generic camera model only
        // `UniqueCameraModel`, never the location, so neither is needed here.
        ShareWithoutDetails.held(.location, in: savedInventories, appName: "", genericCameraModel: "")
    }

    /// The name the files of a choice get (string 51; ``ExportFileName``): for As Saved, from the
    /// saved files' read-back; for the copy, from the copies' read-back once they are made, and
    /// before that the random name they will get, since a copy never holds a date.
    ///
    /// - Parameter choice: The choice.
    /// - Returns: The name.
    public func name(for choice: Choice) -> ExportFileName {
        let inventories: [MetadataInventory]
        switch choice {
        case .asSaved: inventories = savedInventories
        case .withoutOptionalDetails:
            guard !copies.isEmpty else { return ExportFileName(base: randomBase, isDated: false) }
            inventories = copies.map(\.copyInventory)
        }
        return ExportFileName.name(for: inventories, neutral: neutralFileNames, random: { randomBase })
    }

    /// Moves the share on after an event.
    ///
    /// - Parameter event: What happened.
    /// - Returns: The effects to run, in order.
    public mutating func handle(_ event: Event) -> [Effect] {
        switch (screen, event) {
        case (.step, .choose(let choice)):
            screen = .step(selection: choice)
            return []
        case (.step(let selection?), .proceed):
            return begin(selection)
        case (.confirmLocation, .confirmLocation):
            return stage(.asSaved)
        case (.makingCopy, .copiesMade(.copies(let made))) where !made.isEmpty && made.map(\.saved) == files:
            copies = made
            let name = name(for: .withoutOptionalDetails)
            screen = .summary(ShareWithoutDetails.summary(of: made, savedSignature: signature, name: name))
            return []
        case (.makingCopy, .copiesMade(let outcome)):
            // Copies of other files than this share's are never shared (fail closed).
            screen = .failed(outcome == .failed(.readBackFailed) ? .readBackFailed : .couldNotMake)
            return []
        case (.summary, .proceed):
            return stage(.withoutOptionalDetails)
        case (.staging(let choice), .staged(let urls)):
            screen = .sheet(SharedFiles(choice: choice, urls: urls))
            return []
        case (.staging, .stagingFailed):
            screen = .failed(.couldNotMake)
            return []
        case (.sheet(let shared), .sheetClosed), (.sheet(let shared), .cancel), (.sheet(let shared), .wentToBackground):
            screen = .ended
            return [.remove(shared.urls)]
        case (.ended, .staged(let urls)):
            // Files written after the share was canceled are removed at once.
            return [.remove(urls)]
        case (.ended, _):
            return []
        case (_, .cancel), (_, .wentToBackground):
            screen = .ended
            copies = []
            return []
        default:
            return []
        }
    }

    /// Begins a choice: the location confirmation or the share sheet for As Saved, the copy
    /// for Without Optional Details.
    ///
    /// - Parameter choice: The choice.
    /// - Returns: The effects to run.
    private mutating func begin(_ choice: Choice) -> [Effect] {
        switch choice {
        case .asSaved:
            guard !savedFilesHoldALocation else {
                screen = .confirmLocation(fileCount: files.count)
                return []
            }
            return stage(.asSaved)
        case .withoutOptionalDetails:
            screen = .makingCopy
            return [.makeCopies(files)]
        }
    }

    /// Stages a choice's files for the share sheet: the saved files for As Saved, the copies
    /// that passed for Without Optional Details.
    ///
    /// - Parameter choice: The choice.
    /// - Returns: The staging effect.
    private mutating func stage(_ choice: Choice) -> [Effect] {
        screen = .staging(choice)
        let shared = choice == .asSaved ? files : copies.map(\.copy)
        return [.stage(shared, name: name(for: choice))]
    }
}
