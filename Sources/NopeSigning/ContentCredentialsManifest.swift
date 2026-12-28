import Foundation
import NopeCore

/// The manifest the app writes for one file, as the JSON manifest definition the C2PA library takes.
///
/// It says only what the app knows to be true (AGENTS.md, "Honesty"; issue #1, "Signing"):
/// - one `c2pa.created` action, with an IPTC digital source type (``DigitalSourceType``):
///   `digitalCapture` for a single-frame capture, `computationalCapture` for a processed photo
///   whose capture let the camera merge several frames; and a plain description of what happened
///   to the file, which for a DNG that holds a picture style as develop settings also says that,
///   and names the style in the action's parameters only when the person's switch allows
///   (issue #362);
/// - for a copy with a picture style the person chose, a `c2pa.color_adjustments` action after
///   it, which names the style only when the person's switch allows (plan decisions PS8 and PS9);
/// - who generated the claim: ``ClaimGenerator`` (the app's name and version).
///
/// Privacy rule: no time (`when`), creator, location, device, title, thumbnail or ingredient is
/// written, and the instance ID is a random UUID made for this file alone
/// (docs/PRIVACY.md, "Content Credentials").
struct ContentCredentialsManifest: Encodable, Equatable {
    /// The IPTC digital source type for a photo captured from real life by a digital camera
    /// (``DigitalSourceType/digitalCapture``).
    static let digitalCapture = DigitalSourceType.digitalCapture.uri

    /// The `c2pa.actions.v2` assertion label (C2PA 2.2, §18.15).
    static let actionsLabel = "c2pa.actions.v2"

    /// The `c2pa.created` action (C2PA 2.2, §18.15.4.1).
    static let createdAction = "c2pa.created"

    /// The `c2pa.color_adjustments` action, for changes to a picture's color and tone (C2PA 2.2,
    /// the standard actions list; https://opensource.contentauthenticity.org/docs/manifest/assertions-actions).
    static let colorAdjustmentsAction = "c2pa.color_adjustments"

    /// The claim generator, in the library's `claim_generator_info` form.
    struct GeneratorInfo: Encodable, Equatable {
        /// The generator's name.
        let name: String
        /// The generator's version.
        let version: String

        /// Creates the generator information.
        ///
        /// - Parameters:
        ///   - name: The generator's name.
        ///   - version: The generator's version.
        init(name: String, version: String) {
            self.name = name
            self.version = version
        }
    }

    /// One action in the actions assertion.
    struct Action: Encodable, Equatable {
        /// The action's label, such as `c2pa.created`.
        let action: String
        /// The IPTC digital source type URI, for the `c2pa.created` action only; `nil` leaves the
        /// field out.
        let digitalSourceType: String?
        /// The plain-English description of what happened to the file.
        let description: String
        /// The action's parameters (C2PA 2.1, "Actions": a map whose keys vary by action), or
        /// `nil` to leave the field out.
        let parameters: Parameters?

        /// Creates an action.
        ///
        /// - Parameters:
        ///   - action: The action's label.
        ///   - digitalSourceType: The IPTC digital source type URI, or `nil`.
        ///   - description: What happened to the file.
        ///   - parameters: The action's parameters, or `nil`.
        init(action: String, digitalSourceType: String?, description: String, parameters: Parameters? = nil) {
            self.action = action
            self.digitalSourceType = digitalSourceType
            self.description = description
            self.parameters = parameters
        }
    }

    /// An action's parameters.
    struct Parameters: Encodable, Equatable {
        /// The picture style's name, as the person's switch put it in the file (PS8).
        let name: String

        /// Creates the parameters.
        ///
        /// - Parameter name: The picture style's name.
        init(name: String) {
            self.name = name
        }
    }

    /// The actions assertion's data.
    struct Actions: Encodable, Equatable {
        /// The actions, in order.
        let actions: [Action]

        /// Creates the assertion's data.
        ///
        /// - Parameter actions: The actions, in order.
        init(actions: [Action]) {
            self.actions = actions
        }
    }

    /// One assertion in the manifest definition.
    struct Assertion: Encodable, Equatable {
        /// The assertion label.
        let label: String
        /// The assertion's data.
        let data: Actions

        /// Creates an assertion.
        ///
        /// - Parameters:
        ///   - label: The assertion label.
        ///   - data: The assertion's data.
        init(label: String, data: Actions) {
            self.label = label
            self.data = data
        }
    }

