import NopeCore
import SwiftUI

/// A topic of Help (`docs/design/manual-1.1.md`, sections 9 and 20.1): one layout for the four
/// kinds, drawn as a Settings page with the design tokens, so Night Mode and the themes apply.
///
/// - The title is the inline navigation title and, whole, the first row; the summary comes
///   next, in the secondary color.
///   For a feature this device lacks, the row "This iPhone doesn't have this feature." comes
///   first, and the topic stays readable.
/// - Each heading starts a section, as its first row in the headline style; paragraphs, notes, steps, bullets and pictures are rows,
///   in the file's order (``ManualBlockView``).
/// - At the foot: Related, then a button for each setting the topic documents that Settings
///   shows on this device (at most three), then, for a topic opened from a "?" or Learn More,
///   All Help Topics.
/// - Opened at a heading, the list starts at that heading, with no highlight and no animation.
struct ManualTopicView: View {
    /// The manual.
    let manual: Manual

    /// The topic.
    let topic: Manual.Topic

    /// The heading to open at, or `nil` for the top.
    let anchor: String?

    /// What this device offers.
    @Environment(\.manualAvailability) private var availability

    /// Opens Settings at a setting, or `nil` where Settings can't be opened from here.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// The screen whose "?" or Learn More opened this topic, or `nil`.
    @Environment(\.manualOpenedFrom) private var openedFrom

    /// Whether Night Mode is on, for the links' color.
    @Environment(\.isNightMode) private var isNightMode

    /// A page a link in the text opened.
    @State private var linked: ManualPage?

    /// Whether the page has opened at its heading, so it does that once, not each time it shows
    /// again (coming back from a page above it keeps the place the person scrolled to).
    @State private var openedAtAnchor = false

    /// The scroll identity of a heading's row: not the anchor itself, which identifies its
    /// section among the sections.
    ///
    /// - Parameter anchor: The heading's anchor.
    /// - Returns: The row's identity.
    static func rowID(of anchor: String) -> String {
        "heading:\(anchor)"
    }

    /// How long after the page appears it scrolls to its heading: the push's length.
    static let scrollDelay = Duration.milliseconds(350)

    /// The most setting buttons at a topic's foot (20.1).
    static let maximumSettingButtons = 3

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - manual: The manual.
    ///   - topic: The topic.
    ///   - anchor: The heading to open at, or `nil` for the top.
    init(manual: Manual, topic: Manual.Topic, anchor: String?) {
        self.manual = manual
        self.topic = topic
        self.anchor = anchor
    }

