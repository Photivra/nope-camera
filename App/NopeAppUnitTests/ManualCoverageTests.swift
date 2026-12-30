import Foundation
@testable import NopeCore
import Testing

@testable import NopeUI

/// Help covers the app (`docs/design/manual-1.1.md`, sections 3.4, 14 and 20.4): every setting
/// Settings search lists, every camera control it points to, every drive mode, Q tile, Siri and
/// Shortcuts action, warning chip and watch status is named by exactly one topic of the
/// committed file and has an A to Z entry; every identifier a topic names still exists; and
/// every Settings page, sheet the camera presents and Help screen has a topic in the help map.
///
/// The lists are read from the code: the Swift values where they exist (`SettingsID`,
/// `CameraPointer.all`, `DriveWord`, `SettingsPage`, `HelpScreen`), and otherwise the same
/// declarations `scripts/manual_tool.py` reads (docs/TESTING.md, "The manual", the namespaces).
///
/// ``awaitingTopics`` and ``awaitingScreens`` list what the manual doesn't name yet, mostly
/// because their namespaces are new with the reader: group MW adds each to a topic's header and A to Z, then removes it here. The test
/// fails on an item that is covered, so the list can only shrink, and on any new setting or
/// control that is in neither.
@MainActor
struct ManualCoverageTests {
    /// The repository root, found from this file's path.
    static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// What the committed manual doesn't cover yet, each with what is missing. Group MW names
    /// each in a topic and the A to Z, and removes it from this list (`docs/plans/notes-1.1/MA.md`).
    ///
    /// Zebras, Zebra Level and False Color (issue #207) are named by the topic
    /// zebras-and-false-color, which the gate exposure-aids (`manual/gates.json`) leaves out of
    /// the app's file until their device check has passed; when the gate ships, this test fails
    /// until they are removed here.
    static let awaitingTopics: Set<String> = []

    /// The Help screens no topic claims yet in its `screens:` (the namespace is new with the
    /// reader). Group MW claims each, then removes it here.
    static let awaitingScreens: Set<String> = []

    /// Screens that have no "?" on purpose (20.4): the guide itself, and its last page, whose
    /// link opens Help's home page.
    static let screensWithoutATopic: Set<String> = ["sheet.guide", HelpScreen.guideLastPage.rawValue]

    /// The committed manual.
    static func manual() throws -> Manual {
        try Manual.decode(
            from: Data(contentsOf: repositoryRoot.appending(path: "App/NopeUIResources/Manual/en.lproj/manual.json")))
    }

    /// The text of every Swift file in a folder of the repository.
    ///
    /// - Parameter folder: The folder, such as `App/NopeUI`.
    /// - Returns: The files' text.
    static func swiftSources(in folder: String) throws -> [String] {
        let url = repositoryRoot.appending(path: folder)
        let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        return try files.filter { $0.pathExtension == "swift" }.map { try String(contentsOf: $0, encoding: .utf8) }
    }

