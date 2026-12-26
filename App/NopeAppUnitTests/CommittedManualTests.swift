import Foundation
import NopeCore
import Testing

/// The app's committed manual, `App/NopeUIResources/Manual/en.lproj/manual.json`, decodes with
/// the package's ``Manual``, and its groups, related topics, A to Z entries and help map all
/// open a topic of the file. Moved from the package's `ManualTests` (decision 209), so that no
/// package test reads an app file; the package keeps its tests of the format on small files.
struct CommittedManualTests {
    /// The repository's root, from this file's place in `App/NopeAppUnitTests/`.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// The committed app file.
    static var committedFile: URL {
        repositoryRoot.appending(path: "App/NopeUIResources/Manual/en.lproj/manual.json")
    }

    @Test func theCommittedFileDecodes() throws {
        let manual = try Manual.decode(from: Data(contentsOf: Self.committedFile))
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
}
