import Foundation

/// The guide lines the grid overlay draws over the viewfinder (issue #40). Guides are drawn on
/// screen only and are never written to the photo.
///
/// Stability: stable since 1.2.
public enum GridStyle: String, CaseIterable, Sendable {
    /// Two lines each way, at thirds: the default.
    case thirds

    /// Three lines each way, at quarters.
    case fourByFour

    /// A centered square frame, for photos cropped square later.
    case square
}

/// What the waveform shows (issue #417; docs/design/waveform.md).
///
/// Stability: stable since 1.3.
public enum WaveformStyle: String, CaseIterable, Sendable {
    /// One graph of brightness: the default.
    case brightness = "luma"

    /// Three graphs side by side: red, green and blue.
    case rgb
}

/// The color focus peaking marks edges in. The package names the choice; an interface decides the
/// exact color it draws.
///
/// Stability: stable since 1.3.
public enum FocusPeakingColor: String, CaseIterable, Sendable {
    /// Magenta: the default, and the only color before 1.3.
    case magenta

    /// Red.
    case red

    /// Green.
    case green

    /// Blue.
    case blue

    /// White.
    case white
}

/// The viewfinder overlays the person turned on: guides (grid, level) and live aids (focus
/// peaking, histogram, waveform, vectorscope, live camera readout, zebras and false color). Every overlay is
/// off by default (issues #40, #47, #51, #52, #207 and #417).
///
/// Stability: stable since 1.2.
///
/// Privacy rule (AGENTS.md, "No network, no analytics"): overlays are on screen only. Nothing
/// they show is written to the photo, stored or logged.
public struct OverlayOptions: Equatable, Sendable {
    /// Whether the grid is shown.
    public var showsGrid = false

    /// Which grid is drawn while ``showsGrid`` is on.
    public var gridStyle = GridStyle.thirds

    /// Whether the level is shown: a horizon bar, or a two-axis level when the device points
    /// straight down or straight up (issue #152).
    public var showsLevel = false

    /// Whether in-focus edges are highlighted (focus peaking).
    public var showsFocusPeaking = false

    /// The color the edges are marked in while ``showsFocusPeaking`` is on, and while an end of a
    /// focus bracket's range is set: magenta by default.
    public var focusPeakingColor = FocusPeakingColor.magenta

    /// How readily an edge is marked, wherever ``focusPeakingColor`` is used: medium by default.
    public var focusPeakingStrength = FocusPeakingStrength.medium

    /// Whether the live histogram and clipping indicators are shown.
    public var showsHistogram = false

    /// Whether the live waveform is shown (issue #417): the brightness levels in each part of the
    /// picture, from left to right. Off by default.
    public var showsWaveform = false

    /// What the waveform shows while ``showsWaveform`` is on: brightness by default, or red, green
    /// and blue side by side.
    public var waveformStyle = WaveformStyle.brightness

    /// Whether the live vectorscope is shown (issue #417): how much of the picture has each color.
    /// Off by default.
    public var showsVectorscope = false

    /// Whether the live camera readout ("stats for nerds") is shown.
    public var showsLiveReadout = false

    /// Whether zebra stripes are drawn over the parts of the preview at or above
    /// ``zebraLevel`` (issue #207). Off by default.
    public var showsZebras = false

    /// The brightness at or above which zebra stripes are drawn: Clipping by default, the same
    /// cells the histogram counts as clipped (decision 110).
    public var zebraLevel = ZebraLevel.clipping

    /// Whether the preview's brightness is shown as a false-color map (issue #207). While it is
    /// on, zebras are not drawn. Off by default.
    public var showsFalseColor = false

    /// Where the person moved the histogram, the waveform, the vectorscope, the false-color legend and the live camera readout,
    /// per layout (issue #259). Empty by default: each is where the app puts it. Stored, in
    /// presets and in the Lock Screen camera's snapshot; Reset All Settings empties it.
    public var places = OverlayPlaces()

    /// Creates the defaults: every overlay off and the rule-of-thirds grid style.
    public init() {}

