import Foundation
import NopeCore
import Testing

@testable import NopeUI

/// Clean Picture on Monitor: where the switch is, when Settings offers it, and what a connected
/// monitor shows.
@MainActor
struct CleanMonitorTests {
    /// The switch needs a system that lets an app register a picture for a monitor, and a camera
    /// that records video; the Lock Screen camera has none.
    @Test func theSwitchIsOfferedWhereTheSystemShowsThePicture() {
        #expect(CleanMonitorRule.firstSystemVersion == 27)
        #expect(!CleanMonitorRule.isOffered(systemMajorVersion: 26))
        #expect(CleanMonitorRule.isOffered(systemMajorVersion: 27))
        #expect(CleanMonitorRule.isOffered(systemMajorVersion: 28))
        // The running system's version is the default.
        let running = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        #expect(CleanMonitorRule.isOffered() == (running >= 27))

        let choices = VideoSettingsRowsTests.choices()
        let cases: [(VideoChoices?, Bool, Bool, Bool)] = [
            (choices, true, false, true), (choices, false, false, false), (nil, true, false, false),
            (choices, true, true, false),
        ]
        for (choices, shows, overLockScreen, isShown) in cases {
            let video = SettingsSearch.Availability().withVideo(
                choices, canPairAppleWatch: true, runsOverLockScreen: overLockScreen, showsMonitorPicture: shows)
            #expect(video.offersCleanMonitor == isShown)
            let rows = VideoSettingsRows.rows(in: .onTheScreenOnly, availability: video)
            #expect(rows.contains(.videoCleanMonitor) == isShown)
            if isShown { #expect(rows.last == .videoCleanMonitor) }
            for word in ["HDMI", "external display", "clean feed", "monitor"] {
                #expect(
                    SettingsSearch.settings(matching: word, availability: video).contains(.videoCleanMonitor) == isShown,
                    "\(word)")
            }
        }
    }

    /// The row is a switch on the Video page that changes its own setting, off until turned on.
    @Test func theSwitchIsOnTheVideoPageAndStartsOff() throws {
        #expect(SettingsID.videoCleanMonitor.navigationPath == [.video])
        #expect(SettingsID.videoCleanMonitor.scrollTarget == .videoCleanMonitor)
        #expect(String(localized: SettingsText.title(of: .videoCleanMonitor)) == "Clean Picture on Monitor")
        #expect(VideoSettingsRows.switchedSetting(of: .videoCleanMonitor) == \VideoSettings.showsCleanMonitorPicture)
        #expect(!VideoConfig.settings.showsCleanMonitorPicture)
        #expect(!NopeSettings(store: InMemorySettingsStore(), configuration: .app).video.showsCleanMonitorPicture)
        #expect(SettingsSearch.Availability(offersCleanMonitor: true).has("offersCleanMonitor"))
        #expect(!SettingsSearch.Availability().has("offersCleanMonitor"))
    }

    /// With the switch off, or in Photo, the system mirrors the device's screen.
    @Test func theSystemMirrorsWithTheSwitchOffAndInPhoto() throws {
        let style = try ViewfinderTableChoiceTests.style()
        for (isOn, isInVideo) in [(false, true), (true, false), (false, false)] {
            #expect(
                CleanMonitorRule.look(isOn: isOn, isInVideo: isInVideo, recordsLog: true, style: style, preview: nil)
                    == .mirrored)
        }
    }

    /// In Video the monitor shows what the video holds: as recorded, or through the recorded LUT.
    @Test func theMonitorShowsWhatIsRecorded() throws {
        let style = try ViewfinderTableChoiceTests.style()
        let table = try #require(style.table)
        let look = { CleanMonitorRule.look(isOn: true, isInVideo: true, recordsLog: $0, style: $1, preview: nil) }
        #expect(look(false, nil) == .asRecorded(isLog: false))
        #expect(look(true, nil) == .asRecorded(isLog: true))
        #expect(look(false, style) == .recordedLUT(table))
    }

    /// Log video is shown through Normal Contrast LUT while that switch is on, as on the camera.
    @Test func logVideoFollowsNormalContrast() throws {
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.changeVideo { $0.showsNormalContrast = true }
        let preview = try #require(
            LogPreview(settings: settings, isInVideo: true, plan: VideoControlsTests.plan(.appleLog2ProRes422)))
        #expect(
            CleanMonitorRule.look(isOn: true, isInVideo: true, recordsLog: true, style: nil, preview: preview)
                == .normalContrast(.appleLog2))
    }
}
