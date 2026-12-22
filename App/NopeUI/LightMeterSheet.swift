import NopeCore
import SwiftUI

/// The Light Meter page (issue #184; `docs/design/release-1.1.md`, 36.3 and 36.5; figure
/// `release-1.1/light-meter.html`), pushed inside Manual Tools from its Light Meter row, and
/// opened as a sheet of its own from Q's Light Meter tile, with Manual Controls on or off
/// (issue #245; `docs/design/release-1.1-final.md`, section 22, decision 133;
/// ``LightMeterTileSheet``).
///
/// It shows the live picture with the metered area outlined (the camera screen's own
/// viewfinder, ``LivePicture``), and the scene's exposure value from the camera's own exposure
/// reading (`ManualControlsModel.meterReading`), with Hold; the Metering setting itself; For
/// This Photo, the manual values that would bring the meter to 0, each with Use; the group for
/// another camera, the shutter, the aperture or the ISO worked out from the other two (issue
/// #256), with no heading of its own (issue #244; `docs/design/release-1.1-final.md`, section
/// 21): its first row, Calculate, says what it is for. What the meter measures and its limits are in Help, behind the page's "?" (the maintainer, 2026-12-22). It reads the
/// model's reading and makes no hardware call of its own; it adds no processing, saves nothing
/// and writes nothing to a photo.
///
/// In Spot a tap on the picture moves the metering spot there (issue #243; design 20,
/// decisions 130 to 132), with one line under the picture that says so; for assistive
/// technologies the picture is then the adjustable element "Metering Spot", whose value is one of
/// nine places (`MeteringSpotPlace`). While a reading is held, or exposure is locked, the
/// picture takes no taps and the line is hidden.
///
/// | State | What it shows |
/// | --- | --- |
/// | Manual Controls off (from Q) | The picture, the reading, Hold, Metering with a footer that says it applies only while the page is open, the group for another camera; no For This Photo |
/// | Manual Controls on, no manual shutter or ISO | The reading, Metering, the group for another camera |
/// | A manual shutter or ISO | The same, with For This Photo above the group for another camera |
/// | Spot | The line "Tap the picture to move the spot." under the picture; a tap moves the square and the reading follows |
/// | Held | The reading and every value from it stay; "Held" beside it; the button reads Resume; the picture keeps running, takes no taps, and its square stays where the reading was taken |
/// | Calibration set (issue #391) | The exposure value and the results for another camera include its stops, and "Calibration: +1/3 stop" is under the reading; For This Photo and the scale don't change |
/// | Out of range | "Too dark to meter" or "Too bright to meter" with the warning symbol, and no number; neither section |
/// | The camera is not running | The camera's own message (``SessionStatusView``), no reading, neither section |
///
/// Accuracy: the page states no accuracy beyond "Readings are approximate." (string 293) until
/// device check 33 gives a measured number (plan, 4.5 and decision 81).
///
/// The privacy cover is drawn over it while the scene is not active (`PrivacyCoverRule`,
/// `lightMeter`).
struct LightMeterSheet: View {
    /// The camera model.
    let model: CameraModel

    /// The choices of the group for another camera, kept for the session.
    @Bindable var calculator: LightMeterCalculator

    /// The reading kept by Hold, or `nil` while the page follows the camera.
    @State private var held: MeterReading?

    /// Where the camera metered when the reading was held, drawn while it is held.
    @State private var heldArea: MeteredArea?

    /// Whether the next reading is spoken, after the spot moved (design 20: once it has settled,
    /// at low priority, not on a timer).
    @State private var announcesNextReading = false

    /// Whether night mode is on, for the privacy cover's mark.
    @Environment(\.isNightMode) private var isNightMode

    /// The text size, for Calculate's form at the accessibility sizes (issue #256).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Makes the live picture from the camera's preview source, or `nil` outside the camera
    /// screen (previews and tests).
    @Environment(\.livePicture) private var livePicture

    /// Calibration (issue #391): the stops added to the exposure value and to the settings
    /// for another camera. Never to For This Photo or the meter scale, which describe the camera's
    /// own exposure.
    @Environment(\.meterMatch) private var meterMatch

    /// The page's size, for the picture's shape and height.
    @State private var pageSize = CGSize.zero

    /// The size of Hold or Resume beside the reading's first line: the first line keeps clear of
    /// it, and the lines under it take the card's whole width (PR 392's audit found the reading's
    /// texts cut when the whole reading shared the row with the button).
    @State private var holdSize = CGSize.zero

    /// Creates the page.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - calculator: The choices of the group for another camera. Defaults to the session's.
    init(model: CameraModel, calculator: LightMeterCalculator = .session) {
        self.model = model
        self.calculator = calculator
    }

    /// The manual controls model.
    private var manual: ManualControlsModel { model.manual }

    /// Whether the camera is running, so it has a reading to show.
    private var isRunning: Bool { model.sessionStatus == .running }

    /// The reading shown: the held one, or the camera's latest.
    private var shown: MeterReading? { held ?? manual.meterReading }

    /// Whether the shutter or ISO is set by hand, so For This Photo is shown: never with Manual
    /// Controls off (design 22).
    private var hasManualExposure: Bool {
        manual.isEnabled && (manual.settings.shutter != nil || manual.settings.iso != nil)
    }

    /// Whether the Metering setting is shown: where the lens offers more than one, with Manual
    /// Controls on or off (issue #245; design 22, owner decision of 2026-12-09). With them off the
    /// choice applies only while the page is open (`ManualControlsModel.lightMeterMetering`), and
    /// the section's footer says so.
    private var showsMetering: Bool {
        manual.capabilities.meteringModes.count > 1
    }

    /// The window's height class, for the side-by-side layout in landscape.
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// One column, or side by side in a short window (``LightMeterLayout``).
    private var layout: LightMeterLayout {
        .forWindow(verticalSizeClass: verticalSizeClass, dynamicTypeSize: dynamicTypeSize)
    }

    /// The page: one column, or two side by side in a short window (the maintainer, 2026-12-22).
    var body: some View {
        Group {
            // Without a reading there is no picture, so the page stays one column.
            switch showsReading ? layout : .column {
            case .column:
                NopeForm {
                    meterSections
                    calculationSections
                }
                // What the page leaves empty under its last card, read only at rest at the top:
                // scrolled, the large title's collapse changes the insets.
                .onScrollGeometryChange(for: CGFloat?.self) { scroll in
                    guard scroll.contentOffset.y + scroll.contentInsets.top <= 0.5 else { return nil }
                    return LightMeterLayout.spareHeight(
                        containerHeight: scroll.containerSize.height, contentHeight: scroll.contentSize.height,
                        insets: scroll.contentInsets.top + scroll.contentInsets.bottom)
                } action: { _, spare in
                    pageSpare = spare
                    fitPicture()
                }
            case .sideBySide:
                // The picture alone on the leading side (the maintainer, 2026-12-22).
                HStack(spacing: 0) {
                    NopeForm { pictureSection }
                    NopeForm {
                        readingSection
                        calculationSections
                    }
                }
            }
        }
        // Compact gaps between the cards give the picture room (the maintainer, 2026-12-22).
        .listSectionSpacing(.compact)
        // No extra margin under the last card, so the picture can take that space too (the
        // maintainer, 2026-12-22); the safe area still keeps the cards clear of the Home indicator.
        .contentMargins(.bottom, 0, for: .scrollContent)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { pageSize = $0 }
        .sheetTitle(LightMeterText.title)
        .sheetHelpButton("sheet.lightMeter")
        .privacyCover(.lightMeter, isNightMode: isNightMode)
        // The camera doesn't pause for being idle while the page is open (issue #179).
        .onAppear { Task { await model.send(.setLightMeterOpen(true)) } }
        .onDisappear { Task { await model.send(.setLightMeterOpen(false)) } }
    }

