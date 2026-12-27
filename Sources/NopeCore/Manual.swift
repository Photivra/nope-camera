import Foundation

/// The user manual, Help in the app: the groups, the topics, the A to Z and the help map, decoded
/// from the one file the app bundles (`docs/design/manual-1.1.md`, sections 8.4 and 9).
///
/// Stability: stable since 1.2.
///
/// `scripts/build-manual.py` writes that file from `manual/`, in format 2
/// (`manual/FORMAT.md`, "The app's file"); the interface decodes it once with
/// ``decode(from:)`` and keeps it while the app runs. The model holds no interface: an interface
/// draws ``Topic/blocks`` with its own views, and searches with ``ManualSearch``. Nothing here
/// reads the network or stores anything (AGENTS.md, rule 4).
///
/// ```swift
/// let manual = try Manual.decode(from: data)
/// let firstGroup = manual.groups[0]
/// let titles = firstGroup.topics.compactMap { manual.topic($0)?.title }
/// ```
public struct Manual: Decodable, Equatable, Sendable {
    /// The only format of the file this version reads (`manual/FORMAT.md`).
    public static let format = 2

    /// The catalog language the file was built for, such as `en`.
    public let language: String

    /// The task groups, in order, each with at least one topic.
    public let groups: [Group]

    /// The A to Z, sorted as the build sorts it (ignoring case and diacritics).
    public let index: [IndexEntry]

    /// Each screen identifier (`settings.formats`, `sheet.manualTools`, `screen.comparison`) and the
    /// topic its "?" or Learn More opens. A screen whose topic is not in the file is not here.
    public let helpMap: [String: ManualTopicID]

    /// The topics, in the order of the groups.
    public let topics: [Topic]

    /// The topics by identifier.
    private let topicsByID: [ManualTopicID: Topic]

    /// Each topic's place in the order of the groups, for sorting.
    private let order: [ManualTopicID: Int]

    /// Each topic's texts that search reads, in the order of ``topics``, worked out once when the
    /// file is decoded (``ManualSearch``).
    let searchCandidates: [[ManualSearch.Candidate]]

    /// A task group of the home page (`docs/design/manual-1.1.md`, section 3.2).
    public struct Group: Decodable, Equatable, Sendable, Identifiable {
        /// The group's stable identifier, such as `saving`.
        public let id: String

        /// The group's title, in the words of a task: "Choose what gets saved".
        public let title: String

        /// The second line of the group's row, its examples; empty for Start here.
        public let subtitle: String

        /// The group's topics, in order.
        public let topics: [ManualTopicID]

        /// Creates a group.
        ///
        /// - Parameters:
        ///   - id: The group's identifier.
        ///   - title: Its title.
        ///   - subtitle: Its row's second line.
        ///   - topics: Its topics, in order.
        public init(id: String, title: String, subtitle: String, topics: [ManualTopicID]) {
            self.id = id
            self.title = title
            self.subtitle = subtitle
            self.topics = topics
        }
    }

    /// One topic.
    public struct Topic: Decodable, Equatable, Sendable, Identifiable {
        /// The topic's identifier.
        public let id: ManualTopicID

        /// The title: the navigation title, the row's first line and the search result's title.
        public let title: String

        /// The one-line summary: under the title in lists and search results.
        public let summary: String

        /// The identifier of the topic's group.
        public let group: String

        /// Words people search with that the app doesn't use.
        public let keywords: [String]

        /// The `SettingsID` raw values the topic documents, in its header's order.
        public let settings: [String]

        /// The camera controls, Q tiles, drive modes, Siri actions and watch statuses the topic
        /// documents, by their identifiers.
        public let controls: [String]

        /// The screens whose "?" or Learn More open the topic.
        public let screens: [String]

        /// The device capability the feature needs (a property name of Settings search's
        /// availability, such as `offersAstro`), or `nil` when every device has it.
        public let needs: String?

        /// The topics shown under Related, in order.
        public let related: [ManualTopicID]

        /// The topic's body.
        public let blocks: [Block]

