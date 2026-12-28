import Foundation
import NopeCore
import SwiftUI
import Testing

@testable import NopeUI

/// A device whose battery is at 2% and not charging.
private struct LowBatteryReader: DeviceStatusReading {
    func availableStorageBytes() -> Int64? { nil }
    func battery() -> BatteryReading? { BatteryReading(level: 0.02, isCharging: false, isLowPowerMode: false) }
}

/// Sound in Video: the meter's words and place, Q's tile and Settings' choices
/// (docs/design/release-1.3.md, sections 4 and 4a).
@MainActor
struct SoundControlsTests {
    /// A camera in Video, with settings of its own.
    private static func context(
        microphone: MicrophoneAccess = .allowed, status: (any DeviceStatusReading)? = nil, change: (inout VideoSettings) -> Void = { _ in }
    ) async -> CameraControlContext {
        let option = VideoFormatOption(
            format: .standard, resolution: .uhd4K, dimensions: PhotoDimensions(width: 3840, height: 2160), frameRates: [30],
            supportsStabilization: false)
        let backend = SimulatedCaptureBackend(
            permission: .authorized,
            capabilities: DeviceCapabilities(lenses: [Lens(id: "wide", kind: .wide, bayerRAWFormat: "bgg4")]),
            recordable: VideoCapabilities(options: ["wide": [option]]), microphone: microphone,
            capturePreference: .bayerRAWWhereAvailable)
        let model = CameraModel(driveOptions: DriveConfig.options, timingOptions: TimingConfig.options, backend: backend, deviceStatusReader: status)
        model.video.options = VideoConfig.options
        let settings = NopeSettings(store: InMemorySettingsStore(), configuration: .app)
        settings.changeVideo(change)
        await model.send(.start)
        await model.send(.video(.setSettings(settings.video)))
        await model.send(.video(.setMode(.video)))
        return CameraControlContext(model: model, settings: settings)
    }

