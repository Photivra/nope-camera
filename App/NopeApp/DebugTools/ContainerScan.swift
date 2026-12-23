#if DEBUG
// Debug-only: the container scan of issue #135 (docs/plans/1.1.0.md, 3.12; docs/design/
// release-1.1.md, section 11). Compiled only in the Debug configuration: Release builds contain
// none of this code, and nothing in the interface opens it.

import Foundation
@_spi(NopeInternals) import NopeCapture
import NopeCore
import SwiftUI

/// Lists every file the app left in its container, for the UI tests and the device check
/// (docs/TESTING.md, "Container scan").
///
/// Launched with ``argument``, the app shows ``ContainerScanScreen`` instead of the camera: one
/// row for each file the app left in its container and its App Group container, or the single
/// row "Nothing left behind" when there is none; then, apart, the files the system writes for
/// every app (``systemFile(_:at:)``) and the settings files (``settingsFile(_:at:)``). The
/// list is read at launch, before the sweep of the temporary folders (``TemporaryFiles/sweep()``),
/// so it shows what the last session left.
///
/// With ``leftoverArgument`` the launch leaves a file in each temporary folder after the sweep,
/// as a save or share the app was closed during would, so a test can show that the scan finds it
/// and that the next launch's sweep removes it.
enum ContainerScan {
    /// The launch argument that shows the scan: `-NopeContainerScan`.
    static let argument = "-NopeContainerScan"

    /// The launch argument that leaves a file in each temporary folder: `-NopeSimulatedLeftover`.
    static let leftoverArgument = "-NopeSimulatedLeftover"

    /// The single row of an empty scan.
    static let nothingLeft = "Nothing left behind"

    /// The prefix of a file found in the App Group container.
    static let appGroupPrefix = "App Group/"

