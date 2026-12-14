import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// The words of the interval card for a series that stops after a time: the idle summary, the
/// time left with the count (one photo and several), and when a paused series ends.
@MainActor
struct IntervalTimeCardTests {
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// A moment of the monotonic clock, for series that start at it.
    static let instant = ContinuousClock.now

    /// A series of `seconds` that started at ``instant``.
    func timed(taken: Int, seconds: Double, isPaused: Bool = false) -> IntervalProgress {
        IntervalProgress(
            taken: taken, total: nil, isPaused: isPaused, deadline: Self.instant + .seconds(seconds), duration: .seconds(seconds))
    }

    @Test func theIdleCardSaysHowLongTheSeriesRuns() {
        let timed = IntervalSettings(interval: 10, count: 10, stopAfter: .time, duration: 5400)
        #expect(ModeCardText.intervalSummary(timed) == "Every 10 seconds, for 1 hour, 30 minutes")
        #expect(ModeCardText.intervalSummary(.standard) == "Every 10 seconds, 10 photos")
        #expect(ModeCardText.intervalIdleDetail(timed) == nil)
        #expect(ModeCardText.intervalIdleDetail(.standard) == nil)
        let tooLong = timed.with(interval: 3600).with(duration: 1800)
        #expect(ModeCardText.intervalIdleDetail(tooLong) == "Choose an interval shorter than the time.")
    }

