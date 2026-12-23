import AVFoundation
import NopeCore

/// Converts between the app's movie metadata and AVFoundation's.
///
/// Privacy rule (AGENTS.md, "Metadata is allowlisted and verified"): what a recording holds is
/// chosen by key from ``MovieMetadataPlan``; anything not named there is left out.
enum MovieMetadataMapping {
    /// The items AVFoundation writes into a movie for the app's own texts.
    ///
    /// - Parameter items: The texts, by QuickTime metadata key.
    /// - Returns: One UTF-8 item each, in QuickTime's `mdta` key space.
    static func items(_ items: [MovieMetadataItem]) -> [AVMetadataItem] {
        items.map { item in
            let result = AVMutableMetadataItem()
            result.keySpace = .quickTimeMetadata
            result.key = item.key as NSString
            result.dataType = kCMMetadataBaseDataType_UTF8 as String
            result.value = item.text as NSString
            return result
        }
    }

    /// The recording's own items that its copy keeps: those allowed, except the ones the app
    /// writes itself.
    ///
    /// - Parameters:
    ///   - items: The items of the movie or of one of its tracks.
    ///   - rewrite: What the copy holds.
    /// - Returns: The items to write again as they are.
    static func kept(_ items: [AVMetadataItem], for rewrite: MovieRewrite) -> [AVMetadataItem] {
        let keys = rewrite.keptKeys.subtracting(rewrite.items.map(\.key))
        return items.filter { item in
            item.keySpace == .quickTimeMetadata && (item.key as? String).map(keys.contains) == true
        }
    }
}

/// Makes the one sample of a timecode track.
enum TimecodeSample {
    /// The sample: the first frame's number, lasting the whole movie (Apple's Technical Note
    /// TN2310, "AVFoundation - Timecode Support with AVAssetWriter and AVAssetReader").
    ///
    /// - Parameters:
    ///   - timecode: The first frame's timecode.
    ///   - duration: The movie's duration.
    /// - Returns: The sample, or `nil` when Core Media refuses the values or the frame rate doesn't
    ///   fit the one byte a file has for it, which Core Media doesn't check.
    static func make(_ timecode: MovieTimecode, duration: CMTime) -> CMSampleBuffer? {
        guard timecode.frameRate <= UInt8.max else { return nil }
        var format: CMTimeCodeFormatDescription?
        CMTimeCodeFormatDescriptionCreate(
            allocator: kCFAllocatorDefault, timeCodeFormatType: kCMTimeCodeFormatType_TimeCode32,
            frameDuration: CMTime(value: 1, timescale: CMTimeScale(timecode.frameRate)),
            frameQuanta: UInt32(timecode.frameRate), flags: kCMTimeCodeFlag_24HourMax, extensions: nil,
            formatDescriptionOut: &format)
        // A 32-bit frame number in the file's byte order.
        var number = Int32(timecode.frameNumber).bigEndian
        var size = MemoryLayout<Int32>.size
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: size, blockAllocator: kCFAllocatorDefault,
            customBlockSource: nil, offsetToData: 0, dataLength: size, flags: kCMBlockBufferAssureMemoryNowFlag,
            blockBufferOut: &block)
        guard let block, let format,
            CMBlockBufferReplaceDataBytes(with: &number, blockBuffer: block, offsetIntoDestination: 0, dataLength: size) == noErr
        else { return nil }
        var timing = CMSampleTimingInfo(duration: duration, presentationTimeStamp: .zero, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format, sampleCount: 1,
            sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 1, sampleSizeArray: &size,
            sampleBufferOut: &sample)
        return sample
    }
}
