import NopeCore
import SwiftUI

/// One share from the Last Photo viewer while its screens are shown: the `ShareCopy` and the
/// effects it asks for, run through `CameraModel.perform(_:)` (issue #132).
///
/// The viewer holds one. Share… starts a share for the photo shown; each screen sends the
/// person's actions; ``end()`` ends whatever is under way when the viewer closes. The staging of
/// files that follows a sheet waits until the sheet has gone, so the system's share sheet can be
/// presented.
@MainActor
@Observable
final class ShareSession {
    /// The camera model.
    @ObservationIgnored let model: CameraModel

    /// The share under way, or `nil`.
    private(set) var share: ShareCopy?

    /// Whether the photo of the last share begun is on an external drive, not in Photos: the note then
    /// says so (issue #251).
    @ObservationIgnored private(set) var isOnDrive = false

    /// Effects held until the step or summary sheet has gone (``sheetDidDismiss()``).
    @ObservationIgnored private var held: [ShareCopy.Effect] = []

    /// Counts the shares started. Each effect remembers the share it ran for, so a copy or a
    /// staging that finishes after its share ended never reaches a later share: a slow copy of
    /// one photo, canceled, must not become the copy of the next photo shared.
    @ObservationIgnored private var generation = 0

    /// Creates a session.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// What the share shows now, or `ShareCopy.Screen.ended` without one.
    var screen: ShareCopy.Screen { share?.screen ?? .ended }

    /// Whether the step or the summary sheet is shown.
    var showsSheet: Bool {
        switch screen {
        case .step, .makingCopy, .summary, .failed: true
        case .confirmLocation, .staging, .sheet, .ended: false
        }
    }

    /// The staged files while the system's share sheet is wanted, or `nil`.
    var sheetURLs: [URL]? {
        if case .sheet(let shared) = screen { return shared.urls }
        return nil
    }

    /// Starts a share of a photo.
    ///
    /// - Parameter id: The photo's `SessionPhoto.id`.
    func begin(_ id: Int) {
        end()
        generation += 1
        guard let started = model.beginShare(of: id) else { return }
        isOnDrive = model.sessionPhotos.photos.first { $0.id == id }?.photo.place.drive != nil
        share = started.share
        run(started.effects)
    }

    /// Sends an event to the share.
    ///
    /// - Parameter event: What happened.
    func send(_ event: ShareCopy.Event) {
        guard var share else {
            // Files written after the share ended are removed at once.
            if case .staged(let urls) = event { run([.remove(urls)]) }
            return
        }
        let wasSheet = showsSheet
        let effects = share.handle(event)
        self.share = share.screen == .ended ? nil : share
        if wasSheet && !showsSheet && share.screen != .ended {
            held += effects
        } else {
            run(effects)
        }
    }

    /// Runs the effects held while the sheet went away.
    func sheetDidDismiss() {
        let effects = held
        held = []
        run(effects)
        // Swiping the sheet down is a Cancel.
        if showsSheet { send(.cancel) }
    }

    /// Ends the share, removing its files: the viewer is closing.
    func end() {
        held = []
        guard share != nil else { return }
        send(.cancel)
    }

    /// Ends the share at whatever step it is, removing its files: the app went to the
    /// background. Privacy: a share's file bytes are released when the app leaves the
    /// foreground (AGENTS.md, "Photos never linger"; issue #236).
    func leaveForeground() {
        held = []
        guard share != nil else { return }
        send(.wentToBackground)
    }

    /// Runs effects, each sending its event back when it finishes, to the share it ran for
    /// only. An effect that finishes after a newer share began is dropped, and files it wrote
    /// are removed at once.
    ///
    /// - Parameter effects: The effects.
    private func run(_ effects: [ShareCopy.Effect]) {
        let started = generation
        for effect in effects {
            Task {
                guard let event = await model.perform(effect) else { return }
                if started == generation {
                    send(event)
                } else if case .staged(let urls) = event {
                    run([.remove(urls)])
                }
            }
        }
    }
}

/// Share… in the viewer, with what hangs on it: the location confirmation and the system's share
/// sheet, both anchored to the button on iPad (docs/design/release-1.1.md, 7.7). Dimmed in place,
/// with string 106 as its hint, when the app no longer holds the photo's file.
struct ShareButton<Content: View>: View {
    /// The share session.
    let session: ShareSession

