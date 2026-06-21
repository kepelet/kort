//
//  MusicSheetView.swift
//  pianofy
//
//  A real-time running grand staff with professional engraving: clefs, the
//  song's key signature, time signature, barlines, correct enharmonic note
//  placement (accidentals only when they leave the key), ledger lines, stems,
//  flags, and rhythmic note heads (whole/half/quarter/eighth/sixteenth, dotted).
//  Song notes scroll across a fixed "now" line; live played notes show green.
//

import SwiftUI

struct MusicSheetView: View {
    @Environment(AppModel.self) private var model

    private let trebleLines = [30, 32, 34, 36, 38]   // E4 G4 B4 D5 F5
    private let bassLines   = [18, 20, 22, 24, 26]   // G2 B2 D3 F3 A3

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
            let beatsPerBar = model.song.beatsPerBar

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
                let accGlyph = key.usesFlats ? "\u{266D}" : "\u{266F}"
                var sigX = 44.0
                for letter in order where key.accidentalByLetter[letter] != 0 {
                    for clefDia in [posMap[letter]!, posMap[letter]! - 14] {
                        ctx.draw(Text(accGlyph).font(.system(size: lineGap * 2.0)).foregroundColor(.white.opacity(0.75)),
                                 at: CGPoint(x: sigX, y: y(clefDia)), anchor: .center)
                    }
                    sigX += lineGap * 1.15
                }

                // Time signature.
                let timeX = sigX + lineGap * 1.3
                for (numDia, denDia) in [(36, 32), (24, 20)] {
                    ctx.draw(Text("\(beatsPerBar)").font(.system(size: lineGap * 2.1, weight: .bold))
                                .foregroundColor(.white.opacity(0.8)),
                             at: CGPoint(x: timeX, y: y(numDia)), anchor: .center)
                    ctx.draw(Text("4").font(.system(size: lineGap * 2.1, weight: .bold))
                                .foregroundColor(.white.opacity(0.8)),
                             at: CGPoint(x: timeX, y: y(denDia)), anchor: .center)
                }

                let notesStart = timeX + lineGap * 1.8
                let nowX = max(notesStart + 14, size.width * 0.26)
                let ppb = (size.width - nowX) / 5.0
                let noteW = lineGap * 0.72
                let noteH = lineGap * 0.58

                // Barlines.
                let bpb = Double(beatsPerBar)
                let leftBeat = playhead - Double(nowX - notesStart) / Double(ppb)
                var bar = max(0, Int(floor(leftBeat / bpb)))
                while true {
                    let x = nowX + CGFloat(Double(bar) * bpb - playhead) * ppb
                    if x > size.width { break }
                    if x >= notesStart {
                        var bl = Path()
                        bl.move(to: CGPoint(x: x, y: y(38)))
                        bl.addLine(to: CGPoint(x: x, y: y(18)))
                        ctx.stroke(bl, with: .color(.white.opacity(0.18)), lineWidth: 1)
                    }
                    bar += 1
                    if bar > 100_000 { break }
                }

