import Foundation
import Testing

@testable import NopeUI

/// Moving a zoomed picture by named actions (WCAG 2.2, 2.5.7): the step of each direction, and the
/// edges it stops at.
@Suite struct PictureMoveTests {
    private let page = CGSize(width: 400, height: 600)

    @Test func eachDirectionMovesAQuarterOfThePage() {
        #expect(PictureMove.pageShare == 0.25)
        #expect(PictureMove.up.translation(page: page) == CGSize(width: 0, height: -150))
        #expect(PictureMove.down.translation(page: page) == CGSize(width: 0, height: 150))
        #expect(PictureMove.left.translation(page: page) == CGSize(width: -100, height: 0))
        #expect(PictureMove.right.translation(page: page) == CGSize(width: 100, height: 0))
        #expect(PictureMove.allCases == [.up, .down, .left, .right])
    }

    @Test func aPictureThatFillsThePageStopsAtItsEdges() {
        // At 2 × the picture is 800 × 1200: 200 points past each side, 300 past the top and bottom.
        #expect(PictureMove.right.moved(.zero, page: page, scale: 2) == CGSize(width: 100, height: 0))
        #expect(PictureMove.right.moved(CGSize(width: 150, height: 0), page: page, scale: 2) == CGSize(width: 200, height: 0))
        #expect(PictureMove.left.moved(CGSize(width: -150, height: 0), page: page, scale: 2) == CGSize(width: -200, height: 0))
        #expect(PictureMove.up.moved(CGSize(width: 0, height: -200), page: page, scale: 2) == CGSize(width: 0, height: -300))
        #expect(PictureMove.down.moved(CGSize(width: 20, height: 0), page: page, scale: 2) == CGSize(width: 20, height: 150))
        // At fit, and below it, nothing moves.
        #expect(PictureMove.down.moved(.zero, page: page, scale: 1) == .zero)
        #expect(PictureMove.left.moved(.zero, page: page, scale: 0.5) == .zero)
    }

    @Test func theViewersPictureMovesAndStopsAtItsEdges() {
        // A 400 × 300 picture at 2 × is 800 × 600: 200 points past each side, none above or below.
        let fitted = CGSize(width: 400, height: 300)
        let zoomed = PhotoViewerZoom(scale: 2, offset: .zero)
        #expect(zoomed.moved(.right, page: page, fitted: fitted) == PhotoViewerZoom(scale: 2, offset: CGSize(width: 100, height: 0)))
        #expect(zoomed.moved(.left, page: page, fitted: fitted).offset == CGSize(width: -100, height: 0))
        #expect(zoomed.moves(.right, page: page, fitted: fitted))
        // No room up or down: the action isn't offered.
        #expect(zoomed.moved(.up, page: page, fitted: fitted) == zoomed)
        #expect(!zoomed.moves(.up, page: page, fitted: fitted))
        #expect(!zoomed.moves(.down, page: page, fitted: fitted))
        // At the right edge, only the way back is offered.
        let atEdge = PhotoViewerZoom(scale: 2, offset: CGSize(width: 200, height: 0))
        #expect(!atEdge.moves(.right, page: page, fitted: fitted))
        #expect(atEdge.moves(.left, page: page, fitted: fitted))
        // A picture at fit doesn't move.
        #expect(PictureMove.allCases.allSatisfy { !PhotoViewerZoom.fit.moves($0, page: page, fitted: fitted) })
    }
}
