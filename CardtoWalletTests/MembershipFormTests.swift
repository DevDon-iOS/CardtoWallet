//
//  MembershipFormTests.swift
//  CardtoWalletTests
//
//  Created by 이돈혁 on 12/18/26.
//

import Foundation
import Testing
@testable import CardtoWallet

struct MembershipFormTests {
    @Test
    func allCatalogEntriesKeepTheirDisplayNames() throws {
        let templates = [
            "스타벅스": "Starbucks", "KT 멤버십": "KT", "이마트": "Emart", "L.POINT": "L.Point", "CU": "CU"
        ]
        #expect(Set(templates.keys).isSubset(of: Brand.all.map(\.name)))
        for brand in Brand.all {
            let form = MembershipForm(company: brand.name, number: "0012 3456", name: " 테스트 ")
            let request = try #require(form.request())
            #expect(request.brand == templates[brand.name, default: "Custom"])
            #expect(request.brandName == brand.name)
            #expect(request.name == "테스트")
            #expect(request.membershipNumber == "00123456")
            #expect(request.expirationDate == nil)
            #expect(request.barcode == "code128")
        }
    }

    @Test
    func typedCompanyEncodesWithoutChangingAlphanumericNumber() throws {
        let form = MembershipForm(company: "온유 베이커리", number: "0AB.c_2-3", name: "테스트")
        let request = try #require(form.request())
        let data = try JSONEncoder().encode(request)
        let fields = try JSONDecoder().decode([String: String].self, from: data)
        #expect(fields["brand"] == "Custom")
        #expect(fields["brandName"] == form.company)
        #expect(fields["membershipNumber"] == form.number)
        #expect(form.formattedNumber == form.number)
        #expect(MembershipForm(number: "001234567").formattedNumber == "0012 3456 7")
    }

    @Test
    func rejectsMissingOrInvalidInputBeforeIssuing() {
        var form = MembershipForm()
        #expect(form.request() == nil)
        form.company = "CU"
        form.name = "테스트"
        for code in [" ", "", "한글", "https://example.org", String(repeating: "A", count: 65)] {
            form.number = code
            #expect(form.request() == nil)
        }
        form.number = String(repeating: "A", count: 64)
        form.company = String(repeating: "🍵", count: 30)
        #expect(form.request() != nil)
        for invalid in ["", "    ", " \n", "A\u{200B}", String(repeating: "🍵", count: 31)] {
            form.company = invalid
            #expect(form.request() == nil)
            form.company = "CU"
            form.name = invalid
            #expect(form.request() == nil)
            form.name = "테스트"
        }
    }

    @Test
    func expiryEndsAfterSelectedLocalDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Seoul"))
        let day = try #require(calendar.date(from: DateComponents(year: 2028, month: 2, day: 29)))
        let form = MembershipForm(company: "CU", number: "0012", name: "테스트", expiration: day)
        let request = try #require(form.request(calendar: calendar))
        #expect(request.expirationDate == calendar.date(from: DateComponents(year: 2028, month: 3, day: 1)))
    }
}
