import Foundation
import NopeCore
import Photos
import Testing

@testable import NopeCapture

struct PhotoKitMappingTests {
    @Test(arguments: [
        (PHAuthorizationStatus.authorized, true), (.limited, true), (.denied, false), (.restricted, false),
        (.notDetermined, false),
    ])
    func onlyAuthorizedAccessCanAdd(status: PHAuthorizationStatus, canAdd: Bool) {
        #expect(PhotoKitMapping.canAdd(status) == canAdd)
    }

    /// Photos shows the `.photo` resource, and only the copy holds the picture style: with the DNG
    /// there, photos taken with different styles looked the same in Photos.
    @Test func rawPairsUseTheProcessedFileAsThePhotoAndTheDNGAsTheAlternate() {
        let raw = PhotoFile(format: .raw, data: Data([1]))
        let heif = PhotoFile(format: .heif, data: Data([2]))
        let resources = PhotoKitMapping.resources(for: PhotoLibraryAsset(primary: raw, alternate: heif))
        #expect(
            resources == [
                PhotoKitMapping.Resource(type: .photo, file: heif, typeIdentifier: "public.heic"),
                PhotoKitMapping.Resource(type: .alternatePhoto, file: raw, typeIdentifier: "com.adobe.raw-image"),
            ])
        let jpeg = PhotoFile(format: .jpeg, data: Data([3]))
        #expect(
            PhotoKitMapping.resources(for: PhotoLibraryAsset(primary: jpeg))
                == [PhotoKitMapping.Resource(type: .photo, file: jpeg, typeIdentifier: "public.jpeg")])
    }
}

/// Every request ``PhotoKitMapping/prepare(_:stage:)`` builds must be a shape PhotoKit accepts
/// (docs/TESTING.md, "RAW pairs not saved (PhotoKit error 3300)").
struct PhotoKitRequestShapeTests {
    /// A stager that records each file and returns a made-up location.
    final class RecordingStager: @unchecked Sendable {
        private(set) var staged: [PhotoFile] = []
        func stage(_ file: PhotoFile) throws -> URL {
            staged.append(file)
            return URL(fileURLWithPath: "/staged/\(staged.count).\(PhotoKitMapping.fileExtension(for: file.format))")
        }
    }

    struct StagingFailed: Error {}

    static func file(_ format: PhotoFormat) -> PhotoFile {
        let byte: UInt8 =
            switch format {
            case .raw: 1
            case .heif: 2
            case .jpeg: 3
            }
        return PhotoFile(format: format, data: Data([byte]))
    }

    /// The files `PhotoSaver` saves for each choice of formats, RAW first, and for each
    /// processed fallback of a lens without RAW.
    static let fileSets: [[PhotoFormat]] = [
        [.raw], [.heif], [.jpeg], [.raw, .heif], [.raw, .jpeg], [.heif, .jpeg], [.raw, .heif, .jpeg],
    ]

    /// Whether a request is as the app makes it: one `.photo` first, a JPEG
    /// from a file and any other from memory; at most one `.alternatePhoto`, from a file, only with
    /// a HEIF or JPEG as the photo and a DNG as the alternate; nothing else.
    static func isValidShape(_ request: [PhotoKitMapping.PreparedResource]) -> Bool {
        guard let main = request.first, main.type == .photo else { return false }
        let isFile = if case .file = main.source { true } else { false }
        guard isFile == (main.typeIdentifier == "public.jpeg") else { return false }
        let rest = request.dropFirst()
        guard rest.count <= 1 else { return false }
        guard let alternate = rest.first else { return true }
        guard alternate.type == .alternatePhoto, case .file = alternate.source else { return false }
        return ["public.heic", "public.jpeg"].contains(main.typeIdentifier)
            && alternate.typeIdentifier == "com.adobe.raw-image"
    }

    @Test(arguments: RAWPairing.allCases)
    func everyFormatCombinationGivesValidRequests(pairing: RAWPairing) {
        for formats in Self.fileSets {
            let stager = RecordingStager()
            let assets = PhotoLibraryAsset.assets(for: formats.map(Self.file), pairing: pairing)
            let change = PhotoKitMapping.prepare(assets, stage: stager.stage)
            let description = "\(formats), \(pairing)"
            #expect(change.requests.allSatisfy(Self.isValidShape), "\(description)")
            #expect(!change.unpairedBecauseStagingFailed && !change.jpegStagingFailed, "\(description)")
            // Every file is saved exactly once.
            let identifiers = change.requests.flatMap { $0.map(\.typeIdentifier) }
            #expect(identifiers.sorted() == formats.map(PhotoKitMapping.typeIdentifier(for:)).sorted(), "\(description)")
            // A RAW with the chosen copy is one pair; only its DNG and a JPEG are staged.
            let paired = formats.contains(.raw) && formats.contains { $0 == pairing.format }
            #expect(change.requests.first?.count == (paired ? 2 : 1), "\(description)")
            let staged = Set((paired ? [PhotoFormat.raw] : []) + formats.filter { $0 == .jpeg })
            #expect(change.stagedFiles.count == staged.count, "\(description)")
            #expect(stager.staged.count == staged.count && Set(stager.staged.map(\.format)) == staged, "\(description)")
            let sources = change.requests.flatMap { $0.map(\.source) }
            #expect(change.stagedFiles.allSatisfy { sources.contains(.file($0)) }, "\(description)")
        }
    }

