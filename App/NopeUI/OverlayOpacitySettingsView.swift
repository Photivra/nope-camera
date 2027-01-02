import NopeCore
import SwiftUI

/// The words of Overlay Opacity (issue #446).
enum OverlayOpacityText {
    /// An opacity as a percentage in the person's locale, such as "90%".
    ///
    /// - Parameters:
    ///   - opacity: The opacity.
    ///   - locale: The person's.
    /// - Returns: The percentage.
    static func percent(_ opacity: OverlayOpacity, locale: Locale = .current) -> String {
        opacity.fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// The row's value.
    ///
    /// - Parameter opacity: The opacity.
    /// - Returns: The percentage.
    static func value(_ opacity: OverlayOpacity) -> Text {
        Text(verbatim: percent(opacity))
    }

    /// "Opacity", the slider's name.
    static let opacity = LocalizedStringResource(
        "Opacity", bundle: SettingsText.bundle,
        comment: "Heading and name of the slider on the Overlay Opacity page in Settings, and the row under it with the value: how solid the backgrounds over the picture are, from 10% to 100% (issue #446).")

    /// What the slider changes and what it doesn't.
    static let explanation = LocalizedStringResource(
        "How solid the backgrounds of everything over the picture are. Text and symbols stay solid. The quick menu (Q) is always solid.",
        bundle: SettingsText.bundle,
        comment: "Under the slider on the Overlay Opacity page in Settings (issue #446). Q is the camera's quick menu button; keep the letter. Approved by the maintainer, 2026-12-30.")

    /// What VoiceOver calls the sample over the light picture.
    static let lightSample = LocalizedStringResource(
        "Sample over a light picture", bundle: SettingsText.bundle,
        comment: "VoiceOver label of the first of two samples on the Overlay Opacity page in Settings: a control of the camera drawn over a light gray area (issue #446). Approved by the maintainer, 2026-12-31.")

    /// What VoiceOver calls the sample over the dark picture.
    static let darkSample = LocalizedStringResource(
        "Sample over a dark picture", bundle: SettingsText.bundle,
        comment: "VoiceOver label of the second of two samples on the Overlay Opacity page in Settings: a control of the camera drawn over a nearly black area (issue #446). Approved by the maintainer, 2026-12-31.")

    /// Why the slider changes nothing now.
    static let solidNow = LocalizedStringResource(
        "The backgrounds are solid now. Night Mode, Reduce Transparency and Increase Contrast keep them solid.",
        bundle: SettingsText.bundle,
        comment: "On the Overlay Opacity page in Settings, only while one of the three is on: the slider's value is kept but changes nothing then (issue #446). Night Mode is the app's switch; use its translation. Reduce Transparency and Increase Contrast are iOS accessibility settings: use the names iOS shows in this language.")

    /// "Use the Default (90%)".
    ///
    /// - Parameter opacity: The app's first value.
    /// - Returns: The button's title.
    static func useDefault(_ opacity: OverlayOpacity) -> Text {
        Text(
            "Use the Default (\(percent(opacity)))", bundle: .module,
            comment: "Button on the Overlay Opacity page in Settings, shown once the slider was moved: sets the app's own value again. The value is a percentage, such as 90%.")
    }
}

/// The Overlay Opacity page of Settings (issue #446): a sample of a control over a light and a
/// dark picture, one slider from 10% to 100%, and the way back to the default once it was moved.
///
/// The value applies to everything over the live picture except Q's panel, the notice banner and
/// the pause messages (``NopeMaterial``). It says so while Night Mode, Reduce Transparency or
/// Increase Contrast keeps the backgrounds solid. By the maintainer's decision of 2026-12-30 it
/// shows no note for a value under the one a theme's text needs.
struct OverlayOpacitySettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// How far one step of the slider goes, in percent. This app's choice: fine enough to see each
    /// step, and 18 swipes from end to end with VoiceOver.
    static let step = 5

    /// Whether Reduce Transparency is on.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Creates the page.
    ///
    /// - Parameter settings: The settings to show and change.
    init(settings: NopeSettings) {
        self.settings = settings
    }

    /// Whether the backgrounds are solid now, whatever the slider says.
    private var isSolidNow: Bool {
        NopeMaterial.backing.isSolid(
            reduceTransparency: reduceTransparency || NopeMaterial.simulatesReduceTransparency,
            increaseContrast: contrast == .increased, isNightMode: settings.isNightModeOn)
    }

    /// The app's first value, which `FactorySettingsConfig` sets too (a unit test compares the two): this
    /// file is built without it.
    private var defaultOpacity: OverlayOpacity {
        OverlayOpacity(percent: Int((NopeMaterial.defaultOverlayOpacity * 100).rounded()))
    }