    /// The picture, the reading with Hold, and Metering.
    @ViewBuilder private var meterSections: some View {
        // The picture in a section of its own, so the reading's card has whole rounded corners and
        // no line runs part way under the picture (the maintainer, 2026-12-22).
        if showsReading {
            pictureSection
        }
        readingSection
        // With a reading, Metering is in the reading's card (see `readingSection`).
        if showsMetering, !showsReading {
            Section {
                meteringPicker
            } footer: {
                meteringFooter
            }
        }
    }

    /// For This Photo and the group for another camera. What the meter measures and its limits are
    /// in Help, behind the page's "?" (the maintainer, 2026-12-22), and on the Honesty screen.
    @ViewBuilder private var calculationSections: some View {
        if isRunning, let shown, let exposureValue = shown.exposureValue {
            if hasManualExposure {
                thisPhotoSection(shown)
            }
            anotherCameraSection(meterMatch.adjusted(exposureValue))
        }
    }

    // MARK: - The reading

    /// The reading with Hold, the out-of-range message, or the camera's own message when it isn't
    /// running.

    @ViewBuilder private var readingSection: some View {
        if !isRunning {
            Section {
                SessionStatusView(status: model.sessionStatus)
                    .frame(maxWidth: .infinity)
            }
        } else if let shown {
            Section {
                readingAndHold(shown)
                if showsMetering {
                    meteringPicker
                }
            } footer: {
                if showsMetering {
                    meteringFooter
                }
            }
        }
    }

    /// The live picture in a section of its own: above the reading in one column, alone on the
    /// leading side side by side.
    private var pictureSection: some View {
        Section {
            picture
        } footer: {
            // In Spot, the line under the picture is the section's footer, with no card of its
            // own, so no seam joins it to the picture (the maintainer, 2026-12-22).
            if canMoveSpot {
                LightMeterText.spotHint
                    // Centered under the picture, which is centered too (the maintainer, 2026-12-22).
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("lightMeterSpotHint")
            }
        }
    }

    /// Whether the page shows a reading, so Metering joins its card (the maintainer,
    /// 2026-12-22: the whole page on one iPhone screen).
    private var showsReading: Bool {
        isRunning && shown != nil
    }

    /// The footer under Metering with Manual Controls off: it applies only while the page is open.
    @ViewBuilder private var meteringFooter: some View {
        if !manual.isEnabled {
            LightMeterText.meteringScope
                .accessibilityIdentifier("lightMeterMeteringScope")
        }
    }

