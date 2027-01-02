import Foundation
import Testing

@_spi(NopeInternals) import NopeCore
@testable import NopeSigning

/// Room for a manifest in a recording: where it goes, what moves, and what is refused.
@Suite(.timeLimit(.minutes(1)))
struct MovieManifestSlotTests {
    typealias F = FixtureMovie

    /// The movie with a box of a length in its slot.
    static func inserted(_ length: Int, into movie: [UInt8]) throws -> [UInt8] {
        let slot = try MovieManifestSlot(length: length, in: MovieData(movie))
        let moved = slot.moved(0..<movie.count, movie)
        return Array(moved[..<slot.insertion]) + Array(repeating: 0xEE, count: length) + Array(moved[slot.insertion...])
    }

    static func failure(_ movie: [UInt8], length: Int = 100) -> MovieManifestSlot.Failure? {
        do {
            _ = try MovieManifestSlot(length: length, in: MovieData(movie))
            return nil
        } catch {
            return error
        }
    }

    @Test(arguments: [4, 8], [(false, false), (false, true), (true, false), (true, true)])
    func everySampleIsFoundAfterTheMove(width: Int, layout: (isLarge: Bool, startsWithMovieBox: Bool)) throws {
        let movie = F.movie(width: width, isLarge: layout.isLarge, startsWithMovieBox: layout.startsWithMovieBox)
        let result = try Self.inserted(1000, into: movie)
        #expect(result.count == movie.count + 1000)
        #expect(Array(result.prefix(F.ftyp.count)) == F.ftyp && result[F.ftyp.count] == 0xEE)
        for file in [movie, result] {
            for (place, chunk) in zip(F.places(in: file), F.chunks) {
                #expect(Array(file[place..<place + chunk.count]) == chunk)
            }
        }
        #expect(zip(F.places(in: movie), F.places(in: result)).allSatisfy { $1 == $0 + 1000 })
        // Nothing but the places changed.
        let rest = Array(result[..<F.ftyp.count]) + Array(result[(F.ftyp.count + 1000)...])
        #expect(zip(rest, movie).filter { $0 != $1 }.count <= 2 * width)
    }

    /// A recording is copied in parts; `moov` may cross their edges.
    @Test func partsGiveTheSameBytesAsTheWhole() throws {
        let movie = F.movie()
        let slot = try MovieManifestSlot(length: 300, in: MovieData(movie))
        let whole = slot.moved(0..<movie.count, movie)
        for size in [1, 7, 64, movie.count] {
            let parts = stride(from: 0, to: movie.count, by: size).flatMap { start in
                let range = start..<min(start + size, movie.count)
                return slot.moved(range, Array(movie[range]))
            }
            #expect(parts == whole)
        }
    }

    /// The last box may say that it goes to the end of the file.
    @Test func aBoxToTheEndIsRead() throws {
        var movie = F.movie(startsWithMovieBox: true)
        let samples = F.ftyp.count + F.movieBox(F.offsets([0, 0])).count + 8
        movie.replaceSubrange(samples..<samples + 4, with: [0, 0, 0, 0])
        #expect(Self.failure(movie) == nil)
    }

    @Test func aBoxThatMayHoldPlacesIsRefused() {
        for type in ["moof", "mfra", "sidx", "meta", "uuid"] {
            #expect(Self.failure(F.movie() + F.box(type)) == .unsupportedBox(type))
        }
        for type in ["mvex", "saio"] {
            let movie = F.ftyp + F.movieBox(F.offsets([]), extra: F.box(type))
            #expect(Self.failure(movie) == .unsupportedBox(type))
        }
    }

    @Test func aPlaceThatNoLongerFitsIsRefused() {
        let last = Int(UInt32.max)
        #expect(Self.failure(F.ftyp + F.movieBox(F.offsets([last - 100]))) == nil)
        #expect(Self.failure(F.ftyp + F.movieBox(F.offsets([last - 99]))) == .tooLarge)
        #expect(Self.failure(F.ftyp + F.movieBox(F.offsets([last], width: 8))) == nil)
        #expect(Self.failure(F.ftyp + F.movieBox(F.offsets([.max], width: 8))) == .tooLarge)
        #expect(Self.failure(F.ftyp + F.movieBox(F.offsets([-1], width: 8))) == .tooLarge)
    }

