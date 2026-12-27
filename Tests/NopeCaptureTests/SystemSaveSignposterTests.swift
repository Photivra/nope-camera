import NopeCore
import Testing

@testable import NopeCapture

/// `SystemSaveSignposter` begins and ends an interval for every stage (issue #254). Instruments
/// shows them on a device (`docs/TESTING.md`, "Capture timing"); here each stage's begin and end
/// run, without a recording attached.
struct SystemSaveSignposterTests {
    @Test(arguments: SaveSignpostStage.allCases)
    func everyStageBeginsAndEnds(stage: SaveSignpostStage) {
        let signposter = SystemSaveSignposter(
            brand: NopeBrand(fullName: "A", signerName: "B", certificateName: "C", softwareName: "D", logSubsystem: "test.signposts"))
        signposter.begin(stage).end()
    }
}
