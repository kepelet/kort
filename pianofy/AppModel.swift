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
    // Rendered key range — full 88-key piano: A0 (21) to C8 (108).
    let lowNote = 21
    let highNote = 108

    /// Notes currently sounding (from MIDI hardware or mouse).
    var activeNotes: Set<Int> = []

    /// Name of the chord currently being held (live chord detection).
    var detectedChord: String { ChordDetector.name(for: activeNotes) }

    /// Show the note name on every key.
    var showKeyLabels = true

    /// Show the running music-sheet (notation) view on top.
    var showSheet = true

    // Keyboard layout customization (trackpad pinch + drag handle).
    var widthZoom: Double = 1      // 1...6 — horizontal zoom; >1 enables scrolling
    var keyHeight: Double = 160    // 80...420 — keyboard height in points

    func resetLayout() {
        widthZoom = 1
        keyHeight = 160
    }

    // Song + transport
    var song: Song = .odeToJoy
    var mode: PlayMode = .practice
    var isPlaying = false
    var loopEnabled = false           // restart at the end instead of stopping
    var playhead: Double = -2         // beats; starts before 0 for a count-in
    var tempoScale: Double = 1.0      // 0.25 ... 1.5

    /// Beats of run-up before the first note, so notes visibly fall in.
    let leadInBeats: Double = 2

    /// How many beats of look-ahead are visible above the keyboard.
    var lookAheadBeats: Double = 6

    // Hardware status
    var connectedSources = 0

    /// Songs loaded from .mid files chosen by the user.
    var importedSongs: [Song] = []

    /// Parse a user-picked MIDI file and add it to the library.
    @discardableResult
    func importMIDI(from url: URL) -> Song? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let song = MIDIFileImporter.song(from: url) else { return nil }
        importedSongs.append(song)
        return song
    }

    /// In practice mode, the notes the player must press right now to advance.
    /// Empty in every other mode, so no key is ever stuck highlighted.
    var requiredNotes: Set<Int> {
        guard mode == .practice, chordIndex < song.chords.count else { return [] }
        return song.chords[chordIndex].noteNumbers
    }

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
    }

    // MARK: - Live input

    func press(_ note: Int, velocity: Int = 90, isUser: Bool) {
        guard !activeNotes.contains(note) else { return }
        activeNotes.insert(note)
        audio.noteOn(note, velocity: velocity)
        if isUser && mode == .practice { checkProgress(pressed: note) }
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
            if loopEnabled { rewind() } else { stop() }
        }
    }

    /// Restart from the top without stopping playback (loop mode).
    private func rewind() {
        playhead = -leadInBeats
        chordIndex = 0
        scheduledOff.removeAll()
        releaseAllSongNotes()
        lastTickDate = nil   // reseed dt so the loop point doesn't jump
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

    /// True while the playhead has reached the current chord but it isn't played yet.
    private var isWaitingForChord: Bool {
        guard chordIndex < song.chords.count else { return false }
        return playhead >= song.chords[chordIndex].beat
    }

    /// Freeze the playhead exactly at the current chord until it's played.
    private func advancePracticeGate() {
        guard chordIndex < song.chords.count else { return }
        let chord = song.chords[chordIndex]
        if playhead >= chord.beat {
            playhead = chord.beat        // snap to the gate
        }
    }

    /// Called when the user presses a key in practice mode. Advances only when
    /// the pressed key belongs to the target chord and the whole chord is held —
    /// requiring a fresh press correctly handles repeated notes.
    private func checkProgress(pressed note: Int) {
        guard mode == .practice, chordIndex < song.chords.count else { return }
        let target = song.chords[chordIndex].noteNumbers
        if target.contains(note), target.isSubset(of: activeNotes) {
            chordIndex += 1
        }
    }

    private func releaseAllSongNotes() {
        for note in activeNotes { audio.noteOff(note) }
        activeNotes.removeAll()
    }
}
