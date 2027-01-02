import Foundation
import NopeCore

// Skins (issue #449): what the camera screen is made of. A theme is colors; a skin is materials.
// This file holds what a skin can describe and the rules that turn one and a theme into what is
// drawn. The skins themselves, with every number and metal, are in App/NopeUI/Configs/SkinConfig.swift;
// App/NopeUI/SkinDrawing.swift draws them. The camera screen knows only surfaces
// (``NopeSkinSurface``), never a skin by name, so another skin is another description.
//
// A skin can't move, resize or hide a control. Everything over the picture stays flat, and so does
// the whole screen in Night Mode and with Increase Contrast (``NopeSkin/drawn(_:isNightMode:increaseContrast:)``).

/// The name a skin is stored under. Never change one that has shipped.
struct NopeSkinIdentifier: RawRepresentable, Hashable, Sendable, Codable {
    /// The stored name.
    let rawValue: String

    /// Creates an identifier.
    ///
    /// - Parameter rawValue: The stored name.
    init(rawValue: String) {
        self.rawValue = rawValue
    }
}

/// A part of the camera screen that a skin gives a material. The picture is not one: it and
/// everything over it stay flat in every skin.
enum NopeSkinSurface: CaseIterable, Sendable {
    /// Everything outside the picture but the main controls: the band above it and the margins.
    case plate

    /// What the main controls lie on: the rows below the picture, or the column beside it.
    case grip
}

/// A value for a theme with light text and one for a theme with dark text: light and shade look
/// stronger on one than on the other.
struct NopeSkinPair<Value: Equatable & Sendable>: Equatable, Sendable {
    /// The value under light text.
    let lightText: Value

    /// The value under dark text.
    let darkText: Value

    /// Creates a pair.
    ///
    /// - Parameters:
    ///   - lightText: The value under light text.
    ///   - darkText: The value under dark text.
    init(lightText: Value, darkText: Value) {
        self.lightText = lightText
        self.darkText = darkText
    }

    /// The value for a theme.
    ///
    /// - Parameter isTextLight: Whether the theme's text is lighter than its background.
    /// - Returns: The value.
    func value(isTextLight: Bool) -> Value {
        isTextLight ? lightText : darkText
    }
}

/// Light or shade at one place of a band: an opacity of white above zero, of black below it.
struct NopeSkinShade: Equatable, Sendable {
    /// The place along the band, from 0 to 1.
    let place: Double

    /// How much: 0.1 is white at 10%, -0.1 black at 10%.
    let amount: Double

    /// Creates a shade.
    ///
    /// - Parameters:
    ///   - place: The place along the band, from 0 to 1.
    ///   - amount: The opacity of white, or below zero of black.
    init(_ place: Double, _ amount: Double) {
        self.place = place
        self.amount = amount
    }
}

/// A picture of light and shade drawn over a color (scripts/build-skin-textures.py).
enum NopeSkinTexture: String, CaseIterable, Sendable {
    /// Metal brushed in one direction.
    case brushed = "SkinBrushed"

    /// Pebbled leather.
    case leather = "SkinLeather"

    /// Metal brushed in circles, for a disc.
    case spun = "SkinSpun"
}

/// A texture as one surface or control has it.
struct NopeSkinGrain: Equatable, Sendable {
    /// The picture.
    let texture: NopeSkinTexture

    /// The width one repeat takes, in points.
    let width: Double

    /// How strongly it is drawn, as an opacity.
    let strength: NopeSkinPair<Double>

    /// Creates a grain.
    ///
    /// - Parameters:
    ///   - texture: The picture.
    ///   - width: The width one repeat takes, in points.
    ///   - strength: How strongly it is drawn, as an opacity.
    init(_ texture: NopeSkinTexture, width: Double, strength: NopeSkinPair<Double>) {
        self.texture = texture
        self.width = width
        self.strength = strength
    }
}

/// A button's metal, for the themes whose text has a certain lightness.
struct NopeSkinMetal: Equatable, Sendable {
    /// The highest relative luminance of a text color that gets this metal.
    let highestTextLuminance: Double

    /// The metal's color.
    let color: NopeRGB

    /// The shutter's ring, from its upper left to its lower right: three colors.
    let ring: [NopeRGB]

    /// Creates a metal.
    ///
    /// - Parameters:
    ///   - highestTextLuminance: The highest relative luminance of a text color that gets it.
    ///   - color: The metal's color.
    ///   - ring: The shutter's ring, from its upper left to its lower right: three colors.
    init(upTo highestTextLuminance: Double, color: NopeRGB, ring: [NopeRGB]) {
        self.highestTextLuminance = highestTextLuminance
        self.color = color
        self.ring = ring
    }
}

