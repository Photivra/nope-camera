import Foundation

/// A viewfinder overlay the person can move by dragging it, or with the Move actions of
/// VoiceOver, Voice Control and Switch Control (issue #259; docs/design/release-1.2.md,
/// section 13).
///
/// Stability: stable since 1.2.
public enum MovableOverlay: String, CaseIterable, Sendable {
    /// The live histogram.
    case histogram

    /// The live waveform (issue #417).
    case waveform = "wave"

    /// The live vectorscope (issue #417).
    case vectorscope = "scope"

    /// The false-color legend.
    case falseColorLegend = "legend"

    /// The live camera readout.
    case liveReadout = "readout"

    /// The overlays whose places the Lock Screen camera's copy of the settings leaves out
    /// (``NopeSettings/makeLockScreenSnapshot()``): the waveform and the vectorscope, added in
    /// 1.3.0, whose places at their longest don't fit under the copy's size limit beside every
    /// other setting (128 bytes of the 3,072 allowed, worked out from the full copy of
    /// `SharedSettingsTests`). On the Lock Screen camera they stand where the app puts them: in
    /// the column of live aids, under the histogram, where no other overlay stands.
    static let leftOutOfTheLockScreenCopy: Set<MovableOverlay> = [.waveform, .vectorscope]
}

/// The camera layouts that keep their own overlay places: an overlay moved with the iPhone
/// upright keeps that place, and another with it on its side (docs/design/release-1.2.md,
/// section 13, "Stored relative to the picture").
///
/// Stability: stable since 1.2.
public enum OverlayLayout: String, CaseIterable, Sendable {
    /// The picture between bands above and below it, held upright.
    case stackedUpright = "upright"

    /// The stacked layout with the iPhone on its side: the overlays turn upright with the rest
    /// of the picture's contents.
    case stackedSideways = "sideways"

    /// The picture beside a control column: iPad, and any window wider than tall.
    case column

    /// The layout for a camera screen.
    ///
    /// - Parameters:
    ///   - isColumn: Whether the picture is beside a control column.
    ///   - isSideways: Whether the stacked layout's contents are turned upright because the
    ///     iPhone is on its side. Ignored in the column layout, which rotates for real.
    /// - Returns: The layout.
    public static func current(isColumn: Bool, isSideways: Bool) -> OverlayLayout {
        if isColumn { return .column }
        return isSideways ? .stackedSideways : .stackedUpright
    }
}

/// Where a moved overlay's center is, as fractions of the picture's width and height, measured
/// from its leading and top edges. Fractions, not points, so a change of window size keeps the
/// overlay in the same relative place and right-to-left mirrors it.
///
/// Stability: stable since 1.2.
public struct OverlayPlace: Equatable, Sendable {
    /// The center's distance from the leading edge, as a fraction of the width, 0 to 1.
    public let x: Double

    /// The center's distance from the top edge, as a fraction of the height, 0 to 1.
    public let y: Double

    /// Creates a place, or returns `nil` when a fraction is not a finite number from 0 to 1.
    ///
    /// - Parameters:
    ///   - x: The center's distance from the leading edge, as a fraction of the width.
    ///   - y: The center's distance from the top edge, as a fraction of the height.
    public init?(x: Double, y: Double) {
        guard (0...1).contains(x), (0...1).contains(y) else { return nil }
        self.x = x
        self.y = y
    }

    /// Which ninth of the picture the place is in, for VoiceOver's "Moved to top leading".
    public var region: OverlayRegion {
        let column = Self.third(of: x)
        let row = Self.third(of: y)
        return OverlayRegion.allCases[row * 3 + column]
    }

    /// The third a fraction falls in: 0, 1 or 2.
    ///
    /// - Parameter fraction: A fraction from 0 to 1.
    /// - Returns: The third.
    private static func third(of fraction: Double) -> Int {
        if fraction < 1.0 / 3 { return 0 }
        return fraction > 2.0 / 3 ? 2 : 1
    }
}

/// A ninth of the picture, named for VoiceOver after a move ("Moved to top leading").
///
/// Stability: stable since 1.2.
public enum OverlayRegion: CaseIterable, Sendable {
    /// The top leading corner.
    case topLeading
    /// The middle of the top edge.
    case top
    /// The top trailing corner.
    case topTrailing
    /// The middle of the leading edge.
    case leading
    /// The center.
    case center
    /// The middle of the trailing edge.
    case trailing
    /// The bottom leading corner.
    case bottomLeading
    /// The middle of the bottom edge.
    case bottom
    /// The bottom trailing corner.
    case bottomTrailing
}

