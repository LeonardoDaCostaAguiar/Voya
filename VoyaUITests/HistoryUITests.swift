import XCTest

final class HistoryUITests: VoyaUITestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        launch()
    }

    func testEmptyHistory() {
        wait(app.tabBars.buttons["Histórico"]).tap()
        wait(element("history.empty"))
    }

    func testTripDetailAndDelete() {
        finishTrip(destinationIndex: 0)
        wait(app.buttons["summary.done"]).tap()
        wait(app.tabBars.buttons["Histórico"]).tap()
        wait(app.buttons["history.row.0"]).tap()
        wait(element("summary.price"))
        wait(app.buttons["history.delete"]).tap()
        wait(element("history.empty"))
    }

    func testSwipingAnEntryToTheLeftDeletesIt() {
        finishTrip(destinationIndex: 0)
        wait(app.buttons["summary.done"]).tap()
        openTab("Histórico")
        let row = wait(app.buttons["history.row.0"])
        row.swipeLeft()
        let delete = wait(app.buttons["history.swipe_delete"])
        XCTAssertEqual(delete.label, "Excluir")
        delete.tap()
        wait(element("history.empty"))
    }

    func testSwipingKeepsTheOtherEntries() {
        finishTrip(destinationIndex: 0)
        wait(app.buttons["summary.done"]).tap()
        finishTrip(destinationIndex: 1)
        wait(app.buttons["summary.done"]).tap()
        openTab("Histórico")
        wait(app.buttons["history.row.1"])
        wait(app.buttons["history.row.0"]).swipeLeft()
        wait(app.buttons["history.swipe_delete"]).tap()
        waitForState(app.buttons["history.row.1"], predicate: "exists == false")
        XCTAssertTrue(app.buttons["history.row.0"].exists)
        XCTAssertFalse(element("history.empty").exists)
    }
}
