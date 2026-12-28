import AVFoundation

/// How the sound of a recording is coded, apart from the hardware so it can be tested
/// (`VideoSettings.recordsUncompressedSound`).
enum SoundEncoding {
    /// The depth asked for while the microphone's own isn't known, in bits: it holds every 16-bit and
    /// 24-bit sample unchanged.
    static let unknownBitDepth = 24

    /// Whether settings give Linear PCM, which isn't compressed. Empty settings do: they leave the
    /// microphone's samples as they are (`AVCaptureFileOutput.h`, `outputSettingsForConnection:`).
    ///
    /// - Parameter settings: Output settings (`AVAudioSettings.h`).
    /// - Returns: `false` also when they have something in them but no format.
    static func isUncompressed(_ settings: [String: Any]) -> Bool {
        settings.isEmpty || (settings[AVFormatIDKey] as? NSNumber)?.uint32Value == kAudioFormatLinearPCM
    }

    /// The settings to try, in order, until the movie output says that it writes Linear PCM.
    ///
    /// None is needed where iOS chose it already. An empty dictionary asks for the microphone's samples
    /// as they are, and has no key that iOS could refuse with an exception. The format is named only
    /// where iOS lists that key
    /// (<https://developer.apple.com/documentation/avfoundation/avcapturemoviefileoutput/setoutputsettings(_:for:)>).
    ///
    /// - Parameters:
    ///   - system: The output settings iOS chose.
    ///   - supportedKeys: The keys the output takes for the sound's connection.
    /// - Returns: The settings, none when there is nothing to change.
    static func movieOutputAttempts(system: [String: Any], supportedKeys: [String]) -> [[String: Any]] {
        guard !isUncompressed(system) else { return [] }
        let unchanged: [String: Any] = [:]
        let named: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM]
        return supportedKeys.contains(AVFormatIDKey) ? [unchanged, named] : [unchanged]
    }

    /// The settings to try, in order, for the sound of a movie the app writes itself: Linear PCM with the
    /// samples the microphone gives, then iOS's own choice, for a writer that refuses the first.
    ///
    /// - Parameters:
    ///   - uncompressed: Whether to ask for Linear PCM.
    ///   - recommended: The settings iOS recommends. The channels and their places are taken from them.
    ///   - source: The microphone's format, or `nil` before any sound has arrived.
    /// - Returns: The settings, at least iOS's.
    static func writerAttempts(
        uncompressed: Bool, recommended: [String: Any], source: AudioStreamBasicDescription?
    ) -> [[String: Any]] {
        guard uncompressed, let channels = recommended[AVNumberOfChannelsKey] else { return [recommended] }
        // A compressed or empty description says nothing about the samples.
        let source = source.flatMap { $0.mFormatID == kAudioFormatLinearPCM && $0.mBitsPerChannel > 0 ? $0 : nil }
        guard let rate = source?.mSampleRate ?? recommended[AVSampleRateKey] else { return [recommended] }
        var settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: channels,
            AVLinearPCMBitDepthKey: source.map { Int($0.mBitsPerChannel) } ?? unknownBitDepth,
            AVLinearPCMIsFloatKey: source.map { $0.mFormatFlags & kAudioFormatFlagIsFloat != 0 } ?? false,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
        ]
        settings[AVChannelLayoutKey] = recommended[AVChannelLayoutKey]
        return [settings, recommended]
    }
}
