//
//  BrandTests.swift
//  CardtoWalletTests
//
//  Created by 이돈혁 on 12/18/26.
//

import Foundation
import Testing
@testable import CardtoWallet

struct BrandTests {
    @Test
    func bundledCatalogIncludesOnlyTextAndSearchMetadata() throws {
        let brands = Brand.all
        try #require(brands.count == 191)
        #expect(Set(brands.map(\.id)).count == brands.count)
        #expect(Set(brands.map(\.name)).count == brands.count)
        #expect(Set(brands.map(\.group)) == Set(Department.allCases))

        #expect(Bundle.main.url(forResource: "BrandLogos", withExtension: "bundle") == nil)
        let url = try #require(Bundle.main.url(forResource: "Brands", withExtension: "json"))
        let rows = try JSONDecoder().decode([[String: String]].self, from: Data(contentsOf: url))
        #expect(rows.allSatisfy { Set($0.keys) == ["id", "name", "aliases", "group"] })
    }

    @Test
    func emptySearchListsEachDepartmentInKoreanOrder() {
        let index = Brand.index
        let firstFive = Brand.all.prefix(5).map(\.id)
        #expect(index.suggestions(" \n ", scope: nil).map(\.id) == firstFive)
        #expect(index.matches("").map(\.id) == Brand.all.map(\.id))
        for department in Department.allCases {
            let expected = Brand.all.filter { $0.group == department }.map(\.id)
            let results = index.suggestions("", scope: department)
            #expect(!expected.isEmpty)
            #expect(results.map(\.id).sorted() == expected.sorted())
        }
        let cafes = index.suggestions("", scope: .cafe).map(\.name)
        #expect(cafes.prefix(3) == ["공차", "네스프레소", "더벤티"])
    }

    @Test(arguments: [
        ("스벅", "스타벅스"), (" STAR-BUCKS ", "스타벅스"), ("파바", "파리바게뜨"),
        ("메가커피", "메가MGC커피"), ("올영", "올리브영"), ("씨유", "CU"),
        ("케이티", "KT 멤버십"), ("지에스", "GS25"), ("l point", "L.POINT")
    ])
    func aliasesAndNormalizedNamesRankFirst(_ query: String, _ expected: String) {
        #expect(Brand.index.matches(query).first?.name == expected)
    }

    @Test
    func koreanInitialsMatchTitlesAndAliases() {
        let index = Brand.index
        #expect(index.matches("ㅅㅌㅂㅅ").first?.name == "스타벅스")
        #expect(index.matches("ㅁㄱㅋㅍ").first?.name == "메가MGC커피")
        let names = index.matches("ㅁㄱ").map(\.name)
        #expect(names.contains("메가박스"))
        #expect(names.contains("메가MGC커피"))
        #expect(index.matches("\u{1106}\u{1100}").map(\.name) == names)
        #expect(BrandIndex.isInitials("ㅁ ㄱ"))
        #expect(!BrandIndex.isInitials("메가"))
    }

    @Test
    func scopedSuggestionsBroadenOnlyWhenNeeded() {
        let index = Brand.index
        #expect(index.suggestions("메가", scope: .culture).map(\.name) == ["메가박스"])
        #expect(index.matches("스벅", scope: .market).isEmpty)
        #expect(index.suggestions("스벅", scope: .market).first?.name == "스타벅스")
        // CU is a prefix of the household brand alias "cuckoo", but is itself an exact name.
        #expect(index.matches("CU", scope: .life).first?.name == "쿠쿠")
        #expect(index.suggestions("CU", scope: .life).first?.name == "CU")
    }

    @Test
    func customCompanyRemainsAvailableForManualEntry() {
        let custom = "온유 베이커리"
        #expect(Brand.index.named(custom) == nil)
        #expect(!BrandIndex.isInitials(custom))
        #expect(Brand.index.suggestions(custom, scope: .cafe).isEmpty)
    }
}
