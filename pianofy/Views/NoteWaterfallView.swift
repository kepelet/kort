//
//  NoteWaterfallView.swift
//  pianofy
//
//  The Synthesia-style "note highway": notes fall from the top and reach the
//  keyboard (the hit line at the bottom) exactly at their start beat. Drawn
//  with Canvas and aligned to the same KeyboardLayout as the keyboard below.
//

import SwiftUI

struct NoteWaterfallView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        GeometryReader { geo in
            let layout = KeyboardLayout(lowNote: model.lowNote,
                                        highNote: model.highNote,
                                        width: geo.size.width)
            let height = geo.size.height
            let pixelsPerBeat = height / model.lookAheadBeats
            let playhead = model.playhead
            let showLabels = model.showKeyLabels

            Canvas { ctx, size in
                drawLanes(ctx: ctx, size: size, layout: layout)

                for note in model.song.notes {
                    let beatsUntilHit = note.start - playhead
                    // Cull notes that are off-screen.
                    guard note.end - playhead > -0.5,
                          beatsUntilHit < model.lookAheadBeats + 1 else { continue }

                    let yBottom = height - beatsUntilHit * pixelsPerBeat
                    let noteHeight = max(note.duration * pixelsPerBeat - 2, 4)
                    let yTop = yBottom - noteHeight

                    let x = layout.xPosition(of: note.note)
                    let w = layout.width(of: note.note)
                    let rect = CGRect(x: x + 1, y: yTop, width: max(w - 2, 1), height: noteHeight)
                    let shape = Path(roundedRect: rect, cornerRadius: 4)

                    let played = note.start <= playhead
                    ctx.fill(shape, with: .color(color(for: note, played: played)))
                    ctx.stroke(shape, with: .color(.white.opacity(0.35)), lineWidth: 1)

                    // Note name, if the block is big enough to be legible.
                    if showLabels, noteHeight >= 12, rect.width >= 9 {
                        let text = Text(PianoKey.name(for: note.note))
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundColor(.black.opacity(0.75))
                        ctx.draw(text, at: CGPoint(x: rect.midX, y: rect.maxY - 7), anchor: .center)
                    }
                }

                // Big, faint chord name over each falling chord group.
                let chordFont = max(24, min(pixelsPerBeat, 64))
                for chord in model.song.chords where model.song.showsChordNames && chord.notes.count >= 2 {
                    let beatsUntilHit = chord.beat - playhead
                    let dur = chord.notes.map(\.duration).max() ?? 1
                    guard chord.beat + dur - playhead > -0.5,
                          beatsUntilHit < model.lookAheadBeats + 1 else { continue }

                    let yBottom = height - beatsUntilHit * pixelsPerBeat
                    let yTop = yBottom - dur * pixelsPerBeat
                    let centers = chord.notes.map { layout.center(of: $0.note) }
                    let cx = ((centers.min() ?? 0) + (centers.max() ?? 0)) / 2

                    let label = Text(ChordDetector.name(for: chord.noteNumbers))
                        .font(.system(size: chordFont, weight: .heavy, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    ctx.draw(label, at: CGPoint(x: cx, y: (yTop + yBottom) / 2), anchor: .center)
                }

                // Hit line at the keyboard.
                var hit = Path()
                hit.move(to: CGPoint(x: 0, y: height - 1))
                hit.addLine(to: CGPoint(x: size.width, y: height - 1))
                ctx.stroke(hit, with: .color(.white.opacity(0.6)), lineWidth: 2)
            }
            .background(
                LinearGradient(colors: [Color(white: 0.10), Color(white: 0.04)],
                               startPoint: .top, endPoint: .bottom)
            )
        }
    }

    /// Subtle vertical guides behind the black-key lanes for readability.
    private func drawLanes(ctx: GraphicsContext, size: CGSize, layout: KeyboardLayout) {
        for note in layout.lowNote...layout.highNote where PianoKey.isBlack(note) {
            let x = layout.xPosition(of: note)
            let rect = CGRect(x: x, y: 0, width: layout.width(of: note), height: size.height)
            ctx.fill(Path(rect), with: .color(.white.opacity(0.03)))
        }
    }

    private func color(for note: SongNote, played: Bool) -> Color {
        let base: Color = note.hand == .left ? .orange : .cyan
        return played ? base.opacity(0.35) : base
    }
}