        /// Creates a topic.
        ///
        /// - Parameters:
        ///   - id: The topic's identifier.
        ///   - title: Its title.
        ///   - summary: Its summary.
        ///   - group: Its group's identifier.
        ///   - keywords: Its keywords.
        ///   - settings: The settings it documents.
        ///   - controls: The controls it documents.
        ///   - screens: The screens it serves.
        ///   - needs: The capability it needs, or `nil`.
        ///   - related: Its related topics.
        ///   - blocks: Its body.
        public init(
            id: ManualTopicID, title: String, summary: String, group: String, keywords: [String] = [],
            settings: [String] = [], controls: [String] = [], screens: [String] = [], needs: String? = nil,
            related: [ManualTopicID] = [], blocks: [Block]
        ) {
            self.id = id
            self.title = title
            self.summary = summary
            self.group = group
            self.keywords = keywords
            self.settings = settings
            self.controls = controls
            self.screens = screens
            self.needs = needs
            self.related = related
            self.blocks = blocks
        }

        /// The keys of a topic in the file. Format 2 leaves out an empty list and a missing need.
        private enum CodingKeys: String, CodingKey {
            case id, title, summary, group, keywords, settings, controls, screens, needs, related, blocks
        }

        /// Decodes a topic; a list the file leaves out is empty.
        ///
        /// - Parameter decoder: The decoder.
        /// - Throws: `DecodingError` for a missing or mistyped field.
        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.init(
                id: try container.decode(ManualTopicID.self, forKey: .id),
                title: try container.decode(String.self, forKey: .title),
                summary: try container.decode(String.self, forKey: .summary),
                group: try container.decode(String.self, forKey: .group),
                keywords: try container.decodeIfPresent([String].self, forKey: .keywords) ?? [],
                settings: try container.decodeIfPresent([String].self, forKey: .settings) ?? [],
                controls: try container.decodeIfPresent([String].self, forKey: .controls) ?? [],
                screens: try container.decodeIfPresent([String].self, forKey: .screens) ?? [],
                needs: try container.decodeIfPresent(String.self, forKey: .needs),
                related: try container.decodeIfPresent([ManualTopicID].self, forKey: .related) ?? [],
                blocks: try container.decode([Block].self, forKey: .blocks))
        }

        /// The headings of the topic's body, in order.
        public var headings: [(text: String, anchor: String)] {
            blocks.compactMap { block in
                if case .heading(let text, let anchor) = block { (text, anchor) } else { nil }
            }
        }

