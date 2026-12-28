import Foundation
import NopeCore

// The facts What's in This Video and the Last Photo viewer show about a recording (issue #22;
// docs/design/release-1.3-ux.md, section 7). Which rows a video has, and their values, are plain
// data, so a unit test reads them. App logic under the coverage gate (App/NopeUI/Logic/).
//
// Honesty: a value comes from the saved recording or its read-back. A fact neither has, such as the
// bits of a sample, has no row.

/// One row of What's in This Video: what it says, and its value.
struct VideoFact: Equatable, Identifiable {
    /// What a row says. The interface has the words.
    enum Kind: String, CaseIterable {
        /// How long the video plays.
        case length
        /// Its size's name and pixels.
        case resolution
        /// The frames in a second it plays at.
        case frameRate
        /// The frames missing from it.
        case droppedFrames
        /// The Log curve.
        case curve
        /// The LUT in the picture.
        case style
        /// How the sound is stored.
        case soundFormat
        /// The sound's channels.
        case channels
        /// The sound's samples in a second.
        case sampleRate
        /// The kind of microphone.
        case microphone
        /// The microphone's gain.
        case inputGain
        /// The lens's name as the file holds it.
        case lens
        /// The device's name as the file holds it.
        case camera
        /// The file's size.
        case size
        /// Where the file is.
        case savedTo
        /// The file's name on a drive.
        case fileName
        /// When the recording started.
        case started
        /// When it stopped.
        case stopped
        /// The first frame's timecode.
        case timecode
    }

    /// What the row says.
    let id: Kind

    /// Its value.
    let value: String

    /// What VoiceOver reads for the value, where digits alone would be unclear.
    let spokenValue: String?

    /// Creates a row.
    ///
    /// - Parameters:
    ///   - id: What the row says.
    ///   - value: Its value.
    ///   - spokenValue: What VoiceOver reads for the value, or `nil` for the value itself.
    init(_ id: Kind, _ value: String, spokenValue: String? = nil) {
        self.id = id
        self.value = value
        self.spokenValue = spokenValue
    }
}

/// Works out the rows of What's in This Video.
enum VideoFacts {
    /// The length as the clock on the thumbnail shows it: "0:12", or "1:02:03" from an hour.
    ///
    /// - Parameters:
    ///   - seconds: The length.
    ///   - locale: The locale; the person's by default.
    /// - Returns: The length.
    static func length(_ seconds: Double, locale: Locale = .autoupdatingCurrent) -> String {
        let whole = duration(seconds)
        let pattern: Duration.TimeFormatStyle.Pattern = whole < .seconds(3600) ? .minuteSecond : .hourMinuteSecond
        return whole.formatted(.time(pattern: pattern).locale(locale))
    }

    /// A length in whole seconds, never less than 0: a camera that reports no length reports a
    /// number that isn't one.
    ///
    /// - Parameter seconds: The length.
    /// - Returns: The whole seconds.
    static func duration(_ seconds: Double) -> Duration {
        .seconds(seconds.isFinite ? Int(min(max(seconds, 0), 1e9)) : 0)
    }

    /// The picture: its size, its rate, the frames missing from it, its curve and the LUT in it. Without a
    /// count of missing frames there is no row: the app may not have been able to tell.
    ///
    /// - Parameter recording: The recording.
    /// - Returns: The rows.
    static func picture(_ recording: SavedRecording) -> [VideoFact] {
        let plan = recording.plan
        let pixels = PhotoDetailsText.pixels(width: plan.option.dimensions.width, height: plan.option.dimensions.height)
        var facts = [
            VideoFact(.resolution, FactLine.joined([VideoText.name(of: plan.option.resolution), pixels])),
            VideoFact(.frameRate, VideoText.frameRate(plan.fileFrameRate)),
        ]
        if let count = recording.droppedFrames, count > 0 { facts.append(VideoFact(.droppedFrames, count.formatted())) }
        if plan.format.logCurve != nil { facts.append(VideoFact(.curve, VideoText.shortName(of: plan.format))) }
        if case .applied(let name) = recording.style { facts.append(VideoFact(.style, name)) }
        return facts
    }

    /// Whether the sheet says that the file plays at the speed it was recorded: for a high frame rate
    /// whose file, as it was read back, says so (Slow Motion Playback).
    ///
    /// - Parameter recording: The recording.
    /// - Returns: `false` for the usual rates, a time-lapse, and a file marked as slow motion.
    static func playsAtRecordedSpeed(_ recording: SavedRecording) -> Bool {
        let key = MovieMetadataField.fullFrameRatePlaybackIntent.key
        return recording.plan.isHighFrameRate && (recording.contents?.details.entries ?? []).contains { $0.name == key && $0.value == "1" }
    }