/// The recess a control is set into, but not one on top of its track (``NopeSkinShadow``): a gap around its face, shade on the upper lip and light
/// on the lower one. Lengths are in points, amounts as in ``NopeSkinShade``.
struct NopeSkinRecess: Equatable, Sendable {
    /// The gap's width.
    let gap: Double

    /// The gap's shade.
    let gapAmount: Double

    /// How far above the gap the upper lip's shade starts.
    let shadeOffset: Double

    /// How soft that shade is.
    let shadeBlur: Double

    /// The upper lip's shade.
    let shadeAmount: Double

    /// How wide the light on the lower lip is.
    let lightOffset: Double

    /// The lower lip's light.
    let lightAmount: Double

    /// Creates a recess.
    ///
    /// - Parameters:
    ///   - gap: The gap's width.
    ///   - gapAmount: The gap's shade.
    ///   - shadeOffset: How far above the gap the upper lip's shade starts.
    ///   - shadeBlur: How soft that shade is.
    ///   - shadeAmount: The upper lip's shade.
    ///   - lightOffset: How wide the light on the lower lip is.
    ///   - lightAmount: The lower lip's light.
    init(
        gap: Double, gapAmount: Double, shadeOffset: Double, shadeBlur: Double, shadeAmount: Double, lightOffset: Double,
        lightAmount: Double
    ) {
        self.gap = gap
        self.gapAmount = gapAmount
        self.shadeOffset = shadeOffset
        self.shadeBlur = shadeBlur
        self.shadeAmount = shadeAmount
        self.lightOffset = lightOffset
        self.lightAmount = lightAmount
    }
}

/// The soft shade under a face that lies on top of its track, such as the selected lens. Lengths are
/// in points, the amount as in ``NopeSkinShade``.
struct NopeSkinShadow: Equatable, Sendable {
    /// How far down the shade is moved. It is smaller than the face by half of that on every side, so it
    /// shows under the lower edge and hardly beside the face: a shade all around looks like a gap.
    let offset: Double

    /// How soft it is.
    let blur: Double

    /// The shade.
    let amount: Double

    /// Creates a shadow.
    ///
    /// - Parameters:
    ///   - offset: How far down the shade is moved.
    ///   - blur: How soft it is.
    ///   - amount: The shade.
    init(offset: Double, blur: Double, amount: Double) {
        self.offset = offset
        self.blur = blur
        self.amount = amount
    }
}

/// The well a group of options lies in, such as the lenses or the drive words, and the soft seam
/// where the grip meets the picture, which is a well as thin as a line.
struct NopeSkinWell: Equatable, Sendable {
    /// How far the well reaches outside the group, in points.
    let margin: Double

    /// The well's shade, as in ``NopeSkinShade``.
    let amount: Double

    /// The shade inside its upper lip.
    let innerShade: Double

    /// How far down that shade reaches, in points.
    let innerShadeOffset: Double

    /// How soft that shade is.
    let innerShadeBlur: Double

    /// The light on its lower lip.
    let lightAmount: Double

    /// How much of the theme's button fill covers the well, as an opacity.
    let fillShare: Double

    /// Creates a well.
    ///
    /// - Parameters:
    ///   - margin: How far the well reaches outside the group, in points.
    ///   - amount: The well's shade.
    ///   - innerShade: The shade inside its upper lip.
    ///   - innerShadeOffset: How far down that shade reaches, in points.
    ///   - innerShadeBlur: How soft that shade is.
    ///   - lightAmount: The light on its lower lip.
    ///   - fillShare: How much of the theme's button fill covers the well, as an opacity.
    init(
        margin: Double, amount: Double, innerShade: Double, innerShadeOffset: Double, innerShadeBlur: Double,
        lightAmount: Double, fillShare: Double
    ) {
        self.margin = margin
        self.amount = amount
        self.innerShade = innerShade
        self.innerShadeOffset = innerShadeOffset
        self.innerShadeBlur = innerShadeBlur
        self.lightAmount = lightAmount
        self.fillShare = fillShare
    }
}

/// The crisp edge where the plate meets the picture or the grip: a polished line and a dark gap,
/// each ``width`` wide.
struct NopeSkinEdge: Equatable, Sendable {
    /// The width of the line, and of the gap, in points.
    let width: Double

    /// The light along the line.
    let line: [NopeSkinShade]