    /// The reading with Hold or Resume beside it, so the page fits one iPhone screen at the
    /// default text size (the maintainer, 2026-12-22). At the accessibility sizes the button goes
    /// under the reading at full width, where the page scrolls anyway and the words have room.
    ///
    /// - Parameter shown: The reading shown.
    private func readingAndHold(_ shown: MeterReading) -> some View {
        // One arrangement for every text size, so the reading and the button stay the same views
        // when the size crosses into the accessibility sizes: with a branch for those sizes, the
        // audit, which changes the text size and measures again, reported a different text of the
        // card as partially unsupported from run to run, although each grew (PR 392).
        ReadingAndHoldLayout(isStacked: dynamicTypeSize.isAccessibilitySize) {
            Group {
                switch shown.range {
                case .within:
                    exposureValueRow(shown)
                case .tooDark, .tooBright:
                    outOfRange(shown.range == .tooDark)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            holdButton(fullWidth: dynamicTypeSize.isAccessibilitySize)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { holdSize = $0 }
        }
    }

    /// The live picture with the metered area outlined (36.3). It keeps running while the
    /// reading is held. The whole frame is shown, upright, in the camera screen's shape, in one column
    /// the height the other sections leave, at least 28 % of the page and most of it side by side, where it stands alone (``LightMeterLayout/pictureShareOfPage``); night mode's red reaches it with the rest of the page.
    ///
    /// In Spot a tap moves the spot to the tapped point (``canMoveSpot``), and the picture is one
    /// adjustable element, "Metering Spot", whose value is the nearest of the nine places;
    /// increment and decrement move the spot through them in reading order. In Center and Whole
    /// Frame it takes no taps and is hidden from assistive technologies, as the camera's
    /// viewfinder is. Its content stays undescribed either way.
    @ViewBuilder private var picture: some View {
        if let livePicture, let source = model.previewSource {
            livePicture.make(source)
                .overlay { MeteredAreaOutline(area: drawnArea) }
                .aspectRatio(CameraLayout.pictureAspectRatio(in: pageSize), contentMode: .fit)
                .clipped()
                .contentShape(.rect)
                .onTapGesture(coordinateSpace: .local) { location in
                    moveSpot(toTapAt: location)
                }
                .onGeometryChange(for: CGSize.self) { $0.size } action: {
                    pictureSize = $0
                    fitPicture()
                }
                .accessibilityIgnoresInvertColors()
                // The list reports the element with its row's frame; only the picture takes taps.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(LightMeterText.spotName)
                .accessibilityValue(LightMeterText.place(spotPlace))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: moveSpot(to: spotPlace.stepped(by: 1))
                    case .decrement: moveSpot(to: spotPlace.stepped(by: -1))
                    @unknown default: break
                    }
                }
                // Named only while it is an element: in Center and Whole Frame it is hidden.
                .accessibilityIdentifier(isSpot ? "lightMeterSpot" : "")
                .accessibilityHidden(!isSpot)
                .onChange(of: manual.meterReading) { _, reading in
                    announceSettledReading(reading)
                }
                .frame(maxWidth: .infinity, maxHeight: max(pictureMaxHeight, 1))
                .listRowInsets(EdgeInsets())
                .listRowBackground(NopeColor.viewfinderPlaceholder)
                // The picture is laid out left to right in every language, as on the camera.
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    /// The picture's size, for the tapped point.
    @State private var pictureSize = CGSize.zero

    /// The picture's height in one column at a standard text size, fitted to what the other
    /// sections leave (``LightMeterLayout/columnPictureHeight(pictureHeight:spareHeight:pageHeight:)``),
    /// or `nil` before the page has been measured.
    @State private var fittedPictureHeight: CGFloat?

    /// The page's empty height under its last card, as last read at rest, or `nil` while it is
    /// scrolled or before it is read.
    @State private var pageSpare: CGFloat?

    /// Whether the picture takes the height the other sections leave: in one column at a
    /// standard text size. At the accessibility sizes the page scrolls anyway, and side by side
    /// the picture stands alone, so both keep their share of the page.
    private var fitsPictureToPage: Bool {
        layout == .column && !dynamicTypeSize.isAccessibilitySize
    }

    /// The most height the picture takes.
    private var pictureMaxHeight: CGFloat {
        let share = pageSize.height * layout.pictureShareOfPage
        guard fitsPictureToPage else { return share }
        return max(share, fittedPictureHeight ?? share)
    }

    /// Takes the page's empty height, or its overflow, into the picture (the maintainer,
    /// 2026-12-22), once the picture has been drawn.
    ///
    private func fitPicture() {
        guard fitsPictureToPage, let spare = pageSpare, pictureSize.height > 0 else { return }
        let height = LightMeterLayout.columnPictureHeight(
            pictureHeight: pictureSize.height, spareHeight: spare, pageHeight: pageSize.height)
        if LightMeterLayout.isNewPictureHeight(height, comparedWith: fittedPictureHeight) {
            fittedPictureHeight = height
        }
    }

    /// The metered area drawn: where the held reading was taken while one is held, otherwise
    /// where the camera meters now.
    private var drawnArea: MeteredArea? {
        held == nil ? manual.meteredArea : heldArea
    }

    /// Whether Metering is Spot, so the picture shows the spot as an adjustable element.
    private var isSpot: Bool {
        if case .region(_, true) = drawnArea { return true }
        return false
    }

    /// Whether a tap on the picture moves the spot now: in Spot, with exposure not locked
    /// (`ManualControlsModel.canMoveMeteringSpot`), and no reading held (decision 132).
    private var canMoveSpot: Bool {
        held == nil && manual.canMoveMeteringSpot && model.previewSource != nil && livePicture != nil
    }

    /// The place of the spot drawn, as VoiceOver speaks it: the nearest of the nine.
    private var spotPlace: MeteringSpotPlace {
        guard case .region(let point, true) = drawnArea else { return .center }
        return MeteringSpotPlace.nearest(to: point)
    }

    /// Moves the spot to a tapped location of the picture.
    ///
    /// - Parameter location: The location, in points from the picture's top-left corner.
    private func moveSpot(toTapAt location: CGPoint) {
        guard
            let point = FramePoint.normalized(
                locationX: location.x, locationY: location.y, width: pictureSize.width, height: pictureSize.height)
        else { return }
        moveSpot(to: point)
    }

    /// Moves the spot to one of the nine places.
    ///
    /// - Parameter place: The place.
    private func moveSpot(to place: MeteringSpotPlace) {
        moveSpot(to: place.point)
    }

    /// Asks the camera to meter at a point, when the spot can move, and speaks the reading that
    /// follows.
    ///
    /// - Parameter point: The point in the picture.
    private func moveSpot(to point: FramePoint) {
        guard canMoveSpot else { return }
        announcesNextReading = true
        Task { await model.send(.auto(.moveMeteringSpot(to: point))) }
    }

    /// Speaks the first reading after the spot moved, at low priority: "EV 11.2", or the
    /// out-of-range words.
    ///
    /// - Parameter reading: The new reading.
    private func announceSettledReading(_ reading: MeterReading?) {
        guard announcesNextReading, held == nil, let reading else { return }
        announcesNextReading = false
        let words: String
        switch reading.range {
        case .within: words = reading.exposureValue.map { MeterText.exposureValue(meterMatch.adjusted($0)) } ?? ""
        case .tooDark: words = LightMeterText.tooDarkWords
        case .tooBright: words = LightMeterText.tooBrightWords
        }
        var announcement = AttributedString(words)
        announcement.accessibilitySpeechAnnouncementPriority = .low
        AccessibilityNotification.Announcement(announcement).post()
    }

    /// "EV 8.9", "at ISO 100 · reflected light", and "Held" while held. With Calibration set,
    /// the value includes its stops and a line under it says so, "Calibration: +1/3
    /// stop", so an adjusted value is never taken for the camera's own (issue #391).
    ///
    /// - Parameter reading: The reading shown.
    private func exposureValueRow(_ reading: MeterReading) -> some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            HeldLayout(isStacked: dynamicTypeSize.isAccessibilitySize, spacing: NopeSpace.s, lineSpacing: NopeSpace.xxs) {
                Text(verbatim: reading.exposureValue.map { MeterText.exposureValue(meterMatch.adjusted($0)) } ?? "")
                    .font(.largeTitle.weight(.semibold).monospacedDigit())
                    // Its whole width: beside "Held" and Resume the row offered it a little less,
                    // and the audit found the value cut although it was drawn whole (PR 392).
                    .fixedSize()
                if held != nil {
                    heldLabel
                }
            }
            .modifier(ReadingFirstLine(holdSize: besideHold))
            Text("at ISO 100 · reflected light", bundle: .module, comment: "Light Meter page, under the exposure value: the value is given for ISO 100 and measures the light reflected from the scene.")
                .font(.subheadline)
                .foregroundStyle(SecondaryText())
                // Under the first line at the card's whole width, and wraps rather than being
                // cut at the larger text sizes (PR 392's audit found it cut to one line).
                .fixedSize(horizontal: false, vertical: true)
            if meterMatch.isOn {
                MeterMatchText.pageLine(meterMatch)
                    .font(.subheadline)
                    .foregroundStyle(SecondaryText())
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("lightMeterMatched")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lightMeterReading")
    }

    /// The size of Hold beside the first line, or zero at the accessibility sizes, where the
    /// button is under the reading.
    private var besideHold: CGSize {
        dynamicTypeSize.isAccessibilitySize ? .zero : holdSize
    }

    /// "Held", beside a held reading or under it (``HeldLayout``).
    private var heldLabel: some View {
        Text("Held", bundle: .module, comment: "Light Meter page: beside the exposure value while Hold keeps it.")
            .font(.subheadline.weight(.semibold))
            .accessibilityIdentifier("lightMeterHeld")
    }

    /// "Too dark to meter" or "Too bright to meter" in the value's place, and why there is no
    /// number (string 182) as the out-of-range note line with the warning mark: a limit applies
    /// (need F, form 6; docs/design/NOTICES.md).
    ///
    /// - Parameter isDark: Whether the scene is too dark, rather than too bright.
    private func outOfRange(_ isDark: Bool) -> some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            HeldLayout(isStacked: dynamicTypeSize.isAccessibilitySize, spacing: NopeSpace.xs, lineSpacing: NopeSpace.xxs) {
                (isDark ? LightMeterText.tooDark : LightMeterText.tooBright)
                    .font(.title3.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if held != nil {
                    heldLabel
                }
            }
            .modifier(ReadingFirstLine(holdSize: besideHold))
            NoticeLine(severity: .warning, sentence: LightMeterText.endOfRange)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lightMeterReading")
    }

    /// Hold, or Resume while held. The live reading keeps arriving; only what the page shows is
    /// kept.
    ///
    /// A system button beside the reading (full width at the accessibility sizes), so it reads as
    /// a button and not a line of text (the maintainer, 2026-12-22): bordered while the page
    /// follows the camera, and filled with the app's selected colors (`.borderedProminent`, the
    /// "System" type of `NopeButtonStyles.swift`) while a reading is held, so the held state is
    /// told apart by shape as well as by the word, never by color alone. System styles keep
    /// Night Mode, Increase Contrast, Button Shapes and Dynamic Type;
    /// the large control size gives a target of at least 44 points.
    ///
    /// - Parameter fullWidth: Whether the button spans its row (at the accessibility sizes) or
    ///   sits beside the reading at its own width.
    @ViewBuilder private func holdButton(fullWidth: Bool) -> some View {
        let button = Button {
            if held == nil {
                held = manual.meterReading
                heldArea = manual.meteredArea
            } else {
                held = nil
                heldArea = nil
            }
        } label: {
            // Symbol and word side by side, written out rather than a `Label`, whose style may
            // drop the word in a compact row (seen beside the reading on the Simulator).
            HStack(spacing: NopeSpace.xs) {
                Image(systemName: held == nil ? "pause.fill" : "play.fill")
                    .accessibilityHidden(true)
                if held == nil {
                    Text("Hold", bundle: .module, comment: "Light Meter page: button that keeps the current reading on the page.")
                } else {
                    Text("Resume", bundle: .module, comment: "Light Meter page: button that returns from a held reading to the live one.")
                }
            }
            // One line beside the reading; under it, at the accessibility sizes, the word may
            // wrap: held to one line there, the audit found its size partially unsupported
            // (PR 392, iPad).
            .lineLimit(fullWidth ? nil : 1)
            .frame(maxWidth: fullWidth ? .infinity : nil)
        }
        .controlSize(.large)
        .nopeHitTarget()
        .accessibilityIdentifier("lightMeterHold")
        if isNightMode {
            // In night mode the system's bordered fill is the tint under the red multiply, and
            // the red word on it measured 3.79:1 (PR 392's audit). The app's own night look:
            // Hold, off, is the full night red on the near-black control fill, outlined; Resume,
            // on, is filled (``NopeControlAppearance``), as the camera's buttons are. One style
            // gives both the same height, where Resume's system style stood 6 points taller.
            button.buttonStyle(NopeCapsuleStyle(isSelected: held != nil, size: NopeSize.capsuleLarge))
        } else if held == nil {
            button.buttonStyle(.bordered)
        } else {
            // The app's selected colors (``NopeColor/primaryActionFill`` with
            // ``NopeColor/primaryActionLabel``), as `NopePrimaryActionStyle` uses: the system blue
            // fill fails the contrast audit with white words, and night mode's red multiply drew
            // the tinted label red on red. These keep black words on the red fill.
            button
                .buttonStyle(.borderedProminent)
                .tint(NopeColor.primaryActionFill)
                .foregroundStyle(NopeColor.primaryActionLabel)
        }
    }

    /// The Metering setting (``LightMeterMeteringPicker``), a view of its own so a new reading
    /// doesn't rebuild its menu while it is open.
    private var meteringPicker: some View {
        LightMeterMeteringPicker(model: model)
    }

    // MARK: - For This Photo

    /// The current values and the offset, then one line per manual value that brings the meter
    /// to 0, each with Use where the lens can reach it.
    ///
    /// - Parameter reading: The reading shown.
    private func thisPhotoSection(_ reading: MeterReading) -> some View {
        Section {
            LabeledContent {
                Text(verbatim: LightMeterText.now(reading))
                    .monospacedDigit()
            } label: {
                Text("Now", bundle: .module, comment: "Light Meter page, For This Photo: the row with the shutter, ISO and meter offset the camera uses now.")
            }
            ForEach(manual.meterSuggestions(for: reading)) { suggestion in
                suggestionRow(suggestion, reading: reading)
            }
        } header: {
            Text("For This Photo", bundle: .module, comment: "Light Meter page: heading over the values that would bring this photo's exposure to the meter.")
        } footer: {
            Text("Each line changes one manual value so the meter reads 0. A value this lens can't reach is shown without Use.", bundle: .module, comment: "Light Meter page: footer under the suggestions of For This Photo. Use is the button on each line.")
        }
    }

    /// One suggestion: the changed value with the others, and Use.
    ///
    /// - Parameters:
    ///   - suggestion: The suggestion.
    ///   - reading: The reading it comes from.
    private func suggestionRow(_ suggestion: MeterSuggestion, reading: MeterReading) -> some View {
        HStack {
            Text(verbatim: LightMeterText.suggestion(suggestion, reading: reading))
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
            if suggestion.isReachable {
                Button {
                    Task { await model.send(.manual(.setValue(suggestion.control, suggestion.value))) }
                } label: {
                    Text("Use", bundle: .module, comment: "Light Meter page: button that sets the suggested manual value.")
                }
                .buttonStyle(.bordered)
                // Drawn as before; its target was under 44 points (issue #234;
                // docs/design/release-1.1-final.md, 27).
                .nopeHitTarget()
                .accessibilityLabel(Text(verbatim: LightMeterText.use(suggestion)))
                // Voice Control also takes the visible word.
                .accessibilityInputLabels([
                    Text(verbatim: LightMeterText.use(suggestion)),
                    Text("Use", bundle: .module, comment: "Light Meter page: button that sets the suggested manual value."),
                ])
                .accessibilityIdentifier("lightMeterUse-\(suggestion.control.rawValue)")
            }
        }
    }

    // MARK: - For another camera

    /// Calculate, the values given and the value worked out. No heading (issue #244): its rows
    /// say what the group is for, and the standard space between
    /// groups sets it apart. The Headings rotor stops at For This Photo.
    ///
    /// Calculate comes first, in all three choices (the maintainer, 2026-12-22, replacing
    /// decision 190 (a)): first what is worked out, then the two given values as menus in the
    /// fixed order ISO, aperture, shutter, then the worked-out one as the large result. With ISO
    /// worked out there is no ISO to give, so Film or Sensor ISO is hidden.
    ///
    /// - Parameter exposureValue: The scene's exposure value, in EV at ISO 100.
    private func anotherCameraSection(_ exposureValue: Double) -> some View {
        Section {
            calculatePicker
            if calculator.choices.calculates != .iso {
                isoMenu
            }
            switch calculator.choices.calculates {
            case .shutter:
                apertureMenu
                result(calculator.result(for: exposureValue), of: .shutter)
            case .aperture:
                shutterMenu
                result(calculator.result(for: exposureValue), of: .aperture)
            case .iso:
                apertureMenu
                shutterMenu
                result(calculator.result(for: exposureValue), of: .iso)
            }
        }
    }

    /// The film or sensor ISO given (``LightMeterCalculatorMenu``).
    private var isoMenu: some View {
        LightMeterCalculatorMenu(calculator: calculator, value: .iso)
    }

    /// Which value is worked out (``LightMeterCalculatePicker``).
    private var calculatePicker: some View {
        LightMeterCalculatePicker(calculator: calculator)
    }

    /// The aperture given (``LightMeterCalculatorMenu``).
    private var apertureMenu: some View {
        LightMeterCalculatorMenu(calculator: calculator, value: .aperture)
    }

    /// The shutter given (``LightMeterCalculatorMenu``).
    private var shutterMenu: some View {
        LightMeterCalculatorMenu(calculator: calculator, value: .shutter)
    }

    /// The worked-out value in large type, with the exact value under the nearest third; outside
    /// the marked series, the exact value alone.
    ///
    /// - Parameters:
    ///   - result: The result.
    ///   - control: ``ManualControl/shutter``, ``ManualControl/aperture`` or ``ManualControl/iso``.
    private func result(_ result: OtherCameraResult, of control: ManualControl) -> some View {
        let text = LightMeterText.result(result, of: control)
        return VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            Text(verbatim: ControlText.name(control))
                .font(.subheadline)
                .foregroundStyle(SecondaryText())
            Text(verbatim: text.value)
                .font(.title.weight(.semibold).monospacedDigit())
            if let exact = text.exact {
                Text("Nearest third of a stop. Exact: \(exact).", bundle: .module, comment: "Light Meter page, the group for another camera: under the worked-out value, which is rounded to the nearest third of a stop; then the exact value, such as 1/29.9 s, f/5.53 or ISO 387.")
                    .font(.footnote)
                    .foregroundStyle(SecondaryText())
            }
        }
        .accessibilityElement(children: .combine)
        .modifier(SpokenISOResult(text: text, control: control))
        .accessibilityIdentifier("lightMeterResult")
    }
}

/// The Light Meter page's Metering setting. With Manual Controls on it is the menu Manual Tools
/// has: changing it here changes it there. With them off it is the page's own, used while the page
/// is open (``LightMeterText/meteringScope``).
///
/// A view of its own, reading only the metering mode and the lens's modes: the camera reports a
/// new exposure about 30 times a second, and while the page's body read it, each report rebuilt
/// the open menu and a tap on an item was lost (the maintainer, 2026-12-22: Spot only pulsed).
struct LightMeterMeteringPicker: View {
    /// The camera model.
    let model: CameraModel

