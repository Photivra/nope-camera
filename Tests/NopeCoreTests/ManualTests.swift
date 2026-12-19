import Foundation
import Testing

@testable import NopeCore

/// The manual's model (`docs/design/manual-1.1.md`, 8.4 and 20.7): the committed file decodes;
/// every block type decodes; a topic's search text follows the rule of `manual/FORMAT.md`; the
/// lookups and the identifiers.
struct ManualTests {
    @Test func theCommittedFileDecodes() throws {
        let manual = try Manual.decode(from: Data(contentsOf: ManualFixture.committedFile))
        #expect(manual.language == "en")
        #expect(!manual.topics.isEmpty)
        // Every group's topics are in the file, in the file's order of topics.
        #expect(manual.groups.flatMap(\.topics) == manual.topics.map(\.id))
        for topic in manual.topics {
            #expect(manual.group(topic.group)?.topics.contains(topic.id) == true, "\(topic.id) is in its group")
            #expect(topic.related.allSatisfy { manual.topic($0) != nil }, "\(topic.id)'s related topics are in the file")
        }
        for entry in manual.index {
            let topic = try #require(manual.topic(entry.topic), "the A to Z entry \(entry.entry) opens a topic")
            if let anchor = entry.anchor { #expect(topic.headings.contains { $0.anchor == anchor }) }
        }
        for (screen, id) in manual.helpMap {
            #expect(manual.topic(forScreen: screen)?.id == id)
        }
    }

    @Test func everyBlockTypeDecodes() throws {
        let manual = try ManualFixture.everyBlockManual
        let alpha = try #require(manual.topic("alpha"))
        #expect(alpha.settings == ["settings.formats"])
        #expect(alpha.needs == nil)
        // Lists the file leaves out are empty (format 2).
        #expect(alpha.controls.isEmpty && alpha.screens.isEmpty && alpha.keywords.isEmpty && alpha.related.isEmpty)
        #expect(alpha.summary == "A summary.")
        let figure = Manual.Figure(
            shot: "pic", image: "pic.heic", alt: "The alternative text of the picture.", caption: "The caption.")
        #expect(
            alpha.blocks == [
                .paragraph([
                    Manual.Span(text: "Open "), Manual.Span(text: "Formats", strong: true), Manual.Span(text: " or see "),
                    Manual.Span(text: "Beta", topic: "beta", anchor: "more"), Manual.Span(text: " and "),
                    Manual.Span(text: "Settings", setting: "settings.formats"), Manual.Span(text: "."),
                ]),
                .heading(text: "How to do it", anchor: "how"),
                .steps([[.paragraph([Manual.Span(text: "First step.")]), .figure(figure)], [.paragraph([Manual.Span(text: "Second step.")])]]),
                .note([Manual.Span(text: "Good to know.", strong: true), Manual.Span(text: " A note.")]),
                .bullets([[Manual.Span(text: "One bullet.")], [Manual.Span(text: "Two "), Manual.Span(text: "bullet", strong: true)]]),
                .figure(
                    Manual.Figure(
                        shot: "pic2", image: "pic2.heic", alt: "Another picture's alternative text.", caption: "Another caption.")),
            ])
        #expect(alpha.headings.map(\.anchor) == ["how"])
        #expect(alpha.headings.map(\.text) == ["How to do it"])
        let group = try #require(manual.group("g"))
        #expect(group.title == "Group g" && group.subtitle == "Examples" && group.id == "g")
        #expect(manual.index.map(\.see) == [false, true])
        #expect(manual.index.map(\.id) == ["settings.formats", nil])
        #expect(manual.index.map(\.anchor) == [nil, "how"])
    }

    /// A topic that leaves out its settings has none (format 2 leaves out an empty list).
    @Test func aTopicWithoutSettingsHasNone() throws {
        let json = #"{"id":"plain","title":"Plain","summary":"A summary.","group":"g","needs":null,"blocks":[]}"#
        let topic = try JSONDecoder().decode(Manual.Topic.self, from: Data(json.utf8))
        #expect(topic.settings.isEmpty)
        #expect(topic.id == "plain")
    }

