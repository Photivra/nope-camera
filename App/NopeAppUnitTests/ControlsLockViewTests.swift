import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// Lock Controls (issue #22): the setting's row and search, Q's tile, the Controls Locked pill and the
/// shape that takes the touches. The lock itself is `ControlsLockTests`' (NopeCore); that the running
/// app's controls do nothing while locked is `testLockedControlsDoNothingUntilThePillIsHeld`'s.
@MainActor
struct ControlsLockViewTests {
    // MARK: - The setting

    @Test func theRowIsInTheCameraGroupAfterManualControls() throws {
        #expect(SettingsID.lockControls.rawValue == "settings.lockControls")
        #expect(SettingsID.lockControls.group == .camera)
        #expect(SettingsID.lockControls.page == nil)
        #expect(String(localized: SettingsText.title(of: .lockControls)) == "Lock Controls")
        let camera = SettingsRootRows.rows(in: .camera, availability: .init(offersCameraControl: true))
        let row = try #require(camera.firstIndex(of: .lockControls))
        #expect(camera[row - 1] == .manualControls)
        #expect(camera[row - 2] == .cameraControl)
    }

    @Test(arguments: ["Lock Controls", "touch lock", "unlock", "accidental"])
    func searchFindsTheRow(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.lockControls), "\(word)")
    }

    // MARK: - The tile

    @Test func theTileFollowsTheSettingAndLocks() async throws {
        let context = await SettingScopeViewTests.context(suite: "ControlsLockViewTests.tile")
        #expect(SettingScopeViewTests.tile("lockControls", in: context) == nil, "off by default")
        context.settings.setOffersControlsLock(true)
        let ids = QuickControls.current(context).map(\.id)
        let place = try #require(ids.firstIndex(of: "lockControls"))
        #expect(ids[place - 1] == "night")
        let tile = try #require(QuickControls.lockControls(context))
        #expect(tile.title == Text(SettingsText.lockControls))
        #expect(tile.closesPanel)
        #expect(!tile.isOn)
        #expect(tile.tileValue == nil)
        guard case .button(let lock) = tile.kind else {
            Issue.record("the tile is a button")
            return
        }
        lock()
        await Self.wait { context.model.areControlsLocked }
        #expect(context.model.areControlsLocked)
    }

    @Test func theTileIsInVideoToo() async {
        let context = await SettingScopeViewTests.context(suite: "ControlsLockViewTests.video")
        context.settings.setOffersControlsLock(true)
        await context.model.send(.video(.setMode(.video)))
        #expect(SettingScopeViewTests.tile("lockControls", in: context) != nil)
    }

    // MARK: - The pill

    @Test func thePillIsFirstWhileLockedAlsoInCleanViewAndUnlocks() async throws {
        let context = await SettingScopeViewTests.context(suite: "ControlsLockViewTests.pill")
        #expect(StatePills.controlsLock(context) == nil)
        await context.model.send(.setControlsLocked(true))
        #expect(StatePills.current(context).first?.id == StatePills.controlsLockID)
        #expect(StatePills.cleanView(context).first?.id == StatePills.controlsLockID)
        for builders in [StatePills.builders, StatePills.videoBuilders, StatePills.cleanViewBuilders] {
            #expect(builders.first?(context)?.id == StatePills.controlsLockID)
        }
        let pill = try #require(StatePills.controlsLock(context))
        #expect(pill.text == Text(ControlsLockText.locked))
        #expect(pill.label == Text(ControlsLockText.unlock))
        #expect(pill.actions.count == 1)
        pill.actions.first?.perform()
        await Self.wait { !context.model.areControlsLocked }
        #expect(!context.model.areControlsLocked)
    }

    @Test func theLockPillNeverFolds() {
        let lock = StatePills.controlsLockID
        #expect(StatePillRow.visibleCounts(of: [], isFolded: false) == [0])
        #expect(StatePillRow.visibleCounts(of: ["light", "grid"], isFolded: false) == [2, 1, 0])
        #expect(StatePillRow.visibleCounts(of: ["a", "b", "c", "d"], isFolded: false) == [3, 2, 1, 0])
        #expect(StatePillRow.visibleCounts(of: ["light", "grid"], isFolded: true) == [0])
        #expect(StatePillRow.visibleCounts(of: [lock, "a", "b", "c"], isFolded: false) == [3, 2, 1])
        #expect(StatePillRow.visibleCounts(of: [lock, "a"], isFolded: true) == [1])
        #expect(StatePillRow.visibleCounts(of: [lock], isFolded: false) == [1])
    }

    /// The pill fits a small iPhone's width at every text size: in one line, or wrapped.
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func thePillFitsASmallScreen(_ size: DynamicTypeSize) async throws {
        let context = await SettingScopeViewTests.context(suite: "ControlsLockViewTests.width")
        await context.model.send(.setControlsLocked(true))
        let row = StatePillRow(pills: StatePills.current(context)).environment(\.dynamicTypeSize, size)
        let width = CGFloat(320 - 32)
        let fitted = UIHostingController(rootView: row).sizeThatFits(in: CGSize(width: width, height: 852))
        #expect(fitted.width <= width, "\(fitted)")
        #expect(fitted.height >= 44)
    }

    /// The pill grows at every step up to the largest text size, so it needs no Large Content Viewer,
    /// which would answer the hold that unlocks.
    @Test func thePillGrowsWithTheTextSize() async throws {
        let context = await SettingScopeViewTests.context(suite: "ControlsLockViewTests.growth")
        await context.model.send(.setControlsLocked(true))
        let pill = try #require(StatePills.controlsLock(context))
        let sizes: [DynamicTypeSize] = [.large, .xxxLarge, .accessibility1, .accessibility3, .accessibility5]
        let widths = sizes.map { size in
            UIHostingController(rootView: ControlsLockPill(pill: pill).environment(\.dynamicTypeSize, size))
                .sizeThatFits(in: CGSize(width: 4000, height: 4000)).width
        }
        for (smaller, larger) in zip(widths, widths.dropFirst()) {
            #expect(larger > smaller, "\(widths)")
        }
    }

    // MARK: - The words

    @Test func theWords() {
        #expect(String(localized: ControlsLockText.locked) == "Controls Locked")
        #expect(String(localized: ControlsLockText.hold) == "Hold to Unlock")
        #expect(String(localized: ControlsLockText.unlock) == "Unlock Controls")
        #expect(String(localized: ControlsLockText.announcement(isLocked: true)) == "Controls Locked")
        #expect(String(localized: ControlsLockText.announcement(isLocked: false)) == "Controls Unlocked")
        #expect(ControlsLockText.holdSeconds > ViewfinderTouches.holdDuration)
    }

    // MARK: - The shield

    @Test func theShieldCoversAllButItsOpenings() {
        let area = CGRect(x: 0, y: 0, width: 400, height: 800)
        let shutter = CGRect(x: 160, y: 700, width: 80, height: 80)
        // One that reaches past the edge, one outside, and one of no size, as before it is measured.
        let edge = CGRect(x: 350, y: -10, width: 100, height: 54)
        let path = ControlsLockShield(openings: [shutter, edge, CGRect(x: 500, y: 0, width: 50, height: 50), .zero]).path(in: area)
        func takes(_ x: CGFloat, _ y: CGFloat) -> Bool { path.contains(CGPoint(x: x, y: y), eoFill: true) }
        #expect(!takes(200, 740), "the shutter")
        #expect(!takes(375, 20), "the pill")
        #expect(takes(100, 740))
        #expect(takes(200, 300))
        #expect(takes(5, 5))
        #expect(ControlsLockShield(openings: []).path(in: area).contains(CGPoint(x: 200, y: 740), eoFill: true))
    }

    /// Waits, up to two seconds, for an intent sent from a button to arrive.
    private static func wait(until isTrue: () -> Bool) async {
        for _ in 0..<200 where !isTrue() { try? await Task.sleep(for: .milliseconds(10)) }
    }
}
