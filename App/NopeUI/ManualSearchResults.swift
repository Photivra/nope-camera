import NopeCore
import SwiftUI

/// The results of a search in Help, which take the place of the home page's or the A to Z's list
/// (`docs/design/manual-1.1.md`, sections 4 and 20.3): the topics under "Help Topics", then the
/// settings Settings search finds for the same text under "In Settings"; or, with no result, the
/// app's own empty state with the A to Z and Report a Problem.
///
/// The search is `ManualSearch`; this view only draws it. Once typing stops for half a second,
/// VoiceOver hears how many topics and settings were found.
struct ManualSearchResults: View {
    /// The manual.
    let manual: Manual

    /// The search text.
    let query: String

    /// Whether the no-result state offers the A to Z: not on the A to Z itself, which would push
    /// a second A to Z above it.
    let offersAToZ: Bool

    /// What this device offers.
    @Environment(\.manualAvailability) private var availability

    /// Opens Settings at a setting, or `nil` where Settings can't be opened from here.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// How long after the last change the count is announced (20.3).
    static let announcementDelay = Duration.milliseconds(500)

    /// The topic Report a Problem opens, when it is in the file.
    static let getHelp: ManualTopicID = "get-help"

    /// The topics found.
    private var topics: [ManualSearch.Result] {
        ManualSearch.results(for: query, in: manual, lacking: availability.lacking(in: manual))
    }

    /// The settings found: Settings search's settings, not its camera pointers, which the topics
    /// cover (20.3).
    private var settings: [SettingsID] {
        SettingsSearch.settings(matching: query, availability: availability)
    }

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - manual: The manual.
    ///   - query: The search text.
    ///   - offersAToZ: Whether the no-result state offers the A to Z; `false` on the A to Z.
    init(manual: Manual, query: String, offersAToZ: Bool = true) {
        self.manual = manual
        self.query = query
        self.offersAToZ = offersAToZ
    }

    /// The results, or the empty state.
    var body: some View {
        // One search for each change of the text: the list and the announcement use these.
        let topics = topics
        let settings = settings
        let count = topics.count + settings.count
        NopeForm {
            if topics.isEmpty && settings.isEmpty {
                noResults
            } else {
                if !topics.isEmpty {
                    Section {
                        ForEach(topics) { result in
                            topicRow(result)
                        }
                    } header: {
                        Text(ManualText.helpTopics)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                if !settings.isEmpty {
                    Section {
                        ForEach(settings, id: \.self) { id in
                            settingRow(id)
                        }
                    } header: {
                        Text("In Settings", bundle: .module, comment: "Settings search: header above results that are settings, each of which opens its page.")
                            .accessibilityAddTraits(.isHeader)
                    }
                }
            }
        }
        .task(id: query) {
            // Once for each result set, after typing stops: a new keystroke cancels the wait.
            do { try await Task.sleep(for: Self.announcementDelay) } catch { return }
            let words = count == 0 ? String(localized: ManualText.noResults) : String(localized: ManualText.results(count))
            AccessibilityNotification.Announcement(words).post()
        }
    }

    /// The empty state: "No Results for …", the line under it, the A to Z, and Report a Problem.
    @ViewBuilder private var noResults: some View {
        Section {
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                Text(ManualText.noResultsFor(query))
                    .font(.headline)
                Text(ManualText.checkSpelling)
                    .foregroundStyle(CameraStyle.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("help.noResults")
        }
        Section {
            if offersAToZ {
                NavigationLink(value: ManualPage.index) {
                    Text(ManualText.aToZ)
                }
                .accessibilityIdentifier("help.noResults.aToZ")
            }
            if let getHelp = manual.topic(Self.getHelp) {
                NavigationLink(value: ManualPage.topic(getHelp.id, anchor: nil)) {
                    Text(verbatim: getHelp.title)
                }
                .accessibilityIdentifier("help.noResults.getHelp")
            }
        }
    }

    /// A topic found: its title, its group and its line, with the matches in the semibold
    /// weight; one element for VoiceOver. Opens the topic where it matched.
    ///
    /// - Parameter result: The result.
    private func topicRow(_ result: ManualSearch.Result) -> some View {
        let topic = manual.topic(result.topic)
        let group = topic.flatMap { manual.group($0.group) }?.title
        let words = ManualSearch.words(of: query)
        return NavigationLink(value: ManualPage.topic(result.topic, anchor: result.anchor)) {
            ManualRowLabel(
                title: Text(Self.marked(topic?.title ?? "", words: words)),
                lines: [
                    group.map { Text(verbatim: $0) }, Text(Self.marked(result.line, words: words)),
                    result.lacksFeature ? Text(ManualText.notOnThisDevice) : nil,
                ])
        }
        .accessibilityIdentifier("help.result.\(result.topic.rawValue)")
    }

    /// A setting found and where it is, drawn as Settings search draws it; opens it in Settings.
    ///
    /// - Parameter id: The setting.
    @ViewBuilder
    private func settingRow(_ id: SettingsID) -> some View {
        Button {
            openSettingsAt?(id)
        } label: {
            ManualRowLabel(
                title: Text(SettingsText.title(of: id)), lines: [Text(verbatim: SettingsSearch.place(of: id))],
                showsChevron: true)
        }
        .foregroundStyle(.primary)
        .disabled(openSettingsAt == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(verbatim: SettingsText.spokenResult(String(localized: SettingsText.title(of: id)), SettingsSearch.spokenPlace(of: id))))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("help.setting.\(id.rawValue)")
    }

    /// A text with every match of the search's words in the semibold weight: matches are marked
    /// by weight, not color (section 12).
    ///
    /// - Parameters:
    ///   - text: The title or line.
    ///   - words: The search's words.
    /// - Returns: The text, marked.
    static func marked(_ text: String, words: [String]) -> AttributedString {
        var marked = AttributedString(text)
        for range in ManualSearch.matchRanges(of: words, in: text) {
            guard let lower = AttributedString.Index(range.lowerBound, within: marked),
                let upper = AttributedString.Index(range.upperBound, within: marked)
            else { continue }
            marked[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
        }
        return marked
    }
}

/// Help's search field: the system's in the navigation bar's drawer, with the prompt "Search
/// Help", and the app's own red field in Night Mode, with the placeholder "Search" and the
/// VoiceOver name "Search Help" (`docs/design/night-search-field.md`; 20.1). Both edit the same
/// text, with no autocorrection, Handoff or Spotlight (4.4).
struct ManualSearchField: ViewModifier {
    /// The search text.
    @Binding var text: String

    /// Whether Night Mode is on.
    @Environment(\.isNightMode) private var isNightMode

    /// Creates the modifier.
    ///
    /// - Parameter text: The search text.
    init(text: Binding<String>) {
        _text = text
    }

    /// The content with the field for the mode.
    ///
    /// - Parameter content: The page's list or the results.
    func body(content: Content) -> some View {
        Group {
            if isNightMode {
                VStack(spacing: 0) {
                    NightSearchField(text: $text, prompt: NightSearchable.prompt, accessibilityName: Text(ManualText.searchHelp))
                    content
                        .scrollDismissesKeyboard(.interactively)
                }
            } else {
                content
                    .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(ManualText.searchHelp))
            }
        }
        .autocorrectionDisabled()
    }
}
