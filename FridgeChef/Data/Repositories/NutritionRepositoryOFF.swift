//
//  NutritionRepositoryOFF.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-04.
//
import Foundation

struct NutritionRepositoryOFF: NutritionRepository {

    func searchIngredients(query: String) async throws -> [String] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 3 else { return [] }
        let qLower = q.lowercased()

        let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q

        let urlString =
        "https://world.openfoodfacts.org/api/v2/search?search_terms=\(encoded)&page_size=8&fields=product_name,brands"

        guard let url = URL(string: urlString) else { return [] }

        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(OFFv2Response.self, from: data)

        // Build names; FILTER HARD so garbage doesn't show up.
        var candidates: [String] = response.products.compactMap { p in
            guard let nameRaw = p.product_name?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !nameRaw.isEmpty else { return nil }

            let name = nameRaw
            let nameLower = name.lowercased()

            // Require the query to actually appear in the product name (not just metadata)
            guard nameLower.contains(qLower) else { return nil }

            if let brands = p.brands?.trimmingCharacters(in: .whitespacesAndNewlines),
               !brands.isEmpty {
                let firstBrand = brands.split(separator: ",").first
                    .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }

                if let firstBrand, !firstBrand.isEmpty {
                    return "\(firstBrand) — \(name)"
                }
            }
            return name
        }

        // De-dupe case-insensitively
        var seen = Set<String>()
        candidates = candidates.filter { s in
            let key = s.lowercased()
            if seen.contains(key) { return false }
            seen.insert(key)
            return true
        }

        // Rank: prefix matches first, then shorter names
        candidates.sort { a, b in
            let aName = a.lowercased()
            let bName = b.lowercased()
            let aPrefix = aName.hasPrefix(qLower)
            let bPrefix = bName.hasPrefix(qLower)
            if aPrefix != bPrefix { return aPrefix && !bPrefix }
            if a.count != b.count { return a.count < b.count }
            return a < b
        }

        return Array(candidates.prefix(10))
    }
}

struct OFFv2Response: Decodable {
    let products: [OFFv2Product]
}

struct OFFv2Product: Decodable {
    let product_name: String?
    let brands: String?
}
