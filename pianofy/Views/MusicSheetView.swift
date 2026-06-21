//
//  MusicSheetView.swift
//  pianofy
//
//  A real-time running grand staff. Song notes scroll right-to-left and cross a
//  fixed "now" line in time with the playhead; live played notes appear on the
//  line in green. Pitches are placed by their diatonic (letter) position with
//  accidentals and ledger lines, so it reads like real notation.
//

import SwiftUI

struct MusicSheetView: View {
    @Environment(AppModel.self) private var model

    // Staff line positions as diatonic indices (octave*7 + letter, C=0…B=6).
    private let trebleLines = [30, 32, 34, 36, 38]   // E4 G4 B4 D5 F5
    private let bassLines   = [18, 20, 22, 24, 26]   // G2 B2 D3 F3 A3

    var body: some View {
        GeometryReader { geo in
            let playhead = model.playhead
            let songNotes = model.song.notes
            let active = model.activeNotes
            let showSong = model.mode != .freePlay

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

                // Clefs (Unicode musical symbols).
                ctx.draw(Text("\u{1D11E}").font(.system(size: lineGap * 7)).foregroundColor(.white.opacity(0.65)),
                         at: CGPoint(x: 24, y: y(32)), anchor: .center)
                ctx.draw(Text("\u{1D122}").font(.system(size: lineGap * 4.2)).foregroundColor(.white.opacity(0.65)),
                         at: CGPoint(x: 24, y: y(23)), anchor: .center)

                let nowX = max(64, size.width * 0.22)
                let ppb = (size.width - nowX) / 5.0     // ~5 beats of look-ahead
                let noteW = lineGap * 0.72
                let noteH = lineGap * 0.58

                func drawHead(at x: CGFloat, note: Int, color: Color) {
                    let dia = diatonic(note)
                    let cy = y(dia)
                    for ld in ledgerDias(dia: dia, isTreble: note >= 60) {
                        var p = Path()
                        p.move(to: CGPoint(x: x - noteW, y: y(ld)))
                        p.addLine(to: CGPoint(x: x + noteW, y: y(ld)))
                        ctx.stroke(p, with: .color(.white.opacity(0.4)), lineWidth: 1)
                    }
                    let rect = CGRect(x: x - noteW / 2, y: cy - noteH / 2, width: noteW, height: noteH)
                    ctx.fill(Path(ellipseIn: rect), with: .color(color))
                    if isSharp(note) {
                        ctx.draw(Text("\u{266F}").font(.system(size: lineGap * 1.6)).foregroundColor(color),
                                 at: CGPoint(x: x - noteW * 1.4, y: cy), anchor: .center)
                    }
                }

                // Scrolling song notes.
                if showSong {
                    for n in songNotes {
                        let x = nowX + CGFloat(n.start - playhead) * ppb
                        guard x > -noteW, x < size.width + noteW else { continue }
                        let base: Color = n.hand == .left ? .orange : .cyan
                        drawHead(at: x, note: n.note, color: n.start <= playhead ? base.opacity(0.4) : base)
                    }
                }

                // Now line.
                var nl = Path()
                nl.move(to: CGPoint(x: nowX, y: y(42)))
                nl.addLine(to: CGPoint(x: nowX, y: y(14)))
                ctx.stroke(nl, with: .color(.white.opacity(0.55)), lineWidth: 1.5)

                // Live played notes sit on the now line.
                for n in active {
                    drawHead(at: nowX, note: n, color: .green)
                }
            }
            .background(Color(white: 0.06))
        }
    }

    // MARK: - Pitch → notation helpers

    /// Diatonic index: octave*7 + letter (C=0…B=6); sharps share the lower letter.
    private func diatonic(_ note: Int) -> Int {
        let pc = ((note % 12) + 12) % 12
        let letterByPC = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]
        return (note / 12 - 1) * 7 + letterByPC[pc]
    }

    private func isSharp(_ note: Int) -> Bool {
        [1, 3, 6, 8, 10].contains(((note % 12) + 12) % 12)
    }

    /// Diatonic positions that need a ledger line for a note off its staff.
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
