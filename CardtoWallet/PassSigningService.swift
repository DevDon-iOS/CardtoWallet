//
//  PassSigningService.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 6/10/25.
//

import Foundation

final class PassSigningService: @unchecked Sendable {
    static let shared = PassSigningService()
    
    private let serverURL: URL = {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "cardtowallet-server-dev-production.up.railway.app"
        components.path = "/api/pkpass/sign"
        return components.url!
    }()

    private init() {}

    /// 서버에 unsigned pkpass를 업로드하고 signed pkpass를 받아오는 함수
    func requestSignedPkpass(
        for unsignedPkpassData: Data,
        completion: @escaping @Sendable (Result<Data, Error>) -> Void
    ) {
        var request = URLRequest(url: serverURL)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.httpBody = unsignedPkpassData

        print("[PassSigningService] Sending request to: \(serverURL)")
        print("[PassSigningService] Request HTTP method: \(request.httpMethod ?? "")")
        print("[PassSigningService] Request headers: \(request.allHTTPHeaderFields ?? [:])")
        print("[PassSigningService] Unsigned pkpass data size: \(unsignedPkpassData.count) bytes")

        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            print("[PassSigningService] Received response: \(String(describing: response))")

            if let error = error {
                print("[PassSigningService] Request failed with error: \(error.localizedDescription)")
                completion(.failure(error))
                return
            }

            guard let httpResponse = response as? HTTPURLResponse else {
                let statusError = NSError(domain: "PassSigningService", code: 1, userInfo: [NSLocalizedDescriptionKey: "No HTTP response from server"])
                print("[PassSigningService] No HTTPURLResponse received.")
                completion(.failure(statusError))
                return
            }

            print("[PassSigningService] HTTP status code: \(httpResponse.statusCode)")

            guard httpResponse.statusCode == 200 else {
                let statusError = NSError(
                    domain: "PassSigningService",
                    code: httpResponse.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "Invalid response from server. Status code: \(httpResponse.statusCode)"]
                )
                print("[PassSigningService] Invalid status code: \(httpResponse.statusCode)")
                completion(.failure(statusError))
                return
            }

            guard let data = data else {
                print("[PassSigningService] No data received from server.")
                let dataError = NSError(domain: "PassSigningService", code: 2, userInfo: [NSLocalizedDescriptionKey: "No data received"])
                completion(.failure(dataError))
                return
            }

            print("[PassSigningService] Signed pkpass received successfully, size: \(data.count) bytes")
            completion(.success(data))
        }

        task.resume()
    }
}
