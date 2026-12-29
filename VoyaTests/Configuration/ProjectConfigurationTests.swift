import XCTest
import UIKit
@testable import Voya

final class ProjectConfigurationTests: XCTestCase {
    private var info: [String: Any] {
        Bundle.main.infoDictionary ?? [:]
    }

    func testNoThirdPartyMapKeyIsRequired() {
        XCTAssertNil(info["GMSApiKey"])
    }

    func testSupportedLocalizations() {
        let localizations = info["CFBundleLocalizations"] as? [String] ?? []
        XCTAssertEqual(Set(localizations), Set(["pt-BR", "en", "es"]))
        XCTAssertEqual(info["CFBundleDevelopmentRegion"] as? String, "pt-BR")
    }

    func testFontsAreDeclared() {
        let fonts = info["UIAppFonts"] as? [String] ?? []
        for weight in SoraWeight.allCases {
            XCTAssertTrue(fonts.contains(weight.fileName), "\(weight.fileName) not declared")
        }
    }

    func testLocationUsageDescriptionExists() {
        let text = info["NSLocationWhenInUseUsageDescription"] as? String ?? ""
        XCTAssertFalse(text.isEmpty)
    }

    func testSoraFontsAreBundled() {
        for weight in SoraWeight.allCases {
            XCTAssertNotNil(UIFont(name: weight.fontName, size: 12), "\(weight.fileName) is not bundled")
        }
    }

    func testPortraitOnly() {
        let orientations = info["UISupportedInterfaceOrientations"] as? [String] ?? []
        XCTAssertEqual(orientations, ["UIInterfaceOrientationPortrait"])
    }

}