    /// Creates the setting.
    ///
    /// - Parameter model: The camera model, whose manual controls hold the metering mode.
    init(model: CameraModel) {
        self.model = model
    }

    /// The menu row.
    var body: some View {
        let manual = model.manual
        Picker(
            selection: Binding(
                get: { manual.settings.metering },
                set: { mode in Task { await model.send(.manual(.setMetering(mode))) } })
        ) {
            ForEach(manual.capabilities.meteringModes, id: \.self) { mode in
                Text(verbatim: ControlText.name(mode)).tag(mode)
            }
        } label: {
            Text("Metering", bundle: .module, comment: "Picker for how auto exposure measures the scene.")
        }
        // The chosen mode as the row's value (issue #306): the menu row otherwise reports no
        // value, so VoiceOver users and the UI tests can read which mode is in use.
        .accessibilityValue(Text(verbatim: LightMeterText.meteringValue(manual.settings.metering)))
        .accessibilityIdentifier("lightMeterMetering")
    }
}

/// Which value the group for another camera works out: Shutter, Aperture or ISO. Three segments,
/// except at the accessibility text sizes, where three segments clip "Aperture" on a 375-point
/// screen and the choice becomes a menu row, the fallback Settings uses for choice rows (5.9).
///
/// A view of its own, reading only the calculator, so a new reading doesn't rebuild it
/// (``LightMeterMeteringPicker``).
struct LightMeterCalculatePicker: View {
    /// The group's choices.
    @Bindable var calculator: LightMeterCalculator

