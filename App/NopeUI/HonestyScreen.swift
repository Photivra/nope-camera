import SwiftUI

/// The Honesty screen: what the app never does, what iOS may still do outside the app's control,
/// and what no app can remove.
///
/// Every statement uses the wording of `docs/research/privacy-claims.md` and is backed by the
/// source cited there (the claim number is in each string's translator comment). Apple setting
/// names appear on this screen only, to help people find each setting. The screen states
/// settings by name and doesn't open them. All wording is in `Honesty.xcstrings` and needs a fluent speaker review in every
/// language before release. VoiceOver reads it top to bottom, one statement at a time.
struct HonestyScreen: View {
    /// The label the lens row shows for the ultra wide lens that can autofocus, such as "0.5×",
    /// or `nil` on a device without one: the entry Lenses Never Switch on Their Own then says
    /// only "move back" (docs/design/device-feedback-1.0.md, section 3).
    let closeUpLensLabel: String?

    /// Whether the system allows silence (`DeviceCapabilities.allowsSilentCapture`): where it
    /// doesn't, the entry The Shutter Sound says that Settings has no Shutter Sound row there
    /// (issue #233, ``ShutterSoundText/honestyText(allowsSilentCapture:)``).
    let allowsSilentCapture: Bool

    /// The entries on video this device shows, or none where the camera can't record.
    let videoRows: [HonestyVideoRow]

    /// Whether this device saves photos to an external drive, so Photos on a Drive is shown.
    let offersPhotoDrives: Bool

    /// Where Settings is, for the entry to scroll to and focus, or `nil` outside Settings.
    @Environment(SettingsNavigation.self) private var navigation: SettingsNavigation?

    /// Whether VoiceOver's focus is on Lenses Never Switch on Their Own.
    @AccessibilityFocusState private var isCloseUpEntryFocused: Bool

    /// Creates the Honesty screen.
    ///
    /// - Parameters:
    ///   - closeUpLensLabel: The lens row's label for the ultra wide lens that can autofocus, or
    ///     `nil` when the device has none. Defaults to `nil`.
    ///   - allowsSilentCapture: Whether the system allows silence; `true`, the default, when not
    ///     known.
    ///   - videoRows: The entries on video (``HonestyVideoRow/rows(capabilities:offersDrives:)``).
    ///     Defaults to none, which leaves the section out.
    ///   - offersPhotoDrives: Whether this device saves photos to an external drive. Defaults to
    ///     `false`, which leaves Photos on a Drive out.
    init(
        closeUpLensLabel: String? = nil, allowsSilentCapture: Bool = true, videoRows: [HonestyVideoRow] = [],
        offersPhotoDrives: Bool = false
    ) {
        self.offersPhotoDrives = offersPhotoDrives
        self.closeUpLensLabel = closeUpLensLabel
        self.allowsSilentCapture = allowsSilentCapture
        self.videoRows = videoRows
    }

