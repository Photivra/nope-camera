import Foundation

/// A setting the person can change from the device's capture button: the Camera Control on
/// iPhones that have one (new in 1.3).
///
/// Stability: stable since 1.3.
///
/// A light press on the Camera Control shows a small overlay the system draws; sliding a finger
/// along the button changes the value, and a light double press chooses another item
/// (Apple, "Enhancing your app experience with the Camera Control"). The package offers the items
/// below as index pickers over the same steps the interface's own controls use
/// (``ControlScale``), so the button and the screen always set the same values. A full press is
/// the shutter, as before; that is not an item.
///
/// The person chooses the items (``NopeSettings/captureControlItems``); none is chosen until
/// they do. The cases are listed in the order the overlay shows them.
public enum CaptureControlItem: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    /// Exposure compensation, in EV. Works in full auto and with manual controls on.
    case exposureCompensation
    /// The ISO. Offered while manual controls are on.
    case iso
    /// The shutter speed. Offered while manual controls are on.
    case shutter
    /// The aperture, on a lens whose aperture can change. Offered while manual controls are on.
    case aperture
    /// The lens, among those the lens buttons show (``CameraSwitch/lensGroup(lenses:selected:)``).
    case lens

    /// The manual control the item sets, or `nil` for ``lens``.
    public var manualControl: ManualControl? {
        switch self {
        case .exposureCompensation: .exposureCompensation
        case .iso: .iso
        case .shutter: .shutter
        case .aperture: .aperture
        case .lens: nil
        }
    }

    /// Items as they are stored and shown: each at most once, in the order of the cases.
    ///
    /// - Parameter items: Items in any order, with or without repeats.
    /// - Returns: The same items, once each, in the order of ``allCases``.
    public static func ordered(_ items: [CaptureControlItem]) -> [CaptureControlItem] {
        allCases.filter(items.contains)
    }
}

/// One picker of the capture button's overlay, as plain values: what a
/// ``CaptureControlsBackend`` shows.
///
/// Stability: stable since 1.3.
///
/// The system draws the picker; an app supplies only its title, the name of its symbol and the
/// text of each option (``CaptureControlLabels``).
public struct CaptureControlPicker: Equatable, Sendable {
    /// What the picker changes.
    public let item: CaptureControlItem

    /// The picker's short title, in the person's language.
    public let title: String

    /// The name of the picker's symbol. On Apple's platforms, an SF Symbol's name: the system
    /// takes no other picture there (Human Interface Guidelines, "Camera Control").
    public let symbolName: String

    /// The text of each option, in order.
    public let optionTitles: [String]

    /// The option in use, an index into ``optionTitles``.
    public var selectedIndex: Int

    /// Whether the person can change the picker now.
    public var isEnabled: Bool

    /// Creates a picker.
    ///
    /// - Parameters:
    ///   - item: What the picker changes.
    ///   - title: The picker's short title.
    ///   - symbolName: The name of the picker's symbol.
    ///   - optionTitles: The text of each option, in order.
    ///   - selectedIndex: The option in use, an index into `optionTitles`.
    ///   - isEnabled: Whether the person can change the picker now.
    public init(
        item: CaptureControlItem, title: String, symbolName: String, optionTitles: [String], selectedIndex: Int,
        isEnabled: Bool
    ) {
        self.item = item
        self.title = title
        self.symbolName = symbolName
        self.optionTitles = optionTitles
        self.selectedIndex = selectedIndex
        self.isEnabled = isEnabled
    }

    /// Whether another picker is the same control with the same options, whatever each one's
    /// selection and enabled state. Pickers that differ here have to be made again; the others
    /// are only updated (``CaptureControlsBackend/updateCaptureControl(_:selectedIndex:isEnabled:)``).
    ///
    /// - Parameter other: Another picker.
    /// - Returns: `true` when item, title, symbol and options are equal.
    public func hasSameOptions(as other: CaptureControlPicker) -> Bool {
        item == other.item && title == other.title && symbolName == other.symbolName && optionTitles == other.optionTitles
    }
}

/// An option the person chose on the capture button.
///
/// Stability: stable since 1.3.
public struct CaptureControlPick: Equatable, Sendable {
    /// The picker the person used.
    public let item: CaptureControlItem

    /// The option chosen, an index into the picker's ``CaptureControlPicker/optionTitles``.
    public let index: Int

    /// Creates a pick.
    ///
    /// - Parameters:
    ///   - item: The picker the person used.
    ///   - index: The option chosen.
    public init(item: CaptureControlItem, index: Int) {
        self.item = item
        self.index = index
    }
}

/// The words and symbols of the capture button's pickers, which the app supplies: the package
/// holds no interface text.
///
/// Stability: stable since 1.3.
///
/// Set it once on ``CaptureControlsModel/labels`` before the camera screen appears. Each closure
/// runs on the main actor.
public struct CaptureControlLabels {
    /// The short title of an item's picker, such as "ISO".
    public var title: @MainActor (CaptureControlItem) -> String

    /// The name of an item's symbol (``CaptureControlPicker/symbolName``).
    public var symbolName: @MainActor (CaptureControlItem) -> String