    /// The gap's shade, as in ``NopeSkinShade``.
    let gapAmount: Double

    /// Creates an edge.
    ///
    /// - Parameters:
    ///   - width: The width of the line, and of the gap, in points.
    ///   - line: The light along the line.
    ///   - gapAmount: The gap's shade.
    init(width: Double, line: [NopeSkinShade], gapAmount: Double) {
        self.width = width
        self.line = line
        self.gapAmount = gapAmount
    }
}

/// The app's name cut into the plate, where a line has room for it.
struct NopeSkinMark: Equatable, Sendable {
    /// The cut's shade, as in ``NopeSkinShade``.
    let cutAmount: Double

    /// The light on the cut's lower lip.
    let lightAmount: Double

    /// How far below the cut that light lies, in points.
    let lightOffset: Double

    /// Creates a mark.
    ///
    /// - Parameters:
    ///   - cutAmount: The cut's shade.
    ///   - lightAmount: The light on the cut's lower lip.
    ///   - lightOffset: How far below the cut that light lies, in points.
    init(cutAmount: Double, lightAmount: Double, lightOffset: Double) {
        self.cutAmount = cutAmount
        self.lightAmount = lightAmount
        self.lightOffset = lightOffset
    }
}

/// Everything a skin that isn't flat is made of.
struct NopeSkinMaterials: Equatable, Sendable {
    /// The body's color with Standard, whose own background is black: an edge set into black
    /// doesn't show. Every other theme's body is its background.
    var standardBody: NopeRGB

    /// The plate's grain.
    var plate: NopeSkinGrain

    /// The grip's grain.
    var grip: NopeSkinGrain

    /// How far the plate's light and shade may move its color, as an opacity. The part toward the
    /// text color is limited by contrast (``NopeSkinPalette/plateTowardText``); what it gives up
    /// goes to the part away from it.
    var plateRange: Double

    /// The plate's light toward the text color, as shares of what contrast allows.
    var plateTowardText: [NopeSkinShade]

    /// The plate's shade away from the text color, as multiples of what is left of the range.
    var plateAwayFromText: [NopeSkinShade]

    /// The metals, by the text color's lightness, darkest text first. The last one's limit is 1.
    var metals: [NopeSkinMetal]

    /// The most that grain and light move a metal face under a label toward white or black, as an
    /// opacity. Labels are worked out at this worst point.
    var metalRange: NopeSkinPair<Double>

    /// A metal button's grain.
    var metalGrain: NopeSkinGrain

    /// The light across a selected button.
    var selectedLight: [NopeSkinShade]

    /// The share of ``metalGrain`` a button that isn't selected has.
    var idleGrainShare: Double

    /// The light across a button that isn't selected.
    var idleLight: [NopeSkinShade]

    /// The shutter disc's texture. Its strength is ``metalGrain``'s.
    var discTexture: NopeSkinTexture

    /// The light around the shutter's disc, once around.
    var discLight: [NopeSkinShade]

    /// Where the disc's light starts, in degrees clockwise from the top.
    var discLightStart: Double

    /// The even edge of a face, in points.
    var faceEdge: Double

    /// The opacity of a selected face's edge.
    var selectedEdgeOpacity: Double

    /// How much of a selected face's edge is the metal's own color; the rest is white, or black
    /// under dark text.
    var selectedEdgeMetal: NopeSkinPair<Double>

    /// How much of an unselected face's edge is the text color; the rest is the button's fill.
    var idleEdgeText: Double

    /// The recess around a control.
    var recess: NopeSkinPair<NopeSkinRecess>

    /// The shade under a face that lies on top of its track.
    var shadow: NopeSkinPair<NopeSkinShadow>

    /// The well of a group of options.
    var well: NopeSkinPair<NopeSkinWell>

    /// The plate's edge.
    var edge: NopeSkinPair<NopeSkinEdge>

    /// The app's name in the plate, or `nil` for a skin without it.
    var mark: NopeSkinPair<NopeSkinMark>?

