import NopeCore
import SwiftUI

/// Help's A to Z (`docs/design/manual-1.1.md`, 3.4 and 20.1): every feature, control, setting
/// and term, with the search field at its top and a section for each first letter, with the
/// system's section index on the trailing edge (left out at accessibility text sizes). Each entry says where its thing is; a tap opens
/// the topic that covers it, at the entry's heading.
struct ManualIndexView: View {
    /// The manual.
    let manual: Manual

    /// The search text, which searches the whole of Help as on the home page.
    @State private var searchText = ""

    /// What the device offers.
    @Environment(\.manualAvailability) private var availability

    /// Whether Night Mode is on, which clears the search.
    @Environment(\.isNightMode) private var isNightMode

    /// The text size: the section index is left out at accessibility sizes (owner, 2026-11-30).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The section of entries that start with a digit or a symbol, listed last.
    static let otherSection = "#"

    /// Creates the view.
    ///
    /// - Parameter manual: The manual.
    init(manual: Manual) {
        self.manual = manual
    }

    /// The list, or the results of a search.
    var body: some View {
        Group {
            if ManualSearch.words(of: searchText).isEmpty {
                list
            } else {
                ManualSearchResults(manual: manual, query: searchText, offersAToZ: false)
            }
        }
        .navigationTitle(Text(ManualText.aToZ))
        .navigationBarTitleDisplayMode(.inline)
        .modifier(ManualSearchField(text: $searchText))
        .onChange(of: isNightMode) { _, _ in searchText = "" }
    }

    /// The sections.
    private var list: some View {
        NopeList {
            ForEach(Self.sections(of: manual.index), id: \.letter) { section in
                Section {
                    ForEach(Array(section.entries.enumerated()), id: \.offset) { _, entry in
                        row(entry)
                    }
                } header: {
                    Text(verbatim: section.letter)
                        .accessibilityAddTraits(.isHeader)
                }
                .sectionIndexLabel(Text(verbatim: section.letter))
            }
        }
        .listStyle(.insetGrouped)
        .listSectionIndexVisibility(dynamicTypeSize.isAccessibilitySize ? .hidden : .visible)
    }

    /// An entry: its words, and under them where it is.
    ///
    /// - Parameter entry: The entry.
    private func row(_ entry: Manual.IndexEntry) -> some View {
        let lacks = manual.topic(entry.topic).map(availability.lacks) ?? false
        return NavigationLink(value: ManualPage.topic(entry.topic, anchor: entry.anchor)) {
            ManualRowLabel(
                title: Text(verbatim: entry.entry),
                lines: [Text(verbatim: place(of: entry)), lacks ? Text(ManualText.notOnThisDevice) : nil])
        }
    }

    /// Where an entry's thing is, in the words Settings search uses: a setting's place, a camera
    /// control's place, "See …" for a word the app doesn't use, or the title of its topic.
    ///
    /// - Parameter entry: The entry.
    /// - Returns: The place line.
    func place(of entry: Manual.IndexEntry) -> String {
        let title = manual.topic(entry.topic)?.title ?? ""
        if entry.see { return String(localized: ManualText.see(title)) }
        if let id = entry.id {
            if let setting = SettingsID(rawValue: id) { return SettingsSearch.place(of: setting) }
            if let place = Self.cameraPlace(of: id) { return String(localized: place.text) }
        }
        return title
    }

    /// Where a camera control is: a camera control Settings search points to is where it says
    /// (`CameraPointer.all`), a Q tile is in Q, a drive mode above the shutter.
    ///
    /// - Parameter id: The entry's identifier, such as `camera.manualControls`, `q.grid` or
    ///   `drive.burst`.
    /// - Returns: The place, or `nil` for another kind of identifier.
    static func cameraPlace(of id: String) -> CameraPointer.Place? {
        if id.hasPrefix("camera.") {
            let pointer = id.dropFirst("camera.".count)
            return CameraPointer.all.first { $0.id == pointer }?.place
        }
        if id.hasPrefix("q.") { return .inQ }
        if id.hasPrefix("drive.") { return .aboveShutter }
        return nil
    }

    /// The entries in sections by first letter, in the file's order (the build sorts them,
    /// ignoring case and diacritics); entries that start with a digit or a symbol go under "#",
    /// last.
    ///
    /// - Parameter entries: The A to Z.
    /// - Returns: The sections.
    static func sections(of entries: [Manual.IndexEntry]) -> [(letter: String, entries: [Manual.IndexEntry])] {
        var sections: [(letter: String, entries: [Manual.IndexEntry])] = []
        var other: [Manual.IndexEntry] = []
        for entry in entries {
            let first = entry.entry.first.map { String($0).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current).uppercased() } ?? ""
            guard let character = first.first, character.isLetter else {
                other.append(entry)
                continue
            }
            if let last = sections.indices.last, sections[last].letter == first {
                sections[last].entries.append(entry)
            } else if let existing = sections.firstIndex(where: { $0.letter == first }) {
                sections[existing].entries.append(entry)
            } else {
                sections.append((first, [entry]))
            }
        }
        return other.isEmpty ? sections : sections + [(otherSection, other)]
    }
}