    /// The sound: what the file holds, then the microphone, which the file doesn't name.
    ///
    /// - Parameters:
    ///   - details: The read-back.
    ///   - locale: The locale; the person's by default.
    /// - Returns: The rows, none for a video without sound.
    static func sound(_ details: VideoDetails, locale: Locale = .autoupdatingCurrent) -> [VideoFact] {
        guard let sound = details.sound else { return [] }
        let kilohertz = Measurement(value: sound.sampleRate / 1000, unit: UnitFrequency.kilohertz)
            .formatted(
                .measurement(
                    width: .abbreviated, usage: .asProvided,
                    numberFormatStyle: .number.precision(.fractionLength(0...1))
                ).locale(locale))
        var facts = [
            VideoFact(.soundFormat, soundFormat(sound)), VideoFact(.channels, channels(sound.channelCount)),
            VideoFact(.sampleRate, kilohertz),
        ]
        if let microphone = details.microphone {
            facts.append(VideoFact(.microphone, name(of: microphone.kind)))
            if let gain = microphone.inputGain {
                facts.append(VideoFact(.inputGain, gain.formatted(.percent.precision(.fractionLength(0)).locale(locale))))
            }
        }
        return facts
    }

    /// The name of the format the file's sound is stored in.
    ///
    /// - Parameter sound: The sound.
    /// - Returns: The name, or the file's own code for a format the app doesn't know.
    static func soundFormat(_ sound: VideoDetails.Sound) -> String {
        if sound.isUncompressed {
            return String(localized: "Linear PCM", bundle: .module, comment: "Value of Sound Format in What's in This Video: sound stored without compression (issue #22). A name; don't translate it.")
        }
        if sound.isLossless {
            return String(localized: "Apple Lossless", bundle: .module, comment: "Value of Sound Format in What's in This Video: compressed sound that loses nothing (issue #22). A name of Apple's; use Apple's own translation, if it has one. Awaiting the maintainer's approval.")
        }
        guard sound.codec == "mp4a" else { return sound.codec }
        return String(localized: "AAC", bundle: .module, comment: "Value of Sound Format in What's in This Video: compressed sound (issue #22). A name; don't translate it.")
    }

    /// Mono, Stereo, or a number of channels.
    ///
    /// - Parameter count: The number of channels.
    /// - Returns: The words.
    static func channels(_ count: Int) -> String {
        switch count {
        case 1: String(localized: "Mono", bundle: .module, comment: "Choice of Channels in Settings › Video: sound with one channel.")
        case 2: String(localized: "Stereo", bundle: .module, comment: "Choice of Channels in Settings › Video: sound with a left and a right channel.")
        default: count.formatted()
        }
    }

    /// The name of a kind of microphone.
    ///
    /// - Parameter kind: The kind.
    /// - Returns: The name.
    static func name(of kind: Microphone.Kind) -> String {
        switch kind {
        case .builtIn: String(localized: "Microphone kind: Built-in", defaultValue: "Built-in", bundle: .module, comment: "In What's in This Video, the kind of microphone a video was recorded with: the iPhone's or iPad's own.")
        case .wired: String(localized: "Microphone kind: Wired", defaultValue: "Wired", bundle: .module, comment: "In What's in This Video, the kind of microphone a video was recorded with: one connected by a cable.")
        case .bluetooth: String(localized: "Microphone kind: Bluetooth", defaultValue: "Bluetooth", bundle: .module, comment: "In What's in This Video, the kind of microphone a video was recorded with: one connected by Bluetooth. Bluetooth is a name; don't translate it.")
        }
    }

    /// The lens's and the device's names, as the file holds them.
    ///
    /// - Parameter details: The read-back.
    /// - Returns: The rows, none while the file holds neither.
    static func lensAndCamera(_ details: VideoDetails) -> [VideoFact] {
        [details.lensModel.map { VideoFact(.lens, $0) }, details.camera.map { VideoFact(.camera, $0) }].compactMap { $0 }
    }

