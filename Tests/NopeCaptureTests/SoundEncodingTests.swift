import AVFoundation
import Testing

@testable import NopeCapture

/// How the sound of a recording is asked for (`VideoSettings.recordsUncompressedSound`).
struct SoundEncodingTests {
    private static let recommended: [String: Any] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100.0, AVNumberOfChannelsKey: 2, AVChannelLayoutKey: Data([1]),
    ]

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
        let unlisted = SoundEncoding.movieOutputAttempts(system: Self.recommended, supportedKeys: [])
        #expect(unlisted.count == 1 && unlisted[0].isEmpty)
        let listed = SoundEncoding.movieOutputAttempts(system: Self.recommended, supportedKeys: [AVFormatIDKey])
        #expect(listed.count == 2 && listed[0].isEmpty && listed[1].count == 1)
        #expect(SoundEncoding.isUncompressed(listed[1]))
    }

    /// The microphone's rate and depth are kept, the channels are the ones iOS recommends, and iOS's
    /// choice is next.
    @Test(arguments: [(16, false), (24, false), (32, true)])
    func aWriterGetsTheMicrophonesSamples(bits: Int, isFloat: Bool) throws {
        let source = Self.microphone(
            bits: UInt32(bits), flags: isFloat ? kAudioFormatFlagIsFloat : kAudioFormatFlagIsSignedInteger)
        let attempts = SoundEncoding.writerAttempts(uncompressed: true, recommended: Self.recommended, source: source)
        try #require(attempts.count == 2)
        let settings = attempts[0]
        #expect(SoundEncoding.isUncompressed(settings) && !SoundEncoding.isUncompressed(attempts[1]))
        #expect(settings[AVSampleRateKey] as? Double == 96_000)
        #expect(settings[AVNumberOfChannelsKey] as? Int == 2)
        #expect(settings[AVChannelLayoutKey] as? Data == Data([1]))
        #expect(settings[AVLinearPCMBitDepthKey] as? Int == bits)
        #expect(settings[AVLinearPCMIsFloatKey] as? Bool == isFloat)
        #expect(settings[AVLinearPCMIsBigEndianKey] as? Bool == false)
        #expect(settings[AVLinearPCMIsNonInterleaved] as? Bool == false)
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

    /// iOS's choice alone where compression is fine, or where its settings leave out what Linear PCM needs.
    @Test func iOSsChoiceIsLeftAlone() {
        let source = Self.microphone(bits: 16)
        #expect(SoundEncoding.writerAttempts(uncompressed: false, recommended: Self.recommended, source: source).count == 1)
        #expect(SoundEncoding.writerAttempts(uncompressed: true, recommended: [AVSampleRateKey: 48_000], source: source).count == 1)
        #expect(SoundEncoding.writerAttempts(uncompressed: true, recommended: [AVNumberOfChannelsKey: 1], source: nil).count == 1)
    }
}
