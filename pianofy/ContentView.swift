//
//  ContentView.swift
//  pianofy
//
//  Home: a sidebar of songs + practice material, with the player on the right.
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: Selection? = .song(Song.library.first!.id)
    @State private var scalesExpanded = false
    @State private var chordsExpanded = false
    @State private var patternsExpanded = false
    @State private var accompExpanded = false
    @State private var arpExpanded = false
    @State private var strumExpanded = false
    @State private var showImporter = false

    enum Selection: Hashable {
        case song(UUID)
        case freePlay
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                songsSection
                if !model.importedSongs.isEmpty { importedSection }
                practiceSection
            }
            .navigationTitle("Pianofy")
            .frame(minWidth: 220)
            .toolbar {
                Button("Load MIDI", systemImage: "square.and.arrow.down") { showImporter = true }
            }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [.midi], allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first,
                   let song = model.importMIDI(from: url) {
                    selection = .song(song.id)
                }
            }
        } detail: {
            PlayerView()
                .frame(minWidth: 640, minHeight: 480)
        }
        .onChange(of: selection) { _, newValue in apply(newValue) }
        .onAppear { apply(selection) }
    }

    // MARK: - Sidebar sections

    private var songsSection: some View {
        Section("Songs") {
            ForEach(Song.library) { song in
                Label(song.title, systemImage: "music.note")
                    .tag(Selection.song(song.id))
            }
        }
    }

    private var importedSection: some View {
        Section("Imported") {
            ForEach(model.importedSongs) { song in
                Label(song.title, systemImage: "doc.badge.plus")
                    .tag(Selection.song(song.id))
            }
        }
    }

    private var practiceSection: some View {
        Section("Practice") {
            Label("Free Play", systemImage: "pianokeys")
                .tag(Selection.freePlay)

            folder("Scales", isExpanded: $scalesExpanded, songs: Song.scales, icon: "music.quarternote.3")
            folder("Chords", isExpanded: $chordsExpanded, songs: Song.chordDrills, icon: "square.stack.3d.up")
            patternsFolder
            accompanimentFolder
            arpeggiosFolder
            strummingFolder
        }
    }

    private var strummingFolder: some View {
        DisclosureGroup(isExpanded: $strumExpanded) {
            subfolder("Easy", songs: Song.strumEasyAll, icon: "1.circle")
            subfolder("Medium", songs: Song.strumMediumAll, icon: "2.circle")
            subfolder("Hard", songs: Song.strumHardAll, icon: "3.circle")
        } label: {
            Label("Strumming", systemImage: "folder")
        }
    }

    private var arpeggiosFolder: some View {
        DisclosureGroup(isExpanded: $arpExpanded) {
            ForEach(Song.arpeggios, id: \.name) { mood in
                arpMoodFolder(mood)
            }
        } label: {
            Label("Arpeggios", systemImage: "folder")
        }
    }

    private func arpMoodFolder(_ mood: Song.ArpeggioMood) -> some View {
        DisclosureGroup {
            Label("Easy", systemImage: "1.circle").tag(Selection.song(mood.easy.id))
            Label("Medium", systemImage: "2.circle").tag(Selection.song(mood.medium.id))
            Label("Hard", systemImage: "3.circle").tag(Selection.song(mood.hard.id))
        } label: {
            Label(mood.name, systemImage: mood.icon)
        }
    }

    private var accompanimentFolder: some View {
        DisclosureGroup(isExpanded: $accompExpanded) {
            subfolder("Easy", songs: Song.accompEasyAll, icon: "1.circle")
            subfolder("Medium", songs: Song.accompMediumAll, icon: "2.circle")
            subfolder("Hard", songs: Song.accompHardAll, icon: "3.circle")
            subfolder("Pop Ballad (both hands)", songs: Song.accompBalladAll, icon: "heart")
        } label: {
            Label("Accompaniment", systemImage: "folder")
        }
    }

    private var patternsFolder: some View {
        DisclosureGroup(isExpanded: $patternsExpanded) {
            subfolder("Easy", songs: Song.patternsEasy, icon: "1.circle")
            subfolder("Medium", songs: Song.patternsMedium, icon: "2.circle")
            subfolder("Hard", songs: Song.patternsHard, icon: "3.circle")
        } label: {
            Label("Patterns", systemImage: "folder")
        }
    }

    // MARK: - Reusable folders

    private func folder(_ title: String, isExpanded: Binding<Bool>,
                        songs: [Song], icon: String) -> some View {
        DisclosureGroup(isExpanded: isExpanded) {
            ForEach(songs) { song in
                Label(song.title, systemImage: icon)
                    .tag(Selection.song(song.id))
            }
        } label: {
            Label(title, systemImage: "folder")
        }
    }

    /// A self-managing nested folder (used inside Patterns).
    private func subfolder(_ title: String, songs: [Song], icon: String) -> some View {
        DisclosureGroup {
            ForEach(songs) { song in
                Label(song.title, systemImage: "pianokeys.inverse")
                    .tag(Selection.song(song.id))
            }
        } label: {
            Label(title, systemImage: icon)
        }
    }

    // MARK: - Selection

    private func apply(_ selection: Selection?) {
        switch selection {
        case .song(let id):
            if let song = model.importedSongs.first(where: { $0.id == id }) ?? Song.find(id: id) {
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
