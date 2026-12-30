import Foundation
@testable import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The reader's views and their helpers (`docs/design/manual-1.1.md`, 20.1 and 20.7): the
/// bundled file loads; every block of every topic draws; links, the A to Z's sections, the
/// setting buttons, the marked matches, the device's capabilities and the Debug start.
@MainActor
struct ManualViewsTests {
    /// The bundled manual, which the reader decodes.
    static func manual() throws -> Manual {
        try #require(ManualLibrary.bundled, "the bundled manual.json loads")
    }

    @Test func theBundledFileIsTheCommittedOne() throws {
        let committed = try Manual.decode(
            from: Data(
                contentsOf: ManualCoverageTests.repositoryRoot.appending(
                    path: "App/NopeUIResources/Manual/en.lproj/manual.json")))
        #expect(try Self.manual() == committed)
        #expect(ManualLibrary.decode(Data("not a manual".utf8)) == nil)
        #expect(ManualLibrary.bundledData() != nil)
    }

    /// Draws a view off screen.
    ///
    /// - Parameter view: The view.
    /// - Returns: Whether it drew something.
    func draws(_ view: some View) -> Bool {
        let renderer = ImageRenderer(content: view.frame(width: 390))
        return renderer.cgImage != nil
    }

    @Test func everyBlockOfEveryTopicDraws() throws {
        for topic in try Self.manual().topics {
            for block in topic.blocks {
                #expect(draws(ManualBlockView(block: block, open: { _ in })), "a block of \(topic.id)")
            }
        }
    }

    @Test func everyBlockTypeDraws() {
        let figure = Manual.Figure(shot: "s", image: "missing.heic", alt: "Alternative text of a picture.", caption: "Caption.")
        let blocks: [Manual.Block] = [
            .heading(text: "Heading", anchor: "h"), .paragraph([Manual.Span(text: "Words")]),
            .note([Manual.Span(text: "Good to know.", strong: true)]),
            .steps([[.paragraph([Manual.Span(text: "Step")]), .figure(figure)]]), .bullets([[Manual.Span(text: "Bullet")]]),
            .figure(figure),
        ]
        for block in blocks {
            #expect(draws(ManualBlockView(block: block, open: { _ in })))
        }
        // A picture that shows, from a provider, and one opened full screen.
        let shown = ManualFigure(figure: figure).environment(\.manualImages, ManualImageProvider { _ in Image(systemName: "photo") })
        #expect(draws(shown))
        #expect(draws(ManualPictureViewer(figure: figure, image: Image(systemName: "photo"))))
        #expect(ManualImageProvider.none.image("camera-format-status.heic") == nil)
    }

    /// Item 43 of the 1.1 bug list: every picture a topic names is a bundled file, and the
    /// bundled provider gives the decoder that file, or nothing when the file is missing.
    @Test func everyFigureIsABundledFileForTheDecoder() throws {
        let names = Set(try Self.manual().topics.flatMap { Self.figures(in: $0.blocks) }.map(\.image))
        #expect(!names.isEmpty)
        let decoded = DecodedFiles()
        let provider = ManualImageProvider.bundled { url in
            decoded.urls.append(url)
            return Image(systemName: "photo")
        }
        for name in names.sorted() {
            let url = try #require(ManualImageProvider.bundledFile(named: name), "\(name) isn't bundled")
            #expect(FileManager.default.fileExists(atPath: url.path))
            #expect(provider.image(name) != nil)
        }
        #expect(decoded.urls.map(\.lastPathComponent).sorted() == names.sorted())
        #expect(ManualImageProvider.bundledFile(named: "missing.heic") == nil)
        #expect(provider.image("missing.heic") == nil)
        #expect(decoded.urls.count == names.count, "a missing file isn't given to the decoder")
        // A file the decoder can't read draws the alternative text.
        #expect(ManualImageProvider.bundled { _ in nil }.image(names.sorted()[0]) == nil)
    }

    /// The figures among blocks, in steps too.
    ///
    /// - Parameter blocks: The blocks.
    /// - Returns: Their figures.
    static func figures(in blocks: [Manual.Block]) -> [Manual.Figure] {
        blocks.flatMap { block -> [Manual.Figure] in
            switch block {
            case .figure(let figure): [figure]
            case .steps(let steps): steps.flatMap { figures(in: $0) }
            default: []
            }
        }
    }

