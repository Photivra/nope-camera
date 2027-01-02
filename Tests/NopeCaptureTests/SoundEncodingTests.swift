import AVFoundation
import Testing

@testable import NopeCapture

/// How the sound of a recording is asked for (`VideoSettings.recordsUncompressedSound`).
struct SoundEncodingTests {
    private static var recommended: [String: Any] {
        [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100.0, AVEncoderBitRateKey: 128_000, AVNumberOfChannelsKey: 2,
            AVChannelLayoutKey: Data([1]),
        ]
    }

    private static func format(_ settings: [String: Any]) -> AudioFormatID? {
        (settings[AVFormatIDKey] as? NSNumber)?.uint32Value
    }

    private static func microphone(
        format: AudioFormatID = kAudioFormatLinearPCM, bits: UInt32, flags: AudioFormatFlags = kAudioFormatFlagIsSignedInteger
    ) -> AudioStreamBasicDescription {
        AudioStreamBasicDescription(
            mSampleRate: 96_000, mFormatID: format, mFormatFlags: flags, mBytesPerPacket: 0, mFramesPerPacket: 1, mBytesPerFrame: 0,
            mChannelsPerFrame: 2, mBitsPerChannel: bits, mReserved: 0)
    }

    @Test func onlyLinearPCMAndUnchangedSamplesAreUncompressed() {
        #expect(SoundEncoding.isUncompressed([:]))
        #expect(SoundEncoding.isUncompressed([AVFormatIDKey: kAudioFormatLinearPCM]))
        #expect(!SoundEncoding.isUncompressed(Self.recommended))
        #expect(!SoundEncoding.isUncompressed([AVSampleRateKey: 48_000]))
    }