    /// Lets the intents that a control sends arrive.
    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<10_000 where !condition() { await Task.yield() }
        #expect(condition())
    }

    private static func status(_ microphones: [Microphone] = [], supportsStereo: Bool = true) -> SoundStatus {
        SoundStatus(
            microphones: microphones, currentMicrophoneID: nil, inputGain: nil, headphones: .none,
            supportsStereo: supportsStereo)
    }

    // MARK: - The meter

    @Test func theMeterSaysHowLoudInWords() {
        #expect(SoundLoudness.allCases.map(SoundText.value) == ["Normal", "Loud", "Clipping"])
    }

    @Test func theMeterAgreesWithWhatIsRecorded() throws {
        let plan = try #require(VideoControlsTests.plan(.standard))
        #expect(plan.recordsSound)
        #expect(SoundStatusView.content(plan: nil, hasLevels: true) == .nothing)
        #expect(SoundStatusView.content(plan: plan, hasLevels: false) == .nothing)
        #expect(SoundStatusView.content(plan: plan, hasLevels: true) == .meter)
        var silent = VideoSettings.neutral
        silent.recordsSound = false
        let noSound = try #require(
            VideoPlan(settings: silent, options: [plan.option], app: VideoConfig.options, hasDrive: true, microphoneIsAllowed: true))
        #expect(SoundStatusView.content(plan: noSound, hasLevels: true) == .noSound)
    }

    @Test func theMeterIsDrawnInEveryState() {
        for (peaks, clips) in [([], false), ([-20.0], false), ([-20, 0], true)] as [([Double], Bool)] {
            let meter = SoundMeter(levels: SoundLevels(peaks: peaks, isClipping: clips))
            #expect(ImageRenderer(content: SoundMeterView(meter: meter) {}).uiImage != nil)
        }
    }

    /// While it says "Clipped" the meter is a button, so Voice Control, Switch Control and a
    /// keyboard reach what a tap does; otherwise it is only a value that changes often.
    @Test func theClippedMeterIsAButton() {
        #expect(SoundMeterView.traits(isClipped: false) == .updatesFrequently)
        #expect(SoundMeterView.traits(isClipped: true) == [.updatesFrequently, .isButton])
    }

    /// VoiceOver hears a clip when the mark appears, and nothing when it is removed.
    @Test func aClipIsAnnouncedOnce() {
        #expect(SoundMeterView.announcement(isClipped: true) == "The sound clipped.")
        #expect(SoundMeterView.announcement(isClipped: false) == nil)
    }

    // MARK: - Q

    @Test func soundIsInQOnlyInVideo() async throws {
        let context = await Self.context()
        let item = try #require(QuickControls.sound(context))
        #expect(item.isOn && item.systemImage == "microphone")
        guard case .toggle(true, let set) = item.kind else { Issue.record("a switch expected"); return }
        set(false)
        #expect(!context.settings.video.recordsSound)
        #expect(QuickControls.sound(context)?.systemImage == "microphone.slash")
        await context.model.send(.video(.startRecording))
        #expect(QuickControls.sound(context) == nil, "it can't change while recording")
        await context.model.send(.video(.stopRecording))
        await context.model.send(.video(.setMode(.photo)))
        #expect(QuickControls.sound(context) == nil)
    }

    @Test func theTimerIsInQInVideo() async throws {
        let context = await Self.context()
        let model = context.model
        var item = try #require(QuickControls.videoTimer(context))
        #expect(!item.isOn && StatePills.videoTimer(context) == nil)
        guard case .menu(let choices) = item.kind else { Issue.record("a menu expected"); return }
        #expect(choices.map(\.id) == ["off", "3", "10"] && choices.map(\.isSelected) == [true, false, false])
        choices[1].select()
        await waitUntil { model.video.startDelay == .threeSeconds }
        // Resolved to strings: two Texts with a value in them never compare equal.
        let spoken = DriveText.timerValue(.threeSeconds)._resolveText(in: EnvironmentValues())
        #expect(DriveText.shutterValue(model)?._resolveText(in: EnvironmentValues()) == spoken)

        item = try #require(QuickControls.videoTimer(context))
        guard case .menu(let changed) = item.kind else { Issue.record("a menu expected"); return }
        #expect(changed.map(\.isSelected) == [false, true, false])
        var pill = try #require(StatePills.videoTimer(context))
        #expect(pill.actions.map(\.id) == ["off", "10"])
        pill.actions[1].perform()
        await waitUntil { model.video.startDelay == .tenSeconds }
        pill = try #require(StatePills.videoTimer(context))
        pill.actions[0].perform()
        await waitUntil { model.video.startDelay == nil }
        changed[2].select()
        await waitUntil { model.video.startDelay == .tenSeconds }
        changed[0].select()
        await waitUntil { model.video.startDelay == nil }
        #expect(DriveText.shutterValue(model) == nil)

        await model.send(.video(.setStartDelay(.threeSeconds)))
        await model.send(.video(.startRecording))
        #expect(QuickControls.videoTimer(context) == nil && StatePills.videoTimer(context) == nil)
        #expect(DriveText.shutterValue(model) == nil)
        await model.send(.video(.stopRecording))
        await model.send(.video(.setMode(.photo)))
        #expect(QuickControls.videoTimer(context) == nil)
    }

    /// While a video is recorded the banner says that the battery is low, and the chip, which speaks of
    /// photos, doesn't.
    @Test func aLowBatteryHasOneNotice() async {
        let reader = LowBatteryReader()
        let context = await Self.context(status: reader)
        context.model.deviceStatus.refresh()
        #expect(CameraWarnings.battery(context, lastSignature: nil) != nil)
        await context.model.send(.video(.startRecording))
        #expect(context.model.isBatteryLowWhileRecording)
        #expect(CameraWarnings.battery(context, lastSignature: nil) == nil)
        #expect(ImageRenderer(content: RecordingBanner(model: context.model)).uiImage != nil)
        #expect(VideoText.batteryLow == "Battery Low")
        #expect(VideoText.batteryLowSentence == "Stop soon so the recording is saved.")
    }

    /// Photo's drive mode stays as it was in Video, where the record button doesn't use it.
    @Test func photosDriveModeIsNotReadOnTheRecordButton() async {
        let model = await Self.context().model
        await model.send(.drive(.setMode(.timer(.threeSeconds))))
        #expect(DriveText.shutterValue(model) == nil)
        await model.send(.drive(.setMode(.burst)))
        #expect(DriveText.shutterValue(model) == nil && DriveText.shutterHint(model) == nil)
        await model.send(.video(.setMode(.photo)))
        #expect(DriveText.shutterHint(model) != nil)
    }

    @Test func aTimeLapseHasNoSoundInQ() async {
        #expect(QuickControls.sound(await Self.context { $0.isTimeLapse = true }) == nil)
    }

    @Test func withoutAccessTheTileOpensSettings() async throws {
        var context = await Self.context(microphone: .denied)
        #expect(QuickControls.sound(context) == nil, "nothing to open")
        var opened = 0
        context.openAppSettings = CameraAction { opened += 1 }
        let item = try #require(QuickControls.sound(context))
        #expect(!item.isOn && item.spokenValue == SoundText.explanation(of: .microphoneDenied))
        guard case .button(let press) = item.kind else { Issue.record("a button expected"); return }
        press()
        #expect(opened == 1)
    }

    // MARK: - Settings

    @Test func theReasonIsExplainedUnlessTheSwitchSaysIt() {
        #expect(SoundText.explanation(of: .timeLapse) != nil)
        #expect(SoundText.explanation(of: .microphoneDenied) != nil)
        #expect(SoundText.explanation(of: .turnedOff) == nil)
        #expect(SoundText.explanation(of: nil) == nil)
    }

    @Test func theSwitchIsDimmedWhereItCannotChangeTheRecording() {
        #expect(SoundSettingRow.isEnabled(reason: nil, isRecording: false))
        #expect(SoundSettingRow.isEnabled(reason: .turnedOff, isRecording: false))
        #expect(!SoundSettingRow.isEnabled(reason: nil, isRecording: true))
        #expect(!SoundSettingRow.isEnabled(reason: .microphoneDenied, isRecording: false))
        #expect(!SoundSettingRow.isEnabled(reason: .timeLapse, isRecording: false))
    }

    @Test func channelsAreOfferedUnlessTheMicrophoneHasItsOwn() {
        #expect(MicrophoneSettingsView.offersChannels(nil))
        #expect(MicrophoneSettingsView.offersChannels(Self.status()))
        #expect(!MicrophoneSettingsView.offersChannels(Self.status(supportsStereo: false)))
        #expect(SoundText.name(of: .stereo) != SoundText.name(of: .mono))
    }

    @Test func directionsAreListedForTheBuiltInMicrophones() {
        let status = SimulatedCaptureBackend.placeholderSoundStatus
        var settings = VideoSettings.neutral
        #expect(MicrophoneSettingsView.directions(nil, settings: settings).isEmpty)
        #expect(MicrophoneSettingsView.directions(Self.status(), settings: settings).isEmpty)
        #expect(MicrophoneSettingsView.directions(status, settings: settings) == [nil, .front, .back, .bottom])
        settings.microphoneID = "usb"
        #expect(MicrophoneSettingsView.directions(status, settings: settings).isEmpty)
        // A preset from another device: its direction is shown, and iOS chooses.
        let front = SoundStatus(
            microphones: [], currentMicrophoneID: nil, inputGain: nil, headphones: .none, supportsStereo: true,
            directions: [MicrophoneDirectionOption(direction: .front, supportsStereo: true)])
        settings.microphoneID = nil
        settings.microphoneDirection = .back
        #expect(MicrophoneSettingsView.directions(front, settings: settings) == [nil, .front, .back])
        let names = ([nil] + MicrophoneDirection.allCases).map { SoundText.name(of: $0)._resolveText(in: EnvironmentValues()) }
        #expect(names == ["Automatic", "Front", "Back", "Bottom"])
    }

    /// The page is drawn with a direction that has stereo and one that hasn't.
    @Test func theMicrophonePageIsDrawnForEachDirection() async {
        for direction in [nil, .front, .bottom] as [MicrophoneDirection?] {
            let context = await Self.context { $0.microphoneDirection = direction }
            let events = Task { await context.model.observeSound() }
            defer { events.cancel() }
            await waitUntil { context.model.video.sound.status != nil }
            let host = UIHostingController(rootView: MicrophoneSettingsView(settings: context.settings, camera: context.model))
            host.view.frame = CGRect(x: 0, y: 0, width: 390, height: 800)
            host.view.layoutIfNeeded()
            #expect(context.model.video.sound.status?.directionRecordsOnlyMono(context.settings.video) == (direction == .bottom))
        }
    }

    @Test func theHeadphonesNoteFollowsWhatIsConnected() {
        #expect(SoundText.note(for: Headphones.none, monitors: true) == SoundText.connectHeadphones)
        #expect(SoundText.note(for: Headphones.none, monitors: false) == nil)
        #expect(SoundText.note(for: .wireless, monitors: false) == SoundText.wireless)
        #expect(SoundText.note(for: .wired, monitors: true) == nil)
        #expect(SoundText.note(for: nil, monitors: true) == nil)
    }

    @Test func aBindingSavesOneChoiceAndKeepsTheOthers() async {
        let settings = await Self.context { $0.monitorVolume = 0.5 }.settings
        let gain = settings.videoBinding(\.inputGain)
        gain.wrappedValue = 0.25
        #expect(gain.wrappedValue == 0.25)
        #expect(settings.video.inputGain == 0.25 && settings.video.monitorVolume == 0.5)
    }

    @Test func aLevelIsAPercentage() {
        #expect(SoundLevelSlider.percent(0.75, locale: Locale(identifier: "en_US")) == "75%")
    }
}