    @Test func linksCarryTheirTopicOrSetting() throws {
        let topic = Manual.Span(text: "Beta", topic: "beta", anchor: "more")
        #expect(ManualLink.of(topic) == .topic("beta", anchor: "more"))
        #expect(ManualLink.of(Manual.Span(text: "Top", topic: "beta")) == .topic("beta", anchor: nil))
        #expect(ManualLink.of(Manual.Span(text: "Format", setting: "settings.formats")) == .setting(.formats))
        #expect(ManualLink.of(Manual.Span(text: "Plain")) == nil)
        #expect(ManualLink.of(Manual.Span(text: "Gone", setting: "settings.gone")) == nil)
        #expect(ManualLink(url: try #require(URL(string: "https://example.com/topic/beta"))) == nil)
        #expect(ManualLink(url: try #require(URL(string: "nope-help:other/beta"))) == nil)
        #expect(ManualLink(url: try #require(URL(string: "nope-help:topic"))) == nil)
        // The words are underlined and linked; a strong span is semibold.
        let text = ManualSentence.attributed([Manual.Span(text: "Open ", strong: true), topic])
        #expect(text.runs.count == 2)
        #expect(text.runs.first?.inlinePresentationIntent == .stronglyEmphasized)
        #expect(text.runs.last?.link != nil)
        #expect(String(text.characters) == "Open Beta")
        // Where Settings can't be opened (a topic in a sheet of its own), a setting's link is
        // plain words; a topic's link stays.
        let setting = Manual.Span(text: "Format", setting: "settings.formats")
        #expect(ManualSentence.attributed([setting]).runs.first?.link != nil)
        let plain = ManualSentence.attributed([setting, topic], linksSettings: false)
        #expect(plain.runs.count == 2)
        #expect(plain.runs.first?.link == nil)
        #expect(plain.runs.first?.underlineStyle == nil)
        #expect(plain.runs.last?.link != nil)
        #expect(ManualSentence.link(of: setting, linksSettings: false) == nil)
        #expect(ManualSentence.link(of: setting, linksSettings: true) == .setting(.formats))
        #expect(ManualSentence.link(of: topic, linksSettings: false) == .topic("beta", anchor: "more"))
        #expect(ManualSentence.link(of: Manual.Span(text: "Plain"), linksSettings: true) == nil)
    }

    @Test func theAToZIsInSectionsByFirstLetter() throws {
        let entries = try Manual.decode(
            from: Data(
                """
                {"format":2,"language":"en","groups":[],"helpMap":{},"topics":[],"index":[
                {"entry":"4 × 4","topic":"a"},{"entry":"Alpha","topic":"a"},{"entry":"éclair","topic":"a"},
                {"entry":"Echo","topic":"a"},{"entry":"alpha two","topic":"a"},{"entry":"","topic":"a"}]}
                """.utf8)
        ).index
        let sections = ManualIndexView.sections(of: entries)
        #expect(sections.map(\.letter) == ["A", "E", "#"])
        #expect(sections[0].entries.map(\.entry) == ["Alpha", "alpha two"])
        #expect(sections[1].entries.map(\.entry) == ["éclair", "Echo"])
        #expect(sections[2].entries.map(\.entry) == ["4 × 4", ""])
        #expect(ManualIndexView.sections(of: Array(entries[1...2])).map(\.letter) == ["A", "E"])
        #expect(ManualIndexView.cameraPlace(of: "q.grid") == .inQ)
        #expect(ManualIndexView.cameraPlace(of: "drive.burst") == .aboveShutter)
        #expect(ManualIndexView.cameraPlace(of: "watch.delay") == nil)
        #expect(ManualIndexView.cameraPlace(of: "camera.manualControls") == .besideLenses)
        #expect(ManualIndexView.cameraPlace(of: "camera.burst") == .aboveShutter)
        #expect(ManualIndexView.cameraPlace(of: "camera.unknown") == nil)
    }