    /// Creates materials.
    ///
    /// - Parameters:
    ///   - standardBody: The body's color with Standard, whose own background is black.
    ///   - plate: The plate's grain.
    ///   - grip: The grip's grain.
    ///   - plateRange: How far the plate's light and shade may move its color, as an opacity.
    ///   - plateTowardText: The plate's light toward the text color, as shares of what contrast allows.
    ///   - plateAwayFromText: The plate's shade away from the text color, as multiples of what is left of the range.
    ///   - metals: The metals, by the text color's lightness, darkest text first.
    ///   - metalRange: The most that grain and light move a metal face under a label toward white or black, as an opacity.
    ///   - metalGrain: A metal button's grain.
    ///   - selectedLight: The light across a selected button.
    ///   - idleGrainShare: The share of ``metalGrain`` a button that isn't selected has.
    ///   - idleLight: The light across a button that isn't selected.
    ///   - discTexture: The shutter disc's texture.
    ///   - discLight: The light around the shutter's disc, once around.
    ///   - discLightStart: Where the disc's light starts, in degrees clockwise from the top.
    ///   - faceEdge: The even edge of a face, in points.
    ///   - selectedEdgeOpacity: The opacity of a selected face's edge.
    ///   - selectedEdgeMetal: How much of a selected face's edge is the metal's own color.
    ///   - idleEdgeText: How much of an unselected face's edge is the text color.
    ///   - recess: The recess around a control.
    ///   - shadow: The shade under a face that lies on top of its track.
    ///   - well: The well of a group of options.
    ///   - edge: The plate's edge.
    ///   - mark: The app's name in the plate, or `nil` for a skin without it.
    init(
        standardBody: NopeRGB, plate: NopeSkinGrain, grip: NopeSkinGrain, plateRange: Double, plateTowardText: [NopeSkinShade],
        plateAwayFromText: [NopeSkinShade], metals: [NopeSkinMetal], metalRange: NopeSkinPair<Double>, metalGrain: NopeSkinGrain,
        selectedLight: [NopeSkinShade], idleGrainShare: Double, idleLight: [NopeSkinShade], discTexture: NopeSkinTexture,
        discLight: [NopeSkinShade], discLightStart: Double, faceEdge: Double, selectedEdgeOpacity: Double,
        selectedEdgeMetal: NopeSkinPair<Double>, idleEdgeText: Double, recess: NopeSkinPair<NopeSkinRecess>,
        shadow: NopeSkinPair<NopeSkinShadow>, well: NopeSkinPair<NopeSkinWell>, edge: NopeSkinPair<NopeSkinEdge>,
        mark: NopeSkinPair<NopeSkinMark>?
    ) {
        self.standardBody = standardBody
        self.plate = plate
        self.grip = grip
        self.plateRange = plateRange
        self.plateTowardText = plateTowardText
        self.plateAwayFromText = plateAwayFromText
        self.metals = metals
        self.metalRange = metalRange
        self.metalGrain = metalGrain
        self.selectedLight = selectedLight
        self.idleGrainShare = idleGrainShare
        self.idleLight = idleLight
        self.discTexture = discTexture
        self.discLight = discLight
        self.discLightStart = discLightStart
        self.faceEdge = faceEdge
        self.selectedEdgeOpacity = selectedEdgeOpacity
        self.selectedEdgeMetal = selectedEdgeMetal
        self.idleEdgeText = idleEdgeText
        self.recess = recess
        self.shadow = shadow
        self.well = well
        self.edge = edge
        self.mark = mark
    }
}

/// A finish of the camera screen: a name, and materials or none.
struct NopeSkin: Equatable, Sendable {
    /// The name it is stored under.
    let identifier: NopeSkinIdentifier

    /// What it is made of, or `nil` for the flat screen.
    let materials: NopeSkinMaterials?

    /// Creates a skin.
    ///
    /// - Parameters:
    ///   - identifier: The name it is stored under.
    ///   - materials: What it is made of, or `nil` for the flat screen.
    init(_ identifier: NopeSkinIdentifier, materials: NopeSkinMaterials?) {
        self.identifier = identifier
        self.materials = materials
    }

    /// The skin with a name, or the flat one for a name this version doesn't know, such as one a
    /// preset from a newer version holds.
    ///
    /// - Parameter identifier: The name.
    /// - Returns: The skin.
    static func named(_ identifier: NopeSkinIdentifier) -> NopeSkin {
        all.first { $0.identifier == identifier } ?? flat
    }

    /// The skin drawn now. Night Mode and Increase Contrast draw the flat screen and leave the
    /// choice as it is.
    ///
    /// - Parameters:
    ///   - identifier: The chosen skin's name.
    ///   - isNightMode: Whether Night Mode is on.
    ///   - increaseContrast: Whether Increase Contrast is on.
    /// - Returns: The skin.
    static func drawn(_ identifier: NopeSkinIdentifier, isNightMode: Bool, increaseContrast: Bool) -> NopeSkin {
        isNightMode || increaseContrast ? flat : named(identifier)
    }
}