    /// The page.
    var body: some View {
        ScrollViewReader { proxy in
            NopeForm {
                Section {
                    // The whole title: the bar's inline title can be cut short (owner, 2026-11-30).
                    ManualTitleRow(title: topic.title)
                    if availability.lacks(topic) {
                        ManualSymbolRow(systemImage: "info.circle") {
                            Text(ManualText.deviceLacksFeature)
                        }
                        .accessibilityIdentifier("help.topic.lacksFeature")
                    }
                    Text(verbatim: topic.summary)
                        .foregroundStyle(CameraStyle.secondaryText)
                        .accessibilityIdentifier("help.topic.summary")
                    ForEach(Array(Self.sections(of: topic.blocks).lead.enumerated()), id: \.offset) { _, block in
                        ManualBlockView(block: block, open: open)
                    }
                }
                ForEach(Self.sections(of: topic.blocks).sections, id: \.anchor) { section in
                    Section {
                        // The heading is the section's first row, not its header, so the page can
                        // open at it (a list scrolls to a row) and it grows with the text as the
                        // rows do.
                        Text(verbatim: section.heading)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("help.heading.\(section.anchor)")
                            .id(Self.rowID(of: section.anchor))
                        ForEach(Array(section.blocks.enumerated()), id: \.offset) { _, block in
                            ManualBlockView(block: block, open: open)
                        }
                    }
                }
                foot
            }
            .task {
                guard let anchor, !openedAtAnchor else { return }
                openedAtAnchor = true
                // Once the push has laid the list out: a row the list hasn't made yet can't be
                // scrolled to before then.
                try? await Task.sleep(for: Self.scrollDelay)
                proxy.scrollTo(Self.rowID(of: anchor), anchor: .top)
            }
        }
        .navigationTitle(Text(verbatim: topic.title))
        // Inline, as on every Settings page: the large title is drawn by the system outside the
        // views Night Mode's red reaches.
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $linked) { page in
            ManualPageView(manual: manual, page: page)
                .nightBarBack()
        }
        .environment(\.openURL, OpenURLAction { url in
            guard let target = ManualLink(url: url) else { return .discarded }
            open(target)
            return .handled
        })
        .tint(isNightMode ? AnyShapeStyle(NopeColor.nightInk) : NopeColor.primaryStyle)
    }

    /// Related, the setting buttons and All Help Topics.
    @ViewBuilder private var foot: some View {
        let related = topic.related.compactMap(manual.topic)
        if !related.isEmpty {
            Section {
                ForEach(related, id: \.id) { other in
                    NavigationLink(value: ManualPage.topic(other.id, anchor: nil)) {
                        Text(verbatim: other.title)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityIdentifier("help.related.\(other.id.rawValue)")
                }
            } header: {
                Text(ManualText.related)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("help.related")
            }
        }
        let settings = Self.settingButtons(of: topic, availability: availability, openedFrom: openedFrom)
        if let openSettingsAt, !settings.isEmpty {
            Section {
                ForEach(settings, id: \.self) { id in
                    Button {
                        openSettingsAt(id)
                    } label: {
                        Text(ManualText.openInSettings(String(localized: SettingsText.title(of: id))))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityIdentifier("help.openSetting.\(id.rawValue)")
                }
            }
        }
        if openedFrom != nil {
            Section {
                NavigationLink(value: ManualPage.home) {
                    Text(ManualText.allHelpTopics)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("help.allTopics")
            }
        }
    }

    /// Follows a link in the text: pushes a topic, or opens Settings at a setting.
    ///
    /// - Parameter link: The link.
    private func open(_ link: ManualLink) {
        switch link {
        case .topic(let id, let anchor):
            linked = .topic(id, anchor: anchor)
        case .setting(let id):
            openSettingsAt?(id)
        }
    }

    /// The settings a topic's foot has a button for: those of its header that this device shows,
    /// other than the one it was opened from, in the header's order, at most three.
    ///
    /// - Parameters:
    ///   - topic: The topic.
    ///   - availability: What the device offers.
    ///   - openedFrom: The screen that opened the topic, or `nil`.
    /// - Returns: The settings.
    static func settingButtons(
        of topic: Manual.Topic, availability: SettingsSearch.Availability, openedFrom: String?
    ) -> [SettingsID] {
        Array(
            topic.settings.compactMap(SettingsID.init(rawValue:))
                .filter { availability.offers($0) && $0.rawValue != openedFrom }
                .prefix(maximumSettingButtons))
    }

    /// A topic's body as the page draws it: the blocks before the first heading, then a section
    /// for each heading with the blocks under it.
    ///
    /// - Parameter blocks: The topic's blocks.
    /// - Returns: The lead blocks and the sections.
    static func sections(of blocks: [Manual.Block])
        -> (lead: [Manual.Block], sections: [(heading: String, anchor: String, blocks: [Manual.Block])])
    {
        var lead: [Manual.Block] = []
        var sections: [(heading: String, anchor: String, blocks: [Manual.Block])] = []
        for block in blocks {
            if case .heading(let text, let anchor) = block {
                sections.append((text, anchor, []))
            } else if sections.isEmpty {
                lead.append(block)
            } else {
                sections[sections.count - 1].blocks.append(block)
            }
        }
        return (lead, sections)
    }
}

/// A link inside a topic's text: to a topic, at a heading, or to a setting.
///
/// The text's links carry an address of this view's own (`nope-help:`), which the topic's
/// `openURL` action handles in place: it is not a URL scheme of the app (no `CFBundleURLTypes`),
/// nothing outside the view sees it, and the app opens no link by itself (AGENTS.md, "Prevention
/// first").
enum ManualLink: Equatable {
    /// A topic, at a heading or at its top.
    case topic(ManualTopicID, anchor: String?)
    /// A setting.
    case setting(SettingsID)

    /// The address's scheme, which only the topic's view reads.
    static let scheme = "nope-help"

    /// Reads a link from its address.
    ///
    /// - Parameter url: The address.
    init?(url: URL) {
        guard url.scheme == Self.scheme, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        let parts = components.path.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        switch parts[0] {
        case "topic": self = .topic(ManualTopicID(rawValue: parts[1]), anchor: components.fragment)
        case "setting":
            guard let id = SettingsID(rawValue: parts[1]) else { return nil }
            self = .setting(id)
        default: return nil
        }
    }

    /// The address of a span's link, or `nil` for plain words.
    ///
    /// - Parameter span: The span.
    /// - Returns: The address.
    static func url(of span: Manual.Span) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        if let topic = span.topic {
            components.path = "topic/\(topic.rawValue)"
            components.fragment = span.anchor
        } else if let setting = span.setting {
            components.path = "setting/\(setting)"
        } else {
            return nil
        }
        return components.url
    }

    /// The link of a span, or `nil` for plain words.
    ///
    /// - Parameter span: The span.
    /// - Returns: The link.
    static func of(_ span: Manual.Span) -> ManualLink? {
        url(of: span).flatMap(ManualLink.init(url:))
    }
}

/// One block of a topic's body, as rows (20.1): a paragraph is a row; a note a row with the
/// `info.circle` symbol; steps a row for each step, with its number in a circle; bullets a row
/// for each; a picture a picture row (``ManualFigure``). A heading is a row in the headline style.
struct ManualBlockView: View {
    /// The block.
    let block: Manual.Block

    /// Follows a link in the text.
    let open: (ManualLink) -> Void

    /// What VoiceOver reads before a paragraph's words, such as "Step 2 of 5", or `nil`.
    let spokenPrefix: LocalizedStringResource?

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - block: The block.
    ///   - open: Follows a link in the text.
    ///   - spokenPrefix: What VoiceOver reads before a paragraph's words, or `nil`.
    init(block: Manual.Block, open: @escaping (ManualLink) -> Void, spokenPrefix: LocalizedStringResource? = nil) {
        self.block = block
        self.open = open
        self.spokenPrefix = spokenPrefix
    }

    /// The block's rows.
    var body: some View {
        switch block {
        case .heading(let text, _):
            Text(verbatim: text)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let spans):
            ManualSentence(spans: spans, open: open, spokenPrefix: spokenPrefix)
        case .note(let spans):
            ManualSymbolRow(systemImage: "info.circle") {
                ManualSentence(spans: spans, open: open)
            }
        case .steps(let items):
            ForEach(Array(items.enumerated()), id: \.offset) { offset, blocks in
                ManualStep(number: offset + 1, count: items.count, blocks: blocks, open: open)
            }
        case .bullets(let items):
            ForEach(Array(items.enumerated()), id: \.offset) { _, spans in
                HStack(alignment: .firstTextBaseline, spacing: NopeSpace.xs) {
                    Text(verbatim: "•")
                        .accessibilityHidden(true)
                    ManualSentence(spans: spans, open: open)
                }
            }
        case .figure(let figure):
            ManualFigure(figure: figure)
        }
    }
}

