import AVFoundation

extension AVCaptureDevice {
    /// Takes control of Center Stage from Control Center and turns it off, for every camera this
    /// process uses.
    ///
    /// Center Stage crops the picture and moves the crop with the people in it, which is processing
    /// (AGENTS.md, rule 3), so no app built on the package records or photographs with it. iOS leaves the
    /// choice to the person in Control Center by default (`AVCaptureDevice.CenterStageControlMode.user`);
    /// with `.app` only the app can change it. The control mode is set first, because the state can't be
    /// set while the person has control. Both are properties of the class, not of one camera, and calling this
    /// again changes nothing.
    ///
    /// Call it before the session starts. Whether Control Center then really can't turn it on is a check on a
    /// device (docs/TESTING.md, "Center Stage on a device").
    static func turnCenterStageOff() {
        centerStageControlMode = .app
        isCenterStageEnabled = false
    }
}
