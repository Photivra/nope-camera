import Foundation
@_spi(NopeInternals) import NopeCore

@testable import NopeSigning

/// A small QuickTime movie built by hand: two chunks of samples and a table that says where they are.
enum FixtureMovie {
    static func be(_ value: Int, _ size: Int) -> [UInt8] {
        (0..<size).reversed().map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) }
    }
    /// A box, with a 64-bit size when asked.
    static func box(_ type: String, _ payload: [UInt8]..., isLarge: Bool = false) -> [UInt8] {
        let payload = payload.flatMap { $0 }, name = Array(type.utf8)
        return isLarge ? be(1, 4) + name + be(payload.count + 16, 8) + payload : be(payload.count + 8, 4) + name + payload
    }
    static func offsets(_ places: [Int], width: Int = 4, count: Int? = nil) -> [UInt8] {
        box(width == 4 ? "stco" : "co64", [0, 0, 0, 0], be(count ?? places.count, 4), places.flatMap { be($0, width) })
    }
    static func movieBox(_ table: [UInt8], extra: [UInt8] = [], isLarge: Bool = false) -> [UInt8] {
        let entry = box("hvc1", Array(repeating: 0, count: 78), box("hvcC", [1]))
        let sampleTable = box("stbl", box("stsd", [0, 0, 0, 0], be(1, 4), entry), table)
        let handler = box("hdlr", [0, 0, 0, 0], Array("mhlrvide".utf8), Array(repeating: 0, count: 12))
        let header = box("mdhd", Array(repeating: 0, count: 24))
        let media = box("mdia", header, handler, box("minf", sampleTable))
        return box("moov", box("mvhd", Array(repeating: 0, count: 100)), box("trak", media), extra, isLarge: isLarge)
    }

    static let ftyp = box("ftyp", Array("qt  ".utf8), [0, 0, 0, 0], Array("qt  ".utf8))
    static let chunks: [[UInt8]] = [Array("first chunk".utf8), Array("the second chunk".utf8)]

    /// A whole movie, `moov` after the samples, as the camera writes it, or before them.
    static func movie(width: Int = 4, isLarge: Bool = false, startsWithMovieBox: Bool = false) -> [UInt8] {
        let samples = box("wide") + box("mdat", chunks.flatMap { $0 }, isLarge: isLarge)
        let length = movieBox(offsets([0, 0], width: width), isLarge: isLarge).count
        let first = ftyp.count + (startsWithMovieBox ? length : 0) + 8 + (isLarge ? 16 : 8)
        let movie = movieBox(offsets([first, first + chunks[0].count], width: width), isLarge: isLarge)
        return ftyp + (startsWithMovieBox ? movie + samples : samples + movie)
    }

    /// The places a movie's only sample table lists, read independently of the code under test.
    static func places(in file: [UInt8]) -> [Int] {
        for (name, width) in [("stco", 4), ("co64", 8)] {
            guard let found = Data(file).range(of: Data(name.utf8)) else { continue }
            let number = { (start: Int, size: Int) in file[start..<start + size].reduce(0) { $0 << 8 | Int($1) } }
            return (0..<number(found.upperBound + 4, 4)).map { number(found.upperBound + 8 + $0 * width, width) }
        }
        return []
    }

    /// What a recording in a format was made with.
    static func plan(_ format: VideoFormat, stabilization: VideoStabilization = .off, timeLapse: TimeLapse? = nil) -> VideoPlan {
        let option = VideoFormatOption(
            format: format, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30],
            stabilization: Dictionary(uniqueKeysWithValues: VideoStabilization.allCases.map { ($0, [30]) }))
        var settings = VideoSettings.neutral
        settings.stabilization = stabilization
        if let timeLapse {
            settings.isTimeLapse = true
            settings.timeLapseInterval = timeLapse.interval
            settings.timeLapsePlaybackRate = timeLapse.playbackRate
        }
        return VideoPlan(
            settings: settings, options: [option],
            app: VideoOptions(offeredFormats: [format], preferredFormats: [format], hevcDataRate: .system,
                clipNames: ClipNamePattern(reelDigits: 3, takePrefix: "T", goodTakeSuffix: "_G")),
            hasDrive: false, microphoneIsAllowed: true)!
    }
}