    /// The text of the fixture's topic by the rule of `manual/FORMAT.md` ("Search text"), the
    /// same as `block_text` in `scripts/manual_tool.py` gives for these blocks: a heading's text,
    /// a figure's caption (not its alternative text), spans joined with nothing added, the items
    /// of a list one on each line.
    @Test func theSearchTextFollowsTheFormatsRule() throws {
        let alpha = try #require(try ManualFixture.everyBlockManual.topic("alpha"))
        #expect(
            alpha.text == """
                Open Formats or see Beta and Settings.
                How to do it
                First step.
                The caption.
                Second step.
                Good to know. A note.
                One bullet.
                Two bullet
                Another caption.
                """)
        #expect(!alpha.text.contains("alternative text"))
    }

    @Test func lookups() throws {
        let manual = try ManualFixture.everyBlockManual
        #expect(manual.topic("missing") == nil)
        #expect(manual.group("missing") == nil)
        #expect(manual.topic(forScreen: "settings.formats")?.id == "alpha")
        // A screen whose topic isn't in the file, and one that isn't in the map, draw no control.
        #expect(manual.topic(forScreen: "sheet.gone") == nil)
        #expect(manual.topic(forScreen: "sheet.none") == nil)
        #expect(manual.entries(for: "alpha").map(\.entry) == ["Alpha", "DNG"])
        #expect(manual.entries(for: "beta").isEmpty)
        #expect(manual.position(of: "alpha") == 0)
        #expect(manual.position(of: "beta") == 1)
        #expect(manual.position(of: "missing") == Int.max)
    }

    @Test func aRepeatedTopicKeepsItsFirstPlace() throws {
        let manual = try Manual.decode(
            from: ManualFixture.file(
                groups: [ManualFixture.group(topics: ["alpha", "beta", "alpha"])],
                topics: [
                    ManualFixture.topic("alpha", title: "First"), ManualFixture.topic("beta", title: "Beta"),
                    ManualFixture.topic("alpha", title: "Second"),
                ]))
        #expect(manual.topic("alpha")?.title == "First")
        #expect(manual.position(of: "alpha") == 0)
    }

    @Test func anotherFormatIsRefused() {
        #expect(throws: Manual.FileError.unsupportedFormat(1)) {
            try Manual.decode(from: ManualFixture.file(format: 1, groups: [], topics: []))
        }
    }

    @Test func anUnknownBlockIsRefused() {
        #expect(throws: DecodingError.self) {
            try Manual.decode(
                from: ManualFixture.file(
                    groups: [], topics: [ManualFixture.topic("a", title: "A", blocks: "[{\"type\":\"table\"}]")]))
        }
    }

    @Test func bytesThatArentAManualAreRefused() {
        #expect(throws: DecodingError.self) { try Manual.decode(from: Data("This is not a manual.".utf8)) }
    }

    @Test func topicIdentifiers() throws {
        let id: ManualTopicID = "shoot-raw"
        #expect(id.rawValue == "shoot-raw")
        #expect(id.description == "shoot-raw")
        #expect(ManualTopicID(rawValue: "a") < ManualTopicID(rawValue: "b"))
        let coded = try JSONEncoder().encode([id])
        #expect(String(decoding: coded, as: UTF8.self) == "[\"shoot-raw\"]")
        #expect(try JSONDecoder().decode([ManualTopicID].self, from: coded) == [id])
    }

    @Test func groupsAndTopicsCanBeMadeInCode() throws {
        let manual = try ManualFixture.everyBlockManual
        let alpha = try #require(manual.topic("alpha"))
        let made = Manual.Topic(
            id: alpha.id, title: alpha.title, summary: alpha.summary, group: alpha.group, keywords: alpha.keywords,
            settings: alpha.settings, controls: alpha.controls, screens: alpha.screens, needs: alpha.needs,
            related: alpha.related, blocks: alpha.blocks)
        #expect(made == alpha)
        let group = try #require(manual.group("g"))
        #expect(Manual.Group(id: group.id, title: group.title, subtitle: group.subtitle, topics: group.topics) == group)
    }

    @Test func helpScreens() {
        #expect(HelpScreen.allCases.allSatisfy { $0.rawValue.hasPrefix("screen.") })
        #expect(HelpScreen.allCases.filter(\.opensHelpHome) == [.guideLastPage])
        // The screens of the share step and summary (#132) and the Lock Screen notice (#134).
        #expect(HelpScreen.shareStep.rawValue == "screen.shareStep")
        #expect(HelpScreen.shareSummary.rawValue == "screen.shareSummary")
        #expect(HelpScreen.lockScreenNotice.rawValue == "screen.lockScreenNotice")
        #expect(Manual.format == 2)
    }
}
