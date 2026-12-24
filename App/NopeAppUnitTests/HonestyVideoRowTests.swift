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
    static let always: [HonestyVideoRow] = [.stabilization, .noHDR, .sound, .microphone, .temporaryFile]

    @Test func aDeviceThatCantRecordHasNoEntries() {
        #expect(HonestyVideoRow.rows(capabilities: .none, offersDrives: true).isEmpty)
    }

    @Test func aFormatsEntryShowsOnlyWhereALensHasIt() {
        #expect(HonestyVideoRow.rows(capabilities: Self.capabilities([.standard]), offersDrives: false) == [.standard] + Self.always)
        #expect(
            HonestyVideoRow.rows(capabilities: Self.capabilities([.appleLogProRes, .appleLogHEVC]), offersDrives: false)
                == [.appleLog] + Self.always)
        #expect(
            HonestyVideoRow.rows(capabilities: Self.capabilities(VideoFormat.allCases), offersDrives: true)
                == HonestyVideoRow.allCases.filter { $0 != .noHDR })
    }

    /// A device that records HDR doesn't say that there is none (V42).
    @Test func noVideoHDRIsSaidOnlyWhereThereIsNone() {
        let rows = HonestyVideoRow.rows(capabilities: Self.capabilities([.standard, .hdrHEVC]), offersDrives: false)
        #expect(rows == [.standard, .hdr, .stabilization, .hdrIsAChoice, .sound, .microphone, .temporaryFile])
    }

    /// The new words wait for the maintainer's approval.
    @Test func theWordsOnHDRAreInTheCatalog() throws {
        for text in [
            "HEVC HDR · Processed",
            "Plays in HDR without editing. The camera can combine several exposures in each frame, and the app can't turn that off.",
            "HDR video keeps more light and color than standard video and plays without editing. It is the most processed format: besides noise reduction, sharpening and tone changes, the camera can combine normal and short exposures in each frame, and iOS adds Dolby Vision data that tells a screen how to show it. The app can't turn that off.",
            "Video HDR Is Your Choice",
            "Photivra Nope Camera keeps video HDR off unless you choose the format HEVC HDR · Processed. The app never merges frames itself. In every format, the camera's own noise reduction may use more than one frame, and the app can't turn that off.",
        ] {
            #expect(try HonestyLimitsCatalogTests.texts(text).contains(text))
        }
    }

    @Test func theEntryOnDrivesShowsOnlyWhereTheDeviceRecordsToOne() {
        let capabilities = Self.capabilities([.standard])
        #expect(!HonestyVideoRow.rows(capabilities: capabilities, offersDrives: false).contains(.drive))
        #expect(HonestyVideoRow.rows(capabilities: capabilities, offersDrives: true).last == .drive)
    }

    @Test func eachFormatHasItsEntryAndProResRAWHasNone() {
        #expect(HonestyVideoRow(.appleLogProRes) == .appleLog)
        #expect(HonestyVideoRow(.appleLogHEVC) == .appleLog)
        #expect(HonestyVideoRow(.appleLog2ProRes) == .appleLog2)
        #expect(HonestyVideoRow(.appleLog2HEVC) == .appleLog2)
        #expect(HonestyVideoRow(.standard) == .standard)
        #expect(HonestyVideoRow(.hdrHEVC) == .hdr)
        #expect(HonestyVideoRow(.proResRAW) == nil)
    }

    /// The approved words, as the maintainer approved them on 2026-12-23: a change needs a new
    /// approval.
    static let approved: [String] = [
        "What Video Formats Still Process",
        "Apple Log keeps more light and color than standard video, for editing later. The camera still reduces noise and develops each frame before the app receives it, and the app can't turn that off.",
        "Apple Log 2 keeps more light and color than standard video, for editing later. The camera still reduces noise and develops each frame before the app receives it, and the app can't turn that off.",
        "The camera processes standard video before the app receives it, with noise reduction, sharpening and tone changes. The app can't turn that off.",
        "Stabilization Is Your Choice",
        "Photivra Nope Camera doesn't ask the camera to steady a video unless you turn on Stabilization. Then the camera crops and warps each frame, and the camera screen says Stabilized.",
        "No Video HDR",
        "Photivra Nope Camera keeps video HDR off and never merges frames itself. The camera's own noise reduction may use more than one frame, and the app can't turn that off.",
        "Video Sound",
        "The Microphone Is Used Only in Video",
        "Photivra Nope Camera uses the microphone only in Video, while Sound is on. It listens before you record too, so the level meter can show the sound. That sound isn't kept.",
        "A Video Is a Temporary File First",
        "A video is too large to keep in memory, so it is written to a temporary file while you record. The file is deleted once the video is saved. If the app closes before that, the video is lost, and the file is deleted the next time the app opens.",
        "Videos on a Drive",
        "A video recorded to a drive is written only there. iOS gives the app that one file, and the app sees nothing else on the drive. If the drive is removed too early, the file on it wasn't checked, and it may hold details you turned off.",
    ]

    @Test func theApprovedWordsAreInTheCatalog() throws {
        for text in Self.approved {
            #expect(try HonestyLimitsCatalogTests.texts(text).contains(text))
        }
    }

    @Test func everyEntryHasWordsOfItsOwn() {
        let titles = HonestyVideoRow.allCases.map { String(describing: HonestyVideoText.title(of: $0)) }
        let texts = HonestyVideoRow.allCases.map { String(describing: HonestyVideoText.text(of: $0)) }
        #expect(Set(titles).count == HonestyVideoRow.allCases.count)
        #expect(Set(texts).count == HonestyVideoRow.allCases.count)
        #expect(HonestyVideoRow.allCases.allSatisfy { $0.id == $0 })
    }

    /// The row on the Video page opens the Honesty page at the section, and Back returns there.
    @MainActor
    @Test func theVideoPagesRowOpensTheSection() {
        let navigation = SettingsNavigation()
        navigation.open(.video)
        let before = navigation.path
        navigation.pushHonestyVideoSection()
        #expect(navigation.path == before + [.honesty])
        #expect(navigation.scrollTarget == .honestyVideo)
        #expect(SettingsID.honestyVideo.page == .honesty)
        #expect(SettingsID.honestyVideo.group == .more)
        #expect(!SettingsSearch.searchable.contains(.honestyVideo))
        #expect(String(localized: SettingsText.title(of: .honestyVideo)) == "What Video Formats Still Process")
    }
}
