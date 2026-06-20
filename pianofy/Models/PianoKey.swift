//
//  PianoKey.swift
//  pianofy
//
//  Musical helpers for MIDI note numbers (0–127).
//  Middle C = C4 = MIDI 60. A0 = 21, C8 = 108 (88-key range).
//

import Foundation

enum PianoKey {
    static let pitchNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

    /// Pitch classes that are black keys within an octave.
    private static let blackPitchClasses: Set<Int> = [1, 3, 6, 8, 10]

    static func isBlack(_ note: Int) -> Bool {
        blackPitchClasses.contains(((note % 12) + 12) % 12)
    }

    static func isWhite(_ note: Int) -> Bool { !isBlack(note) }

    /// Scientific pitch name, e.g. 60 -> "C4".
    static func name(for note: Int) -> String {
        let pc = ((note % 12) + 12) % 12
        let octave = note / 12 - 1
        return "\(pitchNames[pc])\(octave)"
    }
}
