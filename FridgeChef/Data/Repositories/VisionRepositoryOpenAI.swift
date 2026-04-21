//
//  VisionRepositoryOpenAI.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation
import UIKit

struct VisionRepositoryOpenAI: VisionRepository {

    let client: OpenAIClient
    private let confidenceThreshold = 0.35
    private let reviewThreshold = 0.7

    func extractIngredients(from images: [UIImage]) async throws -> [Ingredient] {
        let text = try await client.visionIngredientsJSON(from: images)

        let payload = try Self.decodePayload(from: text)

        let mapped: [Ingredient] = payload.ingredients
            .filter { item in
                guard let confidence = item.confidence else { return true }
                return confidence >= confidenceThreshold
            }
            .map { item in
                let normalized = normalizeDetectedIngredientName(item.name)
                return Ingredient(
                    name: normalized,
                    needsReview: item.confidence.map { $0 < reviewThreshold } ?? true
                )
            }
            .filter { !$0.name.isEmpty }

        // Deduplicate by name
        var seen = Set<String>()
        var out: [Ingredient] = []
        out.reserveCapacity(mapped.count)

        for ing in mapped {
            let key = ing.name.lowercased()
            if seen.contains(key) { continue }
            seen.insert(key)
            out.append(ing)
        }

        return out
    }

    // MARK: - Helpers

    private static func decodePayload(from text: String) throws -> VisionIngredientsPayload {
        let decoder = JSONDecoder()

        if let data = text.data(using: .utf8),
           let payload = try? decoder.decode(VisionIngredientsPayload.self, from: data) {
            return payload
        }

        if let jsonString = extractFirstJSONObject(from: text),
           let data = jsonString.data(using: .utf8),
           let payload = try? decoder.decode(VisionIngredientsPayload.self, from: data) {
            return payload
        }

        if let data = text.data(using: .utf8),
           let namesPayload = try? decoder.decode(VisionIngredientNamesPayload.self, from: data) {
            return VisionIngredientsPayload(
                ingredients: namesPayload.ingredients.map { VisionIngredientItem(name: $0, confidence: nil) }
            )
        }

        throw DecodingError.dataCorrupted(
            .init(codingPath: [], debugDescription: "Could not decode vision ingredient payload.")
        )
    }

    private static func extractFirstJSONObject(from text: String) -> String? {
        guard let first = text.firstIndex(of: "{"),
              let last = text.lastIndex(of: "}"),
              first < last else { return nil }
        return String(text[first...last])
    }

    private func normalizeDetectedIngredientName(_ rawName: String) -> String {
        let cleaned = rawName
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9\\s]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let packagingWords: Set<String> = [
            "carton", "container", "package", "pack", "bag", "box", "bottle", "jar", "tub", "can"
        ]
        let fillerWords: Set<String> = [
            "of", "in", "with", "the", "a", "an"
        ]

        let stripped = cleaned
            .split(separator: " ")
            .filter { word in
                !packagingWords.contains(String(word)) && !fillerWords.contains(String(word))
            }
            .joined(separator: " ")

        let candidate = stripped.isEmpty ? cleaned : stripped
        return IngredientNormalizer.normalize(candidate)
    }
}

// MARK: - DTOs

private struct VisionIngredientsPayload: Decodable {
    let ingredients: [VisionIngredientItem]
}

private struct VisionIngredientItem: Decodable {
    let name: String
    let confidence: Double?
}

private struct VisionIngredientNamesPayload: Decodable {
    let ingredients: [String]
}
