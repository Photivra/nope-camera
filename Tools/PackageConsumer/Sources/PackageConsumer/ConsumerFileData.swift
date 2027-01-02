import NopeCore

/// The choices 1.3 added late for what a file may hold and what the camera processes, made with
/// plain imports only (docs/UPGRADING.md, "Entries a policy doesn't name" and after): each is an
/// app's own, and the package's built-in value is the most private one. This consumer chooses the
/// other value of each, so the outside-consumer check fails when one can no longer be chosen from
/// outside the package.
@MainActor
enum ConsumerFileData {
    /// A photo policy that keeps an entry it doesn't name. The app then marks the entry and tells
    /// the person (``unrecognizedNames(photo:video:settings:)``).
    static let photoPolicy = MetadataPolicy(fields: MetadataField.catalog, unrecognizedEntries: .kept)

    /// A video policy that keeps an entry it doesn't name, and asks the person about a recording
    /// that still holds a blocked entry (``heldNames(in:)``).
    static let moviePolicy: MovieMetadataPolicy = {
        var policy = MovieMetadataPolicy(fields: MovieMetadataField.catalog, unrecognizedEntries: .kept)
        policy.blockedEntries = .asked
        return policy
    }()

    /// What a recording may say about itself under ``moviePolicy``.
    static let metadata = MovieMetadataOptions(
        policy: moviePolicy, softwareName: ConsumerConfiguration.brand.softwareName, appVersion: "1.0",
        timecodeWithoutDate: .omitted)

    /// The tags and keys the documented policies know and never save, as an app's own list of them
    /// would show them.
    static var blockedNames: [String] {
        MetadataField.knownIdentifierNames.values.sorted() + MovieMetadataField.knownIdentifiers.sorted()
    }

    /// The entries of a saved photo and a saved video that no list names, which the person hasn't
    /// been told about yet. An interface says so once and marks them (`Control.notRecognized`).
    ///
    /// - Parameters:
    ///   - photo: The photo's details.
    ///   - video: The video's details.
    ///   - settings: The app's settings, which remember the names already told.
    /// - Returns: The names to tell the person about; empty while the note is off.
    static func unrecognizedNames(photo: PhotoDetails, video: VideoDetails, settings: NopeSettings) -> [String] {
        settings.setNotesUnrecognizedEntries(true)
        return settings.noteUnrecognizedEntries(photo.unrecognizedEntryNames + video.unrecognizedEntryNames)
    }

    /// What a recording holds while the model waits for the person's answer, as an alert names it.
    ///
    /// - Parameter model: The camera model.
    /// - Returns: The switches' raw names and the entries' own names; empty while nothing is held.
    static func heldNames(in model: CameraModel) -> [String] {
        (model.video.heldDetails ?? []).map { detail in
            switch detail {
            case .setting(let item): item.rawValue
            case .entry(let name): name
            }
        }
    }

    /// Gives the model the person's answer about a held recording.
    ///
    /// - Parameters:
    ///   - keep: Whether to keep the recording.
    ///   - model: The camera model.
    static func answer(keep: Bool, model: CameraModel) async {
        await model.send(.video(.answerHeldRecording(keep: keep)))
    }

    /// Turns on the processing the package leaves off: red-eye reduction for photos, and the
    /// system's sound processing and low light noise reduction for videos.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The app's settings.
    static func turnOnProcessing(model: CameraModel, settings: NopeSettings) async {
        await model.send(.setRedEyeReduction(true))
        var video = settings.video
        video.usesSystemSoundProcessing = true
        video.reducesLowLightNoise = true
        settings.setVideo(video)
    }

    /// Reads the space the system keeps free for ProRes, and says whether ProRes needs it.
    ///
    /// - Parameter model: The camera model.
    /// - Returns: `true` where the device records ProRes to its own storage only in that space;
    ///   `false` on a device without it.
    static func needsReservedStorage(_ model: CameraModel) async -> Bool {
        await model.send(.video(.readReservedStorage))
        return model.video.reservedStorage?.isRequired ?? false
    }
}
