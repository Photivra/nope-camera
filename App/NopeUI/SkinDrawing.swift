import NopeCore
import SwiftUI

// Draws a skin of the camera screen (issue #449): the body behind everything, the faces of buttons,
// the wells of groups, the shutter's ring and disc, and the app's name etched into the plate. What a
// skin looks like is in Configs/SkinConfig.swift, its colors in Logic/NopeSkin.swift, and where its
// surfaces lie in Logic/NopeSkinLayout.swift. Everything here is a background: it takes no touches,
// has no size of its own and has nothing for assistive technologies to read.
//
// Nothing here is marked `accessibilityHidden(_:)`. A canvas or a shape is no element by itself; that
// mark is what leaves one with no description at its place, which the accessibility audit reports
// (measured on the iOS 27.2 Simulator, also with the mark on the canvas or the shapes themselves).

// MARK: - Which skin is drawn, and where

extension EnvironmentValues {
    /// The skin the camera screen has now, or `nil` while it is flat. Nothing is drawn with it until
    /// ``SwiftUICore/View/drawsSkin(_:)`` says that a part of the screen lies on the body.
    @Entry var cameraSkin: NopeSkinPalette?

    /// The skin the controls here are drawn with, or `nil` where they are flat.
    @Entry var controlSkin: NopeSkinPalette?

    /// Whether a skin shows the app's name (Show Logo).
    @Entry var showsSkinMark = false
}

/// Reads the skin a control is drawn with: the one of the part of the screen it is in, but none on a
/// material or on the picture, where every control stays flat.
@propertyWrapper
struct ControlSkin: DynamicProperty {
    /// The skin of this part of the screen.
    @Environment(\.controlSkin) private var skin

    /// What the control is drawn on.
    @Environment(\.nopeSurface) private var surface

    /// Whether the control lies on the picture itself.
    @Environment(\.controlsLieOnPicture) private var liesOnPicture

    /// Creates the property. It holds no state of its own.
    init() {}

    /// The skin, or `nil` for the flat look.
    var wrappedValue: NopeSkinPalette? {
        surface == .page && !liesOnPicture ? skin : nil
    }
}

/// The skin's colors in the theme drawn last, kept so that they aren't worked out again each time the
/// camera screen is drawn.
@MainActor
enum NopeSkinState {
    /// What the kept colors were worked out for.
    private static var key: (skin: NopeSkinIdentifier, theme: NopeTheme)?

    /// The kept colors.
    private static var palette: NopeSkinPalette?

    /// The colors of the skin drawn now.
    ///
    /// - Parameters:
    ///   - identifier: The chosen skin.
    ///   - theme: The theme drawn.
    ///   - isNightMode: Whether Night Mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The colors, or `nil` for the flat screen.
    static func palette(
        of identifier: NopeSkinIdentifier, theme: NopeTheme, isNightMode: Bool, increaseContrast: Bool
    ) -> NopeSkinPalette? {
        let skin = NopeSkin.drawn(identifier, isNightMode: isNightMode, increaseContrast: increaseContrast)
        guard let materials = skin.materials else { return nil }
        if let key, key.skin == skin.identifier, key.theme == theme { return palette }
        let drawn = NopeSkinPalette(materials, theme: theme)
        key = (skin.identifier, theme)
        palette = drawn
        return drawn
    }
}

extension View {
    /// Draws the controls in this part of the camera screen with the skin, because it lies on the
    /// camera's body and not on the picture.
    ///
    /// - Parameter isOn: Whether it does.
    func drawsSkin(_ isOn: Bool = true) -> some View {
        modifier(DrawsSkin(isOn: isOn))
    }
}

/// Sets the skin for the controls of a part of the camera screen (``SwiftUICore/View/drawsSkin(_:)``).
struct DrawsSkin: ViewModifier {
    /// Whether the part lies on the body.
    let isOn: Bool

    /// The camera screen's skin.
    @Environment(\.cameraSkin) private var skin

    /// Creates the modifier.
    ///
    /// - Parameter isOn: Whether the part lies on the body.
    init(isOn: Bool) {
        self.isOn = isOn
    }

    /// The part, with the skin for its controls.
    ///
    /// - Parameter content: The part.
    func body(content: Content) -> some View {
        content.environment(\.controlSkin, isOn ? skin : nil)
    }
}

/// Where the main controls are, as the camera's layout reports it to the body behind it with the
/// picture's frame (``ViewfinderAnchors/controls``).
enum SkinControlsPlace {
    /// In rows under the picture.
    case below

