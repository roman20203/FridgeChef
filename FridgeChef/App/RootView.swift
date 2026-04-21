//
//  RootView.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: RootTab = .home

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                ScanView(viewModel: ScanViewModel(extractIngredients: env.extractIngredients))
            }
            .tag(RootTab.home)
            .tabItem {
                Label("Home", systemImage: "house")
            }

            NavigationStack {
                PantryTabView()
            }
            .tag(RootTab.pantry)
            .tabItem {
                Label("Pantry", systemImage: pantryTabIcon)
            }

            NavigationStack {
                FavoritesView()
            }
            .tag(RootTab.favorites)
            .tabItem {
                Label("Favorites", systemImage: favoritesTabIcon)
            }
        }
        .id(env.accessManager.isPremium)
        .toolbarBackground(AppStyle.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .task {
            await env.accessManager.refreshStoreState()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            Task {
                await env.accessManager.handleSceneDidBecomeActive()
            }
        }
    }

    private var favoritesTabIcon: String {
        env.accessManager.isPremium ? "heart" : "lock.heart"
    }

    private var pantryTabIcon: String {
        env.accessManager.isPremium ? "square.stack.3d.up" : "lock.square.stack"
    }
}

private enum RootTab {
    case home
    case pantry
    case favorites
}

private struct PantryTabView: View {
    @EnvironmentObject private var env: AppEnvironment
    @State private var showPremiumSheet = false

    var body: some View {
        Group {
            if env.accessManager.canPersistIngredients {
                PantryView(
                    initialIngredients: env.store.loadIngredients(),
                    updatedAt: env.store.loadIngredientsUpdatedAt(),
                    searchIngredients: env.searchIngredients
                )
            } else {
                VStack {
                    VStack(spacing: 16) {
                        Image(systemName: "lock.square.stack")
                            .font(.system(size: 42))
                            .foregroundStyle(AppStyle.accent)
                        Text("Pantry is Premium")
                            .font(.title3.bold())
                            .foregroundStyle(AppStyle.accent)
                        Text("Keep ingredients saved between scans and generate recipes from what you already have.")
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Unlock Pantry") {
                            showPremiumSheet = true
                        }
                        .appPrimaryButton()
                    }
                    .appCard()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
                .background(AppStyle.background.ignoresSafeArea())
                .navigationTitle("Pantry")
                .toolbarBackground(AppStyle.background, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
            }
        }
        .sheet(isPresented: $showPremiumSheet) {
            PremiumSheetView(entryPoint: .savedIngredients)
                .environmentObject(env)
        }
    }
}
