//
//  ContentView.swift
//  pianofy
//
//  Home: a sidebar of songs + Free Play, with the player on the right.
//

import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: Selection? = .song(Song.library.first!.id)
    @State private var scalesExpanded = false
    @State private var chordsExpanded = false

    enum Selection: Hashable {
        case song(UUID)
        case freePlay
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Songs") {
                    ForEach(Song.library) { song in
                        Label(song.title, systemImage: "music.note")
                            .tag(Selection.song(song.id))
                    }
                }
                Section("Practice") {
                    Label("Free Play", systemImage: "pianokeys")
                        .tag(Selection.freePlay)

                    DisclosureGroup(isExpanded: $scalesExpanded) {
                        ForEach(Song.scales) { scale in
                            Label(scale.title, systemImage: "music.quarternote.3")
                                .tag(Selection.song(scale.id))
                        }
                    } label: {
                        Label("Scales", systemImage: "folder")
                    }

                    DisclosureGroup(isExpanded: $chordsExpanded) {
                        ForEach(Song.chordDrills) { drill in
                            Label(drill.title, systemImage: "square.stack.3d.up")
                                .tag(Selection.song(drill.id))
                        }
                    } label: {
                        Label("Chords", systemImage: "folder")
                    }
                }
            }
            .navigationTitle("Pianofy")
            .frame(minWidth: 200)
        } detail: {
            PlayerView()
                .frame(minWidth: 640, minHeight: 480)
        }
        .onChange(of: selection) { _, newValue in apply(newValue) }
        .onAppear { apply(selection) }
    }

    private func apply(_ selection: Selection?) {
        switch selection {
        case .song(let id):
            if let song = Song.library.first(where: { $0.id == id })
                ?? Song.scales.first(where: { $0.id == id })
                ?? Song.chordDrills.first(where: { $0.id == id }) {
                model.mode = .practice
                model.loadSong(song)
            }
        case .freePlay:
            model.mode = .freePlay
            model.stop()
        case nil:
            break
        }
    }
}

#Preview {
    ContentView()
        .environment(AppModel())
}
