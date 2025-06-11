//
//  PassSigningService.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 6/10/25.
//

import Foundation

final class PassSigningService: @unchecked Sendable {
    static let shared = PassSigningService()
    
    private let serverURL = URL(string: "https://cardtowallet-production-4471.up.railway.app/api/sign")! // 실제 주소로 교체 필요

    private init() {}

    /// 서버에 manifest.json을 업로드하고 signature를 받아오는 함수
    func requestSignature(
        for manifestData: Data,
        completion: @escaping @Sendable (Result<Data, Error>) -> Void
    ) {
        var request = URLRequest(url: serverURL)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.httpBody = manifestData

        print("[PassSigningService] Sending request to: \(serverURL)")
        print("[PassSigningService] Request HTTP method: \(request.httpMethod ?? "")")
        print("[PassSigningService] Request headers: \(request.allHTTPHeaderFields ?? [:])")
        print("[PassSigningService] Manifest data size: \(manifestData.count) bytes")

        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            print("[PassSigningService] Received response: \(String(describing: response))")

            if let error = error {
                print("[PassSigningService] Request failed with error: \(error.localizedDescription)")
                completion(.failure(error))
                return
            }

            if let httpResponse = response as? HTTPURLResponse {
                print("[PassSigningService] HTTP status code: \(httpResponse.statusCode)")
            }

            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                let statusError = NSError(domain: "PassSigningService", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid response from server"])
                completion(.failure(statusError))
                return
            }

            guard let data = data else {
                print("[PassSigningService] No data received from server.")
                let dataError = NSError(domain: "PassSigningService", code: 2, userInfo: [NSLocalizedDescriptionKey: "No data received"])
                completion(.failure(dataError))
                return
            }

            print("[PassSigningService] Signature received successfully, size: \(data.count) bytes")
            completion(.success(data))
        }

        task.resume()
    }
}
