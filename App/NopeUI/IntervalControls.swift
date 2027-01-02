import NopeCore
import SwiftUI

/// The interval, and the number of photos or the time, of interval shooting (issue #48), with the
/// start delay (issue #213), the estimate and Start or Stop: one section, shown in Interval
/// Settings (``IntervalSheet``). The drive strip and its card are the one home of Interval; Pro
/// Tools has no Interval section (docs/design/BUILD-SPEC.md, 3.4).
///
/// A series works in full auto and with manual controls on; `NopeCore` holds the series
/// (`ManualControlsModel.interval` and `ManualControlIntent.startInterval`).
struct IntervalSection: View {
    /// The camera model.
    let model: CameraModel

    /// Runs after Start, such as closing the sheet so the series can be seen.
    let didStart: () -> Void

    /// Creates the section.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - didStart: Runs after Start.
    init(model: CameraModel, didStart: @escaping () -> Void) {
        self.model = model
        self.didStart = didStart
    }

    /// The manual controls model, which holds the series.
    private var manual: ManualControlsModel { model.manual }

    /// The settings in use.
    private var settings: IntervalSettings { manual.interval }

    /// Whether a series runs: every row but Stop is disabled, so the options of a running series
    /// don't change under it.
    private var isRunning: Bool { manual.intervalProgress != nil }

