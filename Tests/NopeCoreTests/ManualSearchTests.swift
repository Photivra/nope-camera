import Foundation
import Testing

@testable import NopeCore

/// Search in Help (`docs/design/manual-1.1.md`, 4.2 and 20.3): the words and the matching rule
/// Settings search uses, the order of the matches, the line under a result and its cut, where a
/// result opens, the topics a device lacks, and the time a search of the whole manual takes.
struct ManualSearchTests {
    /// A manual with one topic for each place a match can be.
    static func manual() throws -> Manual {
        typealias F = ManualFixture
        return try Manual.decode(
            from: F.file(
                groups: [F.group("a", topics: ["text", "heading", "entry", "keyword"]), F.group("b", topics: ["title", "lacking"])],
                index: ["{\"entry\":\"Shutter speed\",\"topic\":\"entry\",\"anchor\":\"speed\"}"],
                topics: [
                    F.topic(
                        "text", title: "Text match", summary: "Summary of text.", group: "a",
                        blocks: "[\(F.paragraph("Before any heading, zebra stripes.")),\(F.heading("First", "first")),"
                            + "{\"type\":\"steps\",\"items\":[{\"blocks\":[\(F.paragraph("A step about the crocodile."))]}]},"
                            + "{\"type\":\"bullets\",\"items\":[{\"spans\":[{\"text\":\"A bullet about the walrus.\"}]}]},"
                            + "{\"type\":\"figure\",\"shot\":\"s\",\"image\":\"s.heic\",\"alt\":\"Hidden giraffe.\",\"caption\":\"A caption about the okapi.\"}]"),
                    F.topic("heading", title: "Heading match", summary: "Summary of heading.", group: "a",
                        blocks: "[\(F.heading("All about zebra", "zebra"))]"),
                    F.topic("entry", title: "Entry match", summary: "Summary of entry.", group: "a"),
                    F.topic("keyword", title: "Keyword match", summary: "Summary of keyword.", group: "a", keywords: ["bokeh"]),
                    F.topic("title", title: "Zebra crossing", summary: "Summary of title.", group: "b"),
                    F.topic(
                        "lacking", title: "Zebra on Astro", summary: "Summary of lacking.", group: "b", needs: "offersAstro"),
                ]))
    }

    @Test func wordsAreSplitAtWhiteSpace() {
        #expect(ManualSearch.words(of: "  shoot \t raw\n") == ["shoot", "raw"])
        #expect(ManualSearch.words(of: "   ").isEmpty)
        #expect(ManualSearch.words(of: "").isEmpty)
    }

    @Test func anEmptySearchOrSpacesFindNothing() throws {
        let manual = try Self.manual()
        #expect(ManualSearch.results(for: "", in: manual).isEmpty)
        #expect(ManualSearch.results(for: "    ", in: manual).isEmpty)
        #expect(ManualSearch.results(for: "nothingmatchesthis", in: manual).isEmpty)
    }

    @Test func aTitleMatchComesFirstThenAHeadingThenText() throws {
        let results = ManualSearch.results(for: "zebra", in: try Self.manual())
        // Within one place, the order of the groups and their topics.
        #expect(results.map(\.topic) == ["title", "lacking", "heading", "text"].map(ManualTopicID.init(rawValue:)))
        #expect(results.map(\.match) == [.title, .title, .heading, .text])
        // A title match shows the summary and opens at the top.
        #expect(results[0].line == "Summary of title.")
        #expect(results[0].anchor == nil)
        // A heading match shows the heading and opens there.
        #expect(results[2].line == "All about zebra")
        #expect(results[2].anchor == "zebra")
        // A text match before any heading opens at the top.
        #expect(results[3].line == "Before any heading, zebra stripes.")
        #expect(results[3].anchor == nil)
    }

    @Test func theTopicsADeviceLacksComeLast() throws {
        let manual = try Self.manual()
        let lacking = ManualSearch.results(for: "zebra", in: manual, lacking: ["offersAstro"])
        #expect(lacking.map(\.topic).last == "lacking")
        #expect(lacking.last?.lacksFeature == true)
        #expect(lacking.first?.lacksFeature == false)
        // With the capability, the topic takes its place among the title matches.
        let offered = ManualSearch.results(for: "zebra", in: manual, lacking: ["offersPhotoSize"])
        #expect(offered.map(\.topic) == ["title", "lacking", "heading", "text"].map(ManualTopicID.init(rawValue:)))
        #expect(offered.allSatisfy { !$0.lacksFeature })
    }