    /// In a column beside the picture, which touches the picture or keeps a margin from it.
    case beside(touchesPicture: Bool)

    /// In a row pinned at the foot of the screen, with its frame.
    case pinned(Anchor<CGRect>)

    /// The place for working out the surfaces.
    ///
    /// - Parameter proxy: The body's space.
    /// - Returns: The place in that space.
    func resolved(in proxy: GeometryProxy) -> NopeSkinControls {
        switch self {
        case .below: .below
        case .beside(let touchesPicture): .beside(margin: touchesPicture ? 0 : NopeSkinLayout.columnMargin)
        case .pinned(let row): .pinned(top: proxy[row].minY)
        }
    }
}

// MARK: - Drawing

extension GraphicsContext {
    /// White above zero and black below it, at that opacity (``NopeSkinShade``).
    ///
    /// - Parameter amount: The amount.
    /// - Returns: The color.
    static func tone(_ amount: Double) -> Color {
        NopeColor.swatch(amount < 0 ? NopeRGB.black : NopeRGB.white).opacity(min(abs(amount), 1))
    }

    /// The stops of a light.
    ///
    /// - Parameter shades: The light, place by place.
    /// - Returns: Its gradient.
    static func gradient(_ shades: [NopeSkinShade]) -> Gradient {
        Gradient(stops: shades.map { Gradient.Stop(color: tone($0.amount), location: $0.place) })
    }

    /// The direction a light runs across a face or the plate, in degrees clockwise from up.
    static var lightDirection: Double { 100 }

    /// Draws a light across a box.
    ///
    /// - Parameters:
    ///   - shades: The light, place by place.
    ///   - path: What it is drawn in.
    ///   - box: The box it runs across.
    func drawLight(_ shades: [NopeSkinShade], in path: Path, across box: CGRect) {
        let ends = NopeSkinLayout.lightEnds(across: box, degrees: Self.lightDirection)
        fill(path, with: .linearGradient(Self.gradient(shades), startPoint: ends.start, endPoint: ends.end))
    }

    /// Draws a texture.
    ///
    /// - Parameters:
    ///   - grain: The texture and its size.
    ///   - image: The texture's picture (``SkinTextures/image(_:)``).
    ///   - strength: How strongly, as an opacity.
    ///   - path: What it is drawn in.
    ///   - origin: Where its first repeat starts.
    func drawGrain(_ grain: NopeSkinGrain, image: Image, strength: Double, in path: Path, from origin: CGPoint) {
        var context = self
        context.opacity = strength
        context.fill(path, with: .tiledImage(image, origin: origin, scale: grain.width / grain.texture.size.width))
    }

    /// Draws a shade inside the upper lip of a hollow.
    ///
    /// - Parameters:
    ///   - path: The hollow.
    ///   - amount: The shade.
    ///   - offset: How far down it reaches, in points.
    ///   - blur: How soft it is, as in CSS: twice the spread of the blur.
    func drawInnerShade(in path: Path, amount: Double, offset: Double, blur: Double) {
        let box = path.boundingRect
        var outside = Path(box.insetBy(dx: -box.width, dy: -box.height))
        outside.addPath(path.offsetBy(dx: 0, dy: offset))
        var context = self
        context.clip(to: path)
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: blur / 2))
            layer.fill(outside, with: .color(Self.tone(amount)), style: FillStyle(eoFill: true))
        }
    }

    /// Draws what a face is set into: shade on the upper lip, light on the lower one, and the gap.
    ///
    /// - Parameters:
    ///   - recess: The recess.
    ///   - gap: The gap's outline.
    func drawRecess(_ recess: NopeSkinRecess, gap: Path) {
        drawLayer { layer in
            layer.addFilter(.blur(radius: recess.shadeBlur / 2))
            layer.fill(gap.offsetBy(dx: 0, dy: -recess.shadeOffset), with: .color(Self.tone(recess.shadeAmount)))
        }
        fill(gap.offsetBy(dx: 0, dy: recess.lightOffset), with: .color(Self.tone(recess.lightAmount)))
        fill(gap, with: .color(Self.tone(recess.gapAmount)))
    }

    /// Draws the shade under a face that lies on top of its track.
    ///
    /// - Parameters:
    ///   - shadow: The shade.
    ///   - shape: The face's shape.
    ///   - box: The face's box.
    func drawShadow(_ shadow: NopeSkinShadow, under shape: some InsettableShape, in box: CGRect) {
        let shade = shape.inset(by: shadow.offset / 2).path(in: box).offsetBy(dx: 0, dy: shadow.offset)
        drawLayer { layer in
            layer.addFilter(.blur(radius: shadow.blur / 2))
            layer.fill(shade, with: .color(Self.tone(shadow.amount)))
        }
    }

    /// Draws a well.
    ///
    /// - Parameters:
    ///   - well: The well.
    ///   - path: Its outline.
    ///   - line: The width of the light on its lower lip, in points.
    func drawWell(_ well: NopeSkinWell, in path: Path, line: Double) {
        var lip = self
        // Only under the well, as its own ground is see-through.
        lip.clip(to: path, options: .inverse)
        lip.fill(path.offsetBy(dx: 0, dy: line), with: .color(Self.tone(well.lightAmount)))
        fill(path, with: .color(Self.tone(well.amount)))
        drawInnerShade(in: path, amount: well.innerShade, offset: well.innerShadeOffset, blur: well.innerShadeBlur)
    }
}

