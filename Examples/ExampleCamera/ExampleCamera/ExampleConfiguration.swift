import Foundation
import NopeCore

/// Every value Example Camera passes to the package, written out in one place: the brand, the
/// controls' lists and timings, the whole configuration with its factory settings, the settings
/// store and the viewfinder's color table. The package has no default for any of them.
@MainActor
enum ExampleConfiguration {
    /// The names the package writes into files and logs.
    static let brand = NopeBrand(
        fullName: "Example Camera", signerName: "Example Camera",
        certificateName: "Example Camera signer", softwareName: "Example Camera",
        logSubsystem: "org.example.camera")

    /// The version written into each photo's software tag and signature.
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"

    /// The lists and limits of the controls. The example offers single photos only, so these
    /// are the smallest lists the package accepts.
    static let drive = DriveOptions(
        exposureBracketFrameCounts: [3], exposureBracketSteps: [1], focusBracketFrameCounts: [3],
        astroFrameCounts: [5], listedIntervals: [5], listedPhotoCounts: [10], maximumBurstFrames: 10,
        torchLevels: [1], maximumPresetNameLength: 30)!

    /// The timings and warning thresholds: the camera pauses after two idle minutes.
    static let timing = TimingOptions(
        idlePause: .seconds(120), previewIdleDelay: .seconds(10), constrainedPreviewIdleDelay: .seconds(3),
        lowStoragePhotoCount: 10, lowBatteryLevel: 0.05, seriesStopBatteryLevel: 0.1, dimmedBrightness: 0.2,
        liveActivityStaleMarginSeconds: 30, liveActivitySavingStaleSeconds: 60,
        liveActivityUnattendedStaleSeconds: 600, liveActivityMinimumUpdateInterval: 30,
        liveActivityEndedDuration: 120)

    /// The whole configuration: the package's documented metadata policy, the factory settings
    /// below, full auto on the default lens, copies developed with nothing added, and single-frame
    /// Bayer RAW wherever a lens has it.
    static let configuration = make(factorySettings: factorySettings)

    /// The factory settings: every setting at the package's built-in value (docs/PACKAGE.md),
    /// except the formats saved, which are HEIF only. Factory Defaults returns to them.
    static var factorySettings: NopeSettingsSnapshot {
        let builtIn = NopeSettings(store: InMemorySettingsStore(), configuration: make(factorySettings: .empty))
        var values = FactorySettings(builtIn)
        _ = values.save.setFormat(.heif, isSelected: true)
        _ = values.save.setFormat(.raw, isSelected: false)
        return NopeSettingsSnapshot(factory: values)
    }

    /// The configuration with the given factory settings.
    ///
    /// - Parameter factorySettings: What a fresh install and Factory Defaults start from.
    /// - Returns: The configuration.
    static func make(factorySettings: NopeSettingsSnapshot) -> NopeConfiguration {
        NopeConfiguration(
            metadataPolicy: .documented,
            factorySettings: factorySettings,
            factoryCamera: .factory,
            itemsOnWhenCustomizing: [.dateAndTime], itemsOutsideRemoveAll: [],
            development: DevelopmentOptions(
                luminanceNoiseReduction: 0, colorNoiseReduction: 0, sharpness: 0, lensCorrection: false,
                detail: 0, moireReduction: 0, localContrast: 0, localToneMapping: 0, toneCurveAmount: 0,
                look: .none),
            metadataText: MetadataTextOptions(genericCameraModel: "Camera")!,
            dngPreview: .none,
            viewer: ViewerLimits(
                maximumRecords: 10, maximumPreviews: 2, previewMaximumPixelSize: 1024,
                maximumHeldFileBytes: 33_554_432, thumbnailPixelSize: 128, previewQuality: 0.8),
            capture: CaptureOptions(
                raw: RAWSessionOptions(zeroShutterLag: true, responsiveCapture: true)!,
                processed: ProcessedCaptureOptions(
                    qualityPrioritization: .speed, zeroShutterLag: false, responsiveCapture: false,
                    fastCapturePrioritization: false, constantColor: false,
                    contentAwareDistortionCorrection: false, compressionQuality: .maximum)!,
                stabilizesBrackets: false, preferredBayerFormats: [],
                processedContainer: .heifWhereAvailable, preference: .bayerRAWWhereAvailable, frontLenses: .everyChoice),
            timing: timing,
            drive: drive)
    }

    /// The launch argument that keeps the settings in memory for one launch, so nothing is
    /// stored: `-ExampleCameraInMemorySettings`.
    static let inMemorySettingsArgument = "-ExampleCameraInMemorySettings"

    /// The settings store for a launch: in memory with ``inMemorySettingsArgument``, otherwise
    /// the app's standard defaults.
    ///
    /// - Parameter arguments: The process's launch arguments.
    /// - Returns: The store.
    static func settingsStore(arguments: [String]) -> any SettingsStoring {
        arguments.contains(inMemorySettingsArgument) ? InMemorySettingsStore() : UserDefaultsSettingsStore(.standard)
    }

    /// The viewfinder's color table, a slightly warm view read from the bundled `Warm.cube`, or
    /// `nil` when the file can't be read. It changes only the screen, never a photo.
    static let viewfinderTable: ColorLookupTable? = Bundle.main.url(forResource: "Warm", withExtension: "cube")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap { try? ColorLookupTable(cubeFile: $0) }

    /// The identifier of the LUT the example comes with: a fixed value, the same in every
    /// version, because the person's choice of it is kept under this identifier.
    static let warmLookID = PictureStyleID(rawValue: UUID(uuidString: "0F6E2B7C-3D5A-4E1B-9C2A-7A4D1E8B5F30")!)

    /// How a LUT is applied to a copy: its table is read as sRGB.
    static let lookRendering = PictureStyleRenderingOptions(tableSpace: .sRGB)

    /// The folder the LUT list is kept in. The example imports no LUT, so nothing is written
    /// there unless a later version lets the person reorder or turn off its own.
    static var looksFolder: URL { URL.applicationSupportDirectory.appending(path: "Looks") }

    /// The LUTs the example comes with: one, made from the bundled `Warm.cube`; none when the
    /// file can't be read.
    ///
    /// - Parameter name: The LUT's name, in the person's language.
    /// - Returns: The LUTs, for `PictureStyles(store:capacity:builtIn:)`.
    static func builtInLooks(name: String) -> [PictureStyle] {
        [viewfinderTable.flatMap { PictureStyle.builtIn(named: name, id: warmLookID, table: $0) }].compactMap(\.self)
    }
}
