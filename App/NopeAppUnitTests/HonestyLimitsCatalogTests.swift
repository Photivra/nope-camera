import Foundation
import Testing

/// The Honesty entries group K writes (docs/plans/1.1.0.md, 3.14, 3.17, 3.55, 3.73 and 3.74; design
/// strings 116 to 121, 132, 147, 176 and 328), read from `Honesty.xcstrings`: each is there, none
/// promises safety, "proof" appears only as "not proof", and the device-named entries have their
/// iPad variants.
struct HonestyLimitsCatalogTests {
    /// Every English text of an entry: the key, its value and its variants.
    static func texts(_ key: String) throws -> [String] {
        let data = try Data(contentsOf: FeedbackCatalogTests.resources.appending(path: "Honesty.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: Any])
        let entry = try #require(strings[key] as? [String: Any], "\(key) is in Honesty")
        var texts = [key]
        let english = (entry["localizations"] as? [String: Any])?["en"] as? [String: Any]
        if let value = (english?["stringUnit"] as? [String: Any])?["value"] as? String { texts.append(value) }
        if let device = (english?["variations"] as? [String: Any])?["device"] as? [String: Any] {
            texts += device.values.compactMap { (($0 as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String }
        }
        return texts
    }

    /// The headings and statements of the entries, in the screen's order.
    static let entries: [(title: String, text: String)] = [
        ("No AI Image Processing", "Photivra Nope Camera adds no AI image processing. It has no machine-learning models, no AI enhancement and no generated pixels. A RAW photo is one frame from the sensor. A HEIF or JPEG copy is developed by the app from that same single frame, with no frames merged. On a lens that can't save RAW, the phone processes the photo before the app receives it; the app can't turn that off or say what it includes. The camera also processes video before the app receives it. The comparison shot is the phone's fully processed photo, on purpose."),
        ("A Preview Inside RAW Files", "Each RAW file holds a small preview picture, made from the same RAW data, so file browsers can show a thumbnail, unless you turn off Preview in RAW Files under Details in Each File. The preview is processed; the RAW data is not. The preview holds no details of its own, and a signature covers it with the rest of the file."),
        ("Sharing from the App", "Share in Photivra Nope Camera sends the file as saved, or a copy without optional details, as you choose in When Sharing. The app you send it to may rename it or add its own details."),
        ("What the App Leaves on This iPhone", "Photivra Nope Camera keeps your settings. It adds nothing about your photos and videos to system search or the clipboard, and removes its temporary files after each save and share, or the next time it opens if it was closed before that."),
        ("The Lock Screen Camera's Settings", "The Lock Screen camera uses a copy of your settings. Photivra Nope Camera sends it each change, and Settings tells you when it knows one has not arrived."),
        ("Copies Outside the App", "A copy you shared, or saved somewhere else, is held by the person, app or service that has it. Photivra Nope Camera can't reach, change or delete it."),
        ("Backups to a Computer", "A backup of this iPhone to a Mac or PC is not encrypted unless you select Encrypt local backup."),
        ("Updates to the App", "An update to Photivra Nope Camera can read everything the app can read, and could add a network connection this version does not have. The app can't protect against its own updates."),
    ]

    static let totals =
        "The App Store gives the developer totals from Apple's own records, such as how many times the app was viewed in the store and downloaded. The app itself sends nothing."

    static let signing =
        "Photos and videos aren't signed unless you turn on Sign Each File in Photivra Nope Camera's settings. A cryptographically signed file lets anyone check that it hasn't changed since it was signed. The signature names the app and its version as the maker. It is not proof: anyone could make a file that says the same. It doesn't identify you or your device."

    static var allKeys: [String] {
        entries.flatMap { [$0.title, $0.text] } + [totals, signing, "The Light Meter"]
    }

    @Test func everyEntryIsInTheCatalog() throws {
        for key in Self.allKeys {
            #expect(try !Self.texts(key).isEmpty)
        }
    }

    @Test func noEntryPromisesSafety() throws {
        for key in Self.allKeys {
            for text in try Self.texts(key) {
                let lower = text.lowercased()
                for word in ["safe", "secure", "guarantee", "protects your", "private"] {
                    #expect(!lower.contains(word), "\"\(word)\" in \(text)")
                }
                #expect(!lower.contains("proof") || lower.contains("not proof"), "\"proof\" outside \"not proof\" in \(text)")
            }
        }
    }

    @Test func theNoAIEntryKeepsItsScope() throws {
        let text = Self.entries[0].text
        #expect(text.hasPrefix("Photivra Nope Camera adds no AI image processing."))
        // Never that a photo from a lens that can't save RAW is free of the phone's processing.
        #expect(text.contains("the phone processes the photo before the app receives it"))
        #expect(try Self.texts(text).count == 1)
    }

    @Test func theDeviceNamedEntriesHaveTheirIPadVariants() throws {
        let title = try Self.texts("What the App Leaves on This iPhone")
        #expect(title.contains("What the App Leaves on This iPad"))
        #expect(title.contains("What the App Leaves on This Device"))
        let backups = try Self.texts(Self.entries[6].text)
        #expect(backups.contains("A backup of this iPad to a Mac or PC is not encrypted unless you select Encrypt local backup."))
    }
}
