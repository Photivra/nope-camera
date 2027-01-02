import NopeCore
import SwiftUI

/// The settings: what each photo holds, and Reset to Factory Defaults. Every change goes through
/// `NopeSettings`' setters and `SettingsPresets`, which apply the rules and save it.
struct SettingsView: View {
    /// The person's settings.
    let settings: NopeSettings
    /// The camera, which Factory Defaults sets up too.
    let model: CameraModel
    /// Location for photos, which asks for access when Location is turned on.
    let location: LocationTagging
    /// The presets, for Factory Defaults.
    @State private var presets: SettingsPresets
    /// Whether the reset is being confirmed.
    @State private var isConfirmingReset = false

    /// Creates the screen.
    init(settings: NopeSettings, model: CameraModel, location: LocationTagging) {
        self.settings = settings
        self.model = model
        self.location = location
        _presets = State(initialValue: SettingsPresets(settings: settings))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Remove All Optional Details", isOn: Binding(
                        get: { settings.metadata.removesAllOptionalDetails },
                        set: { settings.setRemovesAllOptionalDetails($0) }))
                    Toggle("Location", isOn: Binding(
                        get: { settings.metadata.isOn(.location) },
                        set: { isOn in
                            if isOn {
                                Task { await location.turnOn(in: settings) }
                            } else {
                                settings.setMetadataItem(.location, isIncluded: false)
                            }
                        }))
                    Toggle("Sign Each Photo", isOn: Binding(
                        get: { settings.signsPhotos }, set: { settings.setSignsPhotos($0) }))
                } footer: {
                    if location.access == .denied || location.access == .restricted {
                        Text("Location access is off for Example Camera. You can allow it in the Settings app.")
                    }
                }
                Section {
                    // The LUT the example comes with, chosen like any LUT: by its identifier.
                    Toggle("Warm Look", isOn: Binding(
                        get: { settings.save.chosenPictureStyle == ExampleConfiguration.warmLookID },
                        set: { settings.setChosenPictureStyle($0 ? ExampleConfiguration.warmLookID : nil) }))
                } footer: {
                    Text("Processing: gives the HEIF copy warmer colors. A RAW file is never changed.")
                }
                Section {
                    Button("Reset to Factory Defaults", role: .destructive) { isConfirmingReset = true }
                        .confirmationDialog("Reset to Factory Defaults", isPresented: $isConfirmingReset) {
                            Button("Reset", role: .destructive) {
                                Task { await presets.apply(.factoryDefaults, camera: model, location: location) }
                            }
                        }
                }
            }
            .navigationTitle("Settings")
            .task { await location.refreshAccess() }
        }
    }
}
