import NopeCore

// The skins of the camera screen (issue #449): every material, length, strength and metal color.
// App/NopeUI/Logic/NopeSkin.swift says what each value means and works out the colors in a theme.
// To add a skin, describe it here and list it in `all`. The tests run over every skin and theme.
//
// Unlike the rest of this folder, this file configures the interface itself, not the package, so
// only the NopeUI framework compiles it (README.md, "How the targets read it").

extension NopeSkinIdentifier {
    /// The flat screen.
    static let flat = NopeSkinIdentifier(rawValue: "none")

    /// Camera Body Look.
    static let cameraBody = NopeSkinIdentifier(rawValue: "cameraBody")
}

extension NopeSkin {
    /// Every skin, the flat one first.
    static let all = [flat, cameraBody]

    /// The flat screen: no materials.
    static let flat = NopeSkin(.flat, materials: nil)

    /// Camera Body Look: brushed metal around the picture, pebbled leather under the main controls,
    /// and metal buttons set flush into it.
    static let cameraBody = NopeSkin(
        .cameraBody,
        materials: NopeSkinMaterials(
            standardBody: NopeRGB(hex: 0x0B0B0B),
            plate: NopeSkinGrain(.brushed, width: 512, strength: NopeSkinPair(lightText: 0.046, darkText: 0.062)),
            grip: NopeSkinGrain(.leather, width: 256, strength: NopeSkinPair(lightText: 0.078, darkText: 0.078)),
            plateRange: 0.07,
            plateTowardText: [
                NopeSkinShade(0.14, 0), NopeSkinShade(0.36, 1), NopeSkinShade(0.6, 0), NopeSkinShade(0.78, 0),
                NopeSkinShade(0.9, 0.45), NopeSkinShade(0.99, 0),
            ],
            plateAwayFromText: [
                NopeSkinShade(0.1, 1.6), NopeSkinShade(0.36, 0), NopeSkinShade(0.64, 1.6), NopeSkinShade(0.9, 0.96),
                NopeSkinShade(1, 1.6),
            ],
            metals: [
                // Dark steel, for black text and for nearly black text.
                NopeSkinMetal(
                    upTo: 0, color: NopeRGB(hex: 0x29292B),
                    ring: [NopeRGB(hex: 0x8F9298), NopeRGB(hex: 0x08080A), NopeRGB(hex: 0x55575C)]),
                NopeSkinMetal(
                    upTo: 0.05, color: NopeRGB(hex: 0x333336),
                    ring: [NopeRGB(hex: 0x8F9298), NopeRGB(hex: 0x08080A), NopeRGB(hex: 0x55575C)]),
                // Brass, for yellow text.
                NopeSkinMetal(
                    upTo: 0.8, color: NopeRGB(hex: 0xEDC233),
                    ring: [NopeRGB(hex: 0xFFE88A), NopeRGB(hex: 0xA07E10), NopeRGB(hex: 0xD9B53A)]),
                // Steel, for white text.
                NopeSkinMetal(
                    upTo: 1, color: NopeRGB(hex: 0xD6D9DD),
                    ring: [NopeRGB(hex: 0xF4F6F8), NopeRGB(hex: 0x9AA0A9), NopeRGB(hex: 0xC9CED6)]),
            ],
            metalRange: NopeSkinPair(lightText: 0.19, darkText: 0.18),
            metalGrain: NopeSkinGrain(.brushed, width: 300, strength: NopeSkinPair(lightText: 0.078, darkText: 0.07)),
            selectedLight: [
                NopeSkinShade(0, 0), NopeSkinShade(0.34, 0.094), NopeSkinShade(0.58, 0), NopeSkinShade(0.78, -0.047),
                NopeSkinShade(0.92, 0.055), NopeSkinShade(1, 0),
            ],
            idleGrainShare: 0.6,
            idleLight: [
                NopeSkinShade(0, 0), NopeSkinShade(0.34, 0.047), NopeSkinShade(0.58, 0), NopeSkinShade(0.78, -0.039),
                NopeSkinShade(0.92, 0.024), NopeSkinShade(1, 0),
            ],
            discTexture: .spun,
            discLight: [
                NopeSkinShade(0, 0.188), NopeSkinShade(0.25, -0.11), NopeSkinShade(0.5, 0.188), NopeSkinShade(0.75, -0.11),
                NopeSkinShade(1, 0.188),
            ],
            discLightStart: 54,
            faceEdge: 0.67,
            selectedEdgeOpacity: 0.8,
            selectedEdgeMetal: NopeSkinPair(lightText: 0.72, darkText: 0.7),
            idleEdgeText: 0.16,
            recess: NopeSkinPair(
                lightText: NopeSkinRecess(
                    gap: 1, gapAmount: -0.816, shadeOffset: 0.7, shadeBlur: 0.6, shadeAmount: -0.69, lightOffset: 0.9,
                    lightAmount: 0.141),
                darkText: NopeSkinRecess(
                    gap: 1, gapAmount: -0.44, shadeOffset: 0.7, shadeBlur: 0.6, shadeAmount: -0.333, lightOffset: 0.9,
                    lightAmount: 1)),
            shadow: NopeSkinPair(
                lightText: NopeSkinShadow(offset: 1.6, blur: 1.6, amount: -0.5),
                darkText: NopeSkinShadow(offset: 1.6, blur: 1.6, amount: -0.25)),
            well: NopeSkinPair(
                lightText: NopeSkinWell(
                    margin: 1.4, amount: -0.4, innerShade: -0.467, innerShadeOffset: 0.8, innerShadeBlur: 1, lightAmount: 0.122,
                    fillShare: 0.55),
                darkText: NopeSkinWell(
                    margin: 1.4, amount: -0.149, innerShade: -0.267, innerShadeOffset: 0.8, innerShadeBlur: 1, lightAmount: 1,
                    fillShare: 0.55)),
            edge: NopeSkinPair(
                lightText: NopeSkinEdge(
                    width: 0.67,
                    line: [
                        NopeSkinShade(0, 0.302), NopeSkinShade(0.36, 0.702), NopeSkinShade(0.66, 0.251),
                        NopeSkinShade(0.9, 0.549), NopeSkinShade(1, 0.302),
                    ],
                    gapAmount: -0.878),
                darkText: NopeSkinEdge(width: 0.67, line: [NopeSkinShade(0, 1), NopeSkinShade(1, 1)], gapAmount: -0.651)),
            mark: NopeSkinPair(
                lightText: NopeSkinMark(cutAmount: -0.753, lightAmount: 0.4, lightOffset: 0.8),
                darkText: NopeSkinMark(cutAmount: -0.251, lightAmount: 1, lightOffset: 0.8))))
}
