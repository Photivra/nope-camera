import Foundation

/// Search in Help: a scan of the manual in memory, with no index, database or network
/// (`docs/design/manual-1.1.md`, sections 4 and 20.3).
///
/// Stability: stable since 1.2.
///
/// The rule is Settings search's, so the two never disagree: the search is split into words; a
/// topic matches when it has every word, ignoring case and diacritics; when no topic has every
/// word, a topic with any word matches. A topic ranks at the best place that holds any of the
/// words (``Match``). Results are ordered by that place,
/// then by the order of the groups, and topics whose feature this device lacks come after all
/// others. A topic is listed once, at its best match.
///
/// It is a pure function of the text and the manual: nothing of a search is stored, logged or
/// given to the system (section 4.4).
///
/// ```swift
/// let results = ManualSearch.results(for: "raw", in: manual, lacking: ["offersAstro"])
/// results.first?.topic  // "shoot-raw"
/// ```
public enum ManualSearch {
    /// The longest line under a result, in characters, not counting the "…" marks: a text
    /// match's sentence is cut at a word to fit (20.3).
    public static let lineLimit = 120

    /// Where a topic matched, best first.
    public enum Match: Int, Comparable, Sendable {
        /// In the title.
        case title
        /// In an A to Z entry or a keyword.
        case entry
        /// In a heading.
        case heading
        /// In the text: a paragraph, step, bullet, note or caption.
        case text

        /// Orders matches best first.
        ///
        /// - Parameters:
        ///   - lhs: A match.
        ///   - rhs: Another match.
        public static func < (lhs: Match, rhs: Match) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    /// One topic a search found.
    public struct Result: Equatable, Sendable, Identifiable {
        /// The topic.
        public let topic: ManualTopicID

        /// Where it matched.
        public let match: Match

        /// The line under the title: the summary for a title, entry or keyword match, the
        /// heading for a heading match, and the sentence that holds the match, cut to
        /// ``lineLimit``, for a text match.
        public let line: String

        /// The heading the result opens the topic at, or `nil` for its top: the entry's heading,
        /// the heading that matched, or the heading above the sentence that matched.
        public let anchor: String?

        /// Whether the topic's feature is one this device lacks.
        public let lacksFeature: Bool

        /// Creates a result.
        ///
        /// - Parameters:
        ///   - topic: The topic.
        ///   - match: Where it matched.
        ///   - line: The line under its title.
        ///   - anchor: The heading it opens at, or `nil`.
        ///   - lacksFeature: Whether the device lacks its feature.
        public init(topic: ManualTopicID, match: Match, line: String, anchor: String?, lacksFeature: Bool) {
            self.topic = topic
            self.match = match
            self.line = line
            self.anchor = anchor
            self.lacksFeature = lacksFeature
        }

        /// The topic, which a result lists once.
        public var id: ManualTopicID { topic }
    }

    /// A text a topic can match in, with where it is: worked out once for each topic when the
    /// manual is decoded (``Manual``), so a search is one scan of these.
    struct Candidate: Equatable, Sendable {
        /// The text.
        let text: String
        /// Where in the topic it is.
        let match: Match
        /// The heading it opens at.
        let anchor: String?
        /// Whether the line under the result is the summary rather than this text.
        let showsSummary: Bool

        /// Creates a candidate.
        ///
        /// - Parameters:
        ///   - text: The text.
        ///   - match: Where in the topic it is.
        ///   - anchor: The heading it opens at.
        ///   - showsSummary: Whether the line under the result is the summary rather than this text.
        init(text: String, match: Match, anchor: String?, showsSummary: Bool) {
            self.text = text
            self.match = match
            self.anchor = anchor
            self.showsSummary = showsSummary
        }
    }

