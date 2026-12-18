//
//  MembershipForm.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 12/18/26.
//

import Foundation

struct MembershipForm: Equatable {
    var company = ""
    var number = ""
    var name = ""
    var expiration: Date?

    private var memberName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines.subtracting(.controlCharacters))
    }
    private var code: String { number.filter { !$0.isWhitespace } }

    private static func isLabel(_ text: String) -> Bool {
        !text.allSatisfy(\.isWhitespace) && text.utf16.count <= 60 && text.unicodeScalars.allSatisfy {
            switch $0.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator: false
            default: true
            }
        }
    }

    static func acceptsNumber(_ value: String) -> Bool {
        let compact = value.filter { !$0.isWhitespace }
        return (1...64).contains(compact.utf8.count) && compact.utf8.allSatisfy {
            switch $0 {
            case 48...57, 65...90, 97...122, 45, 46, 95: true
            default: false
            }
        }
    }

    var validationMessage: String? {
        if !company.isEmpty && !Self.isLabel(company) { return "회사명은 특수 제어 문자 없이 60자 이내로 입력해 주세요." }
        if !number.isEmpty && !Self.acceptsNumber(number) { return "회원 번호는 영문, 숫자, 점, 밑줄, 하이픈으로 64자까지 입력할 수 있습니다." }
        if !name.isEmpty && !Self.isLabel(memberName) { return "이름은 특수 제어 문자 없이 60자 이내로 입력해 주세요." }
        return nil
    }

    var formattedNumber: String {
        guard !code.isEmpty, code.utf8.allSatisfy({ (48...57).contains($0) }) else { return number }
        return code.enumerated().map { index, digit in
            (index > 0 && index.isMultiple(of: 4) ? " " : "") + String(digit)
        }.joined()
    }

    func request(calendar: Calendar = .current) -> PassSigningService.Membership? {
        guard !company.isEmpty, !code.isEmpty, !memberName.isEmpty, validationMessage == nil else { return nil }
        let template: String = switch company {
        case "스타벅스": "Starbucks"
        case "KT 멤버십": "KT"
        case "이마트": "Emart"
        case "L.POINT": "L.Point"
        case "CU": "CU"
        default: "Custom"
        }
        return .init(
            brand: template, brandName: company,
            name: memberName, membershipNumber: code,
            expirationDate: expiration.flatMap { calendar.dateInterval(of: .day, for: $0)?.end }
        )
    }
}
