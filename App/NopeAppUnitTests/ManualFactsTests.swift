import Foundation
@testable import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The facts the manual states (`manual/facts.json`) match the code, one case per fact (the
/// manual's design, section 14.3, "Facts").
///
/// Each fact has its English `text`, a `compare` sentence naming the code value it must equal,
/// and an optional `gate` from `manual/gates.json`. Each case reads that value from the code and
/// builds the English words for it, so a change to a default, a limit or a name fails here
/// until the manual says the same. The derivations read the constants; they never repeat the
/// number they are compared with.
///
/// A fact whose gate is pending is not compared while it is pending, but it still needs a case,
/// so nobody forgets it when the gate ships.
@MainActor
struct ManualFactsTests {
    /// The repository root, found from this file's path.
    nonisolated static let repositoryRoot = URL(filePath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// One fact of `manual/facts.json`.
    struct Fact: Decodable, Sendable {
        /// The English words the manual uses for the fact.
        let text: String
        /// What the fact must equal in the code, for the person writing its case.
        let compare: String
        /// The gate in `manual/gates.json` that decides whether the fact is true yet, or `nil`.
        let gate: String?
    }

    /// One gate of `manual/gates.json`.
    struct Gate: Decodable, Sendable {
        /// `pending`, `shipped` or `dropped` (`manual/FORMAT.md`).
        let state: String
    }

    /// How a fact is checked.
    enum FactCase: Sendable {
        /// The English words the code gives for the fact. It throws when a value it needs
        /// can't be read.
        case compare(@MainActor @Sendable () throws -> String)

        /// The fact is about a feature that is not in the code yet: its gate must still be
        /// pending. When the gate ships, this case fails until a real comparison replaces it.
        case pending(gate: String)
    }

    /// The facts of `manual/facts.json`, by identifier.
    ///
    /// - Throws: When the file can't be read or decoded.
    nonisolated static func facts() throws -> [String: Fact] {
        let data = try Data(contentsOf: repositoryRoot.appending(path: "manual/facts.json"))
        return try JSONDecoder().decode([String: Fact].self, from: data)
    }

    /// The gates of `manual/gates.json`, by identifier.
    ///
    /// - Throws: When the file can't be read or decoded.
    nonisolated static func gates() throws -> [String: Gate] {
        let data = try Data(contentsOf: repositoryRoot.appending(path: "manual/gates.json"))
        return try JSONDecoder().decode([String: Gate].self, from: data)
    }

    /// The fact identifiers, sorted, one test argument each.
    ///
    /// - Throws: When `manual/facts.json` can't be read or decoded.
    nonisolated static func factIDs() throws -> [String] {
        try facts().keys.sorted()
    }

    /// The case of every fact, by fact identifier. Each closure reads the value its fact's
    /// `compare` names and returns the English words for it.
    static let cases: [String: FactCase] = [
        "formats.rawName": .compare { FormatsSettingsView.name(of: .raw) },
        "fastShutter.default": .compare { try FactWords.english(FastShutterText.name(FactWords.newSettings().fastShutter)) },
        "mirrorFrontCamera.default": .compare { FactWords.onOff(FactWords.newSettings().mirrorsFrontCamera) },
        "processedMarker.default": .compare { FactWords.onOff(FactWords.newSettings().showsProcessedMarker) },
        "video.twoFilesRate": .compare { VideoText.frameRate(VideoPlan.fastestRateOfTwoFiles) },
        "video.twoOpenGateFilesRate": .compare { VideoText.frameRate(VideoPlan.fastestRateOfTwoOpenGateFiles) },
        "overlayOpacity.default": .compare { "\(FactorySettingsConfig.values.overlayOpacity.percent)%" },
        "overlayOpacity.lowest": .compare { "\(OverlayOpacity.percentRange.lowerBound)%" },
        "lensButtonsInMillimeters.default": .compare { FactWords.onOff(FactorySettingsConfig.values.showsFocalLengths) },
        "noRAWOnLensButtons.default": .compare { FactWords.onOff(FactWords.newSettings().showsNoRAWOnLensButtons) },
        "distortionCorrection.default": .compare { FactWords.onOff(FactWords.newSettings().correctsDistortion) },
        "processed.quality": .compare { CaptureConfig.options.processed.compressionQuality.lossyCompressionQuality.map { String($0) } ?? "" },
        "copies.quality": .compare { FilesConfig.copyQuality.lossyCompressionQuality.map { String($0) } ?? "" },
        "pictureStyles.capacity": .compare { String(PictureStylesConfig.capacity) },
        "pictureStyles.tableSizes": .compare {
            "\(ColorLookupTable.sizeRange.lowerBound) to \(ColorLookupTable.sizeRange.upperBound)"
        },
        "pictureStyles.fileLimit": .compare { "\(CubeFile.maximumFileSize / 1_048_576) MB" },
        "copies.heifBitDepth": .compare { "\(FilesConfig.heifBitDepth.rawValue)-bit" },
        "copies.colorSpaces": .compare {
            FactWords.list(OutputColorSpace.allCases.map { CopiesSettingsView.name(of: $0) }, "or")
        },
        "copies.colorSpaceDefault": .compare { CopiesSettingsView.name(of: DevelopedFileOptions().colorSpace) },
        "pairedWithRAW.default": .compare { try FactWords.english(FormatsSettingsView.name(of: FactWords.newSettings().rawPairing)) },
        "photoSize.default": .compare { FactWords.defaultPhotoSizeWords() },
        "pinch.default": .compare { try FactWords.english(PinchText.name(FactWords.newSettings().pinch)) },
        "magnify.scale": .compare { "\(FactWords.spelledOut(FocusMagnifier.scale)) times" },
        "overlays.default": .compare {
            let options = OverlayOptions()
            let switches = [
                options.showsGrid, options.showsLevel, options.showsFocusPeaking, options.showsHistogram,
                options.showsLiveReadout, options.showsZebras, options.showsFalseColor,
            ]
            return FactWords.onOff(switches.contains(true))
        },
        "peakingColor.default": .compare { FocusPeakingText.name(of: FactorySettingsConfig.values.overlays.focusPeakingColor) },
        "peakingColor.choices": .compare { FactWords.list(FocusPeakingColor.allCases.map { FocusPeakingText.name(of: $0) }, "or") },
        "peakingStrength.default": .compare {
            FocusPeakingText.name(of: FactorySettingsConfig.values.overlays.focusPeakingStrength)
        },
        "peakingStrength.choices": .compare {
            FactWords.list(FocusPeakingStrength.allCases.map { FocusPeakingText.name(of: $0) }, "or")
        },
        "zebraLevel.default": .compare { FalseColorText.name(of: OverlayOptions().zebraLevel) },
        "zebraLevel.choices": .compare { FactWords.list(ZebraLevel.allCases.map { FalseColorText.name(of: $0) }, "or") },
        "gridStyle.default": .compare { try FactWords.english(OverlaySettingsView.name(of: OverlayOptions().gridStyle)) },
        "focusOnFaces.default": .compare { FactWords.onOff(FactWords.newSettings().followsFaces) },
        "cameraControl.default": .compare { FactWords.onOff(!FactorySettingsConfig.values.captureControlItems.isEmpty) },
        "lockControls.default": .compare { FactWords.onOff(FactorySettingsConfig.values.offersControlsLock) },
        "lockControls.hold": .compare { "\(FactWords.plain(ControlsLockText.holdSeconds)) second" },
        "opticalStabilization.default": .compare { FactWords.onOff(FactorySettingsConfig.values.stabilizesLens) },
        "uncompressedSound.default": .compare { FactWords.onOff(VideoConfig.settings.recordsUncompressedSound) },
        "soundProcessing.default": .compare { FactWords.onOff(VideoConfig.settings.usesSystemSoundProcessing) },
        "smoothFocus.videoDefault": .compare { FactWords.onOff(VideoConfig.settings.smoothsFocus) },
        "flash.default": .compare { try FactWords.english(FlashText.name(of: FactWords.newSettings().flashMode)) },
        "light.defaultBrightness": .compare { FactWords.percent(LightModel.defaultTorchLevel) },
        "light.brightnessLevels": .compare { FactWords.list(DriveConfig.options.torchLevels.map { FactWords.percent($0) }, "and") },
        "manualControls.default": .compare { FactWords.onOff(ManualControlsModel(driveOptions: DriveConfig.options, backend: nil).isEnabled) },
        "manual.compensationLimit": .compare { "\(FactWords.plain(ControlScale.maximumCompensation)) EV" },
        "manual.exposureStep": .compare { FactWords.stopFraction(ControlScale.thirdStop) },
        "manual.focusSteps": .compare { String(Int((1 / ControlScale.focusStep).rounded())) },
        "manual.whiteBalanceStep": .compare { "\(FactWords.plain(ControlScale.temperatureStep)) K" },
        "manual.whiteBalanceRange": .compare {
            let range = WhiteBalance.temperatureRange
            return "\(FactWords.grouped(range.lowerBound)) K to \(FactWords.grouped(range.upperBound)) K"
        },
        "manualTools.meteringDefault": .compare { ControlText.name(ManualSettings.automatic.metering) },
        "selfTimer.delays": .compare {
            FactWords.list(SelfTimerDelay.allCases.map { String($0.seconds) }, "or") + " seconds"
        },
        "selfTimer.firstDelay": .compare { FactWords.count(FactWords.newSettings().timerDelay.seconds, "second") },
        "burst.maximum": .compare { String(DriveConfig.options.maximumBurstFrames) },
        "burst.slowRate": .compare { BurstSpeed.slow.maximumPhotosPerSecond.map(String.init) ?? "no limit" },
        "burst.slowMinimum": .compare { FactWords.plain(DriveModel.slowBurstMinimumFastRate) },
        "burst.speedDefault": .compare { try FactWords.english(BurstSpeedText.name(FactWords.newSettings().burstSpeed)) },
        "bracket.default": .compare {
            let bracket = BracketSettings.standard
            return "\(FactWords.count(bracket.frameCount, "frame")), \(FactWords.plain(bracket.step)) EV apart, "
                + BracketText.name(bracket.order).lowercased()
        },
        "interval.default": .compare { FactWords.intervalWords(ManualControlsModel(driveOptions: DriveConfig.options, backend: nil).interval) },
        "interval.photoRange": .compare {
            let counts = IntervalSettings.countRange
            let hours = try FactWords.wholeHours(IntervalSettings.durationRange.upperBound)
            return "from \(counts.lowerBound) to \(counts.upperBound) photos, or a time of up to \(FactWords.count(hours, "hour"))"
        },
        "astro.defaults": .compare {
            "\(FactWords.count(AstroModel.defaultFrameCount, "frame")) with a start delay of "
                + FactWords.count(AstroModel().startDelay.seconds, "second")
        },
        "liveActivity.default": .compare { FactWords.onOff(FactWords.newSettings().showsLiveActivity) },
        "lastPhoto.sessionLimit": .compare { FactWords.count(NopeConfiguration.app.viewer.maximumRecords, "photo") },
        "lastPhoto.previews": .compare { String(NopeConfiguration.app.viewer.maximumPreviews) },
        "details.removeAllDefault": .compare { FactWords.onOff(MetadataSettings().removesAllOptionalDetails) },
        "location.default": .compare {
            FactWords.onOff(MetadataSettings().isOn(.location) || NopeConfiguration.app.itemsOnWhenCustomizing.contains(.location))
        },
        "colorSpaceTags.default": .compare { FactWords.onOff(MetadataSettings().writesColorSpaceTags) },
        "signing.default": .compare { FactWords.onOff(MetadataSettings().signsPhotos) },
        "assistantAccess.default": .compare { FactWords.onOff(FactWords.newSettings().assistantAccess) },
        "assistantAsk.default": .compare { String(localized: AssistantAccessText.name(of: FactWords.newSettings().assistantAsk)) },
        "flickerHint.quietTime": .compare {
            try FactWords.count(FactWords.wholeHours(Double(FactWords.wholeSeconds(TimingConfig.options.flickerHintQuietTime))), "hour")
        },
        "tooBrightHint.quietTime": .compare {
            try FactWords.count(FactWords.wholeHours(Double(FactWords.wholeSeconds(TimingConfig.options.tooBrightHintQuietTime))), "hour")
        },
        "tooCloseHint.quietTime": .compare {
            try FactWords.count(FactWords.wholeHours(Double(FactWords.wholeSeconds(TimingConfig.options.closeUpHintQuietTime))), "hour")
        },
        "steadyHint.quietTime": .compare {
            try FactWords.count(FactWords.wholeHours(Double(FactWords.wholeSeconds(TimingConfig.options.steadyHintQuietTime))), "hour")
        },
        "warnings.lowStoragePhotos": .compare { String(TimingConfig.options.lowStoragePhotoCount) },
        "warnings.lowBattery": .compare { FactWords.percent(TimingConfig.options.lowBatteryLevel) },
        "recording.pauseLimit": .compare {
            try FactWords.count(FactWords.wholeMinutes(TimingConfig.options.recordingPauseLimit), "minute")
        },
        "warnings.recordingBattery": .compare { FactWords.percent(TimingConfig.options.seriesStopBatteryLevel) },
        "cleanView.startDefault": .compare { FactWords.onOff(FactWords.newSettings().startsInCleanView) },
        "nightMode.default": .compare { FactWords.onOff(FactWords.newSettings().isNightModeOn) },
        "keepScreenOn.default": .compare { FactWords.onOff(FactWords.newSettings().keepsScreenOn) },
        "dimAfter.choices": .compare {
            let delays = KeepScreenOnRule.DimDelays.standard
            // Never has no delay, so it drops out here, as the fact leaves it out. The choices
            // under an hour are listed in minutes, then the hour ones by themselves (issue #260).
            let all = DimAfter.allCases.compactMap { delays.delay(for: $0) }
            let minutes = try all.filter { $0 < .seconds(3600) }.map { try String(FactWords.wholeMinutes($0)) }
            let hours = try all.filter { $0 >= .seconds(3600) }.map { try FactWords.count(FactWords.wholeHours(Double(FactWords.wholeSeconds($0))), "hour") }
            return FactWords.list(minutes, "or") + " minutes" + (hours.isEmpty ? "" : ", or " + FactWords.list(hours, "or"))
        },
        "dimAfter.default": .compare {
            let choice = FactWords.newSettings().dimAfter
            guard choice == DimAfter.standard else { return "a new NopeSettings() doesn't use DimAfter.standard" }
            guard let delay = KeepScreenOnRule.DimDelays.standard.delay(for: choice) else { return "never" }
            return try FactWords.count(FactWords.wholeMinutes(delay), "minute")
        },
        "keepScreenOn.hotDim": .compare {
            FactWords.count(FactWords.wholeSeconds(KeepScreenOnRule.standard.lowPowerDimDelay), "second")
        },
        "keepScreenOn.limit": .compare {
            try FactWords.count(FactWords.wholeHours(Double(FactWords.wholeSeconds(KeepScreenOnRule.standard.limit))), "hour")
        },
        "presets.nameLength": .compare { String(DriveConfig.options.maximumPresetNameLength) },
        "focusBracket.startDelayDefault": .compare {
            BracketModel().focusStartDelay.map { FactWords.count($0.seconds, "second") } ?? "no delay"
        },
        "shutterSound.default": .compare { FactWords.onOff(FactWords.newSettings().shutterSound) },
        "lastPhoto.opensDefault": .compare { LastPhotoOpensText.string(FactWords.newSettings().lastPhotoOpens) },
        "watch.resultShownFor": .compare { try FactWords.count(FactWords.wholeMinutes(WatchRemote.resultShownFor), "minute") },
    ]

    /// Every fact in `manual/facts.json` has a case here, and every case here has its fact.
    @Test func everyFactHasOneCaseAndEveryCaseAFact() throws {
        let factIDs = try Set(Self.facts().keys)
        let caseIDs = Set(Self.cases.keys)
        #expect(factIDs.subtracting(caseIDs).sorted() == [], "facts in manual/facts.json with no case here")
        #expect(caseIDs.subtracting(factIDs).sorted() == [], "cases here for facts not in manual/facts.json")
    }

    /// The fact's English text equals the words its case builds from the code, unless its gate
    /// is pending; a `.pending` case passes only while its gate is pending.
    ///
    /// - Parameter id: The fact's identifier in `manual/facts.json`.
    @Test(arguments: try ManualFactsTests.factIDs())
    func factMatchesTheCode(id: String) throws {
        let facts = try Self.facts()
        let fact = try #require(facts[id])
        let factCase = try #require(Self.cases[id], "no case for \(id)")
        let gates = try Self.gates()
        if let gate = fact.gate {
            #expect(gates[gate] != nil, "\(id): gate \(gate) is not in manual/gates.json")
        }
        switch factCase {
        case .pending(let gate):
            #expect(fact.gate == gate, "\(id): its gate in manual/facts.json is not \(gate)")
            // Once the feature ships, the fact must be compared with the code like the others.
            #expect(
                gates[gate]?.state == "pending",
                "\(id): gate \(gate) is no longer pending; replace .pending with a comparison with the code")
        case .compare(let words):
            // A fact gated on a pending decision may not be true yet, so it isn't compared.
            if let gate = fact.gate, gates[gate]?.state == "pending" { return }
            let fromCode = try words()
            #expect(fromCode == fact.text, "\(id): the code gives \"\(fromCode)\"; compare: \(fact.compare)")
        }
    }
}

/// Builds the English words of a fact from code values, the way the manual writes them.
///
/// The words are built here, not formatted for the device's locale, because `facts.json` holds
/// the US English text whatever language the tests run in.
enum FactWords {
    /// A new settings object with nothing stored, so every value is its default.
    ///
    /// Each call uses a store of its own, so no test's changes leak into another.
    @MainActor
    static func newSettings() -> NopeSettings {
        let suite = "ManualFactsTests.\(UUID().uuidString)"
        let store = MemoryDefaults(name: suite)
        store.removePersistentDomain(forName: suite)
        return NopeSettings(defaults: store)
    }

    /// "on" or "off", as facts write a switch's default.
    ///
    /// - Parameter isOn: Whether the switch is on.
    static func onOff(_ isOn: Bool) -> String {
        isOn ? "on" : "off"
    }

    /// Items joined as an English list: "A or B", "A, B and C", or with `serialComma`
    /// "A, B, and C".
    ///
    /// - Parameters:
    ///   - items: The items, in order.
    ///   - conjunction: "and" or "or".
    ///   - serialComma: Whether a comma comes before the conjunction in a list of three or more.
    static func list(_ items: [String], _ conjunction: String, serialComma: Bool = false) -> String {
        guard let last = items.last else { return "" }
        let head = items.dropLast()
        switch head.count {
        case 0: return last
        case 1: return "\(head[head.startIndex]) \(conjunction) \(last)"
        default: return head.joined(separator: ", ") + (serialComma ? "," : "") + " \(conjunction) \(last)"
        }
    }

    /// A count with its unit, "1 second" or "3 seconds".
    ///
    /// - Parameters:
    ///   - number: The count.
    ///   - unit: The unit's singular, such as "second".
    static func count(_ number: Int, _ unit: String) -> String {
        number == 1 ? "1 \(unit)" : "\(number) \(unit)s"
    }

    /// A number without a fraction when it is whole, "3" for 3.0, otherwise as Swift writes it.
    ///
    /// - Parameter value: The number.
    static func plain(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }

    /// A fraction as a whole percentage, "25%" for 0.25.
    ///
    /// - Parameter fraction: The fraction, 0 to 1.
    static func percent(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }

    /// A whole number with US thousands separators, "2,500".
    ///
    /// - Parameter value: The number.
    static func grouped(_ value: Double) -> String {
        Int(value).formatted(.number.locale(Locale(identifier: "en_US")))
    }

    /// A whole number spelled out in English, "three" for 3.
    ///
    /// - Parameter value: The number.
    static func spelledOut(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .spellOut
        return formatter.string(from: NSNumber(value: value)) ?? plain(value)
    }

    /// An exposure step in words, "a third of a stop" for 1/3 EV.
    ///
    /// - Parameter step: The step, in EV.
    static func stopFraction(_ step: Double) -> String {
        let denominator = (1 / step).rounded()
        guard abs(1 / denominator - step) < 1e-9 else { return "\(step) EV" }
        switch Int(denominator) {
        case 1: return "a full stop"
        case 2: return "half a stop"
        case 3: return "a third of a stop"
        default: return "1/\(Int(denominator)) of a stop"
        }
    }

    /// The whole seconds of a duration.
    ///
    /// - Parameter duration: The duration.
    static func wholeSeconds(_ duration: Duration) -> Int {
        Int(duration.components.seconds)
    }

    /// The whole minutes of a duration.
    ///
    /// - Parameter duration: The duration.
    /// - Throws: When the duration isn't a whole number of minutes, so a fact in minutes can't
    ///   describe it.
    static func wholeMinutes(_ duration: Duration) throws -> Int {
        let seconds = wholeSeconds(duration)
        try #require(seconds % 60 == 0 && duration.components.attoseconds == 0, "\(duration) is not whole minutes")
        return seconds / 60
    }

    /// The whole hours of a number of seconds.
    ///
    /// - Parameter seconds: The time, in seconds.
    /// - Throws: When the time isn't a whole number of hours.
    static func wholeHours(_ seconds: Double) throws -> Int {
        try #require(seconds.truncatingRemainder(dividingBy: 3600) == 0, "\(seconds) s is not whole hours")
        return Int(seconds / 3600)
    }

    /// An interval series in words, "a photo every 10 seconds, 10 photos".
    ///
    /// - Parameter settings: The series.
    static func intervalWords(_ settings: IntervalSettings) -> String {
        let every = "a photo every \(count(Int(settings.interval), "second"))"
        switch settings.stopAfter {
        case .numberOfPhotos: return "\(every), \(count(settings.count, "photo"))"
        case .time: return "\(every), for \(count(Int(settings.duration), "second"))"
        }
    }

    /// "the smallest size" when a lens's default photo size is its smallest and new settings
    /// use it, from a lens whose sizes are deliberately listed largest first.
    @MainActor
    static func defaultPhotoSizeWords() -> String {
        let lens = Lens(
            id: "facts", kind: .wide, bayerRAWFormat: nil,
            photoDimensions: [PhotoDimensions(width: 8064, height: 6048), PhotoDimensions(width: 4032, height: 3024)])
        let smallest = lens.photoDimensions.min { $0.pixelCount < $1.pixelCount }
        let isSmallest = lens.defaultPhotoSize == smallest && newSettings().photoSize(for: lens) == smallest
        return isSmallest ? "the smallest size" : "not the smallest size"
    }

    /// The English words of a SwiftUI `Text` built from the app's strings.
    ///
    /// SwiftUI has no API that turns a `Text` into a string, so this reads its storage by
    /// reflection: a verbatim string, a `LocalizedStringResource`, or a `LocalizedStringKey`
    /// with its bundle and table, which it looks up as the tests' language (English) reads it.
    ///
    /// - Parameter text: The text.
    /// - Throws: When the storage holds none of those, for example after a SwiftUI change.
    static func english(_ text: Text) throws -> String {
        try #require(words(in: text, depth: 0), "the words of a Text could not be read by reflection")
    }

    /// The words stored somewhere in `value`, searched depth first.
    ///
    /// - Parameters:
    ///   - value: A `Text`, or a value inside one.
    ///   - depth: How deep the search is, so a cycle can't recurse forever.
    private static func words(in value: Any, depth: Int) -> String? {
        guard depth < 12 else { return nil }
        if let resource = value as? LocalizedStringResource { return String(localized: resource) }
        var mirror: Mirror? = Mirror(reflecting: value)
        while let current = mirror {
            if let localized = localizedKeyWords(in: current) { return localized }
            for child in current.children {
                if child.label == "verbatim", let string = child.value as? String { return string }
                if let found = words(in: child.value, depth: depth + 1) { return found }
            }
            mirror = current.superclassMirror
        }
        return nil
    }

    /// The localized words of a `LocalizedStringKey` stored beside its bundle and table, as in
    /// `Text("Standard", bundle: .module)`, or `nil` when `mirror` holds no key.
    ///
    /// - Parameter mirror: The mirror of a value that may hold the key.
    private static func localizedKeyWords(in mirror: Mirror) -> String? {
        guard let key = mirror.children.lazy.compactMap({ $0.value as? LocalizedStringKey }).first,
            let keyString = Mirror(reflecting: key).children.first(where: { $0.label == "key" })?.value as? String
        else { return nil }
        // Every Text in NopeUI names its bundle; NopeUI's is the fallback if SwiftUI stores it
        // in a form this can't read.
        let bundle = mirror.children.lazy.compactMap { $0.value as? Bundle }.first ?? Bundle.module
        let table = mirror.children.first { $0.label == "table" || $0.label == "tableName" }?.value as? String
        return bundle.localizedString(forKey: keyString, value: keyString, table: table)
    }
}
