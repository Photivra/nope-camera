import NopeCore
import SwiftUI

/// The words of What's in This Video (issue #22; docs/design/release-1.3-ux.md, section 7).
///
/// Honesty: the claims live in `Honesty.xcstrings` and must not say more than they do there.
enum VideoDetailsText {
    /// The sheet's title.
    static var title: Text {
        Text("What's in This Video", tableName: "Honesty", bundle: .module, comment: "Title of the sheet that lists the facts read back from the video the app just saved (issue #22). Approved by the maintainer, 2026-12-23.")
    }

    /// "Video Details", the button and action that opens the sheet.
    static var details: String {
        String(localized: "Video Details", bundle: .module, comment: "Button and VoiceOver action on the last-photo thumbnail and in its viewer, for a video: shows the facts read back from the video the app just saved (issue #22).")
    }

    /// What ``details`` does.
    static var detailsHint: Text {
        Text("Shows what's in this video.", bundle: .module, comment: "VoiceOver hint of the facts block in the Last Photo viewer, named Video Details, which opens the \"What's in This Video\" sheet (issue #22).")
    }

    /// Last Photo's hint. The viewer shows the first frame; it doesn't play the video.
    static var lastVideoHint: Text {
        Text("Shows the video's first frame.", bundle: .module, comment: "VoiceOver hint of Last Photo, the small picture beside the shutter, when the last thing recorded is a video: double tap opens the Last Photo viewer, which shows the video's first frame and doesn't play it (issue #22).")
    }

    /// Where to play the video (text 78).
    static var playInPhotos: String {
        String(localized: "Play it in Photos. The app keeps no copy of the video.", table: "Honesty", bundle: .module, comment: "In the Last Photo viewer, on a video's page, beside Open in Photos (issue #22, string VT74). Photos is the system photo library app. Approved by the maintainer, 2026-12-23.")
    }

    /// Which videos have a sheet (text 77).
    static var sessionOnly: Text {
        Text("Only for videos recorded since Photivra Nope Camera opened: the app can't read your photo library, and these details aren't stored.", tableName: "Honesty", bundle: .module, comment: "Footer of What's in This Video (issue #22). The app has add-only access to the photo library. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23.")
    }

    /// What a time-lapse is made of (text 79).
    static var timeLapse: Text {
        Text("Time-lapse: single frames, each written on its own. The app merges nothing.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, for a time-lapse (issue #22). Must not claim more than the English. Approved by the maintainer, 2026-12-23.")
    }

    /// That a high frame rate isn't slowed down (text 80).
    static var recordedSpeed: Text {
        Text("The file plays at the speed it was recorded.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, for a video of 120 or 240 frames a second: it is not slowed down (issue #22). Approved by the maintainer, 2026-12-23.")
    }

    /// What is said under the picture's rows, in order: how missing frames were counted and in which file
    /// (string VT103), and that a high frame rate plays at the speed it was recorded.
    ///
    /// - Parameter recording: The recording.
    /// - Returns: The notes, or none.
    static func pictureNotes(_ recording: SavedRecording) -> [Text] {
        var notes: [Text] = []
        if VideoText.droppedFrames(recording) != nil {
            notes.append(missingFramesNote)
            if let file = recording.droppedFramesFile { notes.append(missingFramesNote(for: file)) }
        }
        if VideoFacts.playsAtRecordedSpeed(recording) { notes.append(recordedSpeed) }
        return notes
    }

    /// How missing frames were counted, and which can't be (string VT103).
    static var missingFramesNote: Text {
        Text("Counted from gaps in the file's frame times. Frames lost before the first or after the last frame can't be counted.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under Missing Frames (issue #22, string VT103): how the app counted them, and which it can't count. Approved by the maintainer, 2026-12-27.")
    }

    /// Which of two videos has the number of missing frames shown.
    ///
    /// - Parameter file: The one that misses more.
    /// - Returns: The sentence.
    static func missingFramesNote(for file: RecordingFile) -> Text {
        switch file {
        case .recording:
            Text("The count is for the video with the LUT.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under Missing Frames, when a video with the person's LUT and an unmodified one were saved and the one with the LUT misses more frames (issue #22). Approved by the maintainer, 2026-12-27.")
        case .unmodified:
            Text("The count is for the unmodified video.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under Missing Frames, when a video with the person's LUT and an unmodified one were saved and the unmodified one misses more frames (issue #22). Approved by the maintainer, 2026-12-27.")
        }
    }