    /// The text size, for the menu at the accessibility sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the choice.
    ///
    /// - Parameter calculator: The group's choices.
    init(calculator: LightMeterCalculator) {
        self.calculator = calculator
    }

    /// The segments, or the menu row.
    var body: some View {
        let picker = Picker(selection: $calculator.choices.calculates) {
            Text(verbatim: ControlText.name(.shutter)).tag(LightMeterCalculator.Calculated.shutter)
            Text(verbatim: ControlText.name(.aperture)).tag(LightMeterCalculator.Calculated.aperture)
            Text(verbatim: ControlText.name(.iso)).tag(LightMeterCalculator.Calculated.iso)
        } label: {
            Text("Calculate", bundle: .module, comment: "Light Meter page, the group for another camera: the choice of which value is worked out, Shutter, Aperture or ISO.")
        }
        if dynamicTypeSize.isAccessibilitySize {
            picker
                .pickerStyle(.menu)
                .accessibilityIdentifier("lightMeterCalculate")
        } else {
            picker
                .pickerStyle(.segmented)
                .accessibilityIdentifier("lightMeterCalculate")
        }
    }
}

/// A value the group for another camera is given: the film or sensor ISO, the aperture or the
/// shutter, as a menu row.
///
/// A view of its own, reading only the calculator, so a new reading doesn't rebuild its menu while
/// it is open (``LightMeterMeteringPicker``).
struct LightMeterCalculatorMenu: View {
    /// The group's choices.
    @Bindable var calculator: LightMeterCalculator

    /// Which value the menu gives: `ManualControl.iso`, `ManualControl.aperture` or
    /// `ManualControl.shutter`.
    let value: ManualControl

    /// Creates the menu.
    ///
    /// - Parameters:
    ///   - calculator: The group's choices.
    ///   - value: Which value the menu gives.
    init(calculator: LightMeterCalculator, value: ManualControl) {
        self.calculator = calculator
        self.value = value
    }

    /// The menu row.
    var body: some View {
        switch value {
        case .iso:
            Picker(selection: $calculator.choices.iso) {
                ForEach(LightMeter.otherCameraISOValues, id: \.self) { iso in
                    Text(verbatim: ControlText.value(iso, of: .iso)).tag(iso)
                }
            } label: {
                Text("Film or Sensor ISO", bundle: .module, comment: "Light Meter page, the group for another camera: picker for the ISO of the film or the other camera's sensor.")
            }
            .accessibilityIdentifier("lightMeterISO")
        case .aperture:
            Picker(selection: $calculator.choices.aperture) {
                ForEach(LightMeter.otherCameraApertureValues, id: \.self) { fNumber in
                    Text(verbatim: ControlText.value(fNumber, of: .aperture)).tag(fNumber)
                }
            } label: {
                Text(verbatim: ControlText.name(.aperture))
            }
            .accessibilityIdentifier("lightMeterAperture")
        default:
            Picker(selection: $calculator.choices.shutter) {
                ForEach(LightMeter.otherCameraShutterValues, id: \.self) { seconds in
                    Text(verbatim: MeterText.shutter(seconds)).tag(seconds)
                }
            } label: {
                Text(verbatim: ControlText.name(.shutter))
            }
            .accessibilityIdentifier("lightMeterShutter")
        }
    }
}

extension VerticalAlignment {
    /// The middle of the reading's first line, where Hold or Resume is centered.
    private enum ReadingFirstLineID: AlignmentID {
        /// Without the first line, the middle of the view.
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    /// The middle of the Light Meter reading's first line.
    static let readingFirstLine = VerticalAlignment(ReadingFirstLineID.self)
}

/// The Light Meter reading's first line ("EV 8.4", or "Too dark to meter"): clear of Hold or
/// Resume on its trailing side, at least as tall as the button, and the line the button is
/// centered on (``VerticalAlignment/readingFirstLine``).
private struct ReadingFirstLine: ViewModifier {
    /// The button's size, or zero where it isn't beside the line.
    let holdSize: CGSize