extension NopeSkinTexture {
    /// The picture's size in the asset catalog, in points (scripts/build-skin-textures.py).
    var size: CGSize {
        switch self {
        case .brushed: CGSize(width: 512, height: 128)
        case .leather: CGSize(width: 256, height: 256)
        case .spun: CGSize(width: 80, height: 80)
        }
    }
}

/// The textures' pictures, each decoded once and kept while the app runs.
///
/// A picture looked up in the asset catalog at each draw was decoded again at every turn and mode
/// change, and twice as Settings opened: 5 to 13 ms of the main thread (iOS 27.2 Simulator). Kept,
/// the three take 4.9 MB; with the look off none is loaded.
@MainActor
enum SkinTextures {
    /// The pixels in a point of the pictures in the asset catalog.
    static let scale: CGFloat = 3

    /// The pictures decoded so far.
    private static var kept: [NopeSkinTexture: Image] = [:]

    /// A texture's picture.
    ///
    /// - Parameter texture: The texture.
    /// - Returns: The kept picture, or the asset catalog's should it not be decoded.
    static func image(_ texture: NopeSkinTexture) -> Image {
        if let image = kept[texture] { return image }
        let image = decoded(texture).map { Image(decorative: $0, scale: scale) } ?? Image(texture.rawValue, bundle: .module)
        kept[texture] = image
        return image
    }

    /// Decodes a texture, pixel for pixel, into a bitmap in memory, in the order of bytes that the
    /// graphics system uses itself.
    ///
    /// - Parameter texture: The texture.
    /// - Returns: The bitmap, or `nil` when it can't be made.
    static func decoded(_ texture: NopeSkinTexture) -> CGImage? {
        let renderer = ImageRenderer(content: Image(texture.rawValue, bundle: .module))
        renderer.scale = scale
        guard let drawn = renderer.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: drawn.width, height: drawn.height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        context.draw(drawn, in: CGRect(x: 0, y: 0, width: drawn.width, height: drawn.height))
        return context.makeImage()
    }
}

/// How far a drawing reaches past the control it is behind, in points: more than any recess or well.
private let reach: CGFloat = 4

/// The metal face of a button: set flush into the body, or on top of the track it lies in.
struct SkinFace<S: InsettableShape>: View {
    /// The skin's colors.
    let palette: NopeSkinPalette

    /// The button's shape.
    let shape: S

    /// Whether the button is selected: in the metal's color, else in the theme's button fill.
    let isSelected: Bool

    /// Whether the button lies on top of a track: it meets the track with no gap around it.
    let isOnTrack: Bool

    /// Creates a face.
    ///
    /// - Parameters:
    ///   - palette: The skin's colors.
    ///   - shape: The button's shape.
    ///   - isSelected: Whether the button is selected.
    ///   - isOnTrack: Whether the button lies on top of a track. Defaults to `false`: it is set into the body.
    init(palette: NopeSkinPalette, shape: S, isSelected: Bool, isOnTrack: Bool = false) {
        self.palette = palette
        self.shape = shape
        self.isSelected = isSelected
        self.isOnTrack = isOnTrack
    }