    /// What stabilization did (text 81).
    ///
    /// - Parameter level: The level the camera reported while it recorded.
    static func stabilized(_ level: VideoStabilization) -> Text {
        Text("Stabilized (\(VideoText.name(of: level))): the camera cropped and warped each frame.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, for a video recorded with Stabilization on (issue #22). The placeholder is the level's name, such as Cinematic. Honesty wording: this is processing. Approved by the maintainer, 2026-12-28.")
    }

    /// What the LUT did to the file.
    static var styled: Text {
        Text("Photivra Nope Camera applied the LUT to every frame while recording. The sound wasn't changed.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under Processing, for a video with the person's LUT, their own .cube color look (issue #362). Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-24.")
    }

    /// That there is a second video, without the LUT.
    static var unmodifiedSaved: Text {
        Text("The unmodified video was saved too, as a separate video.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under Processing: Also Save Unmodified saved a second video, without the LUT (issue #362). Approved by the maintainer, 2026-12-24.")
    }

    /// What is said of the microphone (text 82).
    static var microphoneNote: Text {
        Text("Only the kind of microphone is shown here. Its name isn't written into the video.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under the sound and the kind of microphone (issue #22). Approved by the maintainer, 2026-12-23.")
    }

    /// What the timecode counts from: the time of day (text 83), zero (text 84), or the video before.
    ///
    /// - Parameters:
    ///   - timecode: The first frame's timecode. It is zero for one that counts from zero, for a recording
    ///     that started in the first frame of the day, and for the first with Record Run.
    ///   - countsRecordRun: Whether it goes on from the video before (`VideoDetails.countsRecordRun`).
    /// - Returns: The sentence.
    static func explanation(of timecode: MovieTimecode, countsRecordRun: Bool) -> Text {
        if countsRecordRun, timecode.frameNumber != 0 {
            return Text("The timecode goes on from the video before. It shows how much was recorded since Record Run was last reset, not when.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under Timecode, when it is Record Run (issue #22). Record Run is a choice of the Timecode row in the video settings; use its translation. Privacy wording: must not claim more than the English. Approved by the maintainer, 2026-12-28.")
        }
        return timecode.frameNumber == 0
            ? Text("The timecode starts at zero, so it doesn't show when you recorded.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under Timecode, when it counts from zero (issue #22). Approved by the maintainer, 2026-12-23.")
            : Text("The timecode is the time of day when the recording started.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under Timecode, when it is the time of day (issue #22). Approved by the maintainer, 2026-12-23.")
    }

    /// That the video isn't one unbroken take.
    static var paused: Text {
        Text("The recording was paused and resumed, so it is not one unbroken take.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under when the recording started and stopped, for a video that was paused and resumed while recording (issue #22). The signed file says the same in English. Honesty wording: must not claim less than the English. Approved by the maintainer, 2026-12-28.")
    }

    /// What is said under the times, in order: that the recording was paused, and what the timecode counts
    /// from.
    ///
    /// - Parameters:
    ///   - recording: The recording.
    ///   - details: The read-back.
    /// - Returns: The notes, or none.
    static func timingNotes(_ recording: SavedRecording, _ details: VideoDetails) -> [Text] {
        [
            recording.plan.wasPausedAndResumed ? paused : nil,
            details.timecode.map { explanation(of: $0, countsRecordRun: details.countsRecordRun) },
        ].compactMap(\.self)
    }

    /// Where to change what a video holds (text 85).
    static var changeDetails: Text {
        Text("To change what the next videos hold, open Details in Each File in Settings. The file of this video stays as it is.", tableName: "Honesty", bundle: .module, comment: "Footer of Details in This Video in What's in This Video (issue #22). Details in Each File is the name of the Settings page. Approved by the maintainer, 2026-12-23.")
    }

