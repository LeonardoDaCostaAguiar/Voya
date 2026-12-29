import XCTest

final class AppearanceUITests: VoyaUITestCase {
    func testLightModeRendersCoreScreens() {
        launch(dark: false)
        verifyCoreScreens(name: "light")
    }

    func testDarkModeRendersCoreScreens() {
        launch(dark: true)
        verifyCoreScreens(name: "dark")
    }

    func testRealMapShowsComfortRearDuringTrip() {
        verifyRearOnRealMap(category: "comfort")
    }

    func testRealMapShowsAuroraRearDuringTrip() {
        verifyRearOnRealMap(category: "aurora")
    }

    private func verifyRearOnRealMap(category: String) {
        launch(extraArguments: ["-uitesting-real-map", "-slow-simulation"])
        chooseDestination(index: 1)
        wait(element("ride.category.\(category)")).tap()
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.emergency"])
        XCTAssertTrue(wait(element("map.live"), timeout: 30).exists)
        attach("map-rear-\(category)")
    }

    private func verifyCoreScreens(name: String) {
        wait(destinationField)
        attach("ride-idle-\(name)")
        wait(app.tabBars.buttons["Histórico"]).tap()
        wait(element("history.empty"))
        attach("history-\(name)")
        wait(app.tabBars.buttons["Corrida"]).tap()
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"])
        attach("ride-quote-\(name)")
        wait(app.buttons["ride.request"]).tap()
        wait(app.buttons["ride.start"], timeout: 30)
        attach("ride-arrived-\(name)")
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.emergency"])
        attach("ride-trip-\(name)")
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
