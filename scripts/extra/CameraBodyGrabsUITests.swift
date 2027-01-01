import XCTest

/// Pictures of the camera body look. Copied into the tests only when the build is made from that branch.
extension NopeAppUITests {
    @MainActor func testGrabBodyPhotoStandard() { grabLook("body-photo-standard", Self.cameraBodyLookOn) }
    @MainActor func testGrabBodyPhotoBlue() { grabLook("body-photo-blue", Self.cameraBodyLookOn + Self.theme("blue")) }
    @MainActor func testGrabBodyVideoStandard() { grabLook("body-video-standard", Self.cameraBodyLookOn, video: true) }
    @MainActor func testGrabBodyVideoBlue() { grabLook("body-video-blue", Self.cameraBodyLookOn + Self.theme("blue"), video: true) }
}