/// The places the person moved overlays to, per overlay and layout. An overlay with no place
/// in a layout is where the app puts it.
///
/// Stability: stable since 1.2.
///
/// Stored as one string under one settings key, so it is in presets and in the Lock Screen
/// camera's snapshot like every other setting. A part of the string this version can't read is
/// left out (AGENTS.md, "Fail closed"): that overlay goes back to the app's place.
public struct OverlayPlaces: Equatable, Sendable {
    /// One overlay in one layout.
    private struct Slot: Hashable {
        /// The overlay.
        let overlay: MovableOverlay
        /// The layout.
        let layout: OverlayLayout
    }

    /// The places, by overlay and layout.
    private var places: [Slot: OverlayPlace] = [:]

    /// Creates the defaults: every overlay where the app puts it.
    public init() {}

    /// Reads places from their stored form, leaving out any entry that can't be read.
    ///
    /// - Parameter storedValue: The stored form, ``storedValue``.
    init(storedValue: String) {
        for entry in storedValue.split(separator: Self.entrySeparator) {
            let halves = entry.split(separator: "=", omittingEmptySubsequences: false)
            guard halves.count == 2 else { continue }
            let names = halves[0].split(separator: "@", omittingEmptySubsequences: false)
            let fractions = halves[1].split(separator: ",", omittingEmptySubsequences: false)
            guard names.count == 2, fractions.count == 2,
                let overlay = MovableOverlay(rawValue: String(names[0])),
                let layout = OverlayLayout(rawValue: String(names[1])),
                let x = Double(fractions[0]), let y = Double(fractions[1]),
                let place = OverlayPlace(x: x, y: y)
            else { continue }
            places[Slot(overlay: overlay, layout: layout)] = place
        }
    }

    /// The character between entries of the stored form.
    private static let entrySeparator: Character = ";"

    /// The stored form: `overlay@layout=x,y` entries, sorted, each fraction to three decimals
    /// (a thousandth of a 1,376-point iPad side is under 1.4 points), separated by semicolons.
    /// Empty when no overlay was moved.
    var storedValue: String {
        places.map { slot, place in
            "\(slot.overlay.rawValue)@\(slot.layout.rawValue)=\(Self.decimal(place.x)),\(Self.decimal(place.y))"
        }
        .sorted()
        .joined(separator: String(Self.entrySeparator))
    }

    /// A fraction to three decimals, in the POSIX locale's form.
    ///
    /// - Parameter fraction: The fraction.
    /// - Returns: Such as "0.250".
    private static func decimal(_ fraction: Double) -> String {
        String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), fraction)
    }

    /// Whether no overlay was moved in any layout.
    public var isEmpty: Bool { places.isEmpty }

    /// The places without those of some overlays, which go back to where the app puts them.
    ///
    /// - Parameter overlays: The overlays to leave out.
    /// - Returns: The other overlays' places.
    func leavingOut(_ overlays: Set<MovableOverlay>) -> OverlayPlaces {
        var kept = self
        kept.places = places.filter { !overlays.contains($0.key.overlay) }
        return kept
    }

    /// Where an overlay was moved to in a layout, or `nil` where the app puts it. Setting `nil`
    /// returns it to the app's place.
    ///
    /// - Parameters:
    ///   - overlay: The overlay.
    ///   - layout: The layout.
    public subscript(overlay: MovableOverlay, layout: OverlayLayout) -> OverlayPlace? {
        get { places[Slot(overlay: overlay, layout: layout)] }
        set { places[Slot(overlay: overlay, layout: layout)] = newValue }
    }
}

/// A rectangle in points, for ``OverlayPlacement``: the x axis runs from the leading edge, the
/// y axis from the top.
///
/// Stability: stable since 1.2.
public struct OverlayFrame: Equatable, Sendable {
    /// The leading edge.
    public var x: Double

    /// The top edge.
    public var y: Double

    /// The width.
    public var width: Double

    /// The height.
    public var height: Double

    /// Creates a frame.
    ///
    /// - Parameters:
    ///   - x: The leading edge, in points.
    ///   - y: The top edge, in points.
    ///   - width: The width, in points.
    ///   - height: The height, in points.
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    /// A frame of a size centered on a point.
    ///
    /// - Parameters:
    ///   - centerX: The center's distance from the leading edge, in points.
    ///   - centerY: The center's distance from the top edge, in points.
    ///   - width: The width, in points.
    ///   - height: The height, in points.
    public init(centerX: Double, centerY: Double, width: Double, height: Double) {
        self.init(x: centerX - width / 2, y: centerY - height / 2, width: width, height: height)
    }

    /// The trailing edge.
    public var maxX: Double { x + width }

    /// The bottom edge.
    public var maxY: Double { y + height }

    /// The center's distance from the leading edge.
    public var midX: Double { x + width / 2 }

    /// The center's distance from the top edge.
    public var midY: Double { y + height / 2 }

    /// Whether the frame has no area, as an empty row reports.
    public var isEmpty: Bool { width <= 0 || height <= 0 }

