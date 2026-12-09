import NopeCore
import SwiftUI

extension QuickControls {
    /// Light Meter (issue #245; docs/design/release-1.1-final.md, section 22; decisions 133 and
    /// 134): a button tile after Night Mode and before Compare, with the tiles that open their own
    /// screens. A tap closes Q and opens the Light Meter as a sheet over the camera
    /// (``LightMeterTileSheet``), the same page Manual Tools pushes. It shows its symbol and name
    /// and no value, as Appearance shows none: a live number in Q would be a new readout that
    /// always changes. It is never on.
    ///
    /// Shown with Manual Controls on or off (decision 133), on a camera that reports exposure
    /// readings (``ManualControlsModel/isSupported``); left out where the camera screen gives no
    /// way to present the page (``CameraControlContext/showsLightMeter``).
    ///
    /// - Parameter context: The model and settings.
    static func lightMeter(_ context: CameraControlContext) -> QuickControlItem? {
        guard let isShown = context.showsLightMeter, context.model.manual.isSupported else { return nil }
        var item = QuickControlItem(
            id: "lightMeter", title: LightMeterText.title, systemImage: LightMeterTileText.systemImage,
            kind: .button { isShown.wrappedValue = true })
        item.showsValueInTile = false
        item.hint = LightMeterTileText.hint
        return item
    }
}

/// The Light Meter tile's own words and symbol (design 22).
enum LightMeterTileText {
    /// A gauge with a needle, not a metering-pattern symbol, which would be read as the Metering
    /// setting. In the system's symbol set since 2023 (CoreGlyphs `name_availability.plist`).
    static let systemImage = "gauge.with.needle"

    /// VoiceOver's hint: "Opens the Light Meter." (string 511).
    static var hint: Text {
        Text("Opens the Light Meter.", bundle: .module, comment: "VoiceOver hint of the Light Meter tile in the Quick Menu: a tap closes the menu and opens the Light Meter page.")
    }
}

/// The Light Meter as a sheet of its own, opened from Q's tile (design 22): the page in a
/// navigation stack with its own top bar, the title, "?" and Done (design 19, decision 128).
/// Done, a swipe down and Escape close it, back to the camera with Q closed, as Appearance does.
struct LightMeterTileSheet: View {
    /// The camera model.
    let model: CameraModel

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Creates the sheet.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The page in a navigation stack, with Done.
    var body: some View {
        NavigationStack {
            LightMeterSheet(model: model)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        DoneButton { dismiss() }
                            .keyboardShortcut(.cancelAction)
                            .accessibilityIdentifier("lightMeter.done")
                    }
                }
        }
    }
}
