//
//  KeySignature.swift
//  pianofy
//
//  Professional pitch spelling. Given a key, every MIDI note is placed on the
//  correct staff letter with the correct accidental: notes in the key carry no
//  printed accidental (the key signature covers them), and chromatic notes get
//  a sharp / flat / natural chosen to suit the key. Conventional enharmonic
//  keys are used (Db not C#, F# not Gb, …) so no double accidentals arise.
//

import Foundation

struct KeySignature {
    /// Accidental for each staff letter C…B (index 0…6): -1 flat, 0, +1 sharp.
    let accidentalByLetter: [Int]
    let usesFlats: Bool
    /// pitch class 0…11 → (staff letter 0…6, absolute accidental -1/0/+1).
    private let spellTable: [(letter: Int, accidental: Int)]

    static let naturalPC = [0, 2, 4, 5, 7, 9, 11]   // C D E F G A B

    /// Staff position (octave*7 + letter) and the accidental glyph to print
    /// (nil when the key signature already covers it).
    func placement(for note: Int) -> (diatonic: Int, glyph: Int?) {
        let pc = ((note % 12) + 12) % 12
        let (letter, absAcc) = spellTable[pc]
        let diatonic = (note / 12 - 1) * 7 + letter
        let glyph = absAcc == accidentalByLetter[letter] ? nil : absAcc
        return (diatonic, glyph)
    }

    // MARK: - Construction

    static func make(tonicPC: Int, isMajor: Bool) -> KeySignature {
        let (tonicLetter, tonicAcc) = isMajor ? majorTonic[tonicPC] : minorTonic[tonicPC]
        let steps = isMajor ? [0, 2, 4, 5, 7, 9, 11] : [0, 2, 3, 5, 7, 8, 10]
        let rootPC = ((naturalPC[tonicLetter] + tonicAcc) % 12 + 12) % 12

        var accByLetter = [Int](repeating: 0, count: 7)
        var keySigPC = [Int](repeating: 0, count: 7)
        for i in 0..<7 {
            let letter = (tonicLetter + i) % 7
            let pc = (rootPC + steps[i]) % 12
            accByLetter[letter] = signed(pc - naturalPC[letter])
            keySigPC[letter] = pc
        }
        let flats = accByLetter.contains { $0 < 0 }

        // Fill the 12-entry spelling table.
        var table = [(letter: Int, accidental: Int)?](repeating: nil, count: 12)
        for letter in 0..<7 { table[keySigPC[letter]] = (letter, accByLetter[letter]) }
        for pc in 0..<12 where table[pc] == nil {
            var candidates: [(letter: Int, accidental: Int)] = []
            if let below = keySigPC.firstIndex(of: (pc + 11) % 12) {
                candidates.append((below, accByLetter[below] + 1))   // raise the note below
            }
            if let above = keySigPC.firstIndex(of: (pc + 1) % 12) {
                candidates.append((above, accByLetter[above] - 1))   // lower the note above
            }
            candidates.sort { a, b in
                let sa = abs(a.accidental) <= 1 ? 0 : 1
                let sb = abs(b.accidental) <= 1 ? 0 : 1
                if sa != sb { return sa < sb }                       // prefer single accidentals
                return flats ? a.accidental < b.accidental           // flats: prefer the lower spelling
                             : a.accidental > b.accidental           // sharps: prefer the higher
            }
            table[pc] = candidates.first ?? (0, 0)
        }

        return KeySignature(accidentalByLetter: accByLetter, usesFlats: flats,
                            spellTable: table.map { $0! })
    }

    /// Normalise a pitch-class difference to the -1/0/+1 accidental range.
    private static func signed(_ diff: Int) -> Int {
        let d = ((diff % 12) + 12) % 12
        return d > 6 ? d - 12 : d
    }

    static let cMajor = make(tonicPC: 0, isMajor: true)

    // Conventional tonic spelling per pitch class: (letter 0=C…6=B, accidental).
    private static let majorTonic: [(Int, Int)] = [
        (0, 0), (1, -1), (1, 0), (2, -1), (2, 0), (3, 0),
        (3, 1), (4, 0), (5, -1), (5, 0), (6, -1), (6, 0),
    ]
    private static let minorTonic: [(Int, Int)] = [
        (0, 0), (0, 1), (1, 0), (1, 1), (2, 0), (3, 0),
        (3, 1), (4, 0), (4, 1), (5, 0), (6, -1), (6, 0),
    ]
}
