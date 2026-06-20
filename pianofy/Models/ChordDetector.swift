//
//  ChordDetector.swift
//  pianofy
//
//  Names the chord currently being held by matching the set of pitch classes
//  against common chord templates. Order-independent, so inversions match;
//  a non-root bass note is shown as a slash chord (e.g. "C/E").
//

import Foundation

enum ChordDetector {
    /// (intervals from root, suffix) — most common qualities first.
    private static let templates: [([Int], String)] = [
        ([0, 4, 7], ""),
        ([0, 3, 7], "m"),
        ([0, 4, 7, 10], "7"),
        ([0, 4, 7, 11], "maj7"),
        ([0, 3, 7, 10], "m7"),
        ([0, 4, 7, 9], "6"),
        ([0, 3, 7, 9], "m6"),
        ([0, 3, 6], "dim"),
        ([0, 4, 8], "aug"),
        ([0, 3, 6, 10], "m7♭5"),
        ([0, 3, 6, 9], "dim7"),
        ([0, 5, 7], "sus4"),
        ([0, 2, 7], "sus2"),
    ]

    /// A display name for the held notes, or "" when nothing is pressed.
    static func name(for notes: Set<Int>) -> String {
        guard !notes.isEmpty else { return "" }
        let sorted = notes.sorted()
        if notes.count == 1 { return PianoKey.name(for: sorted[0]) }

        let pcs = Set(notes.map { $0 % 12 })
        let bass = sorted[0] % 12

        var bassRooted: (root: Int, suffix: String)?
        var anyMatch: (root: Int, suffix: String)?

        for (intervals, suffix) in templates {
            let template = Set(intervals.map { $0 % 12 })
            for root in 0..<12 {
                let relative = Set(pcs.map { (($0 - root) % 12 + 12) % 12 })
                if relative == template {
                    if anyMatch == nil { anyMatch = (root, suffix) }
                    if root == bass { bassRooted = (root, suffix) }
                }
            }
            if bassRooted != nil { break }   // prefer the simplest root-position match
        }

        if let match = bassRooted ?? anyMatch {
            let name = PianoKey.pitchNames[match.root] + match.suffix
            return match.root == bass ? name : "\(name)/\(PianoKey.pitchNames[bass])"
        }

        // No known chord — just list the note names.
        return sorted.map { PianoKey.pitchNames[$0 % 12] }.joined(separator: " ")
    }
}