    /// The line, kept clear of the button.
    func body(content: Content) -> some View {
        content
            .frame(minHeight: holdSize.height, alignment: .leading)
            .padding(.trailing, holdSize.width > 0 ? holdSize.width + NopeSpace.s : 0)
            .alignmentGuide(.readingFirstLine) { $0[VerticalAlignment.center] }
    }
}

/// The Light Meter's reading and Hold or Resume: the button at the trailing edge, centered on the
/// reading's first line, or under the reading at the full width at the accessibility sizes.
private struct ReadingAndHoldLayout: Layout {
    /// Whether the button is under the reading.
    let isStacked: Bool

    /// The button's size: its own beside the reading, the full width under it.
    ///
    /// - Parameters:
    ///   - button: Hold or Resume.
    ///   - width: The width offered, or `nil` for any.
    /// - Returns: The size.
    private func buttonSize(_ button: LayoutSubview, width: CGFloat?) -> CGSize {
        button.sizeThatFits(isStacked ? ProposedViewSize(width: width, height: nil) : .unspecified)
    }

    /// The button's top edge, down from the reading's.
    ///
    /// - Parameters:
    ///   - reading: The reading's dimensions.
    ///   - button: The button's size.
    /// - Returns: The distance, in points.
    private func buttonTop(_ reading: ViewDimensions, button: CGSize) -> CGFloat {
        isStacked ? reading.height + NopeSpace.s : max(reading[.readingFirstLine] - button.height / 2, 0)
    }

    /// The width offered, and the height of the reading and the button.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The reading, then the button.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let reading = subviews[0].dimensions(in: ProposedViewSize(width: proposal.width, height: nil))
        let button = buttonSize(subviews[1], width: proposal.width)
        return CGSize(
            width: max(reading.width, button.width), height: max(reading.height, buttonTop(reading, button: button) + button.height))
    }

    /// Places the reading at the top and the button beside its first line, or under it.
    ///
    /// - Parameters:
    ///   - bounds: Where to place them.
    ///   - proposal: The proposed size.
    ///   - subviews: The reading, then the button.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let offered = ProposedViewSize(width: bounds.width, height: nil)
        let reading = subviews[0].dimensions(in: offered)
        let button = buttonSize(subviews[1], width: bounds.width)
        subviews[0].place(at: bounds.origin, proposal: offered)
        subviews[1].place(
            at: CGPoint(x: bounds.maxX, y: bounds.minY + buttonTop(reading, button: button)), anchor: .topTrailing,
            proposal: ProposedViewSize(button))
    }
}

/// The reading's value and "Held": on one baseline when both fit the width at their natural
/// sizes; otherwise "Held" under the value, so the word never breaks (it read "Hel" and "d"
/// between "EV 8.4" and Resume at the largest standard text size, PR 392).
private struct HeldLayout: Layout {
    /// Whether "Held" is under the value even where both fit: at the accessibility sizes.
    let isStacked: Bool
    /// The space between the two on one line.
    let spacing: CGFloat
    /// The space between the two lines.
    let lineSpacing: CGFloat

    /// Whether the views go on one line at a width.
    ///
    /// - Parameters:
    ///   - subviews: The value, and "Held" while held.
    ///   - width: The width offered, or `nil` for any.
    /// - Returns: `true` when they fit.
    private func isOneLine(_ subviews: Subviews, width: CGFloat?) -> Bool {
        guard subviews.count > 1, !isStacked else { return false }
        guard let width else { return true }
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        return widths.reduce(0, +) + spacing * CGFloat(widths.count - 1) <= width
    }

    /// The origin and size of each view, from the leading edge.
    ///
    /// - Parameters:
    ///   - subviews: The value, and "Held" while held.
    ///   - width: The width offered, or `nil` for any.
    /// - Returns: The frames.
    private func viewFrames(_ subviews: Subviews, width: CGFloat?) -> [CGRect] {
        var frames: [CGRect] = []
        if isOneLine(subviews, width: width) {
            let views = subviews.map { $0.dimensions(in: .unspecified) }
            let baseline = views.map { $0[.firstTextBaseline] }.max() ?? 0
            var x: CGFloat = 0
            for view in views {
                frames.append(CGRect(x: x, y: baseline - view[.firstTextBaseline], width: view.width, height: view.height))
                x += view.width + spacing
            }
            return frames
        }
        var y: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            frames.append(CGRect(origin: CGPoint(x: 0, y: y), size: size))
            y += size.height + lineSpacing
        }
        return frames
    }

    /// The size of the line, or of the two lines.
    ///
    /// - Parameters:
    ///   - proposal: The proposed size.
    ///   - subviews: The value, and "Held" while held.
    ///   - cache: Unused.
    /// - Returns: The size.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = viewFrames(subviews, width: proposal.width)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    /// Places the value and "Held" from the leading edge.
    ///
    /// - Parameters:
    ///   - bounds: Where to place them.
    ///   - proposal: The proposed size.
    ///   - subviews: The value, and "Held" while held.
    ///   - cache: Unused.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, viewFrames(subviews, width: proposal.width)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
}

/// The ISO result's VoiceOver reading (string 568): "ISO, 400. Nearest third of a stop. Exact:
/// ISO 387." The shown name and value would read "ISO, ISO 400", so the ISO result gets a label
/// of its own; the shutter and aperture results keep the combined reading of 1.1.0.
private struct SpokenISOResult: ViewModifier {
    /// The result's texts.
    let text: LightMeterText.Result
    /// The control worked out.
    let control: ManualControl

    /// Adds the label for the ISO result only.
    func body(content: Content) -> some View {
        if control == .iso {
            content.accessibilityLabel(Text(verbatim: LightMeterText.spokenISOResult(text)))
        } else {
            content
        }
    }
}

/// The Light Meter page's sentences and the texts made from its values.
@MainActor
enum LightMeterText {
    /// The Metering row's accessibility value: the name of the mode in use, as the menu shows it
    /// ("Center", "Spot", "Whole Frame"; issue #306).
    ///
    /// - Parameter mode: The metering mode in use.
    /// - Returns: The mode's name.
    static func meteringValue(_ mode: MeteringMode) -> String {
        ControlText.name(mode)
    }

    /// "Light Meter": the Manual Tools row, the Quick Menu's tile and the page's title.
    static var title: Text {
        Text("Light Meter", bundle: .module, comment: "Row in Manual Tools, tile in the Quick Menu, and the title of the page they open: a reflected-light meter that uses the camera's own exposure reading.")
    }

    /// What the meter measures and its limits (string 180). Honesty wording.
    static var whatThisMeasures: Text {
        Text("The light reflected from the scene, as the camera's own exposure meter reads it through the selected lens. It assumes an average scene: snow, backlight or a dark stage can mislead it. It is not an incident meter and is not calibrated against a reference. Flash isn't measured.", tableName: "Honesty", bundle: .module, comment: "Help's Light Meter topic and the Honesty screen's Light Meter entry. A reflected-light meter measures light coming from the subject; an incident meter measures light falling on it. Never claim more accuracy than this. Draft wording for the Honesty review (issue #184).")
    }