    /// The first group of every match of a pattern in some texts.
    ///
    /// - Parameters:
    ///   - pattern: A regular expression with one group.
    ///   - texts: The texts.
    /// - Returns: The groups' text.
    static func matches(_ pattern: String, in texts: [String]) throws -> Set<String> {
        let expression = try NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
        return Set(
            texts.flatMap { text in
                expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
                    Range(match.range(at: 1), in: text).map { String(text[$0]) }
                }
            })
    }

    /// Lowercases a name's first letter, as the identifiers write it (`TakePhoto` → `takePhoto`).
    static func lowerCamel(_ name: String) -> String {
        name.prefix(1).lowercased() + name.dropFirst()
    }

    /// The App Intents the Shortcuts app shows, without the word Intent. One that sets
    /// `isDiscoverable = false` is hidden there and kept only so shortcuts made with an earlier
    /// version still run (issue #195), so Help doesn't list it.
    ///
    /// - Parameter texts: The Swift files' text.
    /// - Returns: The names, such as `TakePhoto`.
    static func shownIntents(in texts: [String]) throws -> Set<String> {
        let declaration = #"\bstruct ([A-Z][A-Za-z0-9]*)Intent\s*:\s*AppIntent\b"#
        // From the declaration to the setting, with no other type declared at the margin between.
        let hidden = declaration + #"(?:(?!^\}|^struct )[\s\S])*?static let isDiscoverable = false"#
        return try matches(declaration, in: texts).subtracting(matches(hidden, in: texts))
    }

    /// Every identifier a topic must name, by namespace, read from the code.
    static func expectedIdentifiers() throws -> [String: Set<String>] {
        let nopeUI = try swiftSources(in: "App/NopeUI")
        let app = try swiftSources(in: "App")
        let watch = try swiftSources(in: "App/NopeWatch")
        let warnings = try String(
            contentsOf: repositoryRoot.appending(path: "App/NopeUI/CameraWarnings.swift"), encoding: .utf8)
        let builders = try #require(try matches(#"static let builders\b[^=]*= \[([^\]]*)\]"#, in: [warnings]).first)
        return [
            "settings": Set(SettingsSearch.searchable.map(\.rawValue)),
            "camera": Set(CameraPointer.all.map { "camera.\($0.id)" }),
            "drive": Set(DriveWord.allCases.map { "drive.\($0)" }),
            "q": Set(try matches(#"QuickControlItem\(\s*id:\s*"([A-Za-z0-9]+)""#, in: nopeUI).map { "q.\($0)" }),
            "intent": Set(try shownIntents(in: app).map { "intent.\(lowerCamel($0))" }),
            "warning": Set(try matches(#"\b(\w+),"#, in: [builders]).map { "warning.\($0)" }),
            // Manual Tools rows are named by their accessibility identifiers, "manualTools.<row>"
            // (docs/design/release-1.1-final.md, section 16).
            "manualTools": Set(
                try matches(#"accessibilityIdentifier\("(manualTools\.[A-Za-z0-9]+)"\)"#, in: [
                    String(contentsOf: repositoryRoot.appending(path: "App/NopeUI/ManualToolsSheet.swift"), encoding: .utf8)
                ])),
            "watch": Set(
                try matches(#"(?:accessibilityIdentifier\(|identifier: )"Watch([A-Z][A-Za-z0-9]*)""#, in: watch).map {
                    "watch.\(lowerCamel($0))"
                }),
        ]
    }

    @Test func theListsAreReadFromTheCode() throws {
        let expected = try Self.expectedIdentifiers()
        // What the code declares, counted from the values the app uses where they exist.
        #expect(expected["warning"]?.count == CameraWarnings.builders.count)
        #expect(expected["drive"]?.contains("drive.interval") == true)
        #expect(expected["intent"]?.contains("intent.takePhoto") == true)
        #expect(expected["intent"]?.contains("intent.setLight") == true)
        #expect(expected["intent"]?.contains("intent.turnOnLight") == false, "hidden from the Shortcuts app")
        #expect(expected["q"]?.contains("q.grid") == true)
        #expect(expected["watch"]?.contains("watch.shutter") == true)
        #expect(expected["manualTools"]?.contains("manualTools.setAllAuto") == true)
        #expect(expected.values.allSatisfy { !$0.isEmpty })
    }

    @Test func everySettingAndControlHasOneTopicAndAnEntry() throws {
        let manual = try Self.manual()
        var named: [String: [ManualTopicID]] = [:]
        for topic in manual.topics {
            for id in topic.settings + topic.controls { named[id, default: []].append(topic.id) }
        }
        let entries = Set(manual.index.compactMap(\.id))
        for id in try Self.expectedIdentifiers().values.flatMap({ $0 }).sorted() {
            let isCovered = named[id]?.count == 1 && entries.contains(id)
            if Self.awaitingTopics.contains(id) {
                #expect(!isCovered, "\(id) is covered now: remove it from awaitingTopics")
            } else {
                #expect(named[id]?.count == 1, "\(id) is named by \(named[id] ?? []), not by exactly one topic")
                #expect(entries.contains(id), "\(id) has no A to Z entry that names it")
            }
        }
    }

    @Test func everyIdentifierATopicNamesStillExists() throws {
        let manual = try Self.manual()
        let expected = try Self.expectedIdentifiers()
        // Sheets and screens are named in `screens:`, checked below; `settings` also allows the
        // rows search doesn't list (the groups), which are SettingsID values all the same.
        let known = expected.values.reduce(Set(SettingsID.allCases.map(\.rawValue)), { $0.union($1) })
        for topic in manual.topics {
            for id in topic.settings + topic.controls {
                #expect(known.contains(id), "\(topic.id) names \(id), which the code no longer has")
            }
        }
        for entry in manual.index {
            guard let id = entry.id, !id.hasPrefix("sheet."), !id.hasPrefix("screen.") else { continue }
            #expect(known.contains(id), "the A to Z entry \(entry.entry) names \(id), which the code no longer has")
        }
        for awaiting in Self.awaitingTopics {
            #expect(known.contains(awaiting), "awaitingTopics lists \(awaiting), which the code doesn't have")
        }
    }

    @Test func everyPageSheetAndScreenHasATopic() throws {
        let manual = try Self.manual()
        let sources = try Self.swiftSources(in: "App/NopeUI")
        let sheets = try Self.matches(#"\bstruct ([A-Z][A-Za-z0-9]*)Sheet\b"#, in: sources)
        // A sheet that shows another feature's "?", such as the Interval sheet in Astro mode.
        let helpCalls = try Self.matches(#"\.sheetHelpButton\(([^\n]*)\)"#, in: sources)
        let helpSheets = try Self.matches(#""(sheet\.[A-Za-z0-9]+)""#, in: Array(helpCalls))
        let screens =
            SettingsPage.allCases.map(\.rawValue) + sheets.map { "sheet.\(Self.lowerCamel($0))" } + helpSheets
            + HelpScreen.allCases.map(\.rawValue)
        for screen in screens.sorted() where !Self.screensWithoutATopic.contains(screen) {
            let hasTopic = manual.topic(forScreen: screen) != nil
            if Self.awaitingScreens.contains(screen) {
                #expect(!hasTopic, "\(screen) has a topic now: remove it from awaitingScreens")
            } else {
                #expect(hasTopic, "the screen \(screen) has no topic in the help map")
            }
        }
        for screen in Self.screensWithoutATopic {
            #expect(manual.topic(forScreen: screen) == nil, "\(screen) has no \"?\" on purpose")
        }
        // Every screen the map names is one of these, or a row's Learn More (a SettingsID).
        let rows = Set(SettingsID.allCases.map(\.rawValue))
        for screen in manual.helpMap.keys {
            #expect(screens.contains(screen) || rows.contains(screen), "the help map names \(screen), which the code doesn't have")
        }
    }

    @Test func everyNeedIsACapabilityTheReaderReads() throws {
        let manual = try Self.manual()
        let known: Set<String> = [
            "hasPresets", "offersPhotoSize", "hasFrontCamera", "offersLocation", "offersProcessedMarker",
            "offersDistortionCorrection", "offersLiveActivity", "offersAstro", "offersKeepScreenOn", "offersPinch", "offersAssistantAccessPage",
            "offersRateOrReview", "offersHelp", "offersShutterSoundRow", "offersLastPhotoOpens",
            "offersPictureStyles", "hasPictureStyles", "offersLightMeter",
            "offersVideo", "hasVideoFormat", "offersUncompressedSound", "offersVideoStabilization", "offersSlowMotion", "offersVideoPictureStyles", "offersNormalContrast", "offersFlickerHint", "offersCleanMonitor", "offersDrives",
            "offersReservedStorage", "offersFinishSaving",
            "offersWatchHaptics", "offersPhotoDrives", "offersVideoSmoothFocus", "offersLowLightNoiseReduction",
            "offersOpticalStabilization", "offersCameraControl", "offersTooCloseHint", "offersLensFocalLengths",
        ]
        // The names `SettingsSearch.Availability.has(_:)` reads are its properties: all of them.
        let source = try String(contentsOf: Self.repositoryRoot.appending(path: "App/NopeUI/SettingsSearch.swift"), encoding: .utf8)
        let availability = try #require(source.range(of: #"struct Availability\b[\s\S]*?\n    \}"#, options: .regularExpression))
        let properties = try Self.matches(#"^\s*var (\w+)\s*="#, in: [String(source[availability])])
        #expect(properties == known)
        for topic in manual.topics {
            if let need = topic.needs { #expect(known.contains(need), "\(topic.id) needs \(need)") }
        }
    }
}
