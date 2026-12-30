import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// The audio session's rules, and the backend's sound calls.
struct SoundHardwareTests {
    /// The least processed sound unless the system's processing is asked for (the maintainer's
    /// decision of 2026-12-29).
    @Test func theModeIsTheLeastProcessedUnlessAskedOtherwise() {
        #expect(SoundSessionRules.mode(systemProcessing: false) == .measurement)
        #expect(SoundSessionRules.mode(systemProcessing: true) == .videoRecording)
    }

    @Test func onlyABluetoothMicrophoneChangesTheOptions() {
        #expect(SoundSessionRules.options(bluetoothMicrophone: false) == .allowBluetoothA2DP)
        #expect(SoundSessionRules.options(bluetoothMicrophone: true) == .allowBluetoothHFP)
    }

    @Test(arguments: [
        ([.builtInSpeaker], .none), ([], .none), ([.builtInSpeaker, .headphones], .wired), ([.usbAudio], .wired),
        ([.bluetoothA2DP], .wireless), ([.bluetoothHFP], .wireless), ([.bluetoothLE], .wireless), ([.HDMI], .none),
    ] as [([AVAudioSession.Port], Headphones)])
    func theOutputsNameTheHeadphones(outputs: [AVAudioSession.Port], headphones: Headphones) {
        #expect(SoundSessionRules.headphones(outputs) == headphones)
    }

    @Test(arguments: [
        (.builtInMic, .builtIn), (.headsetMic, .wired), (.usbAudio, .wired), (.bluetoothHFP, .bluetooth), (.bluetoothLE, .bluetooth),
    ] as [(AVAudioSession.Port, Microphone.Kind)])
    func aPortIsAMicrophone(type: AVAudioSession.Port, kind: Microphone.Kind) {
        #expect(SoundPort(id: "a", name: "A", type: type).microphone == Microphone(id: "a", name: "A", kind: kind))
    }

    @Test func onlyTheBuiltInMicrophonesOfferStereoAndMono() {
        #expect(SoundSessionRules.supportsStereo(input: .builtInMic, modeIsSupported: true))
        #expect(!SoundSessionRules.supportsStereo(input: .builtInMic, modeIsSupported: false))
        #expect(!SoundSessionRules.supportsStereo(input: .usbAudio, modeIsSupported: true))
        #expect(!SoundSessionRules.supportsStereo(input: nil, modeIsSupported: true))
    }

    @Test func foundMicrophonesAreListedOnce() {
        let builtIn = SoundPort(id: "a", name: "A", type: .builtInMic)
        let headset = SoundPort(id: "b", name: "B", type: .bluetoothHFP)
        #expect(SoundSessionRules.microphones(available: [builtIn], found: [builtIn, headset]).map(\.id) == ["a", "b"])
    }

    /// The directions a device reports, each once, and where stereo is asked for.
    @Test func theBuiltInSourcesGiveTheDirections() {
        let sources = [
            SoundSource(orientation: .bottom, supportsStereo: false), SoundSource(orientation: nil, supportsStereo: true),
            SoundSource(orientation: .front, supportsStereo: true), SoundSource(orientation: .top, supportsStereo: true),
            SoundSource(orientation: .front, supportsStereo: false),
        ]
        #expect(
            SoundSessionRules.directions(sources) == [
                MicrophoneDirectionOption(direction: .front, supportsStereo: true),
                MicrophoneDirectionOption(direction: .bottom, supportsStereo: false),
            ])
        #expect(SoundSource(orientation: .back, supportsStereo: true).direction == .back)
        #expect(SoundSessionRules.directions([]).isEmpty)
        #expect(SoundSessionRules.source(for: .front, in: sources) == 2)
        #expect(SoundSessionRules.source(for: .back, in: sources) == nil, "iOS chooses")
        #expect(SoundSessionRules.source(for: nil, in: sources) == nil)
        #expect(SoundSessionRules.asksForStereo(.stereo, source: nil))
        #expect(SoundSessionRules.asksForStereo(.stereo, source: sources[2]))
        #expect(!SoundSessionRules.asksForStereo(.stereo, source: sources[0]))
        #expect(!SoundSessionRules.asksForStereo(.mono, source: sources[2]))
    }

    @Test func aDirectionIsOnlyForTheBuiltInMicrophones() {
        #expect(SoundSessionRules.usesDirection(chosenID: nil, builtInID: "a"))
        #expect(SoundSessionRules.usesDirection(chosenID: "a", builtInID: "a"))
        #expect(!SoundSessionRules.usesDirection(chosenID: "usb", builtInID: "a"))
        #expect(!SoundSessionRules.usesDirection(chosenID: nil, builtInID: nil))
    }

    @Test func theBackendPassesSoundOnlyInVideo() async throws {
        let hardware = FakeVideoHardware()
        let backend = VideoBackendTests.backend(hardware)
        let lens = try #require(await backend.deviceCapabilities().lens(withID: "wide"))
        let controls = SoundControls(.neutral)
        await backend.applySound(controls)
        await backend.findMicrophones()
        #expect(await hardware.soundControls.isEmpty)
        #expect(await hardware.searches == 0)
        try await backend.startVideoSession(VideoBackendTests.request(lens, plan: try videoPlan([videoFormat()])))
        await backend.applySound(controls)
        await backend.findMicrophones()
        #expect(await hardware.soundControls == [controls])
        #expect(await hardware.searches == 1)
        var events: [SoundEvent] = []
        for await event in backend.soundEvents { events.append(event) }
        #expect(events == [FakeVideoHardware.soundEvent])
    }

    @Test func hardwareWithoutSoundHasNoEvents() async {
        for await _ in VideoBackendTests.backend(FakeHardware(cameras: [])).soundEvents { Issue.record("no sound expected") }
    }
}