    /// The scene's state, to end the share when the app goes to the background
    /// (``SwiftUICore/EnvironmentValues/sceneActivity``).
    @Environment(\.sceneActivity) private var sceneActivity

    /// Whether the photo shown can be shared now.
    let isAvailable: Bool

    /// Whether the photo shown is on an external drive, for the hint.
    let isOnDrive: Bool

    /// Starts the share.
    let begin: () -> Void

    /// The button's look.
    let label: () -> Content

    /// Creates the value.
    ///
    /// - Parameters:
    ///   - session: The share session.
    ///   - isAvailable: Whether the photo shown can be shared now.
    ///   - isOnDrive: Whether the photo shown is on an external drive.
    ///   - begin: Starts the share.
    ///   - label: The button's look.
    init(session: ShareSession, isAvailable: Bool, isOnDrive: Bool, begin: @escaping () -> Void, label: @escaping () -> Content) {
        self.session = session
        self.isAvailable = isAvailable
        self.isOnDrive = isOnDrive
        self.begin = begin
        self.label = label
    }

    /// The button.
    var body: some View {
        Button(action: begin, label: label)
            .disabled(!isAvailable)
            .accessibilityHint(Text(verbatim: isAvailable ? "" : isOnDrive ? PhotoDriveText.shareUnavailable : ShareText.unavailableSentence))
            .accessibilityIdentifier("viewer.share")
            .background {
                ShareSheetAnchor(urls: session.sheetURLs) { session.send(.sheetClosed) }
                    .accessibilityHidden(true)
            }
            // Privacy: the system's share sheet is presented above the app's own views, so the
            // privacy cover can't be drawn over it, and the app switcher's snapshot would show
            // the photo it shares (issue #136). When the app goes to the background any share
            // ends, at whatever step it is (the choice, "Making the copy…", the summary or the
            // sheet): the sheet goes, its files are removed and its bytes released, and the
            // cover shows (AGENTS.md, "Photos never linger"; issue #236). A brief inactive state
            // (Control Center, a system alert, a share extension's own prompt) leaves the share
            // as it is (owner decisions, 2026-12-07).
            .onChange(of: sceneActivity == .background) { _, isInBackground in
                if isInBackground { session.leaveForeground() }
            }
            .confirmationDialog(
                ShareText.locationTitle(fileCount: locationFileCount ?? 1),
                isPresented: Binding(
                    get: { locationFileCount != nil },
                    set: { isShown in if !isShown, locationFileCount != nil { session.send(.cancel) } }),
                titleVisibility: .visible
            ) {
                Button { session.send(.confirmLocation) } label: { ShareText.shareAction }
                    .accessibilityIdentifier("share.location.share")
                Button(role: .cancel) { session.send(.cancel) } label: { ShareText.cancel }
                    .accessibilityIdentifier("share.location.cancel")
            }
    }

    /// The number of files the location confirmation is about while it is shown, or `nil`.
    private var locationFileCount: Int? {
        if case .confirmLocation(let count) = session.screen { return count }
        return nil
    }
}

/// The step and the summary sheet: the share step (Ask Each Time), "Making the copy…", the
/// summary, or why nothing was shared (docs/design/release-1.1.md, 7.3, 7.4 and 7.7; figure
/// `release-1.1/share-copy.svg`, panels B and C). The step's note and the summary's each end
/// with Learn More, which opens Help's topic `share-a-copy` as a sheet over this one.
///
/// Continue and Close are rows at the end of the content, never pinned over it, as Done is in
/// the other sheets. The step has no default action, so Return and the VoiceOver magic tap
/// choose nothing; Escape cancels.
struct ShareFlowSheet: View {
    /// The share session.
    let session: ShareSession

    /// Creates the value.
    ///
    /// - Parameter session: The share session.
    init(session: ShareSession) {
        self.session = session
    }

    /// The note under the choices and on the summary: where the photo that isn't changed is.
    private var note: Text {
        session.isOnDrive ? PhotoDriveText.shareNote : ShareText.note
    }

    /// Whether VoiceOver focus is on the summary's title, once the rows appear.
    @AccessibilityFocusState private var isTitleFocused: Bool

    /// Whether night mode is on, for the privacy cover's mark.
    @Environment(\.isNightMode) private var isNightMode

