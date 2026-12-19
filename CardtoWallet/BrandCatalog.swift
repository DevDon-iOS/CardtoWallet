//
//  BrandCatalog.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 12/18/26.
//

import Foundation
import OSLog

enum Department: String, Decodable, CaseIterable, Identifiable {
    case cafe, food, market, shopping, points, culture, travel, life

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cafe: "카페·디저트"
        case .food: "외식"
        case .market: "편의점·마트"
        case .shopping: "쇼핑"
        case .points: "포인트·통신"
        case .culture: "문화·도서"
        case .travel: "여행·교통"
        case .life: "생활·운동"
        }
    }
}

struct Brand: Identifiable, Decodable {
    let id: String
    let name: String
    let aliases: String
    let group: Department

    static let all: [Brand] = {
        do {
            guard let url = Bundle.main.url(forResource: "Brands", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try JSONDecoder().decode([Brand].self, from: Data(contentsOf: url))
        } catch {
            Logger().error("Could not load the bundled brand catalog: \(error.localizedDescription)")
            return []
        }
    }()

    static let index = BrandIndex(items: all)
    static let byName = Dictionary(all.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
}

struct BrandIndex {
    private struct Item {
        let brand: Brand
        let words: [String]
        let initials: [String]
    }

    private static let consonants = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
    private let entries: [Item]
    private let departments: [Department: [Brand]]
    private let names: [String: Brand]

    init(items: [Brand]) {
        let korean = Locale(identifier: "ko_KR")
        departments = Dictionary(grouping: items, by: \.group).mapValues { brands in
            brands.sorted { $0.name.compare($1.name, options: [.numeric, .caseInsensitive], locale: korean) == .orderedAscending }
        }
        names = Dictionary(items.map { (Self.key($0.name), $0) }, uniquingKeysWith: { first, _ in first })
        entries = items.map { brand in
            let aliases = brand.aliases.split(separator: " ").map { Self.key(String($0)) }
            let words = [Self.key(brand.name)] + aliases.filter { !$0.isEmpty }
            return Item(brand: brand, words: words, initials: words.map(Self.initials))
        }
    }

    func named(_ name: String) -> Brand? {
        names[Self.key(name)]
    }

    static func key(_ value: String) -> String {
        let normalized = value.precomposedStringWithCanonicalMapping.lowercased()
        return String(normalized.unicodeScalars.compactMap { scalar -> Character? in
            if (0x1100...0x1112).contains(scalar.value) {
                return consonants[Int(scalar.value - 0x1100)]
            }
            let character = Character(scalar)
            return character.isWhitespace || character.isPunctuation ? nil : character
        })
    }

    static func initials(_ value: String) -> String {
        // Each Hangul initial spans 21 vowels × 28 final consonant positions.
        String(value.unicodeScalars.map { scalar -> Character in
            if (0xAC00...0xD7A3).contains(scalar.value) {
                return consonants[Int(scalar.value - 0xAC00) / (21 * 28)]
            }
            return Character(scalar)
        })
    }

    static func isInitials(_ query: String) -> Bool {
        let text = key(query)
        return !text.isEmpty && text.allSatisfy { consonants.contains($0) }
    }

    func matches(_ query: String, scope: Department? = nil) -> [Brand] {
        let text = Self.key(query)
        guard !text.isEmpty else {
            guard query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
            if let scope { return departments[scope] ?? [] }
            return entries.map(\.brand)
        }
        let initialSearch = Self.isInitials(text)
        // Preserve the catalog order for equally ranked results.
        var buckets = Array(repeating: [Brand](), count: 5)
        for entry in entries where scope == nil || scope == entry.brand.group {
            let terms = initialSearch ? entry.initials : entry.words
            if terms.first == text {
                buckets[0].append(entry.brand)
            } else if terms.contains(text) {
                buckets[1].append(entry.brand)
            } else if terms.first?.hasPrefix(text) == true {
                buckets[2].append(entry.brand)
            } else if terms.contains(where: { $0.hasPrefix(text) }) {
                buckets[3].append(entry.brand)
            } else if terms.contains(where: { $0.contains(text) }) {
                buckets[4].append(entry.brand)
            }
        }
        return buckets.flatMap { $0 }
    }

    func suggestions(_ query: String, scope: Department?) -> [Brand] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && scope == nil { return entries.prefix(5).map(\.brand) }
        // An exact brand name beats an unrelated partial alias in this department.
        if let scope, let exact = named(trimmed), exact.group != scope {
            return matches(trimmed)
        }
        let scoped = matches(trimmed, scope: scope)
        if scoped.isEmpty, scope != nil, !trimmed.isEmpty { return matches(trimmed) }
        return scoped
    }
}
