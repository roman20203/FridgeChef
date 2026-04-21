//
//  OpenAIClient+Recipe.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-05.
//
import Foundation

extension OpenAIClient {

    func recipesJSON(from ingredients: [Ingredient], intent: RecipeIntent, guidance: String? = nil, count: Int = 4) async throws -> String {
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw ClientError.missingAPIKey }

        let ingredientLines: [String] = ingredients.map { ing in
            if let q = ing.quantity, let u = ing.unit {
                return "- \(ing.name) (\(formatQty(q)) \(u.title))"
            } else {
                return "- \(ing.name)"
            }
        }
        let ingredientBlock = ingredientLines.joined(separator: "\n")
        let trimmedGuidance = guidance?.trimmingCharacters(in: .whitespacesAndNewlines)
        let guidanceText: String
        if let trimmedGuidance, !trimmedGuidance.isEmpty {
            guidanceText = trimmedGuidance
        } else {
            guidanceText = "None"
        }

        let instruction = """
        Generate \(count) \(intent.promptHint) using the user's ingredients.
        User mood/style request: \(guidanceText)
        Follow the JSON schema exactly.
        - Treat the user mood/style request as the primary steering input.
        - Explicit user guidance outranks general creativity. If the user asks for Mexican dinner, stay tightly within that lane.
        - Internally brainstorm multiple candidates first, then only return the strongest final \(count) recipes.
        - Before finalizing each recipe, internally reject any option that feels bland, generic, weakly seasoned, awkward, or only loosely connected to the user's request.
        - Optimize for recipes a person would actually want to eat, not just technically valid combinations.
        - Prefer realistic meals a normal person would actually cook from fridge ingredients.
        - Favor recipes that sound craveable, comforting, exciting, fresh, or satisfying depending on the request.
        - Each recipe should have a clear flavor direction and feel intentionally seasoned.
        - Prefer recipes that include enough salt/fat/acid/aromatics/herbs or spices to avoid blandness when appropriate.
        - Favor recipes with at least one satisfying element of contrast when it fits the dish, such as creamy plus fresh, crisp plus rich, or savory plus bright.
        - Favor recipes that use the user's ingredients well before introducing missing ingredients.
        - Keep missingIngredients short and practical.
        - Never let a secondary flavor preference override an explicit cuisine, meal type, or user request.
        - Avoid gimmicky combinations unless the guidance clearly asks for them.
        - Do not include filler recipes just to complete the set. Every recipe should feel worth tapping.
        - Titles should sound appetizing, natural, and specific.
        - Titles must be distinct from one another.
        - Avoid flat titles like "Simple Bowl", "Quick Scramble", "Basic Wrap", or "Easy Mix".
        - Steps should be concise and executable in a home kitchen.
        - Prefer recipes with 4 to 6 steps.
        - Prefer recipes with 8 or fewer total ingredients when reasonable.
        - Never return empty ingredient arrays or empty step arrays.
        - Avoid bland outputs like plain scrambles, plain bowls, or simple ingredient dumps unless the user explicitly asked for ultra-basic food.
        - Avoid recipes that are missing a core component required by the requested cuisine or format unless the user clearly allowed that compromise.
        - If the request implies a cuisine, use recognizable flavor cues, seasonings, and structure from that cuisine.
        - Ingredient lines should be usable grocery-style lines, not fragments.
        - ingredientItems must include quantities/units for macro drivers (eggs/oil/butter/cheese/meat).
        - ingredients should be human-readable lines derived from ingredientItems.
        - macroAssumptions should list key assumptions used for macros.
        """

        // ✅ Strict JSON Schema with required arrays everywhere
        let ingredientItemSchema: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "properties": [
                "name": ["type": "string"],
                "quantity": ["type": ["number", "null"]],
                "unit": ["type": ["string", "null"]],
                "notes": ["type": ["string", "null"]]
            ],
            "required": ["name", "quantity", "unit", "notes"]
        ]

        let macrosSchema: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "properties": [
                "calories": ["type": ["integer", "null"]],
                "proteinG": ["type": ["number", "null"]],
                "carbsG": ["type": ["number", "null"]],
                "fatG": ["type": ["number", "null"]]
            ],
            "required": ["calories", "proteinG", "carbsG", "fatG"]
        ]

        let recipeSchema: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "properties": [
                "id": ["type": "string"],
                "title": ["type": "string"],
                "timeMinutes": ["type": ["integer", "null"]],
                "servings": ["type": ["integer", "null"]],

                "ingredientItems": [
                    "type": "array",
                    "items": ingredientItemSchema
                ],

                "ingredients": [
                    "type": "array",
                    "items": ["type": "string"]
                ],
                "steps": [
                    "type": "array",
                    "items": ["type": "string"]
                ],
                "missingIngredients": [
                    "type": "array",
                    "items": ["type": "string"]
                ],

                "macrosPerServing": macrosSchema,

                "macroAssumptions": [
                    "type": "array",
                    "items": ["type": "string"]
                ]
            ],
            "required": [
                "id",
                "title",
                "timeMinutes",
                "servings",
                "ingredientItems",
                "ingredients",
                "steps",
                "missingIngredients",
                "macrosPerServing",
                "macroAssumptions"
            ]
        ]

        let rootSchema: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "properties": [
                "recipes": [
                    "type": "array",
                    "items": recipeSchema,
                    "minItems": count,
                    "maxItems": count
                ]
            ],
            "required": ["recipes"]
        ]

        let body: [String: Any] = [
            "model": "gpt-4.1",
            "input": [[
                "role": "user",
                "content": [
                    ["type": "input_text", "text": instruction + "\n\nIngredients:\n" + ingredientBlock]
                ]
            ]],

            // ✅ Correct param for Responses API
            "text": [
                "format": [
                    "type": "json_schema",
                    "name": "recipes_payload",
                    "strict": true,
                    "schema": rootSchema
                ]
            ],

            "max_output_tokens": 2200
        ]

        var request = URLRequest(url: config.endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let bodyText = String(data: data, encoding: .utf8) ?? ""
            throw ClientError.httpError(status: http.statusCode, body: bodyText)
        }

        // Responses API: detect incomplete outputs and then find first output_text.
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        if let status = json?["status"] as? String, status == "incomplete" {
            let details = json?["incomplete_details"] as? [String: Any]
            let reason = details?["reason"] as? String ?? "unknown"
            throw ClientError.incompleteResponse(reason: reason)
        }

        return try extractOutputText(from: json)
    }

    private func formatQty(_ q: Double) -> String {
        let rounded = (q * 10).rounded() / 10
        if rounded == floor(rounded) { return "\(Int(rounded))" }
        return "\(rounded)"
    }
}
