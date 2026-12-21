import SwiftUI

/// About: the example's name and version, its licence (not written yet), and the third-party
/// notices that `scripts/third_party_notices.py --output` writes into the app at build time.
struct AboutView: View {
    /// The notice files the build copies into the app, with their titles.
    static let notices: [(file: String, title: LocalizedStringResource)] = [
        ("THIRD-PARTY-NOTICES", "Third-Party Notices"),
        ("C2PA-LIBRARY-LICENSES", "C2PA Library Licenses"),
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Example Camera", value: ExampleConfiguration.version)
                        .accessibilityLabel(Text("Example Camera, version \(ExampleConfiguration.version)"))
                    Text("Licence: to be written; awaiting legal review.")
                }
                Section("Notices") {
                    ForEach(Self.notices, id: \.file) { notice in
                        NavigationLink(notice.title) {
                            NoticeText(paragraphs: Self.paragraphs(ofFile: notice.file))
                                .navigationTitle(Text(notice.title))
                        }
                    }
                }
            }
            .navigationTitle("About")
        }
    }

    /// The paragraphs of a bundled text file, split at blank lines, or none when the file is
    /// missing.
    ///
    /// - Parameter name: The file's name without its `txt` extension.
    /// - Returns: The paragraphs.
    static func paragraphs(ofFile name: String) -> [String] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: "\n\n")
    }
}

/// A long text, drawn a paragraph at a time as it scrolls into view.
struct NoticeText: View {
    /// The paragraphs, in order.
    let paragraphs: [String]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(paragraphs.indices, id: \.self) { index in
                    Text(verbatim: paragraphs[index]).font(.footnote.monospaced())
                }
            }
            .padding()
        }
    }
}
