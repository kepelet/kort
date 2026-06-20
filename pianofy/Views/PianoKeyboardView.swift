//
//  PianoKeyboardView.swift
//  pianofy
//
//  A rendered, mouse/trackpad-playable piano. White keys are tiled in an
//  HStack (reliable hit-testing); black keys are positioned on top. Keys
//  light up when sounding (green) or when the practice gate wants them (blue).
//

import SwiftUI

struct PianoKeyboardView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        GeometryReader { geo in
            let layout = KeyboardLayout(lowNote: model.lowNote,
                                        highNote: model.highNote,
                                        width: geo.size.width)
            let blackNotes = (model.lowNote...model.highNote).filter { PianoKey.isBlack($0) }
            let h = geo.size.height

            ZStack(alignment: .topLeading) {
                // White keys tile the full width.
                HStack(spacing: 0) {
                    ForEach(layout.whiteNotes, id: \.self) { note in
                        whiteKey(note)
                    }
                }

                // Black keys float on top, centred on the gaps.
                ForEach(blackNotes, id: \.self) { note in
                    blackKey(note)
                        .frame(width: layout.blackKeyWidth, height: h * 0.6)
                        .position(x: layout.center(of: note), y: h * 0.3)
                }
            }
        }
        .frame(minHeight: 120)
        .background(.black)
    }

    // MARK: - Key views

    private func whiteKey(_ note: Int) -> some View {
        let active = model.activeNotes.contains(note)
        let required = model.requiredNotes.contains(note)
        return RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(fill(isBlack: false, active: active, required: required))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(.black.opacity(0.25), lineWidth: 0.5)
            )
            .overlay(alignment: .bottom) { label(note, isBlack: false) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 0.5)
            .shadow(color: required ? .blue.opacity(0.8) : .clear, radius: 8)
            .contentShape(Rectangle())
            .gesture(keyGesture(note))
    }

    private func blackKey(_ note: Int) -> some View {
        let active = model.activeNotes.contains(note)
        let required = model.requiredNotes.contains(note)
        return RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(fill(isBlack: true, active: active, required: required))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(.black.opacity(0.5), lineWidth: 0.5)
            )
            .overlay(alignment: .bottom) { label(note, isBlack: true) }
            .shadow(color: required ? .blue.opacity(0.9) : .black.opacity(0.5), radius: required ? 8 : 2)
            .contentShape(Rectangle())
            .gesture(keyGesture(note))
    }

    @ViewBuilder
    private func label(_ note: Int, isBlack: Bool) -> some View {
        if model.showKeyLabels {
            Text(PianoKey.name(for: note))
                .font(.system(size: 9, weight: .medium))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                // Explicit colors: the app runs in dark mode, where `.secondary`
                // would be near-white and invisible on white keys.
                .foregroundStyle(isBlack ? Color.white.opacity(0.85) : Color.black.opacity(0.7))
                .padding(.horizontal, 1)
                .padding(.bottom, isBlack ? 3 : 5)
        }
    }

    // MARK: - Interaction

    /// Press on mouse/touch down, release on up — like a real key.
    private func keyGesture(_ note: Int) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in model.press(note, isUser: true) }
            .onEnded { _ in model.release(note, isUser: true) }
    }

    private func fill(isBlack: Bool, active: Bool, required: Bool) -> Color {
        if active { return .green }
        if required { return .blue }
        return isBlack ? Color(white: 0.12) : .white
    }
}
