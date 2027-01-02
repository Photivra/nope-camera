import NopeCore
import SwiftUI

/// The format status at the leading end of the status line (docs/design/BUILD-SPEC.md, 3.2): what
/// the next photo will be. A teal seal and the formats it is saved in ("RAW + HEIF") for a
/// single-frame RAW; for a lens without Bayer RAW, the "Processed" marker, an amber triangle and
/// the word, shown before the photo is taken (issue #80). Tapping it opens the explanation, the
/// lens's processing note and the formats (``FormatDetailsSheet``).
///
/// While photos are saved to an external drive, a drive symbol and "Drive" follow the format, as on
/// the video format line; the symbol is filled while a photo is being saved (issue #251). Photos
/// that go to Photos have no mark.
///
/// The person can hide the marker in Settings (`NopeSettings/showsProcessedMarker`). The status
/// then names the file the lens saves ("HEIF") with no symbol, and never the teal seal; VoiceOver
/// still says the photo is processed, and so do the photo's details.
///
/// In the status line it is a symbol and words with no fill. On the picture (the column layout,
/// and an iPhone held sideways, the `isStatusOnPicture` environment value) it keeps a capsule of
/// ``NopeMaterial/backing``, so it stays readable over any scene.
///
/// The wording is an honesty claim, so it lives in `Honesty.xcstrings` (AGENTS.md, "Honesty
/// wording is kept apart"). Teal marks only the fact the camera reported (the lens gives Bayer
/// RAW); the fallback uses a warning symbol and a word, never color alone. Format names are
/// Latin abbreviations, so they stay left to right in right-to-left layouts.
struct FormatChip: View {
    /// What the format status shows.
    enum Presentation: Equatable {
        /// The teal seal and the saved formats: the lens gives Bayer RAW.
        case raw
        /// The amber triangle and "Processed": the lens can't save RAW.
        case processedMarker
        /// The processed file's name with no symbol: the lens can't save RAW, and the person
        /// turned the marker off.
        case processedName

        /// The accessibility identifier of the format status in this presentation, for UI
        /// tests: "FormatStatus.raw", "FormatStatus.processedMarker" or
        /// "FormatStatus.processedName".
        var identifier: String {
            switch self {
            case .raw: "FormatStatus.raw"
            case .processedMarker: "FormatStatus.processedMarker"
            case .processedName: "FormatStatus.processedName"
            }
        }
    }

    /// The format of the next photo.
    let format: CaptureFormat

    /// The formats each photo is saved in, in display order. Used for a single-frame RAW; a lens
    /// without RAW saves only its processed file.
    let savedFormats: [PhotoFormat]

    /// Whether the "Processed" marker shows on a lens without RAW.
    let showsProcessedMarker: Bool

    /// The chosen picture style's name, or `nil` for None (issue #362, PS4: the camera names the
    /// style in use).
    let styleName: String?

    /// The external drive the next photo is saved to, or `nil` for Photos (issue #251).
    let drive: ExternalDrive?

    /// Whether a photo is being saved now, which fills the drive's symbol.
    let isSaving: Bool

    /// Opens the explanation and the formats.
    let action: () -> Void

    /// Whether the status is drawn over the picture, where it gets a backing.
    @Environment(\.isStatusOnPicture) private var isOnPicture

    /// The text size: at accessibility sizes the drive is its symbol alone, for the room.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the format status.
    ///
    /// - Parameters:
    ///   - format: The format of the next photo.
    ///   - savedFormats: The formats each photo is saved in, in display order.
    ///   - showsProcessedMarker: Whether the "Processed" marker shows on a lens without RAW
    ///     (`NopeSettings/showsProcessedMarker`).
    ///   - styleName: The chosen picture style's name, or `nil`.
    ///   - drive: The external drive the next photo is saved to, or `nil` for Photos.
    ///   - isSaving: Whether a photo is being saved now.
    ///   - action: Opens the explanation and the formats.
    init(
        format: CaptureFormat, savedFormats: [PhotoFormat], showsProcessedMarker: Bool = true, styleName: String? = nil,
        drive: ExternalDrive? = nil, isSaving: Bool = false, action: @escaping () -> Void
    ) {
        self.format = format
        self.savedFormats = savedFormats
        self.showsProcessedMarker = showsProcessedMarker
        self.styleName = styleName
        self.drive = drive
        self.isSaving = isSaving
        self.action = action
    }

    /// The style name the status shows: the applied style's, on a lens with RAW. A lens without
    /// RAW gets no style (PS2) and shows none. Which formats a style applies to is the camera's to
    /// say (`CameraModel.savesStyleInRAW`): with RAW alone the name is given only when the RAW
    /// file holds the style.
    ///
    /// - Parameters:
    ///   - styleName: The applied style's name, or `nil`.
    ///   - format: The format of the next photo.
    /// - Returns: The name, or `nil`.
    static func shownStyleName(_ styleName: String?, format: CaptureFormat) -> String? {
        format.isBayerRAW ? styleName : nil
    }

