//
//  CardtoWalletUITests.swift
//  CardtoWalletUITests
//
//  Created by 이돈혁 on 12/18/26.
//

import UIKit
import XCTest

@MainActor
final class CardtoWalletUITests: XCTestCase {
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func waitForControl(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 6), element.description)
        XCTAssertTrue(element.wait(for: \.isHittable, toEqual: true, timeout: 5), element.description)
    }

    private func tap(_ element: XCUIElement) {
        waitForControl(element)
        element.tap()
    }

    private func launchApp() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        return app
    }

    func testSearchAndExpiry() {
        let app = launchApp()
        defer { app.terminate() }
        tap(app.buttons["브랜드 선택"])
        let search = app.textFields["브랜드 검색 또는 직접 입력"]
        tap(search)
        search.typeText("starbucks\n")
        XCTAssertTrue(app.staticTexts["스타벅스"].waitForExistence(timeout: 5))
        let expiry = app.buttons["member.expiry"]
        tap(expiry)
        tap(app.navigationBars.buttons["완료"])
        XCTAssertTrue(expiry.waitForExistence(timeout: 5))
        XCTAssertFalse(expiry.label.contains("없음"))
        tap(expiry)
        tap(app.buttons["만료일 없음"])
        XCTAssertTrue(expiry.waitForExistence(timeout: 5))
        XCTAssertTrue(expiry.label.contains("없음"))
    }

    func testScannerBeforeSelectingBrand() {
        let app = launchApp()
        defer { app.terminate() }
        tap(app.buttons["바코드 스캔"])
        let picker = app.buttons["scanner.brand"]
        waitForControl(picker)
        XCTAssertTrue(picker.label.contains("브랜드 선택"))
        XCTAssertTrue(app.buttons["scanner.photos"].exists)
        XCTAssertTrue(app.buttons["바코드 촬영"].exists)
        capture("ScannerStart")
        tap(picker)
        tap(app.buttons["외식"])
        tap(app.buttons["뒤로"])
        waitForControl(app.buttons["편의점·마트"])
        tap(app.buttons["닫기"])
        waitForControl(picker)
        XCTAssertTrue(picker.label.contains("브랜드 선택"))
        tap(app.buttons["scanner.manual"])
        waitForControl(app.buttons["브랜드 선택"])
        XCTAssertFalse(app.buttons["wallet.add"].isEnabled)
    }

    func testMembershipHandoff() {
        let app = launchApp()
        defer { app.terminate() }
        let number = app.textFields["member.number"]
        XCTAssertTrue(number.waitForExistence(timeout: 10))
        let wallet = app.buttons["wallet.add"]
        XCTAssertFalse(wallet.isEnabled)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
            waitForControl(app.buttons["브랜드 선택"])
            XCTAssertGreaterThan(app.frame.width, app.frame.height)
            XCTAssertTrue(number.isHittable)
        }
        XCTAssertTrue(app.descendants(matching: .any)["privacy.policy"].waitForExistence(timeout: 5))
        capture("Home")
        tap(app.buttons["브랜드 선택"])
        let market = app.buttons["편의점·마트"]
        waitForControl(market)
        for title in ["카페·디저트", "외식", "쇼핑", "포인트·통신", "문화·도서", "여행·교통", "생활·운동"] {
            XCTAssertTrue(app.buttons[title].exists, title)
        }
        capture("Departments")
        tap(market)
        let store = app.buttons["이마트"]
        waitForControl(store)
        capture("Market")
        tap(store)
        XCTAssertTrue(app.staticTexts["이마트"].waitForExistence(timeout: 5))
        tap(number)
        number.typeText("00123456\n")
        let name = app.textFields["member.name"]
        name.typeText("Test\n")
        waitForControl(wallet)
        XCTAssertTrue(wallet.isEnabled)
        capture("Selected")
        tap(app.buttons["브랜드 변경"])
        let search = app.textFields["브랜드 검색 또는 직접 입력"]
        tap(search)
        search.typeText("CU\n")
        waitForControl(app.buttons["브랜드 변경"])
        XCTAssertTrue(app.staticTexts["CU"].exists)
        XCTAssertEqual(number.value as? String, "0012 3456")
        XCTAssertEqual(name.value as? String, "Test")
        XCTAssertTrue(wallet.isEnabled)
        tap(app.buttons["바코드 스캔"])
        waitForControl(app.buttons["scanner.manual"])
        XCTAssertTrue(app.buttons["scanner.brand"].label.contains("CU"))
        let controlsY = app.buttons["scanner.manual"].frame.midY
        XCTAssertGreaterThan(controlsY, app.frame.minY + app.frame.height * 0.65)
        capture("Scanner")
        tap(app.buttons["scanner.brand"])
        tap(search)
        search.typeText("Onyu Bakery")
        tap(app.buttons["‘Onyu Bakery’ 직접 입력"])
        tap(app.buttons["scanner.manual"])
        XCTAssertTrue(app.staticTexts["Onyu Bakery"].waitForExistence(timeout: 6))
        XCTAssertEqual(number.value as? String, "0012 3456")
        XCTAssertEqual(name.value as? String, "Test")
        XCTAssertTrue(wallet.isEnabled)
        capture("Custom")
    }
}
