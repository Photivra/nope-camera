import Foundation

/// One mode of the camera's row of shooting modes, the drive strip above the shutter: what a
/// press of the shutter does (docs/design/BUILD-SPEC.md, 3.5; Shooting Modes, issue #172).
///
/// Stability: stable since 1.2.
///
/// Four modes are ``DriveMode`` values; Bracket is an exposure or focus bracket with the mode
/// Single or Timer as its start delay. Astro is not a mode of the row: it is a switch in Interval
/// Shooting (issue #214), so the row shows Interval while the astro helper is on.
/// ``current(mode:isAstroOn:isBracketOn:)`` names the one the camera is in, and
/// ``DriveModeVisibility`` decides which the row shows.
///
/// The raw values are stored in ``NopeSettings/hiddenDriveModes`` and the Lock Screen camera's
/// snapshot: never rename one. A stored "astro" from version 1.0 is a name this version doesn't
/// know, and is dropped when the settings are read.
public enum ShootingMode: String, CaseIterable, Codable, Identifiable, Sendable {
    /// One photo for each press: ``DriveMode/single``.
    case single

    /// The self-timer: ``DriveMode/timer(_:)``.
    case timer

    /// A run of separate photos: ``DriveMode/burst``.
    case burst

    /// An exposure or focus bracket (``CameraModel/isBracketOn``).
    case bracket

    /// An interval series: ``DriveMode/interval``, and the astro helper (``AstroModel/isOn``),
    /// which is turned on in Interval Shooting.
    case interval

    /// The mode itself, so the cases can be listed by identity.
    public var id: Self { self }

    /// The mode the camera is in.
    ///
    /// - Parameters:
    ///   - mode: The drive mode.
    ///   - isAstroOn: Whether the astro helper is on; it takes over the shutter whatever the
    ///     mode, and is turned on in Interval Shooting, so the mode is Interval (issue #214).
    ///   - isBracketOn: Whether a bracket is on; Single and Timer are then the bracket's start
    ///     delay, so the mode is Bracket.
    /// - Returns: The mode.
    public static func current(mode: DriveMode, isAstroOn: Bool, isBracketOn: Bool) -> ShootingMode {
        if isAstroOn { return .interval }
        switch mode {
        case .single: return isBracketOn ? .bracket : .single
        case .timer: return isBracketOn ? .bracket : .timer
        case .burst: return .burst
        case .interval: return .interval
        }
    }
}

/// Which modes the camera's row shows (Shooting Modes, issue #172; docs/design/release-1.1.md,
/// section 27).
///
/// Stability: stable since 1.2.
///
/// The person chooses the modes in Settings (``NopeSettings/hiddenDriveModes``). A hidden mode
/// leaves the row and nothing else: its settings are kept, and Siri, Shortcuts, the Apple Watch,
/// Live Activities and presets reach it as before. The rules:
///
/// - Single is always shown, so the camera always has a mode.
/// - The mode the camera is in is always shown, also when it is hidden (chosen by a preset or
///   Shortcuts), until another is chosen: the row always shows the mode the camera is in.
/// - The order never changes: the row keeps the order of the modes the device offers.
public enum DriveModeVisibility {
    /// The modes the row shows.
    ///
    /// - Parameters:
    ///   - offered: The modes the device and lens offer now, in the row's order.
    ///   - hidden: The modes the person hid.
    ///   - current: The mode the camera is in.
    /// - Returns: The modes to show, in the row's order.
    public static func shown(offered: [ShootingMode], hidden: Set<ShootingMode>, current: ShootingMode) -> [ShootingMode] {
        offered.filter { $0 == .single || $0 == current || !hidden.contains($0) }
    }

    /// A choice of hidden modes as it can be stored: without Single.
    ///
    /// - Parameter hidden: The modes to hide.
    /// - Returns: The same modes, less Single.
    public static func storable(_ hidden: Set<ShootingMode>) -> Set<ShootingMode> {
        hidden.subtracting([.single])
    }

    /// How many of the modes this device offers the row shows, for the Settings row's value
    /// ("All", or "4 of 5"). A hidden mode the device doesn't offer isn't counted.
    ///
    /// - Parameters:
    ///   - offered: The modes this device offers.
    ///   - hidden: The modes the person hid.
    /// - Returns: The modes shown, never fewer than one (Single).
    public static func shownCount(offered: [ShootingMode], hidden: Set<ShootingMode>) -> Int {
        offered.filter { !storable(hidden).contains($0) }.count
    }

