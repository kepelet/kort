//
//  kortApp.swift
//  kort
//
//  Created by Ervan Roni Fahrudi on 20/06/26.
//

import SwiftUI

@main
struct kortApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                .preferredColorScheme(.dark)
        }
        #if os(macOS)
        .windowStyle(.titleBar)
        #endif
    }
}
