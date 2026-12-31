import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The Manual Controls row and page in Settings (issue #441), and what the camera's row shows with a
/// control hidden.
@MainActor
struct ManualControlsSettingsTests {
    @Test func theRowIsInTheCameraGroupAfterCameraControl() throws {
        #expect(SettingsID.manualControls.rawValue == "settings.manualControls")
        #expect(SettingsID.manualControls.group == .camera)
        #expect(SettingsID.manualControls.page == nil)
        #expect(SettingsID.manualControls.opensPage == .manualControls)
        #expect(SettingsID.manualControls.navigationPath == [.manualControls])
        #expect(SettingsSearch.place(of: .manualControls) == "Camera")
        #expect(String(localized: SettingsText.title(of: .manualControls)) == "Manual Controls")
        let rows = SettingsRootRows.rows(in: .camera, availability: .init(offersCameraControl: true))
        let row = try #require(rows.firstIndex(of: .manualControls))
        #expect(rows[row - 1] == .cameraControl && rows[row + 1] == .lockControls)
        #expect(SettingsSearch.Availability().offers(.manualControls), "on every device")
    }

    @Test(arguments: ["Manual Controls", "controls shown", "hide", "ISO", "aperture", "white balance"])
    func searchFindsTheRow(_ word: String) {
        #expect(SettingsSearch.settings(matching: word, availability: .init()).contains(.manualControls), "\(word)")
    }

    @Test func theRowSaysHowManyShow() {
        #expect(ManualControlsSettingsText.summary(hidden: [.focus, .aperture, .exposureCompensation]) == Text(verbatim: "3 of 6"))
        #expect(ManualControlsSettingsText.summary(hidden: []) != Text(verbatim: "6 of 6"))
        #expect(String(localized: "Manual Controls: All", defaultValue: "All", bundle: .module) == "All")
    }

    @Test func onlyTheLastSwitchIsHeld() {
        let four: Set<ManualControl> = [.focus, .aperture, .exposureCompensation, .whiteBalance]
        for control in ManualControl.allCases {
            #expect(!ManualControlsSettingsView.isLastShown(control, hidden: four))
            #expect(ManualControlsSettingsView.isLastShown(control, hidden: four.union([.iso])) == (control == .shutter))
            #expect(ManualControlsSettingsView.identifier(of: control) == "settings.manualControls.\(control.rawValue)")
        }
    }

    // MARK: - The camera's row

    @Test func theRowKeepsItsOrderAndTheOpenDial() {
        let chosen: Set<ManualControl> = [.whiteBalance, .shutter, .iso]
        #expect(ManualControlRow.shown { chosen.contains($0) } == [.iso, .shutter, .whiteBalance])
        #expect(
            ManualControlRow.shown(openControl: .exposureCompensation) { chosen.contains($0) }
                == [.iso, .shutter, .exposureCompensation, .whiteBalance])
        #expect(ManualControlRow.shown { _ in true } == ManualControlRow.order)
    }

    @Test func hidingAControlClosesItsDialOnly() {
        #expect(ManualControlRow.closesDial(of: .iso, hidden: [], now: [.iso]))
        #expect(!ManualControlRow.closesDial(of: .shutter, hidden: [], now: [.iso]))
        #expect(!ManualControlRow.closesDial(of: .iso, hidden: [.iso], now: [.iso, .focus]), "one that shows because it is set")
        #expect(!ManualControlRow.closesDial(of: nil, hidden: [], now: [.iso]))
    }

    /// Both pages are drawn, with every control and with one.
    @Test func thePageIsDrawn() {
        let settings = NopeSettings(defaults: MemoryDefaults(name: "ManualControlsSettingsTests.page"))
        #expect(ImageRenderer(content: ManualControlsSettingsView(settings: settings, camera: nil).frame(width: 390, height: 700)).uiImage != nil)
        for control in ManualControl.allCases { settings.setManualControl(control, isShown: false) }
        #expect(settings.hiddenManualControls.count == 5)
        #expect(ImageRenderer(content: ManualControlsSettingsView(settings: settings, camera: nil).frame(width: 390, height: 700)).uiImage != nil)
    }
}