    /// The statements, in sections.
    var body: some View {
        // A plain scrolling column rather than a lazy `List`: the screen is static text, and
        // every statement exists from the start for VoiceOver and the accessibility audit.
        ScrollView {
            VStack(alignment: .leading, spacing: NopeSpace.xl) {
                neverSection
                if !videoRows.isEmpty {
                    HonestyVideoSection(rows: videoRows)
                }
                iOSSection
                limitsSection
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(NopeSpace.m)
        }
        .navigationTitle(Text(SettingsText.honesty))
        .modifier(SettingsScrollTarget(navigation: navigation, page: .honesty))
        .onAppear(perform: focusRequestedEntry)
    }

    /// Moves VoiceOver's focus to the entry the close-up hint asked for, once, after the push.
    private func focusRequestedEntry() {
        guard let navigation, navigation.focusTarget == .honestyCloseUpFocus else { return }
        navigation.focusTarget = nil
        Task { @MainActor in
            // After the push and the scroll, so focus lands on the entry on screen.
            try? await Task.sleep(for: .milliseconds(500))
            isCloseUpEntryFocused = true
        }
    }

    /// The last sentence of Lenses Never Switch on Their Own names the ultra wide lens only on a
    /// device whose ultra wide lens can focus.
    private var closeUpFocusText: Text {
        Text(verbatim: Self.closeUpFocusSentence(closeUpLensLabel: closeUpLensLabel))
    }

    /// The statement under Lenses Never Switch on Their Own (issue #273 moved its check from a
    /// UI test to `HonestyLimitsCatalogTests`).
    ///
    /// - Parameter closeUpLensLabel: The lens row's label for the ultra wide lens that can
    ///   autofocus, such as "0.5×", or `nil` where no lens can.
    /// - Returns: The statement; it names the ultra wide lens only when there is a label.
    static func closeUpFocusSentence(closeUpLensLabel: String?) -> String {
        if let closeUpLensLabel {
            String(
                localized:
                    "Photivra Nope Camera never changes lenses for you, not even for a close-up. Each lens is a separate camera with its own sensor, so the photo comes from the lens you chose. Every lens has a closest distance it can focus at. Nearer than that, the picture stays soft. For a close-up, try the Ultra Wide lens (\(closeUpLensLabel)), or move back until the picture is sharp.",
                table: "Honesty", bundle: .module,
                comment: "Honesty statement under Lenses Never Switch on Their Own, on a device whose Ultra Wide lens can autofocus. The value is that lens's label on the lens buttons, such as 0.5×. docs/design/device-feedback-1.0.md, section 3. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: no distance, no other app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        } else {
            String(
                localized:
                    "Photivra Nope Camera never changes lenses for you, not even for a close-up. Each lens is a separate camera with its own sensor, so the photo comes from the lens you chose. Every lens has a closest distance it can focus at. Nearer than that, the picture stays soft. For a close-up, move back until the picture is sharp.",
                table: "Honesty", bundle: .module,
                comment: "Honesty statement under Lenses Never Switch on Their Own, on a device without an Ultra Wide lens that can autofocus. docs/design/device-feedback-1.0.md, section 3. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: no distance, no other app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        }
    }

    /// What the app never does, and how to check.
    private var neverSection: some View {
        HonestySection {
            HonestyStatement(
                title: Text("No Network", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app never goes online. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Photivra Nope Camera contains no networking code and makes no network connections.", tableName: "Honesty", bundle: .module,
                    comment: "Claim 1 in docs/research/privacy-claims.md. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("No Data Collected", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app collects no data. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Photivra Nope Camera contains no analytics, crash-reporting or advertising code, and collects no data.", tableName: "Honesty",
                    bundle: .module,
                    comment: "Claims 3 and 5 in docs/research/privacy-claims.md (Data Not Collected; privacy manifest). Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("Your Photo Library Is Never Read", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app can only add photos to the photo library, never see what is in it. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "Photivra Nope Camera asks to add photos and videos, never to read them. With that permission, iOS doesn't let the app see or change what is in your library. The small pictures the app shows of the photos and videos you just took are kept in memory only, until the app closes. So each time the app opens, the Last Photo spot starts with a button that opens the Photos app.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 29 in docs/research/privacy-claims.md (PHAccessLevel.addOnly); docs/PRIVACY.md, \"Last photo and its details\"; docs/design/device-feedback-1.0.md, section 1. Last Photo is the name of the spot beside the shutter; Photos and iOS are Apple's names. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Approved by the maintainer, 2026-12-23."))
            HonestyStatement(
                title: Text("Check It Yourself", tableName: "Honesty", bundle: .module, comment: "Honesty heading: how to verify that the app makes no connections. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Turn on App Privacy Report (Settings › Privacy & Security). It lists every domain an app contacts during the last 7 days, starting from when you turn it on. Photivra Nope Camera should list none.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 1 in docs/research/privacy-claims.md. App Privacy Report and the Settings path are Apple's names: use the names iOS shows in this language. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("The RAW Is Never Changed", tableName: "Honesty", bundle: .module, comment: "Honesty heading: developing the HEIF and JPEG copies doesn't alter the RAW. RAW is a file format name. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Photivra Nope Camera develops the HEIF and JPEG copies from the RAW, by default with no tone curve. The RAW data itself is never changed.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. RAW, HEIF and JPEG are file format names. No tone curve: issue #353; \"by default\" because the Tone Curve with LUTs setting can add one to copies with a LUT. Must not claim more than the English. Approved by the maintainer, 2026-12-23."))
            HonestyStatement(
                title: Text("LUTs Only When You Choose", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app applies a LUT (a .cube color table the person imports) only when the person chooses one (issue #362). Approved by the maintainer, 2026-12-24."),
                text: Text(
                    "Photivra Nope Camera comes with no LUTs for your photo or video files, and applies none unless you add one and choose it. A LUT changes the HEIF and JPEG copies, and video in the formats marked Processed. The RAW data is never changed. With LUT in RAW Files on, the RAW file holds the LUT as settings a RAW editor can apply or turn off. Its colors are applied in sRGB, so colors outside sRGB are clipped in the copy or video with the LUT. A video is recorded through the LUT, which is processing. Log and ProRes RAW video never get a LUT.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #362, plan decisions PS1, PS2 and PS25; docs/PRIVACY.md, \"LUTs\". Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. RAW, HEIF, JPEG and sRGB are names of file formats and a color space. Must not claim more than the English. LUT in RAW Files is a switch in Settings. Processed is the word at the end of the names of standard video's formats, such as HEVC · Processed; use its translation. The maintainer approved \"the formats marked Processed\" on 2026-12-28; it replaces \"the format HEVC · Processed\" since standard video in ProRes takes a LUT too."))
            HonestyStatement(title: Text(SettingsText.honestyCloseUpFocus), text: closeUpFocusText)
                .settingsRow(.honestyCloseUpFocus)
                .accessibilityFocused($isCloseUpEntryFocused)
            HonestyStatement(
                title: Text("No AI Image Processing", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app adds no AI image processing (issue #216, string 328). AI is the common abbreviation for artificial intelligence; use the usual term in this language."),
                text: Text(
                    "Photivra Nope Camera adds no AI image processing. It has no machine-learning models, no AI enhancement and no generated pixels. A RAW photo is one frame from the sensor. A HEIF or JPEG copy is developed by the app from that same single frame, with no frames merged. On a lens that can't save RAW, the phone processes the photo before the app receives it; the app can't turn that off or say what it includes. The camera also processes video before the app receives it. The comparison shot is the phone's fully processed photo, on purpose.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #216, string 328 (decision 88): claim 34 in docs/research/privacy-claims.md, kept true by scripts/check-no-ai.sh and scripts/check-archive.sh. The site shows this text word for word. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. RAW, HEIF and JPEG are file format names. Must not claim more than the English: never that a HEIF or JPEG from a lens that can't save RAW is free of AI processing, and nothing about the phone's own processing beyond that the app can't turn it off. Approved by the maintainer, 2026-12-23."))
                .accessibilityIdentifier("honesty.noAI")
            // Honesty: how the app was made is said beside what the app does, so the two can't be
            // confused (the maintainer's decision of 2026-12-29).
            HonestyStatement(
                title: Text("Built with the Help of LLMs", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the app's code was written with the help of AI language models. LLM is the common abbreviation for large language model; use the usual term in this language. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-29."),
                text: Text(
                    "This app was built with the help of LLMs (AI language models). The app itself adds no AI processing to your photos or videos.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Honesty statement under Built with the Help of LLMs: how the app was made, apart from what the app does. Claims 33 and 34 in docs/store/README.md and docs/research/privacy-claims.md; the second sentence is kept true by scripts/check-no-ai.sh. Must not claim more than the English: nothing about the phone's own processing. Honesty wording: a fluent speaker must review every translation before release. Approved by the maintainer, 2026-12-29."))
                .accessibilityIdentifier("honesty.builtWithLLMs")
            HonestyStatement(
                title: Text("A Preview Inside RAW Files", tableName: "Honesty", bundle: .module, comment: "Honesty heading: each RAW file holds a small preview picture for file browsers (issue #131, string 147). RAW is a file format name."),
                text: Text(
                    "Each RAW file holds a small preview picture, made from the same RAW data, so file browsers can show a thumbnail, unless you turn off Preview in RAW Files under Details in Each File. The preview is processed; the RAW data is not. The preview holds no details of its own, and a signature covers it with the rest of the file.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #131, string 147; claim 39 in docs/research/privacy-claims.md; docs/PRIVACY.md, \"Preview for file browsers\". RAW is a file format name. Must not claim more than the English: the preview is processed, the RAW data is not. Preview in RAW Files and Details in Each File are names in the app's Settings; use their translations. Approved by the maintainer, 2026-12-24."))
                .accessibilityIdentifier("honesty.dngPreview")
            HonestyStatement(
                title: Text("Location Only If You Turn It On", tableName: "Honesty", bundle: .module, comment: "Honesty heading: photos include a location only when the person turns Location on."),
                text: Text(
                    "Location is off unless you turn it on under Details in Each File in Photivra Nope Camera's settings. Then the app uses your location only while the camera is open, and each photo gets its latitude and longitude, and its altitude when iOS reports one. A photo taken before iOS has a position, or from the Lock Screen, gets none. A video gets one point, where the recording started, never your path. No direction, speed or GPS time is written, and the app never sends your location anywhere.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #43; docs/PRIVACY.md, \"Location\". Honesty statement under Location Only If You Turn It On. Details in Each File is the name of the app's own settings page; use its translation. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Approved by the maintainer, 2026-12-23 (docs/design/BUILD-SPEC.md, section 5). Honesty wording: a fluent speaker must review every translation before release. \"the app never sends\": iOS itself may contact Apple to find the position (see Finding Your Location). One point, never a path: docs/PRIVACY.md, \"Videos\"."))
            HonestyStatement(
                title: Text("Signing Is Your Choice", tableName: "Honesty", bundle: .module, comment: "Honesty heading: photos are signed with Content Credentials only when the person turns signing on. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Photos and videos aren't signed unless you turn on Sign Each File in Photivra Nope Camera's settings. A cryptographically signed file lets anyone check that it hasn't changed since it was signed. The signature names the app and its version as the maker. It is not proof: anyone could make a file that says the same. It doesn't identify you or your device.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #80 and #139 (string 132); docs/PRIVACY.md, \"Content Credentials\"; claim 22. Sign Each File is the name of the app's own switch; use its translation. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. \"Cryptographically\" says the signature is a cryptographic one; it does not say who took the photo. Must not claim more than the English. Approved by the maintainer, 2026-12-23."))
            HonestyStatement(
                title: Text("Sharing from the App", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what Share in the app sends (issue #132, string 119)."),
                text: Text(
                    "Share in Photivra Nope Camera sends the file as saved, or a copy without optional details, as you choose in When Sharing. The app you send it to may rename it or add its own details.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #132, string 119; claim 36 in docs/research/privacy-claims.md. Share and When Sharing are the names of the app's own button and setting; use their translations. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Keep \"may\": what each receiving app does is not checked. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
                .accessibilityIdentifier("honesty.sharing")
            HonestyStatement(
                title: Text("The Comparison Photo Is Never Saved", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the phone-processed photo of the comparison shot is never saved."),
                text: Text(
                    "With Compare on, Photivra Nope Camera takes a second photo with the phone's processing, only to show it next to yours. That photo is never saved, signed or shared, and it is discarded when you close the comparison. Only your own photo goes to Photos.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #55; docs/PRIVACY.md, \"Comparison shot\". Compare is the name of the app's own camera switch; use its translation. Photos is the system photo library app. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("What the App Leaves on This iPhone", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what the app leaves on the device (issue #135, string 121). The device's name follows the device: iPhone or iPad."),
                text: Text(
                    "Photivra Nope Camera keeps your settings. It adds nothing about your photos and videos to system search or the clipboard, and removes its temporary files after each save and share, or the next time it opens if it was closed before that.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #135, string 121; claim 38 in docs/research/privacy-claims.md. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: it says what the app itself adds and removes, not what iOS records. Approved by the maintainer, 2026-12-23."))
                .accessibilityIdentifier("honesty.leftBehind")
            HonestyStatement(
                title: Text("The Lock Screen Camera's Settings", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the Lock Screen camera uses a copy of the person's settings (issue #134, string 120). Lock Screen is Apple's name."),
                text: Text(
                    "The Lock Screen camera uses a copy of your settings. Photivra Nope Camera sends it each change, and Settings tells you when it knows one has not arrived.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #134, string 120 as changed in docs/design/release-1.1.md, 39.6; claim 37 in docs/research/privacy-claims.md. Lock Screen is Apple's name; Settings is the app's own settings. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English: Settings tells only when the app knows a change did not arrive. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
                .accessibilityIdentifier("honesty.lockScreenCopy")
            HonestyStatement(
                title: Text("Apple Watch Sends Only Commands", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the Apple Watch app exchanges only commands and short status with the phone. Apple Watch is Apple's product name."),
                text: Text(
                    "Photivra Nope Camera on Apple Watch sends only your commands, such as the shutter and the delay, to the app on your iPhone, and gets back only short status, such as \"Saved and signed\". No photos, videos or photo details go to the watch. Of a video, it gets only the length and whether it is signed. watchOS and iOS carry these messages between your paired devices in their own way; the app opens no network connection.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 19 in docs/research/privacy-claims.md; issue #63. Apple Watch, iPhone, watchOS and iOS are Apple's names. \"Saved and signed\" is the watch app's own result text; use its translation. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Don't name a transport: Apple doesn't document how the system carries these messages. Approved by the maintainer, 2026-12-23. The length and the signature state are WatchVideoSummary."))
            HonestyStatement(
                title: Text("Siri, Shortcuts and Assistants", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what Siri, Shortcuts and other assistants can do with the app and learn from it (issue #82). Siri and Shortcuts are Apple's names."),
                text: Text(
                    "Siri, Shortcuts and other assistants can use Photivra Nope Camera only if you turn on Assistant Access, and the app asks before each action unless you choose otherwise. An assistant gets one sentence about what happened. It never gets a photo, a video, a location or a file’s details from the app. This covers the app’s own actions; photos and videos you save to Photos, and what you let an assistant see on your screen, are up to iOS.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #82; docs/design/assistant-access.md, text 25. Assistant Access is the name of the app's setting. Siri, Shortcuts, Photos and iOS are Apple's names. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23. Must not claim more than the English."))
            HonestyStatement(
                title: Text("The Light Meter", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what the Light Meter measures and how accurate it is (issue #184, string 189)."),
                text: LightMeterText.whatThisMeasures, note: LightMeterText.accuracy)
                .accessibilityIdentifier("honesty.lightMeter")
        } header: {
            Text("What the App Never Does", tableName: "Honesty", bundle: .module, comment: "Honesty section header. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// What iOS and Photos may still do, outside the app's control.
    private var iOSSection: some View {
        HonestySection {
            HonestyStatement(
                title: Text("iOS Connections", tableName: "Honesty", bundle: .module, comment: "Honesty heading: iOS itself goes online. iOS is a product name. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "iOS itself, for example iCloud Photos, makes its own connections.", tableName: "Honesty", bundle: .module,
                    comment: "Claim 1 in docs/research/privacy-claims.md. iOS and iCloud Photos are Apple's names. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("iCloud Photos", tableName: "Honesty", bundle: .module, comment: "Honesty heading. Apple's feature name: use the name iOS shows in this language. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "With standard protection, Apple holds the keys to iCloud Photos. With Advanced Data Protection, only your devices do. Some photo metadata and Shared Albums stay under standard protection.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 11 in docs/research/privacy-claims.md. Advanced Data Protection and Shared Albums are Apple's names: use the names iOS shows in this language. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("Enhanced Visual Search", tableName: "Honesty", bundle: .module, comment: "Honesty heading. Apple's setting name: use the name iOS shows in this language. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Photos may privately compare landmark regions with Apple's servers (Enhanced Visual Search). You can turn it off in Settings › Apps › Photos.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 10 in docs/research/privacy-claims.md. Keep \"may\": it is not verified whether it is on by default. Use the names iOS shows in this language. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("Analysis in Photos", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the Photos app analyzes photos. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Photos uses on-device analysis to recognize people and pets and to classify scenes. Names you give people sync through iCloud.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 13 in docs/research/privacy-claims.md, Apple's own wording. Photos and iCloud are Apple's names. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("How a RAW Looks in Photos", tableName: "Honesty", bundle: .module, comment: "Honesty heading: Photos and other apps show a RAW with their own development. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "Photos and other apps develop a RAW their own way when they show it. The file doesn't change.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 20 in docs/research/privacy-claims.md. Photos is the system photo library app; RAW is a file format name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("What Photos Records", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what the Photos app records about each photo outside the file. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "Photos keeps its own record of when each photo or video was added and which app added it. That record isn't in the file, and Photivra Nope Camera can't change it.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 21 in docs/research/privacy-claims.md; to confirm on a device (Photos' info panel for a photo saved with every detail off). Photos is the system photo library app. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Approved by the maintainer, 2026-12-23."))
            if offersPhotoDrives {
                // Privacy: what the app can't remove is said plainly (the maintainer's decision of
                // 2026-12-29). A drive's file system keeps its own times, outside the file.
                HonestyStatement(
                    title: Text("Photos on a Drive", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what happens to a photo saved to an external drive (issue #251), shown only on a device that saves photos to drives. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-29."),
                    text: Text(
                        "A photo saved to a drive is written only there. A drive can keep its own date and time for each file, also while Date and Time Taken is off.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Issue #251. Honesty statement under Photos on a Drive, shown only on a device that saves photos to external drives. Date and Time Taken is a switch in Settings: use its translation. Honesty wording: a fluent speaker must review every translation before release. Must not claim more, or admit less, than the English. Approved by the maintainer, 2026-12-29."))
            }
            HonestyStatement(
                title: Text("Share with App Developers", tableName: "Honesty", bundle: .module, comment: "Honesty heading. Apple's setting name: use the name iOS shows in this language. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "If you opt in, Apple may share aggregated, non-identifying crash and usage statistics with developers. They never include your photos. It's in Settings › Privacy & Security › Analytics & Improvements.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 12 and note 12 in docs/research/privacy-claims.md. Use the setting names iOS shows in this language. Honesty wording: a fluent speaker must review every translation before release."),
                note: Text(
                    "The App Store gives the developer totals from Apple's own records, such as how many times the app was viewed in the store and downloaded. The app itself sends nothing.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Honesty, the second paragraph of Share with App Developers (issue #168, string 176); claim 30 in docs/research/privacy-claims.md. The privacy policy has the same two sentences; scripts/site_checks.py compares them. App Store is Apple's name. Must not claim more than the English: totals from Apple's records, not from the app. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("Sharing from Photos", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what is sent when a photo is shared from the Photos app. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "When you share from Photos, location is included unless you turn it off under Options. Other details, such as the date and device model, may still be sent.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 14 in docs/research/privacy-claims.md. Options is Apple's button name in the share sheet: use the name iOS shows in this language. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("Signatures and Sharing", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what editing and sharing do to a Content Credentials signature. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "A signature covers the file exactly as Photivra Nope Camera saved it. An edit, or sharing in a way that converts the file, removes or breaks it. To keep it, share the original file.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 22 in docs/research/privacy-claims.md; docs/PRIVACY.md, \"Content Credentials\". Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("Finding Your Location", tableName: "Honesty", bundle: .module, comment: "Honesty heading: how iOS finds the location when Location is on. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "With Location on, iOS works out where you are from GPS, nearby Wi-Fi networks and cell towers, and it may exchange data with Apple to do that. Photivra Nope Camera receives only the location iOS reports.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 23 in docs/research/privacy-claims.md (Apple's Location Services and Privacy page). Location is the name of the app's own switch; use its translation. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("Siri Requests", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what Siri may send to Apple. Siri is Apple's name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "When you ask Siri to use Photivra Nope Camera, Siri may send your request to Apple.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 24 in docs/research/privacy-claims.md (Apple's Siri and privacy page). Siri is Apple's name. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("Live Activities on Other Devices", tableName: "Honesty", bundle: .module, comment: "Honesty heading: iOS may show the Live Activity on other devices. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "iOS may also show Photivra Nope Camera's Live Activity on a paired Apple Watch, in CarPlay or on a Mac. It shows only counts and status, never a photo or its details.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 25 in docs/research/privacy-claims.md. Live Activity, Apple Watch, CarPlay and Mac are Apple's names: use the names iOS shows in this language. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Keep \"may\". Must not claim more than the English. Approved by the maintainer, 2026-12-23."))
            HonestyStatement(
                title: Text("Apple Watch Messages", tableName: "Honesty", bundle: .module, comment: "Honesty heading: how watchOS and iOS carry messages between Apple Watch and iPhone. Apple Watch is Apple's product name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "watchOS and iOS decide how messages travel between your Apple Watch and iPhone. When the two aren't near each other, the system may carry them over Wi-Fi or a cellular network.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 26 in docs/research/privacy-claims.md. Apple doesn't document the transport, so keep \"may\" and don't name one. watchOS, iOS, Apple Watch and iPhone are Apple's names. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("App Use Records", tableName: "Honesty", bundle: .module, comment: "Honesty heading: iOS keeps its own record of app use. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "iOS keeps its own record of when you use any app, for Screen Time and suggestions.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 27 in docs/research/privacy-claims.md. Screen Time is Apple's name: use the name iOS shows in this language. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("Lenses Without RAW", tableName: "Honesty", bundle: .module, comment: "Honesty heading: on lenses that can't save RAW, the phone processes the photo. RAW is a file format name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "On a lens that can't save RAW, the phone processes the photo before Photivra Nope Camera receives it, and the app can't turn that processing off. The camera marks these lenses Processed, unless you turn off Show Processed Marker in the app's settings, and the photo's details always say so.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #80; docs/PRIVACY.md, \"Processing\". \"Processed\" is the marker on the camera and Show Processed Marker the name of the app's own switch; use their translations. RAW is a file format name. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("Before an App Gets the RAW", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the camera's own electronics handle the sensor data before any app receives the RAW. RAW is a file format name. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "Even a RAW has passed through the camera's own electronics before any app gets it.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 28 in docs/research/privacy-claims.md. Never read as \"no processing\": it says the RAW comes from the camera hardware, not from the sensor untouched. RAW is a file format name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("The Moment of the Press", tableName: "Honesty", bundle: .module, comment: "Honesty heading: zero shutter lag, which can give the frame from the moment of the press (issue #179, design string 290). Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "Where iOS offers it, the camera keeps its most recent frames in memory, so a photo can be the frame from the moment you pressed. That frame was captured a moment before the press was registered. Each photo is still one frame from the sensor, never merged. Photivra Nope Camera turns this off wherever iOS would merge or process frames.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #179; docs/design/release-1.1.md, 37.4 and string 290; docs/PRIVACY.md, \"Processing\". iOS is Apple's name. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. \"A moment\" stands only if device check 39 finds the frame no more than about half a second before the press. Must not claim more than the English: one frame, never merged. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            HonestyStatement(
                title: Text("Faces and Autofocus", tableName: "Honesty", bundle: .module, comment: "Honesty heading: iOS may detect faces to choose where to focus."),
                text: Text(
                    "iOS may detect faces in the viewfinder to decide where to focus. Focus on Faces in Photivra Nope Camera's settings decides only whether the app's autofocus and auto exposure follow them. The app doesn't read or save which faces it found. With Exposure Settings on in Details in Each File, the files can record the area the camera focused on.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Honesty statement under Faces and Autofocus. Claim 18 in docs/research/privacy-claims.md (AVCaptureDevice face-driven autofocus and auto exposure); issue #80. Focus on Faces is the name of the app's own switch; use its translation. Must not say that the switch turns face detection off. Exposure Settings and Details in Each File are the app's own names; use their translations. The last sentence is the EXIF SubjectArea tag (docs/PRIVACY.md); final review of 1.0.0, S22. Must not claim more than the English. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Approved by the maintainer, 2026-12-23 (docs/design/BUILD-SPEC.md, section 5). Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("Keep Screen On", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what the Keep Screen On switch does to the screen, the battery and locking. Keep Screen On is the name of the app's own switch; use its translation. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Keep Screen On stops the screen from locking by itself while the camera is showing, so the camera keeps running and uses more battery. The screen dims after the time chosen in Dim After without a touch, 2 minutes unless you change it, and the camera pauses then. With Never it doesn't dim, which uses more battery and can warm the phone; it still dims after 30 seconds in Low Power Mode and when the phone is hot. After 1 hour without a touch or a photo, the phone's Auto-Lock applies again. While the screen is on, the phone is unlocked. The side button always locks it.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issues #97 and #119; docs/design/keep-screen-on.md, wording 7, and docs/design/finish-1.0.md, 4.4. Keep Screen On, Dim After and Never are the names of the app's own switch, menu and choice; Low Power Mode and Auto-Lock are Apple's names: use the names iOS shows in this language. Must not claim more than the English. Approved by the maintainer, 2026-12-21."))
            HonestyStatement(
                title: Text("When the Camera Pauses", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the camera pauses after a while without use, to save battery (issue #179, design string 291). Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."),
                text: Text(
                    "After 3 minutes without a touch, or with Keep Screen On when the screen dims, the app pauses the camera to save battery. It never pauses during a series or a save, and a touch resumes it without taking a photo.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issues #179 and #260; docs/design/release-1.1.md, 37.3 and string 291. The period is the one the app uses (IdlePause.period). Must not claim more than the English: don't say a button resumes it. Approved by the maintainer, 2026-12-21."))
            // Issue #128: the last entry of the section (docs/design/release-1.1.md, 2.3), in the
            // words of issue #233 (docs/design/release-1.1-final.md, 5B).
            HonestyStatement(
                title: Text(ShutterSoundText.honestyTitle),
                text: ShutterSoundText.honestyText(allowsSilentCapture: allowsSilentCapture))
                .settingsRow(.honestyShutterSound)
        } header: {
            Text("What iOS May Still Do", tableName: "Honesty", bundle: .module, comment: "Honesty section header: things iOS does that the app can't change. iOS is a product name. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }

    /// The limits no app can get around.
    private var limitsSection: some View {
        HonestySection {
            HonestyStatement(
                title: Text("The Sensor's Noise Pattern", tableName: "Honesty", bundle: .module, comment: "Honesty heading: the camera sensor's unique noise fingerprint. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Every camera sensor leaves a faint, unique noise pattern. With enough of your photos, forensic tools can match them to the same camera. No app can fully remove it.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 9 in docs/research/privacy-claims.md (peer-reviewed). Must not claim more than the English. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("This Build and the Source", tableName: "Honesty", bundle: .module, comment: "Honesty heading: whether the installed app matches the public source code. Honesty wording: a fluent speaker must review every translation before release."),
                text: Text(
                    "Apple encrypts and re-signs App Store apps, so there's no standard way to confirm a download was built from our public source.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Claim 15 in docs/research/privacy-claims.md. App Store is Apple's name. Honesty wording: a fluent speaker must review every translation before release."))
            HonestyStatement(
                title: Text("Copies Outside the App", tableName: "Honesty", bundle: .module, comment: "Honesty heading: copies shared or saved elsewhere are outside the app's reach (issue #137, string 116)."),
                text: Text(
                    "A copy you shared, or saved somewhere else, is held by the person, app or service that has it. Photivra Nope Camera can't reach, change or delete it.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #137, string 116; claim 31 in docs/research/privacy-claims.md. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
                .accessibilityIdentifier("honesty.copiesOutside")
            HonestyStatement(
                title: Text("Backups to a Computer", tableName: "Honesty", bundle: .module, comment: "Honesty heading: a backup of the device to a computer (issue #137, string 117)."),
                text: Text(
                    "A backup of this iPhone to a Mac or PC is not encrypted unless you select Encrypt local backup.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #137, string 117 as far as its source supports it; claim 32 in docs/research/privacy-claims.md (Apple, \"About encrypted backups on your iPhone, iPad, or iPod touch\"). Encrypt local backup is Apple's name for the option: use the name Finder or the Apple Devices app shows in this language. Mac and PC are product names. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
                .accessibilityIdentifier("honesty.backups")
            HonestyStatement(
                title: Text("Updates to the App", tableName: "Honesty", bundle: .module, comment: "Honesty heading: what an update to the app could do (issue #137, string 118)."),
                text: Text(
                    "An update to Photivra Nope Camera can read everything the app can read, and could add a network connection this version does not have. The app can't protect against its own updates.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Issue #137, string 118; claim 33 in docs/research/privacy-claims.md; pairs with This Build and the Source (claim 15). Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
                .accessibilityIdentifier("honesty.updates")
        } header: {
            Text("What No App Can Remove", tableName: "Honesty", bundle: .module, comment: "Honesty section header: limits no camera app can get around. Honesty wording: a fluent speaker must review every translation before release.")
        }
    }
}

/// One Honesty statement: a short heading and the statement, read by VoiceOver as one element.
struct HonestyStatement: View {
    /// The heading.
    let title: Text

    /// The statement.
    let text: Text

    /// A second paragraph, or `nil`.
    let note: Text?

    /// Creates a statement.
    ///
    /// - Parameters:
    ///   - title: The heading.
    ///   - text: The statement.
    ///   - note: A second paragraph under the statement, such as the Light Meter's accuracy
    ///     sentence. Defaults to `nil`.
    init(title: Text, text: Text, note: Text? = nil) {
        self.title = title
        self.text = text
        self.note = note
    }

    /// The heading above the statement.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            title
                .font(.headline)
            text
                .foregroundStyle(CameraStyle.secondaryText)
            if let note {
                note
                    .foregroundStyle(CameraStyle.secondaryText)
                    .padding(.top, NopeSpace.xxs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A titled group of Honesty statements: a heading, then the statements.
struct HonestySection<Content: View, Header: View>: View {
    /// The statements.
    let content: Content

    /// The section's heading.
    let header: Header

    /// Creates a section.
    ///
    /// - Parameters:
    ///   - content: The statements.
    ///   - header: The section's heading.
    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header) {
        self.content = content()
        self.header = header()
    }

    /// The heading above the statements. VoiceOver users can jump between headings.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.m) {
            header
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            content
        }
    }
}