    /// The claim version: 2, the current version (C2PA 2.2, §10.2).
    let claimVersion = 2

    /// The file's media type.
    let format: String

    /// A random instance ID for this file alone, `xmp:iid:` followed by a UUID.
    let instanceID: String

    /// The app's name and version.
    let claimGeneratorInfo: [GeneratorInfo]

    /// The single actions assertion.
    let assertions: [Assertion]

    /// The JSON keys the C2PA library's manifest definition uses.
    enum CodingKeys: String, CodingKey {
        /// `claim_version`.
        case claimVersion = "claim_version"
        /// `format`.
        case format
        /// `instance_id`.
        case instanceID = "instance_id"
        /// `claim_generator_info`.
        case claimGeneratorInfo = "claim_generator_info"
        /// `assertions`.
        case assertions
    }

    /// Creates the manifest for one file.
    ///
    /// - Parameters:
    ///   - file: What the file is.
    ///   - sourceType: The IPTC digital source type, from what the capture did
    ///     (``DigitalSourceType``).
    ///   - generator: The app's name and version.
    ///   - instanceID: A UUID made for this file alone.
    ///   - pictureStyle: The picture style applied to the copy, or `nil` for none (the default).
    ///   - storesPictureStyle: Whether the DNG holds a picture style as develop settings
    ///     (`PhotoFile.storesPictureStyle`). Defaults to `false`.
    ///   - storedPictureStyleName: That style's name, when the person's switch puts it in the file
    ///     (`PhotoFile.storedPictureStyleName`). Defaults to `nil`, no name.
    init(
        file: SignableFile, sourceType: DigitalSourceType, generator: ClaimGenerator, instanceID: UUID,
        pictureStyle: AppliedPictureStyle? = nil, storesPictureStyle: Bool = false,
        storedPictureStyleName: String? = nil
    ) {
        self.format = file.mediaType
        self.instanceID = "xmp:iid:\(instanceID.uuidString.lowercased())"
        self.claimGeneratorInfo = [GeneratorInfo(name: generator.name, version: generator.version)]
        var actions = [
            Action(
                action: Self.createdAction, digitalSourceType: sourceType.uri,
                description: Self.description(
                    of: file, by: generator.name, storesPictureStyle: storesPictureStyle),
                parameters: storedPictureStyleName.map(Parameters.init(name:)))
        ]
        if let pictureStyle {
            actions.append(Self.adjustment(pictureStyle, Self.pictureStyleDescription))
        }
        self.assertions = [Assertion(label: Self.actionsLabel, data: Actions(actions: actions))]
    }

    /// The action of a picture style applied to a copy or a recording.
    ///
    /// - Parameters:
    ///   - style: The style.
    ///   - description: The sentence that says how it was applied.
    /// - Returns: The color adjustment, with the style's name only when it is given.
    private static func adjustment(_ style: AppliedPictureStyle, _ description: String) -> Action {
        Action(
            action: colorAdjustmentsAction, digitalSourceType: nil, description: description,
            parameters: style.name.map(Parameters.init(name:)))
    }

    /// The description of a picture style's color adjustment (plan decision PS9). Like the
    /// other sentences it isn't localized. It is the same for every style: when the person's
    /// switch puts the style's name in the file (PS8), the name goes in the action's `name`
    /// parameter, never in the sentence, so text from an imported file can't add wording to a
    /// signed sentence.
    static let pictureStyleDescription = "A LUT the person chose was applied to this copy."

    /// The same for a recording, which is no copy: the camera recorded it through the style. Approved
    /// by the maintainer, 2026-12-24.
    static let recordingStyleDescription = "A LUT the person chose was applied to the video while it was recorded."

    /// The sentence that follows a DNG's description when the file holds a picture style as develop
    /// settings (issue #362). The maintainer approved its wording on 2026-12-24. It isn't a
    /// `c2pa.color_adjustments` action, because the RAW data isn't adjusted, and like
    /// ``pictureStyleDescription`` it never holds the style's name: with the person's switch on
    /// (PS8) the name goes in the action's `name` parameter, as a copy's does (the maintainer's
    /// decision of 2026-12-23).
    static let storedPictureStyleDescription =
        "The file also holds a LUT the person chose, as settings a RAW editor can apply. "
        + "The RAW data is unchanged."

