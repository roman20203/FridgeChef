//
//  UserPreferenceProfile.swift
//  FridgeChef
//
//  Created by Codex on 2026-03-13.
//
import Foundation

struct UserPreferenceProfile: Codable, Equatable {
    var isEnabled = true
    var tagWeights: [String: Int] = [:]
    var guidanceWeights: [String: Int] = [:]

    var topTags: [String] {
        tagWeights
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key < rhs.key
            }
            .prefix(2)
            .map(\.key)
    }

    var topGuidancePhrases: [String] {
        guidanceWeights
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key < rhs.key
            }
            .prefix(2)
            .map(\.key)
    }

    var promptSummary: String? {
        guard isEnabled else { return nil }
        guard !topTags.isEmpty else { return nil }
        return "Secondary flavor bias only after satisfying the explicit guidance: \(topTags.joined(separator: ", ")). Do not override the requested cuisine or meal style."
    }

    var hasSignals: Bool {
        !tagWeights.isEmpty || !guidanceWeights.isEmpty
    }
}
