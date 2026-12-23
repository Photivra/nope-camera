// The screens of Photivra Nope Camera that have a Help link (decision 209: the list is this app's,
// not the package's; the manual's format and search stay in NopeCore). App logic under the
// coverage gate (App/NopeUI/Logic/).

/// A screen that is neither a Settings page nor a sheet but can open a Help topic: the `screen`
/// namespace of the manual's identifiers (`docs/design/manual-1.1.md`, section 20.4; the
/// namespaces are listed in `docs/TESTING.md`, "The manual").
///
/// A topic names the screens its "?" or Learn More serves in its header (`screens:
/// screen.comparison`). This is a fixed list: `scripts/manual_tool.py` reads its cases from this
/// file, so a topic can't name a screen that isn't here, and `ManualCoverageTests` fails when a
/// case is claimed by no topic. A screen that a later group adds is added here with that screen.
enum HelpScreen: String, CaseIterable, Sendable {
    /// The Every Tag page of What's in This Photo.
    case everyTag = "screen.everyTag"

    /// The Every Tag page of What's in This Video.
    case everyVideoTag = "screen.everyVideoTag"

    /// The comparison view of Compare.
    case comparison = "screen.comparison"

    /// The camera-access screens: access not asked yet, and declined.
    case cameraAccess = "screen.cameraAccess"

    /// The explanation a warning chip opens.
    case warning = "screen.warning"

    /// The step of Share… with the two options, while When Sharing is Ask Each Time (issue #132).
    case shareStep = "screen.shareStep"

    /// The summary of Share…'s copy without optional details (issue #132).
    case shareSummary = "screen.shareSummary"

    /// The notice in Settings while the Lock Screen camera hasn't received a change (issue #134).
    case lockScreenNotice = "screen.lockScreenNotice"

    /// The last page of Quick Start, whose Open Help link opens Help's home page,
    /// not a topic (issue #237).
    case guideLastPage = "screen.guideLastPage"

    /// Whether the screen's link opens Help's home page rather than a topic, so no topic claims
    /// it.
    var opensHelpHome: Bool {
        self == .guideLastPage
    }
}