    @Test func entriesAndKeywordsShowTheSummary() throws {
        let manual = try Self.manual()
        let entry = try #require(ManualSearch.results(for: "shutter speed", in: manual).first)
        #expect(entry.topic == "entry")
        #expect(entry.match == .entry)
        #expect(entry.line == "Summary of entry.")
        #expect(entry.anchor == "speed")
        let keyword = try #require(ManualSearch.results(for: "BOKEH", in: manual).first)
        #expect(keyword.topic == "keyword")
        #expect(keyword.match == .entry)
        #expect(keyword.anchor == nil)
    }

    @Test func stepsBulletsAndCaptionsAreSearchedButNotAlternativeText() throws {
        let manual = try Self.manual()
        let step = try #require(ManualSearch.results(for: "crocodile", in: manual).first)
        #expect(step.line == "A step about the crocodile.")
        #expect(step.anchor == "first")
        #expect(ManualSearch.results(for: "walrus", in: manual).first?.line == "A bullet about the walrus.")
        #expect(ManualSearch.results(for: "okapi", in: manual).first?.line == "A caption about the okapi.")
        #expect(ManualSearch.results(for: "giraffe", in: manual).isEmpty)
    }

    @Test func caseAndDiacriticsAreIgnored() throws {
        let manual = try Self.manual()
        #expect(ManualSearch.results(for: "ZÉBRA", in: manual).count == 4)
        #expect(ManualSearch.range(of: "é", in: "Cafe") != nil)
        #expect(ManualSearch.range(of: "x", in: "Cafe") == nil)
    }

    @Test func everyWordFirstThenAnyWord() throws {
        let manual = try Self.manual()
        // Only Text match has both words, in two of its sentences: it alone is listed, at its best
        // place holding any of them.
        let both = ManualSearch.results(for: "crocodile walrus", in: manual)
        #expect(both.map(\.topic) == ["text"])
        #expect(both[0].line == "A step about the crocodile.")
        // "zebra crossing": one text holds both, so that text is the match.
        #expect(ManualSearch.results(for: "zebra crossing", in: manual).map(\.topic) == ["title"])
        // No topic has both words: each topic with either is listed.
        let either = ManualSearch.results(for: "bokeh okapi", in: manual)
        #expect(Set(either.map(\.topic)) == ["keyword", "text"])
        #expect(either.map(\.match) == [.entry, .text])
    }

    @Test func topicsInNoGroupSortLast() throws {
        let manual = try Manual.decode(
            from: ManualFixture.file(
                groups: [ManualFixture.group(topics: ["b"])],
                topics: [ManualFixture.topic("a", title: "Owl one"), ManualFixture.topic("b", title: "Owl two")]))
        #expect(ManualSearch.results(for: "owl", in: manual).map(\.topic) == ["b", "a"])
    }

    @Test func matchesAreFoundEveryTimeTheyOccur() {
        let text = "Raw and RAW, then a café and raw."
        let ranges = ManualSearch.matchRanges(of: ["raw", "cafe"], in: text)
        #expect(ranges.map { String(text[$0]) } == ["Raw", "RAW", "café", "raw"])
        #expect(ManualSearch.matchRanges(of: ["zzz"], in: text).isEmpty)
    }