    /// What a signed video's signature shows.
    static var signatureExplanation: Text {
        Text("The signature lets anyone check that the file hasn't changed since Photivra Nope Camera saved it. It doesn't show who recorded the video or on which device.", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, under a signed video: what the Content Credentials signature shows and doesn't show (issue #22). The same claim as for a photo. Approved by the maintainer, 2026-12-23.")
    }

    /// "In the file", of a detail whose value isn't text.
    static var inTheFile: Text {
        Text("In the file", tableName: "Honesty", bundle: .module, comment: "In What's in This Video, next to a detail the video holds whose value isn't shown, such as the lens correction data (issue #22). Approved by the maintainer, 2026-12-23.")
    }

    /// The title of a row.
    ///
    /// - Parameter kind: What the row says.
    /// - Returns: The title.
    static func title(of kind: VideoFact.Kind) -> Text {
        switch kind {
        case .length: Text("Video length", bundle: .module, comment: "Row in What's in This Video: how long the video plays (issue #22).")
        case .resolution: Text(SettingsText.videoResolution)
        case .frameRate: Text(SettingsText.videoFrameRate)
        case .droppedFrames: Text("Missing Frames", tableName: "Honesty", bundle: .module, comment: "Row in What's in This Video, shown only when the times in the video's file show that frames are missing (issue #22, string VT102). Its value is how many. Approved by the maintainer, 2026-12-27.")
        case .curve: Text("Color Curve", bundle: .module, comment: "Row in What's in This Video: the curve the colors are recorded with, such as Apple Log (issue #22).")
        case .style: FilesSection.styleTitle
        case .soundFormat: Text("Sound Format", bundle: .module, comment: "Row in What's in This Video: how the sound in the file is stored, such as Linear PCM or AAC (issue #22).")
        case .channels: SoundText.channels
        case .sampleRate: Text("Sample Rate", bundle: .module, comment: "Row in What's in This Video: the samples in a second of the sound, such as 48 kHz (issue #22).")
        case .microphone: Text(SettingsText.videoMicrophone)
        case .inputGain: SoundText.inputGain
        case .lens: Text("Photo details: Lens", bundle: .module, comment: "Row in the photo details: the lens the photo was taken with.")
        case .camera: Text("Photo details: Camera", bundle: .module, comment: "Row in the photo details: the camera's maker and model, as written in the file.")
        case .size: Text("Video file size", bundle: .module, comment: "Row in What's in This Video: the file's size, such as 1.2 GB (issue #22).")
        case .savedTo: Text("Saved To", bundle: .module, comment: "Row in What's in This Video: where the video was saved, Photos or an external drive's name (issue #22).")
        case .fileName: Text("File Name", bundle: .module, comment: "Row in What's in This Video, for a video on an external drive: the file's name there (issue #251).")
        case .started: Text("Recording started", bundle: .module, comment: "Row in What's in This Video: the time the recording started (issue #22).")
        case .stopped: Text("Recording stopped", bundle: .module, comment: "Row in What's in This Video: the time the recording stopped (issue #22). Not the title of a banner.")
        case .timecode: Text(VideoTimecodeText.timecode)
        }
    }

    /// The name of a group of Every Tag.
    ///
    /// - Parameter place: Where its entries are.
    /// - Returns: The name.
    @MainActor static func name(of place: VideoDetails.Entry.Place) -> Text {
        switch place {
        case .metadata: Text("Video tags: Metadata", bundle: .module, comment: "Group on the Every Tag page of What's in This Video: the metadata items, such as the date and the camera (issue #22).")
        case .tracks: Text("Video tags: Tracks", bundle: .module, comment: "Group on the Every Tag page of What's in This Video: the file's tracks, picture, sound and timecode, and how each is coded (issue #22). Not music tracks.")
        case .fileStructure: EveryTagPage.name(of: .fileStructure)
        case .contentCredentials: EveryTagPage.name(of: .contentCredentials)
        }
    }
}

/// "What's in This Video": the facts read back from a recording the app just saved (issue #22;
/// docs/design/release-1.3-ux.md, section 7), in the photo sheet's look and groups.
///
/// Privacy (AGENTS.md, "Photos never linger"; docs/PRIVACY.md, "Last photo and its details"): the
/// facts are in memory only. A location is hidden until the person asks, and is hidden again when
/// the sheet closes or the app leaves the foreground.
struct VideoDetailsSheet: View {
    /// The video's record.
    let photo: SavedPhoto

