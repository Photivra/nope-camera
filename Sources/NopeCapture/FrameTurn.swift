import Foundation

/// How far a movie the app writes itself is turned to play upright, apart from the camera so every
/// case is tested.
///
/// A rotation coordinator's capture angle is how far the camera's picture is turned from the way the
/// device is held. A connection may already turn the frames it hands over, so only the rest is left
/// for the file's own transform. An Apple engineer's answer gives the rule: subtract the connection's
/// angle from the coordinator's (<https://developer.apple.com/forums/thread/813548>, where a front
/// camera's angles differ from earlier devices'), and
/// <https://developer.apple.com/documentation/avfoundation/avcaptureconnection/videorotationangle>
/// says to "account for the property's current value" on every device.
enum FrameTurn {
    /// The angle of the file's transform.
    ///
    /// - Parameters:
    ///   - held: The coordinator's capture angle (`videoRotationAngleForHorizonLevelCapture`), in
    ///     degrees clockwise.
    ///   - applied: The angle the frames' connection already turns them by (`videoRotationAngle`), in
    ///     degrees clockwise.
    /// - Returns: What is left, from 0 up to 360 degrees clockwise.
    static func angle(held: Double, applied: Double) -> Double {
        let rest = (held - applied).truncatingRemainder(dividingBy: 360)
        return rest < 0 ? rest + 360 : rest
    }
}
