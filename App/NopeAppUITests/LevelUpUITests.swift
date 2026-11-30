import XCTest

/// UI tests for the up level: the two-axis level when the device points straight up, at a
/// ceiling or the sky (issue #152; docs/design/release-1.1.md, section 15).
///
/// `-NopeSimulatedGravity becomesUpLevel` sends a reading pointing up with the top edge tipped
/// about 5 degrees toward the person below, then a level one `SimulatedGravity.levelAfterSeconds`
/// later; `up` sends only the level one. A haptic and an announcement can't be observed in a UI
/// test: the path to them runs here, and their words are checked by
/// `OverlayDrawingTests.levelAnnouncementsMatchTheirValues`.
extension NopeAppUITests {
    /// How far the up level's inner circle sits from the ring's center for the tilted reading,
    /// in points: about 5 degrees at `LevelOverlay.pointsPerDegree` (3 points a degree).
    static let upTiltedOffset: CGFloat = 15

    /// The inner circle's radius, in points (`LevelOverlay`, 24 points across).
    static let upInnerRadius: CGFloat = 12

    /// The new words of the Level switch's explanation (string 144).
    static let upLevelExplanation = "a two-axis level when you point straight down or straight up"

    /// The up level tilted, then level: its VoiceOver value, the figure (the inner circle moved
    /// toward the edge tipped toward the person, then filled in the middle) and the audits.
    @MainActor
    func testUpLevelBecomesLevel() throws {
        let app = launchLevel("becomesUpLevel")
        XCTAssertTrue(levelReads(app, "Pointing up, not level"))
        let level = app.otherElements.matching(NSPredicate(format: "label == 'Level'")).firstMatch
        let center = CGPoint(x: level.frame.midX, y: level.frame.midY)
        settle()
        let tilted = LevelUpScreen()
        attachScreen(tilted, "pointing up, tilted")
        // Still tilted when the screenshot was taken, so a late screenshot fails naming the
        // real cause instead of the figure.
        XCTAssertTrue(levelReads(app, "Pointing up, not level", timeout: 0), "the screenshot was taken after the level became level")
        // The top edge is tipped toward the person: the inner circle sits above the middle, so
        // its outline crosses the points 15 pt up and 12 pt to either side, and not the same
        // points below the middle.
        for side in [-Self.upInnerRadius, Self.upInnerRadius] {
            XCTAssertTrue(
                tilted.isWhite(CGPoint(x: center.x + side, y: center.y - Self.upTiltedOffset)),
                "the inner circle is toward the top edge")
            XCTAssertFalse(
                tilted.isWhite(CGPoint(x: center.x + side, y: center.y + Self.upTiltedOffset)),
                "the inner circle is not toward the bottom edge")
        }
        XCTAssertFalse(tilted.isWhite(center), "not level: the middle is not filled")
        try audit(app)

        XCTAssertTrue(levelReads(app, "Pointing straight up, level", timeout: 30))
        settle()
        let levelScreen = LevelUpScreen()
        attachScreen(levelScreen, "pointing straight up, level")
        XCTAssertTrue(levelScreen.isWhite(center), "level: the inner circle is filled, in the middle of the ring")
        try audit(app)
    }

    /// In Night Mode the up level is red: with the viewfinder tinted red, nothing in the
    /// figure's square is any other color, and the filled inner circle is full red.
    @MainActor
    func testUpLevelIsRedInNightMode() throws {
        let app = launch("manual", extraArguments: ["-NopeSimulatedGravity", "up"] + Self.levelOn + Self.redViewfinder)
        XCTAssertTrue(app.buttons["Take Photo"].waitForExistence(timeout: 20))
        XCTAssertTrue(levelReads(app, "Pointing straight up, level"))
        let level = app.otherElements.matching(NSPredicate(format: "label == 'Level'")).firstMatch
        let center = CGPoint(x: level.frame.midX, y: level.frame.midY)
        settle()
        let screen = LevelUpScreen()
        attachScreen(screen, "pointing straight up, Night Mode")
        XCTAssertTrue(screen.isRed(center), "the filled inner circle is red")
        // The figure: the ring is 48 pt across with a 4 pt edge; 40 pt either side holds it.
        let square = CGRect(x: center.x - 40, y: center.y - 40, width: 80, height: 80)
        XCTAssertGreaterThan(screen.redPixels(in: square), 0, "the check sees the figure")
        XCTAssertEqual(screen.nonRedPixels(in: square), 0, "white, blue or other colors in the level")
        try audit(app)
    }