    /// Whether two frames overlap with some area. Frames that only touch don't, and an empty
    /// frame overlaps nothing.
    ///
    /// - Parameter other: The other frame.
    /// - Returns: `true` when they overlap.
    public func overlaps(_ other: OverlayFrame) -> Bool {
        guard !isEmpty, !other.isEmpty else { return false }
        return x < other.maxX && other.x < maxX && y < other.maxY && other.y < maxY
    }

    /// The frame grown by a distance on every side; a negative distance shrinks it.
    ///
    /// - Parameter distance: The distance, in points.
    /// - Returns: The grown frame.
    public func grown(by distance: Double) -> OverlayFrame {
        OverlayFrame(x: x - distance, y: y - distance, width: width + 2 * distance, height: height + 2 * distance)
    }
}

/// One step of a move without dragging: a tenth of the picture in a direction (VoiceOver's
/// "Move Up" and the others).
///
/// Stability: stable since 1.2.
public enum OverlayStep: CaseIterable, Sendable {
    /// Toward the top edge.
    case up
    /// Toward the bottom edge.
    case down
    /// Toward the leading edge.
    case leading
    /// Toward the trailing edge.
    case trailing
}

/// The rules for where a moved overlay may stay (issue #259; docs/design/release-1.2.md,
/// section 13, decision 171 (b)): inside the picture, a margin from its edges, and not over a
/// control or another overlay. Dropped over one of those, it goes to the nearest place that is
/// free. Any interface can use them; they hold no sizes of their own.
///
/// Stability: stable since 1.2.
public enum OverlayPlacement {
    /// The share of the picture one step moves (docs/design/release-1.2.md, section 13: "each a
    /// tenth of the picture").
    public static let stepShare = 0.1

    /// A frame moved inside an area: as close to where it was as the area allows. A frame larger
    /// than the area along an axis is centered on that axis.
    ///
    /// - Parameters:
    ///   - frame: The frame.
    ///   - area: Where it may be.
    /// - Returns: The frame inside the area.
    public static func clamped(_ frame: OverlayFrame, in area: OverlayFrame) -> OverlayFrame {
        var clamped = frame
        clamped.x = clamp(frame.x, lowest: area.x, highest: area.maxX - frame.width)
        clamped.y = clamp(frame.y, lowest: area.y, highest: area.maxY - frame.height)
        return clamped
    }

    /// A position along one axis kept between two ends; centered between them when they cross.
    ///
    /// - Parameters:
    ///   - value: The position.
    ///   - lowest: The lowest it may be.
    ///   - highest: The highest it may be.
    /// - Returns: The position kept between them.
    private static func clamp(_ value: Double, lowest: Double, highest: Double) -> Double {
        guard highest >= lowest else { return (lowest + highest) / 2 }
        return min(max(value, lowest), highest)
    }

    /// Where an overlay stays: the wanted frame moved inside the area, then, if it lies over a
    /// blocked frame (a control, a row of the camera or another overlay), the nearest free frame,
    /// along the shortest path from where it was wanted.
    ///
    /// The candidates are the wanted place and the places that touch each blocked frame, a gap
    /// away, on each side; for rectangles that is where the nearest free place lies.
    ///
    /// - Parameters:
    ///   - wanted: Where the overlay was dropped or stored, in points.
    ///   - area: Where it may be: the picture less its margin.
    ///   - blocked: The frames it may not lie over. Empty frames are ignored.
    ///   - gap: The least distance from a blocked frame, in points.
    /// - Returns: The frame, or `nil` when the overlay doesn't fit the area or no free place is
    ///   left; the interface then leaves it out until there is room, as it does for the aids
    ///   today.
    public static func resolved(
        _ wanted: OverlayFrame, in area: OverlayFrame, avoiding blocked: [OverlayFrame], gap: Double
    ) -> OverlayFrame? {
        guard wanted.width <= area.width, wanted.height <= area.height else { return nil }
        let obstacles = blocked.filter { !$0.isEmpty }.map { $0.grown(by: gap) }
        let start = clamped(wanted, in: area)
        let isFree = { (frame: OverlayFrame) in !obstacles.contains { $0.overlaps(frame) } }
        if isFree(start) { return start }
        let xs = [start.x] + obstacles.flatMap { [$0.x - start.width, $0.maxX] }
        let ys = [start.y] + obstacles.flatMap { [$0.y - start.height, $0.maxY] }
        var best: (frame: OverlayFrame, distance: Double)?
        for y in ys {
            for x in xs {
                let candidate = clamped(OverlayFrame(x: x, y: y, width: start.width, height: start.height), in: area)
                guard isFree(candidate) else { continue }
                let distance = squaredDistance(candidate, start)
                if best.map({ distance < $0.distance }) ?? true { best = (candidate, distance) }
            }
        }
        return best?.frame
    }

