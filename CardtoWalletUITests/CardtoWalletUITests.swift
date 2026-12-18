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

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 6), element.description)
        element.tap()
    }

    func testSearchAndExpiry() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        defer { app.terminate() }
        tap(app.buttons["브랜드 검색 또는 직접 입력"])
        let search = app.textFields["브랜드 검색 또는 직접 입력"]
        tap(search)
        search.typeText("starbucks\n")
        XCTAssertTrue(app.buttons["스타벅스"].waitForExistence(timeout: 5))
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

    func testMembershipHandoff() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
        defer { app.terminate() }
        let number = app.textFields["member.number"]
        XCTAssertTrue(number.waitForExistence(timeout: 10))
        let wallet = app.buttons["wallet.add"]
        XCTAssertFalse(wallet.isEnabled)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
            XCTAssertTrue(app.buttons["업종별로 찾기"].waitForExistence(timeout: 5))
            XCTAssertGreaterThan(app.frame.width, app.frame.height)
            XCTAssertTrue(number.isHittable)
        }
        XCTAssertTrue(app.descendants(matching: .any)["privacy.policy"].waitForExistence(timeout: 5))
        capture("Home")
        tap(app.buttons["업종별로 찾기"])
        let market = app.buttons["편의점·마트"]
        XCTAssertTrue(market.waitForExistence(timeout: 5))
        capture("Departments")
        tap(market)
        XCTAssertTrue(app.buttons["CU"].waitForExistence(timeout: 5))
        capture("Market")
        tap(app.buttons["CU"])
        tap(number)
        number.typeText("00123456\n")
        let name = app.textFields["member.name"]
        name.typeText("Test\n")
        XCTAssertTrue(wallet.waitForExistence(timeout: 5))
        XCTAssertTrue(wallet.isEnabled)
        capture("Selected")
        tap(app.buttons["바코드 스캔"])
        XCTAssertTrue(app.buttons["scanner.manual"].waitForExistence(timeout: 6))
        let controlsY = app.buttons["scanner.manual"].frame.midY
        XCTAssertGreaterThan(controlsY, app.frame.minY + app.frame.height * 0.65)
        capture("Scanner")
        tap(app.buttons["scanner.brand"])
        let search = app.textFields["브랜드 검색 또는 직접 입력"]
        tap(search)
        search.typeText("Onyu Bakery")
        tap(app.buttons["‘Onyu Bakery’ 직접 입력"])
        tap(app.buttons["scanner.manual"])
        XCTAssertTrue(app.buttons["Onyu Bakery"].waitForExistence(timeout: 6))
        XCTAssertEqual(number.value as? String, "0012 3456")
        XCTAssertTrue(wallet.isEnabled)
        capture("Custom")
    }
}
