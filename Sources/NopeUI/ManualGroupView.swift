import NopeCore
import SwiftUI

/// A task group's page in Help (`docs/design/manual-1.1.md`, 3.2 and 20.1): the group's title
/// as the (inline) navigation title, its second line under it in the secondary color, then one row for
/// each topic in the group's order, with its summary, and "Not on this iPhone" for a feature
/// this device lacks.
struct ManualGroupView: View {
    /// The manual.
    let manual: Manual

    /// The group.
    let group: Manual.Group

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - manual: The manual.
    ///   - group: The group.
    init(manual: Manual, group: Manual.Group) {
        self.manual = manual
        self.group = group
    }

    /// The page.
    var body: some View {
        NopeForm {
            Section {
                ForEach(group.topics.compactMap(manual.topic), id: \.id) { topic in
                    ManualTopicRow(topic: topic)
                }
            } header: {
                Text(verbatim: group.subtitle)
                    .textCase(nil)
                    .accessibilityIdentifier("help.group.subtitle")
            }
        }
        .navigationTitle(Text(verbatim: group.title))
        // Inline, as on every Settings page: the large title is drawn by the system outside the
        // views Night Mode's red reaches.
        .navigationBarTitleDisplayMode(.inline)
    }
}