    /// Whether the status tries its line with the word "Drive", leaving first the style's name and then
    /// the word out where the line is too short. Without a drive there is no word. At accessibility text
    /// sizes the drive is its symbol alone, for the room, and the style's name is always shown: it stands
    /// under the format there and takes no room from the line.
    ///
    /// - Parameters:
    ///   - hasDrive: Whether photos are saved to an external drive.
    ///   - isAccessibilitySize: Whether the text size is an accessibility size.
    /// - Returns: `true` for a drive at a text size below the accessibility sizes.
    static func fitsDriveWord(hasDrive: Bool, isAccessibilitySize: Bool) -> Bool {
        hasDrive && !isAccessibilitySize
    }

    /// The style name this status shows, or `nil`.
    private var shownStyleName: String? {
        Self.shownStyleName(styleName, format: format)
    }

    /// Whether the format status is shown. With the controls shown it always is. In clean view
    /// only the "Processed" marker stays, so a processed photo is never taken unannounced
    /// (BUILD-SPEC.md, 3.1); a RAW lens's status, or a hidden marker's file name, goes with the
    /// controls.
    ///
    /// - Parameters:
    ///   - format: The format of the next photo.
    ///   - showsControls: Whether the camera's controls are shown (not clean view).
    ///   - showsProcessedMarker: Whether the "Processed" marker is on in Settings.
    /// - Returns: Whether to show it.
    static func isShown(for format: CaptureFormat, showsControls: Bool, showsProcessedMarker: Bool) -> Bool {
        showsControls || presentation(for: format, showsProcessedMarker: showsProcessedMarker) == .processedMarker
    }

    /// What the format status shows for a format.
    ///
    /// - Parameters:
    ///   - format: The format of the next photo.
    ///   - showsProcessedMarker: Whether the "Processed" marker is on in Settings.
    /// - Returns: The seal and formats, the marker, or the processed file's name.
    static func presentation(for format: CaptureFormat, showsProcessedMarker: Bool) -> Presentation {
        if format.isBayerRAW { return .raw }
        return showsProcessedMarker ? .processedMarker : .processedName
    }

    /// What the format status shows.
    private var presentation: Presentation {
        Self.presentation(for: format, showsProcessedMarker: showsProcessedMarker)
    }

    /// The format status.
    var body: some View {
        Button(action: action) {
            if Self.fitsDriveWord(hasDrive: drive != nil, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize) {
                // Where the line is short, the style's name goes first, then the word "Drive", before
                // the format's name wraps and moves the picture down.
                RoundingAllowance {
                    ViewThatFits(in: .horizontal) {
                        line(showsDriveWord: true, showsStyleName: true)
                        line(showsDriveWord: true, showsStyleName: false)
                        line(showsDriveWord: false, showsStyleName: false)
                    }
                }
            } else {
                // At accessibility sizes the style's name stands on a line of its own under the format
                // (``StatusLineWithLUT``), so it takes no room from the line and is shown with a drive too.
                line(showsDriveWord: false, showsStyleName: true)
            }
        }
        .buttonStyle(FormatStatusStyle(isOnPicture: isOnPicture, isWarning: presentation == .processedMarker))
        // For tests: what the status shows, which its label and value don't say.
        .accessibilityIdentifier(presentation.identifier)
        .accessibilityLabel(Self.accessibilityName)
        .accessibilityValue(
            Text(
                verbatim: Self.spokenValue(for: format, savedFormats: savedFormats)
                    + (drive.map { ", " + Self.spokenDrive($0) } ?? "")
                    + (shownStyleName.map { ", " + PictureStyleText.announcement(name: $0) } ?? "")))
        .accessibilityInputLabels([Self.accessibilityName, title])
        .accessibilityShowsLargeContentViewer()
    }

    /// The status's symbol and words in one line. VoiceOver says every part, shown or not.
    ///
    /// - Parameters:
    ///   - showsDriveWord: Whether "Drive" stands beside the drive's symbol.
    ///   - showsStyleName: Whether the style's name is shown, while a style is in use.
    private func line(showsDriveWord: Bool, showsStyleName: Bool) -> some View {
        StatusLineWithLUT(lutName: showsStyleName ? shownStyleName : nil) {
            symbol
            title
            driveMark(showsWord: showsDriveWord)
        }
    }

