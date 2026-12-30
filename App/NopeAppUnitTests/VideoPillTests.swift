import NopeCore
import SwiftUI
import Testing
import UIKit

@testable import NopeUI

/// The status line in Video: the format's name and the pills of settings that aren't at their
/// defaults (issue #22; docs/design/release-1.3.md, section 4b).
@MainActor
struct VideoPillTests {
    /// The pills for some settings, on a lens that records standard video in two sizes.
    static func pills(microphoneIsAllowed: Bool = true, _ change: (inout VideoSettings) -> Void) -> [VideoPill] {
        let options = [(VideoResolution.uhd4K, 3840, 2160), (.hd1080, 1920, 1080)].map { size, width, height in
            VideoFormatOption(
                format: .standard, resolution: size, dimensions: PhotoDimensions(width: width, height: height),
                frameRates: [24, 30, 60], stabilization: [.standard: [24, 30, 60], .cinematic: [24, 30, 60]])
        }
        func plan(_ settings: VideoSettings) -> VideoPlan? {
            VideoPlan(
                settings: settings, options: options, app: VideoConfig.options, hasDrive: false,
                microphoneIsAllowed: microphoneIsAllowed)
        }
        let defaults = VideoConfig.settings
        var settings = defaults
        change(&settings)
        return VideoPill.current(
            plan: plan(settings), referencePlan: plan(VideoPill.reference(for: settings, defaults: defaults)), settings: settings,
            defaults: defaults)
    }

    @Test func theDefaultsShowNoPill() {
        #expect(Self.pills { _ in }.isEmpty)
        #expect(Self.pills { $0.format = .standard }.isEmpty, "the format has the line's first place")
        #expect(Self.pills { $0.resolution = .hd1080 }.isEmpty, "a stored size is not read: the largest is recorded")
    }