    /// Whether hiding modes moves the camera to Single: the mode it is in is hidden, and no
    /// countdown, burst, bracket, interval series or astro run is going, which continues to its
    /// end.
    ///
    /// - Parameters:
    ///   - current: The mode the camera is in.
    ///   - hidden: The modes the person hid.
    ///   - isTakingPhotos: Whether a countdown, burst, bracket, interval series or astro run is
    ///     going.
    /// - Returns: `true` when the camera should switch to Single.
    public static func switchesToSingle(current: ShootingMode, hidden: Set<ShootingMode>, isTakingPhotos: Bool) -> Bool {
        !isTakingPhotos && storable(hidden).contains(current)
    }
}

extension CameraModel {
    /// The mode the camera is in, as the row of shooting modes names it.
    public var currentShootingMode: ShootingMode {
        ShootingMode.current(mode: drive.mode, isAstroOn: astro.isOn, isBracketOn: isBracketOn)
    }

    /// Whether the device offers Bracket at all: one of its lenses can take an exposure or a
    /// focus bracket. `false` before the camera is ready. Settings lists Bracket in Shooting
    /// Modes only then (AGENTS.md, "Progressive enhancement").
    @_spi(NopeInternals) public var deviceOffersBracket: Bool {
        let canFocusBracket = backend is any ManualCaptureBackend
        return capabilities?.lenses.contains { lens in
            !driveOptions.exposureBracketFrameCounts(for: lens).isEmpty || (canFocusBracket && FocusBracketSettings.isAvailable(on: lens))
        } ?? false
    }

    /// The modes this device offers, in the row's order, for Shooting Modes in Settings: Bracket
    /// only where a lens supports it (``deviceOffersBracket``). Astro is part of Interval
    /// (issue #214): hiding Interval hides its Astro switch too.
    public var offeredShootingModes: [ShootingMode] {
        ShootingMode.allCases.filter { mode in
            switch mode {
            case .bracket: deviceOffersBracket
            case .single, .timer, .burst, .interval: true
            }
        }
    }

    /// Switches the camera to Single when the person has just hidden the mode it is in
    /// (docs/design/release-1.1.md, section 27): the astro helper and a bracket are turned off,
    /// and the mode is set to Single. A countdown, burst, bracket, interval series or astro run
    /// that is going continues to its end, and the camera stays in its mode. Silent: the camera
    /// is not on screen while Settings is, and the row says the mode when the person returns.
    ///
    /// Send it after ``NopeSettings/setShootingMode(_:isShown:)`` hides a mode. Choosing a hidden
    /// mode another way (a preset, Shortcuts) doesn't call it, so that mode stays current.
    ///
    /// - Parameters:
    ///   - hidden: The modes the person hid (``NopeSettings/hiddenDriveModes``).
    ///   - settings: The settings, for night mode when the astro helper turns off.
    public func leaveHiddenShootingMode(hidden: Set<ShootingMode>, settings: NopeSettings) async {
        let isTakingPhotos = isRunningSeries || bracketProgress != nil
        guard DriveModeVisibility.switchesToSingle(current: currentShootingMode, hidden: hidden, isTakingPhotos: isTakingPhotos)
        else { return }
        if astro.isOn { await setAstro(false, settings: settings) }
        if isBracketOn { await send(.bracket(.setOn(false))) }
        await send(.drive(.setMode(.single)))
    }

    /// Turns the astro helper off from the Astro switch of Interval Shooting (issue #214;
    /// docs/design/release-1.1.md, section 45), as ``setAstro(_:settings:)`` does, then selects
    /// Interval in the camera's row: the person is in Interval Shooting, and the row showed
    /// Interval while the helper was on. Where the person hid Interval (Shooting Modes, issue
    /// #172; the helper was then turned on by Siri, Shortcuts or a preset), the camera stays in
    /// Single, the mode the helper chose, so that turning the helper off never selects a mode the
    /// person hid.
    ///
    /// Side effects: as ``setAstro(_:settings:)``, and may set the drive mode.
    ///
    /// - Parameters:
    ///   - hidden: The modes the person hid (``NopeSettings/hiddenDriveModes``).
    ///   - settings: The settings, for night mode when the astro helper turns off.
    public func turnOffAstroInIntervalShooting(hidden: Set<ShootingMode>, settings: NopeSettings) async {
        await setAstro(false, settings: settings)
        guard !hidden.contains(.interval) else { return }
        await send(.drive(.setMode(.interval)))
    }
}