    /// The face with its recess or its shadow, past the button's own frame.
    var body: some View {
        let (palette, shape, isSelected, isOnTrack) = (palette, shape, isSelected, isOnTrack)
        let grain = SkinTextures.image(palette.materials.metalGrain.texture)
        Canvas { context, size in
            let box = CGRect(origin: .zero, size: size).insetBy(dx: reach, dy: reach)
            let scale = context.environment.displayScale
            let materials = palette.materials
            let face = shape.path(in: box)
            if isOnTrack {
                context.drawShadow(palette.shadow, under: shape, in: box)
            } else {
                let gap = NopeSkinPixels.length(palette.recess.gap, scale: scale)
                context.drawRecess(palette.recess, gap: shape.inset(by: -gap).path(in: box))
            }
            context.fill(face, with: .color(NopeColor.swatch(isSelected ? palette.metal : palette.idle)))
            context.drawLight(isSelected ? materials.selectedLight : materials.idleLight, in: face, across: box)
            context.drawGrain(
                materials.metalGrain, image: grain,
                strength: palette.strength(of: materials.metalGrain) * (isSelected ? 1 : materials.idleGrainShare), in: face,
                from: box.origin)
            let edge = NopeSkinPixels.length(materials.faceEdge, scale: scale)
            context.stroke(
                shape.inset(by: edge / 2).path(in: box),
                with: .color(
                    isSelected
                        ? NopeColor.swatch(palette.metalEdge).opacity(materials.selectedEdgeOpacity)
                        : NopeColor.swatch(palette.idleEdge)),
                lineWidth: edge)
        }
        .padding(-reach)
        .allowsHitTesting(false)
    }
}

/// The well a group of options lies in, such as the lenses.
struct SkinWell<S: InsettableShape>: View {
    /// The skin's colors.
    let palette: NopeSkinPalette

    /// The group's shape.
    let shape: S

    /// Creates a well.
    ///
    /// - Parameters:
    ///   - palette: The skin's colors.
    ///   - shape: The group's shape.
    init(palette: NopeSkinPalette, shape: S) {
        self.palette = palette
        self.shape = shape
    }

    /// The well with the theme's button fill thinly over it.
    var body: some View {
        let (palette, shape) = (palette, shape)
        Canvas { context, size in
            let box = CGRect(origin: .zero, size: size).insetBy(dx: reach, dy: reach)
            let scale = context.environment.displayScale
            let margin = NopeSkinPixels.length(palette.well.margin, scale: scale)
            let line = NopeSkinPixels.length(palette.edge.width, scale: scale)
            context.drawWell(palette.well, in: shape.inset(by: -margin).path(in: box), line: line)
            context.fill(shape.path(in: box), with: .color(NopeColor.swatch(palette.idle).opacity(palette.well.fillShare)))
        }
        .padding(-reach)
        .allowsHitTesting(false)
    }
}

/// The shutter's metal ring, set into the body, with the space inside it.
struct SkinShutterRing: View {
    /// The skin's colors.
    let palette: NopeSkinPalette

    /// The direction the ring's light runs, in degrees clockwise from up.
    private static let direction = 165.0

    /// Creates a ring.
    ///
    /// - Parameter palette: The skin's colors.
    init(palette: NopeSkinPalette) {
        self.palette = palette
    }

    /// The ring.
    var body: some View {
        let palette = palette
        Canvas { context, size in
            let box = CGRect(origin: .zero, size: size).insetBy(dx: reach, dy: reach)
            let gap = NopeSkinPixels.length(palette.recess.gap, scale: context.environment.displayScale)
            context.drawRecess(palette.recess, gap: Circle().inset(by: -gap).path(in: box))
            let ends = NopeSkinLayout.lightEnds(across: box, degrees: Self.direction)
            let colors = palette.ring.map { NopeColor.swatch($0) }
            let stops = [
                Gradient.Stop(color: colors[0], location: 0), Gradient.Stop(color: colors[0], location: 0.38),
                Gradient.Stop(color: colors[1], location: 0.62), Gradient.Stop(color: colors[2], location: 1),
            ]
            context.fill(
                Circle().path(in: box),
                with: .linearGradient(Gradient(stops: stops), startPoint: ends.start, endPoint: ends.end))
            let inside = Circle().inset(by: NopeSize.shutterRing).path(in: box)
            context.fill(inside, with: .color(NopeColor.swatch(palette.gripBody)))
            // Half again as deep as a well: the ring stands higher.
            let well = palette.well
            context.drawInnerShade(
                in: inside, amount: well.innerShade, offset: well.innerShadeOffset * 1.5, blur: well.innerShadeBlur * 1.5)
        }
        .padding(-reach)
        .allowsHitTesting(false)
    }
}

/// The shutter's disc, brushed in circles.
struct SkinShutterDisc: View {
    /// The skin's colors.
    let palette: NopeSkinPalette

    /// Creates a disc.
    ///
    /// - Parameter palette: The skin's colors.
    init(palette: NopeSkinPalette) {
        self.palette = palette
    }

