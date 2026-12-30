import Foundation

/// Which of the system's bars a screen hides: the status bar and the Home indicator (issues #175
/// and #176; `docs/design/release-1.1.md`, sections 30.2 and 31).
///
/// Stability: stable since 1.2.
///
/// One pure rule decides both, for clean view and Night Mode together. On the camera screen the
/// bars are hidden while clean view or Night Mode is on; in the Last Photo viewer, while Night Mode
/// is on. Wherever Night Mode hides the status bar, the app draws its own red time and battery in
/// the band the bar leaves (``NightStatus``), so the person still has them without a white bar.
///
/// The Home indicator is only asked to hide (SwiftUI's `persistentSystemOverlays(.hidden)`): iOS
/// fades it after the last touch and shows it again on the next one, and the system's edge
/// gestures are never deferred, so one swipe up from the bottom edge still goes Home.
///
/// ```swift
/// let bars = SystemBarsRule.bars(on: .camera, isCleanView: true, isNightMode: false)
/// bars.hidesStatusBar      // true
/// bars.showsNightStatus    // false: in clean view without Night Mode nothing replaces the bar
/// ```
public enum SystemBarsRule {
    /// A screen of the app, as far as the system's bars are concerned.
    public enum Screen: CaseIterable, Sendable {
        /// The camera screen while the camera starts or is ready.
        case camera

        /// The Last Photo viewer.
        case viewer

        /// The camera screen's pages that show no camera: first run, camera access declined and no
        /// camera. Outside the rule: the status bar shows, and the Home indicator is hidden in
        /// Night Mode as in 1.0.0.
        case cameraAccess
    }

    /// What a screen does with the system's bars.
    public struct Bars: Equatable, Sendable {
        /// Whether the status bar is hidden (SwiftUI's `statusBarHidden`).
        public let hidesStatusBar: Bool

        /// Whether the Home indicator is asked to hide (`persistentSystemOverlays(.hidden)`).
        public let hidesHomeIndicator: Bool

        /// Whether the app's own Night Mode time and battery are drawn where the status bar was
        /// (``NightStatus``).
        public let showsNightStatus: Bool

        /// Creates the bars' state.
        ///
        /// - Parameters:
        ///   - hidesStatusBar: Whether the status bar is hidden.
        ///   - hidesHomeIndicator: Whether the Home indicator is asked to hide.
        ///   - showsNightStatus: Whether the app's own time and battery are drawn.
        public init(hidesStatusBar: Bool, hidesHomeIndicator: Bool, showsNightStatus: Bool) {
            self.hidesStatusBar = hidesStatusBar
            self.hidesHomeIndicator = hidesHomeIndicator
            self.showsNightStatus = showsNightStatus
        }
    }

    /// Which screen the camera screen is in a camera state: ``Screen/camera`` while the camera
    /// starts or is ready; ``Screen/cameraAccess`` on first run, with camera access declined and
    /// with no camera.
    ///
    /// - Parameter state: The camera's state.
    /// - Returns: The screen, for ``bars(on:isCleanView:isNightMode:)``.
    public static func screen(for state: CameraState) -> Screen {
        switch state {
        case .starting, .ready: .camera
        case .needsPermission, .permissionDenied, .unavailable: .cameraAccess
        }
    }