    /// The accuracy sentence (string 293) until device check 33 gives a measured number; then
    /// string 247 by the thresholds of the plan's 4.4.
    static var accuracy: Text {
        Text("Readings are approximate.", tableName: "Honesty", bundle: .module, comment: "Help's Light Meter topic and the Honesty screen's Light Meter entry: the accuracy sentence. No number until the readings are checked against a reference meter. Draft wording for the Honesty review (issue #184).")
    }

    /// "Too dark to meter" (string 182). Honesty wording.
    static var tooDark: Text {
        Text(verbatim: tooDarkWords)
    }

    /// "Too dark to meter" as words, also spoken after the spot moves into a scene too dark.
    static var tooDarkWords: String {
        String(localized: "Too dark to meter", table: "Honesty", bundle: .module, comment: "Light Meter page, in place of the exposure value: the camera is at its brightest exposure and the scene is darker still, so there is no reading. Draft wording for the Honesty review (issue #184).")
    }

    /// "Too bright to meter" (string 182). Honesty wording.
    static var tooBright: Text {
        Text(verbatim: tooBrightWords)
    }

    /// "Too bright to meter" as words, also spoken after the spot moves into a scene too bright.
    static var tooBrightWords: String {
        String(localized: "Too bright to meter", table: "Honesty", bundle: .module, comment: "Light Meter page, in place of the exposure value: the camera is at its darkest exposure and the scene is brighter still, so there is no reading. Draft wording for the Honesty review (issue #184).")
    }

    /// Under Metering with Manual Controls off (issue #245; design 22, owner decision of
    /// 2026-12-09): the choice applies only while the page is open, a photo taken meanwhile is
    /// exposed for it, and the camera meters at Center again when the page closes. Honesty
    /// wording, a draft for the Honesty review.
    static var meteringScope: Text {
        let center = ControlText.name(.center)
        return Text("Manual Controls are off, so this is used only while the Light Meter is open. A photo taken while it is open is exposed for the area metered here. When the Light Meter closes, the camera meters at \(center) again.", tableName: "Honesty", bundle: .module, comment: "Light Meter page, footer under Metering, shown only while Manual Controls are off. \"This\" is the Metering choice above it, which the camera uses only while the Light Meter page is open; closing the page returns the camera to the Center metering mode. The placeholder is the name of that mode (Metering: Center), translated with the mode's own string. Never claim more than the English. Draft wording for the Honesty review (issue #245). Honesty wording: a fluent speaker must review every translation before release.")
    }

    /// "Tap the picture to move the spot." (string 508), under the picture while the spot can
    /// move.
    static var spotHint: Text {
        Text("Tap the picture to move the spot.", bundle: .module, comment: "Light Meter page, under the picture, shown only while Metering is Spot. \"The spot\" is the small square the camera meters.")
    }

    /// "Metering Spot" (string 509): the picture's name as an adjustable element, in Spot.
    static var spotName: Text {
        Text("Metering Spot", bundle: .module, comment: "Light Meter page, VoiceOver: name of the Light Meter's picture as an adjustable element, in Spot. Swipe up or down to move the spot.")
    }

    /// Where the spot is (strings 510): one of nine positions in the picture, not reading
    /// directions, so they are not mirrored right to left. Keyed apart from the metering mode
    /// "Center", which is another meaning of the same word.
    ///
    /// - Parameter place: The place.
    static func place(_ place: MeteringSpotPlace) -> Text {
        Text(verbatim: placeWords(place))
    }