    /// The disc in its recess.
    var body: some View {
        let palette = palette
        let grain = SkinTextures.image(palette.materials.discTexture)
        Canvas { context, size in
            let box = CGRect(origin: .zero, size: size).insetBy(dx: reach, dy: reach)
            let scale = context.environment.displayScale
            let materials = palette.materials
            let gap = NopeSkinPixels.length(palette.recess.gap, scale: scale)
            context.drawRecess(palette.recess, gap: Circle().inset(by: -gap).path(in: box))
            let face = Circle().path(in: box)
            context.fill(face, with: .color(NopeColor.swatch(palette.metal)))
            context.fill(
                face,
                with: .conicGradient(
                    GraphicsContext.gradient(materials.discLight), center: CGPoint(x: box.midX, y: box.midY),
                    // From the top, where SwiftUI counts from the right.
                    angle: .degrees(materials.discLightStart - 90)))
            context.drawGrain(
                NopeSkinGrain(materials.discTexture, width: box.width, strength: materials.metalGrain.strength),
                image: grain,
                strength: palette.strength(of: materials.metalGrain), in: face, from: box.origin)
            let edge = NopeSkinPixels.length(materials.faceEdge, scale: scale)
            context.stroke(
                Circle().inset(by: edge / 2).path(in: box),
                with: .color(NopeColor.swatch(palette.metalEdge).opacity(materials.selectedEdgeOpacity)), lineWidth: edge)
        }
        .padding(-reach)
        .allowsHitTesting(false)
    }
}

/// The camera's body behind the whole screen: the plate, the grip and their edges around the picture.
struct SkinBody: View {
    /// The skin's colors.
    let palette: NopeSkinPalette

    /// The picture's frame, what it is seen through and where the main controls are.
    let picture: ViewfinderAnchors

    /// Whether the interface runs from right to left, where a column of controls is at the left.
    @Environment(\.layoutDirection) private var layoutDirection

    /// Creates the body.
    ///
    /// - Parameters:
    ///   - palette: The skin's colors.
    ///   - picture: The picture's frame, what it is seen through and where the main controls are.
    init(palette: NopeSkinPalette, picture: ViewfinderAnchors) {
        self.palette = palette
        self.picture = picture
    }

