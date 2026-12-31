import NopeCore
import SwiftUI

/// The words of the group "When controls are hidden", on All Photo Settings and on the Video page
/// (issue #447). The switches' names are in `SettingsText`.
enum CleanViewToolsText {
    /// The heading over the two switches.
    static let heading = LocalizedStringResource(
        "When controls are hidden", bundle: SettingsText.bundle,
        comment: "Heading in Settings, on All Photo Settings and on the Video page, over two switches: which tools stay on the camera while Hide Controls (clean view) hides the controls (issue #447).")

    /// What the switches keep in Photo.
    static let photoNote = Text(
        "Scopes and readout: histogram, waveform, vectorscope, Live Camera Readout. Guides and exposure aids: grid, level, frame guides, focus peaking, zebras and false color. Each stays only while it is turned on. With a switch off, they hide together with the controls in Photo.",
        bundle: .module,
        comment: "Note under Keep Scopes and Readout and Keep Guides and Exposure Aids on All Photo Settings (issue #447): what each of the two switches keeps on the camera while the controls are hidden. Live Camera Readout and Photo are names in the app; use their translations.")

    /// What the switches keep in Video.
    static let videoNote = Text(
        "Scopes and readout: histogram, waveform, vectorscope, Live Camera Readout, the sound meter and the format and time left line. Guides and exposure aids: grid, level, frame guides, focus peaking, zebras and false color. Each stays only while it is turned on. With a switch off, they hide together with the controls in Video.",
        bundle: .module,
        comment: "Note under Keep Scopes and Readout and Keep Guides and Exposure Aids on the Video page in Settings (issue #447): what each of the two switches keeps on the camera while the controls are hidden. The format and time left line says what is recorded and how much time the free space holds. Live Camera Readout and Video are names in the app; use their translations.")
}

/// One switch of the group "When controls are hidden" (``CleanViewToolRow``). Off by default.
struct CleanViewToolToggle: View {
    /// The row.
    let id: SettingsID

    /// The settings.
    let settings: NopeSettings

    /// Creates the switch.
    ///
    /// - Parameters:
    ///   - id: One of the four rows; another draws nothing.
    ///   - settings: The settings.
    init(_ id: SettingsID, settings: NopeSettings) {
        self.id = id
        self.settings = settings
    }

    /// The switch, named by its row.
    var body: some View {
        if let row = CleanViewToolRow(id) {
            Toggle(
                isOn: Binding(
                    get: { row.isOn(in: settings.cleanViewTools) },
                    set: { settings.setCleanViewTools(row.setting(settings.cleanViewTools, to: $0)) })
            ) {
                Text(SettingsText.title(of: id))
                    .nopeRowLabel()
            }
            .settingsRow(id)
        }
    }
}