    /// The recording.
    let recording: SavedRecording

    /// The lens it was recorded with, or `nil`.
    let lens: Lens?

    /// Opens Photos, or `nil` where the app can't or the video isn't there.
    let openPhoto: (() -> Void)?

    /// Whether the hidden values are shown.
    @State private var isRevealed = false

    /// Whether the scene is in front.
    @Environment(\.sceneActivity) private var sceneActivity

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Whether Photos could be opened (issue #148).
    @Environment(\.photosOpenStatus) private var photosOpenStatus

    /// Creates the sheet.
    ///
    /// - Parameters:
    ///   - photo: The video's record.
    ///   - recording: The recording.
    ///   - lens: The lens it was recorded with, or `nil`.
    ///   - openPhoto: Opens Photos, or `nil`. Left out for a video on a drive.
    init(photo: SavedPhoto, recording: SavedRecording, lens: Lens?, openPhoto: (() -> Void)?) {
        self.photo = photo
        self.recording = recording
        self.lens = lens
        self.openPhoto = recording.place.drive == nil ? openPhoto : nil
    }

    /// The sheet.
    var body: some View {
        NavigationStack {
            NopeList {
                VideoSummarySection(photo: photo, recording: recording, lens: lens)
                VideoDetailsSections(photo: photo, recording: recording, isRevealed: $isRevealed)
                if let openPhoto {
                    Section {
                        if photosOpenStatus?.showsMessageInPhotoDetails == true {
                            PhotoDetailsPhotosNotOpenedLine()
                        }
                        Button(action: openPhoto) {
                            Label {
                                PhotoViewerText.openInPhotos
                            } icon: {
                                Image(systemName: "photo.on.rectangle")
                            }
                        }
                        .accessibilityIdentifier("VideoDetails.openInPhotos")
                    } footer: {
                        Text(verbatim: VideoDetailsText.playInPhotos)
                    }
                }
            }
            .sheetTitle(VideoDetailsText.title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    DoneButton { dismiss() }
                }
            }
            .sheetHelpButton("sheet.videoDetails")
        }
        // Privacy: no value in the app switcher's snapshot while the scene isn't active (issue #136).
        .privacyCover(.photoDetails, isNightMode: isNightMode)
        .onChange(of: sceneActivity) { if sceneActivity == .background { isRevealed = false } }
        .onDisappear { isRevealed = false }
        .accessibilityIdentifier("VideoDetails")
    }
}

/// The top of the sheet: the format, the lens and the time, the length and the size, and whether the
/// video is signed.
struct VideoSummarySection: View {
    /// The video's record.
    let photo: SavedPhoto

    /// The recording.
    let recording: SavedRecording

    /// The lens it was recorded with, or `nil`.
    let lens: Lens?

    /// The width of the symbols' column, in points, at the default text size.
    @ScaledMetric(relativeTo: .body) private var symbolColumn: CGFloat = 28

    /// Creates the group.
    ///
    /// - Parameters:
    ///   - photo: The video's record.
    ///   - recording: The recording.
    ///   - lens: The lens it was recorded with, or `nil`.
    init(photo: SavedPhoto, recording: SavedRecording, lens: Lens?) {
        self.photo = photo
        self.recording = recording
        self.lens = lens
    }

    /// The group.
    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                Text(verbatim: VideoText.name(of: recording.plan.format))
                    .font(.title3.weight(.semibold))
                Group {
                    if let caption = PhotoSummaryCard.caption(lens: lens, takenAt: photo.videoDetails?.startedAt) {
                        Text(verbatim: caption)
                    }
                    if let timeLapse = recording.plan.timeLapse {
                        Text(verbatim: VideoText.name(of: timeLapse))
                    }
                    if photo.videoDetails?.sound == nil { SoundText.noSound }
                }
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(CameraStyle.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("VideoDetails.summary")
            VideoFactRow(
                VideoFact(
                    .length, VideoFacts.length(recording.duration),
                    spokenValue: RecordingClockTime.spoken(VideoFacts.duration(recording.duration))))
            PhotoSummaryCard.RowView(row: PhotoSummaryCard.signatureRow(photo.signature), symbolColumn: symbolColumn)
        }
    }
}