    /// The bars for a screen (the table of the design's section 30.2).
    ///
    /// | Screen | Clean view | Night Mode | Status bar | Home indicator |
    /// | --- | --- | --- | --- | --- |
    /// | Camera | off | off | shown | shown |
    /// | Camera | on | off | hidden | hidden |
    /// | Camera | off | on | hidden, with the night status | hidden |
    /// | Camera | on | on | hidden, with the night status | hidden |
    /// | Viewer | either | off | shown | shown |
    /// | Viewer | either | on | hidden, with the night status | hidden |
    ///
    /// - Parameters:
    ///   - screen: The screen.
    ///   - isCleanView: Whether clean view is on. Only the camera reads it.
    ///   - isNightMode: Whether Night Mode is on.
    /// - Returns: Whether each bar is hidden, and whether the night status is drawn.
    public static func bars(on screen: Screen, isCleanView: Bool, isNightMode: Bool) -> Bars {
        switch screen {
        case .camera:
            let hides = isCleanView || isNightMode
            return Bars(hidesStatusBar: hides, hidesHomeIndicator: hides, showsNightStatus: isNightMode)
        case .viewer:
            return Bars(hidesStatusBar: isNightMode, hidesHomeIndicator: isNightMode, showsNightStatus: isNightMode)
        case .cameraAccess:
            return Bars(hidesStatusBar: false, hidesHomeIndicator: isNightMode, showsNightStatus: false)
        }
    }
}

/// The top inset the camera keeps while the status bar is hidden, so the picture does not move
/// (issue #175; `docs/design/release-1.1.md`, section 30.2, "The picture does not move").
///
/// Stability: stable since 1.2.
///
/// On a device whose safe area shrinks when the status bar hides, the camera would otherwise lay
/// itself out higher in clean view and lower again when the controls return. The camera keeps the
/// larger of the inset it remembered with the bar showing and the current one. A remembered
/// inset belongs to one window size, so an inset from another size is never kept: a rotation or a
/// resized window to a size not measured yet has none until the bar is shown in it, and a size
/// measured before keeps its own (turning an iPhone and back in clean view). Sizes are compared in
/// whole points, so a fraction of a point from layout is the same window. On a device whose safe
/// area does not change (a Dynamic Island or a notch), the two are equal and nothing is added.
///
/// An inset that is still there while the bar is hidden is not the bar's (it is the island's or
/// the notch's), so it is remembered as it is. Otherwise a window size first seen with the bar
/// hidden would wait for the bar to change the inset, which on such a device it never does, and
/// the bar would stay.
///
/// Night Mode never shows the bar to measure it (issue #176: no pixel that isn't red). In a window
/// size not measured yet it borrows the inset last measured with the bar in a window of the same
/// height class (``insetWithStatusBar(borrowing:)``): the status bar's height doesn't change with
/// the window's width or orientation, and iOS hides the bar in a vertically compact window
/// (`UIViewController.prefersStatusBarHidden`), so the two height classes are kept apart. An inset
/// borrowed is never remembered: the first measurement with the bar in that size replaces it.
/// Clean view without Night Mode doesn't borrow, and shows the bar for the one layout that
/// measures it, as before.
///
/// ```swift
/// var kept = KeptTopInset()
/// kept.update(windowSize: Size(width: 820, height: 1180), inset: 24, isStatusBarHidden: false)
/// kept.update(windowSize: Size(width: 820, height: 1180), inset: 0, isStatusBarHidden: true)
/// kept.extraInset  // 24: the camera adds what the hidden bar took away
/// ```
public struct KeptTopInset: Equatable, Sendable {
    /// A window's size, in points.
    public struct Size: Hashable, Sendable {
        /// The width, in points.
        public let width: Double

        /// The height, in points.
        public let height: Double

        /// Creates a size.
        ///
        /// - Parameters:
        ///   - width: The width, in points.
        ///   - height: The height, in points.
        public init(width: Double, height: Double) {
            self.width = width
            self.height = height
        }
    }

    /// The current window size, in whole points, or `nil` before the first update.
    public private(set) var windowSize: Size?

    /// The top inset measured with the status bar showing in each window size, in points.
    private var rememberedInsets: [Size: Double] = [:]

    /// The top inset last measured with the status bar showing, for each height class (`true`:
    /// vertically compact), in points.
    private var lastInsetsWithStatusBar: [Bool: Double] = [:]

    /// Whether the current window is vertically compact (an iPhone held sideways), where iOS
    /// hides the status bar.
    public private(set) var isCompactHeight = false