    /// The form.
    var body: some View {
        NopeForm {
            Section {
                OverlayOpacitySample()
                    .environment(\.overlayOpacity, settings.overlayOpacity.fraction)
                    .listRowInsets(EdgeInsets())
            }
            Section {
                slider
                SettingsValueLabel(title: Text(OverlayOpacityText.opacity), value: OverlayOpacityText.value(settings.overlayOpacity))
            } header: {
                Text(OverlayOpacityText.opacity)
            }
            // A row rather than a section footer, so it follows Dynamic Type at the largest sizes
            // (see CopiesSettingsView).
            Section {
                Text(OverlayOpacityText.explanation)
                    .font(.footnote)
                if isSolidNow {
                    Text(OverlayOpacityText.solidNow)
                        .font(.footnote)
                }
            }
            if settings.overlayOpacity != defaultOpacity {
                Section {
                    Button {
                        settings.setOverlayOpacity(defaultOpacity)
                    } label: {
                        OverlayOpacityText.useDefault(defaultOpacity)
                    }
                    // Primary text, as Restore Defaults: the tinted text of a form button failed the
                    // contrast audit on the dark grouped background.
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("overlayOpacityDefault")
                }
            }
        }
        .navigationTitle(Text(SettingsText.overlayOpacity))
    }

    /// The slider, with the range's ends beside it.
    private var slider: some View {
        let range = OverlayOpacity.percentRange
        return Slider(
            value: Binding(
                get: { Double(settings.overlayOpacity.percent) },
                set: { settings.setOverlayOpacity(OverlayOpacity(percent: Int($0.rounded()))) }),
            in: Double(range.lowerBound)...Double(range.upperBound), step: Double(Self.step)
        ) {
            Text(OverlayOpacityText.opacity)
        } minimumValueLabel: {
            end(range.lowerBound)
        } maximumValueLabel: {
            end(range.upperBound)
        }
        .accessibilityValue(OverlayOpacityText.value(settings.overlayOpacity))
        .accessibilityIdentifier("overlayOpacitySlider")
    }

    /// An end of the slider's range.
    ///
    /// - Parameter percent: The percentage.
    /// - Returns: The label.
    private func end(_ percent: Int) -> some View {
        OverlayOpacityText.value(OverlayOpacity(percent: percent))
            .font(.footnote)
            .foregroundStyle(CameraStyle.secondaryText)
            .accessibilityHidden(true)
    }
}

/// A control as the camera draws it, over a light and over a dark picture, side by side. Each is
/// one picture for VoiceOver, which says what it shows; the slider says the value.
struct OverlayOpacitySample: View {
    /// The light picture's gray, near white, and the dark one's, near black: the two scenes behind
    /// which a background is hardest to read. This app's choice.
    /// Each comes with what VoiceOver calls its sample.
    static let scenes = [
        (color: NopeColor.sampleLightPicture, label: OverlayOpacityText.lightSample),
        (color: NopeColor.sampleDarkPicture, label: OverlayOpacityText.darkSample),
    ]

    /// Creates the samples. They hold no state.
    init() {}

    /// The two pictures.
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Self.scenes.indices, id: \.self) { index in
                // One picture with one name: the tile's own words are drawing, not text to read.
                control
                    .accessibilityHidden(true)
                    .padding(NopeSpace.s)
                    .frame(maxWidth: .infinity)
                    .background(Self.scenes[index].color)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(Self.scenes[index].label))
                    .accessibilityAddTraits(.isImage)
            }
        }
        // The camera's text doesn't grow without end either, and the sample says nothing the page doesn't.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// The tile's small name.
    private static var name: Text { Text(verbatim: "ISO").font(NopeFont.readoutMode) }

    /// The tile's value.
    private static var value: Text { Text(100, format: .number).font(NopeFont.dialValue) }

    /// "ISO 100" on a tile, as in the manual controls. Drawn as a picture in the room the texts would take:
    /// it shows the camera, and is not text to read on this page.
    private var control: some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xxs) {
            Self.name
            Self.value
        }
        .hidden()
        .overlay {
            Canvas { context, size in
                let name = context.resolve(Self.name.foregroundStyle(NopeColor.label))
                let value = context.resolve(Self.value.foregroundStyle(NopeColor.label))
                let nameSize = name.measure(in: size)
                let baseline = max(name.firstBaseline(in: size), value.firstBaseline(in: size))
                context.draw(name, at: CGPoint(x: 0, y: baseline - name.firstBaseline(in: size)), anchor: .topLeading)
                context.draw(
                    value, at: CGPoint(x: nameSize.width + NopeSpace.xxs, y: baseline - value.firstBaseline(in: size)),
                    anchor: .topLeading)
            }
        }
        .frame(maxWidth: .infinity, minHeight: NopeSize.minTarget)
        .nopeBackground(.tile, in: RoundedRectangle(cornerRadius: NopeRadius.small))
    }
}