    /// The sheet.
    var body: some View {
        NavigationStack {
            NopeForm {
                switch session.screen {
                case .step(let selection): step(selection)
                case .makingCopy: making
                case .summary(let summary): summaryContent(summary)
                case .failed(let failure): failed(failure)
                default: EmptyView()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
        // Help's topic opens from here, not from the list's footer, which is rebuilt under it.
        .helpTopicHost()
        // Privacy: no file name and no list of a photo's details in the app switcher's snapshot
        // while the scene isn't active (issue #136; docs/design/release-1.1.md, section 10).
        .privacyCover(.share, isNightMode: isNightMode)
        .accessibilityAction(.escape) { session.send(.cancel) }
        .onChange(of: isSummary) { _, isSummary in
            if isSummary { isTitleFocused = true }
        }
    }

    /// Whether the summary's rows are shown.
    private var isSummary: Bool {
        if case .summary = session.screen { return true }
        return false
    }

    /// The navigation title: Share a Copy for the step, Without Optional Details otherwise.
    private var title: Text {
        if case .step = session.screen { return ShareText.stepTitle }
        return ShareText.summaryTitle
    }

    // MARK: - The step

    /// The share step: both options with neither selected until one is chosen, the name, the
    /// note, Continue and Cancel.
    ///
    /// - Parameter selection: The option chosen, or `nil`.
    /// - Returns: The step's sections.
    @ViewBuilder private func step(_ selection: ShareCopy.Choice?) -> some View {
        Section {
            ForEach(ShareCopy.Choice.allCases, id: \.self) { choice in
                ShareOptionRow(
                    title: choice == .asSaved ? ShareText.asSaved : ShareText.withoutOptionalDetails,
                    explanation: choice == .asSaved ? ShareText.asSavedExplanation : ShareText.withoutOptionalDetailsExplanation,
                    isSelected: selection == choice
                ) {
                    session.send(.choose(choice))
                }
                .accessibilityIdentifier(choice == .asSaved ? "share.step.asSaved" : "share.step.withoutOptionalDetails")
            }
        } footer: {
            VStack(alignment: .leading, spacing: 0) {
                note
                    .accessibilityIdentifier("share.note")
                // Help's topic, under the note (docs/design/manual-1.1.md, 20.4).
                LearnMoreLink(screen: .shareStep)
            }
        }
        if let selection, let share = session.share {
            Section {
                ShareFileNameRow(
                    name: share.name(for: selection),
                    formats: share.files.map(\.format))
            }
        }
        Section {
            // Its name takes the disabled color while it can't be used (issue #142).
            NopeRowActionButton(isEnabled: selection != nil) { session.send(.proceed) } label: { ShareText.proceed }
                .accessibilityHint(selection == nil ? ShareText.chooseOne : Text(verbatim: ""))
                .accessibilityIdentifier("share.continue")
            Button(role: .cancel) { session.send(.cancel) } label: { ShareText.cancel }
                .accessibilityIdentifier("share.cancel")
        } footer: {
            if selection == nil {
                ShareText.chooseOne
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("share.chooseOne")
            }
        }
    }

    // MARK: - The summary

    /// "Making the copy…" with a progress ring, in place of the rows, and Continue unavailable.
    @ViewBuilder private var making: some View {
        Section {
            HStack(spacing: NopeSpace.s) {
                ProgressView()
                    .accessibilityHidden(true)
                ShareText.makingCopy
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("share.making")
        }
        actions(canContinue: false)
    }

    /// The summary, the note, Continue and Cancel.
    ///
    /// - Parameter summary: The summary.
    /// - Returns: The sections.
    @ViewBuilder private func summaryContent(_ summary: ShareWithoutDetails.Summary) -> some View {
        Section {
            ShareText.summaryTitle
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
                .accessibilityIdentifier("share.summary.title")
        } footer: {
            VStack(alignment: .leading, spacing: 0) {
                note
                // Help's topic, under the note (docs/design/manual-1.1.md, 20.4).
                LearnMoreLink(screen: .shareSummary)
            }
        }
        ShareWithoutDetailsSummary(summary: summary)
        actions(canContinue: true)
    }

    /// Continue and Cancel.
    ///
    /// - Parameter canContinue: Whether Continue is available.
    /// - Returns: The section.
    private func actions(canContinue: Bool) -> some View {
        Section {
            // Its name takes the disabled color while it can't be used (issue #142).
            NopeRowActionButton(isEnabled: canContinue) { session.send(.proceed) } label: { ShareText.proceed }
                .accessibilityIdentifier("share.continue")
            Button(role: .cancel) { session.send(.cancel) } label: { ShareText.cancel }
                .accessibilityIdentifier("share.cancel")
        }
    }

    // MARK: - Failure

    /// Why nothing was shared, as a note line with the failure mark (need F, form 6;
    /// docs/design/NOTICES.md), and Close as the only action.
    ///
    /// - Parameter failure: Why.
    /// - Returns: The sections.
    @ViewBuilder private func failed(_ failure: ShareWithoutDetails.Failure) -> some View {
        Section {
            NoticeLine(severity: .failure, sentence: ShareNoticeText.failure(failure))
                .accessibilityIdentifier("share.failed")
        }
        Section {
            Button { session.send(.cancel) } label: { ShareText.close }
                .accessibilityIdentifier("share.close")
        }
    }
}

/// The share notices' words as strings, for the note line (``NoticeLine``), which takes its
/// sentence as words. The keys, tables and comments are those of ``ShareText``, so each is one
/// string in the catalog.
enum ShareNoticeText {
    /// Why nothing was shared (strings 239 and 34).
    ///
    /// - Parameter failure: Why.
    /// - Returns: The sentence.
    static func failure(_ failure: ShareWithoutDetails.Failure) -> String {
        switch failure {
        case .couldNotMake:
            String(localized: "Not shared: the copy couldn't be made.", table: "Honesty", bundle: .module, comment: "Shown when the copy to share couldn't be made or written, for example with no free space (issue #132, string 239). Nothing was shared.")
        case .readBackFailed:
            String(localized: "Not shared: Photivra Nope Camera couldn't confirm that the copy holds only the details listed.", table: "Honesty", bundle: .module, comment: "Shown when the copy without optional details failed the app's read-back check, so nothing was shared (issue #132, string 34). Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English.")
        }
    }

    /// Why Share… is unavailable (string 106).
    static var unavailable: String {
        String(localized: "Photivra Nope Camera no longer holds this photo's file. Share it from Photos; When Sharing does not apply there.", table: "Honesty", bundle: .module, comment: "Under the Last Photo viewer's controls while Share… is dimmed, and its VoiceOver hint (issue #132, string 106). Photos is the system photo library app; When Sharing is the setting's name. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
    }
}

/// One option of the share step: its name and what it shares, with a checkmark and the selected
/// trait once chosen, never color alone (docs/design/release-1.1.md, 7.6). The name wraps at the
/// largest text sizes and never truncates.
struct ShareOptionRow: View {
    /// The option's name.
    let title: Text

    /// What it shares.
    let explanation: Text

    /// Whether it is chosen.
    let isSelected: Bool

    /// Chooses it.
    let choose: () -> Void

    /// Creates the value.
    ///
    /// - Parameters:
    ///   - title: The option's name.
    ///   - explanation: What it shares.
    ///   - isSelected: Whether it is chosen.
    ///   - choose: Chooses it.
    init(title: Text, explanation: Text, isSelected: Bool, choose: @escaping () -> Void) {
        self.title = title
        self.explanation = explanation
        self.isSelected = isSelected
        self.choose = choose
    }

    /// The row.
    var body: some View {
        RowTarget { height in
            Button(action: choose) {
                HStack(alignment: .firstTextBaseline, spacing: NopeSpace.s) {
                    VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                        title
                            .foregroundStyle(NopeColor.label)
                            .fixedSize(horizontal: false, vertical: true)
                        explanation
                            .font(.footnote)
                            .foregroundStyle(CameraStyle.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: NopeSpace.xs)
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .opacity(isSelected ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .rowTargetLabel(height)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        }
    }
}

/// String 106 under the viewer's controls while the photo shown has no held file: the note line
/// on the backing, at most 480 points wide (need F, form 6; release-1.1-final.md, 6.3), with the
/// information mark: nothing went wrong, the file is simply no longer held.
struct ShareUnavailableLine: View {
    /// Creates the line.
    init() {}

    /// The line.
    var body: some View {
        NoticeLine(severity: .information, sentence: ShareNoticeText.unavailable, placement: .photo)
            .accessibilityIdentifier("viewer.share.unavailable")
    }
}