/// A skin in a theme's colors: everything the drawing needs that depends on both. Worked out once
/// when either changes.
struct NopeSkinPalette: Equatable, Sendable {
    /// The contrast of text on the plate and of a label on metal, at the worst point of either.
    static let labelMinimum = 7.0

    /// The step in which a color is moved or a light is tried, as an opacity.
    static let step = 0.005

    /// The skin's materials.
    let materials: NopeSkinMaterials

    /// Whether the theme's text is lighter than its background.
    let isTextLight: Bool

    /// The color of the plate under its grain: the theme's background, moved away from the text
    /// color by the little it takes to keep text readable on the grain.
    let body: NopeRGB

    /// The color of the grip under its grain, worked out the same way. The grip's grain is the
    /// stronger one, so in the themes between light and dark this is moved a little further.
    let gripBody: NopeRGB

    /// The most the plate's light moves it toward the text color, as an opacity.
    let plateTowardText: Double

    /// The most the plate's shade moves it away from the text color, before the multiples of
    /// ``NopeSkinMaterials/plateAwayFromText``.
    let plateAwayFromText: Double

    /// The metal of selected buttons and the shutter's disc.
    let metal: NopeRGB

    /// The shutter's ring, from its upper left to its lower right.
    let ring: [NopeRGB]

    /// A label on metal: the theme's background, moved toward black or white until it is readable
    /// at the metal's worst point.
    let engraving: NopeRGB

    /// The edge of a metal face, drawn at ``NopeSkinMaterials/selectedEdgeOpacity``.
    let metalEdge: NopeRGB

    /// The face of a button that isn't selected: the theme's button fill, moved away from the text
    /// color by the little it takes to keep the label readable at the face's worst point.
    let idle: NopeRGB

    /// The edge of a button that isn't selected.
    let idleEdge: NopeRGB

    /// Works out a skin's colors in a theme. Custom colors are drawn as chosen: the text color is
    /// the metal and the background the engraving, neither moved nor checked.
    ///
    /// - Parameters:
    ///   - materials: The skin's materials.
    ///   - theme: The theme.
    init(_ materials: NopeSkinMaterials, theme: NopeTheme) {
        let palette = theme.palette
        let text = theme.foreground
        self.materials = materials
        let isTextLight = text.relativeLuminance > theme.background.relativeLuminance
        self.isTextLight = isTextLight
        let toward = isTextLight ? NopeRGB.white : NopeRGB.black
        let away = isTextLight ? NopeRGB.black : NopeRGB.white
        let isCustom = theme.identifier == .custom
        // The shares are whole steps, so they are exact.
        func isReadable(on color: NopeRGB, under grain: NopeSkinGrain) -> Bool {
            // The strongest line of the grain, and one step more: each layer is rounded to 8 bits.
            let ground = color.mixed(toward: toward, by: grain.strength.value(isTextLight: isTextLight) + Self.step)
            return text.contrast(with: ground) >= Self.labelMinimum
                && palette.labelSecondary.contrast(with: ground) >= NopeThemePalette.secondaryMinimum
        }
        let plain = theme.isStandard ? materials.standardBody : theme.background
        func ground(under grain: NopeSkinGrain) -> NopeRGB {
            isCustom ? plain : Self.moved(plain, toward: away) { isReadable(on: $0, under: grain) }
        }
        let body = ground(under: materials.plate)
        self.body = body
        gripBody = ground(under: materials.grip)

        let steps = Int((materials.plateRange / Self.step).rounded())
        var step = 0
        while step < steps, isReadable(on: body.mixed(toward: toward, by: Double(step + 1) * Self.step), under: materials.plate) {
            step += 1
        }
        plateTowardText = Double(step) * Self.step
        plateAwayFromText = Double(steps - step) * Self.step

        if isCustom {
            metal = text
            ring = [text.mixed(toward: NopeRGB.white, by: 0.6), text.mixed(toward: NopeRGB.black, by: 0.35), text]
            engraving = theme.background
        } else {
            let luminance = text.relativeLuminance
            let chosen = materials.metals[materials.metals.prefix { $0.highestTextLuminance < luminance }.count]
            metal = chosen.color
            ring = chosen.ring
            engraving = Self.engraving(theme.background, on: chosen.color, range: materials.metalRange.value(isTextLight: isTextLight))
        }
        metalEdge = metal.mixed(toward: toward, by: 1 - materials.selectedEdgeMetal.value(isTextLight: isTextLight))
        let idleGrain = materials.metalGrain.strength.value(isTextLight: isTextLight) * materials.idleGrainShare + Self.step
        let idleLight = materials.idleLight.map { isTextLight ? $0.amount : -$0.amount }.reduce(0, max)
        idle = isCustom
            ? palette.controlFill
            : Self.moved(palette.controlFill, toward: away) {
                text.contrast(with: $0.mixed(toward: toward, by: idleLight).mixed(toward: toward, by: idleGrain)) >= Self.labelMinimum
            }
        idleEdge = idle.mixed(toward: text, by: materials.idleEdgeText)
    }

