//
//  VisionRepository.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation
import UIKit

protocol VisionRepository {
    func extractIngredients(from images: [UIImage]) async throws -> [Ingredient]
}