                func draw(note: Int, duration: Double, at x: CGFloat, color: Color) {
                    let place = key.placement(for: note)
                    let cy = y(place.diatonic)
                    let v = noteValue(duration)

                    for ld in ledgerDias(dia: place.diatonic, isTreble: note >= 60) {
                        var p = Path()
                        p.move(to: CGPoint(x: x - noteW, y: y(ld)))
                        p.addLine(to: CGPoint(x: x + noteW, y: y(ld)))
                        ctx.stroke(p, with: .color(.white.opacity(0.4)), lineWidth: 1)
                    }

                    // Stem + flags.
                    let up = place.diatonic < (note >= 60 ? 34 : 22)
                    if v.stem {
                        let sx = up ? x + noteW / 2 : x - noteW / 2
                        let endY = up ? cy - lineGap * 3.2 : cy + lineGap * 3.2
                        var stem = Path()
                        stem.move(to: CGPoint(x: sx, y: cy))
                        stem.addLine(to: CGPoint(x: sx, y: endY))
                        ctx.stroke(stem, with: .color(color), lineWidth: 1.5)
                        for f in 0..<v.flags {
                            let fy = endY + CGFloat(f) * lineGap * 0.8 * (up ? 1 : -1)
                            var flag = Path()
                            flag.move(to: CGPoint(x: sx, y: fy))
                            flag.addQuadCurve(
                                to: CGPoint(x: sx + lineGap * 0.9, y: fy + (up ? lineGap * 1.3 : -lineGap * 1.3)),
                                control: CGPoint(x: sx + lineGap * 1.0, y: fy + (up ? lineGap * 0.2 : -lineGap * 0.2)))
                            ctx.stroke(flag, with: .color(color), lineWidth: 1.5)
                        }
                    }

                    // Note head (filled or hollow).
                    let rect = CGRect(x: x - noteW / 2, y: cy - noteH / 2, width: noteW, height: noteH)
                    if v.filled {
                        ctx.fill(Path(ellipseIn: rect), with: .color(color))
                    } else {
                        ctx.stroke(Path(ellipseIn: rect), with: .color(color), lineWidth: lineGap * 0.16)
                    }

                    // Augmentation dot.
                    if v.dotted {
                        let r = lineGap * 0.17
                        ctx.fill(Path(ellipseIn: CGRect(x: x + noteW * 0.75, y: cy - r, width: r * 2, height: r * 2)),
                                 with: .color(color))
                    }

                    // Accidental (only when outside the key signature).
                    if let g = place.glyph {
                        let sym = g > 0 ? "\u{266F}" : (g < 0 ? "\u{266D}" : "\u{266E}")
                        ctx.draw(Text(sym).font(.system(size: lineGap * 1.7)).foregroundColor(color),
                                 at: CGPoint(x: x - noteW * 1.5, y: cy), anchor: .center)
                    }
                }

                // Scrolling song notes.
                if showSong {
                    for n in songNotes {
                        let x = nowX + CGFloat(n.start - playhead) * ppb
                        guard x > nowX - noteW * 4, x < size.width + noteW else { continue }
                        let base: Color = n.hand == .left ? .orange : .cyan
                        draw(note: n.note, duration: n.duration, at: x,
                             color: n.start <= playhead ? base.opacity(0.4) : base)
                    }
                }

                // Now line.
                var nl = Path()
                nl.move(to: CGPoint(x: nowX, y: y(42)))
                nl.addLine(to: CGPoint(x: nowX, y: y(14)))
                ctx.stroke(nl, with: .color(.white.opacity(0.55)), lineWidth: 1.5)

                // Live played notes on the now line (shown as quarter notes).
                for n in active { draw(note: n, duration: 1, at: nowX, color: .green) }
            }
            .background(Color(white: 0.06))
        }
    }

    // MARK: - Helpers

    /// Nearest standard note value: (filled head, has stem, flag count, dotted).
    private func noteValue(_ d: Double) -> (filled: Bool, stem: Bool, flags: Int, dotted: Bool) {
        let table: [(value: Double, filled: Bool, stem: Bool, flags: Int, dotted: Bool)] = [
            (4.0,  false, false, 0, false),   // whole
            (3.0,  false, true,  0, true),    // dotted half
            (2.0,  false, true,  0, false),   // half
            (1.5,  true,  true,  0, true),    // dotted quarter
            (1.0,  true,  true,  0, false),   // quarter
            (0.75, true,  true,  1, true),    // dotted eighth
            (0.5,  true,  true,  1, false),   // eighth
            (0.25, true,  true,  2, false),   // sixteenth
        ]
        let best = table.min { abs($0.value - d) < abs($1.value - d) }!
        return (best.filled, best.stem, best.flags, best.dotted)
    }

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