    /// The words of a search, split at white space.
    ///
    /// - Parameter query: The search text.
    /// - Returns: Its words; none for empty text or spaces only, which search nothing.
    public static func words(of query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// Where a word is in a text, ignoring case and diacritics as the system's standard search
    /// does (`localizedStandardContains`).
    ///
    /// - Parameters:
    ///   - word: The word.
    ///   - text: The text.
    /// - Returns: The first place it is, or `nil`.
    public static func range(of word: String, in text: String) -> Range<String.Index>? {
        text.range(of: word, options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    /// Every place any of the words is in a text, in order, for drawing the matches in the
    /// semibold weight.
    ///
    /// - Parameters:
    ///   - words: The words of the search.
    ///   - text: A title or a result's line.
    /// - Returns: The ranges, sorted by where they start; they may overlap.
    public static func matchRanges(of words: [String], in text: String) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        for word in words {
            var searchStart = text.startIndex
            while let found = text.range(
                of: word, options: [.caseInsensitive, .diacriticInsensitive], range: searchStart..<text.endIndex,
                locale: .current)
            {
                ranges.append(found)
                searchStart = found.upperBound
            }
        }
        return ranges.sorted { $0.lowerBound < $1.lowerBound }
    }

    /// The topics a search finds, best first.
    ///
    /// - Parameters:
    ///   - query: The search text.
    ///   - manual: The manual.
    ///   - lacking: The device capabilities this device lacks (property names of Settings
    ///     search's availability, as a topic's ``Manual/Topic/needs`` names them).
    /// - Returns: The results; none for a search of no words.
    public static func results(for query: String, in manual: Manual, lacking: Set<String> = []) -> [Result] {
        let words = words(of: query)
        guard !words.isEmpty else { return [] }
        for requiresAll in [true, false] {
            let found = zip(manual.topics, manual.searchCandidates).compactMap { topic, candidates in
                result(for: topic, candidates: candidates, words: words, requiresAll: requiresAll, lacking: lacking)
            }
            if !found.isEmpty {
                return found.sorted { lhs, rhs in
                    if lhs.lacksFeature != rhs.lacksFeature { return rhs.lacksFeature }
                    if lhs.match != rhs.match { return lhs.match < rhs.match }
                    return manual.position(of: lhs.topic) < manual.position(of: rhs.topic)
                }
            }
        }
        return []
    }

    /// Every text of a topic that search reads, best place first: the title, its A to Z entries
    /// and keywords, its headings, then each sentence of its body.
    ///
    /// - Parameters:
    ///   - topic: The topic.
    ///   - entries: The topic's A to Z entries.
    /// - Returns: The candidates.
    static func candidates(of topic: Manual.Topic, entries: [Manual.IndexEntry]) -> [Candidate] {
        var candidates = [Candidate(text: topic.title, match: .title, anchor: nil, showsSummary: true)]
        candidates += entries.map {
            Candidate(text: $0.entry, match: .entry, anchor: $0.anchor, showsSummary: true)
        }
        candidates += topic.keywords.map { Candidate(text: $0, match: .entry, anchor: nil, showsSummary: true) }
        var anchor: String?
        var body: [Candidate] = []
        for block in topic.blocks {
            if case .heading(let text, let headingAnchor) = block {
                anchor = headingAnchor
                candidates.append(Candidate(text: text, match: .heading, anchor: headingAnchor, showsSummary: false))
            } else {
                body += sentences(of: block).map { Candidate(text: $0, match: .text, anchor: anchor, showsSummary: false) }
            }
        }
        return candidates + body
    }

    /// The sentences of a body block that a text match's line can show: a paragraph, a note,
    /// each step's paragraphs and captions, each bullet, a caption.
    ///
    /// - Parameter block: A block that isn't a heading.
    /// - Returns: Its texts.
    private static func sentences(of block: Manual.Block) -> [String] {
        switch block {
        case .steps(let items): items.flatMap { $0.flatMap(sentences(of:)) }
        case .bullets(let items): items.map(Manual.Span.text(of:))
        default: [block.text]
        }
    }

    /// The topic's result, if it matches.
    ///
    /// - Parameters:
    ///   - topic: The topic.
    ///   - candidates: Its texts.
    ///   - words: The words of the search.
    ///   - requiresAll: Whether the topic must have every word; otherwise any one is enough.
    ///   - lacking: The capabilities this device lacks.
    /// - Returns: The result, or `nil` when the topic doesn't match.
    private static func result(
        for topic: Manual.Topic, candidates: [Candidate], words: [String], requiresAll: Bool, lacking: Set<String>
    ) -> Result? {
        let holds = { (candidate: Candidate, word: String) in range(of: word, in: candidate.text) != nil }
        let holding = candidates.filter { candidate in words.contains { holds(candidate, $0) } }
        // The best place that holds any of the words: candidates are in the order of the matches,
        // best first.
        guard let best = holding.first else { return nil }
        if requiresAll {
            guard words.allSatisfy({ word in holding.contains { holds($0, word) } }) else { return nil }
        }
        let line: String
        if best.showsSummary {
            line = topic.summary
        } else if best.match == .heading {
            line = best.text
        } else {
            // The first match in the sentence; it holds at least one word.
            line = excerpt(of: best.text, around: matchRanges(of: words, in: best.text)[0])
        }
        return Result(
            topic: topic.id, match: best.match, line: line, anchor: best.anchor,
            lacksFeature: topic.needs.map(lacking.contains) ?? false)
    }

    /// A sentence cut at words to at most ``lineLimit`` characters around a match, with "…"
    /// where it was cut (20.3). A sentence that fits is returned whole.
    ///
    /// - Parameters:
    ///   - text: The sentence.
    ///   - match: Where the match is in it.
    ///   - limit: The most characters kept, not counting the "…" marks.
    /// - Returns: The line.
    public static func excerpt(of text: String, around match: Range<String.Index>, limit: Int = lineLimit) -> String {
        let characters = Array(text)
        guard characters.count > limit else { return text }
        let matchStart = text.distance(from: text.startIndex, to: match.lowerBound)
        let matchEnd = text.distance(from: text.startIndex, to: match.upperBound)
        // A third of the room before the match, the rest after it, inside the sentence.
        var start = min(max(0, matchStart - (limit - (matchEnd - matchStart)) / 3), characters.count - limit)
        var end = start + limit
        // Cut at a space: after the first space before the match, and at the last space after it.
        if start > 0, let space = characters[start..<max(start, matchStart)].firstIndex(of: " ") {
            start = space + 1
        }
        if end < characters.count, let space = characters[min(max(matchEnd, start), end)..<end].lastIndex(of: " ") {
            end = space
        }
        return (start > 0 ? "…" : "") + String(characters[start..<end]) + (end < characters.count ? "…" : "")
    }
}