    /// The drive's symbol and "Drive", or nothing while photos go to Photos. The word is never cut.
    ///
    /// - Parameter showsWord: Whether the word is shown.
    @ViewBuilder private func driveMark(showsWord: Bool) -> some View {
        if let drive {
            let place = RecordingPlace.drive(drive)
            if let symbol = ExternalDriveText.symbol(for: place, isRecording: isSaving) {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
            }
            if showsWord, let word = ExternalDriveText.indicator(for: place, isRecording: false) {
                Text(verbatim: word)
                    .fixedSize()
            }
        }
    }

    /// The drive in the format status's VoiceOver value: "Drive, T7".
    ///
    /// - Parameter drive: The drive.
    /// - Returns: "Drive" and its name.
    static func spokenDrive(_ drive: ExternalDrive) -> String {
        [ExternalDriveText.indicator(for: .drive(drive), isRecording: false), ExternalDriveText.name(of: drive)]
            .compactMap { $0 }.joined(separator: ", ")
    }

    /// The seal, the triangle, or nothing for a hidden marker.
    @ViewBuilder private var symbol: some View {
        switch presentation {
        case .raw:
            Image(systemName: "checkmark.seal.fill")
                .foregroundStyle(CameraStyle.fact)
                .accessibilityHidden(true)
        case .processedMarker:
            // The status chip's warning mark (issue #221, form 1), hidden from VoiceOver: the
            // value says "Processed".
            NoticeMark(.warning)
        case .processedName:
            EmptyView()
        }
    }

