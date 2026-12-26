import NopeCore
import Testing

@testable import NopeUI

/// The one-time tip about the video format line (issue #22; docs/design/release-1.3-ux.md,
/// section 11): when it shows, and that closing it is final.
@MainActor
struct VideoLineTipTests {
    /// The camera live, nothing else showing.
    static let live = GuideCardContext(isCameraLive: true)

    @Test func itShowsInVideoUntilItIsClosed() {
        let store = InMemorySettingsStore()
        let tip = VideoLineTip(store: store)
        #expect(tip.showsCard(Self.live, isVideoReady: true))
        tip.close()
        #expect(tip.isClosed)
        #expect(!tip.showsCard(Self.live, isVideoReady: true))
        #expect(VideoLineTip(store: store).isClosed, "a relaunch doesn't bring it back")
    }

    @Test func itWaitsForVideo() {
        #expect(!VideoLineTip(store: InMemorySettingsStore()).showsCard(Self.live, isVideoReady: false))
    }

    @Test(arguments: [
        GuideCardContext(isCameraLive: false),
        GuideCardContext(isCameraLive: true, isCleanView: true),
        GuideCardContext(isCameraLive: true, isRunning: true),
        GuideCardContext(isCameraLive: true, showsOtherCard: true),
    ])
    func whatTheCameraShowsGoesFirst(_ context: GuideCardContext) {
        #expect(!VideoLineTip(store: InMemorySettingsStore()).showsCard(context, isVideoReady: true))
    }

    /// The tip's store key is its own, so Factory Defaults and presets don't change it.
    @Test func theAnswerIsOutsideTheSettings() {
        #expect(!SharedSettingsStore.isSettingsKey(VideoLineTip.closedKey))
    }

    @Test func theSentenceReadsAsDesigned() {
        #expect(
            String(localized: VideoLineTipCard.message)
                == "The format line says what is recorded and how much the camera still processes. Tap it to change the format. Log video looks flat until you edit it.")
        #expect(VideoLineTipCard.message.table == "Honesty")
    }
}
