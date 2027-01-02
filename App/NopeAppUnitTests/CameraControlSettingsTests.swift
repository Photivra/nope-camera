import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The Camera Control row and page in Settings, their search entry, their words and the labels
/// the button's pickers are built from (docs/design/camera-control.md).
@MainActor
struct CameraControlSettingsTests {
    @Test func theRowIsInTheCameraGroupAfterPinchAndOpensItsPage() throws {
        #expect(SettingsID.cameraControl.rawValue == "settings.cameraControl")
        #expect(SettingsID.cameraControl.group == .camera)
        #expect(SettingsID.cameraControl.page == nil)
        #expect(SettingsID.cameraControl.opensPage == .cameraControl)
        #expect(SettingsID.cameraControl.navigationPath == [.cameraControl])
        #expect(String(localized: SettingsText.title(of: .cameraControl)) == "Camera Control")
        let order = SettingsID.allCases
        let row = try #require(order.firstIndex(of: .cameraControl))
        #expect(order[row - 1] == .pinch)
        let camera = SettingsRootRows.rows(in: .camera, availability: .init(offersPinch: true, offersCameraControl: true))
        let place = try #require(camera.firstIndex(of: .cameraControl))
        #expect(camera[place - 1] == .pinch)
    }

    @Test func theRowIsShownOnlyWhereTheButtonCanShowSettings() {
        #expect(!SettingsSearch.Availability().offers(.cameraControl), "an iPad, or an iPhone without the button")
        #expect(SettingsSearch.Availability(offersCameraControl: true).offers(.cameraControl))
        #expect(SettingsSearch.Availability(offersCameraControl: true).has("offersCameraControl"))
        #expect(!SettingsSearch.Availability().has("offersCameraControl"))
    }

    @Test(arguments: ["Camera Control", "button", "light press", "half press", "slide", "ISO", "aperture", "lens"])
    func searchFindsTheRow(_ word: String) {
        let found = SettingsSearch.settings(matching: word, availability: .init(offersCameraControl: true))
        #expect(found.contains(.cameraControl), "\(word)")
        #expect(!SettingsSearch.settings(matching: word, availability: .init()).contains(.cameraControl), "\(word)")
    }

    @Test func theRowSaysHowManySettingsAreOn() {
        #expect(CameraControlText.summary([]) == Text(LocalizedStringResource("Camera Control: Off", defaultValue: "Off", bundle: SettingsText.bundle)))
        #expect(CameraControlText.summary([.iso, .lens]) == Text(verbatim: "2 of 5"))
        #expect(CameraControlText.summary(CaptureControlItem.allCases) == Text(verbatim: "5 of 5"))
        #expect(String(localized: "Camera Control: Off", defaultValue: "Off", bundle: .module) == "Off")
    }

    @Test func aSettingTheDeviceCantUseIsNotListed() {
        let wide = Lens(id: "w", kind: .wide, bayerRAWFormat: nil, magnification: 1)
        let ultraWide = Lens(id: "u", kind: .ultraWide, bayerRAWFormat: nil, magnification: 0.5)
        let front = Lens(id: "f", kind: .front, bayerRAWFormat: nil)
        let variable = Lens(
            id: "v", kind: .wide, bayerRAWFormat: nil, magnification: 1,
            aperture: ApertureRange(minimumFNumber: 1.8, maximumFNumber: 4, recommendedStops: [1.8, 2.8, 4]))
        #expect(CameraControlOffer.items(on: []) == CaptureControlItem.allCases, "before the lenses are known")
        #expect(CameraControlOffer.items(on: [wide, front]) == [.exposureCompensation, .iso, .shutter])
        // A fixed aperture, as the camera reports it, is no choice: Aperture isn't listed.
        let fixed = Lens(id: "x", kind: .wide, bayerRAWFormat: nil, magnification: 1, aperture: .fixed(1.8))
        #expect(!CameraControlOffer.items(on: [fixed, ultraWide]).contains(.aperture))
        #expect(CameraControlOffer.items(on: [fixed, ultraWide]).contains(.lens))
        // One rear lens: no Lens switch, whatever the front camera has.
        #expect(!CameraControlOffer.items(on: [fixed, front]).contains(.lens))
        #expect(CameraControlOffer.items(on: [wide, ultraWide, front]) == [.exposureCompensation, .iso, .shutter, .lens])
        #expect(CameraControlOffer.items(on: [variable, front]) == [.exposureCompensation, .iso, .shutter, .aperture])
        #expect(CameraControlOffer.items(on: [variable, ultraWide]) == CaptureControlItem.allCases)
        // A switch left on by a preset isn't counted where the page doesn't list it.
        let three = CameraControlOffer.items(on: [wide, front])
        #expect(CameraControlOffer.shown([.iso, .lens], offered: three) == [.iso])
        #expect(CameraControlText.summary([.iso, .lens], offered: three) == Text(verbatim: "1 of 3"))
        #expect(CameraControlText.summary([.lens], offered: three) == CameraControlText.summary([]))
        let settings = NopeSettings(defaults: MemoryDefaults(name: "CameraControlSettingsTests.offer"))
        #expect(CameraControlSettingsView(settings: settings, offered: three).offered == three)
        #expect(CameraControlSettingsView(settings: settings).offered == CaptureControlItem.allCases)
    }

