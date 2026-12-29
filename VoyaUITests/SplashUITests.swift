import XCTest

final class SplashUITests: VoyaUITestCase {
    func testSplashAppearsThenShowsApp() {
        launch(extraArguments: ["-show-splash"])
        wait(element("splash.screen"), timeout: 15)
        waitForState(element("splash.screen"), predicate: "exists == false", timeout: 20)
        wait(destinationField)
    }

    func testSplashShowsOnlyTheLogoAcrossLanguages() {
        for attempt in 0..<2 {
            launch(language: "es", locale: "es_ES", extraArguments: ["-show-splash"])
            let splash = element("splash.screen")
            let logo = splash.descendants(matching: .any)["brand.logo"]
            let deadline = Date().addingTimeInterval(15)
            var observed = false
            while Date() < deadline {
                if splash.exists && logo.exists {
                    observed = true
                    break
                }
                if destinationField.exists {
                    break
                }
                Thread.sleep(forTimeInterval: 0.1)
            }
            if observed {
                XCTAssertFalse(splash.staticTexts["Movilidad inteligente"].exists)
                XCTAssertFalse(splash.staticTexts["Tu camino, tu tiempo"].exists)
                return
            }
            if attempt == 0 {
                app.terminate()
            }
        }
        XCTFail("Splash with logo was never observed")
    }

    func testSplashIsSkippedInRegularUITests() {
        launch()
        wait(destinationField)
        XCTAssertFalse(element("splash.screen").exists)
    }

    func testLogoIsShownInNavigationBar() {
        launch()
        wait(destinationField)
        let logo = app.navigationBars.descendants(matching: .any)["brand.logo"]
        XCTAssertTrue(logo.waitForExistence(timeout: 5))
        let navigationBar = app.navigationBars.firstMatch
        XCTAssertLessThanOrEqual(logo.frame.height, navigationBar.frame.height - 10)
        XCTAssertEqual(logo.frame.height, 31.2, accuracy: 1)
    }

    func testMainScreenIsNotShownWhileTheVideoPlays() {
        launch(extraArguments: ["-show-splash"])
        wait(element("splash.screen"), timeout: 15)
        XCTAssertFalse(destinationField.isHittable)
        XCTAssertTrue(element("splash.screen").exists)
        waitForState(element("splash.screen"), predicate: "exists == false", timeout: 20)
        wait(destinationField)
    }
}