    /// Whether this launch shows the scan.
    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }

    /// Reads the scan, before the app's sweep at launch.
    static func beforeSweep() {
        _ = found
    }

    /// With ``leftoverArgument``, leaves a file in each folder, after the app's sweep at launch.
    ///
    /// - Parameter files: The app's temporary folders (``TemporaryFiles/app``).
    static func afterSweep(_ files: TemporaryFiles) {
        guard ProcessInfo.processInfo.arguments.contains(leftoverArgument) else { return }
        for folder in TemporaryFiles.Folder.allCases {
            if let url = try? files.reserve(in: folder, pathExtension: "dng") {
                try? Data([0]).write(to: url)
            }
        }
    }

    /// What the scan found: the files the app left, the settings, and the files the system
    /// keeps for every app. Nothing is left out: the settings and the system's files are listed
    /// apart, so they stay visible.
    struct Result: Equatable, Sendable {
        /// Files the app left: paths inside the containers, sorted. Empty is "Nothing left
        /// behind".
        var leftBehind: [String] = []

        /// Files the system writes and manages (``systemFile(_:at:)``), sorted, each as
        /// "<what it is>: <path>".
        var keptBySystem: [String] = []

        /// The settings files (``settingsFile(_:at:)``), sorted, each as "<what it is>: <path>".
        var settings: [String] = []
    }

    /// The files found at launch, before the sweep. Empty unless ``isRequested``.
    static let found: Result = isRequested ? scan() : Result()

    /// Every file in the app's container and, if it has one, its App Group container, sorted into
    /// what the app left, the settings, and what the system keeps.
    ///
    /// - Returns: The result; App Group paths start with ``appGroupPrefix``.
    static func scan() -> Result {
        let home = URL.homeDirectory
        var paths = files(in: home).map { (path: $0, url: home.appending(path: $0)) }
        if let group = SharedSettings.groupIdentifier,
            let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        {
            paths += files(in: container).map { (path: appGroupPrefix + $0, url: container.appending(path: $0)) }
        }
        var result = Result()
        for file in paths.sorted(by: { $0.path < $1.path }) {
            if let kind = settingsFile(file.path, at: file.url) {
                result.settings.append("\(kind): \(file.path)")
            } else if let kind = systemFile(file.path, at: file.url) {
                result.keptBySystem.append("\(kind): \(file.path)")
            } else {
                result.leftBehind.append(file.path)
            }
        }
        return result
    }

    /// Every regular file and link inside a container, as paths relative to it.
    ///
    /// - Parameter container: The container's directory.
    /// - Returns: The paths.
    static func files(in container: URL) -> [String] {
        let root = canonicalPath(container)
        guard let walker = FileManager.default.enumerator(
            at: container, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        else { return [] }
        var paths: [String] = []
        for case let url as URL in walker {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values?.isRegularFile == true || values?.isSymbolicLink == true else { continue }
            let full = canonicalPath(url)
            paths.append(relativePath(full, in: root))
        }
        return paths
    }

    /// A path with its links resolved and without a leading `/private`. On a device the container
    /// is under `/private/var`, reached as `/var`, and `resolvingSymlinksInPath()` keeps
    /// `/private` for a file the app can't read (the container's own metadata), so the
    /// container's path and its files' paths are compared in this one form.
    ///
    /// - Parameter url: The file or folder.
    /// - Returns: Its path.
    static func canonicalPath(_ url: URL) -> String {
        canonicalPath(url.resolvingSymlinksInPath().path)
    }

    /// A path without a leading `/private` (``canonicalPath(_:)-(URL)``).
    ///
    /// - Parameter path: An absolute path.
    /// - Returns: The path, `/private/var/…` as `/var/…`.
    static func canonicalPath(_ path: String) -> String {
        path.hasPrefix("/private/") ? String(path.dropFirst("/private".count)) : path
    }

    /// A file's path relative to its container, both in ``canonicalPath(_:)-(String)``'s form;
    /// a file outside the container keeps its whole path.
    ///
    /// - Parameters:
    ///   - path: The file's path.
    ///   - root: The container's path.
    /// - Returns: The relative path.
    static func relativePath(_ path: String, in root: String) -> String {
        let path = canonicalPath(path), root = canonicalPath(root)
        return path.hasPrefix(root + "/") ? String(path.dropFirst(root.count + 1)) : path
    }

    /// What a settings file is, or `nil` for any other file:
    ///
    /// - The `.plist` files in `Library/Preferences`: the settings (`UserDefaults`), the UI
    ///   tests' own store included.
    /// - `Library/com.apple.SecureCapture/AppIntentContext.data`: the settings copy handed to the
    ///   Lock Screen camera (`OpenCameraIntent`'s app context, issue #134), which
    ///   LockedCameraCapture keeps. Counted as settings only when it decodes to a settings
    ///   snapshot and nothing else (``holdsOnlySettings(_:)``), in either of its forms; otherwise
    ///   it is left behind.
    ///
    /// - Parameters:
    ///   - path: The path inside the container; an App Group path starts with ``appGroupPrefix``.
    ///   - url: Where the file is.
    /// - Returns: A short description, or `nil`.
    static func settingsFile(_ path: String, at url: URL) -> String? {
        let path = path.hasPrefix(appGroupPrefix) ? String(path.dropFirst(appGroupPrefix.count)) : path
        if path.hasPrefix("Library/Preferences/") && path.hasSuffix(".plist") { return "settings" }
        if path == "Library/com.apple.SecureCapture/AppIntentContext.data", holdsOnlySettings(url) {
            return "settings copy for the Lock Screen camera"
        }
        return nil
    }

    /// Whether the Lock Screen camera's app context holds a settings snapshot and nothing else,
    /// in one of the two forms ``LockScreenSettingsCopy`` reads: JSON with exactly the keys `z`,
    /// `n` and `c` (the compressed values, their length and their checksum, since 1.1.0), or with
    /// the one key `values` (1.0.0's ``NopeSettingsSnapshot``). Its values must be a dictionary
    /// of settings keys only (`SharedSettingsStore.isSettingsKey(_:)`).
    ///
    /// - Parameter url: The file.
    /// - Returns: `true` when it holds settings only.
    static func holdsOnlySettings(_ url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            Set(json.keys) == ["z", "n", "c"] || Set(json.keys) == ["values"],
            let copy = try? JSONDecoder().decode(LockScreenSettingsCopy.self, from: data),
            let values = try? PropertyListSerialization.propertyList(from: copy.snapshot.values, format: nil)
                as? [String: Any]
        else { return false }
        return values.keys.allSatisfy(SharedSettingsStore.isSettingsKey)
    }

    /// What a file the system writes for every app is, or `nil` for a file the app left. Each
    /// was found by this scan in the Simulator and read (2026-11-29):
    ///
    /// - `Library/SplashBoard/`: the launch and app-switcher snapshots (device check 17,
    ///   issue #136).
    /// - `Library/Caches/<bundle>/com.apple.metal/`: Metal's cache of compiled shaders, written
    ///   for the app's drawing; it holds no picture.
    /// - `Library/Saved Application State/<bundle>.savedState/KnownSceneSessions/data.data`:
    ///   UIKit's list of the app's scene sessions (an identifier, the role and the scene
    ///   delegate's class), written without any state restoration; read, it held no screen
    ///   state.
    /// - `Library/Saved Application State/<bundle>.savedState/<session>/data.data` and
    ///   `userInfo.data`: SwiftUI's restoration record of the window's scene, written though
    ///   the app adopts no state restoration. Counted as the system's only while it holds
    ///   nothing but the scene's identifier, the window group's type (``holdsOnlyTheSceneID(_:)``);
    ///   anything more, such as a value a view saved, is listed as left behind.
    /// - `SystemData/` and `.com.apple.mobile_container_manager.metadata.plist`: the system's
    ///   records of the container, in the app's container and its App Group container.
    /// - `Library/Caches/com.apple.dyld/`: the dynamic loader's cache of the app's launch closure
    ///   (`<executable>.dyld4`), written on a device only (found there on 2026-12-06).
    ///
    /// - Parameters:
    ///   - path: The path inside the container; an App Group path starts with ``appGroupPrefix``.
    ///   - url: Where the file is, to read a scene's restoration record.
    /// - Returns: A short description, or `nil`.
    static func systemFile(_ path: String, at url: URL) -> String? {
        let path = path.hasPrefix(appGroupPrefix) ? String(path.dropFirst(appGroupPrefix.count)) : path
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        if path.hasPrefix("Library/SplashBoard/") { return "snapshots" }
        if path.hasPrefix("SystemData/") || path == ".com.apple.mobile_container_manager.metadata.plist" {
            return "container records"
        }
        if path.hasPrefix("Library/Caches/com.apple.dyld/") { return "launch closure cache" }
        if parts.count > 4, parts[0] == "Library", parts[1] == "Caches", parts[3] == "com.apple.metal" {
            return "shader cache"
        }
        if parts.count == 5, parts[0] == "Library", parts[1] == "Saved Application State",
            parts[2].hasSuffix(".savedState"), parts[3] == "KnownSceneSessions", parts[4] == "data.data"
        {
            return "scene sessions"
        }
        if parts.count == 5, parts[0] == "Library", parts[1] == "Saved Application State",
            parts[2].hasSuffix(".savedState"), ["data.data", "userInfo.data"].contains(parts[4]),
            holdsOnlyTheSceneID(url)
        {
            return "scene restoration record, scene identifier only"
        }
        return nil
    }

    /// The key SwiftUI files a scene's identifier under in its restoration record.
    static let sceneIDKey = "com.apple.SwiftUI.sceneID"

    /// Whether a scene restoration record holds nothing but the scene's identifier: a property
    /// list whose only key is ``sceneIDKey`` (`userInfo.data`), or SwiftUI's restoration
    /// activity (`com.apple.SwiftUI.stateRestoration`) whose archived user info has that key
    /// only (`data.data`).
    ///
    /// - Parameter url: The file.
    /// - Returns: `true` when nothing else is in it.
    static func holdsOnlyTheSceneID(_ url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return false }
        if Set(plist.keys) == [sceneIDKey] { return plist[sceneIDKey] is String }
        let typeKey = "CanvasRestorationUserActivityTypeKey"
        let infoKey = "CanvasRestorationUserActivityUserInfoDataKey"
        guard Set(plist.keys) == [typeKey, infoKey],
            plist[typeKey] as? String == "com.apple.SwiftUI.stateRestoration",
            let archived = plist[infoKey] as? Data,
            let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: archived)
        else { return false }
        // The archive's root is under SwiftUI's own key, not NSKeyedArchiver's "root".
        let info = unarchiver.decodeObject(
            of: [NSDictionary.self, NSString.self], forKey: "CanvasRestorationUserActivityUserInfoKey") as? [String: Any]
        unarchiver.finishDecoding()
        guard let info else { return false }
        return Set(info.keys) == [sceneIDKey] && info[sceneIDKey] is String
    }
}

