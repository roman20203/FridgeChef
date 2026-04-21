//
//  FridgeChefApp.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//

import SwiftUI

@main
struct FridgeChefApp: App {
    
    @StateObject private var env = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(env)
        }
    }
}
