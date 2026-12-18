//
//  BarcodeReaderTests.swift
//  CardtoWalletTests
//
//  Created by 이돈혁 on 12/18/26.
//

import CoreImage.CIFilterBuiltins
import Foundation
import Testing
@testable import CardtoWallet

struct BarcodeReaderTests {
    @Test
    func readsCode128FromCameraFrameAndPhotoData() async throws {
        let number = "001234567890"
        let generator = CIFilter.code128BarcodeGenerator()
        generator.message = Data(number.utf8)
        generator.quietSpace = 16
        generator.barcodeHeight = 48
        let barcode = try #require(generator.outputImage)
        let bars = barcode.samplingNearest().transformed(by: CGAffineTransform(scaleX: 6, y: 6))
        let background = CIImage(color: .white).cropped(to: bars.extent.insetBy(dx: -64, dy: -96))
        let frame = bars.composited(over: background)
        #expect(try NumericReader.read(frame) == [number])
        let captured = try await BarcodeReader.read(frame)
        #expect(captured == number)

        let imageData = try #require(CIContext().pngRepresentation(
            of: frame, format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB()
        ))
        let picked = try await BarcodeReader.read(imageData)
        #expect(picked == number)
    }

    @Test
    func numericFallbackChecksStopAndChecksum() throws {
        // Start C, 00, 12, 34, check 25, stop. A wrong check symbol must fail.
        func image(check: String, stop: String = "2331112") -> CIImage {
            let widths = "211232212222112232131123" + check + stop
            let bounds = CGRect(x: 0, y: 0, width: 500, height: 180)
            var result = CIImage(color: .white).cropped(to: bounds)
            var x = 40
            for (index, digit) in widths.enumerated() {
                let width = (digit.wholeNumberValue ?? 0) * 5
                if index.isMultiple(of: 2) {
                    let bar = CGRect(x: x, y: 20, width: width, height: 140)
                    result = CIImage(color: .black).cropped(to: bar).composited(over: result)
                }
                x += width
            }
            return result
        }
        #expect(try NumericReader.read(image(check: "321122")) == ["001234"])
        #expect(try NumericReader.read(image(check: "212222")).isEmpty)
        #expect(try NumericReader.read(image(check: "321122", stop: "233111")).isEmpty)
    }

    @Test
    func rejectsMissingOrAmbiguousCodes() {
        #expect(throws: BarcodeReader.Failure.missing) { try BarcodeReader.resolve([]) }
        #expect(throws: BarcodeReader.Failure.missing) { try BarcodeReader.resolve([""]) }
        #expect(throws: BarcodeReader.Failure.multiple) { try BarcodeReader.resolve(["01", "02"]) }
        #expect(throws: BarcodeReader.Failure.multiple) { try BarcodeReader.resolve(["01", "https://example.org"]) }
    }

    @Test(arguments: [" ", "AB 12", "https://example.org", "회원", String(repeating: "1", count: 65)])
    func rejectsUnsupportedNumbers(_ payload: String) {
        #expect(throws: BarcodeReader.Failure.invalid) { try BarcodeReader.resolve([payload]) }
    }

    @Test
    func duplicateReadingsPreserveOriginalNumber() throws {
        let number = "00aB.1_2-3"
        #expect(try BarcodeReader.resolve(["", number, number]) == number)
    }
}