    /// The squared distance between two frames' centers.
    ///
    /// - Parameters:
    ///   - first: A frame.
    ///   - second: Another frame.
    /// - Returns: The squared distance, in square points.
    private static func squaredDistance(_ first: OverlayFrame, _ second: OverlayFrame) -> Double {
        let dx = first.midX - second.midX
        let dy = first.midY - second.midY
        return dx * dx + dy * dy
    }

    /// Where a step moves an overlay: a tenth of the picture in the step's direction, or as many
    /// tenths as it takes to pass what is in the way, up to the area's edge.
    ///
    /// - Parameters:
    ///   - frame: Where the overlay is now, in points.
    ///   - step: The direction.
    ///   - picture: The picture, whose width or height sets the step's length.
    ///   - area: Where the overlay may be.
    ///   - blocked: The frames it may not lie over.
    ///   - gap: The least distance from a blocked frame, in points.
    /// - Returns: The new frame, or `nil` when it can't move that way (at the edge, or nothing
    ///   free before it).
    public static func stepped(
        _ frame: OverlayFrame, _ step: OverlayStep, picture: OverlayFrame, area: OverlayFrame, avoiding blocked: [OverlayFrame],
        gap: Double
    ) -> OverlayFrame? {
        let obstacles = blocked.filter { !$0.isEmpty }.map { $0.grown(by: gap) }
        var previous = frame
        for count in 1...Int((1 / stepShare).rounded()) {
            var moved = frame
            let distance = Double(count) * stepShare
            switch step {
            case .up: moved.y -= distance * picture.height
            case .down: moved.y += distance * picture.height
            case .leading: moved.x -= distance * picture.width
            case .trailing: moved.x += distance * picture.width
            }
            moved = clamped(moved, in: area)
            // At the edge: another tenth moves it no further.
            guard moved != previous else { return nil }
            if !obstacles.contains(where: { $0.overlaps(moved) }) { return moved }
            previous = moved
        }
        return nil
    }

    /// The place to store for a frame: its center as fractions of the picture.
    ///
    /// - Parameters:
    ///   - frame: The overlay's frame, in points.
    ///   - picture: The picture's frame, in points.
    /// - Returns: The place, or `nil` for a picture with no area.
    public static func place(of frame: OverlayFrame, in picture: OverlayFrame) -> OverlayPlace? {
        guard !picture.isEmpty else { return nil }
        let x = min(max((frame.midX - picture.x) / picture.width, 0), 1)
        let y = min(max((frame.midY - picture.y) / picture.height, 0), 1)
        return OverlayPlace(x: x, y: y)
    }

    /// The frame of an overlay of a size at a stored place, before the rules above apply.
    ///
    /// - Parameters:
    ///   - width: The overlay's width, in points.
    ///   - height: The overlay's height, in points.
    ///   - place: The stored place.
    ///   - picture: The picture's frame, in points.
    /// - Returns: The frame centered on the place.
    public static func frame(width: Double, height: Double, at place: OverlayPlace, in picture: OverlayFrame) -> OverlayFrame {
        OverlayFrame(
            centerX: picture.x + place.x * picture.width, centerY: picture.y + place.y * picture.height, width: width,
            height: height)
    }
}

extension OverlayOptions {
    /// The store key of ``places``, a string (``OverlayPlaces``).
    static let placesKey = "NopeSettings.overlays.places"
}

extension NopeSettings {
    /// Moves an overlay to a place in a layout, or returns it to the app's place with `nil`, and
    /// saves the change.
    ///
    /// - Parameters:
    ///   - place: The place, or `nil` for the app's place.
    ///   - overlay: The overlay.
    ///   - layout: The layout the place is for.
    public func setOverlayPlace(_ place: OverlayPlace?, for overlay: MovableOverlay, in layout: OverlayLayout) {
        var options = overlays
        options.places[overlay, layout] = place
        setOverlays(options)
    }

    /// Replaces every overlay place, and saves the change: a preset from before 1.2.0, which
    /// holds no places, leaves them as they were.
    ///
    /// - Parameter places: The places.
    func setOverlayPlaces(_ places: OverlayPlaces) {
        var options = overlays
        options.places = places
        setOverlays(options)
    }

    /// Whether a snapshot holds overlay places: a preset saved in 1.2.0 or later does, even with
    /// none moved (``makePresetSnapshot()``); one saved before does not, and an unreadable one is
    /// treated as holding none.
    ///
    /// - Parameter snapshot: A snapshot or a preset's settings.
    /// - Returns: `true` when it stores ``OverlayOptions/places``.
    static func holdsOverlayPlaces(_ snapshot: NopeSettingsSnapshot) -> Bool {
        let values = try? PropertyListSerialization.propertyList(from: snapshot.values, format: nil) as? [String: Any]
        return values?[OverlayOptions.placesKey] != nil
    }
}
