import Foundation
import Testing

@testable import NopeCore
@testable import NopeUI

/// The Half-Press row, its search entry, the lock pill a light press shows and its VoiceOver
/// announcements (issue #130; docs/design/release-1.1.md, section 3A).
@MainActor
struct HalfPressTests {
    @Test func theRowIsInTheCameraGroupWithAStableIdentifier() {
        #expect(SettingsID.halfPress.rawValue == "settings.halfPress")
        #expect(SettingsID.halfPress.group == .camera)
        #expect(SettingsID.halfPress.page == nil)
        #expect(SettingsID.halfPress.navigationPath.isEmpty)
        #expect(SettingsID.halfPress.scrollTarget == .halfPress)
        #expect(String(localized: SettingsText.title(of: .halfPress)) == "Half-Press")
        #expect(SettingsSearch.place(of: .halfPress) == String(localized: SettingsText.camera))
    }

    @Test func theRowComesAfterShutterSoundAndBeforeBurstLimit() throws {
        let order = SettingsID.allCases
        let halfPress = try #require(order.firstIndex(of: .halfPress))
        #expect(try #require(order.firstIndex(of: .shutterSound)) < halfPress)
        #expect(halfPress < (try #require(order.firstIndex(of: .burstLimit))))
    }

    @Test(arguments: ["Half-Press", "half", "light press", "camera control", "focus lock", "exposure lock", "recompose"])
    func searchFindsTheRow(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.halfPress), "\(word)")
    }

    @Test func theRowIsOfferedEverywhereIncludingTheLockScreenCamera() {
        let lockScreen = SettingsSearch.Availability(hasPresets: false, offersKeepScreenOn: false, offersAssistantAccessPage: false)
        #expect(lockScreen.offers(.halfPress))
        #expect(SettingsSearch.Availability().offers(.halfPress))
    }

    @Test func theWordsReadAsDesigned() {
        #expect(HalfPress.allCases.map { String(localized: HalfPressText.name($0)) } == ["Off", "Focus and Exposure", "Focus"])
        #expect(String(localized: HalfPressText.notAvailable) == "Not Available")
        #expect(HalfPressText.pillText(.focusAndExposure) == "AE/AF")
        #expect(HalfPressText.pillText(.focus) == "AF-L")
        #expect(HalfPressText.pillText(.exposure) == "AE-L")
    }

    @Test func voiceOverSaysOnceWhenItLocksAndWhenLetGoWithoutAPhoto() {
        #expect(HalfPressText.announcement(from: nil, to: .focusAndExposure, tookPhoto: false) == "Focus and exposure locked")
        #expect(HalfPressText.announcement(from: nil, to: .focus, tookPhoto: false) == "Focus locked")
        #expect(HalfPressText.announcement(from: nil, to: .exposure, tookPhoto: false) == "Exposure locked")
        #expect(HalfPressText.announcement(from: .focusAndExposure, to: nil, tookPhoto: false) == "Focus and exposure unlocked")
        #expect(HalfPressText.announcement(from: .focus, to: nil, tookPhoto: false) == "Focus unlocked")
        #expect(HalfPressText.announcement(from: .exposure, to: nil, tookPhoto: false) == "Exposure unlocked")
        // After a photo, only the photo's own announcements follow.
        #expect(HalfPressText.announcement(from: .focus, to: nil, tookPhoto: true) == nil)
        #expect(HalfPressText.announcement(from: nil, to: nil, tookPhoto: false) == nil)
    }

    @Test func theLockPillIsAStatusInTheLockPlaceAlsoInCleanView() throws {
        let context = RegistryTests.context(suite: "HalfPressTests.pill")
        #expect(StatePills.halfPressLock(context) == nil)
        #expect(!StatePills.cleanView(context).contains { $0.id == "locks" })
        for lock in [HalfPressLock.focusAndExposure, .focus, .exposure] {
            context.model.halfPress.lock = lock
            let pill = try #require(StatePills.halfPressLock(context))
            #expect(pill.id == "locks")
            #expect(pill.systemImage == "lock.fill")
            #expect(pill.actions.isEmpty, "letting go is the unlock")
            #expect(StatePills.current(context).first { $0.id == "locks" }?.actions.isEmpty == true)
            #expect(StatePills.cleanView(context).contains { $0.id == "locks" })
        }
        context.model.halfPress.lock = nil
        #expect(StatePills.halfPressLock(context) == nil)
    }
}
