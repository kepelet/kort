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
    /// Draw the big chord name over each falling group (chord drills only).
    var showsChordNames = false
    /// Key for notation spelling; nil = neutral (C major, sharps for chromatics).
    var key: KeySignature? = nil
    /// Beats per bar (quarter-note beats) — drives barlines and the time signature.
    var beatsPerBar = 4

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
        return Song(title: "Ode to Joy", composer: "Beethoven", bpm: 100, notes: notes,
                    key: .cMajor)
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
        return Song(title: "\(PianoKey.pitchNames[pc]) \(quality)", composer: "Scale", bpm: 90,
                    notes: notes, key: .make(tonicPC: pc, isMajor: quality == "Major"))
    }

    /// Every major then every minor scale, chromatically from C.
    static let scales: [Song] = {
        let majors = (0..<12).map { scale(rootPitchClass: $0, intervals: majorIntervals, quality: "Major") }
        let minors = (0..<12).map { scale(rootPitchClass: $0, intervals: minorIntervals, quality: "Minor") }
        return majors + minors
    }()

    // MARK: - Chord drills

    /// (display name, intervals from root) for each chord quality.
    private static let chordQualities: [(String, [Int])] = [
        ("Major", [0, 4, 7]),
        ("Minor", [0, 3, 7]),
        ("Dominant 7th", [0, 4, 7, 10]),
        ("Major 7th", [0, 4, 7, 11]),
        ("Minor 7th", [0, 3, 7, 10]),
        ("Diminished", [0, 3, 6]),
    ]

    /// One drill: the same chord quality built on all 12 roots, played in turn.
    private static func chordDrill(quality: String, intervals: [Int]) -> Song {
        var notes: [SongNote] = []
        for pc in 0..<12 {
            let root = 48 + pc                 // C3 base, so seventh chords stay in range
            let start = Double(pc) * 1.5
            for interval in intervals {
                notes.append(SongNote(note: root + interval, start: start, duration: 1.3, hand: .right))
            }
        }
        return Song(title: "\(quality) Chords", composer: "Chord drill", bpm: 80,
                    notes: notes, showsChordNames: true)
    }

    static let chordDrills: [Song] = chordQualities.map { chordDrill(quality: $0.0, intervals: $0.1) }

    // MARK: - Two-hand pattern practice

    private static let majorUp1   = [0, 2, 4, 5, 7, 9, 11, 12]
    private static let majorDown1 = [0, -1, -3, -5, -7, -8, -10, -12]
    private static let majorUp2   = [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]
    private static let majorDown2 = [0, -1, -3, -5, -7, -8, -10, -12, -13, -15, -17, -19, -20, -22, -24]

    /// Ascend then descend, without repeating the top note.
    private static func upDown(_ steps: [Int]) -> [Int] { steps + steps.dropLast().reversed() }

    /// Build a two-hand pattern: right and left voices stepped together.
    private static func twoHand(_ pc: Int, level: String, bpm: Double, step: Double,
                                right: [Int], rightBase: Int,
                                left: [Int], leftBase: Int) -> Song {
        let r = right.map { rightBase + pc + $0 }
        let l = left.map { leftBase + pc + $0 }
        var notes: [SongNote] = []
        for i in r.indices {
            let t = Double(i) * step
            notes.append(SongNote(note: r[i], start: t, duration: step * 0.9, hand: .right))
            notes.append(SongNote(note: l[i], start: t, duration: step * 0.9, hand: .left))
        }
        return Song(title: "\(PianoKey.pitchNames[pc]) Major", composer: "\(level) pattern", bpm: bpm,
                    notes: notes, key: .make(tonicPC: pc, isMajor: true))
    }

    /// Easy: hands play the scale in parallel, an octave apart, slowly.
    static let patternsEasy: [Song] = (0..<12).map {
        twoHand($0, level: "Easy", bpm: 80, step: 1.0,
                right: upDown(majorUp1), rightBase: 60,
                left: upDown(majorUp1), leftBase: 48)
    }

    /// Medium: contrary motion — right ascends while left descends.
    static let patternsMedium: [Song] = (0..<12).map {
        twoHand($0, level: "Medium", bpm: 90, step: 0.5,
                right: upDown(majorUp1), rightBase: 60,
                left: upDown(majorDown1), leftBase: 60)
    }

    /// Hard: two-octave contrary motion at speed.
    static let patternsHard: [Song] = (0..<12).map {
        twoHand($0, level: "Hard", bpm: 100, step: 0.33,
                right: upDown(majorUp2), rightBase: 60,
                left: upDown(majorDown2), leftBase: 60)
    }

    // MARK: - Accompaniment patterns ("pola iringan")

    private static let majorTriad = [0, 4, 7]
    private static let minorTriad = [0, 3, 7]
    /// I – V – vi – IV pop progression: (root offset in semitones, triad).
    private static let popProgression: [(Int, [Int])] = [
        (0, majorTriad), (7, majorTriad), (9, minorTriad), (5, majorTriad),
    ]

    private static func triad(_ pc: Int, rootOffset: Int, intervals: [Int], base: Int) -> [Int] {
        intervals.map { base + pc + rootOffset + $0 }
    }

    private static func accompTitle(_ pc: Int) -> String { "\(PianoKey.pitchNames[pc]) — I V vi IV" }

    /// Easy: two-hand block chords, one per bar.
    private static func accompEasy(_ pc: Int) -> Song {
        var notes: [SongNote] = []
        for (bar, chord) in popProgression.enumerated() {
            let t = Double(bar) * 4
            for n in triad(pc, rootOffset: chord.0, intervals: chord.1, base: 48) {
                notes.append(SongNote(note: n, start: t, duration: 3.8, hand: .left))
            }
            for n in triad(pc, rootOffset: chord.0, intervals: chord.1, base: 60) {
                notes.append(SongNote(note: n, start: t, duration: 3.8, hand: .right))
            }
        }
        return Song(title: accompTitle(pc), composer: "Block chords", bpm: 80,
                    notes: notes, showsChordNames: true, key: .make(tonicPC: pc, isMajor: true))
    }

    /// Medium: 3/4 waltz — bass on beat 1, chord on beats 2 and 3.
    private static func accompMedium(_ pc: Int) -> Song {
        var notes: [SongNote] = []
        for (bar, chord) in popProgression.enumerated() {
            let t = Double(bar) * 3
            notes.append(SongNote(note: 36 + pc + chord.0, start: t, duration: 0.9, hand: .left))
            let voicing = triad(pc, rootOffset: chord.0, intervals: chord.1, base: 48)
            for beat in [1.0, 2.0] {
                for n in voicing {
                    notes.append(SongNote(note: n, start: t + beat, duration: 0.9, hand: .right))
                }
            }
        }
        return Song(title: accompTitle(pc), composer: "Waltz bass-chord", bpm: 120,
                    notes: notes, showsChordNames: true,
                    key: .make(tonicPC: pc, isMajor: true), beatsPerBar: 3)
    }

    /// Hard: Alberti bass (left hand) under sustained right-hand chords.
    private static func accompHard(_ pc: Int) -> Song {
        var notes: [SongNote] = []
        for (bar, chord) in popProgression.enumerated() {
            let t = Double(bar) * 4
            let tri = triad(pc, rootOffset: chord.0, intervals: chord.1, base: 48) // root, third, fifth
            let alberti = [tri[0], tri[2], tri[1], tri[2]]                          // low-high-mid-high
            for k in 0..<8 {
                notes.append(SongNote(note: alberti[k % 4], start: t + Double(k) * 0.5,
                                      duration: 0.45, hand: .left))
            }
            for n in triad(pc, rootOffset: chord.0, intervals: chord.1, base: 60) {
                notes.append(SongNote(note: n, start: t, duration: 3.8, hand: .right))
            }
        }
        return Song(title: accompTitle(pc), composer: "Alberti bass", bpm: 100,
                    notes: notes, showsChordNames: true, key: .make(tonicPC: pc, isMajor: true))
    }

    /// Minor-key pop progression i – VI – III – VII (e.g. Am – F – C – G).
    private static let minorPopProgression: [(Int, [Int])] = [
        (0, minorTriad), (8, majorTriad), (3, majorTriad), (10, majorTriad),
    ]

    /// Bonus: the classic pop-ballad accompaniment behind countless pop/sad/
    /// happy songs — a flowing left-hand broken chord (root-fifth-octave-fifth)
    /// under sustained right-hand chords. Needs both hands.
    private static func accompBallad(_ pc: Int, quality: String,
                                     progression: [(Int, [Int])]) -> Song {
        var notes: [SongNote] = []
        for (bar, chord) in progression.enumerated() {
            let t = Double(bar) * 4
            // Right hand: chord held for the whole bar.
            for n in triad(pc, rootOffset: chord.0, intervals: chord.1, base: 60) {
                notes.append(SongNote(note: n, start: t, duration: 3.9, hand: .right))
            }
            // Left hand: flowing broken chord in eighth notes.
            let root = 36 + pc + chord.0
            let arp = [root, root + 7, root + 12, root + 7]
            for eighth in 0..<8 {
                notes.append(SongNote(note: arp[eighth % 4], start: t + Double(eighth) * 0.5,
                                      duration: 0.45, hand: .left))
            }
        }
        return Song(title: "\(PianoKey.pitchNames[pc]) \(quality)", composer: "Broken-chord ballad",
                    bpm: 84, notes: notes, showsChordNames: true,
                    key: .make(tonicPC: pc, isMajor: quality == "Major"))
    }

    static let accompEasyAll: [Song]   = (0..<12).map { accompEasy($0) }
    static let accompMediumAll: [Song] = (0..<12).map { accompMedium($0) }
    static let accompHardAll: [Song]   = (0..<12).map { accompHard($0) }

    /// Pop ballad for all scales: every major key, then every minor key.
    static let accompBalladAll: [Song] =
        (0..<12).map { accompBallad($0, quality: "Major", progression: popProgression) }
        + (0..<12).map { accompBallad($0, quality: "Minor", progression: minorPopProgression) }

    // MARK: - Arpeggios (by mood)

    struct Mood {
        let name: String
        let icon: String
        let tonicPC: Int
        let isMajor: Bool
        let progression: [(Int, [Int])]   // (root offset, chord intervals)
    }

    struct ArpeggioMood {
        let name: String
        let icon: String
        let easy: Song
        let medium: Song
        let hard: Song
    }

    private static let moods: [Mood] = [
        Mood(name: "Happy", icon: "sun.max", tonicPC: 0, isMajor: true,
             progression: [(0, [0, 4, 7]), (5, [0, 4, 7]), (7, [0, 4, 7]), (0, [0, 4, 7])]),            // C F G C
        Mood(name: "Sad", icon: "cloud.rain", tonicPC: 9, isMajor: false,
             progression: [(0, [0, 3, 7]), (8, [0, 4, 7]), (3, [0, 4, 7]), (10, [0, 4, 7])]),           // Am F C G
        Mood(name: "Dreamy", icon: "moon.stars", tonicPC: 5, isMajor: true,
             progression: [(0, [0, 4, 7, 11]), (9, [0, 3, 7, 10]), (5, [0, 4, 7, 11]), (7, [0, 4, 7, 10])]), // Fmaj7 Dm7 Bbmaj7 C7
        Mood(name: "Epic", icon: "bolt", tonicPC: 2, isMajor: true,
             progression: [(0, [0, 4, 7]), (7, [0, 4, 7]), (9, [0, 3, 7]), (5, [0, 4, 7])]),            // D A Bm G
        Mood(name: "Mysterious", icon: "theatermasks", tonicPC: 2, isMajor: false,
             progression: [(0, [0, 3, 7]), (5, [0, 3, 7]), (8, [0, 4, 7]), (7, [0, 4, 7])]),            // Dm Gm Bb A
    ]

    /// Up-then-down arpeggio across `octaves`, looped/trimmed to `length` notes.
    private static func arpSequence(tones: [Int], octaves: Int, length: Int) -> [Int] {
        var ascending: [Int] = []
        for o in 0..<octaves { for t in tones { ascending.append(t + 12 * o) } }
        ascending.append(tones[0] + 12 * octaves)
        let updown = ascending + ascending.dropFirst().dropLast().reversed()
        return (0..<length).map { updown[$0 % updown.count] }
    }

    /// Left hand arpeggiates the chord; right hand holds the chord block.
    /// Difficulty scales the left-hand arpeggio (range and speed).
    private static func arpSong(_ m: Mood, level: String, leftOctaves: Int, leftLength: Int,
                                leftStep: Double, leftBase: Int, bpm: Double) -> Song {
        var notes: [SongNote] = []
        for (bar, chord) in m.progression.enumerated() {
            let t = Double(bar) * 4
            // Right hand: chord held for the whole bar.
            let rightRoot = 60 + m.tonicPC + chord.0
            for n in chord.1.map({ rightRoot + $0 }) {
                notes.append(SongNote(note: n, start: t, duration: 3.9, hand: .right))
            }
            // Left hand: flowing broken-chord arpeggio.
            let leftRoot = leftBase + m.tonicPC + chord.0
            for (i, n) in arpSequence(tones: chord.1.map { leftRoot + $0 },
                                      octaves: leftOctaves, length: leftLength).enumerated() {
                notes.append(SongNote(note: n, start: t + Double(i) * leftStep,
                                      duration: leftStep * 0.9, hand: .left))
            }
        }
        return Song(title: "\(m.name) \(level)", composer: "Arpeggio", bpm: bpm, notes: notes,
                    key: .make(tonicPC: m.tonicPC, isMajor: m.isMajor))
    }

    static let arpeggios: [ArpeggioMood] = moods.map { m in
        ArpeggioMood(
            name: m.name, icon: m.icon,
            easy:   arpSong(m, level: "Easy",   leftOctaves: 1, leftLength: 8,  leftStep: 0.5,  leftBase: 48, bpm: 72),
            medium: arpSong(m, level: "Medium", leftOctaves: 2, leftLength: 8,  leftStep: 0.5,  leftBase: 36, bpm: 84),
            hard:   arpSong(m, level: "Hard",   leftOctaves: 2, leftLength: 16, leftStep: 0.25, leftBase: 36, bpm: 96))
    }

    // MARK: - Strumming patterns

    /// Hand-alternation strumming on piano: a "R R L L" style groove where the
    /// right hand strums the chord and the left hand plays a full root-fifth-
    /// octave bass, over I – V – vi – IV. `pattern` is the per-slot hand
    /// ("R", "L", or " " for a rest).
    private static func strumSong(_ pc: Int, level: String, step: Double,
                                  pattern: [Character], bpm: Double) -> Song {
        var notes: [SongNote] = []
        for (bar, chord) in popProgression.enumerated() {
            let t = Double(bar) * 4
            let bassRoot = 36 + pc + chord.0
            let bass = [bassRoot, bassRoot + 7, bassRoot + 12]      // root, fifth, octave
            let voicing = triad(pc, rootOffset: chord.0, intervals: chord.1, base: 60)
            for (i, hand) in pattern.enumerated() {
                let start = t + Double(i) * step
                let group = hand == "R" ? voicing : (hand == "L" ? bass : [])
                for n in group {
                    notes.append(SongNote(note: n, start: start, duration: step * 0.9,
                                          hand: hand == "R" ? .right : .left))
                }
            }
        }
        return Song(title: "\(PianoKey.pitchNames[pc]) Major", composer: "Strumming \(level)",
                    bpm: bpm, notes: notes, showsChordNames: true,
                    key: .make(tonicPC: pc, isMajor: true))
    }

    // Easy: bass / chord alternation (L R L R). Medium: R R L L groove.
    // Hard: driving sixteenth-note "R R L ·" pattern.
    static let strumEasyAll: [Song] = (0..<12).map {
        strumSong($0, level: "Easy", step: 0.5,
                  pattern: ["L", " ", "R", " ", "L", " ", "R", " "], bpm: 80)
    }
    static let strumMediumAll: [Song] = (0..<12).map {
        strumSong($0, level: "Medium", step: 0.5,
                  pattern: ["R", "R", "L", "L", "R", "R", "L", "L"], bpm: 92)
    }
    static let strumHardAll: [Song] = (0..<12).map {
        strumSong($0, level: "Hard", step: 0.25,
                  pattern: ["R", "R", "L", " ", "R", "R", "L", " ",
                            "R", "R", "L", " ", "R", "R", "L", " "], bpm: 104)
    }

    // MARK: - Lookup

    /// Every selectable practice item, for id lookup.
    static var allPlayable: [Song] {
        library + scales + chordDrills
            + patternsEasy + patternsMedium + patternsHard
            + accompEasyAll + accompMediumAll + accompHardAll + accompBalladAll
            + arpeggios.flatMap { [$0.easy, $0.medium, $0.hard] }
            + strumEasyAll + strumMediumAll + strumHardAll
    }

    static func find(id: UUID) -> Song? {
        allPlayable.first { $0.id == id }
    }
}