    @Test func anEntrySaysWhereItsThingIs() throws {
        let manual = try Self.manual()
        let view = ManualIndexView(manual: manual)
        for entry in manual.index {
            let place = view.place(of: entry)
            #expect(!place.isEmpty, "\(entry.entry) says where it is")
            if entry.see { #expect(place.hasPrefix("See ")) }
            if let id = entry.id, let setting = SettingsID(rawValue: id), !entry.see {
                #expect(place == SettingsSearch.place(of: setting))
            }
        }
    }

    @Test func aTopicsFootOpensAtMostThreeSettingsThisDeviceShows() throws {
        let manual = try Self.manual()
        let topic = try #require(manual.topics.first { $0.settings.count > 3 })
        let buttons = ManualTopicView.settingButtons(of: topic, availability: .init(), openedFrom: nil)
        #expect(buttons.count == ManualTopicView.maximumSettingButtons)
        let first = try #require(buttons.first)
        #expect(!ManualTopicView.settingButtons(of: topic, availability: .init(), openedFrom: first.rawValue).contains(first))
        let photoSize = try #require(manual.topics.first { $0.settings.contains("settings.photoSize") })
        #expect(!ManualTopicView.settingButtons(of: photoSize, availability: .init(offersPhotoSize: false), openedFrom: nil).contains(.photoSize))
        #expect(ManualTopicView.settingButtons(of: photoSize, availability: .init(offersPhotoSize: true), openedFrom: nil).contains(.photoSize))
    }

    @Test func aTopicsBodyIsInSectionsByHeading() {
        let paragraph = Manual.Block.paragraph([Manual.Span(text: "P")])
        let sections = ManualTopicView.sections(of: [paragraph, .heading(text: "H", anchor: "h"), paragraph, paragraph])
        #expect(sections.lead == [paragraph])
        #expect(sections.sections.map(\.anchor) == ["h"])
        #expect(sections.sections.first?.blocks.count == 2)
    }

    @Test func matchesAreSemibold() {
        let marked = ManualSearchResults.marked("Shoot RAW, then raw again", words: ["raw"])
        let bold = marked.runs.filter { $0.inlinePresentationIntent == .stronglyEmphasized }
        #expect(bold.map { String(marked[$0.range].characters) } == ["RAW", "raw"])
    }

    @Test func theDeviceCapabilitiesAreReadByName() throws {
        let names = [
            "hasPresets", "offersPhotoSize", "hasFrontCamera", "offersLocation", "offersProcessedMarker", "offersDistortionCorrection",
            "offersLiveActivity", "offersAstro", "offersKeepScreenOn", "offersPinch", "offersAssistantAccessPage", "offersRateOrReview",
            "offersVideo", "offersSlowMotion", "offersDrives", "offersPhotoDrives", "offersReservedStorage", "offersWatchHaptics",
            "offersVideoSmoothFocus", "offersLowLightNoiseReduction", "offersFlickerHint", "offersCleanMonitor", "offersOpticalStabilization",
            "offersCameraControl", "offersTooCloseHint", "offersLensFocalLengths",
        ]
        let none = SettingsSearch.Availability(
            hasPresets: false, offersPhotoSize: false, hasFrontCamera: false, offersLocation: false,
            offersProcessedMarker: false, offersDistortionCorrection: false, offersLiveActivity: false, offersAstro: false,
            offersKeepScreenOn: false, offersPinch: false, offersAssistantAccessPage: false, offersRateOrReview: false,
            offersVideo: false, offersSlowMotion: false, offersFlickerHint: false, offersCleanMonitor: false,
            offersDrives: false, offersPhotoDrives: false, offersReservedStorage: false,
            offersWatchHaptics: false, offersVideoSmoothFocus: false, offersLowLightNoiseReduction: false,
            offersOpticalStabilization: false, offersCameraControl: false, offersTooCloseHint: false,
            offersLensFocalLengths: false)
        let all = SettingsSearch.Availability(
            hasPresets: true, offersPhotoSize: true, hasFrontCamera: true, offersLocation: true, offersProcessedMarker: true,
            offersDistortionCorrection: true, offersLiveActivity: true, offersAstro: true, offersKeepScreenOn: true, offersPinch: true,
            offersAssistantAccessPage: true, offersRateOrReview: true, offersVideo: true, offersSlowMotion: true, offersFlickerHint: true,
            offersCleanMonitor: true, offersDrives: true,
            offersPhotoDrives: true, offersReservedStorage: true, offersWatchHaptics: true,
            offersVideoSmoothFocus: true, offersLowLightNoiseReduction: true, offersOpticalStabilization: true,
            offersCameraControl: true, offersTooCloseHint: true, offersLensFocalLengths: true)
        for name in names {
            #expect(!none.has(name), "\(name)")
            #expect(all.has(name), "\(name)")
        }
        #expect(none.has("unknown"))
        #expect(!SettingsSearch.Availability(hasPictureStyles: false).has("hasPictureStyles"))
        #expect(SettingsSearch.Availability().has("hasPictureStyles"))
        let manual = try Self.manual()
        #expect(all.lacking(in: manual).isEmpty)
        let needs = Set(manual.topics.compactMap(\.needs))
        #expect(none.lacking(in: manual) == needs)
        let astro = try #require(manual.topics.first { $0.needs == "offersAstro" })
        #expect(none.lacks(astro) && !all.lacks(astro))
        #expect(!none.lacks(try #require(manual.topics.first { $0.needs == nil })))
    }

    @Test func theDebugStartIsReadFromItsArgument() {
        #expect(ReaderStart(argument: "home").place == .home(search: ""))
        #expect(ReaderStart(argument: "").place == .home(search: ""))
        #expect(ReaderStart(argument: "a-z").place == .index)
        #expect(ReaderStart(argument: "search:raw files").place == .home(search: "raw files"))
        #expect(ReaderStart(argument: "link:fast-shutter").place == .link("fast-shutter", screen: "debug"))
        #expect(ReaderStart(argument: "shoot-raw").place == .topic("shoot-raw", anchor: nil))
        #expect(ReaderStart(argument: "shoot-raw#check").place == .topic("shoot-raw", anchor: "check"))
    }

    @Test func aPictureZoomsFromOneToFourTimes() {
        #expect(ManualPictureViewer.clamped(0.5) == 1)
        #expect(ManualPictureViewer.clamped(2.5) == 2.5)
        #expect(ManualPictureViewer.clamped(9) == 4)
        // The accessibility zoom action steps by one, and stops at both ends.
        #expect(ManualPictureViewer.stepped(1, zoomsIn: true) == 2)
        #expect(ManualPictureViewer.stepped(4, zoomsIn: true) == 4)
        #expect(ManualPictureViewer.stepped(2.5, zoomsIn: false) == 1.5)
        #expect(ManualPictureViewer.stepped(1, zoomsIn: false) == 1)
    }
}

/// The files a test's decoder was given.
@MainActor
final class DecodedFiles {
    /// The files, in order.
    var urls: [URL] = []
}
