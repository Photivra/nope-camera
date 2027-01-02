import Foundation
import NopeCore
import Testing

@testable import NopeCapture

/// Reading the loudest sample of each channel, collecting it for the meter, and keeping the
/// headphones on time.
struct PCMSamplesTests {
    private static func bytes<Value: FixedWidthInteger>(_ values: [Value]) -> Data {
        Data(values.flatMap { value in (0..<Value.bitWidth / 8).map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) } })
    }

    private static func layout(_ bits: Int, float: Bool = false, channels: Int = 2, interleaved: Bool = true) throws -> PCMLayout {
        try #require(PCMLayout(bitsPerChannel: bits, isFloat: float, channelCount: channels, isInterleaved: interleaved))
    }

    @Test(arguments: [(16, true, 1), (24, false, 1), (64, true, 2), (16, false, 0)])
    func anUnknownLayoutIsRefused(bits: Int, float: Bool, channels: Int) {
        #expect(PCMLayout(bitsPerChannel: bits, isFloat: float, channelCount: channels, isInterleaved: true) == nil)
    }

    @Test func interleavedChannelsAreMeasuredApart() throws {
        let data = Self.bytes([100, -16384, -8192, 5] as [Int16])
        let peaks = try #require(SoundPeaks(data, layout: try Self.layout(16)))
        #expect(peaks.magnitudes == [0.25, 0.5] && !peaks.isClipping)
        // A frame that isn't complete is left out.
        let odd = data + Self.bytes([Int16.max])
        #expect(SoundPeaks(odd, layout: try Self.layout(16)) == peaks)
    }

    @Test func separateChannelsFollowEachOther() throws {
        let data = Self.bytes([100, -16384, -8192, 5] as [Int16])
        let peaks = try #require(SoundPeaks(data, layout: try Self.layout(16, interleaved: false)))
        #expect(peaks.magnitudes == [0.5, 0.25])
    }

    @Test func otherSampleSizesAreRead() throws {
        let wide = try #require(SoundPeaks(Self.bytes([Int32.min / 4]), layout: try Self.layout(32, channels: 1)))
        #expect(wide.magnitudes == [0.25])
        let floats = Self.bytes([Float(-0.5), .nan].map(\.bitPattern))
        let peaks = try #require(SoundPeaks(floats, layout: try Self.layout(32, float: true)))
        #expect(peaks.magnitudes == [0.5, 0])
    }

    @Test(arguments: [(Int16.max, true), (Int16.min, true), (Int16.max - 1, false)])
    func onlyFullScaleClips(sample: Int16, clips: Bool) throws {
        #expect(try #require(SoundPeaks(Self.bytes([sample]), layout: try Self.layout(16, channels: 1))).isClipping == clips)
    }

    @Test func anEmptyBufferHasNoPeaks() throws {
        #expect(SoundPeaks(Data([1, 2]), layout: try Self.layout(16)) == nil)
    }

    // MARK: - The meter's updates

    private static func peaks(_ samples: Int16...) throws -> SoundPeaks {
        try #require(SoundPeaks(bytes(samples), layout: try layout(16, channels: samples.count)))
    }

    @Test func nothingBetweenTwoUpdatesIsMissed() throws {
        var accumulator = SoundAccumulator()
        let buffers: [(Int16, Int16, Double)] = [
            (0, 0, 0), (.min, 0, 0.02), (1, .min / 2, 0.04), (1, 1, 0.1), (1, 1, 0.2),
        ]
        var updates: [SoundLevels?] = []
        for (left, right, time) in buffers {
            updates.append(accumulator.add(try Self.peaks(left, right), at: time, interval: 0.1))
        }
        #expect(updates[0]?.peaks == [SoundLevels.silence, SoundLevels.silence])
        #expect(updates[1] == nil && updates[2] == nil)
        let levels = try #require(updates[3])
        #expect(levels.peaks[0] == 0 && abs(levels.peaks[1] - -6.02) < 0.01 && levels.isClipping)
        let next = try #require(updates[4])
        #expect(!next.isClipping && next.peaks[0] < -80, "each update starts anew")
    }

    @Test func anotherNumberOfChannelsStartsAnew() throws {
        var accumulator = SoundAccumulator()
        let none = accumulator.add(try Self.peaks(Int16.min), at: 0, interval: nil)
        #expect(none == nil)
        let update = accumulator.add(try Self.peaks(0, 0), at: 1, interval: 0.1)
        let levels = try #require(update)
        #expect(levels.peaks == [SoundLevels.silence, SoundLevels.silence] && levels.isClipping, "the clip is still told")
    }

    @Test(arguments: [
        (false, HeatLevel.nominal, 0.1), (true, .fair, 0.2), (false, .serious, 0.2), (false, .critical, nil),
    ] as [(Bool, HeatLevel, Double?)])
    func updatesFollowTheBatteryRules(lowPower: Bool, heat: HeatLevel, interval: Double?) {
        #expect(SoundAccumulator.interval(isLowPowerMode: lowPower, heat: heat) == interval)
    }

    // MARK: - The headphones

    @Test func lateSoundIsLeftOut() {
        var queue = SoundMonitorQueue()
        let added = [0, 0.06, 0.06].map { queue.add($0) }
        #expect(added == [false, true, false], "nothing to play, on time, too late")
        queue.played(0.06)
        #expect(queue.waiting == 0)
        let again = queue.add(0.06)
        #expect(again)
        queue.played(1)
        #expect(queue.waiting == 0, "never below nothing")
    }
}
