//
//  KeyboardLayout.swift
//  pianofy
//
//  Shared horizontal geometry for a piano keyboard. The keyboard view and the
//  falling-note waterfall both use this so notes line up exactly with keys.
//

import CoreGraphics

struct KeyboardLayout {
    let lowNote: Int
    let highNote: Int
    let width: CGFloat

    /// White-key notes within the range, in order.
    var whiteNotes: [Int] {
        (lowNote...highNote).filter { PianoKey.isWhite($0) }
    }

    var whiteKeyWidth: CGFloat {
        width / CGFloat(max(whiteNotes.count, 1))
    }

    var blackKeyWidth: CGFloat { whiteKeyWidth * 0.62 }

    /// Index of a white note within `whiteNotes` (0-based from the left).
    private func whiteIndex(of note: Int) -> Int {
        whiteNotes.firstIndex(of: note) ?? 0
    }

    /// Left-edge x position of a key.
    func xPosition(of note: Int) -> CGFloat {
        if PianoKey.isBlack(note) {
            // A black key sits over the gap after its lower white neighbour (note - 1).
            let lowerWhite = note - 1
            return CGFloat(whiteIndex(of: lowerWhite) + 1) * whiteKeyWidth - blackKeyWidth / 2
        } else {
            return CGFloat(whiteIndex(of: note)) * whiteKeyWidth
        }
    }

    func width(of note: Int) -> CGFloat {
        PianoKey.isBlack(note) ? blackKeyWidth : whiteKeyWidth
    }

    /// Centre x of a key — used to align falling notes.
    func center(of note: Int) -> CGFloat {
        xPosition(of: note) + width(of: note) / 2
    }
}