/// A row of words with a symbol before them, aligned on the first line: a note, and the row
/// that says the device lacks a feature. The words wrap at every text size; the symbol is
/// decoration, hidden from VoiceOver.
struct ManualSymbolRow<Words: View>: View {
    /// The SF Symbol's name.
    let systemImage: String

    /// The words.
    let words: Words

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - systemImage: The SF Symbol's name.
    ///   - words: The words.
    init(systemImage: String, @ViewBuilder words: () -> Words) {
        self.systemImage = systemImage
        self.words = words()
    }

    /// The symbol and the words.
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: NopeSpace.s) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
            words
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A numbered step: its number in a circle beside its text, or above it at accessibility text
/// sizes. VoiceOver reads "Step 2 of 5" with the step's first sentence; a picture and the links
/// in the step stay elements of their own.
struct ManualStep: View {
    /// The step's number, from 1.
    let number: Int

    /// The number of steps.
    let count: Int

    /// The step's paragraphs and pictures.
    let blocks: [Manual.Block]

    /// Follows a link in the text.
    let open: (ManualLink) -> Void

    /// The circle around the number: 28 points at the default text size, the height of the
    /// body text's line with room around the digits, growing with the text.
    @ScaledMetric(relativeTo: .body) private var numberSize: CGFloat = 28

    /// The text size: the number goes above the text at accessibility sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - number: The step's number, from 1.
    ///   - count: The number of steps.
    ///   - blocks: The step's paragraphs and pictures.
    ///   - open: Follows a link in the text.
    init(number: Int, count: Int, blocks: [Manual.Block], open: @escaping (ManualLink) -> Void) {
        self.number = number
        self.count = count
        self.blocks = blocks
        self.open = open
    }

