//
//  ExtractIngredientsUseCase.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//


import Foundation
import UIKit

struct ExtractIngredientsUseCase {
    private let visionRepository: VisionRepository

    public init(visionRepository: VisionRepository) {
        self.visionRepository = visionRepository
    }

    public func callAsFunction(from images: [UIImage]) async throws -> [Ingredient] {
        try await visionRepository.extractIngredients(from: images)
    }
}