    /// The description of what happened to a file, in the manifest's own words.
    ///
    /// The manifest is part of the file, not the interface, so this English text isn't localized.
    /// It claims no more than the app does: "as little processing as the device allows", never "no
    /// processing". It says "device", not "phone", because an iPad writes the same text, and a
    /// signed file can't be corrected later.
    ///
    /// The sentences are facts about what the library did, so their wording stays here; only the
    /// app's name is a value (docs/plans/1.2.0-developer-base.md, section 5.2). The package
    /// chooses among the four from the file, and no app supplies its own (decision 211, question
    /// 9). The fourth is for a processed photo an app chose on a lens that can save RAW
    /// (`CapturePreference.processedAlways`): the third's "because this lens can't save RAW"
    /// would then be false. Its wording was approved by the maintainer on 2026-12-19.
    ///
    /// - Parameters:
    ///   - file: What the file is.
    ///   - app: The app's name, the claim generator's ``ClaimGenerator/name``.
    ///   - storesPictureStyle: Whether the DNG holds a picture style as develop settings, which adds
    ///     ``storedPictureStyleDescription``. Ignored for a HEIF or JPEG. Defaults to `false`.
    /// - Returns: One plain sentence, and for such a DNG the two that follow it.
    static func description(of file: SignableFile, by app: String, storesPictureStyle: Bool = false) -> String {
        switch file {
        case .singleFrameRAW:
            "Captured by \(app) as a single frame of RAW sensor data, with as little processing as the "
                + "device allows." + (storesPictureStyle ? " " + storedPictureStyleDescription : "")
        case .developedHEIF, .developedJPEG:
            "Developed by \(app) on the device from a single frame of RAW sensor data."
        case .deviceProcessedHEIF, .deviceProcessedJPEG:
            "Captured by \(app) and processed by the device's camera, because this lens can't save RAW."
        case .chosenProcessedHEIF, .chosenProcessedJPEG:
            "Captured by \(app) and processed by the device's camera."
        case .addedFormatRAW, .addedFormatHEIF, .addedFormatJPEG:
            addedFormatDescription(by: app)
        case .developedFromAddedHEIF, .developedFromAddedJPEG:
            developedFromAddedFormatDescription(by: app)
        }
    }

    /// The description of the captured file of a format the app added (`AddedPhotoFormat`). The
    /// package has no code for such a format, so the sentence says only what the package knows: the
    /// app captured it, in a format of its own, and the camera may have processed it. It never says
    /// "single frame" or "RAW sensor data". Whether frames may have been merged is in the action's
    /// digital source type (``DigitalSourceType``).
    ///
    /// Its wording was approved by the maintainer on 2026-12-27.
    ///
    /// - Parameter app: The app's name.
    /// - Returns: One plain sentence.
    static func addedFormatDescription(by app: String) -> String {
        "Captured by \(app) in a format the app added, which the device's camera may have processed."
    }

    /// The description of a copy the package developed from the DNG of a format the app added.
    ///
    /// Its wording was approved by the maintainer on 2026-12-27.
    ///
    /// - Parameter app: The app's name.
    /// - Returns: One plain sentence.
    static func developedFromAddedFormatDescription(by app: String) -> String {
        "Developed by \(app) on the device from a photo in a format the app added, which the device's "
            + "camera may have processed."
    }

    /// The media type of a recording, a QuickTime movie: the C2PA library then keeps the manifest in
    /// a top-level `uuid` box, as in a HEIF (C2PA 2.2, appendix A.5).
    static let recordingMediaType = "video/quicktime"

    /// Creates the manifest for one recording.
    ///
    /// - Parameters:
    ///   - plan: What was recorded.
    ///   - generator: The app's name and version.
    ///   - instanceID: A UUID made for this file alone.
    ///   - pictureStyle: The picture style applied to the recording, or `nil` for none (the default).
    init(
        recording plan: VideoPlan, generator: ClaimGenerator, instanceID: UUID, pictureStyle: AppliedPictureStyle? = nil
    ) {
        format = Self.recordingMediaType
        self.instanceID = "xmp:iid:\(instanceID.uuidString.lowercased())"
        claimGeneratorInfo = [GeneratorInfo(name: generator.name, version: generator.version)]
        let created = Action(
            action: Self.createdAction, digitalSourceType: DigitalSourceType(plan.format).uri,
            description: Self.description(of: plan, by: generator.name))
        let actions = [created] + (pictureStyle.map { [Self.adjustment($0, Self.recordingStyleDescription)] } ?? [])
        assertions = [Assertion(label: Self.actionsLabel, data: Actions(actions: actions))]
    }

