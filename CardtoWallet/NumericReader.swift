//
//  NumericReader.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 12/18/26.
//

import CoreImage
import Foundation

// Numeric Code 128 (subset C) fallback for frames where Vision finds no barcode.
enum NumericReader {
    private static let patterns: [String: Int] = {
        let codes = """
            212222 222122 222221 121223 121322 131222 122213 122312 132212 221213
            221312 231212 112232 122132 122231 113222 123122 123221 223211 221132
            221231 213212 223112 312131 311222 321122 321221 312212 322112 322211
            212123 212321 232121 111323 131123 131321 112313 132113 132311 211313
            231113 231311 112133 112331 132131 113123 113321 133121 313121 211331
            231131 213113 213311 213131 311123 311321 331121 312113 312311 332111
            314111 221411 431111 111224 111422 121124 121421 141122 141221 112214
            112412 122114 122411 142112 142211 241211 221114 413111 241112 134111
            111242 121142 121241 114212 124112 124211 411212 421112 421211 212141
            214121 412121 111143 111341 131141 114113 114311 411113 411311 113141
            114131 311141 411131 211412 211214 211232 233111
            """
        return Dictionary(
            uniqueKeysWithValues: codes.split(whereSeparator: \.isWhitespace).enumerated().map {
                (String($0.element), $0.offset)
            })
    }()

    static func read(_ image: CIImage) throws -> Set<String> {
        let bounds = image.extent
        guard !bounds.isEmpty, !bounds.isInfinite, bounds.width > 0, bounds.height > 0 else { return [] }
        let scale = min(1, 1600 / max(bounds.width, bounds.height))
        let frame = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let area = frame.extent.integral
        let w = Int(area.width)
        let h = Int(area.height)
        guard w >= 80, h > 0 else { return [] }
        var bytes = [UInt8](repeating: 0, count: w * h)
        CIContext().render(
            frame, toBitmap: &bytes, rowBytes: w, bounds: area,
            format: .L8, colorSpace: CGColorSpaceCreateDeviceGray())
        // Require agreement across multiple lines and report ambiguous frames to the caller.
        var readings: [String: Int] = [:]
        for slope in [0.0, -0.14, 0.14, -0.28, 0.28] {
            try Task.checkCancellation()
            let offset = (0..<w).map { Int(Double($0 - w / 2) * slope) }
            for y in stride(from: 0, to: h, by: max(3, h / 90)) {
                var runs: [Int] = []
                var black = false
                var n = 0
                for x in 0..<w {
                    let row = y + offset[x]
                    let next = row >= 0 && row < h && bytes[row * w + x] < 110
                    if next != black {
                        runs.append(n)
                        n = 0
                        black = next
                    }
                    n += 1
                }
                runs.append(n)
                for value in decode(runs) { readings[value, default: 0] += 1 }
            }
        }
        return Set(readings.compactMap { $0.value >= 3 ? $0.key : nil })
    }

    private static func decode(_ runs: [Int]) -> Set<String> {
        guard runs.count > 25 else { return [] }
        var codes: Set<String> = []
        func symbol(at i: Int) -> Int? {
            let group = runs[i..<(i + 6)]
            let sum = group.reduce(0, +)
            guard sum >= 11 else { return nil }
            let modules = group.map { ($0 * 11 + sum / 2) / sum }
            guard modules.allSatisfy({ (1...4).contains($0) }) else { return nil }
            let key = modules.map(String.init).joined()
            return patterns[key]
        }
        for start in stride(from: 1, to: runs.count - 24, by: 2) {
            guard runs[start - 1] > 3, symbol(at: start) == 105 else { continue }
            var symbols: [Int] = []
            for i in stride(from: start + 6, to: runs.count - 6, by: 6) {
                guard let value = symbol(at: i) else { break }
                if value == 106 {
                    guard symbols.count > 1, let check = symbols.popLast(), symbols.allSatisfy({ $0 < 100 })
                    else { break }
                    let total = symbols.enumerated().reduce(105) { $0 + ($1.offset + 1) * $1.element }
                    // The stop symbol ends with a two-module bar and a trailing quiet zone.
                    guard total % 103 == check, i + 7 < runs.count, runs[i + 7] > 3,
                        abs(runs[i + 6] - runs[i]) <= max(1, runs[i] / 2)
                    else { break }
                    codes.insert(symbols.map { String(format: "%02d", $0) }.joined())
                    break
                }
                guard symbols.count < 33 else { break }
                symbols.append(value)
            }
        }
        return codes
    }
}