    /// The step.
    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: NopeSpace.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: NopeSpace.s))
        layout {
            Text(verbatim: "\(number)")
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(minWidth: numberSize, minHeight: numberSize)
                .overlay { Circle().stroke(lineWidth: NopeSize.outline) }
                // Read with the step's text instead.
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: NopeSpace.xs) {
                ForEach(Array(blocks.enumerated()), id: \.offset) { offset, block in
                    ManualBlockView(
                        block: block, open: open, spokenPrefix: offset == 0 ? ManualText.step(number, of: count) : nil)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // The step's text, its pictures and its links stay elements of their own.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("help.step.\(number)")
    }
}

/// A sentence of a topic: its spans, with interface names in the semibold weight and links
/// underlined in the text color. A link is in VoiceOver's Links rotor and is also a custom
/// action named by its words. Where Settings can't be opened from here (a topic shown in a sheet
/// of its own, ``HelpTopicReader``), a link to a setting is drawn as plain words, with no action,
/// as it would lead nowhere.
struct ManualSentence: View {
    /// The sentence.
    let spans: [Manual.Span]

    /// Opens Settings at a setting, or `nil` where Settings can't be opened from here.
    @Environment(\.openSettingsAt) private var openSettingsAt

    /// Follows a link.
    let open: (ManualLink) -> Void

    /// What VoiceOver reads before the words, such as "Step 2 of 5", or `nil`.
    let spokenPrefix: LocalizedStringResource?

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - spans: The sentence.
    ///   - open: Follows a link.
    ///   - spokenPrefix: What VoiceOver reads before the words, or `nil`.
    init(spans: [Manual.Span], open: @escaping (ManualLink) -> Void, spokenPrefix: LocalizedStringResource? = nil) {
        self.spans = spans
        self.open = open
        self.spokenPrefix = spokenPrefix
    }

    /// The text.
    var body: some View {
        let linksSettings = openSettingsAt != nil
        Text(Self.attributed(spans, linksSettings: linksSettings))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(ManualSpokenPrefix(prefix: spokenPrefix, words: Manual.Span.text(of: spans)))
            .accessibilityActions {
                ForEach(Array(spans.enumerated()), id: \.offset) { _, span in
                    if let link = Self.link(of: span, linksSettings: linksSettings) {
                        Button(span.text) { open(link) }
                    }
                }
            }
    }

    /// The link a span is drawn with: its link, except a setting's where Settings can't be
    /// opened.
    ///
    /// - Parameters:
    ///   - span: The span.
    ///   - linksSettings: Whether a setting can be opened from here.
    /// - Returns: The link, or `nil` for plain words.
    static func link(of span: Manual.Span, linksSettings: Bool) -> ManualLink? {
        guard let link = ManualLink.of(span) else { return nil }
        if case .setting = link, !linksSettings { return nil }
        return link
    }

    /// The sentence as attributed text.
    ///
    /// - Parameters:
    ///   - spans: The spans.
    ///   - linksSettings: Whether a link to a setting is drawn as a link; plain words otherwise.
    /// - Returns: The text.
    static func attributed(_ spans: [Manual.Span], linksSettings: Bool = true) -> AttributedString {
        spans.reduce(into: AttributedString()) { text, span in
            var part = AttributedString(span.text)
            if span.strong { part.inlinePresentationIntent = .stronglyEmphasized }
            if Self.link(of: span, linksSettings: linksSettings) != nil, let url = ManualLink.url(of: span) {
                part.link = url
                part.underlineStyle = .single
            }
            text += part
        }
    }
}

/// Puts words before a text's VoiceOver label, such as "Step 2 of 5", and leaves a text without
/// them as it is.
struct ManualSpokenPrefix: ViewModifier {
    /// The words before, or `nil`.
    let prefix: LocalizedStringResource?

    /// The text's own words.
    let words: String

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - prefix: The words before, or `nil`.
    ///   - words: The text's own words.
    init(prefix: LocalizedStringResource?, words: String) {
        self.prefix = prefix
        self.words = words
    }

    /// The text, with the label when there is a prefix.
    ///
    /// - Parameter content: The text.
    func body(content: Content) -> some View {
        if let prefix {
            content.accessibilityLabel(Text(ManualText.spokenStep(String(localized: prefix), words)))
        } else {
            content
        }
    }
}

/// The whole title of a topic or group as the first row of its page, in the headline style, a
/// header for VoiceOver, wrapping at every text size: the navigation bar's inline title can be cut
/// short (owner decision, 2026-11-30).
struct ManualTitleRow: View {
    /// The title.
    let title: String

    /// Creates the row.
    ///
    /// - Parameter title: The title.
    init(title: String) {
        self.title = title
    }

    /// The title.
    var body: some View {
        Text(verbatim: title)
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("help.title")
    }
}
