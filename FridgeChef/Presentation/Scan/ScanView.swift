//
//  ScanView.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import SwiftUI
import PhotosUI
import UIKit

struct ScanView: View {
    @EnvironmentObject private var env: AppEnvironment
    @StateObject private var vm: ScanViewModel
    @StateObject private var cameraModel = CameraModel()

    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var pickerToken = UUID()
    @State private var navigateToReview = false
    @State private var navigateToTasteProfile = false
    @State private var detected: [Ingredient] = []
    @State private var showPremiumSheet = false
    @State private var premiumEntryPoint: AccessManager.PremiumFeatureContext = .general

    init(viewModel: ScanViewModel) {
        _vm = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                heroCard
                if !env.accessManager.isPremium {
                    premiumHubCard
                }
                liveCameraCard
                actionButtons

                if case .error(let msg) = vm.state {
                    AppStateCard(
                        title: "Scan Failed",
                        systemImage: "exclamationmark.triangle",
                        description: msg
                    ) {
                        Button("Try again") {
                            Task { await vm.analyze() }
                        }
                        .appPrimaryButton()
                    }
                }
            }
            .padding()
        }
        .background(AppStyle.background.ignoresSafeArea())
        .animation(.spring(response: 0.35, dampingFraction: 0.88), value: vm.images.count)
        .animation(.spring(response: 0.35, dampingFraction: 0.88), value: vm.state == .loading)
        .navigationTitle("Home")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppStyle.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(AppStyle.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbar {
            if env.accessManager.isPremium {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        navigateToTasteProfile = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .accessibilityLabel("Taste Profile")
                }
            }
        }
        .onAppear {
            cameraModel.start()
        }
        .onDisappear {
            cameraModel.stop()
        }
        .onChange(of: pickerItems.count) { _, _ in
            Task { await vm.loadImages(from: pickerItems) }
        }
        .navigationDestination(isPresented: $navigateToReview) {
            IngredientsReviewView(initialIngredients: detected, searchIngredients: env.searchIngredients)
        }
        .navigationDestination(isPresented: $navigateToTasteProfile) {
            TasteProfileView()
        }
        .sheet(isPresented: $showPremiumSheet) {
            PremiumSheetView(entryPoint: premiumEntryPoint)
                .environmentObject(env)
        }
    }

    private var liveCameraCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppSectionHeader(
                eyebrow: "Capture",
                title: "Scan your fridge",
                detail: "Take up to three photos."
            )

            ZStack {
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.black)
                    .frame(height: 360)

                switch cameraModel.state {
                case .ready, .capturing:
                    CameraCaptureView(session: cameraModel.session)
                        .frame(height: 360)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                        .overlay(alignment: .topLeading) {
                            cameraOverlay
                                .padding(14)
                        }
                        .overlay(alignment: .bottom) {
                            captureBar
                                .padding(16)
                        }

                case .requestingAccess, .idle:
                    ProgressView("Preparing camera...")
                        .tint(.white)
                        .foregroundStyle(.white)

                case .denied:
                    cameraMessage(
                        title: "Camera Access Needed",
                        message: "Allow camera access in Settings to use the live fridge scanner."
                    )

                case .unavailable:
                    cameraMessage(
                        title: "Camera Unavailable",
                        message: "This device can’t show a live camera preview. You can still add photos from your library."
                    )

                case .failed(let message):
                    cameraMessage(
                        title: "Camera Error",
                        message: message
                    )
                }
            }

            if vm.images.count > 0 || !env.accessManager.canScan {
                HStack {
                    if vm.images.count > 0 {
                        AppPill(text: "\(vm.images.count)/3 photos")
                    }
                    Spacer()
                    if vm.images.count > 0 {
                        Button("Clear") {
                            vm.clearImages()
                            pickerItems = []
                            pickerToken = UUID()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                    if !env.accessManager.canScan {
                        Button("Premium") {
                            premiumEntryPoint = .scans
                            showPremiumSheet = true
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(AppStyle.secondaryAccent)
                    }
                }
            }
        }
        .appCard()
    }

    private var heroCard: some View {
        HStack(spacing: 8) {
            Spacer()
            HStack(spacing: 8) {
                AppPill(text: env.accessManager.planName)
                if env.accessManager.isPremium {
                    AppPill(text: "Unlimited scans")
                } else {
                    AppPill(text: "\(env.accessManager.remainingFreeScans) scans left")
                }
            }
            Spacer()
        }
        .appCard()
    }

    private var premiumHubCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            AppSectionHeader(
                eyebrow: "Premium",
                title: "Unlock the full app",
                detail: "Keep deciding faster with pantry access, saved recipes, and unlimited retries."
            )

            VStack(spacing: 10) {
                premiumFeatureRow(
                    title: "Unlimited scans",
                    detail: "Keep using the camera without hitting the free cap.",
                    icon: "camera.viewfinder"
                )
                premiumFeatureRow(
                    title: "Pantry",
                    detail: "Keep ingredients on hand and generate ideas without rescanning.",
                    icon: "square.stack.3d.up"
                )
                premiumFeatureRow(
                    title: "Saved recipes",
                    detail: "Build a collection of meals you want to make again.",
                    icon: "heart"
                )
                premiumFeatureRow(
                    title: "Better iteration",
                    detail: "Regenerate recipes and refine macro estimates when you need more precision.",
                    icon: "arrow.triangle.2.circlepath"
                )
            }

            Button("See Premium") {
                premiumEntryPoint = .general
                showPremiumSheet = true
            }
            .appPrimaryButton()
        }
        .appCard()
    }

    private func premiumFeatureRow(title: String, detail: String, icon: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(AppStyle.accent)
                .frame(width: 34, height: 34)
                .background(AppStyle.pillBackground)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppStyle.accent)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .appMutedCard()
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            PhotosPicker(
                selection: $pickerItems,
                maxSelectionCount: max(0, 3 - vm.images.count),
                matching: .images
            ) {
                Text("Use Library")
                    .appSecondaryButton()
            }
            .id(pickerToken)
            .disabled(vm.images.count >= 3)

            Button {
                Task {
                    await vm.analyze()
                    if case .loaded(let ingredients) = vm.state {
                        env.accessManager.recordCompletedScan()
                        detected = ingredients
                        navigateToReview = true
                    }
                }
            } label: {
                if vm.state == .loading {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Scanning...")
                    }
                } else {
                    Text(env.accessManager.canScan ? "Scan Ingredients" : "Upgrade to Scan More")
                }
            }
            .appPrimaryButton()
            .disabled(vm.images.isEmpty || vm.state == .loading || !env.accessManager.canScan)

            if !env.accessManager.canScan {
                Button("Unlock Premium") {
                    premiumEntryPoint = .scans
                    showPremiumSheet = true
                }
                .appSecondaryButton()
            }
        }
        .appCard()
    }

    private func cameraMessage(title: String, message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "camera")
                .font(.system(size: 28))
                .foregroundStyle(.white.opacity(0.9))
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            Text(message)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.8))
                .padding(.horizontal)
        }
        .padding()
    }

    private var cameraOverlay: some View {
        HStack(spacing: 8) {
            AppPill(text: env.accessManager.planName)
        }
    }

    private var captureBar: some View {
        HStack {
            Spacer()
            Button {
                guard env.accessManager.canScan else {
                    premiumEntryPoint = .scans
                    showPremiumSheet = true
                    return
                }
                cameraModel.capturePhoto { result in
                    if case .success(let image) = result {
                        vm.addImage(image)
                    }
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 82, height: 82)
                    Circle()
                        .stroke(Color.white.opacity(0.9), lineWidth: 3)
                        .frame(width: 68, height: 68)
                    Circle()
                        .fill(cameraModel.state == .capturing ? Color.white.opacity(0.55) : Color.white)
                        .frame(width: 56, height: 56)
                        .scaleEffect(cameraModel.state == .capturing ? 0.82 : 1)
                        .animation(.easeInOut(duration: 0.18), value: cameraModel.state == .capturing)
                }
            }
            .buttonStyle(.plain)
            .disabled(vm.images.count >= 3 || cameraModel.state != .ready)
            Spacer()
        }
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial)
        )
    }

}
