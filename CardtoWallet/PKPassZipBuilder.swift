//
//  PKPassZipBuilder.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 6/10/25.
//

import Foundation
import CryptoKit
import UIKit

struct PKPassZipBuilder {
    
    struct PKPassData {
        var serialNumber: String
        var name: String
        var balance: String
        var organizationName: String
        var backgroundColor: String
        var logoText: String
        var brandKey: String
    }
    
    func buildPass(with data: PKPassData, completion: @escaping @Sendable (Result<URL, Error>) -> Void) {
        DispatchQueue.global().async {
            let fileManager = FileManager.default
            let tempDir = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString)

            do {
                try fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true)
                print("✅ Temp directory created at: \(tempDir.path)")

                // 1. pass.json 생성
                let pass = try self.makePassJSON(from: data)
                try pass.write(to: tempDir.appendingPathComponent("pass.json"))
                print("✅ pass.json written at: \(tempDir.appendingPathComponent("pass.json").path)")

                // 2. 이미지 복사
                let iconName = "\(data.brandKey.lowercased())_icon"
                let logoName = "\(data.brandKey.lowercased())_logo"

                guard let iconImage = UIImage(named: iconName),
                      let logoImage = UIImage(named: logoName),
                      let iconData = iconImage.pngData(),
                      let logoData = logoImage.pngData() else {
                    throw NSError(domain: "PKPassZipBuilder", code: 404, userInfo: [NSLocalizedDescriptionKey: "이미지 리소스를 찾을 수 없습니다."])
                }
                print("✅ Images loaded and converted: \(iconName), \(logoName)")

                let iconPath = tempDir.appendingPathComponent("icon.png")
                let logoPath = tempDir.appendingPathComponent("logo.png")
                try iconData.write(to: iconPath)
                try logoData.write(to: logoPath)
                print("✅ icon.png and logo.png written")

                // 3. manifest.json 생성
                let manifest = try self.generateManifest(for: tempDir)
                let manifestData = try JSONSerialization.data(withJSONObject: manifest, options: .prettyPrinted)
                try manifestData.write(to: tempDir.appendingPathComponent("manifest.json"))
                print("✅ manifest.json created at: \(tempDir.appendingPathComponent("manifest.json").path)")

                // 4. unsigned pkpass 생성
                let unsignedPkpassURL = tempDir.appendingPathComponent("unsigned.pkpass")
                try self.zipDirectory(inputDir: tempDir, outputURL: unsignedPkpassURL)
                print("📦 unsigned.pkpass created at: \(unsignedPkpassURL.path)")

                // 5. 서버에 unsigned pkpass 전송
                let unsignedPkpassData = try Data(contentsOf: unsignedPkpassURL)
                print("📨 Sending unsigned pkpass to signature service...")
                PassSigningService.shared.requestSignedPkpass(for: unsignedPkpassData) { result in
                    switch result {
                    case .success(let signedPkpassData):
                        print("✅ Received signed pkpass, writing to file...")
                        do {
                            let signedPkpassURL = tempDir.appendingPathComponent("signed.pkpass")
                            try signedPkpassData.write(to: signedPkpassURL)
                            DispatchQueue.main.async {
                                completion(.success(signedPkpassURL))
                            }
                        } catch {
                            DispatchQueue.main.async {
                                completion(.failure(error))
                            }
                        }
                    case .failure(let error):
                        print("❌ Failed to get signed pkpass: \(error.localizedDescription)")
                        DispatchQueue.main.async {
                            completion(.failure(error))
                        }
                    }
                }

            } catch {
                print("❌ Error during pass build: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }
    
    private func makePassJSON(from data: PKPassData) throws -> Data {
        let jsonObject: [String: Any] = [
            "formatVersion": 1,
            "passTypeIdentifier": "pass.com.DonLee.CardtoWallet",
            "serialNumber": data.serialNumber,
            "teamIdentifier": "2W9KP2B6Y9",
            "organizationName": data.organizationName,
            "description": "디지털 카드",
            "logoText": data.logoText,
            "foregroundColor": "rgb(255, 255, 255)",
            "backgroundColor": data.backgroundColor,
            "barcodes": [
                [
                    "format": "PKBarcodeFormatCode128",
                    "message": data.balance,
                    "messageEncoding": "iso-8859-1",
                    "altText": data.balance
                ]
            ],
            "barcode": [
                "format": "PKBarcodeFormatCode128",
                "message": data.balance,
                "messageEncoding": "iso-8859-1",
                "altText": data.balance
            ],
            "generic": [
                "primaryFields": [
                    ["key": "name", "label": "이름", "value": data.name]
                ],
                "auxiliaryFields": [
                    ["key": "balance", "label": "잔액", "value": data.balance]
                ]
            ]
        ]
        return try JSONSerialization.data(withJSONObject: jsonObject, options: .prettyPrinted)
    }
    
    private func generateManifest(for dir: URL) throws -> [String: String] {
        var manifest: [String: String] = [:]
        let contents = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        for file in contents {
            let filename = file.lastPathComponent
            if filename == "manifest.json" || filename == "unsigned.pkpass" || filename == "signed.pkpass" {
                continue
            }
            let data = try Data(contentsOf: file)
            let sha1 = Insecure.SHA1.hash(data: data).map { String(format: "%02x", $0) }.joined()
            manifest[filename] = sha1
        }
        return manifest
    }
    
    private func zipDirectory(inputDir: URL, outputURL: URL) throws {
        let coordinator = NSFileCoordinator()
        var error: NSError?
        coordinator.coordinate(readingItemAt: inputDir, options: .forUploading, error: &error) { zipURL in
            try? FileManager.default.moveItem(at: zipURL, to: outputURL)
        }
        if let error = error { throw error }
    }
}
