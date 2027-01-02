import SwiftUI
import Testing

@testable import NopeUI

/// The switch row's layout (issue #261; docs/design/release-1.1-final.md, section 33): where the
/// switch's center goes in its label, and which switches take the layout. The pixels of the
/// drawn rows are measured by `SettingsRowAlignmentUITests`.
@MainActor
struct SwitchRowStyleTests {
    /// The switch's center is the center of the label's first line, however many lines the
    /// label has: a title over a five-line explanation puts it as high as a title alone does.
    @Test(arguments: [22.0, 26.0, 30.0])
    func theSwitchIsCenteredOnTheFirstLine(lineHeight: Double) {
        let line = CGFloat(lineHeight)
        for lines in 1...6 {
            let label = line * CGFloat(lines) + 4
            #expect(NopeSwitchRowStyle.switchCenter(lineHeight: line, labelHeight: label) == line / 2)
        }
    }

    /// A label of one line, the line's own height, keeps the switch where the system puts it:
    /// on the label's center.
    @Test func aOneLineLabelKeepsTheSystemsPlace() {
        #expect(NopeSwitchRowStyle.switchCenter(lineHeight: 22, labelHeight: 22) == 11)
    }

    /// Before a line is measured, or with a label shorter than a line, the switch is centered on
    /// the label, as the system centers it.
    @Test func withoutAMeasuredLineTheSwitchIsOnTheLabelsCenter() {
        #expect(NopeSwitchRowStyle.switchCenter(lineHeight: nil, labelHeight: 90) == 45)
        #expect(NopeSwitchRowStyle.switchCenter(lineHeight: 0, labelHeight: 90) == 45)
        #expect(NopeSwitchRowStyle.switchCenter(lineHeight: 30, labelHeight: 20) == 10)
    }

    /// Only a switch with a visible label below the accessibility sizes takes the layout: a
    /// switch whose label is hidden is placed by its own view, and at the accessibility sizes the
    /// rows stack and are unchanged (design section 33).
    @Test func whichSwitchesTakeTheLayout() {
        #expect(NopeSwitchRowStyle.placesSwitchOnFirstLine(labelsHidden: false, isAccessibilitySize: false))
        #expect(!NopeSwitchRowStyle.placesSwitchOnFirstLine(labelsHidden: true, isAccessibilitySize: false))
        #expect(!NopeSwitchRowStyle.placesSwitchOnFirstLine(labelsHidden: false, isAccessibilitySize: true))
        #expect(!NopeSwitchRowStyle.placesSwitchOnFirstLine(labelsHidden: true, isAccessibilitySize: true))
    }

    /// A word that doesn't fit beside the switch at an accessibility size puts the switch under the label.
    @Test func theSwitchGoesUnderALabelWhoseWordDoesNotFitBesideIt() {
        func isBelow(_ word: CGFloat, in row: CGFloat, large: Bool = true) -> Bool {
            NopeSwitchRow.putsSwitchBelow(longestWord: word, rowWidth: row, switchWidth: 63, isAccessibilitySize: large)
        }
        #expect(isBelow(300, in: 330))
        #expect(!isBelow(259, in: 330), "it just fits: 330 less 71")
        #expect(!isBelow(0, in: 330), "the words aren't known")
        #expect(!isBelow(300, in: 0), "not measured yet")
        #expect(!isBelow(300, in: 330, large: false))
    }
}

/// A row with a button of its own style (a saved preset, a format, a choice of the share step) keeps
/// its 44-point target without growing taller than the list's other rows (issue #262;
/// docs/design/release-1.1-final.md, 34).
struct RowTargetReachTests {
    /// The targets reach into the row's padding by half of what they are taller than the content.
    @Test func theTargetsReachIntoThePadding() {
        #expect(RowTargetReach.reach(contentHeight: 22) == 11)
        #expect(RowTargetReach.reach(contentHeight: 30) == 7)
    }

    /// Content 44 points high or more, at large text or on two lines, needs no reach.
    @Test func tallContentNeedsNoReach() {
        #expect(RowTargetReach.reach(contentHeight: 44) == 0)
        #expect(RowTargetReach.reach(contentHeight: 60) == 0)
    }
}
