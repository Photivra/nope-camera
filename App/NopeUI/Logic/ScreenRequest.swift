// Requests from outside the camera screen to open Help, Quick Start or the Light Meter: the Help
// menu's command, the Open Help and Open Quick Start actions for Siri and Shortcuts (issue #195),
// the Open Light Meter action and the Light Meter control (issue #390), the control that opens the
// camera in Video (issue #22), and .cube files another
// app opens in this one (issue #362). App logic under the coverage gate (App/NopeUI/Logic/).

import Foundation
import NopeCore
import Observation

/// Asks the camera screen to open Help's home page or Quick Start, which it follows by opening
/// Settings there, as its own rows do (``CameraCommands``' Help command; `OpenHelpIntent` and
/// `OpenQuickStartIntent`).
///
/// Each request adds one to its count, and the camera screen opens the screen each time a count
/// grows, so a second request for the same screen opens it again. A request for the Light Meter
/// waits instead (``wantsLightMeter``) until the ready camera has opened it, because it can
/// arrive while the app is still starting. The requests carry nothing else: no photo, no setting.
@MainActor @Observable
public final class ScreenRequest {
    /// The one request of the app's one scene.
    public static let shared = ScreenRequest()

    /// How many times Help was asked for.
    public private(set) var helpCount = 0

    /// How many times Quick Start was asked for.
    public private(set) var quickStartCount = 0

    /// Whether the Light Meter was asked for and hasn't been opened yet (issue #390). It stays
    /// `true` while the camera starts, or while camera access is asked for, and the ready camera
    /// then opens the page.
    public private(set) var wantsLightMeter = false

    /// Whether the camera was asked to open in Video and hasn't yet (issue #22). It stays `true`
    /// while the camera starts, as ``wantsLightMeter`` does.
    public private(set) var wantsVideo = false

    /// How many times another app opened `.cube` files in this one (issue #362).
    public private(set) var pictureStylesCount = 0

    /// The `.cube` files another app opened in this one and that Picture Styles hasn't imported
    /// yet, in the order they arrived.
    private(set) var pictureStyleFiles: [URL] = []

    /// The folder iOS copies opened files into; only files in it are taken.
    let inbox: URL

    /// Creates a request; the app uses ``shared``.
    public convenience init() {
        self.init(inbox: PictureStyleFileReader.inbox)
    }

    /// Creates a request that takes opened files from a folder.
    ///
    /// - Parameter inbox: The folder iOS copies opened files into; tests pass another.
    init(inbox: URL) {
        self.inbox = inbox
    }

    /// Asks the camera screen to open Help's home page.
    public func requestHelp() {
        helpCount += 1
    }

    /// Asks the camera screen to open Quick Start, the short guide.
    public func requestQuickStart() {
        quickStartCount += 1
    }

    /// Asks the ready camera to open the Light Meter, now or as soon as it is shown.
    public func requestLightMeter() {
        wantsLightMeter = true
    }

    /// Asks the ready camera to change to Video, now or as soon as it is shown. It never starts a
    /// recording.
    public func requestVideo() {
        wantsVideo = true
    }

    /// Asks the camera screen to open Picture Styles and import a file another app opened in this
    /// one, through the share sheet or "Open in" (issue #362; the maintainer's decision of
    /// 2026-12-22). Only a `.cube` file in the folder iOS copies opened files into
    /// (``PictureStyleFileReader/inbox``) is taken: anything else, such as a web address or a
    /// file elsewhere, is ignored, as the app declares no URL scheme, opens no other document
    /// type and opens nothing in place. The copies taken are deleted after their import.
    ///
    /// Privacy and safety (AGENTS.md, "Prevention first"): the file is only remembered here; it is
    /// read as data, with the same size limit and checks as a file picked in Settings, when
    /// Picture Styles imports it (``takePictureStyleFiles()``).
    ///
    /// - Parameter url: The opened file's URL.
    /// - Returns: Whether the file was taken.
    @discardableResult
    public func requestPictureStyleImport(_ url: URL) -> Bool {
        guard url.isFileURL, url.pathExtension.lowercased() == PictureStyleName.cubeExtension,
            Self.comparablePath(url).hasPrefix(Self.comparablePath(inbox) + "/")
        else { return false }
        pictureStyleFiles.append(url)
        pictureStylesCount += 1
        return true
    }

    /// A path to compare: standardized, with links resolved and without a leading `/private`,
    /// because iOS names the same container `/var/...` or `/private/var/...` (`/var` is a link to
    /// `/private/var`), and `resolvingSymlinksInPath` drops `/private` only for a file that exists.
    ///
    /// - Parameter url: A file URL.
    /// - Returns: The path.
    static func comparablePath(_ url: URL) -> String {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        return path.hasPrefix("/private/") ? String(path.dropFirst("/private".count)) : path
    }

    /// Takes the files waiting to be imported, so each is imported once.
    ///
    /// - Returns: The files, in the order they arrived; empty when none is waiting.
    func takePictureStyleFiles() -> [URL] {
        defer { pictureStyleFiles = [] }
        return pictureStyleFiles
    }

    /// Deletes the copies iOS made of files another app opened in this one, when none waits to
    /// be imported and no import is reading them. The app calls it when it leaves the foreground,
    /// so a file that was refused (not a `.cube` file) or never imported doesn't stay in its
    /// container (AGENTS.md, "Photos never linger", applied to every file the app is handed).
    ///
    /// - Parameter isImporting: Whether Picture Styles is reading files
    ///   (`PictureStyles.isImporting`).
    public func discardOpenedFiles(whileImporting isImporting: Bool) {
        discardOpenedFiles(whileImporting: isImporting, inbox: PictureStyleFileReader.inbox)
    }

    /// Deletes the copies of opened files in a folder, as ``discardOpenedFiles(whileImporting:)``
    /// does in the app's inbox.
    ///
    /// - Parameters:
    ///   - isImporting: Whether Picture Styles is reading files.
    ///   - inbox: The folder iOS copies opened files into; tests pass a temporary one.
    func discardOpenedFiles(whileImporting isImporting: Bool, inbox: URL) {
        guard pictureStyleFiles.isEmpty, !isImporting else { return }
        try? FileManager.default.removeItem(at: inbox)
    }

    /// Takes the request for the Light Meter, so it opens the page once.
    ///
    /// - Parameter hasReadings: Whether the camera reports exposure readings
    ///   (`ManualControlsModel.isSupported`), as Q's Light Meter tile needs.
    /// - Returns: Whether to open the page now: it was asked for, and the camera has readings.
    ///   Without readings the request ends and the camera stays as it is.
    func takeLightMeterRequest(hasReadings: Bool) -> Bool {
        guard wantsLightMeter else { return false }
        wantsLightMeter = false
        return hasReadings
    }

    /// What the camera does with a request for Video.
    enum VideoRequest: Equatable {
        /// Change to Video.
        case open
        /// The person set the camera to Photo Only: say so, and where to change it (string VT92).
        case isPhotoOnly
        /// Nothing: Video wasn't asked for, or this device can't record it.
        case none
    }

    /// Takes the request for Video, so it is followed once.
    ///
    /// - Parameters:
    ///   - isAvailable: Whether the camera records video (`VideoModel.isAvailable`).
    ///   - offer: What the person lets the camera offer.
    /// - Returns: What to do now.
    func takeVideoRequest(isAvailable: Bool, offer: CameraModeOffer) -> VideoRequest {
        guard wantsVideo else { return .none }
        wantsVideo = false
        guard isAvailable else { return .none }
        return offer.allows(.video) ? .open : .isPhotoOnly
    }
}