    /// The file: its size and where it went.
    ///
    /// - Parameter recording: The recording.
    /// - Returns: The rows.
    static func file(_ recording: SavedRecording) -> [VideoFact] {
        let size = VideoFact(.size, recording.byteCount.formatted(.byteCount(style: .file)))
        switch recording.place {
        case .photos:
            return [size, VideoFact(.savedTo, String(localized: "Video saved to: Photos", defaultValue: "Photos", bundle: .module, comment: "Value of the Saved To row in What's in This Video: the video is in the Photos app, the system photo library. Use the name iOS gives Photos in the language."))]
        case .drive(let drive, let fileName, _):
            return [size, VideoFact(.savedTo, ExternalDriveText.name(of: drive)), VideoFact(.fileName, fileName)]
        }
    }

    /// When the recording started and stopped, and its first timecode. A time-lapse's length is the
    /// file's, not the time it took, so it has no stop. Time spent paused isn't in the length either, and is
    /// added.
    ///
    /// - Parameters:
    ///   - recording: The recording.
    ///   - details: The read-back.
    ///   - locale: The locale; the person's by default.
    /// - Returns: The rows.
    static func timing(_ recording: SavedRecording, _ details: VideoDetails, locale: Locale = .autoupdatingCurrent) -> [VideoFact] {
        func time(_ date: Date) -> String { date.formatted(Date.FormatStyle(date: .omitted, time: .standard).locale(locale)) }
        var facts = [VideoFact(.started, time(details.startedAt))]
        if recording.plan.timeLapse == nil {
            let length = TimeInterval((duration(recording.duration) + recording.plan.timePaused).components.seconds)
            facts.append(VideoFact(.stopped, time(details.startedAt.addingTimeInterval(length))))
        }
        if let timecode = details.timecode {
            facts.append(VideoFact(.timecode, timecode.text, spokenValue: VideoTimecodeText.spoken(timecode, locale: locale)))
        }
        return facts
    }

    /// Where a video on a drive is, "On T7 Shield", or `nil` for one in Photos.
    ///
    /// - Parameter recording: The recording.
    /// - Returns: The words.
    static func place(of recording: SavedRecording) -> String? {
        recording.place.drive.map(ExternalDriveText.on)
    }

    /// The facts block's lines under the format and the signature: the position among the session's
    /// photos and videos, that this is a video and how long, the lens, the time and the drive.
    ///
    /// - Parameters:
    ///   - recording: The recording.
    ///   - position: "3 of 5", or `nil` for one alone.
    ///   - lens: The lens's label, or `nil`.
    ///   - time: The time it was recorded.
    /// - Returns: The lines that have something to say.
    static func viewerLines(_ recording: SavedRecording, position: String?, lens: String?, time: String) -> [String] {
        [position, FactLine.joined([VideoText.name(of: CameraMode.video), length(recording.duration)]), lens, time, place(of: recording)]
            .compactMap { $0 }
    }

    /// The facts block's lines as VoiceOver reads them.
    ///
    /// - Parameters:
    ///   - recording: The recording.
    ///   - lens: The lens's name, or `nil`.
    ///   - time: The time it was recorded.
    /// - Returns: The facts, in order.
    static func spokenFacts(_ recording: SavedRecording, lens: String?, time: String) -> [String] {
        [
            VideoText.name(of: recording.plan.format), RecordingClockTime.spoken(duration(recording.duration)),
            recording.signature == .signed ? PhotoViewerText.signedWord : PhotoViewerText.notSignedWord, lens, time, place(of: recording),
        ]
        .compactMap { $0 }
    }

    /// What a saved video's result says: that it is saved, signed or why not, why it has no LUT, and how many
    /// frames are missing.
    ///
    /// - Parameter recording: The recording.
    /// - Returns: One or more sentences.
    static func result(_ recording: SavedRecording) -> String {
        [
            VideoText.saved(recording), VideoText.notSigned(recording.signature), VideoText.notStyled(recording.style),
            VideoText.droppedFrames(recording),
        ]
        .compactMap { $0 }.joined(separator: " ")
    }

    /// The entries whose name or value has a text, for the search of Every Tag. A hidden value isn't
    /// searched, so a search doesn't give it away.
    ///
    /// - Parameters:
    ///   - entries: The entries.
    ///   - query: The text; all entries when it is empty.
    ///   - revealed: Whether hidden values are shown.
    /// - Returns: The entries found.
    static func matching(_ entries: [VideoDetails.Entry], query: String, revealed: Bool) -> [VideoDetails.Entry] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return entries }
        return entries.filter { entry in
            if entry.name.localizedCaseInsensitiveContains(text) { return true }
            guard let value = entry.value, revealed || !entry.hidesValue else { return false }
            return value.localizedCaseInsensitiveContains(text)
        }
    }
}
