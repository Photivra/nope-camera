import Foundation
import Testing

@testable import NopeCore

/// What the next recording will be, from the settings, the lens and the storage.
struct VideoPlanTests {
    /// Every format; RAW and ProRes at 4K need a drive.
    static let options = [
        VideoFixture.option(.proResRAW, storage: .externalDrive), VideoFixture.option(.appleLogProRes, storage: .externalDrive),
        VideoFixture.option(.appleLogProRes, .hd1080, rates: [24, 30]),
        VideoFixture.option(.appleLogProRes422, rates: [24, 30, 60, 120], levels: [.standard: [24, 30, 60, 120], .cinematicExtended: [24, 30]]),
        VideoFixture.option(.appleLogProRes422, .hd1080), VideoFixture.option(.standard, levels: [.standard: [24, 30, 60]]),
    ]

    static func plan(
        _ settings: VideoSettings = .neutral, options: [VideoFormatOption] = options, app: VideoOptions = VideoFixture.app,
        hasDrive: Bool = false, microphone: Bool = true
    ) -> VideoPlan? {
        VideoPlan(settings: settings, options: options, app: app, hasDrive: hasDrive, microphoneIsAllowed: microphone)
    }

    static func settings(_ change: (inout VideoSettings) -> Void) -> VideoSettings {
        var settings = VideoSettings.neutral
        change(&settings)
        return settings
    }

    @Test func withoutAChoiceTheAppsPreferenceIsUsed() throws {
        let plan = try #require(Self.plan())
        #expect(plan.format == .appleLogProRes)
        #expect(plan.option.resolution == .hd1080, "the largest the storage can take")
        #expect(!plan.replacesChosenFormat)
        #expect(try #require(Self.plan(hasDrive: true)).option.resolution == .uhd4K)
    }

    /// A lens without any preferred format records in its least processed one.
    @Test func withoutAPreferredFormatTheLeastProcessedIsUsed() throws {
        let app = VideoOptions(offeredFormats: [.appleLogProRes422, .standard], preferredFormats: [.proResRAW], hevcDataRate: .system, clipNames: VideoFixture.clipNames)
        #expect(try #require(Self.plan(app: app)).format == .appleLogProRes422)
    }

    /// A format that needs a drive gives way to the next one that can be recorded (V35).
    @Test func aMissingDriveMovesToTheNextFormat() throws {
        let chosen = Self.settings { $0.format = .proResRAW }
        let plan = try #require(Self.plan(chosen))
        #expect(plan.format == .appleLogProRes)
        #expect(plan.replacesChosenFormat)
        let withDrive = try #require(Self.plan(chosen, hasDrive: true))
        #expect(withDrive.format == .proResRAW)
        #expect(!withDrive.replacesChosenFormat)
    }

