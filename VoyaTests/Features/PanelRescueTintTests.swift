import XCTest
@testable import Voya

final class PanelRescueTintTests: XCTestCase {
    func testPanelCarImageDefaultsToUntinted() {
        let image = PanelCarImage(imageName: "CarSideComfort")
        XCTAssertFalse(image.isRescue)
    }

    func testPanelCarImageKeepsImageName() {
        let image = PanelCarImage(imageName: "CarSideAurora", isRescue: true)
        XCTAssertEqual(image.imageName, "CarSideAurora")
    }

    func testPanelCarImageKeepsRescueFlag() {
        let image = PanelCarImage(imageName: "CarSideComfort", isRescue: true)
        XCTAssertTrue(image.isRescue)
    }

    func testRescueTintMatchesMapTint() {
        XCTAssertEqual(PanelCarImage.rescueTintOpacity, 0.18)
    }

    func testRegressionAssistanceCardCarImageHasFixedSize() {
        XCTAssertEqual(PanelCarImage.width, 96)
        XCTAssertEqual(PanelCarImage.height, 36)
        XCTAssertEqual(RidePanel.vehicleHeaderHorizontalPadding, 12)
    }

    func testRegressionHelpBannerSharesLeadingInset() {
        XCTAssertEqual(HelpOnWayBanner.horizontalPadding, 16)
    }
}
