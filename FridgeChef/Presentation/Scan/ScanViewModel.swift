//
//  ScanViewModel.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation
import SwiftUI
import PhotosUI
import UIKit
import Combine

@MainActor
final class ScanViewModel: ObservableObject {

    enum ViewState: Equatable {
        case idle
        case loading
        case loaded([Ingredient])
        case error(String)
    }

    @Published var images: [UIImage] = []
    @Published var state: ViewState = .idle

    private let extractIngredients: ExtractIngredientsUseCase
    private var analyzeTask: Task<[Ingredient], Error>?

    init(extractIngredients: ExtractIngredientsUseCase) {
        self.extractIngredients = extractIngredients
    }

    deinit {
        analyzeTask?.cancel()
    }

    func addImage(_ image: UIImage) {
        guard images.count < 3 else { return }
        images.append(image)
        state = .idle
    }

    func removeImage(at index: Int) {
        guard images.indices.contains(index) else { return }
        images.remove(at: index)
        state = .idle
    }

    func clearImages() {
        images.removeAll()
        state = .idle
    }

    func loadImages(from items: [PhotosPickerItem]) async {
        analyzeTask?.cancel()
        images.removeAll()
        state = .idle
        var didFailToLoadAnyItem = false

        for item in items {
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    images.append(image)
                } else {
                    didFailToLoadAnyItem = true
                }
            } catch {
                didFailToLoadAnyItem = true
            }
        }

        if images.isEmpty, didFailToLoadAnyItem {
            state = .error("The selected photo could not be loaded. Try choosing a different image.")
        } else if didFailToLoadAnyItem {
            state = .error("One of the selected photos could not be loaded. The rest are ready to scan.")
        }
    }

    func analyze() async {
        guard !images.isEmpty else { return }
        analyzeTask?.cancel()
        state = .loading

        do {
            let currentImages = images
            let task = Task { try await extractIngredients(from: currentImages) }
            analyzeTask = task
            let ingredients = try await task.value
            guard !Task.isCancelled else { return }
            state = .loaded(ingredients)
        } catch is CancellationError {
            state = .idle
        } catch {
            state = .error(userMessage(for: error))
        }
    }

    private func userMessage(for error: Error) -> String {
        if let clientError = error as? OpenAIClient.ClientError {
            switch clientError {
            case .missingAPIKey:
                return "Missing OpenAI API key. Add a valid key before scanning."
            case .httpError(let status, _):
                if status == 401 {
                    return "The AI service rejected the API key. Check your OpenAI key and try again."
                }
                if status == 429 {
                    return "The AI service is rate-limited right now. Wait a moment and try again."
                }
                return "The AI service failed while analyzing your fridge. Please try again."
            case .incompleteResponse:
                return "Ingredient detection was cut off before it finished. Try one clearer photo or scan again."
            case .jpegEncodingFailed:
                return "One of the photos could not be prepared for analysis. Try taking the photo again."
            case .invalidResponse, .noModelText:
                return "The AI service returned an unexpected response. Try scanning again."
            }
        }

        if error is DecodingError {
            return "The AI response could not be read. Try scanning again with a clearer photo."
        }

        return "Analysis failed. Please try again."
    }
}
