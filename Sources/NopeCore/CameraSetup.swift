import Foundation

/// The camera's own state in a settings preset (issue #72): the lens, the manual exposure values,
/// Close-Up, the drive mode, bracketing, the interval series and the astro helper.
///
/// Stability: stable since 1.2.
///
/// These values belong to ``CameraModel``, not to ``NopeSettings``: the app doesn't remember them
/// between launches (AGENTS.md, "Cognitive": no surprise modes), so a preset keeps them itself.
/// ``CameraModel/cameraSetup`` reads them and ``CameraModel/applyCameraSetup(_:manualControlsOn:)``
/// sets them again through the same intents an interface sends, so every rule of the camera
/// (lens ranges, exposure modes, what a lens supports) still applies.
///
/// Left out on purpose, because they belong to one moment and one scene rather than to a setup:
/// the torch being on (the light always starts off, issue #38), a tapped focus point and the
/// focus and exposure locks, the focus magnifier, clean view while the camera is open (its
/// setting, "Start in Clean View", is in ``NopeSettings``) and the comparison shot.
///
/// The encoding is forward compatible: every value is optional when decoding, and a value that is
/// missing (a preset saved by an earlier version) or not understood (a choice added by a later
/// version) is read as its ``factory`` value.
public struct CameraSetup: Codable, Equatable, Sendable {
    /// A lens, described so that it can be found again: by its identifier on this device, or, on
    /// another device or after the identifiers change, by its kind and magnification.
    public struct LensChoice: Codable, Equatable, Sendable {
        /// The lens's identifier (``Lens/id``).
        public var id: String

        /// The lens's kind, as ``CameraSetup/kindName(_:)`` names it.
        public var kind: String

        /// How much closer the lens sees than the wide camera (``Lens/magnification``), or `nil`.
        public var magnification: Double?

        /// Describes a lens.
        ///
        /// - Parameter lens: The lens.
        public init(_ lens: Lens) {
            id = lens.id
            kind = CameraSetup.kindName(lens.kind)
            magnification = lens.magnification
        }

        /// The lens on a device that matches this choice: the same identifier, or else the lens of
        /// the same kind whose magnification is nearest.
        ///
        /// - Parameter capabilities: The device's lenses.
        /// - Returns: The lens, or `nil` when the device has no lens of this kind.
        public func match(in capabilities: DeviceCapabilities) -> Lens? {
            if let lens = capabilities.lens(withID: id) { return lens }
            let sameKind = capabilities.lenses.filter { CameraSetup.kindName($0.kind) == kind }
            return sameKind.min {
                abs(($0.magnification ?? 1) - (magnification ?? 1)) < abs(($1.magnification ?? 1) - (magnification ?? 1))
            }
        }
    }

    /// The lens, or `nil` for the device's default lens.
    public var lens: LensChoice?

    /// The ISO, or `nil` for Auto.
    public var iso: Double?

    /// The exposure duration in seconds, or `nil` for Auto.
    public var shutter: Double?

    /// The aperture as an f-number, or `nil` for Auto.
    public var aperture: Double?

    /// The ISO in Video, or `nil` for Auto, where Photo and Video each keep their own
    /// (``VideoOptions/keepsExposurePerMode``); ``iso``, ``shutter`` and ``aperture`` are then Photo's.
    /// Absent in a preset of an earlier version, which reads as Auto.
    public var videoISO: Double?

    /// The exposure duration in Video, in seconds, or `nil` for Auto, as ``videoISO``.
    public var videoShutter: Double?

    /// The aperture in Video as an f-number, or `nil` for Auto, as ``videoISO``.
    public var videoAperture: Double?

    /// The relative focus position from 0 to 1, or `nil` for autofocus.
    public var focus: Double?

    /// The white balance, or `nil` for Auto.
    public var whiteBalance: WhiteBalanceValue?

    /// Exposure compensation in EV; 0 is none. It applies in full auto too.
    public var exposureCompensation: Double

    /// How auto exposure measures the scene, as a ``MeteringMode`` raw value.
    public var metering: String

    /// Whether autofocus is limited to near subjects (Close-Up).
    public var nearFocusLimit: Bool

    /// What the shutter does, as ``CameraSetup/driveName(_:)`` names it.
    public var drive: String