/// The sheet's groups under the summary.
struct VideoDetailsSections: View {
    /// The video's record.
    let photo: SavedPhoto

    /// The recording.
    let recording: SavedRecording

    /// Whether the hidden values are shown.
    @Binding var isRevealed: Bool

    /// Creates the groups.
    ///
    /// - Parameters:
    ///   - photo: The video's record.
    ///   - recording: The recording.
    ///   - isRevealed: Whether the hidden values are shown.
    init(photo: SavedPhoto, recording: SavedRecording, isRevealed: Binding<Bool>) {
        self.photo = photo
        self.recording = recording
        _isRevealed = isRevealed
    }

    /// The groups, in the design's order.
    var body: some View {
        picture
        if let details = photo.videoDetails {
            sound(details)
            group(VideoFacts.lensAndCamera(details)) {
                Text("Lens and Camera", bundle: .module, comment: "Heading in the photo details: the lens and camera names.")
            }
        }
        group(VideoFacts.file(recording)) {
            Text("Video details: File", bundle: .module, comment: "Heading in What's in This Video: the video's file, its size and where it was saved (issue #22).")
        }
        processing
        if let details = photo.videoDetails {
            VideoItemsSection(details: details, isRevealed: $isRevealed)
        }
        credentials
        if let details = photo.videoDetails {
            EveryVideoTagSection(details: details, isRevealed: $isRevealed)
            timing(details)
        }
    }

    /// The size, the rate and the curve.
    private var picture: some View {
        Section {
            ForEach(VideoFacts.picture(recording)) { VideoFactRow($0) }
        } header: {
            Text("Video details: Picture", bundle: .module, comment: "Heading in What's in This Video: the size, the frame rate and the colors of the picture (issue #22).")
        } footer: {
            let notes = VideoDetailsText.pictureNotes(recording)
            if !notes.isEmpty {
                VStack(alignment: .leading, spacing: NopeSpace.xs) {
                    ForEach(notes.indices, id: \.self) { notes[$0] }
                }
            }
        }
    }

    /// The sound and the microphone, or that there is none.
    ///
    /// - Parameter details: The read-back.
    private func sound(_ details: VideoDetails) -> some View {
        Section {
            if details.sound == nil { SoundText.noSound }
            ForEach(VideoFacts.sound(details)) { VideoFactRow($0) }
        } header: {
            Text(SettingsText.videoSound)
        } footer: {
            if details.sound != nil, details.microphone != nil { VideoDetailsText.microphoneNote }
        }
    }

    /// A group of rows, or nothing without rows.
    ///
    /// - Parameters:
    ///   - facts: The rows.
    ///   - header: The heading.
    @ViewBuilder private func group(_ facts: [VideoFact], @ViewBuilder header: () -> Text) -> some View {
        if !facts.isEmpty {
            Section {
                ForEach(facts) { VideoFactRow($0) }
            } header: {
                header()
            }
        }
    }

    /// What was done to the picture, and by whom: the words of the Honesty screen.
    @ViewBuilder private var processing: some View {
        let plan = recording.plan
        Section {
            HonestyVideoText.text(of: HonestyVideoRow(plan.format))
            if plan.stabilizes { VideoDetailsText.stabilized(plan.stabilization) }
            if plan.timeLapse != nil { VideoDetailsText.timeLapse }
            if case .applied = recording.style { VideoDetailsText.styled }
            if let reason = VideoText.notStyled(recording.style) { Text(verbatim: reason) }
            if case .saved = recording.unmodified { VideoDetailsText.unmodifiedSaved }
            if recording.unmodified == .failed { Text(verbatim: VideoText.unmodifiedNotSaved) }
        } header: {
            Text("Processing", bundle: .module, comment: "Heading in the photo details: what processing each file went through.")
        }
    }

