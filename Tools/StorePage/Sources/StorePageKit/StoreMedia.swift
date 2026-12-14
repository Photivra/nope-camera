import CryptoKit
import Foundation

/// The kind of a store picture: a screenshot (an image) or an app preview (a video).
///
/// These are the App Asset Library's placement types and relationships (Apple, "Placing assets
/// on your App Store surfaces"):
/// https://developer.apple.com/documentation/appstoreconnectapi/placing-assets-on-your-app-store-surfaces
public enum MediaKind: String, Sendable, CaseIterable {
    case screenshot, preview

    /// The placement type.
    public var placementType: String { self == .screenshot ? "APP_SCREENSHOT" : "APP_PREVIEW" }
    /// The asset resource type.
    public var assetType: String { self == .screenshot ? "appAssetLibraryImages" : "appAssetLibraryVideos" }
    /// The placement's relationship to its asset.
    public var relationship: String { self == .screenshot ? "image" : "video" }
    /// The most an App Store version allows per placement group (the same page: 10 screenshots
    /// and 3 app previews per group).
    public var limit: Int { self == .screenshot ? 10 : 3 }
    /// The file extensions of this kind.
    public var extensions: Set<String> { self == .screenshot ? ["png", "jpg", "jpeg"] : ["mov", "mp4", "m4v"] }
}

/// One picture or video in `store/screenshots/<locale>/<placement group>/`.
public struct MediaFile: Sendable, Equatable {
    /// The placement group, the folder's name (for example `IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE`).
    public let group: String
    /// A screenshot or a preview.
    public let kind: MediaKind
    /// The file's name; files show in the order of their names.
    public let fileName: String
    /// The file.
    public let data: Data

    /// The file's SHA-256, in lowercase hexadecimal.
    public var sha256: String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// The asset's reference name: the file's name and SHA-256. The asset library keeps no
    /// checksum of its own (Apple, "Migrating to the App Asset Library"), so a compare reads this
    /// name to tell whether App Store Connect holds this exact file.
    public var referenceName: String { "\(fileName) sha256:\(sha256)" }
}

/// The pictures of one locale's store page, as the repository holds them.
public struct StoreMedia: Sendable, Equatable {
    /// The files of each placement group and kind, in display order.
    public var files: [MediaSlot: [MediaFile]]

    /// Creates the media from files.
    public init(files: [MediaSlot: [MediaFile]]) {
        self.files = files
    }

    /// Reads `folder` (`store/screenshots/<locale>`): one folder per placement group, named
    /// exactly as the API names it. Files that aren't pictures or videos (a README) are skipped.
    /// A missing folder is no media.
    /// - Throws: a file system error when a file can't be read.
    public static func read(folder: URL) throws -> StoreMedia {
        let manager = FileManager.default
        guard let groups = try? manager.contentsOfDirectory(atPath: folder.path) else {
            return StoreMedia(files: [:])
        }
        var files: [MediaSlot: [MediaFile]] = [:]
        for group in groups.sorted() where !group.hasPrefix(".") {
            let groupFolder = folder.appendingPathComponent(group)
            var isFolder: ObjCBool = false
            guard manager.fileExists(atPath: groupFolder.path, isDirectory: &isFolder), isFolder.boolValue else { continue }
            for name in try manager.contentsOfDirectory(atPath: groupFolder.path).sorted() where !name.hasPrefix(".") {
                let fileExtension = (name as NSString).pathExtension.lowercased()
                guard let kind = MediaKind.allCases.first(where: { $0.extensions.contains(fileExtension) }) else { continue }
                let data = try Data(contentsOf: groupFolder.appendingPathComponent(name))
                files[MediaSlot(group: group, kind: kind), default: []].append(
                    MediaFile(group: group, kind: kind, fileName: name, data: data))
            }
        }
        return StoreMedia(files: files)
    }

    /// Every group whose name isn't a placement group identifier, or that holds more files than
    /// the store allows.
    public func problems() -> [String] {
        var problems: [String] = []
        for (slot, list) in files.sorted(by: { $0.key < $1.key }) {
            if slot.group.range(of: "^[A-Z0-9_]+$", options: .regularExpression) == nil {
                problems.append("\(slot.group) isn't a placement group name (capitals, digits and _ only)")
            }
            if list.count > slot.kind.limit {
                problems.append("\(slot.group) has \(list.count) \(slot.kind.rawValue)s; the store allows \(slot.kind.limit)")
            }
        }
        return problems
    }
}

/// A placement group and kind: one row of screenshots, or of previews, for one device family.
public struct MediaSlot: Sendable, Hashable, Comparable, CustomStringConvertible {
    /// The placement group.
    public let group: String
    /// A screenshot or a preview.
    public let kind: MediaKind

    /// Creates a slot.
    public init(group: String, kind: MediaKind) {
        self.group = group
        self.kind = kind
    }

    /// Orders by group, then screenshots before previews.
    public static func < (left: MediaSlot, right: MediaSlot) -> Bool {
        (left.group, left.kind == .screenshot ? 0 : 1) < (right.group, right.kind == .screenshot ? 0 : 1)
    }

    /// For example `IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE screenshots`.
    public var description: String { "\(group) \(kind.rawValue)s" }
}