    /// The exposure bracket, or `nil` when bracketing is off.
    public var bracket: BracketValue?

    /// The focus bracket, or `nil` when it is off. Absent in presets of earlier versions.
    public var focusBracket: FocusBracketSettings?

    /// The time between interval photos, in seconds.
    public var intervalSeconds: Double

    /// How many photos an interval series takes when it stops after a number of photos.
    public var intervalCount: Int

    /// What ends an interval series, as an ``IntervalSettings/StopAfter`` raw value:
    /// `numberOfPhotos` or `time`. A preset saved before the choice existed reads as
    /// `numberOfPhotos`, the series it ran then.
    public var intervalStopAfter: String

    /// How long an interval series runs when it stops after a time, in seconds.
    public var intervalDuration: Double

    /// The countdown before an interval series' first photo, in seconds: 0 for none, 3 or 10
    /// (``IntervalSettings/startDelay``, issue #213). A preset saved before the option existed
    /// reads as 0, its default; so does a value this version doesn't know.
    public var intervalStartDelay: Int

    /// Whether an interval series stops when the battery is low
    /// (``IntervalSettings/stopsOnLowBattery``). Off in a preset saved before the option existed.
    public var intervalStopsOnLowBattery: Bool

    /// Whether an interval series checks the storage before each photo
    /// (``IntervalSettings/checksStorage``). On in a preset saved before the option existed.
    public var intervalChecksStorage: Bool

    /// Whether an interval series takes a photo cut short by a pause again
    /// (``IntervalSettings/retakesInterruptedPhotos``). On in a preset saved before the option
    /// existed, the behavior of 1.0.0.
    public var intervalRetakesInterruptedPhotos: Bool

    /// Whether Interval Shooting shows the series' estimate (``IntervalSettings/showsEstimate``).
    /// On in a preset saved before the option existed.
    public var intervalShowsEstimate: Bool

    /// Whether the astro helper is on.
    public var astroIsOn: Bool

    /// How many frames an astro run takes.
    public var astroFrameCount: Int

    /// The delay before an astro run's first frame, in seconds.
    public var astroStartDelay: Int

    /// A white balance, as stored in a preset.
    public struct WhiteBalanceValue: Codable, Equatable, Sendable {
        /// The color temperature, in kelvin.
        public var temperature: Double

        /// The tint.
        public var tint: Double

        /// Copies a white balance.
        ///
        /// - Parameter whiteBalance: The white balance.
        public init(_ whiteBalance: WhiteBalance) {
            temperature = whiteBalance.temperature
            tint = whiteBalance.tint
        }
    }

    /// An exposure bracket, as stored in a preset.
    public struct BracketValue: Codable, Equatable, Sendable {
        /// The number of frames.
        public var frameCount: Int

        /// The step between frames, in EV.
        public var step: Double

        /// The order of the frames. A preset saved before the order existed has none, and reads
        /// as ``BracketOrder/darkestFirst``, the order it was taken in then.
        public var order: BracketOrder

        /// Copies a bracket.
        ///
        /// - Parameter bracket: The bracket.
        public init(_ bracket: BracketSettings) {
            frameCount = bracket.frameCount
            step = bracket.step
            order = bracket.order
        }

        /// Reads a bracket, with ``BracketOrder/darkestFirst`` when the order is missing or
        /// unknown.
        ///
        /// - Parameter decoder: The decoder.
        /// - Throws: A `DecodingError` when the frame count or the step is missing.
        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            frameCount = try container.decode(Int.self, forKey: .frameCount)
            step = try container.decode(Double.self, forKey: .step)
            order = (try? container.decodeIfPresent(BracketOrder.self, forKey: .order)) ?? .darkestFirst
        }

        /// The bracket these values describe.
        public var settings: BracketSettings {
            BracketSettings(frameCount: frameCount, step: step, order: order)
        }

