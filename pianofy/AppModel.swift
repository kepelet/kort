//
//  AppModel.swift
//  pianofy
//
//  Central observable state: live keyboard input (MIDI + mouse), the playback
//  clock, and the practice/listen learning loop.
//

import SwiftUI
import Observation

enum PlayMode: String, CaseIterable, Identifiable {
    case practice   // wait for the player to hit the right keys
    case listen     // play the song automatically
    case freePlay   // no song; just play
    var id: String { rawValue }

    var label: String {
        switch self {
        case .practice: "Practice"
        case .listen:   "Listen"
        case .freePlay: "Free Play"
        }
    }
}

@MainActor
@Observable
final class AppModel {
    // Rendered key range — C2 (36) to C6 (84), four octaves.
    let lowNote = 36
    let highNote = 84

    /// Notes currently sounding (from MIDI hardware or mouse).
    var activeNotes: Set<Int> = []

    // Song + transport
    var song: Song = .odeToJoy
    var mode: PlayMode = .practice
    var isPlaying = false
    var playhead: Double = -2         // beats; starts before 0 for a count-in
    var tempoScale: Double = 1.0      // 0.25 ... 1.5

    /// Beats of run-up before the first note, so notes visibly fall in.
    let leadInBeats: Double = 2

    /// How many beats of look-ahead are visible above the keyboard.
    var lookAheadBeats: Double = 6

    // Hardware status
    var connectedSources = 0

    /// In practice mode, the notes the player must press to advance.
    private(set) var requiredNotes: Set<Int> = []

    private let audio = AudioEngine()
    private let midi = MIDIInputEngine()

    // Practice timeline
    private var chordIndex = 0
    // Auto-playback scheduled note releases: note -> beat at which to release.
    private var scheduledOff: [Int: Double] = [:]

    private var displayTimer: Timer?
    private var lastTickDate: Date?

    init() {
        midi.onNoteOn = { [weak self] note, velocity in
            Task { @MainActor in self?.press(note, velocity: velocity, isUser: true) }
        }
        midi.onNoteOff = { [weak self] note in
            Task { @MainActor in self?.release(note, isUser: true) }
        }
        midi.onSourcesChanged = { [weak self] count in
            Task { @MainActor in self?.connectedSources = count }
        }
        midi.start()
        connectedSources = midi.sourceCount
        refreshRequiredNotes()
    }

    // MARK: - Live input

    func press(_ note: Int, velocity: Int = 90, isUser: Bool) {
        guard !activeNotes.contains(note) else { return }
        activeNotes.insert(note)
        audio.noteOn(note, velocity: velocity)
        if isUser && mode == .practice { checkProgress() }
    }

    func release(_ note: Int, isUser: Bool) {
        guard activeNotes.contains(note) else { return }
        activeNotes.remove(note)
        audio.noteOff(note)
    }

    // MARK: - Transport

    func loadSong(_ song: Song) {
        stop()
        self.song = song
    }

    func togglePlay() { isPlaying ? pause() : play() }

    func play() {
        guard mode != .freePlay else { return }
        isPlaying = true
        lastTickDate = nil
        displayTimer?.invalidate()
        displayTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
    }

    func pause() {
        isPlaying = false
        displayTimer?.invalidate()
        displayTimer = nil
    }

    func stop() {
        pause()
        playhead = -leadInBeats
        chordIndex = 0
        scheduledOff.removeAll()
        releaseAllSongNotes()
        refreshRequiredNotes()
    }

    // MARK: - Clock

    private func tick() {
        guard isPlaying else { return }
        let now = Date()
        defer { lastTickDate = now }
        guard let last = lastTickDate else { return }   // skip first frame to seed dt

        let dt = now.timeIntervalSince(last)
        let beatsPerSecond = song.bpm / 60.0 * tempoScale

        // In practice mode, freeze the playhead at a chord until it's played.
        if mode == .practice && isWaitingForChord {
            return
        }

        playhead += dt * beatsPerSecond

        if mode == .listen { advanceAutoPlayback() }
        if mode == .practice { advancePracticeGate() }

        if playhead >= song.lengthInBeats {
            stop()
        }
    }

    // MARK: - Listen mode (auto-play)

    private func advanceAutoPlayback() {
        // Release notes whose time is up.
        for (note, offBeat) in scheduledOff where playhead >= offBeat {
            release(note, isUser: false)
            scheduledOff[note] = nil
        }
        // Trigger chords we've reached.
        while chordIndex < song.chords.count, song.chords[chordIndex].beat <= playhead {
            for n in song.chords[chordIndex].notes {
                press(n.note, isUser: false)
                scheduledOff[n.note] = n.end
            }
            chordIndex += 1
        }
    }

    // MARK: - Practice mode (wait for keys)

    /// True while the playhead has reached the next chord but it isn't satisfied yet.
    private var isWaitingForChord: Bool {
        guard chordIndex < song.chords.count else { return false }
        let chord = song.chords[chordIndex]
        return playhead >= chord.beat && !requiredNotes.isEmpty
    }

    /// Stop the playhead exactly at each upcoming chord and arm its required notes.
    private func advancePracticeGate() {
        guard chordIndex < song.chords.count else { return }
        let chord = song.chords[chordIndex]
        if playhead >= chord.beat {
            playhead = chord.beat        // snap to the gate
            requiredNotes = chord.noteNumbers
        }
    }

    /// Called when the user presses a key in practice mode.
    private func checkProgress() {
        guard mode == .practice, !requiredNotes.isEmpty else { return }
        if requiredNotes.isSubset(of: activeNotes) {
            chordIndex += 1
            requiredNotes = []
            refreshRequiredNotes(advanceToCurrent: false)
        }
    }

    private func refreshRequiredNotes(advanceToCurrent: Bool = true) {
        if advanceToCurrent, mode == .practice, chordIndex < song.chords.count {
            requiredNotes = song.chords[chordIndex].noteNumbers
        } else if chordIndex >= song.chords.count {
            requiredNotes = []
        }
    }

    private func releaseAllSongNotes() {
        for note in activeNotes { audio.noteOff(note) }
        activeNotes.removeAll()
    }
}
