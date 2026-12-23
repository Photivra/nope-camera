import AVFoundation
import NopeCore
import Testing

@testable import NopeCapture

/// The audio session's rules, and the backend's sound calls.
struct SoundHardwareTests {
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