        /// The topic's text for search: its blocks' texts, one on each line
        /// (``Block/text``; `manual/FORMAT.md`, "Search text").
        public var text: String {
            blocks.map(\.text).joined(separator: "\n")
        }
    }

    /// A piece of a topic's body, in the order it is drawn (`manual/FORMAT.md`, "blocks").
    public indirect enum Block: Decodable, Equatable, Sendable {
        /// A heading, with the anchor a link or search result opens the topic at.
        case heading(text: String, anchor: String)
        /// A paragraph.
        case paragraph([Span])
        /// A note: its first span is the bold label, such as "Good to know.".
        case note([Span])
        /// Numbered steps; each step is a paragraph, then paragraphs and figures.
        case steps([[Block]])
        /// A bulleted list; each item is a sentence of spans.
        case bullets([[Span]])
        /// A picture with its alternative text and caption.
        case figure(Figure)

        /// The block's text for search, by the rule both the app and the site use
        /// (`block_text` in `scripts/manual_tool.py`): a heading's text, a figure's caption (its
        /// alternative text isn't searched), a sentence's spans with nothing added, and the
        /// items of a list one on each line.
        public var text: String {
            switch self {
            case .heading(let text, _): text
            case .paragraph(let spans), .note(let spans): Span.text(of: spans)
            case .steps(let items): items.map { $0.map(\.text).joined(separator: "\n") }.joined(separator: "\n")
            case .bullets(let items): items.map(Span.text(of:)).joined(separator: "\n")
            case .figure(let figure): figure.caption
            }
        }

        /// The keys of a block in the file.
        private enum CodingKeys: String, CodingKey {
            case type, text, anchor, spans, items, blocks, shot, image, alt, caption
        }

        /// The key of a list item in the file.
        private enum ItemKeys: String, CodingKey {
            case blocks, spans
        }

        /// Decodes a block by its `type`.
        ///
        /// - Parameter decoder: The decoder.
        /// - Throws: `DecodingError.dataCorrupted` for a type this version doesn't know, and
        ///   `DecodingError` for a missing or mistyped field.
        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let type = try container.decode(String.self, forKey: .type)
            switch type {
            case "heading":
                self = .heading(
                    text: try container.decode(String.self, forKey: .text),
                    anchor: try container.decode(String.self, forKey: .anchor))
            case "paragraph":
                // A paragraph of plain words is its `text` (format 2).
                if let text = try container.decodeIfPresent(String.self, forKey: .text) {
                    self = .paragraph([Span(text: text)])
                } else {
                    self = .paragraph(try container.decode([Span].self, forKey: .spans))
                }
            case "note":
                self = .note(try container.decode([Span].self, forKey: .spans))
            case "steps":
                var items = try container.nestedUnkeyedContainer(forKey: .items)
                var steps: [[Block]] = []
                while !items.isAtEnd {
                    steps.append(try items.nestedContainer(keyedBy: ItemKeys.self).decode([Block].self, forKey: .blocks))
                }
                self = .steps(steps)
            case "bullets":
                var items = try container.nestedUnkeyedContainer(forKey: .items)
                var bullets: [[Span]] = []
                while !items.isAtEnd {
                    bullets.append(try items.nestedContainer(keyedBy: ItemKeys.self).decode([Span].self, forKey: .spans))
                }
                self = .bullets(bullets)
            case "figure":
                self = .figure(
                    Figure(
                        shot: try container.decode(String.self, forKey: .shot),
                        image: try container.decode(String.self, forKey: .image),
                        alt: try container.decode(String.self, forKey: .alt),
                        caption: try container.decode(String.self, forKey: .caption)))
            default:
                throw DecodingError.dataCorruptedError(
                    forKey: .type, in: container, debugDescription: "Unknown block type \(type)")
            }
        }
    }

    /// A run of text in a sentence, plain, in the semibold weight, or a link.
    public struct Span: Decodable, Equatable, Sendable {
        /// The words.
        public let text: String

        /// Whether the words are in the semibold weight (an interface name, a note's label).
        public let strong: Bool

        /// The topic the words link to, or `nil`.
        public let topic: ManualTopicID?

        /// The heading of ``topic`` the link opens at, or `nil` for its top.
        public let anchor: String?

        /// The `SettingsID` raw value of the setting the words open, or `nil`.
        public let setting: String?

        /// The keys of a span in the file.
        private enum CodingKeys: String, CodingKey {
            case text, strong, topic, anchor, setting
        }

        /// Creates a span.
        ///
        /// - Parameters:
        ///   - text: The words.
        ///   - strong: Whether they are in the semibold weight.
        ///   - topic: The topic they link to, or `nil`.
        ///   - anchor: The heading of that topic, or `nil`.
        ///   - setting: The setting they open, or `nil`.
        public init(
            text: String, strong: Bool = false, topic: ManualTopicID? = nil, anchor: String? = nil, setting: String? = nil
        ) {
            self.text = text
            self.strong = strong
            self.topic = topic
            self.anchor = anchor
            self.setting = setting
        }

        /// Decodes a span: a plain string for words alone (format 2), or an object whose `strong`
        /// is absent when it is false.
        ///
        /// - Parameter decoder: The decoder.
        /// - Throws: `DecodingError` for a missing text or a mistyped field.
        public init(from decoder: any Decoder) throws {
            if let text = try? decoder.singleValueContainer().decode(String.self) {
                self.init(text: text)
                return
            }
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.init(
                text: try container.decode(String.self, forKey: .text),
                strong: try container.decodeIfPresent(Bool.self, forKey: .strong) ?? false,
                topic: try container.decodeIfPresent(ManualTopicID.self, forKey: .topic),
                anchor: try container.decodeIfPresent(String.self, forKey: .anchor),
                setting: try container.decodeIfPresent(String.self, forKey: .setting))
        }

        /// The words of a sentence, joined with nothing added.
        ///
        /// - Parameter spans: The sentence.
        /// - Returns: Its text.
        public static func text(of spans: [Span]) -> String {
            spans.map(\.text).joined()
        }
    }

    /// A picture of a topic.
    public struct Figure: Equatable, Sendable {
        /// The picture's name in `manual/shots.json`.
        public let shot: String

        /// The picture's file in the app's `images/` folder, such as `camera-lens-row.heic`.
        public let image: String

        /// The alternative text, which VoiceOver reads in its place.
        public let alt: String

        /// The caption under the picture.
        public let caption: String

        /// Creates a figure.
        ///
        /// - Parameters:
        ///   - shot: The picture's name.
        ///   - image: Its file.
        ///   - alt: Its alternative text.
        ///   - caption: Its caption.
        public init(shot: String, image: String, alt: String, caption: String) {
            self.shot = shot
            self.image = image
            self.alt = alt
            self.caption = caption
        }
    }

    /// An entry of the A to Z: a feature, setting or term, and the topic that covers it.
    public struct IndexEntry: Decodable, Equatable, Sendable {
        /// The entry's words, such as "Color Space".
        public let entry: String

        /// The topic it opens.
        public let topic: ManualTopicID

        /// The heading it opens the topic at, or `nil` for the top.
        public let anchor: String?

        /// Whether the entry is a word the app doesn't use ("DNG" for RAW), shown as "See …".
        public let see: Bool

        /// The identifier of the setting or control the entry names, such as
        /// `settings.fastShutter`, or `nil`.
        public let id: String?

        /// The keys of an entry in the file.
        private enum CodingKeys: String, CodingKey {
            case entry, topic, anchor, see, id
        }

        /// Decodes an entry; `see` is absent when it is false.
        ///
        /// - Parameter decoder: The decoder.
        /// - Throws: `DecodingError` for a missing or mistyped field.
        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            entry = try container.decode(String.self, forKey: .entry)
            topic = try container.decode(ManualTopicID.self, forKey: .topic)
            anchor = try container.decodeIfPresent(String.self, forKey: .anchor)
            see = try container.decodeIfPresent(Bool.self, forKey: .see) ?? false
            id = try container.decodeIfPresent(String.self, forKey: .id)
        }
    }

    /// Why the file couldn't be read as a manual.
    public enum FileError: Error, Equatable {
        /// The file is in a format this version doesn't read.
        case unsupportedFormat(Int)
    }

    /// The keys of the file's top level.
    private enum CodingKeys: String, CodingKey {
        case format, language, groups, index, helpMap, topics
    }

    /// Decodes the manual's file.
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: ``FileError/unsupportedFormat(_:)`` for a file of another format, and
    ///   `DecodingError` for a file that isn't a manual.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let format = try container.decode(Int.self, forKey: .format)
        guard format == Self.format else { throw FileError.unsupportedFormat(format) }
        language = try container.decode(String.self, forKey: .language)
        groups = try container.decode([Group].self, forKey: .groups)
        index = try container.decode([IndexEntry].self, forKey: .index)
        helpMap = try container.decode([String: ManualTopicID].self, forKey: .helpMap)
        topics = try container.decode([Topic].self, forKey: .topics)
        // The build writes each topic once; a repeated one keeps its first place.
        topicsByID = Dictionary(topics.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let ordered = groups.flatMap(\.topics)
        order = Dictionary(ordered.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        let entries = Dictionary(grouping: index, by: \.topic)
        searchCandidates = topics.map { ManualSearch.candidates(of: $0, entries: entries[$0.id] ?? []) }
    }

    /// Decodes the manual from the bundled file's bytes.
    ///
    /// - Parameter data: The contents of `manual.json`.
    /// - Returns: The manual.
    /// - Throws: ``FileError/unsupportedFormat(_:)`` for another format, and `DecodingError` for
    ///   anything that isn't a manual file.
    public static func decode(from data: Data) throws -> Manual {
        try JSONDecoder().decode(Manual.self, from: data)
    }

    /// A topic.
    ///
    /// - Parameter id: The topic's identifier.
    /// - Returns: The topic, or `nil` when it is not in this file (a gate is pending, or the
    ///   identifier is unknown).
    public func topic(_ id: ManualTopicID) -> Topic? {
        topicsByID[id]
    }

    /// A group.
    ///
    /// - Parameter id: The group's identifier.
    /// - Returns: The group, or `nil` when it is not in this file.
    public func group(_ id: String) -> Group? {
        groups.first { $0.id == id }
    }

    /// The topic a screen's "?" or Learn More opens (`docs/design/manual-1.1.md`, 20.4).
    ///
    /// - Parameter screen: The screen's identifier, such as `settings.fastShutter`.
    /// - Returns: The topic, or `nil` when the screen has none in this file, so that no control
    ///   is drawn for it.
    public func topic(forScreen screen: String) -> Topic? {
        helpMap[screen].flatMap(topic(_:))
    }

    /// The A to Z entries that open a topic, in the A to Z's order.
    ///
    /// - Parameter id: The topic.
    /// - Returns: Its entries.
    public func entries(for id: ManualTopicID) -> [IndexEntry] {
        index.filter { $0.topic == id }
    }

    /// A topic's place in the order of the groups, for sorting; topics in no group come last.
    ///
    /// - Parameter id: The topic.
    /// - Returns: Its place, from 0.
    public func position(of id: ManualTopicID) -> Int {
        order[id] ?? Int.max
    }
}
