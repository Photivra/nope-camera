// The viewfinder's look and the level's reading rate in Photivra Nope Camera (decision 211, item
// A19; decision 212). They are arguments of the package's views and sources, not fields of
// `NopeConfiguration`: `Viewfinder(source:background:)`, `ViewfinderPlaceholder(background:)` and
// `MotionGravitySource(updateInterval:)` take them, and the package has no default. Each value is
// 1.1.0's; AppConfigurationTests pins them.
//
// What stays fixed in the package: the live picture is shown whole, by aspect fit (`resizeAspect`),
// because the color table mode of Red Viewfinder draws its frames the same way and the camera
// screen's layout relies on what is framed being what the 4:3 photo contains.

/// Photivra Nope Camera's viewfinder and level values.
enum ViewfinderConfig {
    /// The viewfinder's color while the camera has no picture, as a gray level from 0 (black) to
    /// 1 (white): 0.12, a dark gray, so the controls over it keep the contrast they have over a
    /// dark scene. 1.1.0's value. The app makes the color the package's views take from it
    /// (`Color(white:)`), because this folder writes no color (scripts/check-architecture.sh, issue
    /// #138: every color of NopeUI is a design token).
    static let backgroundWhite = 0.12

    /// The time between two of the level's motion readings, in seconds: 20 a second, smooth
    /// enough for a level that follows the hand without drawing more often than the screen
    /// needs. 1.1.0's value.
    static let levelUpdateInterval = 1.0 / 20.0

    /// The side of the gray card box as a part of each side of the picture: 0.71, so the box covers
    /// half of the picture's area (0.71 × 0.71 ≈ 0.5). Apple's gray card value assumes a neutral
    /// subject "filling the center 50% of the frame"
    /// (https://developer.apple.com/documentation/avfoundation/avcapturedevice/grayworlddevicewhitebalancegains);
    /// whether that means half of the area or half of each side is not documented, and a card that
    /// fills the larger box covers both readings. An assumption until measured on a device
    /// (docs/TESTING.md, "Gray card white balance on a device"). New in 1.3.0 (issue #418).
    static let whiteBalanceBoxSide = 0.71

    /// The part of the picture's width and height inside the Safe Area box: 90%, this app's choice. The
    /// line under the switch names it (`FrameGuideText.safeAreaExplanation`). New in 1.3.0.
    static let safeAreaShare = 0.9
}