    @Test func theRunningCardCountsPhotosAndTheTimeLeft() {
        let now = Self.instant + .seconds(18 * 60)
        let one = timed(taken: 1, seconds: 5400)
        #expect(ModeCardText.intervalTimeProgressString(one, at: now) == "1 photo taken · 1 hr, 12 min left")
        let twelve = timed(taken: 12, seconds: 5400)
        #expect(ModeCardText.intervalTimeProgressString(twelve, at: now) == "12 photos taken · 1 hr, 12 min left")
        #expect(
            ModeCardText.intervalTimeProgressString(twelve, at: now, width: .wide)
                == "12 photos taken · 1 hour, 12 minutes left")
        // Part of a minute counts as a whole one.
        #expect(
            ModeCardText.intervalTimeProgressString(twelve, at: Self.instant + .seconds(5400 - 20))
                == "12 photos taken · 1 min left")
        #expect(
            ModeCardText.intervalTimeProgressString(timed(taken: 12, seconds: 5400, isPaused: true), at: now)
                == "Paused: 12 photos taken · 1 hr, 12 min left")
        #expect(
            ModeCardText.intervalTimeProgressString(IntervalProgress(taken: 0, total: 10), at: now)
                == "0 photos taken · 0 min left")
    }

    @Test func aPausedCardSaysWhenTheSeriesEnds() {
        let now = Self.start
        let sameDay = Calendar.current.date(byAdding: .minute, value: 1, to: now)!
        let expectedTime = sameDay.formatted(.dateTime.hour().minute())
        if Calendar.current.isDate(sameDay, inSameDayAs: now) {
            #expect(ModeCardText.intervalEnds(at: sameDay, now: now) == "Ends at \(expectedTime)")
        }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        #expect(
            ModeCardText.intervalEnds(at: tomorrow, now: now)
                == "Ends at \(tomorrow.formatted(.dateTime.weekday(.abbreviated).hour().minute()))")
    }

    @Test func aTimedSeriesShowsItsRunningCard() {
        let progress = timed(taken: 2, seconds: 600)
        let state = ModeCardState.resolve(
            mode: .interval, countdownRemaining: nil, burst: nil, endedBurst: nil, intervalProgress: progress,
            intervalSettings: .standard, isAstroOn: false, astroRun: nil, astroStartDelay: .tenSeconds,
            astroEstimate: nil, showsControls: false)
        #expect(state == .intervalRunning(progress))
        #expect(IntervalTimeCard<EmptyView>.refreshSeconds == 60)
    }

    // MARK: - Start to start (issue #123)

    @Test func theSettingsSayPhotosStartOneEveryInterval() {
        #expect(
            IntervalSection.scheduleSentence(.standard, shutterIsLonger: false)
                == "Takes 10 photos, starting one every 10 seconds.")
        let timed = IntervalSettings(interval: 10, count: 10, stopAfter: .time, duration: 5400)
        #expect(
            IntervalSection.scheduleSentence(timed, shutterIsLonger: false)
                == "Takes photos for 1 hour, 30 minutes, starting one every 10 seconds.")
        #expect(
            IntervalSection.scheduleSentence(.standard, shutterIsLonger: true)
                == "The shutter time is longer than the interval, so photos follow one another.")
    }

    @Test func theCardCountsToTheNextStartOrSaysPhotosTakeLonger() {
        #expect(NextPhotoTiming(IntervalProgress(taken: 0, total: 10)) == nil, "no time before the first photo")
        let start = Self.instant + .seconds(10)
        let onTime = IntervalProgress(taken: 1, total: 10, nextPhotoStart: start)
        #expect(NextPhotoTiming(onTime) == NextPhotoTiming(due: start))
        #expect(NextPhotoTiming(onTime)?.secondsLeft(at: Self.instant + .seconds(2)) == 8, "8 when a 2-second photo is saved")
        let behind = IntervalProgress(taken: 1, total: 10, nextPhotoStart: start, isBehindSchedule: true)
        #expect(NextPhotoTiming(behind)?.isBehindSchedule == true)
        #expect(NextPhotoTiming(behind)?.secondsLeft(at: Self.instant) == nil, "no countdown while behind")
        #expect(ModeCardText.behindScheduleString == "Each photo takes longer than the interval")
    }

    // MARK: - Missed photos and the end (issue #213)

    @Test func theRunningCardCountsMissedPhotos() {
        let now = Self.instant + .seconds(18 * 60)
        let missed = IntervalProgress(
            taken: 12, total: nil, deadline: Self.instant + .seconds(5400), duration: .seconds(5400), missed: 1)
        #expect(ModeCardText.intervalTimeProgressString(missed, at: now) == "12 photos taken, 1 missed · 1 hr, 12 min left")
        #expect(
            ModeCardText.intervalTimeProgressString(
                IntervalProgress(
                    taken: 12, total: nil, isPaused: true, deadline: Self.instant + .seconds(5400), duration: .seconds(5400),
                    missed: 1), at: now)
                == "Paused: 12 photos taken, 1 missed · 1 hr, 12 min left")
        let one = IntervalProgress(
            taken: 1, total: nil, deadline: Self.instant + .seconds(5400), duration: .seconds(5400), missed: 2)
        #expect(ModeCardText.intervalTimeProgressString(one, at: now) == "1 photo taken, 2 missed · 1 hr, 12 min left")
    }

    @Test func theEndOfASeriesIsSaidOnlyWhenSomethingWasMissedOrItStoppedByItself() {
        #expect(
            ModeCardText.intervalEndMessage(IntervalResult(end: .finished, taken: 9, missed: 1))
                == "Interval series finished. Photos saved: 9. Missed: 1.")
        #expect(
            ModeCardText.intervalEndMessage(IntervalResult(end: .batteryLow, taken: 4))
                == "Interval series stopped: the battery is low. Photos saved: 4")
        #expect(
            ModeCardText.intervalEndMessage(IntervalResult(end: .storageFull, taken: 7))
                == "Interval series stopped: storage is full. Photos saved: 7")
        #expect(ModeCardText.intervalEndMessage(IntervalResult(end: .finished, taken: 10)) == nil)
        #expect(ModeCardText.intervalEndMessage(IntervalResult(end: .stopped, taken: 3, missed: 1)) == nil)
    }

    @Test func theEstimateSaysBoundsNeverExactFigures() {
        let counted = IntervalEstimate(settings: .standard, bytesPerPhoto: 50_000_000, availableBytes: 200_000_000)
        let countedBytes = Int64(500_000_000).formatted(.byteCount(style: .file))
        #expect(
            IntervalOptionsText.estimate(counted)
                == "Runs for at least \(ModeCardText.spokenDuration(90)). Needs up to \(countedBytes) of storage.")
        let timed = IntervalEstimate(
            settings: IntervalSettings(interval: 10, count: 10, stopAfter: .time, duration: 3600), bytesPerPhoto: 1_000_000,
            availableBytes: 0)
        let timedBytes = Int64(360_000_000).formatted(.byteCount(style: .file))
        #expect(IntervalOptionsText.estimate(timed) == "Takes at most 360 photos. Needs up to \(timedBytes) of storage.")
        #expect(
            IntervalOptionsText.photosThatFit(4, checksStorage: true)
                == "About 4 photos fit in the free storage now. The series stops there.")
        #expect(IntervalOptionsText.photosThatFit(1, checksStorage: false) == "About 1 photo fits in the free storage now.")
    }
}
