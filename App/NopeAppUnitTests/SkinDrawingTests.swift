import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// How a skin of the camera screen is drawn (issue #449, `SkinDrawing.swift`): on the camera's body
/// only, never on the picture, and as the flat screen where no skin is drawn.
@MainActor
struct SkinDrawingTests {
    /// Camera Body Look in a theme.
    static func palette(_ theme: NopeTheme = .standard) -> NopeSkinPalette {
        NopeSkinPalette(NopeSkin.cameraBody.materials!, theme: theme)
    }

    /// Writes down the skin the controls of a part of the screen read.
    private struct Reader: View {
        /// The skin.
        @ControlSkin private var skin

        /// Called with whether there is one.
        let read: (Bool) -> Void

        /// An empty square.
        var body: some View {
            read(skin != nil)
            return Color.clear.frame(width: 1, height: 1)
        }
    }

    /// Whether the controls of a part of the screen are drawn with the skin.
    private func isSkinned<V: View>(_ part: (Reader) -> V) -> Bool {
        var found = false
        _ = ImageRenderer(content: part(Reader { found = $0 }).environment(\.cameraSkin, Self.palette())).cgImage
        return found
    }

    @Test func onlyAPartOnTheBodyIsDrawnWithTheSkin() {
        #expect(!isSkinned { $0 })
        #expect(isSkinned { $0.drawsSkin() })
        #expect(!isSkinned { $0.drawsSkin(false).drawsSkin() })
        #expect(!isSkinned { $0.environment(\.nopeSurface, .picture).drawsSkin() })
        #expect(!isSkinned { $0.environment(\.controlsLieOnPicture, true).drawsSkin() })
    }

    @Test func theColorsFollowTheSkinAndTheTheme() {
        let state = { (skin: NopeSkinIdentifier, theme: NopeTheme, night: Bool, contrast: Bool) in
            NopeSkinState.palette(of: skin, theme: theme, isNightMode: night, increaseContrast: contrast)
        }
        #expect(state(.cameraBody, .standard, false, false) == Self.palette())
        // Kept, then worked out again for another theme.
        #expect(state(.cameraBody, .standard, false, false) == Self.palette())
        #expect(state(.cameraBody, .white, false, false) == Self.palette(.white))
        #expect(state(.flat, .white, false, false) == nil)
        #expect(state(.cameraBody, .white, true, false) == nil)
        #expect(state(.cameraBody, .white, false, true) == nil)
    }

    // MARK: Buttons

    /// A control's flat look.
    private func flat(
        selected: Bool = false, fill: NopeIdleFill = .control, destructive: Bool = false,
        prominence: NopeControlProminence = .standard, enabled: Bool = true
    ) -> NopeControlAppearance {
        .resolve(
            isSelected: selected, idleFill: fill, isDestructive: destructive, prominence: prominence, isEnabled: enabled,
            isNightMode: false, increaseContrast: false)
    }

    @Test func aSelectedControlIsMetalWithAReadableLabel() {
        let palette = Self.palette(.blue)
        let selected = flat(selected: true).onSkin(palette, isSelected: true, idleFill: .none, isEnabled: true)
        #expect(selected.face == .init(palette: palette, isSelected: true, isOnTrack: true))
        #expect(selected.label == NopeColor.swatch(palette.engraving))
        #expect(selected.secondaryLabel == NopeColor.swatch(palette.engraving))
        let filled = flat(prominence: .filled)
            .onSkin(palette, isSelected: false, idleFill: .control, prominence: .filled, isEnabled: true)
        #expect(filled.face?.isSelected == true)
    }

    /// A selected word or lens lies on top of its track; every other button is set into the body.
    @Test func onlyAChoiceInATrackLiesOnTop() {
        func isOnTrack(_ fill: NopeIdleFill) -> Bool? {
            flat(selected: true, fill: fill).onSkin(Self.palette(), isSelected: true, idleFill: fill, isEnabled: true).face?.isOnTrack
        }
        #expect(isOnTrack(.none) == true)
        #expect(isOnTrack(.group) == true)
        #expect(isOnTrack(.control) == false)
        #expect(isOnTrack(.tile) == false)
    }

    /// Above it a face on top of its track leaves the ground as it is, within the 2 of 255 steps that the
    /// blur of the shadow under it may leave: no gap and no dark line. One set into the body has both.
    @Test(arguments: [NopeTheme.standard, .white]) func aFaceOnTopOfItsTrackHasNoGapAboveIt(theme: NopeTheme) throws {
        func pixels(isOnTrack: Bool) throws -> DrawnPixels {
            try DrawnPixels(
                of: SkinFace(palette: Self.palette(theme), shape: Rectangle(), isSelected: true, isOnTrack: isOnTrack)
                    .frame(width: 20, height: 20).padding(6).background(Color.gray))
        }
        let ground = try DrawnPixels(of: Color.gray.frame(width: 32, height: 32))
        // The rows above the face: 6 of 32 points.
        let above = ground.bytes.count * 6 / 32
        func largestChange(isOnTrack: Bool) throws -> Int {
            try zip(pixels(isOnTrack: isOnTrack).bytes.prefix(above), ground.bytes).map { abs(Int($0) - Int($1)) }.max() ?? 0
        }
        #expect(try largestChange(isOnTrack: true) <= 2)
        #expect(try largestChange(isOnTrack: false) > 20)
    }

