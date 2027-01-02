import NopeCore
import Testing

@testable import NopeUI

/// Settings the app offers no more leave nothing behind.
@MainActor
struct RemovedSettingsTests {
    @Test func aStoredSmoothPhotoFocusIsUndoneAndTheVideoSettingStays() {
        let store = MemoryDefaults(name: "RemovedSettingsTests")
        store.removePersistentDomain(forName: "RemovedSettingsTests")
        let settings = NopeSettings(defaults: store)
        settings.changeVideo { $0.smoothsFocus = true }
        RemovedSettings.reset(in: settings)
        #expect(!settings.smoothsPhotoFocus)
        settings.setSmoothsPhotoFocus(true)
        RemovedSettings.reset(in: settings)
        #expect(!settings.smoothsPhotoFocus)
        #expect(!NopeSettings(defaults: store).smoothsPhotoFocus, "stored")
        #expect(settings.video.smoothsFocus)
    }
}
