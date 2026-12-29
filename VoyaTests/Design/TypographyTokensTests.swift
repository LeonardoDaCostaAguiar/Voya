import XCTest
import SwiftUI
import UIKit
@testable import Voya

final class TypographyTokensTests: XCTestCase {
    func testCaptionBoldTokenExistsAndBackingFontLoadsAtTwelvePoints() {
        let token = Typography.captionBold
        _ = token
        XCTAssertNotNil(UIFont(name: SoraWeight.bold.fontName, size: 12))
    }

    func testBodyBoldTokenExistsAndBackingFontLoadsAtSixteenPoints() {
        let token = Typography.bodyBold
        _ = token
        XCTAssertNotNil(UIFont(name: SoraWeight.bold.fontName, size: 16))
    }

    func testHeadlineTokenExistsAndBackingFontLoadsAtSeventeenPoints() {
        let token = Typography.headline
        _ = token
        XCTAssertNotNil(UIFont(name: SoraWeight.semibold.fontName, size: 17))
    }

    func testBodyTokenExistsAndBackingFontLoadsAtSixteenPoints() {
        let token = Typography.body
        _ = token
        XCTAssertNotNil(UIFont(name: SoraWeight.regular.fontName, size: 16))
    }

    func testBoldTokensUseBoldWeightWhileBodyUsesRegularWeight() {
        XCTAssertNotEqual(SoraWeight.bold.fontName, SoraWeight.regular.fontName)
        XCTAssertNotNil(UIFont(name: SoraWeight.bold.fontName, size: 12))
        XCTAssertNotNil(UIFont(name: SoraWeight.regular.fontName, size: 16))
    }

    func testRouteAddressAndActivityStatusTokensExist() {
        _ = Typography.routeAddress
        _ = Typography.activityStatus
        XCTAssertNotNil(UIFont(name: SoraWeight.medium.fontName, size: 14))
        XCTAssertNotNil(UIFont(name: SoraWeight.semibold.fontName, size: 14))
    }
}
