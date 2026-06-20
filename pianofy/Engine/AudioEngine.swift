//
//  AudioEngine.swift
//  pianofy
//
//  Polyphonic piano playback via AVAudioUnitSampler. Loads the system DLS
//  sound bank (General MIDI program 0 = Acoustic Grand Piano). If that bank
//  can't be loaded, the sampler still produces its built-in default tone.
//

import AVFoundation

final class AudioEngine {
    private let engine = AVAudioEngine()
    private let sampler = AVAudioUnitSampler()

    init() {
        engine.attach(sampler)
        engine.connect(sampler, to: engine.mainMixerNode, format: nil)
        loadGrandPiano()
        start()
    }

    private func loadGrandPiano() {
        // The general MIDI DLS bank shipped with macOS.
        let dls = URL(fileURLWithPath:
            "/System/Library/Components/CoreAudio.component/Contents/Resources/gs_instruments.dls")
        guard FileManager.default.fileExists(atPath: dls.path) else { return }
        do {
            try sampler.loadSoundBankInstrument(
                at: dls,
                program: 0,                       // Acoustic Grand Piano
                bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB),
                bankLSB: UInt8(kAUSampler_DefaultBankLSB)
            )
        } catch {
            print("AudioEngine: falling back to default tone — \(error)")
        }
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