    /// The top inset measured with the status bar showing in ``windowSize``, in points, or `nil`
    /// while none was measured in this window size.
    public var rememberedInset: Double? {
        windowSize.flatMap { rememberedInsets[$0] }
    }

    /// The current top inset of the safe area, in points.
    public private(set) var currentInset: Double = 0

    /// The insets a screen opened later may borrow: the top inset last measured with the status
    /// bar showing, for each height class (`true`: vertically compact), in points.
    public var borrowableInsets: [Bool: Double] {
        lastInsetsWithStatusBar
    }

    /// Creates the rule with nothing remembered.
    public init() {}

    /// Creates the rule with nothing remembered for any window size, and the insets another
    /// screen measured with the status bar to borrow (``insetWithStatusBar(borrowing:)``): a
    /// screen opened in Night Mode over the camera (the Last Photo viewer) then never shows the
    /// bar to measure it either.
    ///
    /// - Parameter borrowableInsets: Another screen's ``borrowableInsets``.
    public init(borrowableInsets: [Bool: Double]) {
        lastInsetsWithStatusBar = borrowableInsets
    }

    /// Takes a new measurement of the window and its safe area.
    ///
    /// The window size is rounded to whole points. With the status bar showing, the inset is
    /// remembered for this window size, never smaller than one remembered before in it; a first
    /// inset of zero is not remembered unless the window is vertically compact, because the
    /// system may not have drawn the bar yet. With the
    /// bar hidden, in a window size with none remembered yet, an inset above zero is remembered:
    /// hiding the bar left it, so the bar would not add to it. An inset of zero with the bar
    /// hidden says nothing about the bar.
    ///
    /// - Parameters:
    ///   - windowSize: The window's size, in points.
    ///   - inset: The safe area's top inset now, in points.
    ///   - isStatusBarHidden: Whether the status bar is hidden now.
    ///   - isCompactHeight: Whether the window is vertically compact, for the inset borrowed in a
    ///     window size not measured yet (``insetWithStatusBar(borrowing:)``).
    public mutating func update(windowSize: Size, inset: Double, isStatusBarHidden: Bool, isCompactHeight: Bool = false) {
        let size = Size(width: windowSize.width.rounded(), height: windowSize.height.rounded())
        self.windowSize = size
        self.isCompactHeight = isCompactHeight
        currentInset = inset
        // The larger of the two: a measurement made just after the bar was asked back can still
        // see the inset without it, for the moment before the system shows the bar.
        if !isStatusBarHidden {
            // A first inset of zero in a window that has a status bar says nothing yet: at a
            // launch into clean view with the iPhone held sideways iOS reported 0 before it
            // drew the bar, the camera took that for the bar's, hid the bar and laid itself out
            // 20 points higher until the controls first showed (a 4.7-inch iPhone in the
            // Simulator: the picture opened at 22 points and moved to 32). The bar stays for the
            // next measurement.
            guard inset > 0 || isCompactHeight || rememberedInsets[size] != nil else { return }
            let measured = max(rememberedInsets[size] ?? inset, inset)
            rememberedInsets[size] = measured
            lastInsetsWithStatusBar[isCompactHeight] = measured
        } else if inset > 0, rememberedInsets[size] == nil {
            rememberedInsets[size] = inset
        }
    }

    /// The top inset with the status bar showing in the current window, in points: the one
    /// remembered for this window size, or, when borrowing and none is remembered, the one last
    /// measured with the bar in a window of the same height class. `nil` when neither is known.
    ///
    /// - Parameter borrowing: Whether an inset from another window size of the same height class
    ///   may stand in: `true` in Night Mode, which never shows the bar to measure it.
    /// - Returns: The inset, in points, or `nil`.
    public func insetWithStatusBar(borrowing: Bool) -> Double? {
        if let rememberedInset { return rememberedInset }
        return borrowing ? lastInsetsWithStatusBar[isCompactHeight] : nil
    }

