import NopeCore
import SwiftUI

/// The photo size of each lens that offers more than one (issue #57): a choice row per lens that
/// pushes the sizes the lens reports, largest first (issues #220 and #241), and a plain
/// explanation.
///
/// Advanced option: Settings shows its row only when a lens offers a choice
/// (`Lens.photoSizeChoices`), which is a lens without Bayer RAW; a Bayer RAW lens always takes
/// the sensor's binned RAW. The default is the smallest size, as before this option existed.
/// The rules are in `Lens` and `NopeSettings`; this view only shows them.
///
/// While the camera takes a series (`CameraModel.photoSizeChangeBlocker`, item 51 of the 1.1.0
/// release bugs), every size row is dimmed and the page says why (``PhotoSizeBusyState``): a new
/// size restarts the camera, which would fail the photos the series has left. A size page open
/// when a series starts closes back to this page, which shows the reason.
struct PhotoSizeSettingsView: View {
    /// The settings to show and change.
    let settings: NopeSettings

    /// The lenses that offer a choice, in the order the camera lists them.
    let lenses: [Lens]

    /// The camera, whose series dims the sizes, or `nil` (nothing is dimmed).
    let camera: CameraModel?

    /// The lens whose sizes are shown, or `nil`.
    @State private var openLensID: Lens.ID?

    /// Creates the screen.
    ///
    /// - Parameters:
    ///   - settings: The settings to show and change.
    ///   - lenses: The device's lenses; only those with a choice are shown.
    ///   - camera: The camera, or `nil`.
    init(settings: NopeSettings, lenses: [Lens], camera: CameraModel?) {
        self.settings = settings
        self.lenses = Self.lensesWithChoices(lenses)
        self.camera = camera
    }

    /// Whether the sizes can be changed now.
    private var busy: PhotoSizeBusyState {
        PhotoSizeBusyState(blocker: camera?.photoSizeChangeBlocker)
    }

    /// The form: the reason while the sizes are dimmed, one picker per lens, then the
    /// explanation.
    var body: some View {
        let busy = busy
        NopeForm {
            if let reason = busy.reason {
                // A row rather than a section header, so it follows Dynamic Type (see below).
                Section {
                    reason
                        .font(.footnote)
                        .accessibilityIdentifier("settings.photoSize.busy")
                }
            }
            ForEach(lenses) { lens in
                Section {
                    // A page, as Paired with RAW: a menu's value was reported clipped at large
                    // text sizes.
                    SettingsChoiceRow(
                        title: Text(verbatim: LensName.string(for: lens)), selection: size(of: lens),
                        choices: [Self.displayOrder(of: lens)],
                        page: .pushedByForm(isPresented: isOpen(lens)), name: Self.title(of:)
                    )
                    .disabled(busy.isDisabled)
                    .accessibilityHint(busy.reason ?? Text(verbatim: ""))
                    .accessibilityIdentifier("settings.photoSize.\(lens.id)")
                }
            }
            // A row rather than a section footer, which the accessibility audit reported as not
            // following Dynamic Type (see CopiesSettingsView).
            Section {
                Text(
                    "These lenses have no RAW, so each photo is the phone's processed file. A larger size has more pixels and bigger files. The smallest size is the default.",
                    bundle: .module,
                    comment: "Explains the Photo Size screen. RAW is a file format name. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-31.")
                    .font(.footnote)
            }
        }
        .navigationTitle(Self.rowTitle)
        .navigationDestination(item: $openLensID) { id in
            if let lens = lenses.first(where: { $0.id == id }) {
                SettingsChoicePage(
                    title: Text(verbatim: LensName.string(for: lens)), selection: size(of: lens),
                    choices: [Self.displayOrder(of: lens)], name: Self.title(of:), notes: [])
                .nightBarBack()
                // A size page can be open when a series starts (from Siri, Shortcuts, the watch
                // or a hardware button): it closes to the Photo Size page, which says why the
                // sizes are dimmed. On the page itself, the view that is on screen.
                .modifier(ClosesWhenASeriesStarts(camera: camera, openLensID: $openLensID))
            }
        }
    }

    /// A lens's size in use: its choice, or its default, the first of `Lens.photoSizeChoices`
    /// (smallest first). The default is read there, never from the order shown.
    ///
    /// - Parameter lens: The lens.
    private func size(of lens: Lens) -> Binding<PhotoDimensions> {
        Binding(
            get: { settings.photoSize(for: lens) ?? lens.photoSizeChoices[0] },
            set: { size in
                // The rows are disabled then; this guards a choice made as the series began.
                guard !busy.isDisabled else { return }
                settings.setPhotoSize(size, for: lens)
            })
    }

    /// Whether a lens's sizes are shown.
    ///
    /// - Parameter lens: The lens.
    private func isOpen(_ lens: Lens) -> Binding<Bool> {
        Binding(get: { openLensID == lens.id }, set: { openLensID = $0 ? lens.id : nil })
    }

