import Foundation

@testable import NopeCore

/// Small manual files for the tests of ``Manual`` and ``ManualSearch``, in the app file's format
/// 1 (`manual/FORMAT.md`), and the committed file itself.
enum ManualFixture {
    /// The repository's root, from this file's place in `Tests/NopeCoreTests/`.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// The committed app file, `Sources/NopeUI/Resources/Manual/en.lproj/manual.json`.
    static var committedFile: URL {
        repositoryRoot.appending(path: "Sources/NopeUI/Resources/Manual/en.lproj/manual.json")
    }

    /// A topic's JSON.
    ///
    /// - Parameters:
    ///   - id: The topic's identifier.
    ///   - title: Its title.
    ///   - summary: Its summary.
    ///   - group: Its group.
    ///   - keywords: Its keywords.
    ///   - needs: The capability it needs, or `nil`.
    ///   - blocks: Its blocks, as JSON.
    /// - Returns: The JSON object.
    static func topic(
        _ id: String, title: String, summary: String = "A summary.", group: String = "g", keywords: [String] = [],
        needs: String? = nil, blocks: String = "[]"
    ) -> String {
        let keywords = keywords.map { "\"\($0)\"" }.joined(separator: ",")
        let needs = needs.map { "\"\($0)\"" } ?? "null"
        return """
            {"id":"\(id)","title":"\(title)","summary":"\(summary)","kind":"task","group":"\(group)","keywords":[\(keywords)],\
            "settings":["settings.formats"],"controls":[],"screens":[],"platforms":["iphone"],"needs":\(needs),"since":"1.1.0",\
            "related":[],"blocks":\(blocks),"hash":"h"}
            """
    }

    /// A whole file.
    ///
    /// - Parameters:
    ///   - format: The file's format.
    ///   - groups: The groups, as JSON objects.
    ///   - index: The A to Z entries, as JSON objects.
    ///   - helpMap: The help map, as a JSON object.
    ///   - topics: The topics, as JSON objects.
    /// - Returns: The file's bytes.
    static func file(
        format: Int = 1, groups: [String], index: [String] = [], helpMap: String = "{}", topics: [String]
    ) -> Data {
        Data(
            """
            {"format":\(format),"language":"en","groups":[\(groups.joined(separator: ","))],\
            "index":[\(index.joined(separator: ","))],"helpMap":\(helpMap),"topics":[\(topics.joined(separator: ","))]}
            """.utf8)
    }

    /// A group's JSON.
    ///
    /// - Parameters:
    ///   - id: The group's identifier.
    ///   - topics: Its topics.
    /// - Returns: The JSON object.
    static func group(_ id: String = "g", topics: [String]) -> String {
        "{\"id\":\"\(id)\",\"title\":\"Group \(id)\",\"subtitle\":\"Examples\",\"topics\":[\(topics.map { "\"\($0)\"" }.joined(separator: ","))]}"
    }

    /// A paragraph block's JSON.
    ///
    /// - Parameter text: Its text.
    /// - Returns: The JSON object.
    static func paragraph(_ text: String) -> String {
        "{\"type\":\"paragraph\",\"spans\":[{\"text\":\"\(text)\"}]}"
    }

    /// A heading block's JSON.
    ///
    /// - Parameters:
    ///   - text: Its text.
    ///   - anchor: Its anchor.
    /// - Returns: The JSON object.
    static func heading(_ text: String, _ anchor: String) -> String {
        "{\"type\":\"heading\",\"text\":\"\(text)\",\"anchor\":\"\(anchor)\"}"
    }

    /// One topic of every block type, with links, a strong span, steps with a figure and
    /// bullets: the shapes the build writes.
    static let everyBlock = """
        [{"type":"paragraph","spans":[{"text":"Open "},{"text":"Formats","strong":true},{"text":" or see "},\
        {"text":"Beta","topic":"beta","anchor":"more"},{"text":" and "},{"text":"Settings","setting":"settings.formats"},{"text":"."}]},
        {"type":"heading","text":"How to do it","anchor":"how"},
        {"type":"steps","items":[{"blocks":[{"type":"paragraph","spans":[{"text":"First step."}]},\
        {"type":"figure","shot":"pic","image":"pic.heic","alt":"The alternative text of the picture.","caption":"The caption."}]},\
        {"blocks":[{"type":"paragraph","spans":[{"text":"Second step."}]}]}]},
        {"type":"note","spans":[{"text":"Good to know.","strong":true},{"text":" A note."}]},
        {"type":"bullets","items":[{"spans":[{"text":"One bullet."}]},{"spans":[{"text":"Two "},{"text":"bullet","strong":true}]}]},
        {"type":"figure","shot":"pic2","image":"pic2.heic","alt":"Another picture's alternative text.","caption":"Another caption."}]
        """

    /// The manual of ``everyBlock``, with a second topic it links to, an A to Z and a help map.
    static var everyBlockManual: Manual {
        get throws {
            try Manual.decode(
                from: file(
                    groups: [group(topics: ["alpha", "beta"])],
                    index: [
                        "{\"entry\":\"Alpha\",\"topic\":\"alpha\",\"id\":\"settings.formats\"}",
                        "{\"entry\":\"DNG\",\"topic\":\"alpha\",\"anchor\":\"how\",\"see\":true}",
                    ],
                    helpMap: "{\"settings.formats\":\"alpha\",\"sheet.gone\":\"gone\"}",
                    topics: [topic("alpha", title: "Alpha", blocks: everyBlock), topic("beta", title: "Beta")]))
        }
    }
}
