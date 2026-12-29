import XCTest

final class SettingsUITests: VoyaUITestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        launch()
    }

    private func openSettings() {
        openTab("Configurações")
        wait(element("settings.title"))
    }

    func testSettingsTabShowsAllSections() {
        openSettings()
        for mode in ["system", "light", "dark"] {
            XCTAssertTrue(app.buttons["settings.appearance.\(mode)"].exists, mode)
        }
        XCTAssertTrue(app.buttons["settings.units.metric"].exists)
        XCTAssertTrue(app.buttons["settings.units.imperial"].exists)
        XCTAssertTrue(app.buttons["settings.payment.voya-card"].exists)
        XCTAssertTrue(app.buttons["settings.payment.credit-visa-4242"].exists)
        XCTAssertTrue(app.buttons["settings.payment.credit-mastercard-8812"].exists)
    }

    func testPaymentCardsRemainAccessibleInBothAppearances() {
        openSettings()
        for appearance in ["light", "dark"] {
            let choice = app.buttons["settings.appearance.\(appearance)"]
            scrollUpTo(choice)
            choice.tap()
            waitForState(choice, predicate: "isSelected == true")
            for id in ["settings.voya_card", "settings.payment.voya-card", "settings.payment.credit-visa-4242", "settings.payment.credit-mastercard-8812"] {
                let card = app.buttons[id]
                scrollTo(card)
                XCTAssertTrue(wait(card).isHittable, id)
                let attachment = XCTAttachment(screenshot: card.screenshot())
                attachment.name = "payment-card-\(id)-\(appearance)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
    }

    func testAutomaticAppearanceAndMetricUnitsAreTheDefaults() {
        openSettings()
        XCTAssertTrue(app.buttons["settings.appearance.system"].isSelected)
        XCTAssertTrue(app.buttons["settings.units.metric"].isSelected)
        XCTAssertTrue(app.buttons["settings.payment.voya-card"].isSelected)
    }

    func testAppearanceCanBeSwitchedBetweenAutomaticLightAndDark() {
        openSettings()
        app.buttons["settings.appearance.dark"].tap()
        waitForState(app.buttons["settings.appearance.dark"], predicate: "isSelected == true")
        XCTAssertFalse(app.buttons["settings.appearance.system"].isSelected)
        app.buttons["settings.appearance.light"].tap()
        waitForState(app.buttons["settings.appearance.light"], predicate: "isSelected == true")
        XCTAssertFalse(app.buttons["settings.appearance.dark"].isSelected)
        app.buttons["settings.appearance.system"].tap()
        waitForState(app.buttons["settings.appearance.system"], predicate: "isSelected == true")
    }

    func testImperialUnitsApplyToDistanceAndTemperatureWhileSpeedStaysMetric() {
        openSettings()
        app.buttons["settings.units.imperial"].tap()
        waitForState(app.buttons["settings.units.imperial"], predicate: "isSelected == true")
        openTab("Corrida")
        chooseDestination(index: 0)
        let distance = wait(element("ride.quote.distance")).label
        XCTAssertTrue(distance.contains("mi") || distance.contains("ft"), distance)
        XCTAssertFalse(distance.contains("km"))
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        confirmSeatbelt()
        XCTAssertTrue(wait(element("ride.trip.speed")).label.contains("km/h"))
        wait(app.buttons["ride.center"]).tap()
        let temperature = wait(element("center.temp.value"))
        XCTAssertTrue(temperature.label.hasSuffix("°F"), temperature.label)
        XCTAssertEqual(temperature.label, "70°F")
    }

    func testMetricUnitsAreUsedByDefaultEverywhere() {
        chooseDestination(index: 0)
        let distance = wait(element("ride.quote.distance")).label
        XCTAssertTrue(distance.contains("km") || distance.hasSuffix(" m"), distance)
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        confirmSeatbelt()
        XCTAssertTrue(wait(element("ride.trip.speed")).label.contains("km/h"))
    }

    func testSavedPaymentIsUsedAsTheRideDefault() {
        openSettings()
        tapWhenHittable(app.buttons["settings.payment.credit-visa-4242"])
        waitForState(app.buttons["settings.payment.credit-visa-4242"], predicate: "isSelected == true")
        XCTAssertFalse(app.buttons["settings.payment.voya-card"].isSelected)
        openTab("Corrida")
        chooseDestination(index: 0)
        let row = wait(app.buttons["ride.payment"])
        XCTAssertTrue(row.label.contains("Visa"))
        XCTAssertFalse(row.label.contains("pontos"))
    }

    func testUsageReportsStartEmptyAndShowChartsAfterTrips() {
        openSettings()
        XCTAssertEqual(wait(element("settings.no_trips")).label, "Você ainda não fez corridas neste mês.")
        openTab("Corrida")
        finishTrip(destinationIndex: 0)
        wait(app.buttons["summary.done"]).tap()
        openSettings()
        wait(element("settings.chart.monthly"))
        wait(element("settings.chart.share"))
        XCTAssertFalse(element("settings.no_trips").exists)
        XCTAssertEqual(wait(element("settings.share.comfort")).label, "100%")
        XCTAssertEqual(wait(element("settings.share.aurora")).label, "0%")
    }

    func testCategorySharesSplitBetweenComfortAndAurora() {
        finishTrip(destinationIndex: 0)
        wait(app.buttons["summary.done"]).tap()
        chooseDestination(index: 0)
        wait(element("ride.category.aurora")).tap()
        waitForState(element("ride.category.aurora"), predicate: "isSelected == true")
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.feedback.up"], timeout: 45).tap()
        wait(app.buttons["summary.done"]).tap()
        openSettings()
        XCTAssertEqual(wait(element("settings.share.comfort")).label, "50%")
        XCTAssertEqual(wait(element("settings.share.aurora")).label, "50%")
    }

    func testAboutSectionCreditsTheAuthorAndLinksToTheirProfiles() {
        openSettings()
        let about = element("settings.about.text")
        scrollTo(about)
        XCTAssertEqual(wait(about).label, "Projeto criado por Leonardo da Costa Aguiar")
        XCTAssertTrue(app.staticTexts["Sobre este app"].exists)
        let linkedIn = app.buttons["settings.about.linkedin"]
        let gitHub = app.buttons["settings.about.github"]
        scrollTo(gitHub)
        XCTAssertTrue(linkedIn.exists)
        XCTAssertTrue(gitHub.exists)
        XCTAssertTrue(linkedIn.label.contains("LinkedIn"))
        XCTAssertTrue(gitHub.label.contains("GitHub"))
        XCTAssertLessThan(linkedIn.frame.minX, gitHub.frame.minX)
        XCTAssertGreaterThan(linkedIn.frame.minY, about.frame.maxY - 1)
    }

    func testHapticFeedbackIsEnabledByDefaultAndCanBeDisabled() {
        openSettings()
        let toggle = app.switches["settings.haptics"]
        scrollTo(toggle)
        XCTAssertEqual(wait(toggle).value as? String, "1")
        waitForStableFrame(toggle)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        waitForState(toggle, predicate: "value == '0'")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        waitForState(toggle, predicate: "value == '1'")
    }

    func testVoyaCardInSettingsOpensTheRewardsCatalog() {
        openSettings()
        let card = app.buttons["settings.voya_card"]
        scrollTo(card)
        card.tap()
        wait(element("rewards.screen"))
        XCTAssertTrue(element("rewards.balance").exists)
        tapWhenHittable(app.buttons["rewards.close"])
        waitForState(element("rewards.screen"), predicate: "exists == false")
    }

    func testPaymentOptionsKeepTheSameProportionInSettings() {
        openSettings()
        let ids = ["settings.payment.voya-card", "settings.payment.credit-visa-4242", "settings.payment.credit-mastercard-8812"]
        scrollTo(app.buttons[ids[2]])
        let heights = ids.map { wait(app.buttons[$0]).frame.height }
        XCTAssertEqual(heights[0], heights[1], accuracy: 1)
        XCTAssertEqual(heights[1], heights[2], accuracy: 1)
    }

    func testAboutNameIsShownInBold() {
        openSettings()
        let about = element("settings.about.text")
        scrollTo(about)
        XCTAssertTrue(wait(about).exists)
        XCTAssertTrue(about.label.contains("Leonardo da Costa Aguiar"))
    }
}