    /// A codec the lens doesn't write gives way to the nearest one of the same picture: the next
    /// smaller, else the next larger. Only then to a more processed picture (``VideoFormat/substitutes``).
    @Test(arguments: [
        (.appleLogProRes422, [.appleLogProRes, .appleLogProResLT, .standard], .appleLogProResLT),
        (.appleLogProResProxy, [.appleLogProRes, .appleLogProRes422, .standard], .appleLogProRes422),
        (.appleLog2ProRes, [.appleLogProRes422, .standardProRes, .standard], .appleLogProRes422),
        (.standardProRes, [.appleLogProRes, .standard], .standard), (.proResRAWHQ, [.proResRAW, .appleLogProRes], .proResRAW),
    ] as [(VideoFormat, [VideoFormat], VideoFormat)])
    func aMissingCodecMovesToTheNearestOne(chosen: VideoFormat, offered: [VideoFormat], recorded: VideoFormat) throws {
        let plan = try #require(
            Self.plan(Self.settings { $0.format = chosen }, options: offered.map { VideoFixture.option($0) }, hasDrive: true))
        #expect(plan.format == recorded && plan.replacesChosenFormat)
    }

    /// With nothing more processed, the least processed of what is left.
    @Test func aMissingLastFormatGoesBackToTheLeastProcessed() throws {
        let options = [VideoFixture.option(.appleLogProRes422)]
        let plan = try #require(Self.plan(Self.settings { $0.format = .standard }, options: options))
        #expect(plan.format == .appleLogProRes422)
        #expect(plan.replacesChosenFormat)
    }

    /// The rate follows the size and the rate the file plays at; ProRes and an app that leaves it to
    /// iOS ask for none.
    @Test(arguments: [
        (24, 100), (.fps23_98, 100), (.fps29_97, 100), (30, 100), (48, 150), (.fps59_94, 150), (60, 150), (120, 200),
    ] as [(VideoFrameRate, Int)])
    func highIsWhatADedicatedCameraUses(frameRate: VideoFrameRate, megabits: Int) {
        let uhd4K = 3840 * 2160
        #expect(HEVCDataRate.high.bitsPerSecond(pixelCount: uhd4K, frameRate: frameRate) == megabits * 1_000_000)
        #expect(HEVCDataRate.high.bitsPerSecond(pixelCount: uhd4K / 4, frameRate: frameRate) == megabits * 250_000)
        #expect(HEVCDataRate.system.bitsPerSecond(pixelCount: uhd4K, frameRate: frameRate) == nil)
    }

    @Test func onlyHEVCIsAskedForADataRate() throws {
        let high = VideoOptions(offeredFormats: Set(VideoFormat.allCases), preferredFormats: [], hevcDataRate: .high, clipNames: VideoFixture.clipNames)
        for format in VideoFormat.allCases {
            let options = [VideoFixture.option(format, rates: [24, 30, 60])]
            let plan = try #require(Self.plan(Self.settings { $0.frameRate = 60 }, options: options, app: high))
            #expect(plan.bitsPerSecond == (format.codec == .hevc ? 150_000_000 : nil))
            #expect(try #require(Self.plan(options: options)).bitsPerSecond == nil)
        }
        let lapse = Self.settings {
            $0.isTimeLapse = true
            $0.frameRate = 60
            $0.timeLapsePlaybackRate = 30
        }
        let options = [VideoFixture.option(.standard, rates: [30, 60])]
        #expect(try #require(Self.plan(lapse, options: options, app: high)).bitsPerSecond == 100_000_000)
    }

    @Test func nothingToRecordIsNoPlan() {
        #expect(Self.plan(options: []) == nil)
        #expect(Self.plan(options: [VideoFixture.option(.proResRAW, storage: .externalDrive)]) == nil)
        #expect(Self.plan(options: [VideoFixture.option(.standard, rates: [])]) == nil)
        #expect(Self.plan(app: VideoOptions(offeredFormats: [], preferredFormats: [], hevcDataRate: .system, clipNames: VideoFixture.clipNames)) == nil)
    }

    @Test func theSizeAndRateAreThePersonsWhereOffered() throws {
        let plan = try #require(
            Self.plan(
                Self.settings {
                    $0.format = .appleLogProRes422
                    $0.resolution = .hd1080
                    $0.frameRate = 120
                    $0.stabilizes = true
                }))
        #expect(plan.option.resolution == .hd1080)
        #expect(plan.frameRate == 60, "the nearest")
        #expect(!plan.stabilizes, "not supported at this size")
        #expect(
            try #require(
                Self.plan(
                    Self.settings {
                        $0.format = .appleLogProRes422
                        $0.resolution = .openGate
                        $0.stabilizes = true
                    })
            ).stabilizes, "a size it hasn't is the largest")
        #expect(VideoPlan.nearest(to: 27, in: [24, 30]) == 24, "the lower of two as near")
        #expect(VideoPlan.nearest(to: 30, in: []) == nil)
    }

    @Test func soundNeedsTheSettingTheMicrophoneAndNoTimeLapse() throws {
        #expect(try #require(Self.plan()).recordsSound)
        #expect(!(try #require(Self.plan(microphone: false)).recordsSound))
        #expect(!(try #require(Self.plan(Self.settings { $0.recordsSound = false })).recordsSound))
        #expect(!(try #require(Self.plan(Self.settings { $0.isTimeLapse = true })).recordsSound))
        // Uncompressed only where there is sound, and only when asked for.
        let uncompressed = Self.settings { $0.recordsUncompressedSound = true }
        #expect(try #require(Self.plan(uncompressed)).recordsUncompressedSound)
        #expect(!(try #require(Self.plan(uncompressed, microphone: false)).recordsUncompressedSound))
        #expect(!(try #require(Self.plan()).recordsUncompressedSound))
    }

    /// The least processed sound is asked for unless the settings ask for the system's processing,
    /// and only a recording with sound asks for that (the maintainer's decision of 2026-12-29).
    @Test func theSystemsSoundProcessingNeedsTheSettingAndSound() throws {
        #expect(!(try #require(Self.plan()).usesSystemSoundProcessing))
        let processed = Self.settings { $0.usesSystemSoundProcessing = true }
        #expect(try #require(Self.plan(processed)).usesSystemSoundProcessing)
        #expect(!(try #require(Self.plan(processed, microphone: false)).usesSystemSoundProcessing))
        let silent = Self.settings {
            $0.usesSystemSoundProcessing = true
            $0.recordsSound = false
        }
        #expect(!(try #require(Self.plan(silent)).usesSystemSoundProcessing))
    }

    /// Low light noise reduction is off unless the settings turn it on (the maintainer's decision
    /// of 2026-12-29), and a change of it is a change of the plan, so the camera is configured again.
    @Test func lowLightNoiseReductionFollowsTheSetting() throws {
        let off = try #require(Self.plan())
        let on = try #require(Self.plan(Self.settings { $0.reducesLowLightNoise = true }))
        #expect(!off.reducesLowLightNoise)
        #expect(on.reducesLowLightNoise)
        #expect(off != on)
    }

    /// Slow motion is a frame rate: the file plays at the rate recorded (V16).
    @Test(arguments: [120, 240] as [VideoFrameRate]) func slowMotionPlaysAtTheRateRecorded(_ rate: VideoFrameRate) throws {
        let options = [VideoFixture.option(.appleLogProRes422, rates: [24, 30, 60, 120, 240])]
        let plan = try #require(Self.plan(Self.settings { $0.frameRate = rate }, options: options))
        #expect(plan.frameRate == rate && plan.fileFrameRate == rate && plan.timeLapse == nil)
        #expect(plan.recordsSound && plan.isHighFrameRate)
    }

    /// Only a file that plays faster than the usual rates says how it is meant to be played.
    @Test func theUsualRatesAndTimeLapsesAreNotHigh() throws {
        let options = [VideoFixture.option(.appleLogProRes422, rates: [24, 30, .fps59_94, 60, 120])]
        for rate: VideoFrameRate in [24, 30, .fps59_94, 60] {
            #expect(!(try #require(Self.plan(Self.settings { $0.frameRate = rate }, options: options)).isHighFrameRate))
        }
        let lapse = Self.settings {
            $0.isTimeLapse = true
            $0.frameRate = 120
        }
        #expect(!(try #require(Self.plan(lapse, options: options)).isHighFrameRate))
    }

    /// A lens without the person's broadcast rate records at the whole rate beside it, and the other way.
    @Test(arguments: [
        (.fps29_97, [24, 25, 30, 60], 30), (.fps59_94, [24, 30, 60], 60), (30, [24, .fps29_97], .fps29_97),
        (.fps23_98, [.fps23_98, 24], .fps23_98), (24, [.fps23_98, 24], 24),
    ] as [(VideoFrameRate, [VideoFrameRate], VideoFrameRate)])
    func aBroadcastRateIsRecordedOrTheNearest(chosen: VideoFrameRate, offered: [VideoFrameRate], recorded: VideoFrameRate) throws {
        let options = [VideoFixture.option(.standard, rates: offered)]
        let plan = try #require(Self.plan(Self.settings { $0.frameRate = chosen }, options: options))
        #expect(plan.frameRate == recorded && plan.fileFrameRate == recorded)
    }

    /// The camera runs near the playback rate, whatever the frame rate setting is.
    @Test func aTimeLapseHasItsOwnRate() throws {
        let settings = Self.settings {
            $0.isTimeLapse = true
            $0.frameRate = 60
            $0.timeLapsePlaybackRate = 25
        }
        let plan = try #require(Self.plan(settings))
        #expect(plan.timeLapse == TimeLapse(interval: 2, playbackRate: 25))
        #expect(plan.frameRate == 24, "the camera has 24 and 30")
        #expect(plan.fileFrameRate == 25)
    }

    /// One frame's bytes each interval; an automatic time-lapse has no fixed rate.
    @Test func aTimeLapseUsesOneFrameEachInterval() throws {
        func rate(_ interval: Double?, isTimeLapse: Bool = true) throws -> Double? {
            try #require(
                Self.plan(
                    Self.settings {
                        $0.isTimeLapse = isTimeLapse
                        $0.timeLapseInterval = interval
                    })
            ).estimatedBytesPerSecond
        }
        let everyFrame = try #require(try rate(2, isTimeLapse: false))
        let everyTwoSeconds = try #require(try rate(2))
        #expect(abs(everyTwoSeconds - everyFrame / 60) < 1)
        #expect(try rate(nil) == nil)
    }

    /// HEVC's rate is that of the file, so one of its frames is that rate over the playback rate.
    @Test func aTimeLapseInHEVCUsesOneFrameEachInterval() throws {
        let high = VideoOptions(offeredFormats: [.standard], preferredFormats: [], hevcDataRate: .high, clipNames: VideoFixture.clipNames)
        let lapse = Self.settings {
            $0.isTimeLapse = true
            $0.timeLapseInterval = 2
            $0.timeLapsePlaybackRate = 25
        }
        let plan = try #require(Self.plan(lapse, options: [VideoFixture.option(.standard)], app: high))
        #expect(plan.estimatedBytesPerSecond == 250_000, "a 25th of 100 megabits, every 2 seconds")
    }

    /// The manual controls offer the video format's ranges, no longer than a frame.
    @Test func theLensTakesTheVideoRanges() throws {
        let lens = Lens(
            id: "wide", kind: .wide, bayerRAWFormat: "bgg4", magnification: 1, isoRange: 50...6400,
            exposureDurationRange: 0.0001...1, hasTorch: true)
        let plain = try #require(Self.plan(options: [VideoFixture.option(.standard)])).lens(lens)
        #expect(plain.isoRange == 50...6400)
        #expect(plain.exposureDurationRange == 0.0001...(1.0 / 30))
        #expect(plain.id == lens.id && plain.bayerRAWFormat == lens.bayerRAWFormat && plain.hasTorch)
        let option = VideoFormatOption(
            format: .standard, resolution: .uhd4K, dimensions: VideoFixture.uhd, frameRates: [30], isoRange: 100...800,
            exposureDurationRange: 0.1...0.5)
        let own = try #require(Self.plan(options: [option])).lens(lens)
        #expect(own.isoRange == 100...800)
        #expect(own.exposureDurationRange == 0.1...0.1, "a range longer than a frame keeps its shortest time")
        let unknown = Lens(id: "x", kind: .wide, bayerRAWFormat: nil)
        #expect(try #require(Self.plan()).lens(unknown).exposureDurationRange == nil)
    }

    /// A plan at 4K whose format has these apertures and priority modes.
    private static func plan(support: FormatExposureSupport?) throws -> VideoPlan {
        try #require(
            plan(options: [
                VideoFormatOption(
                    format: .standard, resolution: .uhd4K, dimensions: VideoFixture.uhd, frameRates: [30],
                    exposureSupport: support)
            ]))
    }

    /// The apertures and priority modes are the video format's; everything else stays the lens's.
    @Test func theLensTakesTheVideoFormatsAperturesAndPriorityModes() throws {
        let lens = ManualFixtures.wide
        let video = ApertureRange(minimumFNumber: 1.5, maximumFNumber: 2.8, recommendedStops: [1.5, 2.8])
        let taken = try Self.plan(
            support: FormatExposureSupport(
                aperture: video, supportsShutterPriority: false, supportsISOPriority: true, supportsAperturePriority: false)
        ).lens(lens)
        #expect(taken.aperture == video)
        #expect(!taken.manualControls.supportsShutterPriority && !taken.manualControls.supportsAperturePriority)
        #expect(taken.manualControls.supportsISOPriority)
        let all = FormatExposureSupport(
            aperture: nil, supportsShutterPriority: true, supportsISOPriority: true, supportsAperturePriority: true)
        let same = try Self.plan(support: all).lens(lens)
        #expect(same.aperture == lens.aperture, "an unknown aperture keeps the lens's")
        #expect(same.manualControls == lens.manualControls)
        let unknown = try Self.plan(support: nil).lens(lens)
        #expect(unknown.aperture == lens.aperture && unknown.manualControls == lens.manualControls)
    }

    @Test func theTimeLeftKeepsRoomForTheSignedCopy() {
        func seconds(_ free: Int64, recorded: Int64 = 0, rate: Double = 100, signed: Bool = false) -> Double? {
            RecordingTimeLeft.seconds(
                freeBytes: free, reservedBytes: 1000, recordedBytes: recorded, bytesPerSecond: rate, isSigned: signed)
        }
        #expect(seconds(11_000) == 100)
        #expect(seconds(11_000, signed: true) == 50)
        #expect(seconds(11_000, recorded: 2000, signed: true) == 40)
        #expect(seconds(500) == 0)
        #expect(seconds(11_000, rate: 0) == nil)
        #expect(seconds(11_000, rate: .nan) == nil)
    }

    /// Apple holds the white balance of a ProRes RAW recording: only that format needs it.
    @Test func onlyProResRAWHoldsItsWhiteBalance() throws {
        #expect(try #require(Self.plan(Self.settings { $0.format = .proResRAW }, hasDrive: true)).holdsWhiteBalance)
        #expect(try !#require(Self.plan()).holdsWhiteBalance)
    }

    @MainActor @Test func aRequestKeepsRAWsCorrectionAndDropsAnUnusedMicrophone() throws {
        let lens = CameraModelTests.wideRAW
        let raw = try #require(Self.plan(Self.settings { $0.format = .proResRAW }, hasDrive: true, microphone: false))
        func request(_ plan: VideoPlan, corrects: Bool, keepsData: Bool) -> VideoRequest {
            VideoRequest(
                lens: lens, plan: plan, correctsDistortion: corrects, keepsLensCorrectionData: keepsData, microphoneID: "usb",
                microphoneDirection: .back)
        }
        let rawRequest = request(raw, corrects: false, keepsData: true)
        #expect(rawRequest.correctsDistortion, "the file then keeps the correction data (V14)")
        #expect(!request(raw, corrects: true, keepsData: false).correctsDistortion, "the detail decides alone")
        #expect(rawRequest.microphoneID == nil && rawRequest.microphoneDirection == nil)
        let log = request(try #require(Self.plan()), corrects: false, keepsData: true)
        #expect(!log.correctsDistortion)
        #expect(request(try #require(Self.plan()), corrects: true, keepsData: false).correctsDistortion)
        #expect(log.microphoneID == "usb" && log.microphoneDirection == .back)
    }
}