    @Test func eachChangedSettingHasAPillInOrder() {
        let pills = Self.pills {
            $0.resolution = .hd1080
            $0.frameRate = 60
            $0.stabilization = .cinematic
            $0.locksExposureAndWhiteBalance = true
            $0.timecode = .fromZero
            $0.keepsShutterAngle = false
            $0.frameGuide = .scope
            $0.showsSafeArea = true
            $0.soundChannels = .mono
            $0.microphoneID = "usb"
            $0.inputGain = 0.5
            $0.monitorsSound = true
        }
        #expect(
            pills == [
                .frameRate(60), .stabilization(.cinematic), .lock, .timecode(.fromZero),
                .keepsShutterSpeed, .frameGuide(.scope), .safeArea, .soundChannels(.mono), .microphone(id: "usb"), .inputGain(0.5), .monitoring,
            ])
        #expect(pills.map(\.canChangeWhileRecording) == [false, false, false, false, false, true, true, false, false, true, true])
        // Beside the format line each value shows once: what the line names has no pill (issue #425).
        #expect(pills.map(\.isNamedOnFormatLine) == [true, true, false, false, false, false, false, false, false, false, false])
        #expect(VideoPill.besideFormatLine(pills) == Array(pills.dropFirst(2)))
        #expect(!VideoPill.smoothFocus(true).isNamedOnFormatLine)
    }

    @Test func aRateTheLensCannotRecordShowsNoPill() {
        // 32 fps isn't offered; the nearest is the default, 30.
        #expect(Self.pills { $0.frameRate = 32 }.isEmpty)
    }

    /// The pill names the level in use, which is a weaker one where the lens doesn't have the person's.
    @Test func theStabilizationPillHasTheLevelInUse() {
        #expect(Self.pills { $0.stabilization = .cinematicExtendedEnhanced } == [.stabilization(.cinematic)])
        #expect(Self.pills { $0.stabilization = .standard } == [.stabilization(.standard)])
    }

    @Test func theSoundsPillsNeedSound() {
        let change: (inout VideoSettings) -> Void = {
            $0.soundChannels = .mono
            $0.microphoneID = "usb"
            $0.inputGain = 0.5
            $0.monitorsSound = true
        }
        #expect(Self.pills(microphoneIsAllowed: false, change).isEmpty)
        #expect(Self.pills { change(&$0); $0.recordsSound = false }.isEmpty)
    }

    @Test func nothingToRecordShowsNoPill() {
        #expect(VideoPill.current(plan: nil, referencePlan: nil, settings: .neutral, defaults: .neutral).isEmpty)
        let plan = VideoControlsTests.plan(.standard)
        #expect(VideoPill.current(plan: plan, referencePlan: nil, settings: .neutral, defaults: .neutral).isEmpty)
    }

    /// Smooth Autofocus has a pill while it isn't at the app's default, whichever that is, and only
    /// where it changes something (decision V44).
    @Test func smoothAutofocusHasAPillOnlyWhereItCounts() {
        let plan = VideoControlsTests.plan(.standard)
        var changed = VideoSettings.neutral
        changed.smoothsFocus = true
        let pills = { (settings: VideoSettings, defaults: VideoSettings, can: Bool) in
            VideoPill.current(plan: plan, referencePlan: plan, settings: settings, defaults: defaults, canSmoothFocus: can)
        }
        #expect(pills(changed, .neutral, true) == [.smoothFocus(true)])
        #expect(pills(.neutral, changed, true) == [.smoothFocus(false)])
        #expect(pills(changed, changed, true).isEmpty)
        #expect(pills(changed, .neutral, false).isEmpty)
    }

    // MARK: - The pills as drawn

    /// A simulated camera in Video with every one of Video's settings changed.
    private func context(_ name: String) async -> CameraControlContext {
        let store = MemoryDefaults(name: name)
        store.removePersistentDomain(forName: name)
        let settings = NopeSettings(defaults: store)
        settings.changeVideo {
            $0.format = .standard
            $0.resolution = .hd1080
            $0.frameRate = 60
            $0.stabilization = .cinematic
            $0.smoothsFocus.toggle()
            $0.locksExposureAndWhiteBalance = true
            $0.timecode = .fromZero
            $0.keepsShutterAngle = false
            $0.frameGuide = .scope
            $0.showsSafeArea = true
            $0.soundChannels = .mono
            $0.microphoneID = "usb"
            $0.inputGain = 0.5
            $0.monitorsSound = true
        }
        let sizes = [(VideoResolution.uhd4K, 3840, 2160), (.hd1080, 1920, 1080)]
        let options = sizes.map { size, width, height in
            VideoFormatOption(
                format: .standard, resolution: size, dimensions: PhotoDimensions(width: width, height: height),
                frameRates: [24, 30, 60], stabilization: [.standard: [24, 30, 60], .cinematic: [24, 30, 60]])
        }
        let lens = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4",
            manualControls: ManualCapabilities(
                supportsManualExposure: false, supportsShutterPriority: false, supportsISOPriority: false,
                supportsAperturePriority: false, exposureCompensationRange: nil, supportsExposureLock: false,
                supportsAutoFocus: true, supportsFocusLock: false, supportsManualFocus: true,
                supportsManualWhiteBalance: false, meteringModes: [.center], supportsSmoothFocus: true),
            flashModes: [.off, .on])
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized, capabilities: DeviceCapabilities(lenses: [lens]),
                recordable: VideoCapabilities(options: [lens.id: options]), capturePreference: .bayerRAWWhereAvailable))
        model.video.options = VideoConfig.options
        await model.send(.video(.setSettings(settings.video)))
        await model.send(.start)
        await model.send(.light(.setFlashMode(.on)))
        return CameraControlContext(model: model, settings: settings)
    }

    @Test func videoShowsItsOwnPillsOnlyInVideo() async {
        let context = await context("VideoPillTests.modes")
        #expect(!StatePills.current(context).contains { $0.id.hasPrefix("video") })
        await context.model.send(.video(.setMode(.video)))
        let ids = StatePills.current(context).map(\.id)
        #expect(
            ids == [
                "videoSmoothFocus", "videoLock", "videoTimecode",
                "videoKeepShutterAngle", "videoFrameGuide", "videoSafeArea", "videoChannels", "videoMicrophone", "videoInputGain", "videoMonitoring",
            ])
        #expect(StatePills.cleanView(context).isEmpty)
    }

    /// A comparison renderer that makes nothing: Compare is offered only with one.
    private struct NoRenderer: PhotoThumbnailing {
        func thumbnail(of file: PhotoFile) -> PhotoThumbnail? { nil }
    }

    /// What does nothing in Video isn't there: Flash, Fast Shutter and Compare have no tile, and a shooting mode
    /// chosen in Photo has no card. Photo's choices are back on returning to it.
    @Test func photosTilesAndCardsAreNotInVideo() async {
        let context = await context("VideoPillTests.tiles")
        let model = context.model
        model.comparison.renderer = NoRenderer()
        await model.send(.comparison(.setOn(true)))
        await model.send(.drive(.setMode(.timer(.threeSeconds))))
        let ids = { QuickControls.current(context).map(\.id) }
        context.settings.setFastShutter(.freezeMotion)
        let pills = { StatePills.current(context).map(\.id) }
        #expect(ids().contains("compare") && ids().contains("flash") && ids().contains("fastShutter"))
        #expect(pills().contains("fastShutter"))
        #expect(!ids().contains("sound") && !ids().contains("videoTimer"))
        #expect(ModeCardState.isShown(model, showsControls: true))
        await model.send(.video(.setMode(.video)))
        #expect(!ids().contains("compare") && !ids().contains("flash") && !ids().contains("fastShutter"))
        #expect(!pills().contains("fastShutter"))
        #expect(ids().contains("sound") && ids().contains("videoTimer"))
        #expect(!ModeCardState.isShown(model, showsControls: true))
        await model.send(.video(.setMode(.photo)))
        #expect(QuickControls.compare(context)?.isOn == true)
        #expect(ModeCardState.isShown(model, showsControls: true))
    }

    /// Choosing a mode moves the scrolling layout to its card (issue #423), but not for a mode
    /// without one, in clean view, in Video, or while VoiceOver's focus is on the mode's row.
    @Test func aChosenModesCardComesIntoView() async {
        let model = await context("VideoPillTests.cardIntoView").model
        let comes = { ModeCardState.comesIntoView(model, showsControls: $0, isVoiceOverOn: $1) }
        #expect(!comes(true, false), "Single has no card")
        await model.send(.drive(.setMode(.timer(.threeSeconds))))
        #expect(comes(true, false))
        #expect(!comes(true, true), "VoiceOver")
        #expect(!comes(false, false), "clean view")
        await model.send(.video(.setMode(.video)))
        #expect(!comes(true, false), "Video")
    }

    @Test func aPillsActionsChangeOrResetItsSetting() async {
        let context = await context("VideoPillTests.actions")
        await context.model.send(.video(.setMode(.video)))
        let pills = StatePills.current(context)
        #expect(pills.allSatisfy { $0.blockedHint == nil })
        // The last of each pill's actions resets its setting. The size, the frame rate and the
        // stabilization have no pill: the format line names them (issue #425).
        for pill in pills { pill.actions.last?.perform() }
        var expected = VideoConfig.settings
        expected.format = .standard
        expected.resolution = .hd1080
        expected.frameRate = 60
        expected.stabilization = .cinematic
        #expect(context.settings.video == expected)
    }

    @Test func whileRecordingOnlyWhatCanChangeStaysEnabled() async {
        let context = await context("VideoPillTests.recording")
        await context.model.send(.video(.setMode(.video)))
        await context.model.send(.video(.startRecording))
        #expect(context.model.video.state.isActive)
        let enabled = StatePills.current(context).filter { $0.blockedHint == nil }.map(\.id)
        #expect(enabled == ["videoFrameGuide", "videoSafeArea", "videoInputGain", "videoMonitoring"])
        // Every pill draws, dimmed or not.
        #expect(ImageRenderer(content: StatePillRow(pills: StatePills.current(context))).uiImage != nil)
        for pill in StatePills.current(context) {
            #expect(ImageRenderer(content: StatePillButton(pill: pill)).uiImage != nil)
        }
    }

    // MARK: - The format

    @Test(arguments: [
        (VideoFormat.proResRAWHQ, "ProRes RAW HQ", "ProRes RAW HQ"), (.proResRAW, "ProRes RAW", "ProRes RAW"),
        (.appleLog2ProRes, "Apple Log 2 · ProRes 422 HQ", "Apple Log 2"), (.appleLog2ProRes422, "Apple Log 2 · ProRes 422", "Apple Log 2"),
        (.appleLog2ProResLT, "Apple Log 2 · ProRes 422 LT", "Apple Log 2"),
        (.appleLog2ProResProxy, "Apple Log 2 · ProRes 422 Proxy", "Apple Log 2"), (.appleLogProRes, "Apple Log · ProRes 422 HQ", "Apple Log"),
        (.appleLogProRes422, "Apple Log · ProRes 422", "Apple Log"), (.appleLogProResLT, "Apple Log · ProRes 422 LT", "Apple Log"),
        (.appleLogProResProxy, "Apple Log · ProRes 422 Proxy", "Apple Log"),
        (.standardProRes, "ProRes 422 HQ · Processed", "ProRes 422 HQ · Processed"),
        (.standardProRes422, "ProRes 422 · Processed", "ProRes 422 · Processed"),
        (.standardProResLT, "ProRes 422 LT · Processed", "ProRes 422 LT · Processed"),
        (.standardProResProxy, "ProRes 422 Proxy · Processed", "ProRes 422 Proxy · Processed"),
        (.standard, "HEVC · Processed", "HEVC · Processed"),
    ])
    func theStatusNamesTheWholeFormat(format: VideoFormat, name: String, shortName: String) {
        #expect(VideoFormatStatus.spokenValue(for: format, styleName: nil) == factLine(name))
        #expect(VideoText.shortName(of: format) == factLine(shortName))
        for isRecording in [false, true] {
            for isOnPicture in [false, true] {
                let view = VideoFormatStatus(format: format, isRecording: isRecording)
                    .environment(\.isStatusOnPicture, isOnPicture)
                    .environment(\.openSettingsAt, OpenSettingsAction { _ in })
                #expect(ImageRenderer(content: view).uiImage != nil)
            }
        }
    }

    /// In the list of formats a row names its codec, under the heading that names its picture.
    @Test func theListNamesCodecsUnderTheirPicture() {
        #expect(
            VideoFormat.Codec.allCases.map(VideoText.name(of:))
                == ["ProRes RAW HQ", "ProRes RAW", "ProRes 422 HQ", "ProRes 422", "ProRes 422 LT", "ProRes 422 Proxy", "HEVC"])
        #expect(
            VideoFormat.Picture.allCases.map(VideoText.heading(of:))
                == ["ProRes RAW", "Apple Log 2", "Apple Log", "Standard Video · Processed"])
    }

    /// The LUT stands after the format, as in Photo (the maintainer's decision of 2026-12-28).
    @Test func theStatusNamesTheLUTAfterTheFormat() {
        let format = VideoText.name(of: VideoFormat.standard)
        #expect(VideoFormatStatus.spokenValue(for: .standard, styleName: nil) == format)
        #expect(VideoFormatStatus.spokenValue(for: .standard, styleName: "Warm") == "\(format), \(PictureStyleText.announcement(name: "Warm"))")
    }

    /// The clock, every format, a long LUT name and "+n" always have room: the line is never wider than the
    /// screen's, with a timecode and at every text size below the accessibility sizes, and at the default
    /// size it keeps the height of a control.
    @Test(arguments: VideoFormat.allCases, [343.0, 370, 408])
    func theStatusRowFitsItsLine(format: VideoFormat, width: Double) async {
        let context = await context("VideoPillTests.row.\(format).\(width)")
        await context.model.send(.video(.setMode(.video)))
        let pills = StatePills.current(context)
        #expect(pills.count >= 3)
        for (textSize, keepsHeight) in [(DynamicTypeSize.large, true), (.xxxLarge, false)] {
            for styleName in [nil, "Portrait at Dusk Beside the Harbor in Winter"] {
                let row = VideoStatusRow(format: format, styleName: styleName, isRecording: true, pills: pills) {
                    Text(verbatim: "● REC 23:59:59:29").font(NopeFont.status).padding(.horizontal, NopeSpace.s)
                }
                let size = UIHostingController(rootView: row.environment(\.dynamicTypeSize, textSize))
                    .sizeThatFits(in: CGSize(width: width, height: 2000))
                #expect(size.width <= width + 0.5, "\(textSize)")
                if keepsHeight { #expect(size.height <= NopeSize.minTarget + 0.5) }
            }
        }
    }

    /// Each state a clock can be in, on the smallest iPhone's line, with a long LUT name and more pills than
    /// fit: no part of the line covers another or leaves the line, in the frames the row draws.
    @Test(
        arguments: [
            VideoFormat.standard, .appleLog2ProRes, .appleLog2ProResProxy, .appleLogProResProxy, .standardProResProxy, .proResRAWHQ,
        ], [343.0, 370, 408])
    func noPartOfTheStatusRowCoversAnother(format: VideoFormat, width: Double) async {
        let context = await context("VideoPillTests.frames.\(format).\(width)")
        await context.model.send(.video(.setMode(.video)))
        let pills = StatePills.current(context)
        #expect(pills.count >= 3)
        let clocks: [(String, RecordingStatusView, Bool)] = [
            ("recording", RecordingStatusView(state: .recording(since: .now), timecode: MovieTimecode(frameNumber: 90, frameRate: 30)), true),
            ("paused", RecordingStatusView(state: .paused(elapsed: .seconds(3)), timecode: MovieTimecode(frameNumber: 90, frameRate: 30)), true),
            ("saving", RecordingStatusView(state: .saving), false),
            ("signing", RecordingStatusView(state: .saving, saveStep: .signing(0.4)), false),
        ]
        for (name, clock, isRecording) in clocks {
            for textSize in [DynamicTypeSize.large, .xxxLarge, .accessibility5] {
                let parts = Self.frames(
                    of: VideoStatusRow(
                        format: format, styleName: "Presetpro - Golden Hour Portrait Film Warm.jpg", isRecording: isRecording, pills: pills
                    ) { clock }
                    .environment(\.openSettingsAt, OpenSettingsAction { _ in })
                    .environment(\.dynamicTypeSize, textSize), width: width)
                let case_ = "\(name), \(textSize): \(parts)"
                #expect(parts.count == VideoStatusRowPart.allCases.count, "\(case_)")
                for (part, frame) in parts {
                    #expect(frame.minX >= -0.5 && frame.maxX <= width + 0.5, "\(part) leaves the line. \(case_)")
                    for (other, otherFrame) in parts where other != part {
                        #expect(!frame.insetBy(dx: 0.5, dy: 0.5).intersects(otherFrame), "\(part) covers \(other). \(case_)")
                    }
                }
            }
        }
    }

    /// A row that stays while the text size changes takes the form a new row takes at that size, on
    /// every width and in both directions: nothing of the form before stays.
    @Test(arguments: [VideoFormat.standard, .appleLog2ProRes, .proResRAWHQ], [320.0, 343, 370, 408, 640])
    func aRowThatStaysTakesTheFormOfEachTextSize(format: VideoFormat, width: Double) async {
        let context = await context("VideoPillTests.resized.\(format).\(width)")
        await context.model.send(.video(.setMode(.video)))
        let pills = StatePills.current(context)
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let row = VideoStatusRow(format: format, styleName: "Presetpro - Golden Hour", isRecording: true, pills: pills) {
                RecordingStatusView(state: .paused(elapsed: .seconds(3)), timecode: MovieTimecode(frameNumber: 90, frameRate: 30))
            }
            .environment(\.layoutDirection, direction)
            let frames = Frames()
            // One renderer, so the row stays the same view while the size changes.
            let renderer = ImageRenderer(
                content: Self.reporting(row.environment(\.dynamicTypeSize, .large), width: width, to: frames))
            for size in [DynamicTypeSize.xSmall, .large, .xLarge, .xxxLarge, .accessibility1, .xxxLarge, .large, .xSmall, .large] {
                renderer.content = Self.reporting(row.environment(\.dynamicTypeSize, size), width: width, to: frames)
                _ = renderer.uiImage
                let new = Self.frames(of: row.environment(\.dynamicTypeSize, size), width: width)
                #expect(new.count == VideoStatusRowPart.allCases.count)
                #expect(frames.parts.count == new.count, "\(size), \(direction)")
                for (part, frame) in new {
                    let kept = frames.parts[part] ?? .null
                    #expect(
                        abs(kept.minX - frame.minX) <= 0.5 && abs(kept.minY - frame.minY) <= 0.5
                            && abs(kept.width - frame.width) <= 0.5 && abs(kept.height - frame.height) <= 0.5,
                        "\(part) at \(size), \(direction): \(kept) in the row that stays, \(frame) in a new row")
                }
            }
        }
    }

    /// Under the clock a format keeps one line where it fits, also with a long LUT name, which is cut. Only a
    /// name wider than the line takes two.
    @Test(arguments: [(VideoFormat.standard, 1), (.proResRAW, 1), (.proResRAWHQ, 1), (.appleLog2ProResProxy, 2)])
    func theFormatUnderTheClockKeepsOneLineWhereItFits(format: VideoFormat, lines: Int) async {
        let context = await context("VideoPillTests.under.\(format)")
        await context.model.send(.video(.setMode(.video)))
        let pills = StatePills.current(context)
        let line = UIHostingController(rootView: Text(verbatim: "ProRes").font(NopeFont.status).dynamicTypeSize(.xxxLarge))
            .sizeThatFits(in: CGSize(width: 2000, height: 2000)).height
        for styleName in [nil, "Presetpro - Golden Hour Portrait Film Warm.jpg"] {
            let parts = Self.frames(
                of: VideoStatusRow(format: format, styleName: styleName, isRecording: true, pills: pills) {
                    RecordingStatusView(state: .recording(since: .now), timecode: MovieTimecode(frameNumber: 90, frameRate: 30))
                }
                .environment(\.dynamicTypeSize, .xxxLarge), width: 343)
            let height = parts[.format]?.height ?? 0
            #expect(Int((height / line).rounded()) == lines, "\(String(describing: styleName)): \(parts), a line is \(line)")
        }
    }

    /// Under the clock the format starts where the line does, whatever room is left for a LUT's name.
    @Test(arguments: VideoFormat.allCases, [343.0, 370, 408])
    func theFormatUnderTheClockStartsWithTheLine(format: VideoFormat, width: Double) async throws {
        let context = await context("VideoPillTests.edge.\(format).\(width)")
        await context.model.send(.video(.setMode(.video)))
        let pills = StatePills.current(context)
        for textSize in [DynamicTypeSize.xLarge, .xxLarge, .xxxLarge] {
            let parts = Self.frames(
                of: VideoStatusRow(format: format, styleName: "Presetpro - Golden Hour", isRecording: true, pills: pills) {
                    RecordingStatusView(state: .recording(since: .now), timecode: MovieTimecode(frameNumber: 90, frameRate: 30))
                }
                .environment(\.dynamicTypeSize, textSize), width: width)
            let clock = try #require(parts[.clock])
            let name = try #require(parts[.format])
            if name.minY >= clock.midY { #expect(name.minX <= 0.5, "\(textSize): \(parts)") }
        }
    }

    /// On an iPhone held sideways, at the smallest one's bar and at a large one's: no part covers another or
    /// leaves the line, and at the default text size the line keeps to the bar's 44 points, with every
    /// value a recording can have.
    @Test(arguments: VideoControlsTests.offeredFormats, [399.0, 640])
    func theSidewaysStatusRowStaysInItsBar(format: VideoFormat, width: Double) async throws {
        let context = await context("VideoPillTests.sideways.\(format).\(width)")
        await context.model.send(.video(.setMode(.video)))
        let pills = StatePills.current(context)
        #expect(pills.count >= 3)
        let plan = try #require(VideoControlsTests.plan(format))
        let forms = VideoText.statusLines(plan, style: "Presetpr…ilm Warm")
        for textSize in [DynamicTypeSize.large, .xxxLarge, .accessibility1] {
            let row = SidewaysVideoStatusRow(showsLine: true, pills: pills) {
                RecordingStatusView(state: .recording(since: .now), timecode: MovieTimecode(frameNumber: 90, frameRate: 30))
            } line: {
                TwoLineStatusText(forms: forms).nopeHitTarget()
            }
            .environment(\.dynamicTypeSize, textSize)
            let parts = Self.frames(of: row, width: width)
            #expect(parts.count == VideoStatusRowPart.allCases.count, "\(textSize): \(parts)")
            for (part, frame) in parts {
                #expect(frame.minX >= -0.5 && frame.maxX <= width + 0.5, "\(part) leaves the line, \(textSize): \(parts)")
                for (other, otherFrame) in parts where other != part {
                    #expect(!frame.insetBy(dx: 0.5, dy: 0.5).intersects(otherFrame), "\(part) covers \(other), \(textSize): \(parts)")
                }
            }
            let size = UIHostingController(rootView: row).sizeThatFits(in: CGSize(width: width, height: 2000))
            if textSize == .large { #expect(size.height <= NopeSize.minTarget + 0.5) }
        }
    }

    /// The least width the format line gets sideways holds every format's name on two lines, inside its backing.
    @Test(arguments: VideoFormat.allCases) func theSidewaysLineHoldsEveryNameOnTwoLines(format: VideoFormat) {
        let width = SidewaysVideoStatusRow<Text, Text>.defaultLeastLineWidth - 2 * NopeSpace.s
        func height(_ text: String) -> CGFloat {
            UIHostingController(rootView: Text(verbatim: text).font(NopeFont.status).dynamicTypeSize(.large))
                .sizeThatFits(in: CGSize(width: width, height: 2000)).height
        }
        #expect(height(VideoText.name(of: format)) <= height("Two\nlines") + 0.5)
    }

    /// The longest form that fits two lines is shown; the last one wraps rather than being cut. In clean view
    /// the row has no format line.
    @Test func theSidewaysLineTakesTheFormThatFits() {
        func size(_ view: some View, _ width: CGFloat) -> CGSize {
            UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: 2000))
        }
        let short = TwoLineStatusText(forms: ["HEVC"], symbol: "externaldrive")
        let both = TwoLineStatusText(forms: [String(repeating: "Processed ", count: 12), "HEVC"], symbol: "externaldrive")
        #expect(size(both, 150) == size(short, 150))
        #expect(size(both, 1500).width > size(short, 1500).width)
        let row = { (showsLine: Bool) in
            SidewaysVideoStatusRow(showsLine: showsLine, pills: []) { Text(verbatim: "REC") } line: { short.nopeHitTarget() }
        }
        #expect(size(row(false), 400).height < size(row(true), 400).height)
    }

    /// Keeps the frames a drawing found.
    private final class Frames {
        /// The frames, by part.
        var parts: [VideoStatusRowPart: CGRect] = [:]
    }

    /// The frames the parts of a row are drawn in, at a width.
    private static func frames(of row: some View, width: CGFloat) -> [VideoStatusRowPart: CGRect] {
        let frames = Frames()
        _ = ImageRenderer(content: reporting(row, width: width, to: frames)).uiImage
        return frames.parts
    }

    /// A row at a width that writes down the frames its parts are drawn in.
    private static func reporting(_ row: some View, width: CGFloat, to frames: Frames) -> some View {
        row.frame(width: width).overlayPreferenceValue(VideoStatusRowParts.self) { parts in
            GeometryReader { proxy in
                let _ = frames.parts = parts.mapValues { proxy[$0] }
                Color.clear
            }
        }
    }

    /// Asked how narrow it can be, the format answers with its whole name's width, as a button and while
    /// recording: the row then knows when the parts don't fit.
    @Test(arguments: [VideoFormat.standard, .appleLog2ProRes], [false, true])
    func theFormatNeverSaysItCanBeNarrowerThanItsName(format: VideoFormat, isRecording: Bool) {
        func least(_ view: some View) -> CGFloat {
            UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 0, height: 2000)).width
        }
        let name = least(Text(verbatim: VideoText.name(of: format)).font(NopeFont.status).fixedSize())
        #expect(name > NopeSize.minTarget)
        for styleName in [nil, "Presetpro - Golden Hour Portrait Film Warm.jpg"] {
            let status = VideoFormatStatus(format: format, styleName: styleName, isRecording: isRecording)
                .environment(\.openSettingsAt, OpenSettingsAction { _ in })
            #expect(least(status) >= name - 0.5)
        }
    }

    /// A target is at least 44 points in each direction, and as large as its content beyond that.
    @Test func aTargetIsAtLeastTheMinimum() {
        func size(_ width: CGFloat, _ height: CGFloat) -> CGSize {
            UIHostingController(rootView: MinimumTargetLayout { Color.clear.frame(width: width, height: height) })
                .sizeThatFits(in: CGSize(width: 0, height: 0))
        }
        #expect(size(20, 28) == CGSize(width: 44, height: 44))
        #expect(size(120, 60) == CGSize(width: 120, height: 60))
    }

    /// The LUT's name on the line both Photo and Video use: a name that fits whole always shows, a long one is
    /// cut, and with room for less than about four characters it is left out with its dot.
    @Test func aNameWithAlmostNoRoomIsLeftOut() {
        func width(_ name: String, room: CGFloat?) -> CGFloat {
            let text = NameOrNothingLayout(least: 48) { Text(verbatim: "· " + name).font(NopeFont.status).lineLimit(1) }
            return UIHostingController(rootView: text).sizeThatFits(in: CGSize(width: room ?? 2000, height: 100)).width
        }
        let short = width("BW", room: nil)
        #expect(short > 0 && short < 48)
        #expect(abs(width("BW", room: short) - short) <= 0.5, "a short name that fits always shows")
        #expect(width("BW", room: short - 6) == 0)
        #expect(width("Portrait at Dusk", room: 40) == 0)
        #expect(width("Portrait at Dusk", room: 60) > 48)
        #expect(UIHostingController(rootView: NameOrNothingLayout(least: 48) {}).sizeThatFits(in: CGSize(width: 90, height: 90)) == .zero)
    }

    /// In clean view the line has no format, and at accessibility sizes the format is under the clock.
    @Test func theStatusRowHasEveryForm() {
        func height(_ format: VideoFormat?, _ textSize: DynamicTypeSize) -> CGFloat {
            let row = VideoStatusRow(format: format, styleName: nil, isRecording: false, pills: []) { Text(verbatim: "REC") }
            return UIHostingController(rootView: row.environment(\.dynamicTypeSize, textSize))
                .sizeThatFits(in: CGSize(width: 370, height: 2000)).height
        }
        #expect(height(.standard, .large) >= height(nil, .large))
        #expect(height(.standard, .accessibility3) > height(nil, .accessibility3))
        #expect(VideoFormatStatus.twoLineName(of: .appleLogProRes) == "Apple Log\u{A0}·\nProRes 422 HQ")
        #expect(VideoFormatStatus.twoLineName(of: .proResRAWHQ) == "ProRes\nRAW HQ")
        #expect(VideoFormatStatus.twoLineName(of: .proResRAW) == VideoText.name(of: VideoFormat.proResRAW))
    }

    @Test func aLongNameIsCutOnALineOfValues() {
        #expect(StatusLUTName.shortened("Warm.cube") == "Warm")
        let long = StatusLUTName.shortened("Presetpro - Golden Hour Portrait Film Warm.jpg")
        #expect(long == "Presetpr…ilm Warm" && long.count <= StatusLUTName.maximumShortened)
    }

    @Test(arguments: [
        ("Presetpro - Sunset.jpg", "Presetpro - Sunset"), ("Warm.CUBE", "Warm"), ("Film v1.2", "Film v1.2"), ("Warm", "Warm"),
        (".jpg", ".jpg"), ("Dusk.", "Dusk."),
    ])
    func theCameraLeavesOffAFileNameEnding(name: String, shown: String) {
        #expect(StatusLUTName.shown(name) == shown)
    }

    /// Photo's status shows a long name the same way.
    @Test func aLongLUTNameStaysInItsRoomInPhoto() {
        func size(_ styleName: String?, _ textSize: DynamicTypeSize = .large) -> CGSize {
            let chip = FormatChip(format: .bayerRAW(pixelFormat: "bggr"), savedFormats: [.raw, .heif], styleName: styleName) {}
                .environment(\.dynamicTypeSize, textSize)
            return UIHostingController(rootView: chip).sizeThatFits(in: CGSize(width: 300, height: 2000))
        }
        let long = "Portrait at Dusk Beside the Harbor in Winter"
        #expect(size(long).width <= 300 && size(long).height == size(nil).height)
        #expect(size(long, .accessibility3).width <= 300 && size(long, .accessibility3).height > size(nil, .accessibility3).height)
    }

    /// A long name is cut on the format's line, whose height stays; at accessibility sizes it wraps,
    /// so it is whole. Neither is wider than its room.
    @Test(arguments: [false, true])
    func aLongLUTNameStaysInItsRoom(isRecording: Bool) {
        func size(_ styleName: String?, _ textSize: DynamicTypeSize = .large, width: CGFloat = 260) -> CGSize {
            let status = VideoFormatStatus(format: .standard, styleName: styleName, isRecording: isRecording)
                .environment(\.openSettingsAt, OpenSettingsAction { _ in })
                .environment(\.dynamicTypeSize, textSize)
            return UIHostingController(rootView: status).sizeThatFits(in: CGSize(width: width, height: 2000))
        }
        let long = "Portrait at Dusk Beside the Harbor in Winter"
        #expect(size("Warm").width > size(nil).width)
        #expect(size(long).width <= 260 && size(long).height == size("Warm").height)
        let wrapped = size(long, .accessibility3)
        #expect(wrapped.width <= 260 && wrapped.height > size(nil, .accessibility3).height)
    }
}
