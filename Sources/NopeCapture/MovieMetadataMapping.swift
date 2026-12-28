import AVFoundation
import NopeCore

/// Converts between the app's movie metadata and AVFoundation's.
///
/// Privacy rule (AGENTS.md, "Metadata is allowlisted and verified"): what a recording holds is
/// chosen by key from `MovieMetadataPlan`; anything not named there is left out.
enum MovieMetadataMapping {
    /// The items AVFoundation writes into a movie for the app's own values.
    ///
    /// - Parameter items: The values, by QuickTime metadata key.
    /// - Returns: One item each, UTF-8 or a 32-bit integer, in QuickTime's `mdta` key space.
    static func items(_ items: [MovieMetadataItem]) -> [AVMetadataItem] {
        items.map { item in
            let result = AVMutableMetadataItem()
            result.keySpace = .quickTimeMetadata
            result.key = item.key as NSString
            if let number = item.number {
                result.dataType = kCMMetadataBaseDataType_SInt32 as String
                result.value = number as NSNumber
            } else {
                result.dataType = kCMMetadataBaseDataType_UTF8 as String
                result.value = item.text as NSString
            }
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
        guard timecode.frameRate.countedFrames <= UInt8.max, let format = format(rate: timecode.frameRate),
            let block = try? block(holding: Int32(timecode.frameNumber))
        else { return nil }
        var size = block.dataLength
        var timing = CMSampleTimingInfo(duration: duration, presentationTimeStamp: .zero, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format, sampleCount: 1,
            sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 1, sampleSizeArray: &size,
            sampleBufferOut: &sample)
        return sample
    }

    /// The description of a timecode track that counts 32-bit frame numbers and starts again after
    /// 24 hours: drop-frame timecode at 29.97 and 59.94 (Technical Note TN2310, "Timecode Format
    /// Description"), whose flag tells a player which numbers to leave out.
    ///
    /// - Parameter rate: The frame rate.
    /// - Returns: The description, or `nil` when Core Media refuses it.
    private static func format(rate: VideoFrameRate) -> CMTimeCodeFormatDescription? {
        var format: CMTimeCodeFormatDescription?
        CMTimeCodeFormatDescriptionCreate(
            allocator: kCFAllocatorDefault, timeCodeFormatType: kCMTimeCodeFormatType_TimeCode32,
            frameDuration: CMTime(frameAt: rate), frameQuanta: UInt32(rate.countedFrames),
            flags: kCMTimeCodeFlag_24HourMax | (rate.usesDropFrameTimecode ? kCMTimeCodeFlag_DropFrame : 0), extensions: nil, formatDescriptionOut: &format)
        return format
    }

    /// The sample's data: a frame number in the file's byte order.
    ///
    /// - Parameter number: The frame number.
    /// - Returns: The data.
    /// - Throws: Core Media's error when it can't hold it.
    private static func block(holding number: Int32) throws -> CMBlockBuffer {
        try withUnsafeBytes(of: number.bigEndian) { bytes in
            let block = try CMBlockBuffer(length: bytes.count, flags: .assureMemoryNow)
            try block.replaceDataBytes(with: bytes)
            return block
        }
    }
}
