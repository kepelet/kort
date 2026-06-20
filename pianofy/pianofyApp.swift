//
//  pianofyApp.swift
//  pianofy
//
//  Created by Ervan Roni Fahrudi on 20/06/26.
//

import SwiftUI

@main
struct pianofyApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.titleBar)
    }
}