    /// The body, once there is a picture.
    var body: some View {
        GeometryReader { proxy in
            if let anchor = picture.frame {
                let frame = proxy[anchor]
                let layout = NopeSkinLayout(
                    size: proxy.size, frame: frame,
                    visible: ViewfinderAnchors.visibleFrame(of: frame, in: picture.clip.map { proxy[$0] }),
                    controls: (picture.controls ?? .below).resolved(in: proxy), isRightToLeft: layoutDirection == .rightToLeft)
                SkinBodyCanvas(palette: palette, layout: layout)
                    .equatable()
                    // Worked out from the left edge, as the picture's frame is.
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Draws the body's surfaces. Equatable, so it is drawn again only when one of them moves or the
/// colors change.
struct SkinBodyCanvas: View, Equatable {
    /// The skin's colors.
    let palette: NopeSkinPalette

    /// Where the surfaces lie.
    let layout: NopeSkinLayout

    /// Creates the canvas.
    ///
    /// - Parameters:
    ///   - palette: The skin's colors.
    ///   - layout: Where the surfaces lie.
    init(palette: NopeSkinPalette, layout: NopeSkinLayout) {
        self.palette = palette
        self.layout = layout
    }

    /// The plate, the grip over it and the lines where they meet.
    var body: some View {
        let (palette, layout) = (palette, layout)
        let plateGrain = SkinTextures.image(palette.materials.plate.texture)
        let gripGrain = SkinTextures.image(palette.materials.grip.texture)
        Canvas { context, size in
            let scale = context.environment.displayScale
            let materials = palette.materials
            let whole = Path(CGRect(origin: .zero, size: size))
            context.fill(whole, with: .color(NopeColor.swatch(palette.body)))
            let plate = Path(layout.plate)
            context.drawGrain(
                materials.plate, image: plateGrain, strength: palette.strength(of: materials.plate), in: plate, from: .zero)
            for light in palette.plateLight { context.drawLight(light, in: plate, across: layout.plate) }
            let grip = Path(layout.grip)
            context.fill(grip, with: .color(NopeColor.swatch(palette.gripBody)))
            context.drawGrain(
                materials.grip, image: gripGrain, strength: palette.strength(of: materials.grip), in: grip,
                from: layout.grip.origin)
            for join in layout.joins { Self.draw(join, palette: palette, scale: scale, in: context) }
        }
    }

    /// Draws a line where two surfaces meet.
    ///
    /// - Parameters:
    ///   - join: The line.
    ///   - palette: The skin's colors.
    ///   - scale: The pixels in a point.
    ///   - context: What it is drawn in.
    private static func draw(_ join: NopeSkinLayout.Join, palette: NopeSkinPalette, scale: Double, in context: GraphicsContext) {
        let width = NopeSkinPixels.length(palette.edge.width, scale: scale)
        let place = NopeSkinPixels.place(join.isVertical ? join.start.x : join.start.y, scale: scale)
        /// A strip along the line.
        func strip(from offset: Double, width: Double) -> CGRect {
            join.isVertical
                ? CGRect(x: place + offset, y: join.start.y, width: width, height: join.length)
                : CGRect(x: join.start.x, y: place + offset, width: join.length, height: width)
        }
        switch join.kind {
        case .seam:
            // A well as thin as a line.
            context.drawWell(palette.well, in: Path(strip(from: -width, width: 2 * width)), line: width)
        case .plateEdge(let gapIsLast):
            // On the plate: the polished line first, then the gap at what the plate ends at.
            let line = strip(from: gapIsLast ? -2 * width : width, width: width)
            let gap = strip(from: gapIsLast ? -width : 0, width: width)
            context.fill(
                Path(line),
                with: .linearGradient(
                    GraphicsContext.gradient(palette.edge.line), startPoint: line.origin,
                    endPoint: join.isVertical ? CGPoint(x: line.minX, y: line.maxY) : CGPoint(x: line.maxX, y: line.minY)))
            context.fill(Path(gap), with: .color(GraphicsContext.tone(palette.edge.gapAmount)))
        }
    }
}

// MARK: - The mark

/// The app's wordmark as a shape (``WordmarkOutline``), as large as fits its frame.
struct WordmarkShape: Shape {
    /// The name reads the same way in every language: a shape is mirrored from right to left otherwise
    /// (SwiftUI, `Shape.layoutDirectionBehavior`).
    let layoutDirectionBehavior = LayoutDirectionBehavior.fixed

    /// Creates the shape.
    init() {}

    /// The outline in a frame.
    ///
    /// - Parameter rect: The frame.
    /// - Returns: The letters and the period.
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / WordmarkOutline.box.width, rect.height / WordmarkOutline.box.height)
        var path = Path()
        for step in WordmarkOutline.steps {
            switch step {
            case .move(let point): path.move(to: point)
            case .line(let point): path.addLine(to: point)
            case .curve(let point, let control): path.addQuadCurve(to: point, control: control)
            case .close: path.closeSubpath()
            }
        }
        return path.applying(CGAffineTransform(scaleX: scale, y: scale))
    }
}

/// The app's name etched into the plate, in the free space at the end of a row: nothing where the
/// skin has no mark, the person turned Show Logo off, or the row has no room for it. It takes the
/// row's free width, so nothing beside it moves or shrinks.
struct SkinMarkSlot: View {
    /// The mark's width, in points.
    let width: CGFloat

    /// The space kept before the mark, in points: the row's text never comes nearer.
    private static let leastGap = NopeSpace.l

    /// The skin of this part of the screen.
    @ControlSkin private var skin

    /// Whether Show Logo is on.
    @Environment(\.showsSkinMark) private var isShown

    /// Creates the slot.
    ///
    /// - Parameter width: The mark's width, in points.
    init(width: CGFloat) {
        self.width = width
    }

    /// Whether the mark fits in the free space of a row.
    ///
    /// - Parameter space: The free space, in points.
    /// - Returns: Whether it is drawn.
    func fits(_ space: CGFloat) -> Bool {
        space >= width + Self.leastGap
    }

    /// The free space, with the mark at its end.
    var body: some View {
        let height = width / WordmarkOutline.aspectRatio
        GeometryReader { proxy in
            if isShown, let skin, let mark = skin.mark, fits(proxy.size.width) {
                ZStack {
                    WordmarkShape().fill(GraphicsContext.tone(mark.lightAmount)).offset(y: mark.lightOffset)
                    WordmarkShape().fill(GraphicsContext.tone(mark.cutAmount))
                }
                .frame(width: width, height: height)
                .frame(width: proxy.size.width, alignment: .trailing)
            }
        }
        .frame(height: height)
        .allowsHitTesting(false)
    }
}
