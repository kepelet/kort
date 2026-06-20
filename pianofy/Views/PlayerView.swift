//
//  PlayerView.swift
//  pianofy
//
//  Combines the falling-note waterfall and the keyboard with a transport bar.
//

import SwiftUI

struct PlayerView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        VStack(spacing: 0) {
            transportBar

            if model.mode == .freePlay {
                freePlayBanner
            } else {
                NoteWaterfallView()
            }

            PianoKeyboardView()
                .frame(height: 160)
        }
        .background(.black)
        .navigationTitle(model.song.title)
    }

    @ViewBuilder
    private var transportBar: some View {
        @Bindable var model = model

        HStack(spacing: 16) {
            Button {
                model.togglePlay()
            } label: {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: 28)
            }
            .disabled(model.mode == .freePlay)
            .keyboardShortcut(.space, modifiers: [])

            Button {
                model.stop()
            } label: {
                Image(systemName: "stop.fill")
            }
            .disabled(model.mode == .freePlay)

            Picker("Mode", selection: $model.mode) {
                ForEach(PlayMode.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .onChange(of: model.mode) { _, _ in model.stop() }

            Spacer()

            Toggle(isOn: $model.showKeyLabels) {
                Label("Labels", systemImage: "textformat.size")
            }
            .toggleStyle(.button)
            .help("Show note names on the keys")

            HStack(spacing: 6) {
                Image(systemName: "gauge.with.dots.needle.50percent")
                Slider(value: $model.tempoScale, in: 0.25...1.5)
                    .frame(width: 120)
                Text("\(Int(model.tempoScale * 100))%")
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
            }

            Label(midiStatus,
                  systemImage: model.connectedSources > 0 ? "pianokeys" : "pianokeys.inverse")
                .foregroundStyle(model.connectedSources > 0 ? .green : .secondary)
                .font(.caption)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private var midiStatus: String {
        let n = model.connectedSources
        return n > 0 ? "\(n) MIDI in" : "No MIDI"
    }

    private var freePlayBanner: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.10), Color(white: 0.04)],
                           startPoint: .top, endPoint: .bottom)
            VStack(spacing: 8) {
                Image(systemName: "hand.draw")
                    .font(.system(size: 40))
                    .foregroundStyle(.secondary)
                Text("Free Play")
                    .font(.title2.bold())
                Text("Play the keys below with your mouse or a connected MIDI controller.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