    /// With Paired with RAW at None, each file is one request, and only a JPEG is staged.
    @Test func separateFilesAreOneRequestEach() {
        for formats in Self.fileSets {
            let stager = RecordingStager()
            let change = PhotoKitMapping.prepare(
                PhotoLibraryAsset.assets(for: formats.map(Self.file)), stage: stager.stage)
            #expect(change.requests.allSatisfy { $0.count == 1 && Self.isValidShape($0) }, "\(formats)")
            #expect(change.requests.flatMap { $0.map(\.typeIdentifier) } == formats.map(PhotoKitMapping.typeIdentifier(for:)))
            #expect(stager.staged.map(\.format) == formats.filter { $0 == .jpeg }, "\(formats)")
        }
    }

    @Test func theAlternateAndEveryJPEGAreAddedFromAFile() {
        let raw = Self.file(.raw)
        let heif = Self.file(.heif)
        let jpeg = Self.file(.jpeg)
        #expect(PhotoKitMapping.resources(for: PhotoLibraryAsset(primary: raw, alternate: jpeg)).map(\.addsFromFile) == [true, true])
        #expect(PhotoKitMapping.resources(for: PhotoLibraryAsset(primary: jpeg)).map(\.addsFromFile) == [true])
        #expect(PhotoKitMapping.resources(for: PhotoLibraryAsset(primary: raw)).map(\.addsFromFile) == [false])
        #expect(PhotoKitMapping.resources(for: PhotoLibraryAsset(primary: raw, alternate: heif)).map(\.addsFromFile) == [false, true])
        #expect(PhotoKitMapping.resources(for: PhotoLibraryAsset(primary: heif)).map(\.addsFromFile) == [false])
    }

    @Test(arguments: RAWPairing.allCases)
    func aPairWhoseAlternateCantBeStagedIsSavedAsSeparatePhotos(pairing: RAWPairing) {
        for formats in Self.fileSets where !formats.contains(.jpeg) {
            let assets = PhotoLibraryAsset.assets(for: formats.map(Self.file), pairing: pairing)
            let change = PhotoKitMapping.prepare(assets) { _ throws -> URL in throw StagingFailed() }
            #expect(!change.jpegStagingFailed)
            let description = "\(formats), \(pairing)"
            let paired = formats.contains(.raw) && formats.contains { $0 == pairing.format }
            #expect(change.unpairedBecauseStagingFailed == paired, "\(description)")
            #expect(change.stagedFiles.isEmpty, "\(description)")
            #expect(change.requests.allSatisfy { $0.count == 1 && Self.isValidShape($0) }, "\(description)")
            #expect(change.requests.count == formats.count, "\(description)")
            #expect(
                change.requests.flatMap { $0.map(\.typeIdentifier) }.sorted()
                    == formats.map(PhotoKitMapping.typeIdentifier(for:)).sorted(), "\(description)")
        }
    }

    /// A JPEG that can't be staged stops the change, and what was staged before it is still
    /// listed, so the caller deletes it.
    @Test(arguments: RAWPairing.allCases)
    func aJPEGThatCantBeStagedStopsTheChange(pairing: RAWPairing) {
        for formats in Self.fileSets where formats.contains(.jpeg) {
            let assets = PhotoLibraryAsset.assets(for: formats.map(Self.file), pairing: pairing)
            let change = PhotoKitMapping.prepare(assets) { file throws -> URL in
                guard file.format != .jpeg else { throw StagingFailed() }
                return URL(fileURLWithPath: "/staged/a.dng")
            }
            #expect(change.jpegStagingFailed && !change.unpairedBecauseStagingFailed, "\(formats), \(pairing)")
            let paired = formats.contains(.raw) && formats.contains { $0 == pairing.format }
            #expect(change.stagedFiles.count == (paired ? 1 : 0), "\(formats), \(pairing)")
            let typeIdentifiers = change.requests.flatMap { $0.map(\.typeIdentifier) }
            #expect(!typeIdentifiers.contains("public.jpeg"), "\(formats), \(pairing)")
        }
    }

    @Test func theStagedFileHoldsTheFilesBytes() throws {
        let file = PhotoFile(format: .raw, data: Data([9, 8, 7]))
        let change = PhotoKitMapping.prepare([PhotoLibraryAsset(primary: file, alternate: Self.file(.heif))]) { staged in
            #expect(staged == file)
            return URL(fileURLWithPath: "/staged/a.dng")
        }
        #expect(
            change.requests == [
                [
                    PhotoKitMapping.PreparedResource(
                        type: .photo, typeIdentifier: "public.heic", source: .data(Data([2]))),
                    PhotoKitMapping.PreparedResource(
                        type: .alternatePhoto, typeIdentifier: "com.adobe.raw-image",
                        source: .file(URL(fileURLWithPath: "/staged/a.dng"))),
                ]
            ])
    }

    @Test func fileExtensions() {
        #expect([PhotoFormat.raw, .heif, .jpeg].map(PhotoKitMapping.fileExtension(for:)) == ["dng", "heic", "jpg"])
    }

    @Test func theLogDescribesTheErrorAndTheShapeOnly() {
        let plain = NSError(domain: "PHPhotosErrorDomain", code: 3300, userInfo: ["path": "/private/x"])
        #expect(PhotoKitMapping.logDescription(of: plain) == "PHPhotosErrorDomain 3300")
        let wrapped = NSError(
            domain: "PHPhotosErrorDomain", code: 3302,
            userInfo: [NSUnderlyingErrorKey: NSError(domain: NSCocoaErrorDomain, code: 4)])
        #expect(PhotoKitMapping.logDescription(of: wrapped) == "PHPhotosErrorDomain 3302 (underlying NSCocoaErrorDomain 4)")
        let assets = PhotoLibraryAsset.assets(for: [.raw, .heif, .jpeg].map(Self.file), pairing: .heif)
        let change = PhotoKitMapping.prepare(assets) { _ in URL(fileURLWithPath: "/staged/a.dng") }
        #expect(PhotoKitMapping.shapeDescription(of: change) == "public.heic+com.adobe.raw-image(file), public.jpeg(file)")
    }
}