    /// Whether the video is signed, and what that shows.
    private var credentials: some View {
        Section {
            VStack(alignment: .leading, spacing: NopeSpace.s) {
                SymbolLine(
                    text: Text(verbatim: PhotoSummaryCard.signatureRow(photo.signature).title),
                    symbol: PhotoDetailsSections.signatureSymbol(photo.signature),
                    style: PhotoDetailsSections.signatureStyle(photo.signature), isWarning: recording.signature.isMissing)
                Group {
                    if let reason = VideoText.notSigned(recording.signature) {
                        Text(verbatim: reason)
                    } else if recording.signature == .signed {
                        VideoDetailsText.signatureExplanation
                    } else if let reason = PhotoSummaryCard.signatureRow(photo.signature).detail {
                        Text(verbatim: reason)
                    }
                }
                .font(.footnote)
                .foregroundStyle(CameraStyle.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            EveryTagPage.name(of: .contentCredentials)
        }
    }

    /// When it was recorded, and the timecode; then which videos have a sheet.
    ///
    /// - Parameter details: The read-back.
    private func timing(_ details: VideoDetails) -> some View {
        Section {
            ForEach(VideoFacts.timing(recording, details)) { VideoFactRow($0) }
        } header: {
            Text("Video details: Timing", bundle: .module, comment: "Heading in What's in This Video: when the recording started and stopped, and its timecode (issue #22).")
        } footer: {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                let notes = VideoDetailsText.timingNotes(recording, details)
                ForEach(notes.indices, id: \.self) { notes[$0] }
                VideoDetailsText.sessionOnly
            }
        }
    }
}

/// One row: its title and its value.
struct VideoFactRow: View {
    /// The row.
    let fact: VideoFact

    /// Creates the row.
    ///
    /// - Parameter fact: The row.
    init(_ fact: VideoFact) {
        self.fact = fact
    }

    /// The row.
    var body: some View {
        DetailRow(title: VideoDetailsText.title(of: fact.id), value: Text(verbatim: fact.value))
            .modifier(SpokenFact(fact: fact))
            .accessibilityIdentifier("VideoDetails.\(fact.id.rawValue)")
    }

    /// Reads a value of digits in words.
    private struct SpokenFact: ViewModifier {
        /// The row.
        let fact: VideoFact

        /// The row with its spoken value.
        ///
        /// - Parameter content: The row.
        func body(content: Content) -> some View {
            if let spoken = fact.spokenValue {
                content
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(VideoDetailsText.title(of: fact.id))
                    .accessibilityValue(Text(verbatim: spoken))
            } else {
                content
            }
        }
    }
}

/// Details in This Video: every optional detail, with its value or why the file doesn't hold it. The
/// location is hidden until Show Value.
struct VideoItemsSection: View {
    /// The read-back.
    let details: VideoDetails

    /// Whether the location is shown.
    @Binding var isRevealed: Bool

    /// Creates the group.
    ///
    /// - Parameters:
    ///   - details: The read-back.
    ///   - isRevealed: Whether the location is shown.
    init(details: VideoDetails, isRevealed: Binding<Bool>) {
        self.details = details
        _isRevealed = isRevealed
    }

    /// The group.
    var body: some View {
        Section {
            ForEach(details.items, id: \.item) { receipt in
                let title = Text(PrivacySettingsView.title(of: receipt.item))
                if receipt.item == .location, receipt.state == .written {
                    HiddenValueRow(title: title, value: Self.value(of: receipt), note: nil, isHidden: !isRevealed, showLocation: true) {
                        isRevealed = true
                    }
                } else {
                    DetailRow(title: title, value: Self.value(of: receipt))
                }
            }
        } header: {
            Text("Details in This Video", tableName: "Honesty", bundle: .module, comment: "Heading in What's in This Video: which optional details the video holds and which it doesn't (issue #22). The photo sheet's Details in This Photo, for a video. Approved by the maintainer, 2026-12-23.")
        } footer: {
            VideoDetailsText.changeDetails
        }
    }

    /// A detail's value, or why the file doesn't hold it.
    ///
    /// - Parameter receipt: What happened to the detail.
    /// - Returns: The words.
    static func value(of receipt: PhotoDetails.ItemReceipt) -> Text {
        guard receipt.state == .written else { return PhotoDetailsSections.reason(receipt.state) }
        return receipt.value.map(MetadataItemsSection.text(of:)) ?? VideoDetailsText.inTheFile
    }
}

/// The way to Every Tag of the video.
struct EveryVideoTagSection: View {
    /// The read-back.
    let details: VideoDetails

