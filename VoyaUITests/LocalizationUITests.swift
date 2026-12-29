import XCTest

final class LocalizationUITests: VoyaUITestCase {
    private struct Expectation {
        let language: String
        let locale: String
        let ride: String
        let history: String
        let originPlaceholder: String
        let destinationPlaceholder: String
        let request: String
    }

    private let expectations = [
        Expectation(language: "pt-BR", locale: "pt_BR", ride: "Corrida", history: "Histórico", originPlaceholder: "De onde partimos?", destinationPlaceholder: "Para onde vamos?", request: "Chamar carro"),
        Expectation(language: "en", locale: "en_US", ride: "Ride", history: "History", originPlaceholder: "Where are we leaving from?", destinationPlaceholder: "Where to?", request: "Request car"),
        Expectation(language: "es", locale: "es_ES", ride: "Viaje", history: "Historial", originPlaceholder: "¿Desde dónde partimos?", destinationPlaceholder: "¿A dónde vamos?", request: "Pedir auto")
    ]

    func testAllLanguagesShowLocalizedInterface() {
        for expectation in expectations {
            launch(language: expectation.language, locale: expectation.locale)
            wait(app.tabBars.buttons[expectation.ride], timeout: 15)
            XCTAssertTrue(app.tabBars.buttons[expectation.history].exists, expectation.language)
            XCTAssertEqual(wait(originField).placeholderValue, expectation.originPlaceholder, expectation.language)
            XCTAssertEqual(destinationField.placeholderValue, expectation.destinationPlaceholder, expectation.language)
            chooseDestination(index: 0)
            let request = wait(app.buttons["ride.request"])
            XCTAssertEqual(request.label, expectation.request, expectation.language)
            app.terminate()
        }
    }

    func testStartTripButtonLabelPerLanguage() {
        let labels = [("pt-BR", "pt_BR", "Iniciar corrida"), ("en", "en_US", "Start ride"), ("es", "es_ES", "Iniciar viaje")]
        for (language, locale, label) in labels {
            launch(language: language, locale: locale)
            chooseDestination(index: 0)
            wait(app.buttons["ride.request"]).tap()
            let start = wait(app.buttons["ride.start"], timeout: 30)
            XCTAssertEqual(start.label, label, language)
            app.terminate()
        }
    }

    func testArrivalProblemButtonLabelPerLanguage() {
        let labels = [
            ("pt-BR", "pt_BR", "Reportar problema"),
            ("en", "en_US", "Report a problem"),
            ("es", "es_ES", "Reportar un problema")
        ]
        for (language, locale, dirty) in labels {
            launch(language: language, locale: locale)
            chooseDestination(index: 0)
            wait(app.buttons["ride.request"]).tap()
            wait(app.buttons["ride.start"], timeout: 30)
            XCTAssertEqual(wait(app.buttons["ride.problem"]).label, dirty, language)
            app.terminate()
        }
    }

    func testTripActionLabelsPerLanguage() {
        let labels = [
            ("pt-BR", "pt_BR", "Alterar rota", "Parada de emergência", "Novo destino"),
            ("en", "en_US", "Change route", "Emergency stop", "New destination"),
            ("es", "es_ES", "Cambiar ruta", "Parada de emergencia", "Nuevo destino")
        ]
        for (language, locale, route, emergency, newDestination) in labels {
            launch(language: language, locale: locale, extraArguments: ["-slow-simulation"])
            requestAndStartTrip(destinationIndex: 1)
            XCTAssertEqual(app.buttons["ride.change_route"].label, route, language)
            XCTAssertEqual(app.buttons["ride.emergency"].label, emergency, language)
            tapWhenHittable(app.buttons["ride.change_route"])
            wait(app.alerts.firstMatch).buttons[route].tap()
            XCTAssertEqual(wait(app.textFields["ride.route_field"]).placeholderValue, newDestination, language)
            app.terminate()
        }
    }
}
