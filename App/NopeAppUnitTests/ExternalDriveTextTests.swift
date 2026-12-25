import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The words of recording to an external drive, and the choices of Record To (issue #251;
/// docs/design/release-1.3.md, sections 3 and 8).
@MainActor
struct ExternalDriveTextTests {
    static let drive = ExternalDrive(id: "ssd", name: "T7", freeBytes: 1)

    /// A recording saved to the drive.
    static func saved(
        as fileName: String = "IMG_0001.MOV", clip: String? = nil, end: RecordingEnd = .person,
        signature: RecordingSignature = .off, isMissingTimecode: Bool = false, isUnevenlySpaced: Bool = false
    ) throws -> SavedRecording {
        SavedRecording(
            duration: 3, byteCount: 10, plan: try #require(VideoControlsTests.plan(.standard)), end: end, signature: signature,
            isMissingTimecode: isMissingTimecode, isUnevenlySpaced: isUnevenlySpaced,
            place: .drive(drive, fileName: fileName, clipName: clip))
    }

    @Test func aPlaceHasAName() {
        #expect(["This iPhone", "This iPad"].contains(ExternalDriveText.name(of: .device)))
        #expect(ExternalDriveText.name(of: .drive(Self.drive)) == "T7")
        #expect(ExternalDriveText.name(of: ExternalDrive(id: "a", name: "", freeBytes: nil)) == "External Drive")
        #expect(ExternalDriveText.name(of: .missingDrive) == "Drive not connected")
    }

    /// The drive is the format line's first value, in words, and nothing shows for the device.
    @Test func theFormatLineStartsWithTheDrive() throws {
        let plan = try #require(VideoControlsTests.plan(.standard))
        let line = { VideoText.formatLine(plan, place: $0, isRecording: $1) }
        #expect(line(.device, true) == factLine("HEVC · Processed · 4K · 30 fps"))
        #expect(line(.drive(Self.drive), false) == factLine("Drive · HEVC · Processed · 4K · 30 fps"))
        #expect(line(.drive(Self.drive), true) == factLine("Recording to T7 · HEVC · Processed · 4K · 30 fps"))
        let lapse = try #require(VideoControlsTests.plan(.standard, timeLapse: TimeLapse(interval: nil, playbackRate: 30)))
        #expect(VideoText.formatLine(lapse, place: .drive(Self.drive)).hasPrefix(factLine("Drive · Time-lapse, automatic interval · ")))
        #expect(line(.missingDrive, false) == factLine("Drive not connected · HEVC · Processed · 4K · 30 fps"))
    }

    @Test func everyDriveSymbolExists() {
        #expect(ExternalDriveText.symbol(for: .device, isRecording: true) == nil)
        let symbols = [
            ExternalDriveText.symbol(for: .drive(Self.drive), isRecording: false),
            ExternalDriveText.symbol(for: .drive(Self.drive), isRecording: true),
            ExternalDriveText.symbol(for: .missingDrive, isRecording: false),
        ].compactMap(\.self)
        #expect(Set(symbols).count == 3)
        for symbol in symbols { #expect(UIImage(systemName: symbol) != nil, "\(symbol)") }
    }

    @Test func theStartAndTheResultNameTheDrive() throws {
        #expect(ExternalDriveText.started(.device) == VideoText.started)
        #expect(ExternalDriveText.started(.drive(Self.drive)) == "Recording to T7")
        #expect(VideoText.announcement(for: .saved(try Self.saved())) == "Video saved to T7.")
        #expect(VideoText.saved(try Self.saved(signature: .signed)) == "Video saved to T7 and signed.")
        #expect(VideoText.saved(try Self.saved(as: "Kitchen_T3.mov", clip: "Kitchen_T3")) == "Video saved to T7.")
        #expect(RecordingNotice(.saved(try Self.saved())) == nil)
    }

    /// A file that couldn't get its clip name says so.
    @Test func anotherNameIsSaid() throws {
        let sentence = "The file couldn't get its clip name. It has the name the device gave it."
        let alone = try #require(RecordingNotice(.saved(try Self.saved(clip: "Kitchen_T3"))))
        #expect(alone.title == "Video Saved Under Another Name" && alone.sentence == sentence)
        let untimed = try #require(RecordingNotice(.saved(try Self.saved(clip: "Kitchen_T3", isMissingTimecode: true))))
        #expect(untimed.title == "Video Saved Without Timecode" && untimed.sentence.hasSuffix(sentence))
        let uneven = try #require(RecordingNotice(.saved(try Self.saved(clip: "Kitchen_T3", isUnevenlySpaced: true))))
        #expect(uneven.title == "Time-lapse Saved Unevenly Spaced")
        #expect(uneven.sentence == "\(VideoText.unevenTimeLapse) \(sentence)")
        #expect(ExternalDriveText.otherName(.photos) == nil)
    }

    /// What became of a recording never claims more than the app checked.
    @Test func theDrivesFailuresSayWhatToDo() throws {
        let full = try #require(RecordingNotice(.saved(try Self.saved(end: .storageFull))))
        #expect(full.title == "Recording Stopped" && full.sentence.hasPrefix("The drive is full. What was recorded is saved."))
        let removed = try #require(RecordingNotice(.failed(.driveDisconnected, .driveDisconnected)))
        #expect(removed.title == "Recording Stopped" && removed.sentence.contains("may be on it"))
        for error in [RecordingError.driveNotConnected, .driveFull, .driveDisconnected] {
            #expect(VideoText.sentence(for: error).hasSuffix("in Record To."))
        }
        #expect(VideoText.sentence(for: .driveAccessDenied).contains("isn't allowed to use drives"))
    }

    /// The chosen drive stays in the list while it isn't connected, so the page says why.
    @Test func theChoicesAreTheDeviceAndTheDrives() {
        #expect(RecordToSettingsView.choices([], chosen: nil) == [nil])
        #expect(RecordToSettingsView.choices([Self.drive], chosen: "ssd") == [nil, "ssd"])
        #expect(RecordToSettingsView.choices([Self.drive], chosen: "other") == [nil, "ssd", "other"])
    }

    /// The page draws in each state of the access, and with each kind of drive.
    @Test func thePageIsDrawnInEveryState() async {
        let slow = ExternalDrive(id: "stick", name: "Stick", freeBytes: nil, isRecommended: false)
        for access in DriveAccess.allCases {
            for drives in [[], [Self.drive, slow]] {
                let model = CameraModel(
                    driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
                    backend: SimulatedCaptureBackend(
                        permission: .authorized, capabilities: DeviceCapabilities(lenses: []),
                        capturePreference: .bayerRAWWhereAvailable))
                model.video.storage = SimulatedExternalStorage(drives: drives, access: access)
                let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
                settings.changeVideo { $0.driveID = "other" }
                await model.send(.start)
                let page = UIHostingController(rootView: RecordToSettingsView(settings: settings, camera: model))
                #expect(page.sizeThatFits(in: CGSize(width: 393, height: 852)).height > 0)
            }
        }
    }
}
