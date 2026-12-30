import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// Low Light Noise Reduction (the maintainer's decision of 2026-12-29): where Settings offers the
/// switch, and that the app's first value is off.
@MainActor
struct LowLightNoiseReductionTests {
    @Test func theSwitchIsOfferedFromTheSystemThatHasIt() {
        #expect(LowLightNoiseReductionRule.firstSystemVersion == 27)
        #expect(!LowLightNoiseReductionRule.isOffered(systemMajorVersion: 26))
        #expect(LowLightNoiseReductionRule.isOffered(systemMajorVersion: 27))
        #expect(LowLightNoiseReductionRule.isOffered(systemMajorVersion: 28))
        let running = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        #expect(LowLightNoiseReductionRule.isOffered() == (running >= 27))
    }

    /// The row needs the camera to record video and the system to have the switch.
    @Test(arguments: [false, true], [false, true])
    func theRowNeedsVideoAndTheSystemsSwitch(records: Bool, switches: Bool) {
        let choices = records ? VideoSettingsRowsTests.choices() : nil
        let video = SettingsSearch.Availability().withVideo(
            choices, canPairAppleWatch: false, switchesLowLightNoiseReduction: switches)
        let isShown = records && switches
        #expect(video.offersLowLightNoiseReduction == isShown)
        #expect(video.offers(.videoLowLightNoiseReduction) == isShown)
        #expect(VideoSettingsRows.rows(in: .whatIsRecorded, availability: video).contains(.videoLowLightNoiseReduction) == isShown)
        #expect(SettingsSearch.settings(matching: "noise", availability: video).contains(.videoLowLightNoiseReduction) == isShown)
        #expect(video.has("offersLowLightNoiseReduction") == isShown)
    }

    @Test func itIsOnTheVideoPageAndOffByDefault() {
        #expect(SettingsID.videoLowLightNoiseReduction.navigationPath == [.video])
        #expect(VideoSettingsRows.switchedSetting(of: .videoLowLightNoiseReduction) == \.reducesLowLightNoise)
        #expect(!VideoConfig.settings.reducesLowLightNoise)
        #expect(!NopeSettings(store: InMemorySettingsStore(), configuration: .app).video.reducesLowLightNoise)
    }
}
