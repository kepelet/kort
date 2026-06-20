//
//  Song.swift
//  pianofy
//
//  Lightweight song model. A song is a list of timed notes (in beats).
//  This is intentionally simple so it can later be populated by a Standard
//  MIDI File (.mid) importer — see `Song(midiFile:)` as the future hook.
//

import Foundation

enum Hand: Hashable {
    case left, right
}

struct SongNote: Identifiable, Hashable {
    let id = UUID()
    let note: Int        // MIDI note number
    let start: Double     // start time in beats
    let duration: Double  // length in beats
    var hand: Hand = .right

    var end: Double { start + duration }
}

/// A group of notes that begin at the same time — what the player must press together.
struct Chord: Identifiable {
    let id = UUID()
    let beat: Double
    let notes: [SongNote]

    var noteNumbers: Set<Int> { Set(notes.map(\.note)) }
}

struct Song: Identifiable {
    let id = UUID()
    let title: String
    let composer: String
    let bpm: Double
    let notes: [SongNote]

    /// Total length in beats (with a little tail so the last note clears the screen).
    var lengthInBeats: Double {
        (notes.map(\.end).max() ?? 0) + 4
    }

    /// Notes grouped by start time, ordered — the practice timeline.
    var chords: [Chord] {
        let grouped = Dictionary(grouping: notes) { (($0.start * 1000).rounded()) / 1000 }
        return grouped
            .map { Chord(beat: $0.key, notes: $0.value) }
            .sorted { $0.beat < $1.beat }
    }
}

// MARK: - Sample content

extension Song {
    /// "Ode to Joy" (Beethoven) — single-hand melody as a starter song.
    static let odeToJoy: Song = {
        // E E F G | G F E D | C C D E | E. D D
        let melody: [(Int, Double)] = [
            (64, 1), (64, 1), (65, 1), (67, 1),
            (67, 1), (65, 1), (64, 1), (62, 1),
            (60, 1), (60, 1), (62, 1), (64, 1),
            (64, 1.5), (62, 0.5), (62, 2),
        ]
        var t = 0.0
        var notes: [SongNote] = []
        for (pitch, dur) in melody {
            notes.append(SongNote(note: pitch, start: t, duration: dur * 0.95, hand: .right))
            t += dur
        }
        return Song(title: "Ode to Joy", composer: "Beethoven", bpm: 100, notes: notes)
    }()

    static let library: [Song] = [.odeToJoy]

    // MARK: - Scales

    /// Semitone steps from the root, one octave up.
    private static let majorIntervals = [0, 2, 4, 5, 7, 9, 11, 12]
    private static let minorIntervals = [0, 2, 3, 5, 7, 8, 10, 12]   // natural minor

    /// Build one scale as a practice song: ascending to the octave, then back down.
    private static func scale(rootPitchClass pc: Int, intervals: [Int], quality: String) -> Song {
        let root = 60 + pc                       // start in the octave above middle C
        let up = intervals.map { root + $0 }
        let pitches = up + up.dropLast().reversed()   // up then down, no repeated top
        var notes: [SongNote] = []
        for (i, p) in pitches.enumerated() {
            notes.append(SongNote(note: p, start: Double(i) * 0.5, duration: 0.45, hand: .right))
        }
        return Song(title: "\(PianoKey.pitchNames[pc]) \(quality)", composer: "Scale", bpm: 90, notes: notes)
    }

    /// Every major then every minor scale, chromatically from C.
    static let scales: [Song] = {
        let majors = (0..<12).map { scale(rootPitchClass: $0, intervals: majorIntervals, quality: "Major") }
        let minors = (0..<12).map { scale(rootPitchClass: $0, intervals: minorIntervals, quality: "Minor") }
        return majors + minors
    }()
}