    /// The text of one value of a manual control, in the control's unit
    /// (``ManualControlIntent/setValue(_:_:)``), such as "1/125" for a shutter of 0.008 seconds.
    public var value: @MainActor (ManualControl, Double) -> String

    /// The text of a lens, such as "0.5×" or "Wide".
    public var lens: @MainActor (Lens) -> String

    /// Creates the labels.
    ///
    /// - Parameters:
    ///   - title: The short title of an item's picker.
    ///   - symbolName: The name of an item's symbol.
    ///   - value: The text of one value of a manual control.
    ///   - lens: The text of a lens.
    public init(
        title: @escaping @MainActor (CaptureControlItem) -> String,
        symbolName: @escaping @MainActor (CaptureControlItem) -> String,
        value: @escaping @MainActor (ManualControl, Double) -> String,
        lens: @escaping @MainActor (Lens) -> String
    ) {
        self.title = title
        self.symbolName = symbolName
        self.value = value
        self.lens = lens
    }
}

/// A ``CaptureBackend`` whose device has a capture button that can show pickers: the Camera
/// Control.
///
/// Stability: stable since 1.3.
///
/// `NopeCapture`'s AVFoundation backend and ``SimulatedCaptureBackend`` implement it. With a
/// backend that doesn't, ``CaptureControlsModel/isSupported`` stays `false` and nothing is shown.
public protocol CaptureControlsBackend: CaptureBackend {
    /// Each option the person chooses on the button, as it is chosen.
    /// ``CameraModel/serveCaptureControlPicks()`` is its only consumer. The stream ends when the
    /// backend is released.
    var captureControlPicks: AsyncStream<CaptureControlPick> { get }

    /// Whether this device's button can show pickers at all. `false` on a device without the
    /// button.
    ///
    /// - Returns: Whether pickers can be shown.
    func supportsCaptureControls() async -> Bool

    /// Replaces the button's pickers. An empty list removes them all, which leaves the button
    /// as the shutter only.
    ///
    /// The system limits how many controls an app may add; pickers past the limit are left out.
    ///
    /// - Parameter pickers: The pickers, in the order to show them.
    /// - Returns: The items of the pickers the system took, in order.
    func setCaptureControls(_ pickers: [CaptureControlPicker]) async -> [CaptureControlItem]

    /// Changes the selection and the enabled state of a picker that is shown. Does nothing for
    /// an item that has no picker.
    ///
    /// - Parameters:
    ///   - item: The picker.
    ///   - selectedIndex: The option in use. An index the picker doesn't have is ignored.
    ///   - isEnabled: Whether the person can change the picker now.
    func updateCaptureControl(_ item: CaptureControlItem, selectedIndex: Int, isEnabled: Bool) async
}

/// What the capture button's light press offers: the person's choice of items, and the pickers
/// shown for them (new in 1.3).
///
/// Stability: stable since 1.3.
///
/// ``CameraModel`` owns one as ``CameraModel/captureControls``. An app sets ``labels`` once, sends
/// the person's choice with ``CameraIntent/setCaptureControlItems(_:)``, and runs
/// ``CameraModel/observeCaptureControls()`` and ``CameraModel/serveCaptureControlPicks()`` while
/// the camera screen is shown. With no item chosen nothing is added to the button, which is the
/// state before the person chooses.
///
/// Isolated to the main actor, like ``CameraModel``.
@MainActor
@Observable
public final class CaptureControlsModel {
    /// The items the person chose, in the order of ``CaptureControlItem/allCases``. Empty until
    /// the app sends its value.
    public internal(set) var items: [CaptureControlItem] = []

    /// The app's words and symbols, or `nil`, with which no picker is shown.
    public var labels: CaptureControlLabels?

    /// Whether this device's button can show pickers. `false` until
    /// ``CameraModel/observeCaptureControls()`` has asked the backend; an interface offers the
    /// setting only while it is `true`.
    public internal(set) var isSupported = false

    /// The pickers the system took, as last sent to it.
    public internal(set) var shown: [CaptureControlPicker] = []

    /// The pickers last sent to the backend, whether or not the system took each one. Not
    /// observed: the loop that follows the camera's state writes it.
    @ObservationIgnored var requested: [CaptureControlPicker] = []

    /// Creates the model with nothing chosen and no labels.
    public init() {}

    /// What has to be sent to the backend to go from the pickers last sent to new ones.
    enum Change: Equatable {
        /// Nothing differs.
        case none
        /// The set of pickers or their options differ: replace them all.
        case replace
        /// Only selections or enabled states differ: update these pickers.
        case update([CaptureControlPicker])
    }

    /// Compares new pickers with those last sent.
    ///
    /// - Parameters:
    ///   - old: The pickers last sent.
    ///   - new: The pickers the camera's state asks for now.
    /// - Returns: The change to send.
    nonisolated static func change(from old: [CaptureControlPicker], to new: [CaptureControlPicker]) -> Change {
        guard old.count == new.count, zip(old, new).allSatisfy({ $0.hasSameOptions(as: $1) }) else { return .replace }
        let differing = zip(old, new).filter { $0 != $1 }.map(\.1)
        return differing.isEmpty ? .none : .update(differing)
    }
}