    /// The description of a recording: its format, what the device's camera did to the picture in
    /// that format (the Honesty rows VT11 to VT14 of docs/design/release-1.3.md), stabilization
    /// when it was on (docs/plans/1.3.0.md, 3.1), how a time-lapse was made, and that the recording was
    /// paused and resumed.
    ///
    /// As the description of a photo, it isn't localized and claims no more than is true.
    ///
    /// - Parameters:
    ///   - plan: What was recorded.
    ///   - app: The app's name.
    /// - Returns: One to four plain sentences.
    static func description(of plan: VideoPlan, by app: String) -> String {
        let codec = codecName(plan.format.codec)
        let recorded =
            switch plan.format.picture {
            case .raw:
                "Recorded by \(app) in \(codec): the sensor's data, one frame at a time, with as little "
                    + "processing as the device allows."
            case .appleLog2: logDescription("Apple Log 2", codec: codec, by: app)
            case .appleLog: logDescription("Apple Log", codec: codec, by: app)
            case .standard:
                "Recorded by \(app) in \(codec) and processed by the device's camera: noise reduction, sharpening "
                    + "and tone."
            }
        return recorded + stabilizationDescription(plan.stabilization) + (plan.timeLapse.map(timeLapseDescription) ?? "")
            + (plan.wasPausedAndResumed ? " " + pausedDescription : "")
    }

    /// The sentence that says a recording was paused and went on in the same file. Approved by the
    /// maintainer, 2026-12-28.
    static let pausedDescription = "The recording was paused and resumed, so it is not one unbroken take."

    /// The sentence that says the picture was steadied, with the level under Apple's name.
    ///
    /// - Parameter level: The level.
    /// - Returns: One plain sentence after a space, or nothing for none.
    private static func stabilizationDescription(_ level: VideoStabilization) -> String {
        let name: String? =
            switch level {
            case .off: nil
            case .standard: "Standard"
            case .cinematic: "Cinematic"
            case .cinematicExtended: "Cinematic Extended"
            case .cinematicExtendedEnhanced: "Cinematic Extended Enhanced"
            }
        return name.map { " Stabilization was on (\($0)): the camera cropped and warped each frame." } ?? ""
    }

    /// The sentence that says a recording is a time-lapse, so its speed isn't taken for the
    /// scene's.
    ///
    /// - Parameter timeLapse: The time-lapse.
    /// - Returns: One plain sentence after a space.
    private static func timeLapseDescription(_ timeLapse: TimeLapse) -> String {
        let spacing = timeLapse.interval.map { "one frame every \($0.formatted(.number.locale(Locale(identifier: "en_US_POSIX")))) s" }
        return " A time-lapse: \(spacing ?? "single frames, spaced by the app"), played at \(timeLapse.playbackRate) frames per second."
    }

    /// A codec under Apple's name for it, or HEVC. Awaiting the maintainer's approval of the ProRes
    /// names in the sentences (2026-12-28): before, every ProRes 422 recording was ProRes 422 HQ and the
    /// sentence said "ProRes".
    ///
    /// - Parameter codec: The codec.
    /// - Returns: The name, not localized.
    static func codecName(_ codec: VideoFormat.Codec) -> String {
        switch codec {
        case .proResRAWHQ: "ProRes RAW HQ"
        case .proResRAW: "ProRes RAW"
        case .proRes422HQ: "ProRes 422 HQ"
        case .proRes422: "ProRes 422"
        case .proRes422LT: "ProRes 422 LT"
        case .proRes422Proxy: "ProRes 422 Proxy"
        case .hevc: "HEVC"
        }
    }

    /// The description of a Log recording.
    ///
    /// - Parameters:
    ///   - curve: The curve's name.
    ///   - codec: The codec's name.
    ///   - app: The app's name.
    /// - Returns: Two plain sentences.
    private static func logDescription(_ curve: String, codec: String, by app: String) -> String {
        "Recorded by \(app) in \(curve), \(codec). The device's camera reduced noise and developed each frame."
    }

    /// The manifest as JSON, for `Builder(context:manifestJSON:)`.
    ///
    /// - Returns: The JSON text, with sorted keys.
    func json() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        // Encoding these plain strings and integers can't fail.
        let data = try! encoder.encode(self)
        return String(decoding: data, as: UTF8.self)
    }
}