        /// The stored names of the values.
        enum CodingKeys: String, CodingKey {
            /// ``frameCount``.
            case frameCount
            /// ``step``.
            case step
            /// ``order``.
            case order
        }
    }

    /// The camera as a fresh install opens it: the default lens, full auto, single shots, no
    /// bracket, the standard interval series and the astro helper off.
    public static let factory = CameraSetup()

    /// Creates the ``factory`` setup.
    public init() {
        lens = nil
        iso = nil
        shutter = nil
        aperture = nil
        videoISO = nil
        videoShutter = nil
        videoAperture = nil
        focus = nil
        whiteBalance = nil
        exposureCompensation = 0
        metering = ManualSettings.automatic.metering.rawValue
        nearFocusLimit = false
        drive = Self.driveName(.single)
        bracket = nil
        focusBracket = nil
        intervalSeconds = IntervalSettings.standard.interval
        intervalCount = IntervalSettings.standard.count
        intervalStopAfter = IntervalSettings.standard.stopAfter.rawValue
        intervalDuration = IntervalSettings.standard.duration
        intervalStartDelay = IntervalSettings.standard.startDelay?.seconds ?? 0
        intervalStopsOnLowBattery = IntervalSettings.standard.stopsOnLowBattery
        intervalChecksStorage = IntervalSettings.standard.checksStorage
        intervalRetakesInterruptedPhotos = IntervalSettings.standard.retakesInterruptedPhotos
        intervalShowsEstimate = IntervalSettings.standard.showsEstimate
        astroIsOn = false
        astroFrameCount = AstroModel.defaultFrameCount
        astroStartDelay = SelfTimerDelay.tenSeconds.seconds
    }

    /// Reads a setup, using the ``factory`` value for anything missing, so a preset saved by an
    /// earlier version still opens.
    ///
    /// - Parameter decoder: The decoder.
    /// - Throws: A `DecodingError` only when the data isn't a keyed container.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let factory = CameraSetup.factory
        lens = try? container.decodeIfPresent(LensChoice.self, forKey: .lens)
        iso = try? container.decodeIfPresent(Double.self, forKey: .iso)
        shutter = try? container.decodeIfPresent(Double.self, forKey: .shutter)
        aperture = try? container.decodeIfPresent(Double.self, forKey: .aperture)
        videoISO = try? container.decodeIfPresent(Double.self, forKey: .videoISO)
        videoShutter = try? container.decodeIfPresent(Double.self, forKey: .videoShutter)
        videoAperture = try? container.decodeIfPresent(Double.self, forKey: .videoAperture)
        focus = try? container.decodeIfPresent(Double.self, forKey: .focus)
        whiteBalance = try? container.decodeIfPresent(WhiteBalanceValue.self, forKey: .whiteBalance)
        exposureCompensation =
            (try? container.decodeIfPresent(Double.self, forKey: .exposureCompensation)) ?? factory.exposureCompensation
        metering = (try? container.decodeIfPresent(String.self, forKey: .metering)) ?? factory.metering
        nearFocusLimit = (try? container.decodeIfPresent(Bool.self, forKey: .nearFocusLimit)) ?? factory.nearFocusLimit
        drive = (try? container.decodeIfPresent(String.self, forKey: .drive)) ?? factory.drive
        bracket = try? container.decodeIfPresent(BracketValue.self, forKey: .bracket)
        focusBracket = try? container.decodeIfPresent(FocusBracketSettings.self, forKey: .focusBracket)
        intervalSeconds = (try? container.decodeIfPresent(Double.self, forKey: .intervalSeconds)) ?? factory.intervalSeconds
        intervalCount = (try? container.decodeIfPresent(Int.self, forKey: .intervalCount)) ?? factory.intervalCount
        intervalStopAfter =
            (try? container.decodeIfPresent(String.self, forKey: .intervalStopAfter)) ?? factory.intervalStopAfter
        intervalDuration = (try? container.decodeIfPresent(Double.self, forKey: .intervalDuration)) ?? factory.intervalDuration
        intervalStartDelay =
            (try? container.decodeIfPresent(Int.self, forKey: .intervalStartDelay)) ?? factory.intervalStartDelay
        intervalStopsOnLowBattery =
            (try? container.decodeIfPresent(Bool.self, forKey: .intervalStopsOnLowBattery))
            ?? factory.intervalStopsOnLowBattery
        intervalChecksStorage =
            (try? container.decodeIfPresent(Bool.self, forKey: .intervalChecksStorage)) ?? factory.intervalChecksStorage
        intervalRetakesInterruptedPhotos =
            (try? container.decodeIfPresent(Bool.self, forKey: .intervalRetakesInterruptedPhotos))
            ?? factory.intervalRetakesInterruptedPhotos
        intervalShowsEstimate =
            (try? container.decodeIfPresent(Bool.self, forKey: .intervalShowsEstimate)) ?? factory.intervalShowsEstimate
        astroIsOn = (try? container.decodeIfPresent(Bool.self, forKey: .astroIsOn)) ?? factory.astroIsOn
        astroFrameCount = (try? container.decodeIfPresent(Int.self, forKey: .astroFrameCount)) ?? factory.astroFrameCount
        astroStartDelay = (try? container.decodeIfPresent(Int.self, forKey: .astroStartDelay)) ?? factory.astroStartDelay
    }

    /// The stored names of the values.
    enum CodingKeys: String, CodingKey {
        /// ``CameraSetup/lens``.
        case lens
        /// ``CameraSetup/iso``.
        case iso
        /// ``CameraSetup/shutter``.
        case shutter
        /// ``CameraSetup/aperture``.
        case aperture
        /// ``CameraSetup/videoISO``.
        case videoISO
        /// ``CameraSetup/videoShutter``.
        case videoShutter
        /// ``CameraSetup/videoAperture``.
        case videoAperture
        /// ``CameraSetup/focus``.
        case focus
        /// ``CameraSetup/whiteBalance``.
        case whiteBalance
        /// ``CameraSetup/exposureCompensation``.
        case exposureCompensation
        /// ``CameraSetup/metering``.
        case metering
        /// ``CameraSetup/nearFocusLimit``.
        case nearFocusLimit
        /// ``CameraSetup/drive``.
        case drive
        /// ``CameraSetup/bracket``.
        case bracket
        /// ``CameraSetup/focusBracket``.
        case focusBracket
        /// ``CameraSetup/intervalSeconds``.
        case intervalSeconds
        /// ``CameraSetup/intervalCount``.
        case intervalCount
        /// ``CameraSetup/intervalStopAfter``.
        case intervalStopAfter
        /// ``CameraSetup/intervalDuration``.
        case intervalDuration
        /// ``CameraSetup/intervalStartDelay``.
        case intervalStartDelay
        /// ``CameraSetup/intervalStopsOnLowBattery``.
        case intervalStopsOnLowBattery
        /// ``CameraSetup/intervalChecksStorage``.
        case intervalChecksStorage
        /// ``CameraSetup/intervalRetakesInterruptedPhotos``.
        case intervalRetakesInterruptedPhotos
        /// ``CameraSetup/intervalShowsEstimate``.
        case intervalShowsEstimate
        /// ``CameraSetup/astroIsOn``.
        case astroIsOn
        /// ``CameraSetup/astroFrameCount``.
        case astroFrameCount
        /// ``CameraSetup/astroStartDelay``.
        case astroStartDelay
    }

    /// The stored name of a lens kind.
    ///
    /// - Parameter kind: The kind.
    /// - Returns: `ultraWide`, `wide`, `telephoto` or `front`.
    public static func kindName(_ kind: Lens.Kind) -> String {
        switch kind {
        case .ultraWide: "ultraWide"
        case .wide: "wide"
        case .telephoto: "telephoto"
        case .front: "front"
        }
    }

    /// The stored name of a drive mode.
    ///
    /// - Parameter mode: The drive mode.
    /// - Returns: `single`, `timer3`, `timer10`, `burst` or `interval`.
    public static func driveName(_ mode: DriveMode) -> String {
        switch mode {
        case .single: "single"
        case .timer(let delay): "timer\(delay.seconds)"
        case .burst: "burst"
        case .interval: "interval"
        }
    }

    /// The drive mode a stored name stands for.
    ///
    /// - Parameter name: A name from ``driveName(_:)``.
    /// - Returns: The mode, or ``DriveMode/single`` for a name this version doesn't know.
    public static func driveMode(named name: String) -> DriveMode {
        DriveMode.allCases.first { driveName($0) == name } ?? .single
    }

    /// The interval series this setup holds, with its five options (issue #213). A stored end
    /// this version doesn't know reads as ``IntervalSettings/StopAfter/numberOfPhotos``, and a
    /// start delay it doesn't know as none.
    public var intervalSettings: IntervalSettings {
        IntervalSettings(
            interval: intervalSeconds, count: intervalCount,
            stopAfter: IntervalSettings.StopAfter(rawValue: intervalStopAfter) ?? .numberOfPhotos,
            duration: intervalDuration, startDelay: SelfTimerDelay(rawValue: intervalStartDelay),
            stopsOnLowBattery: intervalStopsOnLowBattery, checksStorage: intervalChecksStorage,
            retakesInterruptedPhotos: intervalRetakesInterruptedPhotos, showsEstimate: intervalShowsEstimate)
    }

    /// The manual settings this setup holds for Photo: every value except the locks, which belong to
    /// one scene. Video's own ISO, shutter and aperture are ``videoISO``, ``videoShutter`` and
    /// ``videoAperture``.
    public var manualSettings: ManualSettings {
        ManualSettings(
            iso: iso, shutter: shutter, aperture: aperture, exposureCompensation: exposureCompensation, focus: focus,
            whiteBalance: whiteBalance.map { WhiteBalance(temperature: $0.temperature, tint: $0.tint) },
            metering: MeteringMode(rawValue: metering) ?? ManualSettings.automatic.metering)
    }

    /// Video's own exposure values.
    var videoExposure: ManualExposure {
        get { ManualExposure(iso: videoISO, shutter: videoShutter, aperture: videoAperture) }
        set {
            videoISO = newValue.iso
            videoShutter = newValue.shutter
            videoAperture = newValue.aperture
        }
    }
}

