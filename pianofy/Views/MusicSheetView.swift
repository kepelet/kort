//
//  MusicSheetView.swift
//  pianofy
//
//  A real-time running grand staff with professional spelling: clefs, the
//  song's key signature, correct enharmonic note placement (accidentals only
//  when they leave the key), ledger lines, and stems. Song notes scroll across
//  a fixed "now" line in time with the playhead; live played notes show green.
//

import SwiftUI

struct MusicSheetView: View {
    @Environment(AppModel.self) private var model

    private let trebleLines = [30, 32, 34, 36, 38]   // E4 G4 B4 D5 F5
    private let bassLines   = [18, 20, 22, 24, 26]   // G2 B2 D3 F3 A3

    // Canonical key-signature order and staff positions (treble; bass = −14).
    private let sharpOrder = [3, 0, 4, 1, 5, 2, 6]   // F C G D A E B
    private let flatOrder  = [6, 2, 5, 1, 4, 3, 0]   // B E A D G C F
    private let sharpDia: [Int: Int] = [3: 38, 0: 35, 4: 40, 1: 36, 5: 33, 2: 37, 6: 34]
    private let flatDia:  [Int: Int] = [6: 34, 2: 37, 5: 33, 1: 36, 4: 32, 3: 35, 0: 31]

    var body: some View {
        GeometryReader { geo in
            let playhead = model.playhead
            let songNotes = model.song.notes
            let active = model.activeNotes
            let showSong = model.mode != .freePlay
            let key = model.song.key ?? .cMajor

            Canvas { ctx, size in
                let lineGap = size.height / 16
                let centerY = size.height / 2
                func y(_ dia: Int) -> CGFloat { centerY - CGFloat(dia - 28) * (lineGap / 2) }

                // Staff lines.
                for dia in trebleLines + bassLines {
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: y(dia)))
                    path.addLine(to: CGPoint(x: size.width, y: y(dia)))
                    ctx.stroke(path, with: .color(.white.opacity(0.22)), lineWidth: 1)
                }

                // Clefs.
                ctx.draw(Text("\u{1D11E}").font(.system(size: lineGap * 7)).foregroundColor(.white.opacity(0.7)),
                         at: CGPoint(x: 24, y: y(32)), anchor: .center)
                ctx.draw(Text("\u{1D122}").font(.system(size: lineGap * 4.2)).foregroundColor(.white.opacity(0.7)),
                         at: CGPoint(x: 24, y: y(23)), anchor: .center)

                // Key signature.
                let order = key.usesFlats ? flatOrder : sharpOrder
                let posMap = key.usesFlats ? flatDia : sharpDia
                let glyph = key.usesFlats ? "\u{266D}" : "\u{266F}"
                var sigX = 44.0
                for letter in order where key.accidentalByLetter[letter] != 0 {
                    for clefDia in [posMap[letter]!, posMap[letter]! - 14] {
                        ctx.draw(Text(glyph).font(.system(size: lineGap * 2.0)).foregroundColor(.white.opacity(0.75)),
                                 at: CGPoint(x: sigX, y: y(clefDia)), anchor: .center)
                    }
                    sigX += lineGap * 1.15
                }

                let nowX = max(sigX + 24, size.width * 0.24)
                let ppb = (size.width - nowX) / 5.0
                let noteW = lineGap * 0.72
                let noteH = lineGap * 0.58

                func draw(note: Int, at x: CGFloat, color: Color) {
                    let place = key.placement(for: note)
                    let cy = y(place.diatonic)

                    // Ledger lines.
                    for ld in ledgerDias(dia: place.diatonic, isTreble: note >= 60) {
                        var p = Path()
                        p.move(to: CGPoint(x: x - noteW, y: y(ld)))
                        p.addLine(to: CGPoint(x: x + noteW, y: y(ld)))
                        ctx.stroke(p, with: .color(.white.opacity(0.4)), lineWidth: 1)
                    }

                    // Stem: up if below the staff middle line, else down.
                    let middle = note >= 60 ? 34 : 22
                    let up = place.diatonic < middle
                    let stemLen = lineGap * 3.2
                    var stem = Path()
                    if up {
                        stem.move(to: CGPoint(x: x + noteW / 2, y: cy))
                        stem.addLine(to: CGPoint(x: x + noteW / 2, y: cy - stemLen))
                    } else {
                        stem.move(to: CGPoint(x: x - noteW / 2, y: cy))
                        stem.addLine(to: CGPoint(x: x - noteW / 2, y: cy + stemLen))
                    }
                    ctx.stroke(stem, with: .color(color), lineWidth: 1.4)

                    // Note head.
                    let rect = CGRect(x: x - noteW / 2, y: cy - noteH / 2, width: noteW, height: noteH)
                    ctx.fill(Path(ellipseIn: rect), with: .color(color))

                    // Accidental (only when not covered by the key signature).
                    if let g = place.glyph {
                        let sym = g > 0 ? "\u{266F}" : (g < 0 ? "\u{266D}" : "\u{266E}")
                        ctx.draw(Text(sym).font(.system(size: lineGap * 1.7)).foregroundColor(color),
                                 at: CGPoint(x: x - noteW * 1.45, y: cy), anchor: .center)
                    }
                }

                // Scrolling song notes.
                if showSong {
                    for n in songNotes {
                        let x = nowX + CGFloat(n.start - playhead) * ppb
                        guard x > nowX - noteW * 4, x < size.width + noteW else { continue }
                        let base: Color = n.hand == .left ? .orange : .cyan
                        draw(note: n.note, at: x, color: n.start <= playhead ? base.opacity(0.4) : base)
                    }
                }

                // Now line.
                var nl = Path()
                nl.move(to: CGPoint(x: nowX, y: y(42)))
                nl.addLine(to: CGPoint(x: nowX, y: y(14)))
                ctx.stroke(nl, with: .color(.white.opacity(0.55)), lineWidth: 1.5)

                // Live played notes on the now line.
                for n in active { draw(note: n, at: nowX, color: .green) }
            }
            .background(Color(white: 0.06))
        }
    }

    /// Diatonic positions needing a ledger line for a note off its staff.
    private func ledgerDias(dia: Int, isTreble: Bool) -> [Int] {
        var result: [Int] = []
        if isTreble {
            if dia > 38 { var d = 40; while d <= dia { result.append(d); d += 2 } }
            if dia < 30 { var d = 28; while d >= dia { result.append(d); d -= 2 } }
        } else {
            if dia > 26 { var d = 28; while d <= dia { result.append(d); d += 2 } }
            if dia < 18 { var d = 16; while d >= dia { result.append(d); d -= 2 } }
        }
        return result
    }
}
