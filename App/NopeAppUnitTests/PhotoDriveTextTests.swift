import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The words of saving photos to an external drive: the camera's warnings, Last Photo and Save To
/// (issue #251).
@MainActor
struct PhotoDriveTextTests {
    static let drive = ExternalDrive(id: "ssd", name: "T7", freeBytes: 1_000_000_000_000)

    /// The device's storage and battery, with room for many photos.
    private struct RoomyDevice: DeviceStatusReading {
        func availableStorageBytes() -> Int64? { 1_000_000_000_000 }
        func battery() -> BatteryReading? { nil }
    }

    /// A running camera with these drives, saving its photos to the drive "ssd".
    static func context(
        _ drives: [ExternalDrive], access: DriveAccess = .allowed, chosen: String? = "ssd"
    ) async -> CameraControlContext {
        let model = CameraModel(
            driveOptions: DriveConfig.options, timingOptions: TimingConfig.options,
            backend: SimulatedCaptureBackend(
                permission: .authorized,
                capabilities: DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")]),
                capturePreference: .bayerRAWWhereAvailable),
            deviceStatusReader: RoomyDevice())
        model.video.storage = SimulatedExternalStorage(drives: drives, access: access)
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.setPhotoDrive(chosen)
        model.saveSettings = settings.save
        await model.send(.start)
        model.deviceStatus.refresh()
        return CameraControlContext(model: model, settings: settings)
    }

    /// The drive and storage warnings, as the camera shows them.
    static func warnings(_ context: CameraControlContext) -> [CameraWarning] {
        CameraWarnings.current(context, lastSignature: nil).filter { ["photoDrive", "storage"].contains($0.id) }
    }

    /// A photo saved to a place, whose preview the app no longer holds.
    static func photo(_ place: PhotoPlace) -> SessionPhoto {
        var saved = SavedPhoto(formats: [.raw, .heif], isProcessedFallback: false, signature: .signed, metadata: [:])
        saved.place = place
        return SessionPhoto(
            id: 1, photo: saved, lens: nil, takenAt: Date(timeIntervalSince1970: 0), preview: nil, previewWasReleased: true)
    }

    // MARK: - The camera

    @Test func nothingShowsWhileTheDriveTakesThePhotos() async {
        #expect(Self.warnings(await Self.context([Self.drive])).isEmpty)
        #expect(Self.warnings(await Self.context([], chosen: nil)).isEmpty)
    }

    /// The format status names the drive to VoiceOver, and draws it in every form.
    @Test func theFormatStatusShowsTheDrive() {
        #expect(FormatChip.spokenDrive(Self.drive) == "Drive, T7")
        func width(_ drive: ExternalDrive?, isSaving: Bool = false, size: DynamicTypeSize = .large) -> CGFloat {
            let chip = FormatChip(format: .bayerRAW(pixelFormat: "bggr"), savedFormats: [.raw], drive: drive, isSaving: isSaving) {}
            return UIHostingController(rootView: chip.environment(\.dynamicTypeSize, size)).sizeThatFits(in: CGSize(width: 1200, height: 852)).width
        }
        #expect(width(Self.drive) > width(nil))
        #expect(width(Self.drive, isSaving: true) > width(nil))
        #expect(width(Self.drive, size: .accessibility1) > width(nil, size: .accessibility1))
    }

    /// At accessibility text sizes the LUT's name is shown with a drive too: it stands under the format,
    /// so the status is taller with a name than without. The word "Drive" is only tried below those sizes.
    @Test func theFormatStatusShowsTheLUTsNameWithADriveAtTheLargestTextSizes() {
        #expect(FormatChip.fitsDriveWord(hasDrive: true, isAccessibilitySize: false))
        #expect(!FormatChip.fitsDriveWord(hasDrive: true, isAccessibilitySize: true))
        #expect(!FormatChip.fitsDriveWord(hasDrive: false, isAccessibilitySize: false))
        #expect(!FormatChip.fitsDriveWord(hasDrive: false, isAccessibilitySize: true))
        func height(styleName: String?) -> CGFloat {
            let chip = FormatChip(format: .bayerRAW(pixelFormat: "bggr"), savedFormats: [.raw], styleName: styleName, drive: Self.drive) {}
            return UIHostingController(rootView: chip.environment(\.dynamicTypeSize, .accessibility3))
                .sizeThatFits(in: CGSize(width: 402, height: 852)).height
        }
        #expect(height(styleName: "Warm") > height(styleName: nil))
    }