/// Reading and applying a ``CameraSetup`` (issue #72).
extension CameraModel {
    /// The camera's current setup, for saving in a preset.
    @_spi(NopeInternals) public var cameraSetup: CameraSetup {
        var setup = CameraSetup()
        setup.lens = selectedLens.map(CameraSetup.LensChoice.init)
        let settings = manual.settings
        let other = manual.exposureOfOtherMode
        let isVideosOwn = keepsExposurePerMode && video.isOn
        let photo = isVideosOwn ? other : settings.exposure
        setup.iso = photo.iso
        setup.shutter = photo.shutter
        setup.aperture = photo.aperture
        setup.videoExposure = isVideosOwn ? settings.exposure : other
        setup.focus = settings.focus
        setup.whiteBalance = settings.whiteBalance.map(CameraSetup.WhiteBalanceValue.init)
        setup.exposureCompensation = settings.exposureCompensation
        // With manual controls off, Metering is Center: the Light Meter's choice applies only
        // while its page is open (`ManualControlsModel.lightMeterMetering`).
        setup.metering = (manual.isEnabled ? settings.metering : .center).rawValue
        setup.nearFocusLimit = manual.nearFocusLimit
        setup.drive = CameraSetup.driveName(drive.mode)
        setup.bracket = manual.bracket.map(CameraSetup.BracketValue.init)
        setup.focusBracket = isFocusBracketOn ? bracketing.focus : nil
        setup.intervalSeconds = manual.interval.interval
        setup.intervalCount = manual.interval.count
        setup.intervalStopAfter = manual.interval.stopAfter.rawValue
        setup.intervalDuration = manual.interval.duration
        setup.intervalStartDelay = manual.interval.startDelay?.seconds ?? 0
        setup.intervalStopsOnLowBattery = manual.interval.stopsOnLowBattery
        setup.intervalChecksStorage = manual.interval.checksStorage
        setup.intervalRetakesInterruptedPhotos = manual.interval.retakesInterruptedPhotos
        setup.intervalShowsEstimate = manual.interval.showsEstimate
        setup.astroIsOn = astro.isOn
        setup.astroFrameCount = astro.frameCount
        setup.astroStartDelay = astro.startDelay.seconds
        return setup
    }