    @Test(arguments: [NopeIdleFill.control, .tile])
    func aButtonThatIsNotSelectedKeepsItsLabel(fill: NopeIdleFill) {
        let idle = flat(fill: fill).onSkin(Self.palette(), isSelected: false, idleFill: fill, isEnabled: true)
        #expect(idle.face?.isSelected == false)
        #expect(idle.label == flat(fill: fill).label)
        #expect(idle.secondaryLabel == flat(fill: fill).secondaryLabel)
    }

    @Test func everyOtherControlStaysFlat() {
        let palette = Self.palette()
        #expect(flat().onSkin(nil, isSelected: true, idleFill: .control, isEnabled: true) == flat())
        #expect(flat(enabled: false).onSkin(palette, isSelected: true, idleFill: .control, isEnabled: false).face == nil)
        #expect(flat(fill: .none).onSkin(palette, isSelected: false, idleFill: .none, isEnabled: true).face == nil)
        #expect(
            flat(destructive: true).onSkin(palette, isSelected: false, idleFill: .control, isDestructive: true, isEnabled: true).face
                == nil)
    }

    /// A button in each style, drawn with and without the skin.
    @Test func eachButtonStyleDrawsTheFace() throws {
        func differs(_ button: some View) throws -> Bool {
            let onBody = button.padding(8).drawsSkin()
            return try DrawnPixels(of: onBody.environment(\.cameraSkin, Self.palette())) != DrawnPixels(of: onBody)
        }
        let button = Button {} label: { Text(verbatim: "A") }
        #expect(try differs(button.buttonStyle(NopeIconButtonStyle())))
        #expect(try differs(button.buttonStyle(NopeCapsuleStyle())))
        #expect(try differs(button.buttonStyle(NopeTileStyle(isOn: true))))
        #expect(try differs(button.buttonStyle(NopePillStyle(isOnPicture: false))))
        #expect(try !differs(button.buttonStyle(NopePillStyle(isOnPicture: true))))
    }

    /// Whether a view draws nothing: on a gray ground it leaves only the ground. The ground is needed
    /// because `ImageRenderer` returns the last picture of the same size when there is nothing at all
    /// to draw (measured on the iOS 27.2 Simulator: a clear square after a red one came back red).
    private static func drawsNothing(_ view: some View, size: CGSize) throws -> Bool {
        try DrawnPixels(of: view.background(Color.gray)) == DrawnPixels(of: Color.gray.frame(width: size.width, height: size.height))
    }

    // MARK: The body

    /// The size of a small screen, in points.
    private static let screen = CGSize(width: 120, height: 240)

    /// A screen with a picture and the body behind it.
    private func screen(
        _ theme: NopeTheme = .standard, clips: Bool = false, controls: SkinControlsPlace? = nil, hasPicture: Bool = true
    ) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 40)
            Color.clear.frame(width: 90, height: 120)
                .transformAnchorPreference(key: ViewfinderFrame.self, value: .bounds) { value, anchor in
                    guard hasPicture else { return }
                    value = ViewfinderAnchors(frame: anchor, clip: clips ? anchor : nil, controls: controls)
                }
            Color.clear.frame(height: 80)
        }
        .frame(width: Self.screen.width, height: Self.screen.height)
        .backgroundPreferenceValue(ViewfinderFrame.self) { SkinBody(palette: Self.palette(theme), picture: $0) }
    }

    @Test func theBodyIsDrawnOnceThereIsAPicture() throws {
        #expect(try Self.drawsNothing(screen(hasPicture: false), size: Self.screen))
        let rows = try DrawnPixels(of: screen())
        #expect(!stride(from: 3, to: rows.bytes.count, by: 4).contains { rows.bytes[$0] != 255 })
        #expect(try DrawnPixels(of: screen(clips: true)) == rows)
        #expect(try DrawnPixels(of: screen(controls: .beside(touchesPicture: true))) != rows)
        #expect(
            try DrawnPixels(of: screen(controls: .beside(touchesPicture: true)))
                != DrawnPixels(of: screen(controls: .beside(touchesPicture: false))))
        #expect(
            try DrawnPixels(of: screen(controls: .beside(touchesPicture: false)).environment(\.layoutDirection, .rightToLeft))
                != DrawnPixels(of: screen(controls: .beside(touchesPicture: false))))
    }

    @Test(arguments: NopeTheme.provided)
    func theBodyIsDrawnTheSameEachTime(theme: NopeTheme) throws {
        #expect(try DrawnPixels(of: screen(theme)) == DrawnPixels(of: screen(theme)))
    }

    @Test func aPinnedRowSaysWhereItStarts() throws {
        let view = VStack(spacing: 0) {
            Color.clear.frame(height: 120)
                .anchorPreference(key: ViewfinderFrame.self, value: .bounds) { ViewfinderAnchors(frame: $0) }
            Color.clear.frame(height: 40)
                .anchorPreference(key: ViewfinderFrame.self, value: .bounds) { ViewfinderAnchors(controls: .pinned($0)) }
        }
        .frame(width: Self.screen.width)
        var place: NopeSkinControls?
        let read = view.overlayPreferenceValue(ViewfinderFrame.self) { value in
            GeometryReader { proxy in
                let _ = place = value.controls?.resolved(in: proxy)
                Color.clear
            }
        }
        _ = try DrawnPixels(of: read)
        #expect(place == .pinned(top: 120))
    }

    // MARK: The shutter

    @Test(arguments: [ShutterButton.Face.photo, .timer(seconds: 3), .stop, .record(isTimeLapse: false), .stopRecording])
    func theShutterIsMetalOnlyWhileItCanBeUsed(face: ShutterButton.Face) throws {
        func shutter(isEnabled: Bool, skin: NopeSkinPalette?) throws -> DrawnPixels {
            try DrawnPixels(
                of: Button {} label: { Color.clear.frame(width: NopeSize.shutter, height: NopeSize.shutter) }
                    .buttonStyle(ShutterStyle(face: face, isEnabled: isEnabled, showsHeld: true) { _ in })
                    .drawsSkin()
                    .environment(\.cameraSkin, skin))
        }
        #expect(try shutter(isEnabled: true, skin: Self.palette()) != shutter(isEnabled: true, skin: nil))
        #expect(try shutter(isEnabled: false, skin: Self.palette()) == shutter(isEnabled: false, skin: nil))
    }

    // MARK: The mark

    /// Whether the mark's slot is empty in a row of a width.
    private func isEmpty(width: CGFloat, isShown: Bool = true, skin: NopeSkinPalette? = palette()) throws -> Bool {
        let slot = SkinMarkSlot(width: 70).frame(width: width).drawsSkin()
            .environment(\.cameraSkin, skin).environment(\.showsSkinMark, isShown)
        return try Self.drawsNothing(slot, size: CGSize(width: width, height: 70 / WordmarkOutline.aspectRatio))
    }

    @Test func theMarkShowsOnlyWhereItHasRoomAndIsWanted() throws {
        #expect(try !isEmpty(width: 200))
        #expect(try isEmpty(width: 72))
        #expect(try isEmpty(width: 200, isShown: false))
        #expect(try isEmpty(width: 200, skin: nil))
        #expect(SkinMarkSlot(width: 70).fits(70 + NopeSpace.l))
        #expect(!SkinMarkSlot(width: 70).fits(69 + NopeSpace.l))
    }

    @Test func theWordmarkIsNotMirroredFromRightToLeft() {
        #expect(WordmarkShape().layoutDirectionBehavior == .fixed)
    }

    @Test func theWordmarkFillsItsFrame() {
        let box = WordmarkShape().path(in: CGRect(x: 0, y: 0, width: 506, height: 155)).boundingRect
        // The brand outline's period ends 0.4 units past its 5060 wide view box.
        #expect(box.width > 480 && box.width <= 506.1 && box.height > 140 && box.height <= 156)
    }

    @Test(arguments: NopeSkinTexture.allCases)
    func eachTextureIsInTheApp(texture: NopeSkinTexture) throws {
        let image = try #require(UIImage(named: texture.rawValue, in: .module, compatibleWith: nil))
        #expect(image.size == texture.size)
    }

    /// Decoded once, a texture has the asset catalog's pixels, and the same picture comes back each time.
    @Test(arguments: NopeSkinTexture.allCases)
    func eachTextureIsKeptPixelForPixel(texture: NopeSkinTexture) throws {
        let catalog = try #require(UIImage(named: texture.rawValue, in: .module, compatibleWith: nil)?.cgImage)
        let decoded = try #require(SkinTextures.decoded(texture))
        #expect(try DrawnPixels(of: decoded) == DrawnPixels(of: catalog))
        #expect(CGFloat(decoded.width) / SkinTextures.scale == texture.size.width)
        #expect(SkinTextures.image(texture) == SkinTextures.image(texture))
    }
}
