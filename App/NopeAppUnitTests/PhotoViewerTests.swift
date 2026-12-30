import CoreGraphics
import Foundation
import SwiftUI
import Testing
import UIKit

@testable import NopeCore
@testable import NopeUI

/// The Last Photo viewer's rules (docs/design/BUILD-SPEC.md, 3.14): the status, the caption and
/// the photo's VoiceOver label and value, New Photo, paging, the zoom limit, the zoom and drag
/// arithmetic, and the fallback's size.
@MainActor
struct PhotoViewerTests {
    static let wide = Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1)
    static let front = Lens(id: "front", kind: .front, bayerRAWFormat: "bgg4")
    static let preview = PhotoPreview(width: 3072, height: 2304, data: Data([1]))

    static func saved(_ signature: SignatureStatus = .signed, processed: Bool = false) -> SavedPhoto {
        SavedPhoto(formats: processed ? [.heif] : [.raw, .heif], isProcessedFallback: processed, signature: signature, metadata: [:])
    }

    static func photo(
        _ id: Int, lens: Lens? = wide, preview: PhotoPreview? = preview, saved: SavedPhoto = saved(), released: Bool = false
    ) -> SessionPhoto {
        SessionPhoto(
            id: id, photo: saved, lens: lens, takenAt: Date(timeIntervalSince1970: 0), preview: preview,
            previewWasReleased: released)
    }

    @Test func signatureFollowsTheThumbnailBadge() {
        #expect(PhotoViewerFacts.signature(of: Self.saved(.signed)) == .signed)
        #expect(PhotoViewerFacts.signature(of: Self.saved(.unsigned(.failed))) == .failed)
        #expect(PhotoViewerFacts.signature(of: Self.saved(.unsigned(.unavailable))) == .failed)
        // Signing off by choice is not a warning (decision V11).
        #expect(PhotoViewerFacts.signature(of: Self.saved(.unsigned(.turnedOff))) == .off)
        #expect(PhotoViewerFacts.formatNames(of: Self.saved()) == "RAW + HEIF")
    }

    @Test func positionShowsOnlyWithSeveralPhotos() {
        let photos = [Self.photo(1), Self.photo(2), Self.photo(5)]
        #expect(PhotoViewerFacts.position(of: 5, in: photos)! == (3, 3))
        #expect(PhotoViewerFacts.position(of: 4, in: photos) == nil)
        #expect(PhotoViewerFacts.position(of: nil, in: photos) == nil)
        #expect(PhotoViewerFacts.positionText(number: 1, count: 1) == nil)
        #expect(PhotoViewerFacts.positionText(number: 2, count: 3) == "2 of 3")
        #expect(PhotoViewerFacts.label(of: 2, in: photos) == "Photo 2 of 3")
        #expect(PhotoViewerFacts.label(of: 1, in: [Self.photo(1)]) == "Photo")
        #expect(PhotoViewerFacts.label(of: nil, in: []) == "Photo")
    }

    @Test func captionHasThePositionTheLensAndTheTime() {
        let time = PhotoViewerFacts.time(Date(timeIntervalSince1970: 0))
        let photos = [Self.photo(1), Self.photo(2, lens: Self.front)]
        #expect(PhotoViewerFacts.caption(of: photos[0], in: photos) == factLine("1 of 2 · 1× · \(time)"))
        // A lens without a magnification is named; an unknown lens is left out.
        #expect(PhotoViewerFacts.caption(of: photos[1], in: photos) == factLine("2 of 2 · Front · \(time)"))
        let alone = Self.photo(3, lens: nil)
        #expect(PhotoViewerFacts.caption(of: alone, in: [alone]) == time)
        #expect(PhotoViewerFacts.lensLabel(Lens(id: "tele", kind: .telephoto, bayerRAWFormat: nil, magnification: 2.5)) == "2.5×")
    }

    @Test func spokenValueReadsTheSaveAndTheZoomAndFallback() {
        // The formats, the lens and the time are the facts block's value, read once
        // (docs/design/release-1.1-final.md, 6.4).
        #expect(PhotoViewerFacts.spokenValue(of: Self.photo(1), isZoomed: false) == "Saved and signed.")
        // The simulated photo's size is unknown, so the hint isn't claimed.
        #expect(PhotoViewerFacts.spokenValue(of: Self.photo(1), isZoomed: true) == "Saved and signed. Zoomed in.")
        let processed = Self.photo(1, lens: nil, saved: Self.saved(.unsigned(.turnedOff), processed: true))
        #expect(PhotoViewerFacts.spokenValue(of: processed, isZoomed: false) == "Saved. Not signed: signing is off in Settings.")
        let released = Self.photo(1, preview: nil, released: true)
        #expect(PhotoViewerFacts.spokenValue(of: released, isZoomed: true).hasSuffix(
            "Saved in Photos. Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. To see this one in full or share it, open the Photos app. The When Sharing setting doesn't apply to photos shared from there."))
        #expect(PhotoViewerFacts.spokenValue(of: released, isZoomed: false, sharesFile: true).hasSuffix(
            "Saved in Photos. Photivra Nope Camera holds only its newest photos, and lets them go when you leave the app. To see this one in full, open the Photos app."))
    }

    @Test func aReleasedPreviewSaysSavedInPhotosAndOneSentence() {
        // Issue #263 (design 35.4): the title says where the photo is, and one sentence replaces
        // both the old sentence and string 106; which one depends on whether Share… works.
        #expect(PhotoViewerText.noPreviewTitle(makesPreviews: true, wasReleased: true) == "Saved in Photos")
        let dimmed = PhotoViewerText.noPreviewSentence(makesPreviews: true, wasReleased: true, sharesFile: false)
        #expect(dimmed == PhotoViewerText.savedInPhotosShareSentence)
        #expect(dimmed.hasSuffix("To see this one in full or share it, open the Photos app. The When Sharing setting doesn't apply to photos shared from there."))
        let held = PhotoViewerText.noPreviewSentence(makesPreviews: true, wasReleased: true, sharesFile: true)
        #expect(held == PhotoViewerText.savedInPhotosSentence)
        #expect(held.hasSuffix("To see this one in full, open the Photos app."))
        // Neither repeats string 106, nor the words of the old title.
        for sentence in [dimmed, held] {
            #expect(!sentence.contains(ShareText.unavailableSentence))
            #expect(!sentence.contains("released"))
            #expect(!sentence.contains("Preview Not Kept"))
        }
        // Not made, and the Lock Screen camera: unchanged, whatever Share… does.
        for sharesFile in [false, true] {
            #expect(
                PhotoViewerText.noPreviewSentence(makesPreviews: true, wasReleased: false, sharesFile: sharesFile)
                    == PhotoViewerText.previewNotMadeSentence)
            #expect(
                PhotoViewerText.noPreviewSentence(makesPreviews: false, wasReleased: true, sharesFile: sharesFile)
                    == PhotoViewerText.lockScreenNoPreviewSentence)
        }
    }

    @Test func factsValueReadsTheFormatsTheSignatureTheLensAndTheTime() {
        let time = PhotoViewerFacts.time(Date(timeIntervalSince1970: 0))
        #expect(PhotoViewerFacts.factsValue(of: Self.photo(1)) == "RAW and HEIF, Signed, Wide, \(time)")
        let processed = Self.photo(1, lens: nil, saved: Self.saved(.unsigned(.turnedOff), processed: true))
        #expect(PhotoViewerFacts.factsValue(of: processed) == "Processed: no RAW on this lens, HEIF, Not signed, \(time)")
        let failed = Self.photo(1, lens: Self.front, saved: Self.saved(.unsigned(.failed)))
        #expect(PhotoViewerFacts.factsValue(of: failed) == "RAW and HEIF, Not signed, Front, \(time)")
    }

    @Test func columnFactLinesAreOneFactALine() {
        let time = PhotoViewerFacts.time(Date(timeIntervalSince1970: 0))
        let photos = [Self.photo(1), Self.photo(2, lens: nil)]
        #expect(PhotoViewerFacts.columnFactLines(of: photos[0], in: photos) == ["1 of 2", "1×", time])
        // No position for a single photo, no lens when it isn't known.
        #expect(PhotoViewerFacts.columnFactLines(of: photos[1], in: [photos[1]]) == [time])
    }

    @Test func actionCellsShareOneWidthThatWidensWithTheText() {
        // At least 96 points; the widest name sets the width; never more than an equal share.
        #expect(ViewerActionCells.cellWidth(idealWidths: [50, 80], offered: 400, minimum: 96, spacing: 8) == 96)
        #expect(ViewerActionCells.cellWidth(idealWidths: [50, 120], offered: 400, minimum: 96, spacing: 8) == 120)
        #expect(ViewerActionCells.cellWidth(idealWidths: [50, 300], offered: 208, minimum: 96, spacing: 8) == 100)
        #expect(ViewerActionCells.cellWidth(idealWidths: [50, 300], offered: nil, minimum: 96, spacing: 8) == 300)
        #expect(ViewerActionCells.cellWidth(idealWidths: [], offered: 400, minimum: 96, spacing: 8) == 0)
        #expect(ViewerActionCells.cellWidth(idealWidths: [130], offered: 100, minimum: 96, spacing: 8) == 100)
    }

    @Test func aPreviewThatCouldNotBeMadeIsNotCalledReleased() {
        // ImageIO couldn't make a preview: nothing was released (third review of 1.0.0, L8).
        let photo = Self.photo(1, preview: nil)
        let value = PhotoViewerFacts.spokenValue(of: photo, isZoomed: false)
        #expect(value.hasSuffix("No Preview. Photivra Nope Camera couldn't make a preview of this photo. The photo is saved in Photos."))
        #expect(!value.contains("released"))
        #expect(PhotoViewerText.noPreviewTitle(makesPreviews: true, wasReleased: false) == "No Preview")
        #expect(
            PhotoViewerText.noPreviewSentence(makesPreviews: true, wasReleased: false, sharesFile: false)
                == PhotoViewerText.previewNotMadeSentence)
    }

    @Test func theLockScreenCameraSaysItMakesNoPreviews() {
        // The Lock Screen camera makes no previews, so none was released (owner decision 1).
        let photo = Self.photo(1, preview: nil)
        let value = PhotoViewerFacts.spokenValue(of: photo, isZoomed: false, makesPreviews: false)
        #expect(value.hasSuffix("No Preview. On the Lock Screen, Photivra Nope Camera doesn't make previews. The photo is saved in Photos."))
        #expect(!value.contains("released"))
        #expect(PhotoViewerText.noPreviewTitle(makesPreviews: false, wasReleased: false) == "No Preview")
        #expect(PhotoViewerText.noPreviewTitle(makesPreviews: false, wasReleased: true) == "No Preview")
        #expect(PhotoViewerText.noPreviewTitle(makesPreviews: true, wasReleased: true) == "Saved in Photos")
        #expect(
            PhotoViewerText.noPreviewSentence(makesPreviews: false, wasReleased: false, sharesFile: false)
                == "On the Lock Screen, Photivra Nope Camera doesn't make previews. The photo is saved in Photos.")
    }

    @Test func spokenValueAddsTheHintWhenThePreviewIsSmaller() {
        let file = PhotoDetails.File(
            format: .heif, byteCount: 1, pixelWidth: 4032, pixelHeight: 3024, bitDepth: 8, colorFilterPattern: nil,
            blackLevels: [], whiteLevels: [], storesLensCorrections: false, processing: .none, contentCredentials: nil,
            contents: [])
        let details = PhotoDetails(
            files: [file], exposure: nil, items: [], lockedItems: [], signature: .signed, timings: SaveTimings(), genericCameraModel: NopeConfiguration.app.metadataText.genericCameraModel)
        let saved = SavedPhoto(
            formats: [.heif], isProcessedFallback: false, signature: .signed, metadata: [:], details: details)
        let photo = Self.photo(1, saved: saved)
        #expect(PhotoViewerFacts.spokenValue(of: photo, isZoomed: true).hasSuffix("Zoomed in. A screen-size preview, not the full photo."))
    }

    @Test func newPhotoShowsUntilTheNewestIsShown() {
        // Nothing new since opening.
        #expect(!PhotoViewerFacts.showsNewPhoto(shownID: 3, newestID: 3, lastSeenNewestID: 3))
        #expect(!PhotoViewerFacts.showsNewPhoto(shownID: 1, newestID: 3, lastSeenNewestID: 3))
        // A photo arrived while an older one is shown.
        #expect(PhotoViewerFacts.showsNewPhoto(shownID: 3, newestID: 4, lastSeenNewestID: 3))
        #expect(!PhotoViewerFacts.showsNewPhoto(shownID: 4, newestID: 4, lastSeenNewestID: 3))
        #expect(!PhotoViewerFacts.showsNewPhoto(shownID: nil, newestID: nil, lastSeenNewestID: nil))
        #expect(PhotoViewerFacts.showsNewPhoto(shownID: nil, newestID: 1, lastSeenNewestID: nil))
    }

    @Test func pagingAndDecodingStayAroundThePageShown() {
        let photos = [Self.photo(1), Self.photo(2), Self.photo(3), Self.photo(4)]
        #expect(PhotoViewerFacts.decodedIDs(around: 2, in: photos) == [2, 1, 3])
        #expect(PhotoViewerFacts.decodedIDs(around: 1, in: photos) == [1, 2])
        #expect(PhotoViewerFacts.decodedIDs(around: 4, in: photos) == [4, 3])
        #expect(PhotoViewerFacts.decodedIDs(around: 9, in: photos).isEmpty)
        #expect(PhotoViewerFacts.decodedIDs(around: nil, in: photos).isEmpty)
        #expect(PhotoViewerFacts.id(movingBy: 1, from: 2, in: photos) == 3)
        #expect(PhotoViewerFacts.id(movingBy: -1, from: 1, in: photos) == nil)
        #expect(PhotoViewerFacts.id(movingBy: 1, from: 4, in: photos) == nil)
        #expect(PhotoViewerFacts.id(movingBy: 1, from: nil, in: photos) == nil)
    }

    @Test func theShownPageFollowsTheFallbackWhenItsPhotoIsDropped() {
        // A series past the session's limit of 100 drops the oldest records (issue #102).
        let all = (1...(NopeConfiguration.app.viewer.maximumRecords + 1)).map { Self.photo($0) }
        let kept = Array(all.suffix(NopeConfiguration.app.viewer.maximumRecords))
        #expect(kept.first?.id == 2)
        // The page shown was the first photo, which is gone: the shown page becomes the newest,
        // the one the viewer draws, so it gets the zoom binding (`isZoomable`).
        let shown = PhotoViewerFacts.shownID(1, in: kept)
        #expect(shown == NopeConfiguration.app.viewer.maximumRecords + 1)
        #expect(PhotoViewerFacts.isZoomable(page: kept.last!.id, shownID: shown))
        #expect(!PhotoViewerFacts.isZoomable(page: kept.last!.id, shownID: 1))
        #expect(!PhotoViewerFacts.isZoomable(page: kept[0].id, shownID: shown))
        // A photo still kept stays shown; nothing to show, nothing chosen.
        #expect(PhotoViewerFacts.shownID(50, in: kept) == 50)
        #expect(PhotoViewerFacts.shownID(nil, in: kept) == NopeConfiguration.app.viewer.maximumRecords + 1)
        #expect(PhotoViewerFacts.shownID(1, in: []) == nil)
    }

    @Test func pagesDecodeAtTheirFittedSizeAndTheZoomedPageAtFull() {
        // Issue #103: a 3072 × 2304 preview fitted on a 402-point page at 3 pixels per point is
        // 1206 pixels wide, so each page decodes at 1206 pixels instead of 3072.
        let photos = [Self.photo(1), Self.photo(2), Self.photo(3), Self.photo(4)]
        let page = CGSize(width: 402, height: 600)
        let fitted = PhotoViewerFacts.decodes(around: 2, in: photos, page: page, displayScale: 3, isZoomed: false)
        #expect(fitted == [.init(id: 2, maximumPixelSize: 1206), .init(id: 1, maximumPixelSize: 1206), .init(id: 3, maximumPixelSize: 1206)])
        // Zoomed past fit, the page shown decodes at the preview's own size; its neighbors don't.
        let zoomed = PhotoViewerFacts.decodes(around: 2, in: photos, page: page, displayScale: 3, isZoomed: true)
        #expect(zoomed == [.init(id: 2, maximumPixelSize: nil), .init(id: 1, maximumPixelSize: 1206), .init(id: 3, maximumPixelSize: 1206)])
        // A part pixel rounds up, so the fitted picture is never enlarged.
        #expect(PhotoViewerFacts.decodeSide(preview: CGSize(width: 3072, height: 2304), page: CGSize(width: 402.5, height: 600), displayScale: 3) == 1208)
        // A page as large as the preview, or larger, decodes it at its own size.
        #expect(PhotoViewerFacts.decodeSide(preview: CGSize(width: 3072, height: 2304), page: CGSize(width: 2000, height: 1500), displayScale: 2) == nil)
        // A 13-inch iPad page (1376 × 1032 points at 2): 2752 pixels, a little less than the preview.
        #expect(PhotoViewerFacts.decodeSide(preview: CGSize(width: 3072, height: 2304), page: CGSize(width: 1376, height: 1032), displayScale: 2) == 2752)
        #expect(PhotoViewerFacts.decodeSide(preview: CGSize(width: 3072, height: 2304), page: CGSize(width: 1536, height: 1152), displayScale: 2) == nil)
        // Before the page is laid out nothing is decoded; a photo without a preview asks for
        // nothing smaller.
        #expect(PhotoViewerFacts.decodes(around: 2, in: photos, page: .zero, displayScale: 3, isZoomed: false).isEmpty)
        let released = [Self.photo(1, preview: nil, released: true)]
        #expect(PhotoViewerFacts.decodes(around: 1, in: released, page: page, displayScale: 3, isZoomed: false) == [.init(id: 1, maximumPixelSize: nil)])
        #expect(PhotoViewerFacts.decodes(around: nil, in: photos, page: page, displayScale: 3, isZoomed: false).isEmpty)
    }

    @Test func factsWrapInANarrowWindowAndColumn() {
        // Issue #110: at the largest text size "Processed · HEIF" and "Not signed" are lines one
        // above the other; in a narrow window each must wrap rather than run past the edge. The
        // column's facts wrap inside the column the same way. The scrolling row is measured at
        // 288 points: the narrowest window, 320 points, less the viewer's 16-point margins (its own
        // padding leaves the words 256).
        let saved = SavedPhoto(formats: [.raw, .heif, .jpeg], isProcessedFallback: true, signature: .unsigned(.failed), metadata: [:])
        let photo = Self.photo(1, saved: saved)
        let cases: [(ViewerActions.Arrangement, CGFloat, [DynamicTypeSize])] = [
            (.scrolling, 288, [.accessibility5, .accessibility1]),
            (.column, NopeSize.column, [.large, .xxxLarge]),
            (.row, 320, [.large, .xxxLarge]),
        ]
        for (arrangement, width, sizes) in cases {
            for size in sizes {
                let facts = ViewerFacts(photo: photo, photos: [photo], arrangement: arrangement) {}
                    .environment(\.dynamicTypeSize, size)
                let fitting = UIHostingController(rootView: facts)
                    .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
                #expect(fitting.width <= width, "\(arrangement), \(size): \(fitting)")
                #expect(fitting.height >= NopeSize.minTarget, "\(arrangement), \(size): \(fitting)")
            }
        }
    }

    @Test func zoomReachesThePreviewsPixelsAndAtLeastTwiceFit() {
        let preview = CGSize(width: 3072, height: 2304)
        // An iPhone page of 402 points at 3 pixels per point: 1206 pixels, so 2.55 × fit.
        let iPhone = PhotoViewerFacts.maximumZoom(preview: preview, in: CGSize(width: 402, height: 600), displayScale: 3)
        #expect(abs(iPhone - 3072 / 1206) < 0.001)
        // A large page needs less than 2 × to reach the pixels; the limit stays at 2.
        #expect(PhotoViewerFacts.maximumZoom(preview: preview, in: CGSize(width: 1200, height: 900), displayScale: 2) == 2)
        #expect(PhotoViewerFacts.maximumZoom(preview: preview, in: .zero, displayScale: 3) == 2)
        #expect(PhotoViewerFacts.fittedSize(of: CGSize(width: 4, height: 3), in: CGSize(width: 400, height: 600)) == CGSize(width: 400, height: 300))
        #expect(PhotoViewerFacts.fittedSize(of: .zero, in: CGSize(width: 1, height: 1)) == .zero)
    }

    @Test func zoomKeepsThePointInPlaceAndStaysInsideThePicture() {
        let page = CGSize(width: 400, height: 600)
        let fitted = CGSize(width: 400, height: 300)
        // Zooming about the center leaves the picture centered.
        let centered = PhotoViewerZoom.fit.zoomed(to: 2, around: CGPoint(x: 200, y: 300), page: page, fitted: fitted, maximum: 3)
        #expect(centered == PhotoViewerZoom(scale: 2, offset: .zero))
        #expect(centered.isZoomed)
        #expect(!PhotoViewerZoom.fit.isZoomed)
        // About a point right of center, the picture moves left to keep it under the finger.
        let right = PhotoViewerZoom.fit.zoomed(to: 2, around: CGPoint(x: 300, y: 300), page: page, fitted: fitted, maximum: 3)
        #expect(right.offset == CGSize(width: -100, height: 0))
        // The scale stays between fit and the limit.
        #expect(PhotoViewerZoom.fit.zoomed(to: 9, around: .zero, page: page, fitted: fitted, maximum: 3).scale == 3)
        #expect(centered.zoomed(to: 0.2, around: .zero, page: page, fitted: fitted, maximum: 3) == .fit)
        // A drag past the edge stops at it: at 2 × the picture is 800 × 600, 200 points past each side.
        let dragged = centered.panned(by: CGSize(width: 500, height: 500), from: .zero, page: page, fitted: fitted)
        #expect(dragged.offset == CGSize(width: 200, height: 0))
    }

    @Test func fallbackIsNeverStretched() {
        #expect(PhotoViewerFacts.fallbackSide(thumbnailLongestSide: 156) == NopeSize.viewerFallback)
        #expect(PhotoViewerFacts.fallbackSide(thumbnailLongestSide: 40) == 80)
        #expect(NopeSize.viewerFallback == 160)
    }

    // MARK: - A canceled swipe down (issue #196; release-1.1.md, 17.1)

    @Test func theOffsetIsTheTravelOfADragDown() {
        let down = CGSize(width: 10, height: 120)
        #expect(PhotoViewerFacts.dismissOffset(translation: down, isZoomed: false, layout: .stacked, reduceMotion: false) == 120)
        #expect(PhotoViewerFacts.dismissOffset(translation: down, isZoomed: false, layout: .column, reduceMotion: false) == 120)
    }

    @Test func theOffsetIsZeroForEveryOtherDrag() {
        /// The offset of a drag on a photo at fit, stacked, without Reduce Motion.
        func offset(_ width: CGFloat, _ height: CGFloat) -> CGFloat {
            PhotoViewerFacts.dismissOffset(
                translation: CGSize(width: width, height: height), isZoomed: false, layout: .stacked, reduceMotion: false)
        }
        #expect(offset(0, 0) == 0, "no drag")
        #expect(offset(200, 30) == 0, "sideways")
        #expect(offset(-200, 30) == 0, "sideways, the other way")
        #expect(offset(0, -150) == 0, "up")
        // Down, then sideways: the offset follows the drag in progress, nothing kept from before.
        #expect(offset(20, 150) == 150)
        #expect(offset(180, 150) == 0)
        #expect(offset(40, 160) == 160, "down again")
        #expect(offset(100, 100) == 0, "exactly diagonal is not down")
    }

    @Test func theOffsetIsZeroWhileZoomedScrollingOrWithReduceMotion() {
        let down = CGSize(width: 0, height: 300)
        #expect(PhotoViewerFacts.dismissOffset(translation: down, isZoomed: true, layout: .stacked, reduceMotion: false) == 0)
        #expect(PhotoViewerFacts.dismissOffset(translation: down, isZoomed: false, layout: .scrolling, reduceMotion: false) == 0)
        #expect(PhotoViewerFacts.dismissOffset(translation: down, isZoomed: false, layout: .stacked, reduceMotion: true) == 0)
    }

    @Test func aDragThatTurnsAwayFromDownReturnsWithTheMotion() {
        let down = CGSize(width: 10, height: 120)
        let sideways = CGSize(width: 130, height: 120)
        #expect(PhotoViewerFacts.turnsAwayFromDown(from: down, to: sideways))
        #expect(PhotoViewerFacts.turnsAwayFromDown(from: down, to: CGSize(width: 0, height: -5)))
        // Still down, turning down again, and a drag that never went down: nothing to return.
        #expect(!PhotoViewerFacts.turnsAwayFromDown(from: down, to: CGSize(width: 10, height: 140)))
        #expect(!PhotoViewerFacts.turnsAwayFromDown(from: sideways, to: down))
        #expect(!PhotoViewerFacts.turnsAwayFromDown(from: .zero, to: sideways))
    }

    @Test func aReleasePastAThirdClosesByTravelOrByWhereItWasHeading() {
        let page: CGFloat = 600
        /// Whether a release with this travel and predicted end closes the viewer at fit.
        func closes(_ height: CGFloat, predicted: CGFloat? = nil, width: CGFloat = 0) -> Bool {
            PhotoViewerFacts.closesOnRelease(
                translation: CGSize(width: width, height: height), predictedEnd: CGSize(width: width, height: predicted ?? height),
                pageHeight: page, isZoomed: false)
        }
        #expect(!closes(199), "just under a third")
        #expect(closes(201), "just over a third")
        #expect(!closes(100, predicted: 199), "heading just under a third")
        #expect(closes(100, predicted: 201), "heading past a third")
        #expect(!closes(250, width: 300), "more sideways than down")
        #expect(!closes(-250, predicted: -400), "up")
    }

    @Test func aReleaseNeverClosesAZoomedPhoto() {
        #expect(
            !PhotoViewerFacts.closesOnRelease(
                translation: CGSize(width: 0, height: 500), predictedEnd: CGSize(width: 0, height: 900), pageHeight: 600, isZoomed: true))
    }

    // MARK: - Close where Last Photo was (issue #143; release-1.1.md, 17)

    @Test func stackedCloseTakesLastPhotosPlace() {
        // A 402 × 874 point iPhone: the safe area from 62 to 840; Last Photo 52 points, 47 from the
        // leading edge, centered 47 points above the safe area's bottom in a 94-point row.
        let container = CGRect(x: 0, y: 62, width: 402, height: 778)
        let lastPhoto = CGRect(x: 47, y: 767, width: 52, height: 52)
        let placement = CameraLayout.viewerClosePlacement(lastPhoto: lastPhoto, in: container, bottomInset: 34, layout: .stacked, isRightToLeft: false)
        #expect(placement == .stacked(leadingInset: 47, rowHeight: 2 * (840 - 793), reach: 0))
        // Right to left, Last Photo is on the right; leading is measured from the right edge.
        let mirrored = CGRect(x: 402 - 47 - 52, y: 767, width: 52, height: 52)
        #expect(
            CameraLayout.viewerClosePlacement(lastPhoto: mirrored, in: container, bottomInset: 34, layout: .stacked, isRightToLeft: true)
                == .stacked(leadingInset: 47, rowHeight: 94, reach: 0))
    }

    @Test func stackedCloseFollowsLastPhotoIntoTheHomeIndicatorsInset() {
        // The camera's shutter row reaches into the inset (1.3): Last Photo's middle is 18 points
        // above the safe area's bottom and its lower edge 8 points below it.
        let container = CGRect(x: 0, y: 62, width: 402, height: 778)
        let lastPhoto = CGRect(x: 72, y: 796, width: 52, height: 52)
        func placement(bottomInset: CGFloat, layout: CameraLayout = .stacked, lastPhoto: CGRect) -> ViewerClosePlacement? {
            CameraLayout.viewerClosePlacement(
                lastPhoto: lastPhoto, in: container, bottomInset: bottomInset, layout: layout, isRightToLeft: false)
        }
        // A whole shutter row, 88 points, centered on Last Photo.
        #expect(placement(bottomInset: 34, lastPhoto: lastPhoto) == .stacked(leadingInset: 72, rowHeight: 88, reach: 26))
        // Never further than the inset: the row is then lower than a shutter row.
        #expect(
            placement(bottomInset: 34, lastPhoto: lastPhoto.offsetBy(dx: 0, dy: 20))
                == .stacked(leadingInset: 72, rowHeight: 64, reach: 34))
        // No inset, or an arrangement that doesn't reach into it: the viewer's own place.
        #expect(placement(bottomInset: 0, lastPhoto: lastPhoto) == nil)
        #expect(placement(bottomInset: 34, layout: .column, lastPhoto: lastPhoto) == nil)
    }

    @Test func closeStandsInTheStripBesideTheSafeAreaWhereLastPhotoDoes() {
        // The iPhone Duo's outer display: the camera's controls stand in the strip beside the safe
        // area, 84 points wide (the Simulator's), and Last Photo is in it.
        let container = CGRect(x: 0, y: 20, width: 366, height: 600)
        let lastPhoto = CGRect(x: 382, y: 510, width: 52, height: 52)
        func placement(
            _ lastPhoto: CGRect, in container: CGRect = container, trailingInset: CGFloat = 84, layout: CameraLayout = .stacked,
            isRightToLeft: Bool = false
        ) -> ViewerClosePlacement? {
            CameraLayout.viewerClosePlacement(
                lastPhoto: lastPhoto, in: container, bottomInset: 21, trailingInset: trailingInset, layout: layout,
                isRightToLeft: isRightToLeft)
        }
        // Closed, the viewer's row; open like a book, its column: Close alone on Last Photo's frame.
        #expect(placement(lastPhoto) == .strip(top: 490, edgeInset: 16))
        #expect(placement(lastPhoto, layout: .column) == .strip(top: 490, edgeInset: 16))
        // The strip reaches to the screen's lower edge, as the camera's.
        #expect(placement(lastPhoto.offsetBy(dx: 0, dy: 75)) == .strip(top: 565, edgeInset: 16))
        // Half a point past the screen's edge is rounding.
        #expect(placement(lastPhoto.offsetBy(dx: 16.4, dy: 0)) == .strip(top: 490, edgeInset: 0))
        // Right to left, the strip is before the viewer's left edge.
        let mirrored = CGRect(x: 100, y: 20, width: 366, height: 600)
        #expect(placement(CGRect(x: 32, y: 510, width: 52, height: 52), in: mirrored, isRightToLeft: true) == .strip(top: 490, edgeInset: 16))
        // Full-width rows at accessibility sizes, no frame and no viewer: the viewer's own places.
        #expect(placement(lastPhoto, layout: .scrolling) == nil)
        #expect(placement(.zero) == nil)
        #expect(placement(lastPhoto, in: CGRect(x: 0, y: 20, width: 0, height: 600)) == nil)
        #expect(placement(lastPhoto, in: CGRect(x: 0, y: 20, width: 366, height: 0)) == nil)
        // An inset too narrow for the controls is no strip, and a frame outside the strip isn't
        // placed in it: the arrangement's own rule decides, as without a strip.
        #expect(placement(lastPhoto, trailingInset: 59) == nil)
        #expect(placement(lastPhoto.offsetBy(dx: 0, dy: 200)) == nil)
        #expect(
            placement(CGRect(x: 47, y: 547, width: 52, height: 52))
                == CameraLayout.viewerClosePlacement(
                    lastPhoto: CGRect(x: 47, y: 547, width: 52, height: 52), in: container, bottomInset: 21, layout: .stacked,
                    isRightToLeft: false))
    }

    @Test func columnCloseTakesLastPhotosPlace() {
        // An 11-inch iPad sideways: a 120-point column on the trailing edge, Last Photo 16 points
        // below the 76-point shutter centered in the column.
        let container = CGRect(x: 0, y: 24, width: 1180, height: 776)
        let lastPhoto = CGRect(x: 1180 - 60 - 26, y: 24 + 388 + 38 + 16, width: 52, height: 52)
        #expect(
            CameraLayout.viewerClosePlacement(lastPhoto: lastPhoto, in: container, bottomInset: 34, layout: .column, isRightToLeft: false)
                == .column(width: 120, closeTop: 388 + 38 + 16))
        let mirrored = CGRect(x: 60 - 26, y: lastPhoto.minY, width: 52, height: 52)
        #expect(
            CameraLayout.viewerClosePlacement(lastPhoto: mirrored, in: container, bottomInset: 34, layout: .column, isRightToLeft: true)
                == .column(width: 120, closeTop: 388 + 38 + 16))
    }

    @Test func closeKeepsTheViewersOwnPlaceWhenTheRuleDoesNotApply() {
        let container = CGRect(x: 0, y: 62, width: 402, height: 778)
        let lastPhoto = CGRect(x: 47, y: 767, width: 52, height: 52)
        // Full-width rows at accessibility sizes.
        #expect(CameraLayout.viewerClosePlacement(lastPhoto: lastPhoto, in: container, bottomInset: 34, layout: .scrolling, isRightToLeft: false) == nil)
        // No frame, or one outside the viewer (measured in another window size).
        #expect(CameraLayout.viewerClosePlacement(lastPhoto: .zero, in: container, bottomInset: 34, layout: .stacked, isRightToLeft: false) == nil)
        #expect(
            CameraLayout.viewerClosePlacement(
                lastPhoto: lastPhoto.offsetBy(dx: 0, dy: 200), in: container, bottomInset: 34, layout: .stacked, isRightToLeft: false) == nil)
        #expect(CameraLayout.viewerClosePlacement(lastPhoto: lastPhoto, in: .zero, bottomInset: 34, layout: .stacked, isRightToLeft: false) == nil)
        // A stacked frame in the upper half, or past the middle of the width, isn't a shutter row's.
        #expect(
            CameraLayout.viewerClosePlacement(
                lastPhoto: CGRect(x: 47, y: 100, width: 52, height: 52), in: container, bottomInset: 34, layout: .stacked, isRightToLeft: false) == nil)
        #expect(
            CameraLayout.viewerClosePlacement(
                lastPhoto: CGRect(x: 300, y: 767, width: 52, height: 52), in: container, bottomInset: 34, layout: .stacked, isRightToLeft: false) == nil)
        // A column frame from the stacked camera: the column would be wider than half the window.
        #expect(CameraLayout.viewerClosePlacement(lastPhoto: lastPhoto, in: container, bottomInset: 34, layout: .column, isRightToLeft: false) == nil)
        // Half a point of rounding still counts as inside.
        #expect(
            CameraLayout.viewerClosePlacement(
                lastPhoto: CGRect(x: -0.4, y: 780, width: 52, height: 52), in: container, bottomInset: 34, layout: .stacked, isRightToLeft: false)
                == .stacked(leadingInset: 0, rowHeight: 88, reach: 10))
    }

    // MARK: - Voice Control names and the held-files note

    @Test func theFactsAnswerToTheVisibleDetailsWord() {
        // AGENTS.md: a Voice Control name matches the visible label. The block shows "Details"
        // (string 430) and is named Photo Details; it answers to both, the visible word first.
        #expect(PhotoViewerText.factsInputLabels(isVideo: false) == ["Details", "Photo Details"])
        #expect(PhotoViewerText.factsInputLabels(isVideo: true) == ["Details", "Video Details"])
        #expect(PhotoViewerText.detailsWord == "Details")
    }

    @Test func theNoteGoesOnThePhotoOnlyWhileThePreviewIsKept() {
        let kept = Self.photo(1)
        let released = Self.photo(2, preview: nil, released: true)
        #expect(PhotoViewerFacts.showsShareNote(of: kept, canShare: true, holdsFiles: false, showsFailure: false))
        // Issue #263: once the preview went too, the fallback's sentence says it; no note line.
        #expect(!PhotoViewerFacts.showsShareNote(of: released, canShare: true, holdsFiles: false, showsFailure: false))
        // The files held, the Lock Screen camera, and Photo Not Saved show no note.
        #expect(!PhotoViewerFacts.showsShareNote(of: kept, canShare: true, holdsFiles: true, showsFailure: false))
        #expect(!PhotoViewerFacts.showsShareNote(of: kept, canShare: false, holdsFiles: false, showsFailure: false))
        #expect(!PhotoViewerFacts.showsShareNote(of: kept, canShare: true, holdsFiles: false, showsFailure: true))
        #expect(!PhotoViewerFacts.showsShareNote(of: nil, canShare: true, holdsFiles: false, showsFailure: false))
    }

    /// iPhone upright, iPhone sideways, and iPad in landscape.
    nonisolated static let noteWindows = [CGSize(width: 402, height: 874), CGSize(width: 874, height: 402), CGSize(width: 1180, height: 820)]

    @Test(arguments: noteWindows)
    func aPhotoWhoseFilesWentButWhosePreviewIsKeptShowsTheNoteOnThePhoto(window size: CGSize) async throws {
        // Design 6.3: the session holds files up to the app's `maximumHeldFileBytes` while it
        // keeps 20 previews, so a RAW photo's files go while its preview stays. String 106 is then
        // a note on the photo's lower edge, at most 480 points wide, and not the fallback's line.
        let saver = PhotoSaver(
            developer: GatedCopier(), signer: nil, reader: EmptyReader(), library: NoLibrary(), appVersion: "1.1.0", softwareName: TestBrand.softwareName,
            shareStaging: NoStaging(), metadataPolicy: NopeConfiguration.app.metadataPolicy, metadataText: NopeConfiguration.app.metadataText, dngPreview: NopeConfiguration.app.dngPreview, viewer: NopeConfiguration.app.viewer)
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable), saver: saver)
        let large = NopeConfiguration.app.viewer.maximumHeldFileBytes / 2 + 1
        model.keepInSession((Self.saved(), Self.preview), lens: Self.wide, takenAt: Date(timeIntervalSince1970: 0))
        let older = try #require(model.sessionPhotos.photos.last?.id)
        model.keepInSession((Self.saved(), Self.preview), lens: Self.wide, takenAt: Date(timeIntervalSince1970: 1))
        model.holdSavedFiles([PhotoFile(format: .raw, data: Data(count: large))])
        let newest = try #require(model.sessionPhotos.photos.last?.id)
        #expect(model.canShare(newest))
        // Holding the older photo's files again goes past the limit: the newest photo's go.
        model.sessionPhotos.hold([PhotoFile(format: .raw, data: Data(count: large))], of: older)
        #expect(!model.canShare(newest))
        #expect(model.sessionPhotos.photo(id: newest)?.preview != nil)

        let (probe, window) = await Self.hostViewer(model, in: size)
        defer { window.isHidden = true }

        let photo = try #require(probe.frames["photo"], "\(size): no photo")
        let note = try #require(probe.frames["note.photoEdge"], "\(size): no note on the photo")
        #expect(note.width > 0 && note.width <= NopeSize.noticeLineMaxWidth + 0.5, "\(size): \(note)")
        #expect(photo.insetBy(dx: -0.5, dy: -0.5).contains(note), "\(size): \(note) outside \(photo)")
        // On the lower edge, not the fallback's centered group.
        #expect(note.midY > photo.midY, "\(size): \(note) in \(photo)")
    }

    @Test func aPhotoWithoutAPreviewShowsNoNoteLine() async throws {
        // The contrast case: backgrounding releases the preview and the files. The fallback's one
        // sentence says Share… is dimmed (issue #263), so no note line shows, on the photo's edge
        // or under the fallback.
        let saver = PhotoSaver(
            developer: GatedCopier(), signer: nil, reader: EmptyReader(), library: NoLibrary(), appVersion: "1.1.0", softwareName: TestBrand.softwareName,
            shareStaging: NoStaging(), metadataPolicy: NopeConfiguration.app.metadataPolicy, metadataText: NopeConfiguration.app.metadataText, dngPreview: NopeConfiguration.app.dngPreview, viewer: NopeConfiguration.app.viewer)
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: SimulatedCaptureBackend(permission: .authorized, capturePreference: .bayerRAWWhereAvailable), saver: saver)
        model.keepInSession((Self.saved(), Self.preview), lens: Self.wide, takenAt: Date(timeIntervalSince1970: 0))
        model.holdSavedFiles([PhotoFile(format: .raw, data: Data([1]))])
        model.sessionPhotos.releasePreviews()
        let (probe, window) = await Self.hostViewer(model, in: CGSize(width: 402, height: 874))
        defer { window.isHidden = true }
        #expect(probe.frames["photo"] != nil)
        #expect(probe.frames["note.photoEdge"] == nil)
        #expect(probe.frames.keys.filter { $0.hasPrefix("note.") }.isEmpty, "\(probe.frames.keys.sorted())")
    }

    /// Hosts the viewer in a window of a size with a frame probe, and lays it out.
    ///
    /// - Parameters:
    ///   - model: The camera model whose session the viewer shows.
    ///   - size: The window's size, in points.
    ///   - textSize: The text size.
    /// - Returns: The probe and the window, key and visible.
    static func hostViewer(_ model: CameraModel, in size: CGSize, textSize: DynamicTypeSize = .large) async -> (ViewerFrameProbe, UIWindow) {
        let probe = ViewerFrameProbe()
        let screen = PhotoViewerScreen(model: model, openPhoto: {}, close: {})
            .environment(\.viewerFrameProbe, probe)
            .dynamicTypeSize(textSize)
        let window = (NightModeViewfinderTests.FramedWindowMaker() as any NightModeViewfinderTests.FramedWindowMaking)
            .makeWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = UIHostingController(rootView: screen)
        window.makeKeyAndVisible()
        for _ in 0..<10 {
            window.rootViewController?.view.setNeedsLayout()
            window.layoutIfNeeded()
            try? await Task.sleep(for: .milliseconds(25))
        }
        return (probe, window)
    }
}