    /// The Level switch's explanation names straight up as well as straight down (string 144).
    @MainActor
    func testLevelExplanationNamesStraightUp() throws {
        let app = launch("denied")
        openSettingsScreen(app)
        openLevelSettingsRow(app, "settings.overlays")
        XCTAssertTrue(app.navigationBars["Viewfinder Overlays"].waitForExistence(timeout: 5))
        let explanation = scrollIntoView(app, element(app, containing: Self.upLevelExplanation))
        XCTAssertTrue(explanation.exists, "the Level explanation names straight up")
        try audit(app, checksContrast: !isPad)
    }

    /// Keeps a screenshot with the test's results.
    @MainActor
    private func attachScreen(_ screen: LevelUpScreen, _ name: String) {
        let attachment = XCTAttachment(image: screen.image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

/// A screenshot of the screen as 8-bit sRGB pixels, sampled at points.
private struct LevelUpScreen {
    /// The screenshot.
    let image: UIImage

    /// The bytes, four per pixel (red, green, blue, alpha), or empty when it couldn't be drawn.
    private let bytes: [UInt8]

    /// The width in pixels.
    private let width: Int

    /// The height in pixels.
    private let height: Int

    /// Takes a screenshot of the screen.
    @MainActor
    init() {
        let image = XCUIScreen.main.screenshot().image
        let cgImage = image.cgImage
        let width = cgImage?.width ?? 0
        let height = cgImage?.height ?? 0
        self.image = image
        self.width = width
        self.height = height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB),
                let context = CGContext(
                    data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        self.bytes = drawn ? bytes : []
    }

    /// The color at a point of the screen, clamped to the image; black when it couldn't be read.
    private func color(at point: CGPoint) -> (red: Int, green: Int, blue: Int) {
        guard !bytes.isEmpty else { return (0, 0, 0) }
        let x = min(max(Int(point.x * image.scale), 0), width - 1)
        let y = min(max(Int(point.y * image.scale), 0), height - 1)
        let offset = (y * width + x) * 4
        return (Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2]))
    }

    /// Whether the screen is white at a point: the level's guide color.
    func isWhite(_ point: CGPoint) -> Bool {
        let (red, green, blue) = color(at: point)
        return min(red, green, blue) > 230
    }

    /// Whether the screen is full red at a point: the guide color in Night Mode.
    func isRed(_ point: CGPoint) -> Bool {
        let (red, green, blue) = color(at: point)
        return red > 230 && max(green, blue) < 24
    }

    /// The pixels in a frame, sampled every point, that aren't black or red, by the rule of
    /// `nonRedPixels(_:outside:)`: green or blue above a quarter of the red, and visible.
    func nonRedPixels(in frame: CGRect) -> Int {
        count(in: frame) { red, green, blue in max(green, blue) > max(24, red / 4) }
    }

    /// The pixels in a frame, sampled every point, that are bright red.
    func redPixels(in frame: CGRect) -> Int {
        count(in: frame) { red, green, blue in red > 230 && max(green, blue) < 24 }
    }

    /// Counts the sampled points of a frame whose color passes a test.
    private func count(in frame: CGRect, matching test: (Int, Int, Int) -> Bool) -> Int {
        var count = 0
        for y in stride(from: frame.minY, to: frame.maxY, by: 1) {
            for x in stride(from: frame.minX, to: frame.maxX, by: 1) {
                let (red, green, blue) = color(at: CGPoint(x: x, y: y))
                if test(red, green, blue) { count += 1 }
            }
        }
        return count
    }
}
