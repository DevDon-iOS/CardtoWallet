//
//  PassSigningService.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 6/10/25.
//

import Foundation

enum PassSigningService {
    struct Membership: Encodable, Sendable {
        let brand: String
        let name: String
        let membershipNumber: String
        let expirationDate: Date?
        let barcode = "code128"
    }

    static func issue(_ membership: Membership) async throws -> Data {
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

        let (data, response) = try await URLSession.shared.data(for: request, delegate: RedirectBlocker())
        guard let http = response as? HTTPURLResponse,
              http.statusCode == 200, http.url == url,
              http.mimeType == "application/vnd.apple.pkpass", !data.isEmpty else {
            throw URLError(.badServerResponse)
        }
        return data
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
