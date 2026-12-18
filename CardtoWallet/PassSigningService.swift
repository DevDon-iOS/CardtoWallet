//
//  PassSigningService.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 6/10/25.
//

import Foundation
import PassKit

enum PassSigningService {
    struct Membership: Encodable, Sendable {
        let brand: String
        let brandName: String
        let name: String
        let membershipNumber: String
        let expirationDate: Date?
        let barcode = "code128"
    }

    enum Failure: LocalizedError {
        case rejected, busy, unavailable

        var errorDescription: String? {
            switch self {
            case .rejected: "회사명과 회원 정보를 확인해 주세요."
            case .busy: "요청이 많습니다. 잠시 후 다시 시도해 주세요."
            case .unavailable: "패스 발급에 실패했습니다. 잠시 후 다시 시도해 주세요."
            }
        }
    }

    private static let session = URLSession(configuration: .ephemeral)

    static func issue(_ membership: Membership) async throws -> sending PKPass {
        guard let url = URL(string: "https://cardtowallet.deep-chime-2567.chatgpt.site/api/passes") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/vnd.apple.pkpass", forHTTPHeaderField: "Accept")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        request.httpBody = try encoder.encode(membership)

        let (data, response) = try await session.data(for: request, delegate: RedirectBlocker())
        guard let http = response as? HTTPURLResponse, http.url == url else { throw Failure.unavailable }
        switch http.statusCode {
        case 200 where http.mimeType == "application/vnd.apple.pkpass" && !data.isEmpty:
            try Task.checkCancellation()
            return try PKPass(data: data)
        case 400, 413: throw Failure.rejected
        case 429: throw Failure.busy
        default: throw Failure.unavailable
        }
    }
}

private final class RedirectBlocker: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