    /// A color moved toward another by the least that makes it pass, in steps of ``step``.
    ///
    /// - Parameters:
    ///   - color: The color.
    ///   - end: The color to move toward, which is the answer when nothing before it passes.
    ///   - passes: Whether a color passes.
    /// - Returns: The moved color.
    static func moved(_ color: NopeRGB, toward end: NopeRGB, until passes: (NopeRGB) -> Bool) -> NopeRGB {
        var share = 0
        while share < Int(1 / step), !passes(color.mixed(toward: end, by: Double(share) * step)) { share += 1 }
        return color.mixed(toward: end, by: Double(share) * step)
    }

    /// A label on a metal: a color moved toward black, or toward white when it is lighter than the
    /// metal, until it has ``labelMinimum`` at the metal's worst point.
    ///
    /// - Parameters:
    ///   - color: The theme's background.
    ///   - metal: The metal.
    ///   - range: How far grain and light move the metal, as an opacity.
    /// - Returns: The label's color.
    static func engraving(_ color: NopeRGB, on metal: NopeRGB, range: Double) -> NopeRGB {
        let end = color.relativeLuminance < metal.relativeLuminance ? NopeRGB.black : NopeRGB.white
        let worst = metal.mixed(toward: end, by: range)
        return moved(color, toward: end) { $0.contrast(with: worst) >= labelMinimum }
    }

    /// The plate's light and shade along its band, each as an amount of white or black
    /// (``NopeSkinShade``): first the part toward the text color, then the part away from it.
    var plateLight: [[NopeSkinShade]] {
        let sign = isTextLight ? 1.0 : -1.0
        return [
            materials.plateTowardText.map { NopeSkinShade($0.place, sign * plateTowardText * $0.amount) },
            materials.plateAwayFromText.map { NopeSkinShade($0.place, -sign * plateAwayFromText * $0.amount) },
        ]
    }

    /// A grain's strength in this theme.
    ///
    /// - Parameter grain: The grain.
    /// - Returns: The opacity.
    func strength(of grain: NopeSkinGrain) -> Double {
        grain.strength.value(isTextLight: isTextLight)
    }

    /// What a control is set into in this theme.
    var recess: NopeSkinRecess { materials.recess.value(isTextLight: isTextLight) }

    /// The shade under a face that lies on top of its track in this theme.
    var shadow: NopeSkinShadow { materials.shadow.value(isTextLight: isTextLight) }

    /// The well of a group of options in this theme.
    var well: NopeSkinWell { materials.well.value(isTextLight: isTextLight) }

    /// The plate's edge in this theme.
    var edge: NopeSkinEdge { materials.edge.value(isTextLight: isTextLight) }

    /// The app's name in the plate in this theme, or `nil` for a skin without it.
    var mark: NopeSkinMark? { materials.mark?.value(isTextLight: isTextLight) }

    /// The ground of the words in a well, such as an unselected lens, without the grip's grain.
    var wellGround: NopeRGB {
        let end = well.amount < 0 ? NopeRGB.black : NopeRGB.white
        return gripBody.mixed(toward: end, by: abs(well.amount)).mixed(toward: idle, by: well.fillShare)
    }
}

/// Lengths on a screen's pixels, so that hairlines stay sharp.
enum NopeSkinPixels {
    /// A length rounded to whole pixels, at least one.
    ///
    /// - Parameters:
    ///   - length: The length, in points.
    ///   - scale: The pixels in a point.
    /// - Returns: The length, in points.
    static func length(_ length: Double, scale: Double) -> Double {
        max((length * scale).rounded(), 1) / scale
    }

    /// A place rounded to the nearest pixel's edge.
    ///
    /// - Parameters:
    ///   - place: The place, in points.
    ///   - scale: The pixels in a point.
    /// - Returns: The place, in points.
    static func place(_ place: Double, scale: Double) -> Double {
        (place * scale).rounded() / scale
    }
}
