//
//  PlayerView.swift
//  kort
//
//  Combines the falling-note waterfall and the keyboard with a transport bar.
//  The waterfall and keyboard share one horizontal ScrollView so they stay
//  aligned, and the keyboard can be zoomed (trackpad pinch) and resized.
//

import SwiftUI

struct PlayerView: View {
    @Environment(AppModel.self) private var model

    // Values captured at the start of a gesture so it scales smoothly.
    @State private var committedZoom: Double = 1
    @State private var committedHeight: Double = 160

    private let handleHeight: CGFloat = 14

    var body: some View {
        @Bindable var model = model

        VStack(spacing: 0) {
            transportBar

            if model.showSheet {
                MusicSheetView()
                    .frame(height: 170)
                    .overlay(alignment: .topLeading) {
                        Text("Sheet")
                            .font(.caption2).foregroundStyle(.secondary)
                            .padding(4)
                    }
                Divider()
            }

            GeometryReader { geo in
                let baseWidth = geo.size.width
                let contentWidth = max(baseWidth, baseWidth * model.widthZoom)
                let keyH = model.keyHeight
                let waterfallH = max(geo.size.height - keyH - handleHeight, 80)

                ScrollView(.horizontal, showsIndicators: true) {
                    VStack(spacing: 0) {
                        Group {
                            if model.mode == .freePlay {
                                freePlayBanner
                            } else {
                                NoteWaterfallView()
                            }
                        }
                        .frame(width: contentWidth, height: waterfallH)

                        heightHandle
                            .frame(width: contentWidth, height: handleHeight)

                        PianoKeyboardView()
                            .frame(width: contentWidth, height: keyH)
                    }
                }
                .scrollDisabled(model.widthZoom <= 1.0001)
                .gesture(zoomGesture)
                .overlay(alignment: .topLeading) { chordBadge }
            }
        }
        .background(.black)
        .navigationTitle(model.mode == .freePlay ? "Free Play" : model.song.title)
    }

    // MARK: - Gestures

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                model.widthZoom = min(max(committedZoom * value.magnification, 1), 6)
            }
            .onEnded { _ in committedZoom = model.widthZoom }
    }

    /// A grabber bar between the waterfall and keyboard; drag vertically to
    /// resize the keyboard.
    private var heightHandle: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            Capsule().fill(.secondary).frame(width: 44, height: 4)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .onChanged { value in
                    model.keyHeight = min(max(committedHeight - value.translation.height, 80), 420)
                }
                .onEnded { _ in committedHeight = model.keyHeight }
        )
        .help("Drag to resize the keyboard")
    }

    /// Live chord-detection badge, fixed at the top-left (does not scroll).
    @ViewBuilder
    private var chordBadge: some View {
        if !model.detectedChord.isEmpty {
            Text(model.detectedChord)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.15), lineWidth: 1))
                .padding(12)
        }
    }

    // MARK: - Transport bar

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

            Toggle(isOn: $model.loopEnabled) {
                Image(systemName: "repeat")
            }
            .toggleStyle(.button)
            .disabled(model.mode == .freePlay)
            .help("Loop the practice until you press stop")

            Picker("Mode", selection: $model.mode) {
                ForEach(PlayMode.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .onChange(of: model.mode) { _, _ in model.stop() }

            Spacer()

            Toggle(isOn: $model.showSheet) {
                Label("Sheet", systemImage: "music.note.list")
            }
            .toggleStyle(.button)
            .help("Show or hide the running music sheet")

            Toggle(isOn: $model.showKeyLabels) {
                Label("Labels", systemImage: "textformat.size")
            }
            .toggleStyle(.button)
            .help("Show note names on the keys")

            Button {
                model.resetLayout()
                committedZoom = 1
                committedHeight = 160
            } label: {
                Label("\(Int(model.widthZoom * 100))%", systemImage: "arrow.counterclockwise")
            }
            .help("Reset keyboard zoom and height (pinch to zoom)")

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