    /// Where the line is short, the LUT's name and then "Drive" go before the format's name wraps.
    @Test func theFormatStatusKeepsOneLineWhereItIsShort() {
        func size(_ drive: ExternalDrive?, style: String?, width: CGFloat) -> CGSize {
            let chip = FormatChip(
                format: .bayerRAW(pixelFormat: "bggr"), savedFormats: [.raw, .heif, .jpeg], styleName: style, drive: drive) {}
            return UIHostingController(rootView: chip).sizeThatFits(in: CGSize(width: width, height: 852))
        }
        let alone = size(nil, style: nil, width: 1200)
        let word = size(Self.drive, style: nil, width: 1200)
        let whole = size(Self.drive, style: "Portrait at Dusk", width: 1200)
        #expect(whole.width > word.width && word.width > alone.width)
        // Its own width, rounded to a pixel, still holds the line that was measured in it. The line
        // may report a pixel less in that room; the next shorter one is far narrower.
        #expect(abs(size(Self.drive, style: "Portrait at Dusk", width: whole.width - 0.5).width - whole.width) <= 0.5)
        #expect(abs(size(Self.drive, style: "Portrait at Dusk", width: word.width - 0.5).width - word.width) <= 0.5)
        // Two points short of the LUT's name, then of the word.
        let withoutName = size(Self.drive, style: "Portrait at Dusk", width: whole.width - 2)
        #expect(withoutName.width <= word.width + 0.5 && withoutName.height == alone.height)
        let symbolOnly = size(Self.drive, style: "Portrait at Dusk", width: word.width - 2)
        #expect(symbolOnly.width < word.width && symbolOnly.width > alone.width)
        #expect(symbolOnly.height == alone.height)
    }

    /// The result names the drive only when every photo of the press is on it, and always says
    /// whether they are signed.
    @Test func theResultNamesTheDrive() {
        func saved(_ place: PhotoPlace, _ signature: SignatureStatus = .signed) -> SavedPhoto {
            var photo = SavedPhoto(formats: [.raw], isProcessedFallback: false, signature: signature, metadata: [:])
            photo.place = place
            return photo
        }
        let onDrive = PhotoPlace.drive(Self.drive)
        #expect(CaptureMessages.message(forSaved: [saved(onDrive)]) == "Photo saved to T7. Signed.")
        #expect(CaptureMessages.message(forSaved: [saved(onDrive), saved(onDrive), saved(onDrive)]) == "3 photos saved to T7. Signed.")
        for reason in [SignatureStatus.unsigned(.turnedOff), .unsigned(.unavailable), .unsigned(.failed), .unsigned(.signedFileFailedCheck)] {
            let usual = CaptureMessages.message(for: reason)
            let message = CaptureMessages.message(forSaved: [saved(onDrive, reason)])
            #expect(message.replacing("Photo saved to T7.", with: "Saved.") == usual)
            #expect(CaptureMessages.message(forSaved: [saved(onDrive), saved(onDrive, reason)]).hasPrefix("2 photos saved to T7. Not signed"))
        }
        #expect(CaptureMessages.message(forSaved: [saved(.photosInstead(.full))]) == "Saved and signed.")
        #expect(CaptureMessages.message(forSaved: [saved(onDrive), saved(.photosInstead(.full)), saved(onDrive)]) == "3 photos saved and signed.")
    }

    /// Photos meant for a drive that isn't there go to Photos, and the camera says so.
    @Test func aDriveThatIsntThereIsSaid() async throws {
        let missing = try #require(Self.warnings(await Self.context([])).first)
        #expect(missing.id == "photoDrive" && missing.title == "Saving to Photos")
        #expect(missing.explanation == PhotoDriveText.sentence(for: .notConnected))
        let denied = try #require(Self.warnings(await Self.context([Self.drive], access: .denied)).first)
        #expect(denied.title == "Saving to Photos" && denied.explanation == PhotoDriveText.sentence(for: .accessDenied))
    }