    /// Loads the options from a store, then from the app's factory settings, using the default
    /// for any value neither holds or that can't be read.
    ///
    /// Each value has its own key, so a UI test can set one with a launch argument, such as
    /// `-NopeSettings.overlays.showsGrid YES`.
    ///
    /// - Parameter reader: The settings' store, with the app's factory settings under it.
    init(reader: SettingsReader) {
        showsGrid = reader.bool(forKey: Key.showsGrid)
        // A style this version doesn't have, such as the golden ratio and golden spiral removed
        // in issue #76, reads as thirds.
        gridStyle = reader.string(forKey: Key.gridStyle).flatMap(GridStyle.init(rawValue:)) ?? .thirds
        showsLevel = reader.bool(forKey: Key.showsLevel)
        showsFocusPeaking = reader.bool(forKey: Key.showsFocusPeaking)
        // A color or strength this version doesn't have reads as magenta or medium.
        focusPeakingColor = reader.string(forKey: Key.focusPeakingColor).flatMap(FocusPeakingColor.init(rawValue:)) ?? .magenta
        focusPeakingStrength =
            reader.string(forKey: Key.focusPeakingStrength).flatMap(FocusPeakingStrength.init(rawValue:)) ?? .medium
        showsHistogram = reader.bool(forKey: Key.showsHistogram)
        showsWaveform = reader.bool(forKey: Key.showsWaveform)
        // A style this version doesn't have reads as brightness.
        waveformStyle = reader.string(forKey: Key.waveformStyle).flatMap(WaveformStyle.init(rawValue:)) ?? .brightness
        showsVectorscope = reader.bool(forKey: Key.showsVectorscope)
        showsLiveReadout = reader.bool(forKey: Key.showsLiveReadout)
        showsZebras = reader.bool(forKey: Key.showsZebras)
        // A level this version doesn't have reads as Clipping.
        zebraLevel = reader.string(forKey: Key.zebraLevel).flatMap(ZebraLevel.init(rawValue:)) ?? .clipping
        showsFalseColor = reader.bool(forKey: Key.showsFalseColor)
        places = reader.string(forKey: Self.placesKey).map(OverlayPlaces.init(storedValue:)) ?? OverlayPlaces()
    }

    /// Writes the options to a store.
    ///
    /// - Parameter store: The store to write.
    func store(in store: any SettingsStoring) {
        store.set(showsGrid, forKey: Key.showsGrid)
        store.set(gridStyle.rawValue, forKey: Key.gridStyle)
        // The golden spiral's placement is no longer a setting (issue #76); drop the stale
        // value so it isn't copied into new presets.
        store.removeValue(forKey: Key.removedSpiralPlacement)
        store.set(showsLevel, forKey: Key.showsLevel)
        store.set(showsFocusPeaking, forKey: Key.showsFocusPeaking)
        store.set(focusPeakingColor.rawValue, forKey: Key.focusPeakingColor)
        store.set(focusPeakingStrength.rawValue, forKey: Key.focusPeakingStrength)
        store.set(showsHistogram, forKey: Key.showsHistogram)
        store.set(showsWaveform, forKey: Key.showsWaveform)
        store.set(waveformStyle.rawValue, forKey: Key.waveformStyle)
        store.set(showsVectorscope, forKey: Key.showsVectorscope)
        store.set(showsLiveReadout, forKey: Key.showsLiveReadout)
        store.set(showsZebras, forKey: Key.showsZebras)
        store.set(zebraLevel.rawValue, forKey: Key.zebraLevel)
        store.set(showsFalseColor, forKey: Key.showsFalseColor)
        store.set(places.storedValue, forKey: Self.placesKey)
    }

    /// Whether the live camera readout is shown on a camera screen: when it is on, and not
    /// in clean view, which hides it with the other controls (issue #52). An interface that lets the
    /// person keep it there reads ``CameraModel/shownTools(keeping:)`` instead.
    ///
    /// - Parameter isCleanView: Whether clean view is on.
    /// - Returns: `true` if the readout is shown.
    public func showsLiveReadout(inCleanView isCleanView: Bool) -> Bool {
        showsLiveReadout && !isCleanView
    }

    /// Whether any overlay is on, for the settings row's summary.
    public var isAnyOn: Bool {
        showsGrid || showsLevel || showsFocusPeaking || showsHistogram || showsWaveform || showsVectorscope
            || showsLiveReadout || showsZebras || showsFalseColor
    }