    /// A lens's sizes in the order the page shows them: largest first (issue #241). Only the
    /// order shown changes: `Lens.photoSizeChoices` stays smallest first, because this view and
    /// the shortcut read its first item as the default, and the default stays the smallest size.
    ///
    /// - Parameter lens: The lens.
    /// - Returns: Its sizes, the most pixels first.
    static func displayOrder(of lens: Lens) -> [PhotoDimensions] {
        lens.photoSizeChoices.sorted { $0.pixelCount > $1.pixelCount }
    }

    /// The row and screen title, "Photo Size".
    static var rowTitle: Text {
        Text(SettingsText.photoSize)
    }

    /// The lenses that offer a choice of photo size.
    ///
    /// - Parameter lenses: The device's lenses.
    /// - Returns: Those with `Lens.photoSizeChoices`.
    static func lensesWithChoices(_ lenses: [Lens]) -> [Lens] {
        lenses.filter { !$0.photoSizeChoices.isEmpty }
    }

    /// The Settings row's value: "Default" while every lens takes photos at its default size,
    /// "Custom" otherwise. Settings shows the row only when a lens offers a choice.
    ///
    /// - Parameters:
    ///   - settings: The settings.
    ///   - lenses: The device's lenses.
    /// - Returns: The value text.
    static func summary(settings: NopeSettings, lenses: [Lens]) -> Text {
        if lensesWithChoices(lenses).allSatisfy({ settings.photoSize(for: $0) == $0.defaultPhotoSize }) {
            Text(String(localized: "Photo size: Default", defaultValue: "Default", bundle: .module, comment: "Settings row value: every lens takes photos at its default size."))
        } else {
            Text(String(localized: "Photo size: Custom", defaultValue: "Custom", bundle: .module, comment: "Settings row value: at least one lens takes photos at a size other than its default."))
        }
    }

    /// A size's name: its megapixels and its width and height in pixels.
    ///
    /// - Parameter size: The size.
    /// - Returns: For example "12 MP (4032 × 3024)".
    static func title(of size: PhotoDimensions) -> Text {
        // Rounded down, as cameras name their sensors: 8064 × 6048 is 48.8 million pixels, "48 MP".
        let megapixels = max(1, Int(Double(size.pixelCount) / 1_000_000))
        return Text(
            "\(megapixels) MP (\(size.width) × \(size.height))", bundle: .module,
            comment: "A photo size choice: megapixels (MP), then the width and height in pixels, such as 12 MP (4032 × 3024).")
    }
}

/// Closes a lens's size page when a series starts (``PhotoSizeBusyState``).
private struct ClosesWhenASeriesStarts: ViewModifier {
    /// The camera, or `nil` (nothing closes).
    let camera: CameraModel?

    /// The lens whose sizes are shown; set to `nil` to close the page.
    @Binding var openLensID: Lens.ID?

    /// The page, watching the camera.
    func body(content: Content) -> some View {
        let isDisabled = PhotoSizeBusyState(blocker: camera?.photoSizeChangeBlocker).isDisabled
        content.onChange(of: isDisabled, initial: true) { _, isDisabled in
            if isDisabled { openLensID = nil }
        }
    }
}

/// Whether Settings › Photo Size can change a size now (item 51 of the 1.1.0 release bugs).
///
/// During a countdown, burst, interval series, astro run or focus bracket
/// (`PhotoSizeChangeBlocker.runningSeries`) every size row is disabled and the page shows the
/// reason, which is also the rows' VoiceOver hint. While one photo is taken or saved
/// (`PhotoSizeChangeBlocker.takingPhoto`) nothing is dimmed, so a normal photo doesn't make the
/// rows blink: a size chosen then is applied once the photo is saved (`CameraModel.setPhotoSizes`).
struct PhotoSizeBusyState: Equatable {
    /// Why the size can't be changed (`CameraModel.photoSizeChangeBlocker`), or `nil`.
    let blocker: PhotoSizeChangeBlocker?

    /// Creates the state.
    ///
    /// - Parameter blocker: Why the size can't be changed, or `nil` when it can.
    init(blocker: PhotoSizeChangeBlocker?) {
        self.blocker = blocker
    }

    /// Whether the size rows are disabled.
    var isDisabled: Bool {
        blocker == .runningSeries
    }

    /// The reason shown above the dimmed rows and read as their hint, or `nil` when they are
    /// enabled.
    var reason: Text? {
        isDisabled ? Self.seriesReason : nil
    }

    /// "The camera is taking photos. You can change the photo size when it's done."
    static var seriesReason: Text {
        Text(
            "The camera is taking photos. You can change the photo size when it's done.", bundle: .module,
            comment: "Shown at the top of Settings › Photo Size, and VoiceOver hint of its dimmed rows, while a self-timer countdown, burst, interval series, Astro run or focus bracket is in progress: a new size would restart the camera, so it can't be changed until the series ends.")
    }
}
