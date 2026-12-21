import NopeCore
import os

/// Marks the save path's stages (``SaveSignpostStage``) as intervals in Instruments' Points of
/// Interest (issue #254), in the app's subsystem beside `SystemCaptureHardware`'s capture
/// signposts (`docs/TESTING.md`, "Capture timing").
///
/// Stability: stable since 1.2.
///
/// Every build has them, Release included, as the capture's signposts. Privacy: a signpost
/// records only the stage's name and time; nothing leaves the device unless the person records it
/// with Instruments.
public struct SystemSaveSignposter: SaveSignposting {
    /// The signposter, in the Points of Interest category.
    private let signposter: OSSignposter

    /// Creates the signposter.
    ///
    /// - Parameter brand: The app's brand, whose ``NopeBrand/logSubsystem`` is the signposts'
    ///   subsystem.
    public init(brand: NopeBrand) {
        signposter = OSSignposter(subsystem: brand.logSubsystem, category: .pointsOfInterest)
    }

    /// Begins an interval named after the stage.
    ///
    /// `OSSignposter` takes a static name, so each stage has its own call.
    ///
    /// - Parameter stage: The stage that is starting.
    /// - Returns: The interval, which ends the signpost of the same name.
    public func begin(_ stage: SaveSignpostStage) -> SaveSignpostInterval {
        let signposter = signposter
        switch stage {
        case .save:
            let state = signposter.beginInterval("Save")
            return SaveSignpostInterval { signposter.endInterval("Save", state) }
        case .sign:
            let state = signposter.beginInterval("Sign")
            return SaveSignpostInterval { signposter.endInterval("Sign", state) }
        case .readBack:
            let state = signposter.beginInterval("Read back")
            return SaveSignpostInterval { signposter.endInterval("Read back", state) }
        }
    }
}