    /// The `UserDefaults` keys, one per value.
    enum Key {
        /// Whether the grid is shown, a Boolean.
        static let showsGrid = "NopeSettings.overlays.showsGrid"
        /// The grid style, a ``GridStyle`` raw value.
        static let gridStyle = "NopeSettings.overlays.gridStyle"
        /// The golden spiral's placement, stored before issue #76 removed the golden grids; no
        /// longer read, and removed when the options are stored.
        static let removedSpiralPlacement = "NopeSettings.overlays.spiralPlacement"
        /// Whether the level is shown, a Boolean.
        static let showsLevel = "NopeSettings.overlays.showsLevel"
        /// Whether focus peaking is shown, a Boolean.
        static let showsFocusPeaking = "NopeSettings.overlays.showsFocusPeaking"
        /// The focus peaking color, a ``FocusPeakingColor`` raw value. This name and the next are
        /// short for the Lock Screen camera's copy.
        static let focusPeakingColor = "NopeSettings.overlays.peakingColor"
        /// The focus peaking strength, a ``FocusPeakingStrength`` raw value.
        static let focusPeakingStrength = "NopeSettings.overlays.peakingStrength"
        /// Whether the histogram is shown, a Boolean.
        static let showsHistogram = "NopeSettings.overlays.showsHistogram"
        /// Whether the waveform is shown, a Boolean.
        static let showsWaveform = "NopeSettings.overlays.showsWaveform"
        /// What the waveform shows, a ``WaveformStyle`` raw value.
        static let waveformStyle = "NopeSettings.overlays.waveformStyle"
        /// Whether the vectorscope is shown, a Boolean.
        static let showsVectorscope = "NopeSettings.overlays.showsVectorscope"
        /// Whether the live camera readout is shown, a Boolean.
        static let showsLiveReadout = "NopeSettings.overlays.showsLiveReadout"
        /// Whether zebras are drawn, a Boolean.
        static let showsZebras = "NopeSettings.overlays.showsZebras"
        /// The zebra level, a ``ZebraLevel`` raw value.
        static let zebraLevel = "NopeSettings.overlays.zebraLevel"
        /// Whether false color is drawn, a Boolean.
        static let showsFalseColor = "NopeSettings.overlays.showsFalseColor"
    }
}

extension NopeSettings {
    /// Shows or hides the grid, and saves the change.
    ///
    /// - Parameter isOn: Whether the grid is shown.
    public func setShowsGrid(_ isOn: Bool) {
        var options = overlays
        options.showsGrid = isOn
        setOverlays(options)
    }

    /// Chooses the grid style, and saves the change.
    ///
    /// - Parameter style: The style.
    public func setGridStyle(_ style: GridStyle) {
        var options = overlays
        options.gridStyle = style
        setOverlays(options)
    }

    /// Shows or hides the level, and saves the change.
    ///
    /// - Parameter isOn: Whether the level is shown.
    public func setShowsLevel(_ isOn: Bool) {
        var options = overlays
        options.showsLevel = isOn
        setOverlays(options)
    }

    /// Turns focus peaking on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether in-focus edges are highlighted.
    public func setShowsFocusPeaking(_ isOn: Bool) {
        var options = overlays
        options.showsFocusPeaking = isOn
        setOverlays(options)
    }

    /// Chooses the color focus peaking marks edges in, and saves the change.
    ///
    /// - Parameter color: The color.
    public func setFocusPeakingColor(_ color: FocusPeakingColor) {
        var options = overlays
        options.focusPeakingColor = color
        setOverlays(options)
    }

    /// Chooses how readily focus peaking marks an edge, and saves the change.
    ///
    /// - Parameter strength: The strength.
    public func setFocusPeakingStrength(_ strength: FocusPeakingStrength) {
        var options = overlays
        options.focusPeakingStrength = strength
        setOverlays(options)
    }

    /// Shows or hides the histogram, and saves the change.
    ///
    /// - Parameter isOn: Whether the histogram is shown.
    public func setShowsHistogram(_ isOn: Bool) {
        var options = overlays
        options.showsHistogram = isOn
        setOverlays(options)
    }

    /// Shows or hides the waveform, and saves the change.
    ///
    /// - Parameter isOn: Whether the waveform is shown.
    public func setShowsWaveform(_ isOn: Bool) {
        var options = overlays
        options.showsWaveform = isOn
        setOverlays(options)
    }

    /// Chooses what the waveform shows, and saves the change.
    ///
    /// - Parameter style: Brightness, or red, green and blue.
    public func setWaveformStyle(_ style: WaveformStyle) {
        var options = overlays
        options.waveformStyle = style
        setOverlays(options)
    }

    /// Shows or hides the vectorscope, and saves the change.
    ///
    /// - Parameter isOn: Whether the vectorscope is shown.
    public func setShowsVectorscope(_ isOn: Bool) {
        var options = overlays
        options.showsVectorscope = isOn
        setOverlays(options)
    }

    /// Shows or hides the live camera readout, and saves the change.
    ///
    /// - Parameter isOn: Whether the readout is shown.
    public func setShowsLiveReadout(_ isOn: Bool) {
        var options = overlays
        options.showsLiveReadout = isOn
        setOverlays(options)
    }

    /// Turns zebra stripes on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether zebras are drawn.
    public func setShowsZebras(_ isOn: Bool) {
        var options = overlays
        options.showsZebras = isOn
        setOverlays(options)
    }

    /// Chooses the zebra level, and saves the change.
    ///
    /// - Parameter level: The level.
    public func setZebraLevel(_ level: ZebraLevel) {
        var options = overlays
        options.zebraLevel = level
        setOverlays(options)
    }

    /// Turns false color on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether false color is drawn.
    public func setShowsFalseColor(_ isOn: Bool) {
        var options = overlays
        options.showsFalseColor = isOn
        setOverlays(options)
    }
}