    @Test func eachSettingHasItsNameSymbolDescriptionAndIdentifier() {
        let names = CaptureControlItem.allCases.map(CameraControlText.title(of:))
        #expect(names == ["Exposure Compensation", "ISO", "Shutter", "Aperture", "Lens"])
        let symbols = CaptureControlItem.allCases.map(CameraControlText.symbolName(of:))
        #expect(symbols == ["plusminus.circle", "sun.max", "timer", "camera.aperture", "camera.circle"])
        #expect(Set(symbols).count == symbols.count)
        let descriptions = CaptureControlItem.allCases.map(CameraControlText.description(of:))
        #expect(descriptions.count == 5)
        #expect(descriptions[0] == Text("Makes the picture brighter or darker.", bundle: .module))
        #expect(descriptions[4] == Text("Switches between the rear lenses.", bundle: .module))
        for item in CaptureControlItem.allCases {
            #expect(CameraControlSettingsView.identifier(of: item) == "settings.cameraControl.\(item.rawValue)")
        }
    }

    @Test func theWordsReadAsDesigned() {
        #expect(
            String(localized: "Choose what a light press on the Camera Control changes.", bundle: .module)
                == "Choose what a light press on the Camera Control changes.")
        #expect(String(localized: "Sets the ISO while Manual Controls are on.", bundle: .module).hasPrefix("Sets the ISO"))
        #expect(String(localized: "Sets the shutter speed while Manual Controls are on.", bundle: .module).hasPrefix("Sets the shutter"))
        #expect(
            String(localized: "Sets the aperture while Manual Controls are on, on a lens that can change it.", bundle: .module)
                .hasPrefix("Sets the aperture"))
        #expect(CameraControlText.useFooter != CameraControlText.shutterFooter)
        #expect(CameraControlText.rowExplanation == Text("Choose what a light press on the Camera Control changes.", bundle: .module))
    }

    @Test func theButtonsLabelsAreTheScreensTexts() {
        let labels = CameraControlButton.labels
        #expect(labels.title(.iso) == "ISO")
        #expect(labels.title(.lens) == "Lens")
        #expect(labels.symbolName(.shutter) == "timer")
        #expect(labels.value(.iso, 200) == ControlText.value(200, of: .iso))
        #expect(labels.value(.exposureCompensation, 1) == ControlText.value(1, of: .exposureCompensation))
    }

    @Test func aLensIsNamedByItsButtonOrItsName() {
        let ultraWide = Lens(id: "u", kind: .ultraWide, bayerRAWFormat: nil, magnification: 0.5)
        let front = Lens(id: "f", kind: .front, bayerRAWFormat: nil, magnification: nil)
        #expect(CameraControlText.name(of: ultraWide) == "0.5×")
        #expect(CameraControlText.name(of: front) == "Front")
        #expect(CameraControlButton.labels.lens(ultraWide) == "0.5×")
    }

    @Test func thePageTurnsASettingOnAndOff() {
        let settings = NopeSettings(defaults: MemoryDefaults(name: "CameraControlSettingsTests.page"))
        #expect(settings.captureControlItems.isEmpty, "off by default")
        settings.setCaptureControl(.lens, isOn: true)
        settings.setCaptureControl(.exposureCompensation, isOn: true)
        #expect(settings.captureControlItems == [.exposureCompensation, .lens])
        #expect(CameraControlText.summary(settings.captureControlItems) == Text(verbatim: "2 of 5"))
        settings.setCaptureControl(.lens, isOn: false)
        #expect(settings.captureControlItems == [.exposureCompensation])
        _ = CameraControlSettingsView(settings: settings).body
    }
}
