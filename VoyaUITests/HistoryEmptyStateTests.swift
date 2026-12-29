import XCTest

final class HistoryEmptyStateTests: VoyaUITestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        launch()
    }

    func testEmptyHistoryShowsRequestRideCTA() {
        wait(app.tabBars.buttons["Histórico"]).tap()
        wait(element("history.empty"))
        let requestRide = wait(app.buttons["history.request_ride"])
        XCTAssertTrue(requestRide.isHittable)
        requestRide.tap()
        wait(originField)
    }
}
