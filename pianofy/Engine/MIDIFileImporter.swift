//
//  MIDIFileImporter.swift
//  pianofy
//
//  Minimal Standard MIDI File (.mid) parser → Song. Handles format 0/1 files
//  with PPQ (ticks-per-quarter) division, note on/off pairing, running status,
//  and the tempo meta event. Hands are split at middle C for display.
//

import Foundation

enum MIDIFileImporter {
    static func song(from url: URL) -> Song? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return song(from: data, title: url.deletingPathExtension().lastPathComponent)
    }

    static func song(from data: Data, title: String) -> Song? {
        let bytes = [UInt8](data)
        var pos = 0

        func read16() -> Int? {
            guard pos + 2 <= bytes.count else { return nil }
            defer { pos += 2 }
            return (Int(bytes[pos]) << 8) | Int(bytes[pos + 1])
        }
        func read32() -> Int? {
            guard pos + 4 <= bytes.count else { return nil }
            defer { pos += 4 }
            return (Int(bytes[pos]) << 24) | (Int(bytes[pos + 1]) << 16)
                 | (Int(bytes[pos + 2]) << 8) | Int(bytes[pos + 3])
        }
        func tag() -> String? {
            guard pos + 4 <= bytes.count else { return nil }
            defer { pos += 4 }
            return String(bytes: bytes[pos..<pos + 4], encoding: .ascii)
        }

        guard tag() == "MThd", read32() != nil, read16() != nil,             // header len, format
              let ntracks = read16(), let division = read16(), division > 0   // PPQ only
        else { return nil }
        let ticksPerQuarter = Double(division)

        var tempo = 500_000   // microseconds per quarter (120 bpm default)
        var notes: [SongNote] = []

        for _ in 0..<ntracks {
            guard tag() == "MTrk", let length = read32() else { break }
            let trackEnd = min(pos + length, bytes.count)
            var absTick = 0
            var running: UInt8 = 0
            var pending: [Int: Int] = [:]   // note -> start tick

            func readVLQ() -> Int {
                var value = 0
                while pos < trackEnd {
                    let b = bytes[pos]; pos += 1
                    value = (value << 7) | Int(b & 0x7F)
                    if b & 0x80 == 0 { break }
                }
                return value
            }

            while pos < trackEnd {
                absTick += readVLQ()
                guard pos < trackEnd else { break }

                var status = bytes[pos]
                if status & 0x80 != 0 { pos += 1; running = status } else { status = running }

                switch status & 0xF0 {
                case 0x90:   // note on
                    guard pos + 1 < trackEnd else { pos = trackEnd; break }
                    let note = Int(bytes[pos]), velocity = Int(bytes[pos + 1]); pos += 2
                    if velocity > 0 { pending[note] = absTick }
                    else { close(note, absTick, &pending, &notes, ticksPerQuarter) }
                case 0x80:   // note off
                    guard pos + 1 < trackEnd else { pos = trackEnd; break }
                    let note = Int(bytes[pos]); pos += 2
                    close(note, absTick, &pending, &notes, ticksPerQuarter)
                case 0xA0, 0xB0, 0xE0:
                    pos += 2
                case 0xC0, 0xD0:
                    pos += 1
                default:
                    if status == 0xFF {                       // meta
                        guard pos < trackEnd else { break }
                        let type = bytes[pos]; pos += 1
                        let len = readVLQ()
                        if type == 0x51, len == 3, pos + 3 <= trackEnd {
                            tempo = (Int(bytes[pos]) << 16) | (Int(bytes[pos + 1]) << 8) | Int(bytes[pos + 2])
                        }
                        pos += len
                    } else if status == 0xF0 || status == 0xF7 {  // sysex
                        pos += readVLQ()
                    } else {
                        pos = trackEnd                          // unknown — bail this track
                    }
                }
            }
            pos = trackEnd
        }

        guard !notes.isEmpty else { return nil }
        let minStart = notes.map(\.start).min() ?? 0
        let aligned = notes.map {
            SongNote(note: $0.note, start: $0.start - minStart, duration: $0.duration, hand: $0.hand)
        }
        return Song(title: title, composer: "Imported MIDI",
                    bpm: 60_000_000.0 / Double(tempo), notes: aligned)
    }

    private static func close(_ note: Int, _ endTick: Int, _ pending: inout [Int: Int],
                              _ notes: inout [SongNote], _ tpq: Double) {
        guard let startTick = pending[note] else { return }
        pending[note] = nil
        let start = Double(startTick) / tpq
        let duration = max(Double(endTick - startTick) / tpq, 0.05)
        notes.append(SongNote(note: note, start: start, duration: duration,
                              hand: note < 60 ? .left : .right))
    }
}