    /// Whether the status bar may hide without moving the picture
    /// (``knowsInsetWithStatusBar``), counting a borrowed inset when borrowing.
    ///
    /// - Parameter borrowing: Whether a borrowed inset counts (``insetWithStatusBar(borrowing:)``).
    /// - Returns: `true` when the inset with the bar is known or borrowed.
    public func knowsInsetWithStatusBar(borrowing: Bool) -> Bool {
        insetWithStatusBar(borrowing: borrowing) != nil
    }

    /// Whether a screen's bars borrow an inset in a window size not measured yet
    /// (``insetWithStatusBar(borrowing:)``): in Night Mode, where showing the system's bar to
    /// measure it would show pixels that aren't red (issue #176). Clean view alone doesn't.
    ///
    /// - Parameter bars: What the screen does with the bars.
    /// - Returns: `true` when the night status is drawn.
    public static func borrows(for bars: SystemBarsRule.Bars) -> Bool {
        bars.showsNightStatus
    }

    /// Whether the status bar is hidden now: the rule hides it, and its inset is known for the
    /// window or, in Night Mode, borrowed (``borrows(for:)``). Otherwise the bar shows for the one
    /// layout that measures it. In a window marked vertically compact no inset is kept
    /// (``keptInset(borrowing:)``), so there is nothing to measure and the bar hides at once.
    ///
    /// - Parameter bars: What the screen does with the bars.
    /// - Returns: `true` when the status bar is hidden.
    public func hidesStatusBar(_ bars: SystemBarsRule.Bars) -> Bool {
        bars.hidesStatusBar && (isCompactHeight || knowsInsetWithStatusBar(borrowing: Self.borrows(for: bars)))
    }

    /// The top inset the camera lays itself out with (``keptInset``), counting a borrowed inset
    /// when borrowing.
    ///
    /// - Parameter borrowing: Whether a borrowed inset counts (``insetWithStatusBar(borrowing:)``).
    /// - Returns: The inset, in points.
    public func keptInset(borrowing: Bool) -> Double {
        // Before the first measurement the window's own inset isn't known, so nothing is added
        // for an inset borrowed from another screen: on a phone with a Dynamic Island the inset
        // stays with the bar hidden, and adding the borrowed one would move the first layout.
        guard windowSize != nil else { return currentInset }
        // In a vertically compact window (an iPhone held sideways) iOS shows no status bar, so
        // there is no bar's inset to keep. An inset remembered there comes from a measurement
        // taken during a turn, and adding it fed back: the iPhone camera laid out sideways under
        // the Last Photo viewer measured another size with the inset added, remembered a smaller
        // one there, dropped it, and so on, and the app never went idle (`testDetailsSideways`).
        guard !isCompactHeight else { return currentInset }
        return max(insetWithStatusBar(borrowing: borrowing) ?? currentInset, currentInset)
    }

    /// What the camera adds above its content (``extraInset``), counting a borrowed inset when
    /// borrowing.
    ///
    /// - Parameter borrowing: Whether a borrowed inset counts (``insetWithStatusBar(borrowing:)``).
    /// - Returns: The added inset, in points.
    public func extraInset(borrowing: Bool) -> Double {
        keptInset(borrowing: borrowing) - currentInset
    }

    /// Whether the inset with the status bar showing is known for the current window size, so the
    /// bar may hide without moving the picture. Until it is (the first layout of Start in Clean
    /// View, or the first in a window size not measured yet), the camera keeps the bar for the one
    /// layout that measures it.
    public var knowsInsetWithStatusBar: Bool {
        knowsInsetWithStatusBar(borrowing: false)
    }

    /// The top inset the camera lays itself out with: the larger of the remembered inset and the
    /// current one, in points.
    public var keptInset: Double {
        keptInset(borrowing: false)
    }

    /// What the camera adds above its content to keep ``keptInset``, in points: zero while the
    /// bar shows, or on a device whose safe area does not change.
    public var extraInset: Double {
        extraInset(borrowing: false)
    }
}