    /// The pickers and the button, with the honesty footer.
    var body: some View {
        // No title row: the sheet's title says "Interval Shooting", and Stop After takes the row
        // the title had, so the form for a number of photos is no taller than before.
        Section {
            Group {
                Picker(selection: Binding(get: { settings.interval }, set: { send(.setInterval(settings.with(interval: $0))) })) {
                    // The listed values, plus the one in use when Siri, Shortcuts or a preset set
                    // another, so the picker never shows a blank selection.
                    ForEach(settings.intervalChoices(model.driveOptions), id: \.self) { seconds in
                        Text(verbatim: Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated)))
                            .tag(seconds)
                    }
                } label: {
                    Text("Interval", bundle: .module, comment: "Picker for the time between photos in interval shooting.")
                        .nopeRowLabel()
                }
                stopAfterPicker
                switch settings.stopAfter {
                case .numberOfPhotos: countPicker
                case .time: timeRows
                }
                startDelayPicker
            }
            .disabled(isRunning)
            if settings.showsEstimate, let estimate = model.intervalEstimate {
                IntervalEstimateLine(estimate: estimate, checksStorage: settings.checksStorage)
            }
            startOrStop
        } footer: {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                if manual.intervalProgress == nil, let blocker = model.intervalBlocker, let reason = Self.reason(blocker) {
                    reason
                }
                Text(verbatim: Self.scheduleSentence(settings, shutterIsLonger: manual.isShutterLongerThanInterval))
                    .accessibilityIdentifier("IntervalSchedule")
                if settings.stopAfter == .time {
                    Text(
                        "The time keeps running while the series is paused, so the series ends on time.", bundle: .module,
                        comment: "Explains interval shooting that stops after a time: if the app leaves the screen or the camera is interrupted, the time still counts, and the series ends at the time it would have ended. Keep \"nope.\" unchanged if used.")
                }
                Text(
                    "Each photo is separate. Nothing is combined. Keep Photivra Nope Camera open while the series runs.", tableName: "Honesty",
                    bundle: .module,
                    comment: "Explains interval shooting. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English.")
                Text(
                    "Each photo is taken in full auto, or with your manual settings while Manual Controls are on.",
                    bundle: .module,
                    comment: "Explains which exposure the photos of an interval series use. \"Manual Controls\" is the option's name in Settings.")
            }
        }
    }

    /// Number of Photos or Time, on a page of its own, as in Astro Settings: as a menu, the
    /// value "Number of Photos" was cut off at the accessibility text sizes, and the audit found
    /// the text under it didn't follow Dynamic Type at the default size. The row pushes its own
    /// page (``SettingsChoiceRow``), as Start Delay does, so the page takes ``SwiftUICore/View/nightBarBack()``:
    /// a picker in the navigation link style pushes a system page whose back button stays
    /// outside Night Mode's red (1.1 bug list, item 35).
    private var stopAfterPicker: some View {
        SettingsChoiceRow(
            title: Text("Stop After", bundle: .module, comment: "Picker for what ends an interval series: a number of photos, or a time."),
            selection: Binding(get: { settings.stopAfter }, set: { send(.setInterval(settings.with(stopAfter: $0))) }),
            choices: [IntervalSettings.StopAfter.allCases.map { $0 }], page: .pushedByRow(notes: [])
        ) { stopAfter in
            Self.name(of: stopAfter)
        }
        .accessibilityIdentifier("IntervalStopAfter")
    }

    /// Start Delay (issue #213; strings 307 and 309): Off, 3 or 10 seconds, on a page of its own
    /// as Astro's start delay, with its explanation under the name: a choice row (issue #220).
    private var startDelayPicker: some View {
        SettingsChoiceRow(
            title: IntervalOptionsText.startDelay,
            selection: Binding(get: { settings.startDelay }, set: { send(.setInterval(settings.with(startDelay: $0))) }),
            choices: [[SelfTimerDelay?.none] + SelfTimerDelay.allCases.map { SelfTimerDelay?.some($0) }],
            details: [IntervalOptionsText.startDelayExplanation], page: .pushedByRow(notes: [])
        ) { delay in
            if let delay {
                Text(verbatim: DriveText.spokenSeconds(delay.seconds))
            } else {
                IntervalOptionsText.noStartDelay
            }
        }
        .accessibilityIdentifier("IntervalStartDelay")
    }

    /// The number of photos, for a series that stops after a number of photos.
    private var countPicker: some View {
        Picker(selection: Binding(get: { settings.count }, set: { send(.setInterval(settings.with(count: $0))) })) {
            ForEach(settings.countChoices(model.driveOptions), id: \.self) { count in
                Text(verbatim: count.formatted()).tag(count)
            }
        } label: {
            Text("Photos", bundle: .module, comment: "Picker for how many photos an interval series takes.")
                .nopeRowLabel()
        }
    }

    /// The hours and minutes of a series that stops after a time, and the most photos it can take.
    @ViewBuilder private var timeRows: some View {
        Picker(
            selection: Binding(
                get: { settings.durationHours },
                set: { send(.setInterval(settings.with(hours: $0, minutes: settings.durationMinutes))) })
        ) {
            ForEach(IntervalSettings.listedHours, id: \.self) { hours in
                Text(verbatim: hours.formatted()).tag(hours)
            }
        } label: {
            Text("Hours", bundle: .module, comment: "Picker for the whole hours of the time an interval series runs before it stops.")
                .nopeRowLabel()
        }
        Picker(
            selection: Binding(
                get: { settings.durationMinutes },
                set: { send(.setInterval(settings.with(hours: settings.durationHours, minutes: $0))) })
        ) {
            ForEach(IntervalSettings.listedMinutes, id: \.self) { minutes in
                Text(verbatim: minutes.formatted()).tag(minutes)
            }
        } label: {
            Text("Minutes", bundle: .module, comment: "Picker for the minutes, past the whole hours, of the time an interval series runs before it stops.")
                .nopeRowLabel()
        }
        if settings.isIntervalShorterThanTime {
            // A plain row rather than LabeledContent, whose label the audit found doesn't fully
            // follow Dynamic Type in this form.
            HStack(alignment: .firstTextBaseline, spacing: NopeSpace.s) {
                Text("Photos", bundle: .module, comment: "Picker for how many photos an interval series takes.")
                Spacer(minLength: NopeSpace.s)
                Text("At most \(settings.maximumPhotoCount)", bundle: .module, comment: "The most photos an interval series that stops after a time can take: one at the start and one each interval after, while the next start is before the time is up. A photo that takes longer than the interval delays the ones after it, so it can take fewer. The number is a count of photos, at least 2.")
                    // The primary color: the secondary one failed the contrast audit in night mode.
                    .multilineTextAlignment(.trailing)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("IntervalPhotoEstimate")
        }
    }

    /// Start, or Stop while a series runs.
    @ViewBuilder private var startOrStop: some View {
        if manual.intervalProgress == nil {
            // The disabled color while a series can't start (issue #142).
            NopeRowActionButton(isEnabled: model.canCapture && model.intervalBlocker == nil) {
                send(.startInterval)
                didStart()
            } label: {
                Text("Start", bundle: .module, comment: "Button that starts interval shooting.")
            }
        } else if NopeColor.isStandardTheme {
            Button(role: .destructive) {
                send(.stopInterval)
            } label: {
                Text("Stop", bundle: .module, comment: "Button that stops interval shooting.")
            }
        } else {
            // In a theme other than Standard, Stop is the filled mark, as on the camera's card
            // (design 13.11): the system's red can't be relied on over the theme's row.
            Button {
                send(.stopInterval)
            } label: {
                Text("Stop", bundle: .module, comment: "Button that stops interval shooting.")
            }
            .buttonStyle(NopeCapsuleStyle(role: .destructive, isCompact: true))
        }
    }

    /// The name of what ends a series, in the Stop After picker.
    ///
    /// - Parameter stopAfter: What ends the series.
    /// - Returns: "Number of Photos" or "Time".
    static func name(of stopAfter: IntervalSettings.StopAfter) -> Text {
        switch stopAfter {
        case .numberOfPhotos:
            Text("Number of Photos", bundle: .module, comment: "Choice of the Stop After picker of interval shooting: the series stops once it has taken the chosen number of photos.")
        case .time:
            Text("Time", bundle: .module, comment: "Choice of the Stop After picker of interval shooting: the series stops once the chosen hours and minutes have passed.")
        }
    }

    /// The sentence under the rows that says how the photos are spaced: start to start
    /// (issue #123). "Takes 10 photos, starting one every 10 seconds.", or for a series that stops
    /// after a time, "Takes photos for 1 hour, starting one every 10 seconds.". When the shutter
    /// set by hand is longer than the interval, the app knows before the series starts that the
    /// photos can't keep to it, and says so instead (decision 10 of the 1.0.0 plan).
    ///
    /// - Parameters:
    ///   - settings: The series.
    ///   - shutterIsLonger: Whether the manual shutter time is longer than the interval
    ///     (`ManualControlsModel.isShutterLongerThanInterval`).
    /// - Returns: The sentence.
    static func scheduleSentence(_ settings: IntervalSettings, shutterIsLonger: Bool) -> String {
        if shutterIsLonger {
            return String(
                localized: "The shutter time is longer than the interval, so photos follow one another.", table: "Honesty",
                bundle: .module,
                comment: "Under the rows of Interval Shooting, before a series starts, when the shutter time set by hand is longer than the time between photo starts: each photo starts as soon as the one before it is saved, so the photos can't keep to the interval. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        }
        let interval = ModeCardText.spokenDuration(settings.interval)
        switch settings.stopAfter {
        case .numberOfPhotos:
            return String(
                localized: "Takes \(settings.count) photos, starting one every \(interval).", table: "Honesty", bundle: .module,
                comment: "Under the rows of Interval Shooting: how the series' photos are spaced. Each photo starts one interval after the last one started, however long a photo takes to be taken and saved. The number is a count of photos, at least 2; the placeholder is a duration formatted by the system, such as \"10 seconds\". Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        case .time:
            return String(
                localized: "Takes photos for \(ModeCardText.spokenDuration(settings.duration)), starting one every \(interval).",
                table: "Honesty", bundle: .module,
                comment: "Under the rows of Interval Shooting, for a series that stops after a time: how long it runs and how its photos are spaced. Each photo starts one interval after the last one started. Both placeholders are durations formatted by the system, such as \"1 hour, 30 minutes\" and \"10 seconds\". Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        }
    }

    /// Why Start is unavailable, said beside the disabled button, or `nil` while Astro is on:
    /// Interval Shooting then shows Astro's settings, with no Start (issue #214).
    ///
    /// - Parameter blocker: Why a series can't start now.
    /// - Returns: The sentence, or `nil`.
    static func reason(_ blocker: IntervalBlocker) -> Text? {
        switch blocker {
        case .astroIsOn:
            nil
        case .driveIsBusy:
            Text("Interval shooting can start when the self-timer or burst ends.", bundle: .module, comment: "Shown under the disabled Start button of interval shooting while the self-timer counts down or a burst runs.")
        case .intervalNotShorterThanTime:
            ModeCardText.intervalNotShorterThanTime
        }
    }

    /// Sends a manual intent.
    ///
    /// - Parameter intent: The intent.
    private func send(_ intent: ManualControlIntent) {
        Task { await model.send(.manual(intent)) }
    }
}

/// The options a series checks while it runs (issue #213; docs/design/release-1.1.md, section
/// 44): During the Series, with Stop When Battery Is Low and Check Storage Before Each Photo where
/// the device's status can be read (not in the Lock Screen camera), and Retake Interrupted Photos;
/// then In This Sheet, with Show Estimate. Each is a switch with its explanation under its name,
/// disabled while a series runs.
struct IntervalOptionsSections: View {
    /// The camera model.
    let model: CameraModel

    /// Creates the sections.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The settings in use.
    private var settings: IntervalSettings { model.manual.interval }

    /// Whether the battery and the storage can be read (``DeviceStatus/canRead``): the two tests
    /// and the estimate are offered only then (AGENTS.md, "Progressive enhancement").
    private var canReadStatus: Bool { model.deviceStatus.canRead }

    /// The two sections.
    var body: some View {
        Group {
            Section {
                if canReadStatus {
                    toggle(
                        \.stopsOnLowBattery, title: IntervalOptionsText.stopOnLowBattery,
                        explanation: IntervalOptionsText.stopOnLowBatteryExplanation(level: model.timingOptions.seriesStopBatteryLevel), id: "IntervalStopsOnLowBattery")
                    toggle(
                        \.checksStorage, title: IntervalOptionsText.checkStorage,
                        explanation: IntervalOptionsText.checkStorageExplanation, id: "IntervalChecksStorage")
                }
                toggle(
                    \.retakesInterruptedPhotos, title: IntervalOptionsText.retake,
                    explanation: IntervalOptionsText.retakeExplanation, id: "IntervalRetakes")
            } header: {
                IntervalOptionsText.duringTheSeries
            }
            if canReadStatus {
                Section {
                    toggle(\.showsEstimate, title: IntervalOptionsText.showEstimate, explanation: nil, id: "IntervalShowsEstimate")
                } header: {
                    IntervalOptionsText.inThisSheet
                }
            }
        }
        .disabled(model.manual.intervalProgress != nil)
    }

    /// One option's switch.
    ///
    /// - Parameters:
    ///   - option: The option.
    ///   - title: Its name.
    ///   - explanation: Its explanation, or `nil` for none.
    ///   - id: Its accessibility identifier, for the UI tests.
    @ViewBuilder
    private func toggle(
        _ option: WritableKeyPath<IntervalSettings, Bool>, title: Text, explanation: Text?, id: String
    ) -> some View {
        let isOn = Binding(
            get: { settings[keyPath: option] },
            set: { value in
                var next = settings
                next[keyPath: option] = value
                send(.setInterval(next))
            })
        Group {
            if let explanation {
                ExplainedToggle(isOn: isOn, title: title, explanation: explanation)
            } else {
                Toggle(isOn: isOn) { title.nopeRowLabel() }
            }
        }
        .accessibilityIdentifier(id)
    }

    /// Sends a manual intent.
    ///
    /// - Parameter intent: The intent.
    private func send(_ intent: ManualControlIntent) {
        let model = model
        Task { await model.send(.manual(intent)) }
    }
}

/// The estimate above Start (issue #213; strings 317 and 318): the least time a counted series
/// runs, or the most photos a timed series takes, and the most storage it can need; when not every
/// photo fits in the free storage now, a second sentence in the warning style, with its symbol.
/// One element for VoiceOver.
struct IntervalEstimateLine: View {
    /// The estimate.
    let estimate: IntervalEstimate

    /// Whether the series stops before a photo that might not fit.
    let checksStorage: Bool

    /// Creates the line.
    ///
    /// - Parameters:
    ///   - estimate: The estimate.
    ///   - checksStorage: Whether the series checks the storage before each photo.
    init(estimate: IntervalEstimate, checksStorage: Bool) {
        self.estimate = estimate
        self.checksStorage = checksStorage
    }

    /// The line.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            Text(verbatim: IntervalOptionsText.estimate(estimate))
                .fixedSize(horizontal: false, vertical: true)
            // The storage limit is a note line with the warning mark (issue #221, form 6).
            if !estimate.fits {
                NoticeLine(
                    severity: .warning,
                    sentence: IntervalOptionsText.photosThatFit(estimate.photosThatFit, checksStorage: checksStorage))
            }
        }
        .font(.footnote)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("IntervalEstimate")
    }
}

/// The words of Interval's options (issue #213; docs/design/release-1.1.md, section 49, strings
/// 307 to 318). The claims of what the options do are in the Honesty table.
@MainActor
enum IntervalOptionsText {
    /// "Start Delay" (string 307), the label Astro's settings use.
    static var startDelay: Text {
        Text(String(localized: "Interval: Start Delay", defaultValue: "Start Delay", bundle: .module, comment: "Picker in Interval Shooting: a countdown before the first photo of a series, and again when a paused series continues, so touching the phone doesn't shake the photo (issue #213). The same label as the night sky helper's start delay."))
    }

    /// The start delay's explanation (string 309).
    static var startDelayExplanation: Text {
        Text("Counts down before the first photo, and again when a paused series continues.", bundle: .module, comment: "Explanation under the Start Delay picker of Interval Shooting (issue #213).")
    }

    /// "Off": no start delay (string 309).
    static var noStartDelay: Text {
        Text(String(localized: "Interval start delay: Off", defaultValue: "Off", bundle: .module, comment: "Choice of the Start Delay picker of Interval Shooting: no countdown before the first photo (issue #213)."))
    }

    /// "During the Series" (string 308).
    static var duringTheSeries: Text {
        Text("During the Series", bundle: .module, comment: "Section header in Interval Shooting: the options a series checks while it runs (issue #213).")
    }

    /// "In This Sheet" (string 308).
    static var inThisSheet: Text {
        Text("In This Sheet", bundle: .module, comment: "Section header in Interval Shooting: options that change only what the sheet shows, such as the estimate (issue #213).")
    }

    /// "Stop When Battery Is Low" (string 310).
    static var stopOnLowBattery: Text {
        Text("Stop When Battery Is Low", bundle: .module, comment: "Switch in Interval Shooting: the series stops before the next photo when the battery is nearly empty and not charging (issue #213).")
    }

    /// Its explanation (string 311), with the level the series tests, read from the app's
    /// configuration (`TimingOptions.seriesStopBatteryLevel`) so the number isn't typed twice.
    ///
    /// - Parameter level: The charge a series stops at, from 0 to 1.
    /// - Returns: The explanation.
    static func stopOnLowBatteryExplanation(level: Double) -> Text {
        Text(
            "Stops the series before the next photo when the battery is at \(level.formatted(.percent)) or less and not charging.",
            tableName: "Honesty", bundle: .module,
            comment: "Explanation of the Stop When Battery Is Low switch in Interval Shooting (issue #213). The placeholder is the battery level formatted as a percentage, such as 10%. Must not claim more than the English.")
    }

    /// "Check Storage Before Each Photo" (string 312).
    static var checkStorage: Text {
        Text("Check Storage Before Each Photo", bundle: .module, comment: "Switch in Interval Shooting: the series stops before a photo that might not fit in the free storage (issue #213).")
    }

    /// Its explanation (string 313).
    static var checkStorageExplanation: Text {
        Text(
            "Stops the series before a photo that might not fit. Off: a photo that doesn't fit isn't saved, and the series ends there.",
            tableName: "Honesty", bundle: .module,
            comment: "Explanation of the Check Storage Before Each Photo switch in Interval Shooting (issue #213). \"Might\": the test uses an upper estimate of a photo's size. Must not claim more than the English.")
    }

    /// "Retake Interrupted Photos" (string 314).
    static var retake: Text {
        Text("Retake Interrupted Photos", bundle: .module, comment: "Switch in Interval Shooting: a photo cut short by a pause is taken again when the series continues (issue #213).")
    }

    /// Its explanation (string 315).
    static var retakeExplanation: Text {
        Text(
            "A photo cut short by a call, or by leaving the app, is taken again when the series continues. Off: it is skipped and counted as missed.",
            tableName: "Honesty", bundle: .module,
            comment: "Explanation of the Retake Interrupted Photos switch in Interval Shooting (issue #213). Must not claim more than the English.")
    }

    /// "Show Estimate" (string 316).
    static var showEstimate: Text {
        Text("Show Estimate", bundle: .module, comment: "Switch in Interval Shooting: shows the line with the series' time and the storage it can need (issue #213).")
    }

    /// The estimate's first sentence (strings 317 and 318): "Runs for at least 1 minute, 30
    /// seconds. Needs up to 486 MB of storage.", or for a series that stops after a time, "Takes
    /// at most 360 photos. Needs up to 8.7 GB of storage.".
    ///
    /// - Parameter estimate: The estimate.
    static func estimate(_ estimate: IntervalEstimate) -> String {
        let bytes = estimate.bytes.formatted(.byteCount(style: .file))
        switch estimate.stopAfter {
        case .numberOfPhotos:
            return String(
                localized: "Runs for at least \(ModeCardText.spokenDuration(estimate.leastSeconds)). Needs up to \(bytes) of storage.",
                table: "Honesty", bundle: .module,
                comment: "The estimate in Interval Shooting, for a series that stops after a number of photos (issue #213): the least time it runs (the interval times one less than the count; longer if a photo takes longer than the interval) and the most storage its photos can take. The placeholders are a duration and a size formatted by the system, such as \"1 minute, 30 seconds\" and \"486 MB\". Must not claim more than the English.")
        case .time:
            return String(
                localized: "Takes at most \(estimate.photoCount) photos. Needs up to \(bytes) of storage.", table: "Honesty",
                bundle: .module,
                comment: "The estimate in Interval Shooting, for a series that stops after a time (issue #213): the most photos it can take, and the most storage they can take. The number is a count of photos; the placeholder is a size formatted by the system, such as \"8.7 GB\". Must not claim more than the English.")
        }
    }

    /// The estimate's second sentence when not every photo fits in the free storage now (string
    /// 318).
    ///
    /// - Parameters:
    ///   - count: How many photos fit now.
    ///   - checksStorage: Whether the series stops there (Check Storage Before Each Photo).
    static func photosThatFit(_ count: Int, checksStorage: Bool) -> String {
        if checksStorage {
            String(
                localized: "About \(count) photos fit in the free storage now. The series stops there.", table: "Honesty",
                bundle: .module,
                comment: "Warning under the estimate in Interval Shooting when not every photo of the series fits in the free storage, with Check Storage Before Each Photo on: the series stops before the photo that wouldn't fit (issue #213). The number is a count of photos, an estimate. Must not claim more than the English.")
        } else {
            String(
                localized: "About \(count) photos fit in the free storage now.", table: "Honesty", bundle: .module,
                comment: "Warning under the estimate in Interval Shooting when not every photo of the series fits in the free storage, with Check Storage Before Each Photo off (issue #213). The number is a count of photos, an estimate. Must not claim more than the English.")
        }
    }

    /// Astro's explanation in Interval Shooting (string 323).
    static var astroExplanation: Text {
        Text("Long exposures for the night sky, taken back to back.", bundle: .module, comment: "Explanation of the Astro switch in Interval Shooting: the night sky helper takes long exposures one after another (issue #214). Astro is the helper's name on the camera.")
    }

    /// Why the Astro switch is disabled, or `nil` while it can be used (string 323 and the
    /// pattern of the "can start when" sentences).
    ///
    /// - Parameter model: The camera model.
    static func astroReason(_ model: CameraModel) -> Text? {
        if model.manual.intervalProgress != nil {
            return Text("Astro can be turned on when the series ends.", bundle: .module, comment: "Shown under the disabled Astro switch of Interval Shooting while an interval series runs (issue #214). Astro is the night sky helper's name on the camera.")
        }
        if model.astro.isOn, model.astro.isRunning || model.drive.countdown.isRunning {
            return Text("Astro can be turned off when the frames end.", bundle: .module, comment: "Shown under the disabled Astro switch of Interval Shooting while the night sky helper counts down or takes its frames (issue #214). Astro is the helper's name on the camera.")
        }
        if !model.astro.isOn, !model.canUseAstro {
            return Text("Astro isn't available on this lens.", bundle: .module, comment: "Shown under the disabled Astro switch of Interval Shooting when the selected lens can't be used for the night sky helper (issue #214). Astro is the helper's name on the camera.")
        }
        return nil
    }
}

/// The Astro switch, the first row of Interval Shooting (issue #214; docs/design/release-1.1.md,
/// section 45), in a section of its own where the device offers Astro. Turning it on turns the
/// astro helper on as the drive strip's Astro word did, with night mode
/// (`CameraModel.setAstro(_:settings:)`), and the sheet shows Astro's settings in place of the
/// interval rows; turning it off turns the helper off, brings the interval rows back with their
/// values, and selects Interval again in the camera's row. Disabled, with the reason under it,
/// while a series or a run is going and on a lens that can't use it.
struct AstroSwitchSection: View {
    /// The camera model.
    let model: CameraModel

    /// The person's settings, where night mode is stored.
    let settings: NopeSettings

    /// Creates the section.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    /// The switch, with the reason under it while it is disabled.
    var body: some View {
        let reason = IntervalOptionsText.astroReason(model)
        Section {
            ExplainedToggle(
                isOn: Binding(get: { model.astro.isOn }, set: { setAstro($0) }), title: AstroText.title,
                explanation: IntervalOptionsText.astroExplanation
            )
            .disabled(reason != nil)
            .accessibilityIdentifier("IntervalAstroSwitch")
        } footer: {
            if let reason { reason }
        }
    }

    /// Turns the helper on or off. Off, the camera's row selects Interval again, since the person
    /// is in Interval Shooting, unless they hid Interval
    /// (`CameraModel.turnOffAstroInIntervalShooting(hidden:settings:)`).
    ///
    /// - Parameter isOn: Whether the helper is on.
    private func setAstro(_ isOn: Bool) {
        let model = model
        let settings = settings
        Task {
            if isOn {
                await model.setAstro(true, settings: settings)
            } else {
                await model.turnOffAstroInIntervalShooting(hidden: settings.hiddenDriveModes, settings: settings)
            }
        }
    }
}

/// Interval Settings, opened from the selected Interval word of the drive strip and from the
/// interval and Astro cards (docs/design/BUILD-SPEC.md, 3.5): the Astro switch where the device
/// offers Astro (issue #214), then the series' interval, what ends it (a number of photos or a
/// time), the start delay, the estimate and Start, and the options of issue #213; or, while Astro
/// is on, Astro's settings in their place. In the Interval drive mode the shutter starts the
/// series too. The title stays "Interval Shooting" in both states (owner decision on #214).
struct IntervalSheet: View {
    /// The camera model.
    let model: CameraModel

    /// The person's settings, where Astro stores night mode.
    let settings: NopeSettings

    /// Dismisses the sheet.
    @Environment(\.dismiss) private var dismiss

    /// Whether Reduce Motion is on: the rows are replaced with a crossfade.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the sheet.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - settings: The person's settings.
    init(model: CameraModel, settings: NopeSettings) {
        self.model = model
        self.settings = settings
    }

    /// The form.
    var body: some View {
        NavigationStack {
            NopeForm {
                if model.deviceOffersAstro {
                    AstroSwitchSection(model: model, settings: settings)
                }
                if model.astro.isOn {
                    AstroSections(model: model)
                } else {
                    IntervalSection(model: model) { dismiss() }
                    IntervalOptionsSections(model: model)
                }
            }
            .animation(reduceMotion ? .easeInOut : .default, value: model.astro.isOn)
            .sheetTitle(Text("Interval Shooting", bundle: .module, comment: "Section title: a series of photos taken at a fixed interval."))
            // Done is in the top bar after the "?", as on every sheet (decision 128 (a)).
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    DoneButton { dismiss() }
                }
            }
            // Astro's topic while Astro is on, as the sheet then shows Astro's settings.
            .sheetHelpButton(model.astro.isOn ? "sheet.astro" : "sheet.interval")
        }
    }
}
