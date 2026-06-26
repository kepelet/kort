//
//  AudioEngine.swift
//  kort
//
//  Polyphonic piano playback via AVAudioUnitSampler. Loads a General MIDI
//  sound bank (program 0 = Acoustic Grand Piano) — the bundled GeneralUser GS
//  SoundFont on any platform, falling back to the system DLS on macOS. If no
//  bank can be loaded, the sampler still produces its built-in default tone.
//

import AVFoundation

final class AudioEngine {
    private let engine = AVAudioEngine()
    private let sampler = AVAudioUnitSampler()

    init() {
        configureAudioSession()
        engine.attach(sampler)
        engine.connect(sampler, to: engine.mainMixerNode, format: nil)
        loadGrandPiano()
        start()
    }

    /// iOS/iPadOS need an active playback audio session before AVAudioEngine
    /// will produce sound. macOS has no audio session.
    private func configureAudioSession() {
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
        } catch {
            print("AudioEngine: failed to configure audio session — \(error)")
        }
        #endif
    }

    private func loadGrandPiano() {
        // Prefer the bundled SoundFont (works on every platform); fall back to
        // the General MIDI DLS bank shipped with macOS.
        guard let bank = bundledSoundBank() ?? systemSoundBank() else { return }
        do {
            try sampler.loadSoundBankInstrument(
                at: bank,
                program: 0,                       // Acoustic Grand Piano
                bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB),
                bankLSB: UInt8(kAUSampler_DefaultBankLSB)
            )
        } catch {
            print("AudioEngine: falling back to default tone — \(error)")
        }
    }

    /// GeneralUser GS, bundled with the app (see kort/Resources).
    private func bundledSoundBank() -> URL? {
        Bundle.main.url(forResource: "GeneralUser-GS", withExtension: "sf2")
    }

    /// The General MIDI DLS bank shipped with macOS (absent on iOS/iPadOS).
    private func systemSoundBank() -> URL? {
        let dls = URL(fileURLWithPath:
            "/System/Library/Components/CoreAudio.component/Contents/Resources/gs_instruments.dls")
        return FileManager.default.fileExists(atPath: dls.path) ? dls : nil
    }

    func start() {
        guard !engine.isRunning else { return }
        do {
            try engine.start()
        } catch {
            print("AudioEngine: failed to start — \(error)")
        }
    }

    func noteOn(_ note: Int, velocity: Int = 90) {
        sampler.startNote(UInt8(clamping: note), withVelocity: UInt8(clamping: velocity), onChannel: 0)
    }

    func noteOff(_ note: Int) {
        sampler.stopNote(UInt8(clamping: note), onChannel: 0)
    }
}