    /// Boxes inside boxes without end, and a length that isn't one, are refused, not followed.
    @Test func whatCannotBeALengthOrATableIsRefused() {
        func nested(_ depth: Int) -> [UInt8] {
            F.ftyp + F.box("moov", (0..<depth).reduce(F.offsets([1])) { table, _ in F.box("stbl", table) })
        }
        #expect(Self.failure(nested(MovieManifestSlot.maximumDepth)) == nil)
        #expect(Self.failure(nested(MovieManifestSlot.maximumDepth + 1)) == .unreadable)
        #expect(Self.failure(F.movie(), length: -1) == .unreadable)
        #expect(Self.failure(F.ftyp + F.movieBox(F.offsets([1])), length: Int(UInt32.max) + 1) == .tooLarge)
    }

    @Test func aBrokenMovieIsRefused() {
        let good = F.movieBox(F.offsets([]))
        let broken: [[UInt8]] = [
            [], [0, 0, 0], F.ftyp, good, F.box("wide") + F.ftyp + good, F.ftyp + F.ftyp + good, F.ftyp + good + good,
            F.ftyp + good + [0, 0, 0, 9, 1], F.ftyp + F.be(4, 4) + Array("free".utf8), F.ftyp + F.be(1, 4) + Array("mdat".utf8),
            F.ftyp + F.be(1, 4) + Array("mdat".utf8) + F.be(-1, 8), F.ftyp + F.be(99, 4) + Array("mdat".utf8),
            // Inside `moov`: a box that doesn't fit, a list without its count, and a count past its end.
            F.ftyp + F.box("moov", F.be(99, 4), Array("trak".utf8)), F.ftyp + F.movieBox(F.box("stco", [0, 0, 0, 0])),
            F.ftyp + F.movieBox(F.offsets([1], count: 2)), F.ftyp + F.movieBox(F.offsets([1], width: 8, count: 2)),
        ]
        for movie in broken { #expect(Self.failure(movie) == .unreadable, "\(movie)") }
        // A file type box longer than the limit, and the longest one taken.
        let limit = MovieManifestSlot.maximumFileTypeBox
        #expect(Self.failure(F.box("ftyp", [UInt8](repeating: 0, count: limit - 7)) + good) == .unreadable)
        #expect(Self.failure(F.box("ftyp", [UInt8](repeating: 0, count: limit - 8)) + good) == nil)
    }

    /// A file that stops giving bytes, and a `moov` too large for memory.
    @Test func aFileThatCannotBeReadIsRefused() throws {
        struct Source: MovieByteSource {
            let movie: [UInt8]
            let count: Int
            let readable: Int
            func bytes(in range: Range<Int>) -> [UInt8]? {
                range.count > readable ? nil : range.map { $0 < movie.count ? movie[$0] : 0 }
            }
        }
        let movie = F.movie()
        for readable in [0, 16] {
            #expect(throws: MovieManifestSlot.Failure.unreadable) {
                try MovieManifestSlot(length: 1, in: Source(movie: movie, count: movie.count, readable: readable))
            }
        }
        let slot = try MovieManifestSlot(length: 1, in: MovieData(movie))
        #expect(throws: MovieManifestSlot.Failure.unreadable) {
            try slot.part(0..<movie.count, of: Source(movie: movie, count: movie.count, readable: 16))
        }
        let size = MovieManifestSlot.maximumMovieBox + 1
        let huge = F.ftyp + F.be(size, 4) + Array("moov".utf8)
        #expect(throws: MovieManifestSlot.Failure.unreadable) {
            try MovieManifestSlot(length: 1, in: Source(movie: huge, count: F.ftyp.count + size, readable: 16))
        }
    }

    /// Any changed or cut movie is refused or gives a file of the right length; nothing crashes.
    @Test func changedMoviesNeverCrash() throws {
        var random = SeededGenerator(state: 22)
        let movies = [F.movie(), F.movie(width: 8, isLarge: true, startsWithMovieBox: true)]
        for round in 0..<4000 {
            var movie = movies[round % 2]
            for _ in 0..<Int.random(in: 1...4, using: &random) {
                movie[Int.random(in: 0..<movie.count, using: &random)] = [0, 1, 8, 0x7F, 0xFF, UInt8.random(in: 0...255, using: &random)]
                    .randomElement(using: &random)!
            }
            if round % 5 == 0 { movie.removeLast(Int.random(in: 1..<movie.count, using: &random)) }
            guard let slot = try? MovieManifestSlot(length: 64, in: MovieData(movie)) else { continue }
            #expect(slot.movieBox.count == slot.movedMovieBox.count)
            #expect(slot.moved(0..<movie.count, movie).count == movie.count)
        }
    }
}
