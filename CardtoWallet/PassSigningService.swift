//
//  PassSigningService.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 6/10/25.
//

import Foundation

final class PassSigningService: @unchecked Sendable {
    static let shared = PassSigningService()
    
    private let serverURL = URL(string: "https:cardtowallet-production-4471.up.railway.app/api/sign")! // 실제 주소로 교체 필요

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

        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                let statusError = NSError(domain: "PassSigningService", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid response from server"])
                completion(.failure(statusError))
                return
            }

            guard let data = data else {
                let dataError = NSError(domain: "PassSigningService", code: 2, userInfo: [NSLocalizedDescriptionKey: "No data received"])
                completion(.failure(dataError))
                return
            }

            completion(.success(data))
        }

        task.resume()
    }
}