    /// The place's words.
    ///
    /// - Parameter place: The place.
    static func placeWords(_ place: MeteringSpotPlace) -> String {
        switch place {
        case .topLeft:
            String(localized: "Metering spot place: top left", defaultValue: "Top left", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the top-left part of the picture. A position in the picture, not a reading direction; do not mirror it for right-to-left languages.")
        case .top:
            String(localized: "Metering spot place: top", defaultValue: "Top", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the top middle part of the picture. A position in the picture, not a reading direction.")
        case .topRight:
            String(localized: "Metering spot place: top right", defaultValue: "Top right", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the top-right part of the picture. A position in the picture, not a reading direction; do not mirror it for right-to-left languages.")
        case .left:
            String(localized: "Metering spot place: left", defaultValue: "Left", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the middle of the picture's left side. A position in the picture, not a reading direction; do not mirror it for right-to-left languages.")
        case .center:
            String(localized: "Metering spot place: center", defaultValue: "Center", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the middle of the picture. A position in the picture.")
        case .right:
            String(localized: "Metering spot place: right", defaultValue: "Right", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the middle of the picture's right side. A position in the picture, not a reading direction; do not mirror it for right-to-left languages.")
        case .bottomLeft:
            String(localized: "Metering spot place: bottom left", defaultValue: "Bottom left", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the bottom-left part of the picture. A position in the picture, not a reading direction; do not mirror it for right-to-left languages.")
        case .bottom:
            String(localized: "Metering spot place: bottom", defaultValue: "Bottom", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the bottom middle part of the picture. A position in the picture, not a reading direction.")
        case .bottomRight:
            String(localized: "Metering spot place: bottom right", defaultValue: "Bottom right", bundle: .module, comment: "Light Meter page, VoiceOver value: the metering spot is in the bottom-right part of the picture. A position in the picture, not a reading direction; do not mirror it for right-to-left languages.")
        }
    }

    /// Why there is no number out of range (string 182), the words of the out-of-range note
    /// line. Honesty wording.
    static var endOfRange: String {
        String(localized: "The meter is at the end of its range, so no value is shown.", table: "Honesty", bundle: .module, comment: "Light Meter page, under Too dark to meter or Too bright to meter. Draft wording for the Honesty review (issue #184).")
    }

    /// The values the camera uses now: "1/250 s · ISO 400 · +1.3".
    ///
    /// - Parameter reading: The reading.
    static func now(_ reading: MeterReading) -> String {
        let shutter = MeterText.shutter(reading.shutter)
        let iso = ControlText.value(reading.iso, of: .iso)
        let offset = MeterText.number(reading.offset)
        return String(localized: "\(shutter) · ISO \(iso) · \(offset)", bundle: .module, comment: "Light Meter page, For This Photo, the Now row: the shutter time, the ISO and how far the exposure is from the meter in stops, such as 1/250 s · ISO 400 · +1.3.")
    }

    /// The texts of a worked-out value for another camera.
    struct Result: Equatable {
        /// The value in large type: the nearest third, or the exact value outside the series, such
        /// as "1/30 s", "f/16", or for ISO the number alone, "400" or "12".
        let value: String
        /// The exact value shown under the nearest third, such as "1/29.9 s", "f/5.53" or
        /// "ISO 387", or `nil` outside the series, where the value is the exact one.
        let exact: String?
        /// The value's number alone, for the ISO result's spoken form ("400").
        let number: String

        /// Creates the texts of a worked-out value.
        ///
        /// - Parameters:
        ///   - value: The value in large type.
        ///   - exact: The exact value under it, or `nil` outside the series.
        ///   - number: The value's number alone.
        init(value: String, exact: String?, number: String) {
            self.value = value
            self.exact = exact
            self.number = number
        }
    }

    /// The texts of a worked-out value (`docs/plans/1.2.0-developer-base.md`, 5.9): the nearest
    /// third with the exact value under it, or outside the marked series the exact value alone
    /// (decision 191 (a)).
    ///
    /// - Parameters:
    ///   - result: The result.
    ///   - control: `ManualControl.shutter`, `.aperture` or `.iso`.
    /// - Returns: The texts.
    static func result(_ result: OtherCameraResult, of control: ManualControl) -> Result {
        let exact: String
        let exactNumber: String
        switch control {
        case .shutter:
            exact = MeterText.exactShutter(result.exact)
            exactNumber = exact
        case .aperture:
            exact = MeterText.exactAperture(result.exact)
            exactNumber = exact
        default:
            exactNumber = MeterText.exactISONumber(result.exact)
            exact = MeterText.iso(exactNumber)
        }
        // The ISO result's large value is the number alone: the "ISO" label above it already
        // names it (the maintainer, 2026-12-22), as "1/30 s" sits under "Shutter".
        guard let nearest = result.nearestThird else {
            return Result(value: control == .iso ? exactNumber : exact, exact: nil, number: exactNumber)
        }
        let number = ControlText.value(nearest, of: control)
        let value = control == .iso ? number : MeterText.value(nearest, of: control)
        return Result(value: value, exact: exact, number: number)
    }

    /// The ISO result as VoiceOver reads it (string 568): "ISO, 400. Nearest third of a stop.
    /// Exact: ISO 387.", or outside 25 to 6400 "ISO, 12.".
    ///
    /// - Parameter result: The ISO result's texts.
    /// - Returns: The reading.
    static func spokenISOResult(_ result: Result) -> String {
        let number = result.number
        guard let exact = result.exact else {
            return String(localized: "ISO, \(number).", bundle: .module, comment: "VoiceOver, Light Meter page, the group for another camera: the ISO worked out, outside the marked ISO 25 to 6400, so the exact value alone, such as ISO, 12. Keep ISO as it is.")
        }
        return String(localized: "ISO, \(number). Nearest third of a stop. Exact: \(exact).", bundle: .module, comment: "VoiceOver, Light Meter page, the group for another camera: the ISO worked out, rounded to the nearest third of a stop, then the exact value, such as ISO, 400. Nearest third of a stop. Exact: ISO 387. Keep ISO as it is.")
    }

    /// A suggestion's line: the changed value first, with the value kept, such as "1/640 s at
    /// ISO 400" or "ISO 160 at 1/250 s".
    ///
    /// - Parameters:
    ///   - suggestion: The suggestion.
    ///   - reading: The reading it comes from.
    static func suggestion(_ suggestion: MeterSuggestion, reading: MeterReading) -> String {
        let shutter = MeterText.shutter(reading.shutter)
        let iso = ControlText.value(reading.iso, of: .iso)
        switch suggestion.control {
        case .shutter:
            let value = MeterText.shutter(suggestion.value)
            return String(localized: "\(value) at ISO \(iso)", bundle: .module, comment: "Light Meter page, For This Photo: a suggested shutter time, with the ISO kept, such as 1/640 s at ISO 400.")
        case .iso:
            let value = ControlText.value(suggestion.value, of: .iso)
            return String(localized: "ISO \(value) at \(shutter)", bundle: .module, comment: "Light Meter page, For This Photo: a suggested ISO, with the shutter time kept, such as ISO 160 at 1/250 s.")
        default:
            let value = ControlText.value(suggestion.value, of: .aperture)
            return String(localized: "\(value) at \(shutter) · ISO \(iso)", bundle: .module, comment: "Light Meter page, For This Photo: a suggested aperture, with the shutter time and ISO kept, such as f/2.8 at 1/250 s · ISO 400.")
        }
    }

    /// Use's VoiceOver name, with the value spoken in full: "Use 1/640 second".
    ///
    /// - Parameter suggestion: The suggestion.
    static func use(_ suggestion: MeterSuggestion) -> String {
        let value = MeterText.spokenValue(suggestion.value, of: suggestion.control)
        return String(localized: "Use \(value)", bundle: .module, comment: "VoiceOver name of a Use button on the Light Meter page: sets the suggested value, spoken in full, such as Use 1/640 second or Use ISO 160.")
    }
}

/// Makes the live viewfinder from the camera's preview source, for the Light Meter page's
/// picture (issue #184). ``CameraScreen`` provides its own viewfinder here.
struct LivePicture {
    /// Makes the viewfinder.
    let make: (any CameraPreviewSource) -> AnyView

    /// Creates the viewfinder maker.
    ///
    /// - Parameter make: Makes the viewfinder.
    init(make: @escaping (any CameraPreviewSource) -> AnyView) {
        self.make = make
    }
}

extension EnvironmentValues {
    /// The camera screen's live viewfinder, for the Light Meter page; `nil` elsewhere.
    @Entry var livePicture: LivePicture?
}

/// The outline of the metered area over the Light Meter page's picture (`MeteredArea`): the
/// picture's edge for Whole Frame, or a square at the point the camera meters. The square shows
/// where, not how large: iOS does not report the size of its default region, and Spot, the
/// smallest region the lens allows, is drawn smaller than Center only to tell them apart.
struct MeteredAreaOutline: View {
    /// Where the camera meters, or `nil` before the lens is known.
    let area: MeteredArea?

    /// Creates the outline.
    ///
    /// - Parameter area: Where the camera meters, or `nil` before the lens is known.
    init(area: MeteredArea?) {
        self.area = area
    }

    /// The square's side as a share of the picture's shorter side.
    static func side(isSmallest: Bool) -> CGFloat { isSmallest ? 0.12 : 0.24 }

    /// Where the square's center is drawn: the point, moved so that the whole square is inside
    /// the picture.
    ///
    /// - Parameters:
    ///   - point: Where the camera meters, 0 to 1 across and down.
    ///   - side: The square's side, in points.
    ///   - size: The picture's size, in points.
    /// - Returns: The center, in points.
    static func limited(_ point: FramePoint, side: CGFloat, in size: CGSize) -> CGPoint {
        guard size.width > 0, size.height > 0 else { return .zero }
        let fitted = point.limited(toFitWidth: side / size.width, height: side / size.height)
        return CGPoint(x: fitted.x * size.width, y: fitted.y * size.height)
    }

    /// The outline, white with a dark edge so it shows on any scene.
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            switch area {
            case .wholeFrame:
                Rectangle()
                    .strokeBorder(NopeColor.pictureGuide, lineWidth: NopeSize.guideOutline)
                    .padding(NopeSpace.xs)
            case .region(let point, let isSmallest):
                let side = min(size.width, size.height) * Self.side(isSmallest: isSmallest)
                // The whole square stays inside the picture at an edge or a corner (design 20,
                // "Edges"); the camera's region is limited the same way.
                let center = Self.limited(point, side: side, in: size)
                Rectangle()
                    .stroke(NopeColor.pictureGuide, lineWidth: NopeSize.guideOutline)
                    .frame(width: side, height: side)
                    .position(x: center.x, y: center.y)
            case nil:
                EmptyView()
            }
        }
        .shadow(color: NopeColor.pictureGuideEdge.opacity(0.7), radius: 1)
        .allowsHitTesting(false)
    }
}
