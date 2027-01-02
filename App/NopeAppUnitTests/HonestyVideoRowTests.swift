import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The Honesty screen's Video section (issue #22; docs/design/release-1.3.md, section 7): which
/// entries a device shows, the way to it from Settings › Video, and its approved words.
struct HonestyVideoRowTests {
    /// What a device with one lens that records the formats can do.
    static func capabilities(_ formats: [VideoFormat]) -> VideoCapabilities {
        VideoCapabilities(options: [
            "wide": formats.map {
                VideoFormatOption(
                    format: $0, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30])
            }
        ])
    }

    /// The entries every device that records shows, in order.
    static let always: [HonestyVideoRow] = [.stabilization, .noHDR, .sound, .microphone, .temporaryFile, .lockScreen]

    @Test func aDeviceThatCantRecordHasNoEntries() {
        #expect(HonestyVideoRow.rows(capabilities: .none, offersDrives: true).isEmpty)
    }

    @Test func aFormatsEntryShowsOnlyWhereALensHasIt() {
        #expect(HonestyVideoRow.rows(capabilities: Self.capabilities([.standard]), offersDrives: false) == [.standard] + Self.always)
        #expect(
            HonestyVideoRow.rows(capabilities: Self.capabilities([.appleLogProRes, .appleLogProResProxy]), offersDrives: false)
                == [.appleLog] + Self.always)
        #expect(HonestyVideoRow.rows(capabilities: Self.capabilities([.proResRAW]), offersDrives: false) == [.proResRAW] + Self.always)
        #expect(HonestyVideoRow.rows(capabilities: Self.capabilities([.standardProRes]), offersDrives: false) == [.standard] + Self.always)
        #expect(
            HonestyVideoRow.rows(capabilities: Self.capabilities(VideoFormat.allCases), offersDrives: true)
                == HonestyVideoRow.allCases)
    }

    @Test func theEntryOnDrivesShowsOnlyWhereTheDeviceRecordsToOne() {
        let capabilities = Self.capabilities([.standard])
        #expect(!HonestyVideoRow.rows(capabilities: capabilities, offersDrives: false).contains(.drive))
        #expect(HonestyVideoRow.rows(capabilities: capabilities, offersDrives: true).last == .drive)
    }

    @Test func eachFormatHasItsEntry() {
        let entries: [VideoFormat.Picture: HonestyVideoRow] = [
            .raw: .proResRAW, .appleLog2: .appleLog2, .appleLog: .appleLog, .standard: .standard,
        ]
        for format in VideoFormat.allCases {
            #expect(HonestyVideoRow(format) == entries[format.picture], "\(format)")
        }
    }

    /// The approved words, as the maintainer approved them on 2026-12-23: a change needs a new
    /// approval.
    static let approved: [String] = [
        "What Video Formats Still Process",
        "Apple Log keeps more light and color than standard video, for editing later. The camera still reduces noise and develops each frame before the app receives it, and the app can't turn that off.",
        "Apple Log 2 keeps more light and color than standard video, for editing later. The camera still reduces noise and develops each frame before the app receives it, and the app can't turn that off.",
        "The camera processes standard video before the app receives it, with noise reduction, sharpening and tone changes. The app can't turn that off.",
        "Stabilization Is Your Choice",
        "Photivra Nope Camera doesn't ask the camera to steady a video unless you choose a level in Stabilization. Then the camera crops and warps each frame, and the camera screen says Stabilized and names the level. The Cinematic levels crop more than Standard. Every level also uses optical stabilization on a lens that has it.",
        "No Video HDR",
        "Photivra Nope Camera keeps video HDR off and never merges frames itself. The camera's own noise reduction may use more than one frame, and the app can't turn that off.",
        "Video Sound",
        "The Microphone Is Used Only in Video",
        "Photivra Nope Camera uses the microphone only in Video, while Sound is on. It listens before you record too, so the level meter can show the sound. That sound isn't kept.",
        "A Video Is a Temporary File First",
        "A video is too large to keep in memory, so it is written to a temporary file while you record. The file is deleted once the video is saved. If the app closes before that, the video is lost, and the file is deleted the next time the app opens.",
        "Videos on a Drive",
        "A video recorded to a drive is written only there. iOS gives the app that one file. The app doesn't open or list your other files. It sees the drive's name and free space, and checks whether a file name is taken. If the drive is removed too early, the file on it wasn't checked, and it may hold details you turned off. A drive can keep its own date and time for each file, also while Date and Time Taken is off.",
    ]

    @Test func theApprovedWordsAreInTheCatalog() throws {
        for text in Self.approved {
            #expect(try HonestyLimitsCatalogTests.texts(text).contains(text))
        }
    }

    /// The words on the Lock Screen camera, which wait for the maintainer's approval.
    @Test func theWordsOnTheLockScreenCameraAreInTheCatalog() throws {
        for text in [
            "Videos From the Lock Screen",
            "The Lock Screen camera records while the device is locked, so the app can read a video's temporary file then, also with Finish Saving While Locked off. Otherwise it couldn't save the video. If you close that camera while it records, it saves what it can in the short time iOS gives, and the video may be lost.",
        ] {
            #expect(try HonestyLimitsCatalogTests.texts(text).contains(text))
        }
    }

    /// The words of ProRes RAW, which wait for the maintainer's approval. They never say that the
    /// file is untouched without saying "As little processing as the camera allows".
    @Test func theWordsOfProResRAWAreInTheCatalog() throws {
        let text =
            "ProRes RAW keeps the sensor's data, one frame at a time, for an editor to develop. As little processing as the camera allows. While Lens Correction Instructions is on, the file keeps the lens's correction data for your editor. The picture in it is not corrected."
        #expect(try HonestyLimitsCatalogTests.texts(text).contains(text))
    }

    @Test func everyEntryHasWordsOfItsOwn() {
        let titles = HonestyVideoRow.allCases.map { String(describing: HonestyVideoText.title(of: $0)) }
        let texts = HonestyVideoRow.allCases.map { String(describing: HonestyVideoText.text(of: $0)) }
        #expect(Set(titles).count == HonestyVideoRow.allCases.count)
        #expect(Set(texts).count == HonestyVideoRow.allCases.count)
        #expect(HonestyVideoRow.allCases.allSatisfy { $0.id == $0 })
    }

    /// A link to the section opens the Honesty page at it. The page has one place, under More on the
    /// Settings list; the Video page holds no row for it (the maintainer's decision of 2026-12-29).
    @MainActor
    @Test func aLinkToTheSectionOpensTheHonestyPageAtIt() {
        let navigation = SettingsNavigation()
        navigation.open(.honestyVideo)
        #expect(navigation.path == [.honesty])
        #expect(navigation.scrollTarget == .honestyVideo)
        #expect(!VideoSettingsRows.Group.allCases.flatMap(VideoSettingsRows.all(in:)).contains(.honestyVideo))
        #expect(SettingsID.honestyVideo.page == .honesty)
        #expect(SettingsID.honestyVideo.group == .more)
        #expect(!SettingsSearch.searchable.contains(.honestyVideo))
        #expect(String(localized: SettingsText.title(of: .honestyVideo)) == "What Video Formats Still Process")
    }
}
