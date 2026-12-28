import Testing

@testable import NopeCapture

/// The transform of a movie the app writes itself (``FrameTurn``).
struct FrameTurnTests {
    /// Frames handed over as the camera has them take the whole angle; frames already turned take
    /// the rest, never a negative angle or a full turn.
    @Test(arguments: [
        (0, 0, 0), (90, 0, 90), (180, 0, 180), (270, 0, 270), (90, 90, 0), (0, 90, 270), (180, 90, 90), (270, 90, 180),
        (0, 270, 90), (360, 0, 0), (90, 450, 0),
    ] as [(Double, Double, Double)])
    func theFileIsTurnedByWhatTheConnectionLeft(held: Double, applied: Double, expected: Double) {
        #expect(FrameTurn.angle(held: held, applied: applied) == expected)
    }
}