/// The names given to Photos (issue #133; docs/plans/1.1.0.md, 3.10): every resource of an asset
/// gets the asset's base name with its own extension, staged or from memory.
struct PhotoKitFileNameTests {
    private let name = ExportFileName(base: "2026-11-22 14.03.07", isDated: true)

    @Test func aPairSharesOneBaseNameWithItsOwnExtensions() {
        let raw = PhotoFile(format: .raw, data: Data([1]))
        let jpeg = PhotoFile(format: .jpeg, data: Data([2]))
        let change = PhotoKitMapping.prepare([PhotoLibraryAsset(primary: raw, alternate: jpeg, name: name)]) { _ in
            URL(fileURLWithPath: "/staged/a.dng")
        }
        #expect(change.requests.flatMap { $0.map(\.fileName) } == ["2026-11-22 14.03.07.jpg", "2026-11-22 14.03.07.dng"])
    }

    @Test func aSplitPairKeepsItsNames() {
        let assets = PhotoLibraryAsset.assets(
            for: [PhotoFile(format: .raw, data: Data([1])), PhotoFile(format: .heif, data: Data([2]))],
            pairing: .heif, name: ExportFileName(base: "8F3K2QXD", isDated: false))
        let change = PhotoKitMapping.prepare(assets) { _ throws -> URL in throw CocoaError(.fileWriteNoPermission) }
        #expect(change.unpairedBecauseStagingFailed)
        #expect(change.requests.flatMap { $0.map(\.fileName) } == ["8F3K2QXD.heic", "8F3K2QXD.dng"])
    }

    @Test func everyAssetOfOnePhotoGetsTheName() {
        let files = [PhotoFormat.raw, .heif, .jpeg].map { PhotoFile(format: $0, data: Data([1])) }
        let assets = PhotoLibraryAsset.assets(for: files, pairing: .heif, name: name)
        #expect(assets.allSatisfy { $0.name == name })
        #expect(PhotoKitMapping.resources(for: assets[1]).map(\.fileName) == ["2026-11-22 14.03.07.jpg"])
    }

    @Test func withoutANameNoneIsGiven() {
        let assets = PhotoLibraryAsset.assets(for: [PhotoFile(format: .heif, data: Data([1]))])
        #expect(assets.map(\.name) == [nil])
        #expect(PhotoKitMapping.prepare(assets) { _ in URL(fileURLWithPath: "/x") }.requests == [
            [PhotoKitMapping.PreparedResource(type: .photo, typeIdentifier: "public.heic", source: .data(Data([1])))]
        ])
    }
}
