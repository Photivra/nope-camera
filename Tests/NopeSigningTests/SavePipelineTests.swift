import Testing

/// Every test that runs the real save pipeline, and so encodes HEIF with the system encoder, runs
/// one at a time (issue #379).
///
/// Each such test blocks its thread of Swift's cooperative pool for the whole encode, and the
/// system's HEVC tile encoder waits for work it hands to Grand Central Dispatch at the same
/// quality of service. When every thread of that pool is blocked in an encode, the tile work never
/// gets a thread and every encode waits forever. On GitHub's macOS runner (3 CPUs) the three suites
/// below, each serialized on its own but running beside each other, were enough: in build run
/// 50724275346 three threads waited in `VTTileCompressionSessionCompleteTiles` for 5 minutes. On a
/// Mac with 18 CPUs, 32 concurrent encodes of a 512 × 384 image hung the same way, and 16 passed.
/// Serializing the encodes with a lock didn't help (the waiting threads block the pool too); running
/// the tests one at a time does, because a test that hasn't started holds no thread.
@Suite(.serialized)
enum SavePipelineTests {}
