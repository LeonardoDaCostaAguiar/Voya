import XCTest

final class RideFlowUITests: VoyaUITestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        launch()
    }

    func testFieldsAreShownUnderNavigationBar() {
        let origin = wait(originField)
        let destination = wait(destinationField)
        let navigationBar = app.navigationBars["Voya"]
        XCTAssertTrue(navigationBar.exists)
        XCTAssertGreaterThanOrEqual(origin.frame.minY, navigationBar.frame.maxY)
        XCTAssertLessThan(origin.frame.minY, destination.frame.minY)
        XCTAssertLessThan(origin.frame.minY, app.frame.height / 3)
        XCTAssertTrue(app.tabBars.buttons["Corrida"].exists)
        XCTAssertTrue(app.tabBars.buttons["Histórico"].exists)
        XCTAssertTrue(element("map.placeholder").exists)
    }

    func testOriginStartsFilledWithCurrentAddress() {
        let origin = wait(originField)
        waitForState(origin, predicate: "value == '\(Self.currentAddress)'")
        XCTAssertEqual(origin.placeholderValue, "De onde partimos?")
        XCTAssertEqual(destinationField.placeholderValue, "Para onde vamos?")
    }

    func testDestinationAutocompleteShowsSuggestions() {
        type("Pa", into: destinationField)
        wait(app.buttons["ride.suggestion.0"])
        XCTAssertTrue(app.buttons["ride.suggestion.1"].exists)
        XCTAssertTrue(app.buttons["ride.suggestion.2"].exists)
    }

    func testSelectingDestinationShowsQuote() {
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        XCTAssertTrue(element("ride.quote.distance").exists)
        XCTAssertTrue(element("ride.quote.time").exists)
        XCTAssertTrue(element("ride.quote.fare").label.contains("R$"))
        XCTAssertEqual(element("map.placeholder").value as? String, "Destino")
    }

    func testQuotePanelRemainsScrollableAfterChoosingDestination() {
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        scrollTo(app.buttons["ride.request"])
        XCTAssertTrue(app.buttons["ride.request"].isHittable)
    }

    func testFieldsDisappearOnceTheDestinationIsChosen() {
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        waitForState(destinationField, predicate: "exists == false")
        waitForState(originField, predicate: "exists == false")
        wait(app.buttons["ride.cancel"]).tap()
        wait(destinationField)
        wait(originField)
    }

    func testQuoteShowsOriginalPriceAndDiscountOnComfortOnly() {
        relaunch(discount: 30)
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        let original = wait(element("ride.quote.original_fare"))
        let discount = wait(element("ride.quote.discount"))
        XCTAssertTrue(original.label.contains("R$"))
        XCTAssertTrue(discount.label.contains("-30%"))
        XCTAssertNotEqual(original.label, element("ride.quote.fare").label)
        XCTAssertFalse(element("ride.category.aurora.original_fare").exists)
    }

    func testAuroraHasNoDiscountEvenWhenComfortDoes() {
        relaunch(discount: 30)
        chooseDestination(index: 0)
        let comfortOriginal = amount(wait(element("ride.quote.original_fare")).label) ?? 0
        wait(element("ride.category.aurora")).tap()
        waitForState(element("ride.category.aurora"), predicate: "isSelected == true")
        XCTAssertFalse(element("ride.quote.original_fare").exists)
        let aurora = amount(wait(element("ride.quote.fare")).label) ?? 0
        XCTAssertEqual(aurora, comfortOriginal * 1.3, accuracy: 0.02)
        XCTAssertTrue(wait(element("ride.category.comfort.original_fare")).exists)
        XCTAssertTrue(element("ride.quote.discount").exists)
    }
    func testQuoteWithoutDiscountShowsOnlyTheFullPrice() {
        relaunch(discount: 0)
        chooseDestination(index: 0)
        XCTAssertTrue(wait(element("ride.quote.fare")).label.contains("R$"))
        XCTAssertFalse(element("ride.quote.original_fare").exists)
        XCTAssertFalse(element("ride.quote.discount").exists)
    }

    func testRouteDisappearsWhenQuoteIsCancelled() {
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        XCTAssertEqual(element("map.placeholder").value as? String, "Destino")
        wait(app.buttons["ride.cancel"]).tap()
        waitForState(app.buttons["ride.request"], predicate: "exists == false")
        XCTAssertEqual(element("map.placeholder").value as? String, "Localização atual")
    }

    func testCancelQuoteClearsDestination() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.cancel"]).tap()
        wait(destinationField)
        waitForState(destinationField, predicate: "value == 'Para onde vamos?' OR value == ''")
        XCTAssertFalse(app.buttons["ride.request"].exists)
    }

    func testCustomOriginCanBeChosenAndReset() {
        wait(originField)
        waitForState(originField, predicate: "value == '\(Self.currentAddress)'")
        type("Me", into: originField)
        tapWhenHittable(app.buttons["ride.suggestion.2"])
        waitForState(originField, predicate: "value == 'Mercado Municipal de São Paulo'")
        wait(app.buttons["ride.use_current_location"]).tap()
        waitForState(originField, predicate: "value == '\(Self.currentAddress)'")
        waitForState(app.buttons["ride.use_current_location"], predicate: "exists == false")
    }

    func testCurrentLocationButtonIsRightBelowOriginField() {
        wait(originField).tap()
        let button = wait(app.buttons["ride.use_current_location"])
        XCTAssertGreaterThanOrEqual(button.frame.minY, originField.frame.maxY - 2)
        XCTAssertLessThan(button.frame.minY - originField.frame.maxY, 24)
        XCTAssertLessThan(button.frame.maxY, destinationField.frame.minY + 2)
    }

    func testTabBarHidesWhenRidePanelAppearsAndReturnsOnCancel() {
        XCTAssertTrue(wait(app.tabBars.buttons["Corrida"]).exists)
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        waitForState(app.tabBars.firstMatch, predicate: "exists == false")
        wait(app.buttons["ride.cancel"]).tap()
        wait(app.tabBars.buttons["Histórico"])
    }

    func testTabBarStaysHiddenDuringTrip() {
        requestAndStartTrip(destinationIndex: 1)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        triggerEmergencyStop()
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    func testCurrentLocationButtonAppearsWhenOriginIsFocused() {
        wait(originField).tap()
        wait(app.buttons["ride.use_current_location"])
    }

    func testCurrentLocationButtonIsHiddenByDefault() {
        wait(originField)
        XCTAssertFalse(app.buttons["ride.use_current_location"].exists)
    }

    func testQuoteWithCustomOriginShowsFare() {
        type("Me", into: originField)
        tapWhenHittable(app.buttons["ride.suggestion.2"])
        chooseDestination(index: 1)
        wait(element("ride.quote.fare"))
    }

    func testRouteStaysOnMapWhileCarComesAndDuringTrip() {
        relaunch(slowly: true)
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        wait(element("ride.approach.fare"))
        XCTAssertEqual(element("map.placeholder").value as? String, "Seu carro está a caminho, Destino")
        wait(app.buttons["ride.start"], timeout: 30)
        XCTAssertEqual(element("map.placeholder").value as? String, "Seu carro está a caminho, Destino")
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.emergency"])
        XCTAssertEqual(element("map.placeholder").value as? String, "Seu carro está a caminho, Corrida em andamento")
    }

    func testApproachPanelShowsPriceDurationAndArrival() {
        relaunch(slowly: true, discount: 30)
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        let fare = wait(element("ride.approach.fare"))
        XCTAssertFalse(app.buttons["ride.start"].exists)
        XCTAssertFalse(app.buttons["ride.problem"].exists)
        XCTAssertTrue(fare.label.contains("R$"))
        XCTAssertTrue(element("ride.quote.original_fare").exists)
        XCTAssertTrue(wait(element("ride.approach.duration")).exists)
        XCTAssertTrue(wait(element("ride.approach.arrival")).exists)
        XCTAssertTrue(element("ride.approach.eta").exists)
        XCTAssertTrue(element("ride.approach.distance").exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "approach-panel-car-background"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        wait(app.buttons["ride.start"], timeout: 30)
    }

    func testArrivedPanelLayout() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        let start = wait(app.buttons["ride.start"], timeout: 30)
        let dirty = wait(app.buttons["ride.problem"])
        let cancel = wait(app.buttons["ride.cancel"])
        XCTAssertGreaterThan(start.frame.width, dirty.frame.width)
        XCTAssertEqual(start.frame.height, 56, accuracy: 1)
        XCTAssertEqual(dirty.frame.height, 56, accuracy: 1)
        XCTAssertEqual(cancel.frame.height, 56, accuracy: 1)
        XCTAssertLessThan(dirty.frame.maxY, start.frame.minY)
        XCTAssertLessThan(cancel.frame.maxY, start.frame.minY)
        XCTAssertLessThan(dirty.frame.maxX, cancel.frame.minX)
        XCTAssertEqual(dirty.frame.minY, cancel.frame.minY, accuracy: 1)
        let duration = wait(element("ride.arrived.duration"))
        let arrival = wait(element("ride.arrived.arrival"))
        XCTAssertTrue(duration.exists)
        XCTAssertTrue(arrival.exists)
        XCTAssertLessThan(duration.frame.maxY, dirty.frame.minY)
        XCTAssertLessThan(arrival.frame.maxY, dirty.frame.minY)
    }

    func testReportingABlockingProblemBringsAnotherCarToStartTheTrip() {
        relaunch(slowly: true)
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        let start = wait(app.buttons["ride.start"], timeout: 30)
        reportProblem("dirtyInterior")
        waitForState(start, predicate: "exists == false")
        wait(app.buttons["ride.cancel"])
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.emergency"])
        XCTAssertFalse(app.buttons["ride.problem"].exists)
    }

    func testProblemSheetListsEveryCategoryAndIssue() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        wait(app.buttons["ride.start"], timeout: 30)
        wait(app.buttons["ride.problem"]).tap()
        wait(app.buttons["problem.close"])
        let issues = ["doorNotUnlocked", "doorOperation", "appOffline", "stoppedFar", "unsafeStop", "cannotFindVehicle", "dirtyInterior", "forgottenItem", "cabinClimate", "vehicleMoved", "unsafeStreet"]
        for issue in issues {
            let row = app.buttons["problem.issue.\(issue)"]
            scrollTo(row)
            XCTAssertTrue(row.exists, issue)
        }
        for title in ["Acesso e travas", "Localização e chegada", "Cabine e condições do veículo", "Comportamento do veículo e segurança"] {
            XCTAssertTrue(app.staticTexts[title].exists || app.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch.exists, title)
        }
        tapWhenHittable(app.buttons["problem.close"])
        waitForState(app.buttons["problem.close"], predicate: "exists == false")
        XCTAssertTrue(app.buttons["ride.start"].exists)
    }

    func testAnyReportedProblemBringsAnotherCar() {
        relaunch(slowly: true)
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        let start = wait(app.buttons["ride.start"], timeout: 30)
        reportProblem("cabinClimate")
        waitForState(start, predicate: "exists == false")
        XCTAssertFalse(app.alerts.firstMatch.exists)
        wait(app.buttons["ride.start"], timeout: 30)
    }
    func testChangingTheRouteAsksForConfirmationAboutThePrice() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.change_route"]).tap()
        let alert = wait(app.alerts.firstMatch)
        XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label CONTAINS 'preço estimado'")).firstMatch.exists)
        alert.buttons["Manter rota"].tap()
        waitForState(alert, predicate: "exists == false")
        XCTAssertFalse(app.textFields["ride.route_field"].exists)
        wait(app.buttons["ride.change_route"]).tap()
        wait(app.alerts.firstMatch).buttons["Alterar rota"].tap()
        wait(app.textFields["ride.route_field"])
    }

    func testAuroraRowNeverMentionsDiscount() {
        relaunch(discount: 30)
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        XCTAssertFalse(app.staticTexts["Sem desconto"].exists)
        wait(element("ride.category.aurora")).tap()
        waitForState(element("ride.category.aurora"), predicate: "isSelected == true")
        XCTAssertFalse(app.staticTexts["Sem desconto"].exists)
        XCTAssertFalse(element("ride.category.aurora.original_fare").exists)
    }
    func testTripPanelShowsSpeedTimeAndControls() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        XCTAssertTrue(wait(element("ride.trip.speed")).label.contains("km/h"))
        XCTAssertTrue(wait(element("ride.trip.time")).label.contains("min"))
        XCTAssertTrue(app.buttons["ride.center"].exists)
        XCTAssertTrue(app.buttons["ride.change_route"].exists)
        wait(app.buttons["ride.emergency"])
        XCTAssertFalse(app.buttons["ride.problem"].exists)
        XCTAssertFalse(app.buttons["ride.qr"].exists)
        XCTAssertFalse(element("ride.trip.fare").exists)
        XCTAssertTrue(element("ride.trip.remaining").exists)
        XCTAssertFalse(element("ride.trip.weather").exists)
        XCTAssertFalse(app.staticTexts["Tempo no destino"].exists)
    }
    func testTripSpeedOscillatesBetweenFiftyAndEighty() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        var samples: [Int] = []
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline && (samples.count < 5 || Set(samples).count < 2) {
            if let value = integer(element("ride.trip.speed").label) {
                samples.append(value)
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertGreaterThanOrEqual(samples.count, 5)
        XCTAssertTrue(samples.allSatisfy { (50...80).contains($0) }, "\(samples)")
        XCTAssertGreaterThan(Set(samples).count, 1)
    }

    func testVoyaCenterOpensTheScannerWithAGuideSquare() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.center"]).tap()
        wait(app.buttons["center.scan"]).tap()
        let frame = wait(element("qr.frame"))
        XCTAssertGreaterThan(frame.frame.width, 100)
        XCTAssertEqual(frame.frame.width, frame.frame.height, accuracy: 2)
        XCTAssertTrue(app.buttons["qr.close"].exists)
        let qrDeadline = Date().addingTimeInterval(10)
        while !element("qr.message").exists && !element("qr.hint").exists && Date() < qrDeadline {
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTAssertTrue(element("qr.message").exists || element("qr.hint").exists)
        app.buttons["qr.close"].tap()
        waitForState(element("qr.frame"), predicate: "exists == false")
        XCTAssertTrue(app.buttons["center.close"].exists)
    }

    func testVoyaCenterExplainsHowToPairWithTheQRCode() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.center"]).tap()
        wait(app.buttons["center.scan"])
        XCTAssertTrue(app.staticTexts["Toque em “Escanear código QR” abaixo."].exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Aponte a câmera'")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'confirme o pareamento'")).firstMatch.exists)
    }

    func testVoyaCenterAirConditioningStaysBetween17And25() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.center"]).tap()
        let value = wait(element("center.temp.value"))
        let plus = app.buttons["center.temp.plus"]
        let minus = app.buttons["center.temp.minus"]
        for _ in 0..<12 where plus.isEnabled { plus.tap() }
        waitForState(value, predicate: "label == '25°C'")
        XCTAssertFalse(plus.isEnabled)
        for _ in 0..<12 where minus.isEnabled { minus.tap() }
        waitForState(value, predicate: "label == '17°C'")
        XCTAssertFalse(minus.isEnabled)
        plus.tap()
        waitForState(value, predicate: "label == '18°C'")
    }

    func testVoyaCenterSyncsThePlaylistWithTheChosenService() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.center"]).tap()
        XCTAssertTrue(wait(app.buttons["center.music.appleMusic"]).isSelected)
        XCTAssertTrue(app.buttons["center.music.spotify"].exists)
        XCTAssertFalse(element("center.sync.status").exists)
        scrollTo(app.buttons["center.sync"])
        app.buttons["center.sync"].tap()
        XCTAssertTrue(wait(element("center.sync.status")).label.contains("Playlist sincronizada: Apple Music"))
        app.buttons["center.music.spotify"].tap()
        waitForState(app.buttons["center.music.spotify"], predicate: "isSelected == true")
        app.buttons["center.sync"].tap()
        waitForState(element("center.sync.status"), predicate: "label CONTAINS 'Spotify'")
        tapWhenHittable(app.buttons["center.close"])
        waitForState(app.buttons["center.close"], predicate: "exists == false")
        wait(app.buttons["ride.emergency"])
    }

    func testSeatbeltModalIsCenteredInsteadOfFullscreen() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        let confirm = wait(app.buttons["ride.seatbelt.confirm"], timeout: 10)
        let screen = element("ride.seatbelt.screen")
        XCTAssertTrue(screen.exists)
        XCTAssertEqual(screen.frame.width, min(app.frame.width - 48, 360), accuracy: 2)
        XCTAssertLessThan(screen.frame.height, app.frame.height)
        XCTAssertEqual(screen.frame.midX, app.frame.midX, accuracy: 2)
        XCTAssertEqual(screen.frame.midY, app.frame.midY, accuracy: 2)
        XCTAssertLessThan(confirm.frame.width, app.frame.width)
        XCTAssertEqual(confirm.frame.midX, app.frame.midX, accuracy: 2)
        XCTAssertGreaterThan(confirm.frame.midY, app.frame.midY - app.frame.height * 0.25)
        XCTAssertLessThan(confirm.frame.midY, app.frame.midY + app.frame.height * 0.25)
    }

    func testSeatbeltModalDoesNotCloseWhenTappingOutside() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        wait(app.buttons["ride.seatbelt.confirm"], timeout: 10)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
        XCTAssertTrue(element("ride.seatbelt.screen").exists)
        XCTAssertTrue(app.buttons["ride.seatbelt.confirm"].exists)
    }

    func testEmergencyStopAnnouncesASafeStopAndThenAsksAboutTheSituation() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.emergency"]).tap()
        wait(element("ride.emergency.stopping"))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Parando com segurança'")).firstMatch.exists)
        wait(element("emergency.screen"), timeout: 15)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'simula'")).firstMatch.exists)
        for nature in ["medicalOrSafety", "vehicleDanger", "cabinDiscomfort"] {
            XCTAssertTrue(app.buttons["emergency.nature.\(nature)"].exists, nature)
        }
        XCTAssertTrue(app.staticTexts["O que está acontecendo?"].exists)
        XCTAssertTrue(app.staticTexts["Sem custo extra — o suporte faz parte do Seguro Voya."].exists)
        app.buttons["emergency.nature.vehicleDanger"].tap()
        waitForState(element("emergency.screen"), predicate: "exists == false")
        wait(element("emergency.help_on_way"))
        XCTAssertTrue(app.staticTexts["Ajuda a caminho"].exists)
        XCTAssertTrue(app.staticTexts["Sem custo extra — o suporte faz parte do Seguro Voya."].exists)
        waitForState(app.buttons["emergency.close"], predicate: "exists == false")
        XCTAssertFalse(app.buttons["emergency.nature.medicalOrSafety"].exists)
    }

    func testSelectingEmergencyNatureClosesAssistanceSheetImmediately() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.emergency"]).tap()
        wait(element("emergency.screen"), timeout: 15)
        app.buttons["emergency.nature.vehicleDanger"].tap()
        waitForState(element("emergency.screen"), predicate: "exists == false")
        waitForState(app.buttons["emergency.close"], predicate: "exists == false")
        XCTAssertFalse(app.buttons["emergency.nature.medicalOrSafety"].exists)
        XCTAssertFalse(app.buttons["emergency.nature.vehicleDanger"].exists)
        XCTAssertFalse(app.buttons["emergency.nature.cabinDiscomfort"].exists)
        wait(element("emergency.help_on_way"))
        XCTAssertTrue(app.staticTexts["Ajuda a caminho"].exists)
        XCTAssertTrue(app.staticTexts["Sem custo extra — o suporte faz parte do Seguro Voya."].exists)
    }

    func testAssistanceSheetReopensAfterClosingWithoutAChoiceAndClosesAgainOnSelection() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.emergency"]).tap()
        wait(element("emergency.screen"), timeout: 15)
        app.buttons["emergency.close"].tap()
        waitForState(element("emergency.screen"), predicate: "exists == false")
        wait(app.buttons["ride.emergency.assistance"]).tap()
        wait(element("emergency.screen"))
        XCTAssertTrue(app.buttons["emergency.nature.vehicleDanger"].exists)
        app.buttons["emergency.nature.cabinDiscomfort"].tap()
        waitForState(element("emergency.screen"), predicate: "exists == false")
        waitForState(app.buttons["emergency.close"], predicate: "exists == false")
        wait(element("emergency.help_on_way"))
        XCTAssertTrue(app.staticTexts["Ajuda a caminho"].exists)
    }

    func testMedicalEmergencyShowsHelpOnWayRightAway() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.emergency"]).tap()
        wait(element("emergency.screen"), timeout: 15)
        app.buttons["emergency.nature.medicalOrSafety"].tap()
        waitForState(element("emergency.screen"), predicate: "exists == false")
        let status = wait(element("emergency.help_on_way"))
        XCTAssertTrue(status.exists)
        XCTAssertTrue(wait(app.staticTexts["Ajuda a caminho"]).exists)
        XCTAssertTrue(app.staticTexts["Sem custo extra — o suporte faz parte do Seguro Voya."].exists)
        waitForState(app.buttons["emergency.close"], predicate: "exists == false")
        XCTAssertFalse(app.buttons["emergency.nature.vehicleDanger"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "emergency-help-on-way"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        XCTAssertTrue(wait(app.staticTexts["Ajuda a caminho"]).exists)
        XCTAssertTrue(wait(element("emergency.help_on_way")).exists)
        XCTAssertFalse(app.buttons["ride.resume"].exists)
        XCTAssertFalse(app.buttons["ride.end"].exists)
        XCTAssertFalse(app.buttons["ride.emergency.assistance"].exists)
    }

    func testHelpApproachesAndCompletesTheTripAsEmergency() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        wait(app.buttons["ride.emergency"]).tap()
        wait(element("emergency.screen"), timeout: 15)
        app.buttons["emergency.nature.vehicleDanger"].tap()
        wait(element("emergency.help_on_way"))
        waitForState(element("map.placeholder"), predicate: "value == 'Carro de suporte'")
        wait(element("ride.feedback.price"), timeout: 45)
        XCTAssertFalse(app.buttons["ride.feedback.up"].exists)
        XCTAssertFalse(app.buttons["ride.feedback.down"].exists)
        XCTAssertFalse(app.staticTexts["Sua corrida ocorreu como esperava?"].exists)
        XCTAssertEqual(wait(app.buttons["summary.done"]).label, "Concluir")
        app.buttons["summary.done"].tap()
        XCTAssertTrue(wait(element("summary.status")).label.localizedCaseInsensitiveContains("emergência"))
    }
    func testNoReturnButtonAfterEmergencyNatureSelected() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        triggerEmergencyStop()
        app.buttons["ride.emergency.assistance"].tap()
        wait(element("emergency.screen"))
        XCTAssertTrue(app.buttons["emergency.close"].exists)
        app.buttons["emergency.nature.vehicleDanger"].tap()
        wait(element("emergency.help_on_way"))
        XCTAssertFalse(app.buttons["ride.resume"].exists)
        waitForState(app.buttons["emergency.close"], predicate: "exists == false")
    }

    func testEmergencyStopPanelOffersOnlyAssistance() {
        requestAndStartTrip(destinationIndex: 1)
        triggerEmergencyStop()
        wait(app.buttons["ride.emergency.assistance"])
        XCTAssertFalse(app.buttons["ride.resume"].exists)
        XCTAssertFalse(app.buttons["ride.end"].exists)
    }

    func testChangeRouteWithSearchBar() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        startRouteChange()
        let routeField = wait(app.textFields["ride.route_field"])
        XCTAssertEqual(routeField.placeholderValue, "Novo destino")
        routeField.typeText("Me")
        tapWhenHittable(app.buttons["ride.suggestion.2"])
        waitForState(routeField, predicate: "exists == false")
        wait(app.buttons["ride.emergency"])
        XCTAssertEqual(element("map.placeholder").value as? String, "Seu carro está a caminho, Corrida em andamento")
    }

    func testChangeRouteSearchBarCanBeClosed() {
        relaunch(slowly: true)
        requestAndStartTrip(destinationIndex: 1)
        startRouteChange()
        wait(app.textFields["ride.route_field"])
        wait(app.buttons["ride.route_close"]).tap()
        waitForState(app.textFields["ride.route_field"], predicate: "exists == false")
    }

    func testCompleteTripShowsSummaryAndPersistsInHistory() {
        finishTrip(destinationIndex: 0)
        XCTAssertTrue(element("summary.title").exists)
        wait(app.buttons["summary.done"]).tap()
        wait(app.tabBars.buttons["Histórico"]).tap()
        wait(app.buttons["history.row.0"])
    }

    func testCancellingAfterCarArrivedAsksForConfirmation() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        wait(app.buttons["ride.start"], timeout: 30)
        app.buttons["ride.cancel"].tap()
        let alert = app.alerts.firstMatch
        wait(alert)
        XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label CONTAINS 'taxa mínima'")).firstMatch.exists)
        XCTAssertTrue(alert.buttons["Manter corrida"].exists)
        XCTAssertTrue(alert.buttons["Cancelar mesmo assim"].exists)
        alert.buttons["Manter corrida"].tap()
        waitForState(alert, predicate: "exists == false")
        XCTAssertTrue(app.buttons["ride.start"].exists)
        app.buttons["ride.cancel"].tap()
        wait(app.alerts.firstMatch).buttons["Cancelar mesmo assim"].tap()
        waitForState(app.buttons["ride.start"], predicate: "exists == false")
        wait(app.tabBars.buttons["Histórico"]).tap()
        wait(element("history.row.0"))
    }

    func testCancellingWhileCarApproachesAsksForConfirmation() {
        relaunch(slowly: true)
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        wait(element("ride.approach.fare"))
        app.buttons["ride.cancel"].tap()
        let alert = wait(app.alerts.firstMatch)
        alert.buttons["Manter corrida"].tap()
        waitForState(alert, predicate: "exists == false")
        XCTAssertTrue(element("ride.approach.fare").exists)
    }

    func testCancellingAfterReportingAProblemIsFree() {
        relaunch(slowly: true)
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        wait(app.buttons["ride.start"], timeout: 30)
        let vehicleLabel = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "VY-")).firstMatch
        let reportedVehicle = vehicleLabel.label
        var replacementProven = false
        for _ in 0..<3 where !replacementProven {
            reportProblem("forgottenItem")
            waitForState(app.buttons["problem.close"], predicate: "exists == false")
            let deadline = Date().addingTimeInterval(6)
            while Date() < deadline {
                let currentVehicle = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "VY-")).firstMatch
                if element("ride.replacing").exists || element("ride.approach.eta").exists || (currentVehicle.exists && currentVehicle.label != reportedVehicle) {
                    replacementProven = true
                    break
                }
                if app.buttons["ride.problem"].exists && app.buttons["ride.start"].exists {
                    break
                }
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
        if !replacementProven {
            let treeAttachment = XCTAttachment(string: app.debugDescription)
            treeAttachment.name = "replacement-not-dispatched-tree"
            treeAttachment.lifetime = .keepAlways
            add(treeAttachment)
            let screenshotAttachment = XCTAttachment(screenshot: app.screenshot())
            screenshotAttachment.name = "replacement-not-dispatched-screenshot"
            screenshotAttachment.lifetime = .keepAlways
            add(screenshotAttachment)
        }
        XCTAssertTrue(replacementProven, "Replacement vehicle was not dispatched after the reported problem")
        cancelUntilQuoteReturns()
        XCTAssertTrue(app.buttons["ride.request"].exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }
    func testQuoteOffersComfortAndAuroraWithThirtyPercentSurcharge() {
        relaunch(discount: 0)
        chooseDestination(index: 0)
        let comfort = wait(element("ride.quote.fare"))
        let aurora = wait(element("ride.category.aurora.fare"))
        XCTAssertTrue(wait(element("ride.category.comfort")).exists)
        XCTAssertTrue(wait(element("ride.category.aurora")).exists)
        let comfortPrice = try? XCTUnwrap(amount(comfort.label))
        let auroraPrice = try? XCTUnwrap(amount(aurora.label))
        XCTAssertNotNil(comfortPrice)
        XCTAssertNotNil(auroraPrice)
        if let comfortPrice, let auroraPrice {
            XCTAssertEqual(auroraPrice, comfortPrice * 1.3, accuracy: 0.02)
        }
    }

    func testComfortIsSelectedByDefaultAndAuroraCanBeChosen() {
        chooseDestination(index: 0)
        let comfort = wait(element("ride.category.comfort"))
        let aurora = wait(element("ride.category.aurora"))
        XCTAssertTrue(comfort.isSelected)
        XCTAssertFalse(aurora.isSelected)
        aurora.tap()
        waitForState(aurora, predicate: "isSelected == true")
        XCTAssertFalse(comfort.isSelected)
        XCTAssertTrue(element("ride.quote.fare").label.contains("R$"))
    }

    func testAuroraPriceStaysThirtyPercentAboveComfortAfterSwitching() {
        relaunch(discount: 0)
        chooseDestination(index: 0)
        let comfortBefore = amount(wait(element("ride.quote.fare")).label) ?? 0
        wait(element("ride.category.aurora")).tap()
        waitForState(element("ride.category.aurora"), predicate: "isSelected == true")
        let auroraSelected = amount(wait(element("ride.quote.fare")).label) ?? 0
        XCTAssertEqual(auroraSelected, comfortBefore * 1.3, accuracy: 0.02)
    }

    func testPaymentRowShowsVoyaCardWithPointsByDefault() {
        chooseDestination(index: 0)
        let row = wait(app.buttons["ride.payment"])
        XCTAssertTrue(row.label.contains("Cartão Voya"))
        XCTAssertTrue(row.label.contains("pontos"))
    }

    func testPaymentSheetListsOnlyCreditCardsAndVoyaCard() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.payment"]).tap()
        wait(app.buttons["payment.option.voya-card"])
        XCTAssertTrue(app.buttons["payment.option.credit-visa-4242"].exists)
        XCTAssertTrue(app.buttons["payment.option.credit-mastercard-8812"].exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'payment.option.' AND NOT (identifier IN {'payment.option.voya-card','payment.option.credit-visa-4242','payment.option.credit-mastercard-8812'})")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Apenas cartões de crédito'")).firstMatch.exists)
        XCTAssertTrue(element("ride.payment.points").exists)
        XCTAssertTrue(app.buttons["payment.option.voya-card"].isSelected)
    }

    func testChoosingCreditCardUpdatesRowAndRemovesPoints() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.payment"]).tap()
        wait(app.buttons["payment.option.credit-visa-4242"]).tap()
        waitForState(app.buttons["payment.option.credit-visa-4242"], predicate: "isSelected == true")
        wait(app.buttons["payment.done"]).tap()
        waitForState(app.buttons["payment.done"], predicate: "exists == false")
        let row = wait(app.buttons["ride.payment"])
        XCTAssertTrue(row.label.contains("Visa"))
        XCTAssertFalse(row.label.contains("pontos"))
    }

    func testFeedbackPanelAsksIfTheTripWentAsExpected() {
        requestAndStartTrip(destinationIndex: 0)
        let up = wait(app.buttons["ride.feedback.up"], timeout: 45)
        XCTAssertTrue(app.buttons["ride.feedback.down"].exists)
        XCTAssertTrue(element("ride.feedback.price").label.contains("R$"))
        XCTAssertTrue(app.staticTexts["Sua corrida ocorreu como esperava?"].exists)
        up.tap()
        wait(element("summary.price"))
        XCTAssertTrue(wait(element("summary.feedback")).label.contains("Sim"))
        wait(app.buttons["summary.done"]).tap()
        wait(destinationField)
    }

    func testThumbsDownIsRecordedInSummary() {
        requestAndStartTrip(destinationIndex: 0)
        wait(app.buttons["ride.feedback.down"], timeout: 45).tap()
        wait(element("summary.price"))
        XCTAssertTrue(wait(element("summary.feedback")).label.contains("Não"))
        wait(app.buttons["summary.done"]).tap()
    }

    func testSummaryShowsDateAndTimeInSeparateFields() {
        finishTrip(destinationIndex: 0)
        let date = wait(element("summary.date"))
        let time = wait(element("summary.time"))
        XCTAssertFalse(date.label.contains(":"))
        XCTAssertTrue(time.label.contains(":"))
        XCTAssertNotEqual(date.frame.minY, 0)
    }

    func testSummarySeparatesTotalSpentFromTotalSaved() {
        relaunch(discount: 30)
        finishTrip(destinationIndex: 0)
        let spent = wait(element("summary.price"))
        let saved = wait(element("summary.saved"))
        XCTAssertTrue(spent.label.contains("R$"))
        XCTAssertTrue(saved.label.contains("R$"))
        XCTAssertGreaterThan(amount(saved.label) ?? 0, 0)
        XCTAssertLessThan(spent.frame.minX, saved.frame.minX)
    }

    func testAuroraTripHidesTheTotalSaved() {
        relaunch(discount: 30)
        chooseDestination(index: 0)
        wait(element("ride.category.aurora")).tap()
        waitForState(element("ride.category.aurora"), predicate: "isSelected == true")
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.feedback.up"], timeout: 45).tap()
        wait(element("summary.price"))
        XCTAssertFalse(element("summary.saved").exists)
        XCTAssertFalse(app.staticTexts["Total economizado"].exists)
    }
    func testHistoryShowsTotalSpentAndTotalSavedSeparately() {
        relaunch(discount: 30)
        finishTrip(destinationIndex: 0)
        wait(app.buttons["summary.done"]).tap()
        openTab("Histórico")
        let total = wait(element("history.total"))
        let saved = wait(element("history.saved"))
        XCTAssertTrue(total.label.contains("R$"))
        XCTAssertGreaterThan(amount(saved.label) ?? 0, 0)
    }

    func testHistoryHidesTotalSavedWhenNothingWasSaved() {
        relaunch(discount: 30)
        chooseDestination(index: 0)
        wait(element("ride.category.aurora")).tap()
        waitForState(element("ride.category.aurora"), predicate: "isSelected == true")
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.feedback.up"], timeout: 45).tap()
        wait(app.buttons["summary.done"]).tap()
        openTab("Histórico")
        wait(element("history.total"))
        XCTAssertFalse(element("history.saved").exists)
        XCTAssertFalse(app.staticTexts["Total economizado"].exists)
    }

    func testAuroraTripIsRecordedInSummary() {
        chooseDestination(index: 0)
        wait(element("ride.category.aurora")).tap()
        waitForState(element("ride.category.aurora"), predicate: "isSelected == true")
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.feedback.up"], timeout: 45).tap()
        wait(element("summary.service"))
        XCTAssertTrue(element("summary.service").label.contains("Aurora"))
    }

    func testComfortWithoutDiscountAlsoHidesTheTotalSaved() {
        relaunch(discount: 0)
        finishTrip(destinationIndex: 0)
        XCTAssertTrue(wait(element("summary.price")).label.contains("R$"))
        XCTAssertFalse(element("summary.saved").exists)
    }

    func testCategoryRowsExplainEachService() {
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        XCTAssertTrue(app.staticTexts["O Comfort é o serviço padrão, pensado para quem busca praticidade."].exists)
        XCTAssertTrue(app.staticTexts["Aurora é a opção premium, com recursos ampliados e uma experiência ainda mais completa."].exists)
    }

    func testFeedbackPanelOffersASkipButton() {
        requestAndStartTrip(destinationIndex: 0)
        wait(app.buttons["ride.feedback.up"], timeout: 45)
        let cancel = wait(app.buttons["ride.feedback.cancel"])
        XCTAssertEqual(cancel.label, "Pular avaliação")
        cancel.tap()
        wait(element("summary.price"))
        XCTAssertFalse(element("summary.feedback").exists)
        wait(app.buttons["summary.done"]).tap()
        wait(destinationField)
    }

    func testMapShowsA3DChaseViewAutomaticallyWhenTheTripStarts() {
        requestAndStartTrip(destinationIndex: 1)
        XCTAssertFalse(app.buttons["map.mode"].exists)
        XCTAssertTrue((element("map.placeholder").value as? String ?? "").contains("Corrida em andamento"))
    }

    func testMapModeButtonIsNeverShown() {
        chooseDestination(index: 0)
        wait(element("ride.quote.fare"))
        XCTAssertFalse(app.buttons["map.mode"].exists)
        wait(app.buttons["ride.request"]).tap()
        wait(app.buttons["ride.start"], timeout: 30)
        XCTAssertFalse(app.buttons["map.mode"].exists)
    }

    func testSeatbeltScreenAppearsBeforeTripStarts() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        let control = wait(app.buttons["ride.start"], timeout: 30)
        let start = control.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        let shortEnd = control.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: shortEnd)
        XCTAssertFalse(element("ride.seatbelt.screen").exists)
        slideToStart()
        let seatbelt = wait(element("ride.seatbelt.screen"))
        XCTAssertTrue(seatbelt.exists)
        let confirm = wait(app.buttons["ride.seatbelt.confirm"])
        XCTAssertEqual(confirm.label, "Já coloquei o cinto")
        confirm.tap()
        wait(app.buttons["ride.emergency"])
        XCTAssertFalse(element("ride.seatbelt.screen").exists)
    }

    func testSlideToStartExposesAccessibleLabel() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.request"]).tap()
        let control = wait(app.buttons["ride.start"], timeout: 30)
        XCTAssertEqual(control.label, "Iniciar corrida")
        XCTAssertTrue(control.isEnabled)
    }

    func testVoyaCardImageOpensTheRewardsCatalog() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.payment"]).tap()
        wait(app.buttons["payment.card_image"]).tap()
        wait(element("rewards.screen"))
        XCTAssertTrue(element("rewards.balance").exists)
        let iphone = element("rewards.item.iphone")
        scrollTo(iphone)
        XCTAssertTrue(iphone.label.contains("iPhone 16 Pro"))
        XCTAssertTrue(iphone.label.contains("1.850.000"))
        XCTAssertTrue(iphone.label.contains("Faltam"))
        for title in ["Eletrônicos", "Perfumaria", "Cupons de serviços", "Viagens e lazer", "Casa e cozinha", "Esporte e bem-estar"] {
            let header = app.staticTexts[title]
            scrollTo(header)
            XCTAssertTrue(header.exists, title)
        }
        tapWhenHittable(app.buttons["rewards.close"])
        waitForState(element("rewards.screen"), predicate: "exists == false")
        XCTAssertTrue(app.buttons["payment.done"].exists)
    }

    func testPaymentSheetIsAsTallAsItsContent() {
        chooseDestination(index: 0)
        wait(app.buttons["ride.payment"]).tap()
        let done = wait(app.buttons["payment.done"])
        let window = app.windows.firstMatch
        let deadline = Date().addingTimeInterval(10)
        while done.frame.maxY >= window.frame.maxY && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTAssertLessThan(done.frame.maxY, window.frame.maxY)
        XCTAssertGreaterThan(done.frame.minY, app.windows.firstMatch.frame.height * 0.3)
    }
}
