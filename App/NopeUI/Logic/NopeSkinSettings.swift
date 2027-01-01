import NopeCore

// Camera Body Look's two switches (issue #449), stored as settings of the app's own beside the
// package's (docs/STORED-DATA.md). What is stored is the skin's name, not a switch's state, so
// another skin needs no change of what is stored.

extension AppSetting where Value == NopeSkinIdentifier {
    /// The chosen skin. The flat screen until the person chooses another.
    static var skin: Self { Self(name: "skin", defaultValue: .flat, scope: .withSettings) }
}

extension AppSetting where Value == Bool {
    /// Whether a skin that has the app's name in its plate shows it, where there is room.
    static var showsSkinMark: Self { Self(name: "skinMark", defaultValue: true, scope: .withSettings) }
}

extension NopeSettings {
    /// Whether Camera Body Look is on: a skin other than the flat screen is chosen, and this version
    /// knows it. Night Mode and Increase Contrast draw the flat screen while it stays on.
    var usesCameraBodyLook: Bool {
        NopeSkin.named(value(of: .skin)).materials != nil
    }

    /// Turns Camera Body Look on or off, and saves the change.
    ///
    /// - Parameter isOn: Whether the camera screen is drawn as a camera's body.
    func setUsesCameraBodyLook(_ isOn: Bool) {
        setValue(isOn ? .cameraBody : .flat, of: .skin)
    }
}

extension SettingsPresets {
    /// Says that a preset saved before the skins leaves Camera Body Look and Show Logo as they are, as
    /// one saved before the themes leaves the theme. The app calls it once, right after it creates
    /// its presets.
    public func olderPresetsKeepTheSkin() {
        olderPresetsKeep(.skin)
        olderPresetsKeep(.showsSkinMark)
    }
}