/// The container scan's list. A plain list for the UI tests, not a design (docs/design/
/// release-1.1.md, section 11). English only, with `Text(verbatim:)`, so none of it enters a
/// String Catalog.
struct ContainerScanScreen: View {
    /// What the scan found.
    let result: ContainerScan.Result

    /// One row per file the app left, or "Nothing left behind"; then the files the system
    /// keeps, each with what it is.
    var body: some View {
        NavigationStack {
            List {
                Section {
                    if result.leftBehind.isEmpty {
                        Text(verbatim: ContainerScan.nothingLeft)
                            .accessibilityIdentifier("containerScan.nothingLeft")
                    } else {
                        ForEach(result.leftBehind, id: \.self) { path in
                            Text(verbatim: path)
                                .accessibilityIdentifier("containerScan.file")
                        }
                    }
                }
                Section {
                    ForEach(result.keptBySystem, id: \.self) { path in
                        Text(verbatim: path)
                            .accessibilityIdentifier("containerScan.system")
                    }
                } header: {
                    Text(verbatim: "Kept by the system")
                }
                Section {
                    ForEach(result.settings, id: \.self) { path in
                        Text(verbatim: path)
                            .accessibilityIdentifier("containerScan.settings")
                    }
                } header: {
                    Text(verbatim: "Settings")
                }
            }
            .navigationTitle(Text(verbatim: "Container scan"))
        }
    }
}
#endif
