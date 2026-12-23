import AppIntents

/// On or off: the choice of ``SetLightIntent`` and ``NightModeSwitchIntent`` (issue #195). An
/// enumeration rather than a switch, so a Siri phrase can name it ("Turn \(on) the light"), as
/// App Shortcuts phrases can name only an entity or an enumeration's case.
enum SwitchState: String, AppEnum {
    /// On.
    case on
    /// Off.
    case off

    /// The type's name in the Shortcuts app.
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("On or Off", comment: "The choice of nope.'s light and night mode actions: on or off."))

    /// Each choice's name, also said to Siri in "Turn on the light in nope.".
    static let caseDisplayRepresentations: [SwitchState: DisplayRepresentation] = [
        .on: DisplayRepresentation(
            title: LocalizedStringResource(
                "Switch state: On", defaultValue: "On",
                comment: "A choice of nope.'s light and night mode actions, also said to Siri, as in \"Turn on the light\". Use the word people say to Siri in this language.")),
        .off: DisplayRepresentation(
            title: LocalizedStringResource(
                "Switch state: Off", defaultValue: "Off",
                comment: "A choice of nope.'s light and night mode actions, also said to Siri, as in \"Turn off the light\". Use the word people say to Siri in this language.")),
    ]

    /// Whether the choice is on.
    var isOn: Bool { self == .on }
}