    /// Whether the hidden values are shown.
    @Binding var isRevealed: Bool

    /// Closes the whole sheet.
    @Environment(\.closeSheet) private var closeSheet

    /// Creates the group.
    ///
    /// - Parameters:
    ///   - details: The read-back.
    ///   - isRevealed: Whether the hidden values are shown.
    init(details: VideoDetails, isRevealed: Binding<Bool>) {
        self.details = details
        _isRevealed = isRevealed
    }

    /// The group.
    var body: some View {
        Section {
            NavigationLink {
                EveryVideoTagPage(details: details, isRevealed: $isRevealed)
                    .nightBarBack()
                    .environment(\.closeSheet, closeSheet)
            } label: {
                CountLabel(title: EveryVideoTagPage.title, count: details.entries.count)
            }
            .accessibilityIdentifier("VideoDetails.everyTag")
        }
    }
}

/// Everything the video holds, as the app read it back: the metadata, the tracks, the file's parts
/// and the signature, with a search.
struct EveryVideoTagPage: View {
    /// The read-back.
    let details: VideoDetails

    /// Whether the hidden values are shown.
    @Binding var isRevealed: Bool

    /// The search.
    @State private var query = ""

    /// Whether night mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Closes the whole sheet.
    @Environment(\.closeSheet) private var closeSheet

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - details: The read-back.
    ///   - isRevealed: Whether the hidden values are shown.
    init(details: VideoDetails, isRevealed: Binding<Bool>) {
        self.details = details
        _isRevealed = isRevealed
    }

    /// "Every Tag".
    static var title: Text {
        Text("Every Tag", bundle: .module, comment: "Heading in the photo details: every metadata tag, block and property of each saved file.")
    }

    /// The page.
    var body: some View {
        let found = VideoFacts.matching(details.entries, query: query, revealed: isRevealed)
        NopeList {
            let unrecognized = UnrecognizedEntryText.names(of: details.entries.map { ($0.name, $0.control) })
            if !unrecognized.isEmpty {
                Section { UnrecognizedEntriesLine(names: unrecognized) }
            }
            ForEach(VideoDetails.Entry.Place.allCases, id: \.self) { place in
                let entries = found.filter { $0.place == place }
                if !entries.isEmpty {
                    Section {
                        if !isRevealed, entries.contains(where: \.hidesValue) {
                            Button { isRevealed = true } label: {
                                Text("Show Hidden Values", bundle: .module, comment: "Button at the top of a group on the Every Tag page of the photo details: shows the group's identifying values, such as the location, until the sheet closes.")
                            }
                            .frame(minHeight: NopeSize.minTarget)
                        }
                        ForEach(entries) { VideoTagRow(entry: $0, isHidden: !isRevealed && $0.hidesValue) }
                    } header: {
                        VideoDetailsText.name(of: place)
                    }
                }
            }
            Section { NotReadLine() }
        }
        .nightSearchable(text: $query, accessibilityName: NightSearchable.prompt)
        .navigationTitle(Self.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { HelpToolbarItem(screen: HelpScreen.everyVideoTag.rawValue, isNightMode: isNightMode, closeSheet: closeSheet) }
    }
}

/// One entry: its name in the file, its value, and what controls it.
struct VideoTagRow: View {
    /// The entry.
    let entry: VideoDetails.Entry

    /// Whether its value is hidden.
    let isHidden: Bool

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - entry: The entry.
    ///   - isHidden: Whether its value is hidden.
    init(entry: VideoDetails.Entry, isHidden: Bool) {
        self.entry = entry
        self.isHidden = isHidden
    }

    /// The row.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            // The file's own names aren't translated.
            Text(verbatim: entry.name)
                .font(.body.monospaced())
            Group {
                if isHidden {
                    PhotoDetailsText.hidden
                } else if let value = entry.value {
                    Text(verbatim: value)
                }
                TagRow.control(entry.control)
                    .font(.footnote)
            }
            .foregroundStyle(CameraStyle.secondaryText)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