    /// The movie output is asked for nothing where iOS chose Linear PCM, and never for a key it doesn't list.
    @Test func theMovieOutputIsAskedOnlyForWhatItTakes() {
        let uncompressed: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM]
        #expect(SoundEncoding.movieOutputAttempts(system: uncompressed, supportedKeys: [AVFormatIDKey]).isEmpty)
        #expect(SoundEncoding.movieOutputAttempts(system: [:], supportedKeys: []).count == 1, "iOS said nothing")
        let unlisted = SoundEncoding.movieOutputAttempts(system: Self.recommended, supportedKeys: [])
        #expect(unlisted.count == 1 && unlisted[0].isEmpty)
        let listed = SoundEncoding.movieOutputAttempts(system: Self.recommended, supportedKeys: [AVFormatIDKey])
        #expect(listed.count == 2 && listed[0].isEmpty && listed[1].count == 1)
        #expect(SoundEncoding.isUncompressed(listed[1]))
    }

    /// The microphone's rate and depth are kept, the channels are the ones iOS recommends, and the best
    /// compressed sound is next, iOS's choice last.
    @Test(arguments: [(16, false), (24, false), (32, true)])
    func aWriterGetsTheMicrophonesSamples(bits: Int, isFloat: Bool) throws {
        let source = Self.microphone(
            bits: UInt32(bits), flags: isFloat ? kAudioFormatFlagIsFloat : kAudioFormatFlagIsSignedInteger)
        let attempts = SoundEncoding.writerAttempts(uncompressed: true, recommended: Self.recommended, source: source) { _, _ in 256_000 }
        try #require(attempts.count == 4)
        let settings = attempts[0]
        #expect(SoundEncoding.isUncompressed(settings) && !SoundEncoding.isUncompressed(attempts[1]))
        #expect(settings[AVSampleRateKey] as? Double == 96_000)
        #expect(settings[AVNumberOfChannelsKey] as? Int == 2)
        #expect(settings[AVChannelLayoutKey] as? Data == Data([1]))
        #expect(settings[AVLinearPCMBitDepthKey] as? Int == bits)
        #expect(settings[AVLinearPCMIsFloatKey] as? Bool == isFloat)
        #expect(settings[AVLinearPCMIsBigEndianKey] as? Bool == false)
        #expect(settings[AVLinearPCMIsNonInterleaved] as? Bool == false)
        #expect(attempts.dropFirst().map(Self.format) == [kAudioFormatAppleLossless, kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC])
        #expect(attempts[1][AVEncoderBitDepthHintKey] as? Int == (isFloat ? 32 : bits))
        #expect(attempts[2][AVEncoderBitRateKey] as? Int == 256_000 && attempts[3][AVEncoderBitRateKey] as? Int == 128_000)
    }

    /// Before any sound has arrived, or with a format that doesn't say, the depth holds any whole-number
    /// sample.
    @Test func anUnknownMicrophoneGetsARoomyDepth() {
        for source in [nil, Self.microphone(format: kAudioFormatMPEG4AAC, bits: 16), Self.microphone(bits: 0)] {
            let settings = SoundEncoding.writerAttempts(uncompressed: true, recommended: Self.recommended, source: source)[0]
            #expect(settings[AVSampleRateKey] as? Double == 44_100)
            #expect(settings[AVLinearPCMBitDepthKey] as? Int == SoundEncoding.unknownBitDepth)
            #expect(settings[AVLinearPCMIsFloatKey] as? Bool == false)
        }
    }

    /// iOS's choice alone where its settings leave out what the others need.
    @Test func iOSsChoiceIsLeftAlone() {
        let source = Self.microphone(bits: 16)
        for (recommended, source) in [([AVSampleRateKey: 48_000], source), ([AVNumberOfChannelsKey: 1], nil)] as [([String: Any], AudioStreamBasicDescription?)] {
            #expect(SoundEncoding.writerAttempts(uncompressed: true, recommended: recommended, source: source).count == 1)
        }
    }

    /// Off, the best compressed sound is asked for: lossless with the microphone's samples, then AAC at the
    /// encoder's highest rate, and never Linear PCM.
    @Test func compressedSoundIsTheBestThereIs() throws {
        let attempts = SoundEncoding.writerAttempts(
            uncompressed: false, recommended: Self.recommended, source: Self.microphone(bits: 24)
        ) { rate, channels in
            #expect(rate == 44_100 && channels == 2)
            return 320_000
        }
        try #require(attempts.map(Self.format) == [kAudioFormatAppleLossless, kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC])
        #expect(attempts[0][AVSampleRateKey] as? Double == 96_000 && attempts[0][AVEncoderBitDepthHintKey] as? Int == 24)
        #expect(attempts[0][AVChannelLayoutKey] as? Data == Data([1]) && attempts[0][AVNumberOfChannelsKey] as? Int == 2)
        #expect(attempts[0][AVEncoderBitRateKey] == nil && attempts[1][AVEncoderBitDepthHintKey] == nil)
        #expect(attempts[1][AVSampleRateKey] as? Double == 44_100 && attempts[1][AVEncoderBitRateKey] as? Int == 320_000)
        // A depth Apple Lossless doesn't store.
        let odd = SoundEncoding.compressedAttempts(system: Self.recommended, source: Self.microphone(bits: 8)) { _, _ in nil }
        #expect(odd[0][AVEncoderBitDepthHintKey] as? Int == SoundEncoding.unknownBitDepth)
    }

    /// iOS's own AAC isn't replaced by one that is no better.
    @Test(arguments: [(nil, 1), (128_000, 1), (128_001, 2)] as [(Int?, Int)])
    func asGoodAChoiceOfIOSsIsKept(highest: Int?, count: Int) {
        #expect(SoundEncoding.compressedAttempts(system: Self.recommended, source: nil) { _, _ in highest }.count == count)
    }

    /// Where iOS chose Linear PCM and refuses Apple Lossless, AAC is asked for at 48 kHz, with or without a
    /// bit rate.
    @Test(arguments: [nil, 320_000] as [Int?])
    func linearPCMOfIOSsGivesWayToCompressedSound(highest: Int?) throws {
        let system: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVNumberOfChannelsKey: 1]
        let attempts = SoundEncoding.compressedAttempts(system: system, source: Self.microphone(bits: 24)) { rate, _ in
            #expect(rate == 48_000)
            return highest
        }
        try #require(attempts.count == 2)
        #expect(attempts[1][AVSampleRateKey] as? Double == 48_000 && attempts[1][AVEncoderBitRateKey] as? Int == highest)
    }

    /// The movie output is never given a key it doesn't list, and nothing where it lists no format.
    @Test func onlyListedKeysAreUsedForCompressedSound() {
        func attempts(_ keys: [String]) -> [[String: Any]] {
            SoundEncoding.compressedAttempts(system: Self.recommended, source: nil, supportedKeys: keys) { _, _ in 320_000 }
        }
        #expect(attempts([]).isEmpty && attempts([AVEncoderBitRateKey, AVEncoderBitDepthHintKey]).isEmpty)
        #expect(attempts([AVFormatIDKey]).isEmpty, "lossless needs its depth, and iOS's AAC is as good without a rate")
        let rate = attempts([AVFormatIDKey, AVEncoderBitRateKey])
        #expect(rate.map { Set($0.keys) } == [[AVFormatIDKey, AVEncoderBitRateKey]])
        let depth = attempts([AVFormatIDKey, AVEncoderBitDepthHintKey, AVSampleRateKey])
        #expect(depth.map { Set($0.keys) } == [[AVFormatIDKey, AVEncoderBitDepthHintKey, AVSampleRateKey]])
    }

    /// What the movie output says it writes is compared with what it was asked for.
    @Test func whatTheOutputWritesIsReadBack() {
        let lossless: [String: Any] = [AVFormatIDKey: kAudioFormatAppleLossless]
        #expect(SoundEncoding.takes([:], written: [AVFormatIDKey: kAudioFormatLinearPCM]))
        #expect(!SoundEncoding.takes([:], written: Self.recommended))
        #expect(SoundEncoding.takes(lossless, written: lossless) && !SoundEncoding.takes(lossless, written: Self.recommended))
        #expect(!SoundEncoding.takes([AVSampleRateKey: 48_000], written: Self.recommended), "no format asked for")
        for (rate, isTaken) in [(96_000, true), (128_000, true), (320_000, false)] {
            let asked: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVEncoderBitRateKey: rate]
            #expect(SoundEncoding.takes(asked, written: Self.recommended) == isTaken)
            #expect(!SoundEncoding.takes(asked, written: [AVFormatIDKey: kAudioFormatMPEG4AAC]))
        }
    }

    /// The device's encoder names its highest rate for sound it takes.
    @Test func theEncoderNamesItsHighestRate() throws {
        #expect(try #require(SoundEncoding.highestAACBitRate(sampleRate: 48_000, channels: 2)) >= 128_000)
        for (rate, channels) in [(0, 2), (48_000, 0), (48_000, -1)] as [(Double, Int)] {
            #expect(SoundEncoding.highestAACBitRate(sampleRate: rate, channels: channels) == nil)
        }
    }
}