    /// Whether the camera is in the middle of something a preset must not change: a photo being
    /// taken or saved, a countdown, a burst, an interval series, an astro run or the comparison
    /// shot. The same rule as for a lens change (``canChangeLens``), because a preset may switch
    /// the lens.
    @_spi(NopeInternals) public var isBusyForPresets: Bool {
        !canChangeLens
    }

    /// Sets the camera up as a preset describes, through the same intents an interface sends.
    ///
    /// The astro helper is turned off first, then the lens is chosen, manual controls are turned
    /// on or off to match the preset's settings, the values are set, and the astro helper is
    /// turned on last, with the preset's values applied after it. Each value goes through the
    /// camera's rules, so a value the lens can't use is moved into its range or left on Auto.
    ///
    /// Side effects: may switch the lens, which restarts the camera.
    ///
    /// - Parameters:
    ///   - setup: The setup to apply.
    ///   - manualControlsOn: Whether manual controls are on in the preset's settings
    ///     (``NopeSettings/showsManualControls``).
    /// - Returns: What couldn't be applied as saved: ``PresetNotice/cameraNotReady`` when the
    ///   camera isn't on, ``PresetNotice/lensUnavailable`` when the device has no such lens, and
    ///   ``PresetNotice/cameraValuesAdjusted`` when any other value differs from the preset's.
    @_spi(NopeInternals) public func applyCameraSetup(_ setup: CameraSetup, manualControlsOn: Bool) async -> [PresetNotice] {
        guard let capabilities else { return [.cameraNotReady] }
        var notices: [PresetNotice] = []
        await send(.astro(.setOn(false)))
        let target = setup.lens.map { $0.match(in: capabilities) } ?? capabilities.defaultLens
        if let target {
            await send(.selectLens(target.id))
        } else {
            notices.append(.lensUnavailable)
        }
        await send(.manual(.setEnabled(manualControlsOn)))
        await send(.manual(.allAuto))
        await send(.manual(.setInterval(setup.intervalSettings)))
        await send(.drive(.setMode(CameraSetup.driveMode(named: setup.drive))))
        await send(.astro(.setFrameCount(setup.astroFrameCount)))
        await send(.astro(.setStartDelay(SelfTimerDelay(rawValue: setup.astroStartDelay) ?? .tenSeconds)))
        if setup.astroIsOn { await send(.astro(.setOn(true))) }
        await applyManualValues(setup)
        var applied = cameraSetup
        // A matching lens, or the default lens for a preset without one, counts as the preset's
        // lens: on another device, and on this one when the lens's name has changed since the
        // preset was saved (0.6x became 0.5x in 1.1). A missing lens is reported on its own.
        if target == nil || applied.lens?.id == target?.id { applied.lens = setup.lens }
        if applied != setup { notices.append(.cameraValuesAdjusted) }
        return notices
    }