    /// A long sentence and where its word is.
    ///
    /// - Parameters:
    ///   - text: The sentence.
    ///   - word: The word.
    /// - Returns: The line.
    func excerpt(_ text: String, around word: String) throws -> String {
        ManualSearch.excerpt(of: text, around: try #require(text.range(of: word)))
    }

    @Test func aLongSentenceIsCutAtWordsAroundTheMatch() throws {
        let words = (1...40).map { "word\($0)" }
        let sentence = words.joined(separator: " ")
        #expect(sentence.count > ManualSearch.lineLimit)
        // Near the start: kept from the start, cut at a space at the end.
        let start = try excerpt(sentence, around: "word2 ")
        #expect(start.hasPrefix("word1 word2"))
        #expect(start.hasSuffix("…"))
        #expect(!start.hasPrefix("…"))
        #expect(start.count <= ManualSearch.lineLimit + 1)
        #expect(!start.dropLast().hasSuffix(" "))
        // In the middle: cut at both ends, at spaces, the match inside.
        let middle = try excerpt(sentence, around: "word20 ")
        #expect(middle.hasPrefix("…word"))
        #expect(middle.hasSuffix("…"))
        #expect(middle.contains("word20"))
        #expect(middle.count <= ManualSearch.lineLimit + 2)
        // Near the end: kept to the end.
        let end = try excerpt(sentence, around: "word40")
        #expect(end.hasPrefix("…"))
        #expect(end.hasSuffix("word40"))
        // A short sentence is whole.
        #expect(try excerpt("A short sentence.", around: "short") == "A short sentence.")
    }

    @Test func aSentenceWithNoSpacesIsCutWhereItMust() throws {
        let long = String(repeating: "a", count: 200) + "match" + String(repeating: "b", count: 200)
        let line = try excerpt(long, around: "match")
        #expect(line.hasPrefix("…") && line.hasSuffix("…"))
        #expect(line.count == ManualSearch.lineLimit + 2)
        #expect(line.contains("match"))
    }

    @Test func aMatchLongerThanTheLineIsKeptFromItsStart() throws {
        let match = String(repeating: "m", count: 150)
        let text = "Before " + match + " after the match."
        let line = ManualSearch.excerpt(of: text, around: try #require(text.range(of: match)), limit: 120)
        #expect(line.count <= 122)
    }

    @Test func aTextMatchWithAPlainLineShowsTheMatch() throws {
        let words = (1...40).map { "w\($0)" }.joined(separator: " ")
        let manual = try Manual.decode(
            from: ManualFixture.file(
                groups: [ManualFixture.group(topics: ["a"])],
                topics: [ManualFixture.topic("a", title: "A", blocks: "[\(ManualFixture.paragraph(words + " needle " + words))]")]))
        let result = try #require(ManualSearch.results(for: "needle", in: manual).first)
        #expect(result.line.contains("needle"))
        #expect(result.line.hasPrefix("…") && result.line.hasSuffix("…"))
        #expect(result.id == "a")
    }

    @Test func aTopicRanksAtItsBestPlaceHoldingAnyWord() throws {
        let manual = try Manual.decode(
            from: ManualFixture.file(
                groups: [ManualFixture.group(topics: ["a"])],
                topics: [
                    ManualFixture.topic(
                        "a", title: "Heron", blocks: "[\(ManualFixture.paragraph("A heron and a stork stand in the water."))]")
                ]))
        // The paragraph holds both words, but the title holds one: the title is the better place.
        let result = try #require(ManualSearch.results(for: "heron stork", in: manual).first)
        #expect(result.match == .title)
        #expect(result.line == "A summary.")
    }

    @Test func matchesAreOrdered() {
        #expect(ManualSearch.Match.title < .entry)
        #expect(ManualSearch.Match.heading < .text)
        #expect(!(ManualSearch.Match.text < .title))
    }

    /// The manual's size for 1.1.0, about 13,000 words (design, 4.3), searched on the Simulator
    /// within 250 ms: a check that the scan is not grossly slow. The design's limit, 50 ms on the
    /// oldest supported iPhone, is a device check (docs/TESTING.md, "Help in the app"); the
    /// Simulator, with coverage counters and other runs on the Mac, is not that device.
    @Test func aSearchOfAManualOf13000WordsIsQuick() throws {
        let vocabulary = ["camera", "photo", "shutter", "exposure", "focus", "lens", "setting", "picture", "screen", "night"]
        let sentence = (0..<20).map { vocabulary[$0 % vocabulary.count] + "\($0)" }.joined(separator: " ")
        let blocks = (0..<8).map { ManualFixture.paragraph(sentence + " " + String($0)) }
        let topics = (0..<80).map { ManualFixture.topic("t\($0)", title: "Topic \($0)", blocks: "[\(blocks.joined(separator: ","))]") }
        let manual = try Manual.decode(
            from: ManualFixture.file(groups: [ManualFixture.group(topics: (0..<80).map { "t\($0)" })], topics: topics))
        let words = manual.topics.map { $0.text.split(whereSeparator: \.isWhitespace).count }.reduce(0, +)
        #expect(words >= 13_000)
        _ = ManualSearch.results(for: "shutter7 focus", in: manual)
        let clock = ContinuousClock()
        let times = (0..<5).map { _ in clock.measure { _ = ManualSearch.results(for: "exposure3 nothing", in: manual) } }
        #expect(times.sorted()[2] < .milliseconds(250))
    }
}
