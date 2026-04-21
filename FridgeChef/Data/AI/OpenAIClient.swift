//
//  OpenAIClient.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation
import UIKit

struct OpenAIClient {

    struct Config {
        let apiKey: String
        let endpoint: URL

        init(apiKey: String, endpoint: URL = URL(string: "https://api.openai.com/v1/responses")!) {
            self.apiKey = apiKey
            self.endpoint = endpoint
        }
    }

    enum ClientError: Error {
        case missingAPIKey
        case jpegEncodingFailed
        case invalidResponse
        case httpError(status: Int, body: String)
        case noModelText
        case incompleteResponse(reason: String)
    }

    let config: Config

    /// Returns model output text using a strict JSON schema.
    func visionIngredientsJSON(from images: [UIImage]) async throws -> String {
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw ClientError.missingAPIKey }
        guard !images.isEmpty else { return #"{"ingredients":[]}"# }

        // Convert each UIImage -> base64 data URL
        var imageContents: [[String: Any]] = []
        imageContents.reserveCapacity(images.count)

        for img in images {
            guard let jpeg = ImagePreprocessor.jpegData(img, quality: 0.5, maxDimension: 960) else {
                throw ClientError.jpegEncodingFailed
            }
            let dataURL = "data:image/jpeg;base64,\(jpeg.base64EncodedString())"
            imageContents.append([
                "type": "input_image",
                "image_url": dataURL,
                "detail": "low"
            ])
        }

        let instruction = """
        You are an ingredient detector for fridge/pantry photos.
        Follow the JSON schema exactly.
        - Only include ingredients you can actually see.
        - Prefer generic ingredient names (e.g., "cream cheese", "greek yogurt"). Do NOT guess brands.
        - Return the edible ingredient, not the packaging or container.
        - If you see an egg carton, return "eggs", not "egg carton".
        - If you see yogurt in a tub, return "greek yogurt" or "yogurt", not "tub" or "container".
        - If you see sauce, milk, juice, or condiments in bottles, jars, cans, cartons, or boxes, return the ingredient/product itself, not the package type.
        - Never return packaging-only terms like "carton", "jar", "bottle", "container", "package", "bag", "box", "tub", or "can" unless the package itself is the food item.
        - Deduplicate across all photos.
        - Confidence is 0.0 to 1.0.
        - Keep names short (2-4 words max).
        - Focus on the most likely visible ingredients first.
        - Return between 0 and 24 ingredients.
        """

        let ingredientSchema: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "properties": [
                "name": ["type": "string"],
                "confidence": ["type": "number"]
            ],
            "required": ["name", "confidence"]
        ]

        let rootSchema: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "properties": [
                "ingredients": [
                    "type": "array",
                    "items": ingredientSchema,
                    "maxItems": 24
                ]
            ],
            "required": ["ingredients"]
        ]

        // One request with multiple images in the same user message
        let body: [String: Any] = [
            "model": "gpt-4.1-mini",
            "input": [[
                "role": "user",
                "content": ([["type": "input_text", "text": instruction]] + imageContents)
            ]],
            "text": [
                "format": [
                    "type": "json_schema",
                    "name": "vision_ingredients_payload",
                    "strict": true,
                    "schema": rootSchema
                ]
            ],
            "max_output_tokens": 350
        ]

        var request = URLRequest(url: config.endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw ClientError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let bodyText = String(data: data, encoding: .utf8) ?? ""
            throw ClientError.httpError(status: http.statusCode, body: bodyText)
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        if let status = json?["status"] as? String, status == "incomplete" {
            let details = json?["incomplete_details"] as? [String: Any]
            let reason = details?["reason"] as? String ?? "unknown"
            throw ClientError.incompleteResponse(reason: reason)
        }

        return try extractOutputText(from: json)
    }

    func extractOutputText(from json: [String: Any]?) throws -> String {
        guard let output = json?["output"] as? [[String: Any]] else {
            throw ClientError.invalidResponse
        }

        for item in output {
            if let content = item["content"] as? [[String: Any]] {
                for c in content {
                    if (c["type"] as? String) == "output_text",
                       let text = c["text"] as? String,
                       !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return text
                    }
                }
            }
        }

        throw ClientError.noModelText
    }
}