    /// Sets the manual values, Close-Up and the bracket of a setup. Setting the shutter before
    /// ISO means that on a lens without shutter priority the saved ISO replaces the one the
    /// shutter fixed, as the astro helper does. Metering is set only with manual controls on: in
    /// full auto it belongs to the Light Meter page, so a preset never sets it, also while the
    /// page is open (issue #245).
    ///
    /// - Parameter setup: The setup.
    private func applyManualValues(_ setup: CameraSetup) async {
        var values = setup.manualSettings
        if keepsExposurePerMode {
            // The mode in use takes its own values through the intents below; the other's wait for it.
            let photo = values.exposure
            if video.isOn { values.exposure = setup.videoExposure }
            manual.setExposureOfOtherMode(video.isOn ? photo : setup.videoExposure)
            // The setup's shutter isn't the one that waited, so no earlier frame rate belongs to it.
            video.planOfWaitingShutter = nil
        }
        if manual.isEnabled { await send(.manual(.setMetering(values.metering))) }
        if let shutter = values.shutter { await send(.manual(.setValue(.shutter, shutter))) }
        if let iso = values.iso { await send(.manual(.setValue(.iso, iso))) }
        if let aperture = values.aperture { await send(.manual(.setValue(.aperture, aperture))) }
        if let focus = values.focus { await send(.manual(.setValue(.focus, focus))) }
        if let whiteBalance = values.whiteBalance {
            await send(.manual(.setValue(.whiteBalance, whiteBalance.temperature)))
            await send(.manual(.setTint(whiteBalance.tint)))
        }
        await send(.auto(.setExposureCompensation(values.exposureCompensation)))
        await send(.auto(.setNearFocusLimit(setup.nearFocusLimit)))
        await send(.manual(.setBracket(setup.bracket?.settings)))
        if let focusBracket = setup.focusBracket {
            await send(.bracket(.setFocus(focusBracket)))
            await send(.bracket(.setType(.focus)))
            await send(.bracket(.setOn(true)))
        }
    }
}