    /// "RAW + HEIF", "Processed", or the processed file's name ("HEIF").
    private var title: Text {
        switch presentation {
        case .raw:
            // Left-to-right marks keep "RAW + HEIF" in reading order in right-to-left layouts.
            Text(verbatim: "\u{200E}" + Self.names(of: savedFormats) + "\u{200E}")
        case .processedMarker:
            Text(
                "Processed", tableName: "Honesty", bundle: .module,
                comment: "Format status on the camera, with an amber triangle, before a photo on a lens that can't save RAW: the phone processes that lens's photos. The same word starts \"Processed: no RAW on this lens\"; use the same translation. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
        case .processedName:
            Text(verbatim: Self.names(of: Self.files(for: format, savedFormats: savedFormats)))
        }
    }

    /// "Photo Format", the name VoiceOver and Voice Control use.
    static var accessibilityName: Text {
        Text("Photo Format", tableName: "Honesty", bundle: .module, comment: "VoiceOver and Voice Control name of the chip at the top of the camera that says what the next photo will be. Tapping it explains the format and lists the formats. Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// The files a photo with this format is saved as: the selected formats for a single-frame
    /// RAW, or the lens's one processed file (`PhotoSaver` saves only that file for a lens
    /// without RAW). A format an app adds to the package (`AddedPhotoFormat`), which Photivra Nope
    /// Camera has none of, is saved as the selected formats when its file is a DNG and otherwise
    /// as its one file.
    ///
    /// - Parameters:
    ///   - format: The format of the next photo.
    ///   - savedFormats: The selected formats, in display order.
    /// - Returns: The formats, in display order.
    static func files(for format: CaptureFormat, savedFormats: [PhotoFormat]) -> [PhotoFormat] {
        switch format {
        case .bayerRAW: savedFormats
        case .processedFallback(.heif): [.heif]
        case .processedFallback(.jpeg): [.jpeg]
        case .added(let added): added.container == .raw ? savedFormats : [added.container]
        }
    }

    /// The format status's VoiceOver value: the format name, then the files, such as
    /// "single-frame RAW with a HEIF copy, RAW + HEIF", or "Processed: no RAW on this lens, HEIF"
    /// for a lens without RAW, whether the marker shows or not (docs/design/ACCESSIBILITY.md,
    /// "VoiceOver order").
    ///
    /// - Parameters:
    ///   - format: The format of the next photo.
    ///   - savedFormats: The selected formats, in display order.
    /// - Returns: The value.
    static func spokenValue(for format: CaptureFormat, savedFormats: [PhotoFormat]) -> String {
        let files = names(of: files(for: format, savedFormats: savedFormats))
        // Honesty: an added format is neither single-frame RAW nor the lens's processed fallback,
        // so only its files are named.
        guard format.addedFormat == nil else { return files }
        guard !format.isBayerRAW else { return "\(spokenName(for: format, savedFormats: savedFormats)), \(files)" }
        let processed = String(
            localized: "Processed marker: spoken value", defaultValue: "Processed: no RAW on this lens", table: "Honesty",
            bundle: .module,
            comment: "VoiceOver value of the Processed marker on the camera, read before the format, for example \"Processed: no RAW on this lens, HEIF\". RAW is a file format name. Not the title-case chip text \"Processed: No RAW on This Lens\", which has its own key. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release.")
        return "\(processed), \(files)"
    }

    /// Whether the format sheet's explanation says the photo is saved as RAW: only while RAW is
    /// among the chosen formats (issue #197, decision 65). With RAW off, a lens that gives Bayer
    /// RAW saves only the copies developed from its frame.
    ///
    /// - Parameter formats: The chosen formats.
    /// - Returns: `true` if RAW is among them.
    static func savesRAW(_ formats: Set<PhotoFormat>) -> Bool {
        formats.contains(.raw)
    }

    /// The formats' short names joined with plus signs, such as "RAW + HEIF". The names are the
    /// same in every language and aren't translated.
    ///
    /// - Parameter formats: The formats, in display order.
    /// - Returns: The joined names.
    static func names(of formats: [PhotoFormat]) -> String {
        formats.map { format in
            switch format {
            case .raw: "RAW"
            case .heif: "HEIF"
            case .jpeg: "JPEG"
            }
        }
        .joined(separator: " + ")
    }

    /// The next photo's format name, as a sentence fragment that names the files the person
    /// gets and how they are made (item 53 of the 1.1.0 release checks, owner decision of
    /// 2026-12-11): for a lens that gives Bayer RAW, "single-frame RAW", "single-frame RAW with
    /// a HEIF copy", "single-frame RAW with HEIF and JPEG copies", or with RAW off "HEIF from one
    /// RAW frame" or "HEIF and JPEG from one RAW frame"; for a lens without RAW, "HEIF with some
    /// device processing". Spoken in the viewfinder's and the format status's VoiceOver values,
    /// and shown in the live readout's Lens line.
    ///
    /// With RAW off the copies are still developed from one RAW frame that isn't saved
    /// (`PhotoSaver`), so the saved file is named first and RAW only as the frame it came from.
    ///
    /// - Parameters:
    ///   - format: A capture format.
    ///   - savedFormats: The selected formats, in display order. Used only for a lens that gives
    ///     Bayer RAW; none counts as RAW only.
    /// - Returns: The name. For a format an app adds to the package (`AddedPhotoFormat`), which
    ///   Photivra Nope Camera has none of, only the files' names: nothing is claimed of it.
    static func spokenName(for format: CaptureFormat, savedFormats: [PhotoFormat]) -> String {
        switch format {
        case .added:
            return names(of: files(for: format, savedFormats: savedFormats))
        case .bayerRAW:
            let copies = savedFormats.filter { $0 != .raw }
            guard !copies.isEmpty else {
                return String(localized: "single-frame RAW", table: "Honesty", bundle: .module, comment: "Spoken and shown format name of the next photo, in the viewfinder's VoiceOver value, the Photo Format chip's VoiceOver value and the live readout's Lens line, while only RAW is saved. RAW is a file format name. Must not claim more than the English: one frame, nothing about processing. Honesty wording: a fluent speaker must review every translation before release.")
            }
            let keepsRAW = savedFormats.contains(.raw)
            switch (keepsRAW, copies.count) {
            case (true, 1):
                let copy = names(of: copies)
                return String(localized: "single-frame RAW with a \(copy) copy", table: "Honesty", bundle: .module, comment: "Format name of the next photo, spoken by VoiceOver and shown in the live readout, while RAW and one copy are saved. The placeholder is the copy's file format, HEIF or JPEG; it is not translated. The copy is a HEIF or JPEG the app develops from the same RAW frame; use the word for 'copy' used elsewhere in this table. RAW is a file format name. Must not claim more than the English: one frame; don't say the copy is RAW or unprocessed. Honesty wording: a fluent speaker must review every translation before release.")
            case (true, _):
                return String(localized: "single-frame RAW with HEIF and JPEG copies", table: "Honesty", bundle: .module, comment: "Format name of the next photo, spoken by VoiceOver and shown in the live readout, while RAW and both copies are saved. RAW, HEIF and JPEG are file format names. The copies are developed by the app from the same RAW frame. Must not claim more than the English: one frame; don't say the copies are RAW or unprocessed. Honesty wording: a fluent speaker must review every translation before release.")
            case (false, 1):
                let file = names(of: copies)
                return String(localized: "\(file) from one RAW frame", table: "Honesty", bundle: .module, comment: "Format name of the next photo, spoken by VoiceOver and shown in the live readout, while RAW is off and one format is saved. The placeholder is the saved file's format, HEIF or JPEG; it is not translated. The saved file is a HEIF or JPEG the app develops from one RAW frame; the RAW itself is not saved. Must not claim more than the English: name the saved file first; one frame, never merged; don't say the saved file is RAW or unprocessed. Honesty wording: a fluent speaker must review every translation before release.")
            case (false, _):
                return String(localized: "HEIF and JPEG from one RAW frame", table: "Honesty", bundle: .module, comment: "Format name of the next photo, spoken by VoiceOver and shown in the live readout, while RAW is off and both HEIF and JPEG are saved. Both files are developed by the app from the same single RAW frame; the RAW itself is not saved. HEIF, JPEG and RAW are file format names. Must not claim more than the English: one frame, never merged; don't say the saved files are RAW or unprocessed. Honesty wording: a fluent speaker must review every translation before release.")
            }
        case .processedFallback(.heif):
            return String(localized: "HEIF with some device processing", table: "Honesty", bundle: .module, comment: "Format name of the next photo, spoken by VoiceOver in the viewfinder's value and the Photo Format chip's value and shown in the live readout, when the lens can't save RAW and the app saves the device's own HEIF instead (the no-RAW fallback). The device processes this photo, for example noise reduction and tone mapping, before the app gets it. HEIF is a file format name; it is not translated. Must not claim more than the English: say the photo is processed by the device; never call it RAW, unprocessed or one frame. Honesty wording: a fluent speaker must review every translation before release.")
        case .processedFallback(.jpeg):
            return String(localized: "JPEG with some device processing", table: "Honesty", bundle: .module, comment: "Format name of the next photo, spoken by VoiceOver in the viewfinder's value and the Photo Format chip's value and shown in the live readout, when the lens can't save RAW and the app saves the device's own JPEG instead (the no-RAW fallback). The device processes this photo, for example noise reduction and tone mapping, before the app gets it. JPEG is a file format name; it is not translated. Must not claim more than the English: say the photo is processed by the device; never call it RAW, unprocessed or one frame. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }
}

/// The format status's words and then the LUT's name, in Photo (``FormatChip``) and in Video
/// (``VideoFormatStatus``).
///
/// The name has one line. Where it is too long, its middle is cut, so the end that tells similar
/// names apart stays, and the format is never cut for it. Where there is room for less than about four
/// characters of it, it is left out with its dot (``NameOrNothingLayout``). At accessibility text sizes, where one line
/// would leave little of it, the name stands whole under the format and wraps. A file name ending is
/// left off (``StatusLUTName``). VoiceOver hears the whole name, from the status's own value.
struct StatusLineWithLUT<Format: View>: View {
    /// The LUT's name, or `nil` to show none.
    let lutName: String?

    /// The format's symbol and words.
    let format: Format

    /// The text size.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The least room a cut name is shown in, in points: the dot, about four characters and "…".
    @ScaledMetric(relativeTo: .subheadline) private var leastNameWidth: CGFloat = 48

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - lutName: The LUT's name (`PictureStyle.name`), or `nil` to show none.
    ///   - format: The format's symbol and words, in a row.
    init(lutName: String?, @ViewBuilder format: () -> Format) {
        self.lutName = lutName
        self.format = format()
    }

    /// The format, and the name after or under it.
    var body: some View {
        if let lutName, dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: NopeSpace.xs) { format }
                Text(verbatim: StatusLUTName.shown(lutName))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            HStack(spacing: NopeSpace.xs) {
                HStack(spacing: NopeSpace.xs) { format }
                    .layoutPriority(1)
                if let lutName {
                    NameOrNothingLayout(least: leastNameWidth) {
                        Text(verbatim: "· " + StatusLUTName.shown(lutName))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    // A name left out takes no room, and nothing is drawn outside it.
                    .clipped()
                }
            }
        }
    }
}

/// Shows a name that fits whole, or cut in at least the least room, and otherwise nothing: it then takes no
/// room, and the caller clips it. With almost no room a lone dot stood after the format.
struct NameOrNothingLayout: Layout {
    /// The least room a cut name is shown in, in points.
    let least: CGFloat

    /// Creates the layout.
    ///
    /// - Parameter least: The least room a cut name is shown in, in points.
    init(least: CGFloat) {
        self.least = least
    }

    /// The name's size, the whole room where the name is cut, or zero where it is left out.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let name = subviews.first else { return .zero }
        // Room a fraction of a point short, from rounding to pixels, still holds the whole name.
        guard let width = proposal.width, name.sizeThatFits(.unspecified).width > width + 0.5 else {
            return name.sizeThatFits(proposal)
        }
        guard width >= least else { return .zero }
        // A cut name is a little narrower than its room. It takes all of the room, or the line would offer it
        // the narrower width next, leave the name out, and stand in the middle of the room it asked for.
        return CGSize(width: width, height: name.sizeThatFits(proposal).height)
    }

    /// Places the name in its room.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Makes a view at least ``NopeSize/minTarget`` (44 points) in each direction, as `nopeHitTarget()` does, and
/// never says that it can be narrower than its content.
///
/// `frame(minWidth:)` answers an offer of no width with its minimum, whatever the content needs, so a line that
/// asks how narrow its parts can be (``VideoStatusRowLayout``) let the clock and the pills cover the format.
struct MinimumTargetLayout: Layout {
    /// Creates the layout. It has no choices.
    init() {}

    /// The content's size for the same offer, and at least the target.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(proposal) ?? .zero
        return CGSize(width: max(size.width, NopeSize.minTarget), height: max(size.height, NopeSize.minTarget))
    }

    /// Places the content in the middle, with the offer it was measured with.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: proposal)
    }
}

/// The look of the format status: ``NopeFont/status`` in white, a 44-point target, and on the
/// picture a capsule of ``NopeMaterial/backing`` (with an outline under Increase Contrast). In
/// the status line it has no fill, so its symbol lines up with the margin.
struct FormatStatusStyle: ButtonStyle {
    /// Whether the status is drawn over the picture.
    let isOnPicture: Bool

    /// Whether the status is the Processed marker, a warning with its own shape: filled as a
    /// warning in a theme other than Standard (``WarningFilled``; docs/design/release-1.1.md,
    /// 13.11).
    let isWarning: Bool

    /// Whether Increase Contrast is on.
    @Environment(\.colorSchemeContrast) private var contrast

    /// Creates the style.
    ///
    /// - Parameters:
    ///   - isOnPicture: Whether the status is drawn over the picture.
    ///   - isWarning: Whether the status is the Processed marker. Defaults to `false`.
    init(isOnPicture: Bool, isWarning: Bool = false) {
        self.isOnPicture = isOnPicture
        self.isWarning = isWarning
    }

    /// The styled status.
    ///
    /// - Parameter configuration: The label and press state.
    func makeBody(configuration: Configuration) -> some View {
        let standard = NopeControlAppearance(
            fill: isOnPicture ? .material(.backing) : .none, label: NopeColor.label,
            secondaryLabel: NopeColor.labelSecondary,
            outline: isOnPicture && contrast == .increased ? NopeColor.labelSecondary : nil)
        let isFilled = isWarning && !NopeColor.isStandardTheme
        MinimumTargetLayout {
            configuration.label
                .font(NopeFont.status)
                .padding(.horizontal, isOnPicture || isFilled ? NopeSpace.s : 0)
                .frame(minHeight: NopeSize.pill)
                .warningFilled(in: Capsule(), standard: standard, when: isWarning)
        }
        .contentShape(.rect)
        .contentShape(.hoverEffect, .capsule)
        .hoverEffect(.highlight)
        .modifier(NopePressEffect(isPressed: configuration.isPressed))
    }
}

/// The format status's sheet: what the next photo is, in plain words; then, for a lens with RAW,
/// the formats to choose from, the Look row while a HEIF or JPEG copy is saved, and All Photo
/// Settings (BUILD-SPEC.md, 3.2). A popover on iPad, a sheet on iPhone.
///
/// For a lens without RAW the formats are read-only (owner decision of 2026-11-18): the sheet
/// shows the processing note (``ProcessingNote``, issue #80), the one processed file that lens
/// saves and which one that is, the Show Processed Marker switch, and
/// a row that opens Settings at Format to change them. Nothing on it changes the formats.
///
/// Look, All Photo Settings and Choose Formats close the sheet and then open Settings
/// through `openSettingsAt`. Settings opens only once the sheet has gone, since the camera can't
/// show both at once.
struct FormatDetailsSheet: View {
    /// The person's settings.
    let settings: NopeSettings

    /// The format of the next photo.
    let format: CaptureFormat

    /// The selected lens's distortion correction, for the processing note of a lens without RAW.
    let distortionCorrection: DistortionCorrection

    /// Whether any camera on the device gives Bayer RAW.
    let deviceSupportsBayerRAW: Bool

    /// Whether a picture style is in use for the copies developed from a RAW (issue #362).
    let appliesPictureStyle: Bool

    /// Whether the RAW file holds the chosen style too (`CameraModel.savesStyleInRAW`), so the
    /// sheet offers the styles with RAW as the only format.
    let savesStyleInRAW: Bool

    /// Closes the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Opens Settings at a page, or `nil` where Settings can't be opened.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// The person's picture styles, or `nil` where there are none (the Lock Screen camera).
    @Environment(\.pictureStyles) private var pictureStyles

    /// The Settings page to open once the sheet has gone, or `nil`.
    @State private var settingsToOpen: SettingsID?

    /// Creates the sheet.
    ///
    /// - Parameters:
    ///   - settings: The person's settings.
    ///   - format: The format of the next photo.
    ///   - deviceSupportsBayerRAW: Whether any camera on the device gives Bayer RAW.
    ///   - distortionCorrection: The selected lens's distortion correction
    ///     with the app's setting applied (`CameraModel/selectedLensDistortionCorrection`). Defaults to the value that claims least.
    ///   - appliesPictureStyle: Whether a picture style is in use for the copies developed from a
    ///     RAW, which the processing note then says.
    ///   - savesStyleInRAW: Whether the RAW file holds the chosen style too.
    init(
        settings: NopeSettings, format: CaptureFormat, deviceSupportsBayerRAW: Bool,
        distortionCorrection: DistortionCorrection = .notSwitchable, appliesPictureStyle: Bool = false,
        savesStyleInRAW: Bool = false
    ) {
        self.settings = settings
        self.format = format
        self.distortionCorrection = distortionCorrection
        self.deviceSupportsBayerRAW = deviceSupportsBayerRAW
        self.appliesPictureStyle = appliesPictureStyle
        self.savesStyleInRAW = savesStyleInRAW
    }

    /// The explanation, the formats and the links, with a Done button.
    var body: some View {
        NavigationStack {
            content
                // A short title, so the picture behind the sheet stays in view.
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        DoneButton { dismiss() }
                    }
                }
                .sheetHelpButton("sheet.formatDetails")
        }
        .onDisappear {
            guard let settingsToOpen else { return }
            self.settingsToOpen = nil
            openSettingsAt?(settingsToOpen)
        }
    }

    /// The formats to choose from for a lens with RAW; the read-only list for a lens without it.
    @ViewBuilder private var content: some View {
        if format.isBayerRAW {
            FormatsSettingsView(
                settings: settings, deviceSupportsBayerRAW: deviceSupportsBayerRAW,
                explanation: AnyView(Section { summary }), footer: AnyView(Group { styleSection; rawLensLinks }))
        } else {
            processedLensForm
        }
    }

    /// The style in use, while a file that takes one is saved (a HEIF or JPEG copy, or the RAW
    /// when it holds the style) and the person has imported a
    /// picture style (plan section 4.4: the format menu lists None and the enabled styles; none
    /// is shown before a style is imported, the maintainer's request of 2026-12-22).
    @ViewBuilder private var styleSection: some View {
        if settings.savesDevelopedFormat || savesStyleInRAW, let pictureStyles, !pictureStyles.library.styles.isEmpty {
            Section {
                PictureStylePicker(settings: settings, styles: pictureStyles)
                    .accessibilityIdentifier("formatSheet.pictureStyle")
            }
        }
    }

    /// All Photo Settings, for a lens with RAW. The Look row is gone with the Look setting (issue
    /// #353, decision 206).
    @ViewBuilder private var rawLensLinks: some View {
        if openSettingsAt != nil {
            Section {
                settingsLink(.photos) {
                    Text("All Photo Settings", bundle: .module, comment: "Button on the Photo Format sheet, which closes the sheet and opens Settings at the Photos group; and the last row of the Photos group in Settings, its page's title and its Voice Control name: the page holds the photo settings that aren't on the list (HEIF and JPEG copies, photo size, mirror front camera).")
                }
            }
        }
    }

    /// The sheet for a lens without RAW: the summary and the processing note, the one file the
    /// lens saves (read-only), the Show Processed Marker switch, and the row that opens Format.
    private var processedLensForm: some View {
        NopeForm {
            Section {
                summary
            }
            ProcessingNote(
                distortionCorrection: distortionCorrection, appliesPictureStyle: appliesPictureStyle)
            Section {
                Text(verbatim: FormatChip.names(of: FormatChip.files(for: format, savedFormats: [])))
                    .accessibilityIdentifier("formatSheet.lensFile")
            } header: {
                Text(String(
                    localized: "Photo Format sheet: This Lens Saves", defaultValue: "This Lens Saves", bundle: .module,
                    comment: "Section header on the Photo Format sheet of a lens that can't save RAW, above the one file format that lens saves (for example HEIF). The list can't be changed there."))
            } footer: {
                Text(String(
                    localized: "Photo Format sheet: one processed file",
                    defaultValue: "This lens saves one processed file. It's HEIF, or JPEG if you chose JPEG without HEIF.",
                    table: "Honesty", bundle: .module,
                    comment: "Footer on the Photo Format sheet of a lens that can't save RAW: that lens saves one file the device's camera processed. It is a JPEG when JPEG is among the chosen formats and HEIF isn't, and a HEIF otherwise. HEIF and JPEG are file format names. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-31."))
            }
            Section {
                ExplainedToggle(
                    isOn: Binding(get: { settings.showsProcessedMarker }, set: { settings.setShowsProcessedMarker($0) }),
                    title: Text(SettingsText.showProcessedMarker),
                    explanation: Text(
                        "Shows Processed on the camera when a lens can't save RAW.", tableName: "Honesty", bundle: .module,
                        comment: "Explains the Show Processed Marker switch. \"Processed\" is the marker's text on the camera; use the same word as its translation. RAW is a file format name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Honesty wording: a fluent speaker must review every translation before release."))
            }
            if openSettingsAt != nil {
                Section {
                    settingsLink(.formats) {
                        Text(String(
                            localized: "Photo Format sheet: Choose Formats", defaultValue: "Choose Formats",
                            bundle: .module,
                            comment: "Button on the Photo Format sheet of a lens that can't save RAW: closes the sheet and opens Settings at Format, where the file formats are chosen. Approved by the maintainer, 2026-12-31."))
                    }
                }
            }
        }
        .sheetTitle(Text(SettingsText.formats))
    }

    /// A row that closes the sheet and then opens Settings at a page, drawn like a navigation
    /// row.
    ///
    /// - Parameters:
    ///   - id: The Settings page or group to open.
    ///   - label: The row's title, and its value if it has one.
    private func settingsLink(_ id: SettingsID, @ViewBuilder label: () -> some View) -> some View {
        Button {
            settingsToOpen = id
            dismiss()
        } label: {
            HStack(spacing: NopeSpace.xs) {
                label()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CameraStyle.secondaryText)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .tint(.primary)
    }

    /// What the next photo is, in plain words, after a teal seal or an amber warning symbol.
    private var summary: some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.s) {
            if format.isBayerRAW {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(CameraStyle.fact)
                    .accessibilityHidden(true)
            } else {
                NoticeMark(.warning)
            }
            Group {
                if format.isBayerRAW, FormatChip.savesRAW(settings.formats) {
                    Text(
                        "Each photo is one frame from the sensor, saved as RAW with as little processing as this phone allows. HEIF and JPEG copies are developed from it.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Explains the format chip on the camera while RAW is among the chosen formats. RAW, HEIF and JPEG are file format names. Must not claim more than the English: as little processing as the phone allows, not zero.")
                } else if format.isBayerRAW {
                    // Issue #197, decision 65: with RAW off, the file saved is a copy, so the
                    // sentence doesn't say "saved as RAW".
                    Text(
                        "Each photo is one frame from the sensor. RAW is off, so Photivra Nope Camera saves only the HEIF or JPEG copies it develops from that frame, with no frames merged.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Explains the format chip on the camera while RAW is not among the chosen formats: each photo is saved only as the HEIF or JPEG copy the app develops from one frame. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. RAW, HEIF and JPEG are file format names. Must not claim more than the English: one frame, never merged; don't say the saved file is RAW or unprocessed. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
                } else {
                    Text(
                        "This lens can't save unprocessed RAW. Its photos have some device processing.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Explains the no-RAW fallback. Must not claim more than the English: the photo IS processed by the device.")
                }
            }
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The confirm button of a sheet: the system checkmark, named "Done" for VoiceOver and Voice
/// Control, with the Large Content Viewer at accessibility text sizes, and a target at least 44
/// by 44 points. On every sheet it is in the top bar, after the "?"
/// (docs/design/release-1.1-final.md, 19).
struct DoneButton: View {
    /// Closes the sheet.
    let action: () -> Void

    /// Creates the button.
    ///
    /// - Parameter action: Closes the sheet.
    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// The button.
    var body: some View {
        Button(action: action) {
            Label {
                Text("Done", bundle: .module, comment: "Button that closes a sheet, such as Settings or Manual Tools.")
            } icon: {
                Image(systemName: "checkmark")
            }
            .labelStyle(.iconOnly)
            // The bar item's own frame was 36 by 36 (issue #234, Appearance's Done).
            .nopeHitTarget()
        }
        .accessibilityShowsLargeContentViewer()
    }
}

/// Offers a `ViewThatFits` one point more than there is, when it is measured and when it is placed.
///
/// The width a view reports is rounded to the screen's pixels, so the line that fitted could be a
/// fraction of a point too wide for its own reported width. `ViewThatFits` then drew the shorter one, in
/// the middle of the room of the longer (iPhone 18 Pro, iOS 27.2).
struct RoundingAllowance: Layout {
    /// The room added, in points: more than any rounding to a pixel, and too little to see.
    static let allowance: CGFloat = 1

    /// Creates the layout. It holds no state.
    init() {}

    /// The view's size in the room offered and the allowance.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The one view.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(Self.widened(proposal)) ?? .zero
    }

    /// Places the view at the leading edge, with the same room as it was measured in.
    ///
    /// - Parameters:
    ///   - bounds: The room.
    ///   - proposal: The proposed size.
    ///   - subviews: The one view.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin, proposal: Self.widened(ProposedViewSize(width: bounds.width, height: proposal.height)))
    }

    /// A proposal with the allowance added to its width.
    ///
    /// - Parameter proposal: The proposed size.
    /// - Returns: The wider one; the same without a width.
    private static func widened(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { $0 + allowance }, height: proposal.height)
    }
}