    /// Every reason says that the photos are in Photos, each in its own words.
    @Test func everyReasonSaysWhereThePhotosAre() {
        let sentences = PhotoDriveProblem.allCases.map(PhotoDriveText.sentence)
        #expect(Set(sentences).count == PhotoDriveProblem.allCases.count)
        for sentence in sentences { #expect(sentence.contains("Photos"), "\(sentence)") }
    }

    /// A nearly full drive is named as the drive, not as this device's storage.
    @Test func aNearlyFullDriveIsSaid() async throws {
        let full = try #require(Self.warnings(await Self.context([ExternalDrive(id: "ssd", name: "T7", freeBytes: 0)])).first)
        #expect(full.id == "storage" && full.title == "Drive Almost Full")
        #expect(full.explanation == "The next photo may not fit on the drive. One that doesn't fit is saved to Photos.")
        #expect(PhotoDriveText.almostFull(.low(photosThatFit: 7)) == "Photos that still fit on the drive: about 7. One that doesn't fit is saved to Photos.")
    }

    // MARK: - Last Photo

    /// A photo on a drive is never said to be in Photos.
    @Test func lastPhotoSaysWhichDrive() {
        let spoken = PhotoViewerFacts.spokenValue(of: Self.photo(.drive(Self.drive)), isZoomed: false)
        #expect(spoken.hasSuffix("There is no preview of this photo here. To see it in full, open it from the drive."))
        #expect(spoken.hasPrefix("Photo saved to T7. Signed."))
        #expect(!spoken.contains("Photos"))
        for place in [PhotoPlace.photos, .photosInstead(.notConnected)] {
            #expect(PhotoViewerFacts.spokenValue(of: Self.photo(place), isZoomed: false).contains("Saved in Photos"))
        }
    }

    /// The facts end with the drive, and nothing sends the person to Photos for the photo.
    @Test func theFactsNameTheDrive() {
        let photo = Self.photo(.drive(Self.drive))
        #expect(PhotoViewerFacts.columnFactLines(of: photo, in: [photo]).last == "On T7")
        #expect(PhotoViewerFacts.factsValue(of: photo).hasSuffix("On T7"))
        #expect(!PhotoViewerFacts.factsValue(of: Self.photo(.photos)).contains("On "))
        #expect(PhotoDriveText.shareUnavailable.contains("Share it from the drive"))
        #expect(PhotoDriveText.shareNote != ShareText.note)
    }

    @Test func thePageWithoutAPreviewIsDrawn() {
        let fallback = PhotoViewerFallback(thumbnail: nil, drive: Self.drive)
        #expect(UIHostingController(rootView: fallback).sizeThatFits(in: CGSize(width: 393, height: 852)).height > 0)
        #expect(PhotoDriveText.clearHint != PhotoViewerText.clearHint)
    }

    // MARK: - Settings

    @Test func eachChoiceHasAName() {
        #expect(PhotoDriveText.name(ofChoice: nil, connected: [Self.drive]) == "Photos")
        #expect(PhotoDriveText.name(ofChoice: "ssd", connected: [Self.drive]) == "T7")
        #expect(PhotoDriveText.name(ofChoice: "ssd", connected: []) == "Drive not connected")
        // The row in Settings says where photos go now.
        #expect(PhotoDriveText.summary(ofChoice: nil, connected: [Self.drive]) == "Photos")
        #expect(PhotoDriveText.summary(ofChoice: "ssd", connected: [Self.drive]) == "T7")
        #expect(PhotoDriveText.summary(ofChoice: "ssd", connected: []) == "Photos · No drive")
    }

    /// The row is found by what people call a drive, and only on a device that can use one.
    @Test func theRowNeedsADevicesDrives() {
        #expect(!SettingsSearch.Availability().offers(.savePhotosTo))
        let offered = SettingsSearch.Availability(offersPhotoDrives: true)
        #expect(offered.offers(.savePhotosTo))
        #expect(SettingsSearch.settings(matching: "SSD", availability: offered).contains(.savePhotosTo))
        #expect(SettingsID.savePhotosTo.navigationPath == [.savePhotosTo])
    }

    /// The page draws in each state of the access, and with each kind of drive.
    @Test func thePageIsDrawnInEveryState() async {
        let slow = ExternalDrive(id: "stick", name: "Stick", freeBytes: nil, isRecommended: false, concerns: [.slow])
        for access in DriveAccess.allCases {
            for drives in [[], [Self.drive, slow]] {
                let context = await Self.context(drives, access: access, chosen: "other")
                let page = UIHostingController(rootView: SavePhotosToSettingsView(settings: context.settings, camera: context.model))
                #expect(page.sizeThatFits(in: CGSize(width: 393, height: 852)).height > 0)
            }
        }
    }
}
