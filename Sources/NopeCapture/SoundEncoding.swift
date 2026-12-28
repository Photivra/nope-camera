import AVFoundation

/// How the sound of a recording is coded, apart from the hardware so it can be tested
/// (`VideoSettings.recordsUncompressedSound`).
enum SoundEncoding {
    /// The depth asked for while the microphone's own isn't known, in bits: it holds every 16-bit and
    /// 24-bit sample unchanged.
    static let unknownBitDepth = 24

    /// The highest sample rate AAC is asked for, in hertz: the usual one of video. Whether iOS's encoder
    /// takes a microphone's higher rate isn't documented, so such sound is converted.
    static let highestAACSampleRate = 48_000.0

    /// The depths Apple Lossless stores, in bits (`CoreAudioBaseTypes.h`,
    /// `kAppleLosslessFormatFlag_16BitSourceData` and the ones after it).
    static let losslessBitDepths: Set<Int> = [16, 20, 24, 32]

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
    /// None is needed where iOS chose it already; settings with nothing in them don't say so. An empty dictionary asks for the microphone's samples
    /// as they are, and has no key that iOS could refuse with an exception. The format is named only
    /// where iOS lists that key
    /// (<https://developer.apple.com/documentation/avfoundation/avcapturemoviefileoutput/setoutputsettings(_:for:)>).
    ///
    /// - Parameters:
    ///   - system: The output settings iOS chose.
    ///   - supportedKeys: The keys the output takes for the sound's connection.
    /// - Returns: The settings, none when there is nothing to change.
    static func movieOutputAttempts(system: [String: Any], supportedKeys: [String]) -> [[String: Any]] {
        guard system.isEmpty || !isUncompressed(system) else { return [] }
        let unchanged: [String: Any] = [:]
        let named: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM]
        return supportedKeys.contains(AVFormatIDKey) ? [unchanged, named] : [unchanged]
    }

    /// Whether the movie output took what it was asked for.
    ///
    /// - Parameters:
    ///   - asked: The settings it was given.
    ///   - written: The settings read back from it.
    /// - Returns: `true` for the format asked for, at no lower a bit rate.
    static func takes(_ asked: [String: Any], written: [String: Any]) -> Bool {
        if isUncompressed(asked) { return isUncompressed(written) }
        guard let format = number(asked, AVFormatIDKey), number(written, AVFormatIDKey) == format else { return false }
        return number(asked, AVEncoderBitRateKey).map { $0 <= number(written, AVEncoderBitRateKey) ?? 0 } ?? true
    }

    /// The settings for the best compressed sound, in order: Apple Lossless, whose samples are the
    /// microphone's again when it is played, then AAC at the highest bit rate the device's encoder has.
    ///
    /// Apple Lossless needs its bit depth, so it isn't tried where that key isn't taken
    /// (<https://developer.apple.com/documentation/avfoundation/avassetwriterinput/init(mediatype:outputsettings:)>).
    ///
    /// - Parameters:
    ///   - system: The settings iOS chose. The channels and their places are taken from them.
    ///   - source: The microphone's format, or `nil` while it isn't known.
    ///   - supportedKeys: The keys that may be used, or `nil` for all of them.
    ///   - highestBitRate: Gives the encoder's highest bit rate (``highestAACBitRate(sampleRate:channels:)``).
    /// - Returns: The settings. AAC is left out where iOS's own choice is as good, and everything where its
    ///   settings don't say the channels.
    static func compressedAttempts(
        system: [String: Any], source: AudioStreamBasicDescription?, supportedKeys: [String]? = nil,
        highestBitRate: (_ sampleRate: Double, _ channels: Int) -> Int?
    ) -> [[String: Any]] {
        func takes(_ key: String) -> Bool { supportedKeys?.contains(key) ?? true }
        let source = samples(source)
        guard takes(AVFormatIDKey), let channels = number(system, AVNumberOfChannelsKey),
            let systemRate = number(system, AVSampleRateKey) ?? source?.mSampleRate
        else { return [] }
        var common: [String: Any] = [AVNumberOfChannelsKey: Int(channels)]
        common[AVChannelLayoutKey] = system[AVChannelLayoutKey]

        var attempts: [[String: Any]] = []
        if takes(AVEncoderBitDepthHintKey) {
            var lossless = common
            lossless[AVFormatIDKey] = kAudioFormatAppleLossless
            lossless[AVSampleRateKey] = source?.mSampleRate ?? systemRate
            lossless[AVEncoderBitDepthHintKey] =
                source.map { Int($0.mBitsPerChannel) }.flatMap { losslessBitDepths.contains($0) ? $0 : nil } ?? unknownBitDepth
            attempts.append(lossless)
        }

        let rate = min(systemRate, highestAACSampleRate)
        let best = takes(AVEncoderBitRateKey) ? highestBitRate(rate, Int(channels)) : nil
        let isAAC = number(system, AVFormatIDKey) == Double(kAudioFormatMPEG4AAC)
        if !isAAC || Double(best ?? 0) > number(system, AVEncoderBitRateKey) ?? 0 {
            // iOS's other choices for the encoder, such as a quality, would compete with the bit rate.
            var aac = common
            aac[AVFormatIDKey] = kAudioFormatMPEG4AAC
            aac[AVSampleRateKey] = rate
            aac[AVEncoderBitRateKey] = best
            attempts.append(aac)
        }
        return attempts.map { $0.filter { takes($0.key) } }
    }

    /// The highest bit rate the device's AAC encoder has for a sample rate and channels
    /// (<https://developer.apple.com/documentation/avfaudio/avaudioconverter/applicableencodebitrates>).
    ///
    /// - Parameters:
    ///   - sampleRate: The samples in a second, in hertz.
    ///   - channels: The number of channels.
    /// - Returns: Bits a second for all channels, or `nil` where the encoder doesn't take them.
    static func highestAACBitRate(sampleRate: Double, channels: Int) -> Int? {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: channels,
        ]
        guard sampleRate > 0, channels > 0, let count = AVAudioChannelCount(exactly: channels),
            let samples = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: count),
            let coded = AVAudioFormat(settings: settings), let converter = AVAudioConverter(from: samples, to: coded)
        else { return nil }
        return converter.applicableEncodeBitRates?.map(\.intValue).max()
    }

    /// A number in settings.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - key: Its key.
    /// - Returns: `nil` when there is none.
    private static func number(_ settings: [String: Any], _ key: String) -> Double? {
        (settings[key] as? NSNumber)?.doubleValue
    }

    /// A microphone's format, when it says something about the samples: a compressed or empty one doesn't.
    ///
    /// - Parameter source: The format, or `nil`.
    /// - Returns: The same, or `nil`.
    private static func samples(_ source: AudioStreamBasicDescription?) -> AudioStreamBasicDescription? {
        source.flatMap { $0.mFormatID == kAudioFormatLinearPCM && $0.mBitsPerChannel > 0 ? $0 : nil }
    }

    /// The settings to try, in order, for the sound of a movie the app writes itself: Linear PCM with the
    /// samples the microphone gives, then the best compressed sound, then iOS's own choice, for a writer
    /// that refuses the ones before it.
    ///
    /// - Parameters:
    ///   - uncompressed: Whether to ask for Linear PCM.
    ///   - recommended: The settings iOS recommends. The channels and their places are taken from them.
    ///   - source: The microphone's format, or `nil` before any sound has arrived.
    ///   - highestBitRate: Gives the AAC encoder's highest bit rate. Defaults to the device's.
    /// - Returns: The settings, at least iOS's.
    static func writerAttempts(
        uncompressed: Bool, recommended: [String: Any], source: AudioStreamBasicDescription?,
        highestBitRate: (_ sampleRate: Double, _ channels: Int) -> Int? = SoundEncoding.highestAACBitRate
    ) -> [[String: Any]] {
        let others = compressedAttempts(system: recommended, source: source, highestBitRate: highestBitRate) + [recommended]
        return (uncompressed ? uncompressedSettings(recommended: recommended, source: source).map { [$0] } ?? [] : []) + others
    }

    /// The settings of Linear PCM with the samples the microphone gives, for a movie the app writes itself.
    ///
    /// - Parameters:
    ///   - recommended: The settings iOS recommends. The channels and their places are taken from them.
    ///   - source: The microphone's format, or `nil` before any sound has arrived.
    /// - Returns: `nil` where iOS's settings leave out what Linear PCM needs.
    static func uncompressedSettings(
        recommended: [String: Any], source: AudioStreamBasicDescription?
    ) -> [String: Any]? {
        let source = samples(source)
        guard let channels = recommended[AVNumberOfChannelsKey], let rate = source?.mSampleRate ?? recommended[AVSampleRateKey]
        else { return nil }
        var settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: channels,
            AVLinearPCMBitDepthKey: source.map { Int($0.mBitsPerChannel) } ?? unknownBitDepth,
            AVLinearPCMIsFloatKey: source.map { $0.mFormatFlags & kAudioFormatFlagIsFloat != 0 } ?? false,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
        ]
        settings[AVChannelLayoutKey] = recommended[AVChannelLayoutKey]
        return settings
    }
}
