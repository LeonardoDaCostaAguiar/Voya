import XCTest
@testable import Voya

@MainActor
final class SiriRideRequestTests: XCTestCase {
    private func suggestion(_ title: String, _ subtitle: String) -> PlaceSuggestion {
        PlaceSuggestion(id: title + "|" + subtitle, primaryText: title, secondaryText: subtitle)
    }

    func testCategoryMappingDefaultsToComfort() {
        XCTAssertEqual(SiriVehicleCategory.comfort.vehicleCategory, .comfort)
        XCTAssertEqual(SiriVehicleCategory.aurora.vehicleCategory, .aurora)
        XCTAssertEqual(SiriVehicleCategory.comfort.rawValue, "comfort")
        XCTAssertEqual(SiriVehicleCategory.aurora.rawValue, "aurora")
    }

    func testSingleStrongMatchIsChosenWithoutDisambiguation() {
        let choice = SiriDestinationResolver.choose(
            query: "Shopping Iguatemi Campinas",
            suggestions: [
                suggestion("Shopping Iguatemi Campinas", "Campinas, SP"),
                suggestion("Iguatemi", "São Paulo, SP"),
                suggestion("Mercado Municipal", "Campinas, SP")
            ]
        )
        guard case .single(let chosen) = choice else {
            return XCTFail("Expected a single destination")
        }
        XCTAssertEqual(chosen.primaryText, "Shopping Iguatemi Campinas")
    }

    func testTwoShoppingsWithSameNameAreAmbiguous() {
        let choice = SiriDestinationResolver.choose(
            query: "Shopping Iguatemi",
            suggestions: [
                suggestion("Shopping Iguatemi Campinas", "Campinas, SP"),
                suggestion("Shopping Iguatemi São Paulo", "São Paulo, SP")
            ]
        )
        guard case .ambiguous(let options) = choice else {
            return XCTFail("Expected ambiguity")
        }
        XCTAssertEqual(options.count, 2)
    }

    func testAccentsAndCaseDoNotBlockTheMatch() {
        let choice = SiriDestinationResolver.choose(
            query: "aeroporto de congonhas",
            suggestions: [suggestion("Aeroporto de Congonhas", "São Paulo, SP")]
        )
        guard case .single = choice else {
            return XCTFail("Expected a single destination")
        }
    }

    func testNoPlausibleSuggestionReturnsNone() {
        let choice = SiriDestinationResolver.choose(
            query: "Torre Eiffel",
            suggestions: [suggestion("Mercado Municipal", "Campinas, SP")]
        )
        XCTAssertEqual(choice, .none)
    }

    func testDuplicatesDoNotCreateAmbiguity() {
        let item = suggestion("Parque Ibirapuera", "São Paulo, SP")
        let choice = SiriDestinationResolver.choose(
            query: "Parque Ibirapuera",
            suggestions: [item, item]
        )
        guard case .single = choice else {
            return XCTFail("Expected a single destination")
        }
    }

    func testApproachEstimateRoundsUpToWholeMinutes() {
        XCTAssertEqual(SiriApproachEstimate.minutes(speedMetersPerSecond: 14), 2)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: 61), 2)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: 30), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: 0), 1)
    }

    func testConfirmationDialogSpeaksCategoryDestinationPriceAndMinutes() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "pt-BR", ofType: "lproj"))
        let bundle = try XCTUnwrap(Bundle(path: path))
        let dialog = SiriRideDialog.confirmation(
            category: .aurora,
            destinationTitle: "Shopping Iguatemi Campinas",
            fare: 32.37,
            minutes: 4,
            locale: Locale(identifier: "pt_BR"),
            bundle: bundle
        )
        XCTAssertTrue(dialog.hasPrefix("Aurora para Shopping Iguatemi Campinas:"))
        XCTAssertTrue(dialog.contains("32,37"))
        XCTAssertTrue(dialog.contains("chega em cerca de 4 minutos"))
        XCTAssertTrue(dialog.hasSuffix("Confirmo?"))
    }

    func testConfirmationDialogUsesSingularForOneMinute() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "pt-BR", ofType: "lproj"))
        let bundle = try XCTUnwrap(Bundle(path: path))
        let dialog = SiriRideDialog.confirmation(
            category: .comfort,
            destinationTitle: "Parque Ibirapuera",
            fare: 18.5,
            minutes: 1,
            locale: Locale(identifier: "pt_BR"),
            bundle: bundle
        )
        XCTAssertTrue(dialog.contains("1 minuto."))
        XCTAssertFalse(dialog.contains("1 minutos"))
    }

    func testNormalizedStripsAccentsCaseAndPunctuation() {
        XCTAssertEqual(SiriDestinationResolver.normalized("  São   Paulo—Campinas!! "), "sao paulo campinas")
        XCTAssertEqual(SiriDestinationResolver.normalized("AEROPORTO\tDE\nCONGONHAS"), "aeroporto de congonhas")
        XCTAssertEqual(SiriDestinationResolver.normalized("Rua 15 de Novembro, 1000"), "rua 15 de novembro 1000")
        XCTAssertEqual(SiriDestinationResolver.normalized("!!!"), "")
    }

    func testScoreBranches() {
        XCTAssertEqual(SiriDestinationResolver.score(query: "Parque Ibirapuera", suggestion: suggestion("Parque Ibirapuera", "São Paulo, SP")), 100)
        XCTAssertEqual(SiriDestinationResolver.score(query: "par", suggestion: suggestion("Parque Ibirapuera", "São Paulo, SP")), 0)
        XCTAssertEqual(SiriDestinationResolver.score(query: "Parque Ibirapuera Norte", suggestion: suggestion("Parque Ibirapuera", "São Paulo, SP")), 80)
    }

    func testCityInSecondaryTextDisambiguates() {
        let choice = SiriDestinationResolver.choose(
            query: "Shopping Iguatemi Campinas",
            suggestions: [
                suggestion("Shopping Iguatemi", "São Paulo, SP"),
                suggestion("Shopping Iguatemi", "Campinas, SP")
            ]
        )
        guard case .single(let chosen) = choice else {
            return XCTFail("Expected the Campinas destination")
        }
        XCTAssertEqual(chosen.secondaryText, "Campinas, SP")
    }

    func testWeakSingleSharedTokenIsNotAccepted() {
        let choice = SiriDestinationResolver.choose(
            query: "Mercado Campinas",
            suggestions: [suggestion("Mercado Municipal", "São Paulo, SP")]
        )
        XCTAssertEqual(choice, .none)
    }

    func testAmbiguousOptionsAreCappedAtFour() {
        let options = ["A", "B", "C", "D", "E", "F"].map {
            suggestion("Shopping Iguatemi \($0)", "Campinas, SP")
        }
        guard case .ambiguous(let chosen) = SiriDestinationResolver.choose(query: "Shopping Iguatemi", suggestions: options) else {
            return XCTFail("Expected ambiguity")
        }
        XCTAssertEqual(chosen.count, 4)
        XCTAssertEqual(chosen.map { $0.primaryText }, Array(options.prefix(4)).map { $0.primaryText })
    }

    func testEmptyQueryAndEmptySuggestionsReturnNone() {
        XCTAssertEqual(SiriDestinationResolver.choose(query: "", suggestions: [suggestion("Parque", "Campinas, SP")]), .none)
        XCTAssertEqual(SiriDestinationResolver.choose(query: "   ", suggestions: [suggestion("Parque", "Campinas, SP")]), .none)
        XCTAssertEqual(SiriDestinationResolver.choose(query: "Parque", suggestions: []), .none)
    }

    func testNormalizedDuplicatesCollapseKeepingFirst() {
        let first = PlaceSuggestion(id: "1", primaryText: "Parque Ibirapuera", secondaryText: "São Paulo, SP")
        let second = PlaceSuggestion(id: "2", primaryText: "parque  ibirapuera", secondaryText: "sao paulo - sp")
        guard case .single(let chosen) = SiriDestinationResolver.choose(query: "Parque Ibirapuera", suggestions: [first, second]) else {
            return XCTFail("Expected a single destination")
        }
        XCTAssertEqual(chosen.id, "1")
    }

    func testEstimateBoundariesAndTimeScale() {
        XCTAssertEqual(SiriApproachEstimate.minutes(speedMetersPerSecond: 17.5), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(speedMetersPerSecond: 17.49), 2)
        XCTAssertEqual(SiriApproachEstimate.minutes(speedMetersPerSecond: 14, timeScale: 4), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(speedMetersPerSecond: 0), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(speedMetersPerSecond: .nan), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: 60), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: 61), 2)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: 240, timeScale: 4), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: .nan), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: .infinity), 1)
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: -300), 1)
    }

    private func bundle(_ language: String) throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"))
        return try XCTUnwrap(Bundle(path: path))
    }

    func testDialogsInThreeLanguagesSingularAndPlural() throws {
        let cases: [(String, String, String, String)] = [
            ("pt-BR", "pt_BR", "chega em cerca de 1 minuto", "chega em cerca de 4 minutos"),
            ("en", "en_US", "arrives in about 1 minute", "arrives in about 4 minutes"),
            ("es", "es_ES", "llega en aproximadamente 1 minuto", "llega en unos 4 minutos")
        ]
        for (language, locale, singular, plural) in cases {
            let bundle = try bundle(language)
            let one = SiriRideDialog.confirmation(
                category: .comfort, destinationTitle: "Parque", fare: 18.5, minutes: 1,
                locale: Locale(identifier: locale), bundle: bundle
            )
            let many = SiriRideDialog.confirmation(
                category: .aurora, destinationTitle: "Parque", fare: 18.5, minutes: 4,
                locale: Locale(identifier: locale), bundle: bundle
            )
            XCTAssertTrue(one.lowercased().contains(singular), one)
            XCTAssertTrue(many.lowercased().contains(plural), many)
            let dispatched = SiriRideDialog.dispatched(
                category: .aurora, destinationTitle: "Parque", minutes: 1, bundle: bundle
            )
            XCTAssertFalse(dispatched.contains("%"), dispatched)
            XCTAssertTrue(dispatched.contains("Aurora"), dispatched)
        }
    }

    func testSiriTemplatesKeepFormatSpecifiersInEveryLanguage() throws {
        for language in ["pt-BR", "en", "es"] {
            let bundle = try bundle(language)
            for key in [L10n.siriConfirmation, .siriConfirmationOne] {
                let template = key.localized(in: bundle)
                for specifier in ["%1$@", "%2$@", "%3$@", "%4$lld"] {
                    XCTAssertTrue(template.contains(specifier), "\(language) \(key.rawValue) \(template)")
                }
            }
            for key in [L10n.siriDispatched, .siriDispatchedOne] {
                let template = key.localized(in: bundle)
                for specifier in ["%1$@", "%2$@", "%3$lld"] {
                    XCTAssertTrue(template.contains(specifier), "\(language) \(key.rawValue) \(template)")
                }
            }
            for key in [L10n.siriIntentTitle, .siriIntentDescription, .siriDestinationDialog, .siriCategoryTitle, .siriRequestChanged, .siriCompletedPending, .siriNetworkFailed] {
                let value = key.localized(in: bundle)
                XCTAssertFalse(value.isEmpty, "\(language) \(key.rawValue)")
                XCTAssertNotEqual(value, key.rawValue, "\(language) \(key.rawValue)")
            }
        }
    }

    func testErrorDialogsMapToDistinctMessages() throws {
        let bundle = try bundle("pt-BR")
        let dialogs = [
            SiriRideError.rideInProgress, .noLocation, .destinationNotFound,
            .dispatchFailed, .requestChanged, .completedPending, .networkFailed
        ].map { $0.dialog(in: bundle) }
        XCTAssertEqual(Set(dialogs).count, dialogs.count)
        XCTAssertTrue(dialogs.allSatisfy { !$0.isEmpty && !$0.contains("siri.") })
    }

    func testAuroraQuoteIgnoresDiscountAndAppliesSurcharge() {
        let place = Place(id: "p", title: "Parque", address: "Campinas", coordinate: Coordinate(latitude: -22.9, longitude: -47.06))
        let quote = RideQuote(
            destination: place,
            route: RoutePath(points: [], distanceMeters: 1000, durationSeconds: 300),
            baseFare: 100,
            discountPercent: 20,
            minimumFare: 8,
            category: .comfort
        )
        XCTAssertEqual(quote.fare, 80, accuracy: 0.001)
        XCTAssertEqual(quote.with(category: .aurora).fare, 130, accuracy: 0.001)
    }

    private func makeService(places: MockPlaces) throws -> (SiriRideService, RideViewModel) {
        let viewModel = try AppEnvironment.stubbed().makeRideViewModel()
        let service = SiriRideService(viewModel: viewModel, places: places, languageCode: "pt-BR", simulation: .standard)
        return (service, viewModel)
    }

    private func stubPlaces() -> MockPlaces {
        let places = MockPlaces()
        places.suggestionsResult = .success([
            PlaceSuggestion(id: "iguatemi", primaryText: "Shopping Iguatemi Campinas", secondaryText: "Campinas, SP")
        ])
        places.placeResult = .success(
            Place(id: "iguatemi", title: "Shopping Iguatemi Campinas", address: "Av. Iguatemi, 777, Campinas", coordinate: Coordinate(latitude: -22.887, longitude: -47.023))
        )
        return places
    }

    func testPrepareAndConfirmDispatchesTheSpokenQuote() async throws {
        let (service, viewModel) = try makeService(places: stubPlaces())
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .aurora) { $0[0] }
        XCTAssertEqual(viewModel.quote?.fare, prepared.fare)
        XCTAssertEqual(viewModel.quote?.category, .aurora)
        XCTAssertTrue(prepared.confirmationDialog.contains("Av. Iguatemi, 777"))
        let dialog = try await service.confirm(prepared)
        XCTAssertTrue(viewModel.status == .vehicleApproaching || viewModel.status == .vehicleArrived)
        XCTAssertTrue(dialog.contains("Aurora"))
    }

    func testCancelRestoresPreviousQuote() async throws {
        let (service, viewModel) = try makeService(places: stubPlaces())
        await viewModel.loadLocation()
        let previous = Place(id: "old", title: "Destino Antigo", address: "Campinas", coordinate: Coordinate(latitude: -22.9, longitude: -47.05))
        await viewModel.selectDestination(previous)
        let previousQuote = try XCTUnwrap(viewModel.quote)
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .aurora) { $0[0] }
        service.cancel(prepared)
        XCTAssertEqual(viewModel.status, .quoted)
        XCTAssertEqual(viewModel.quote, previousQuote)
        XCTAssertEqual(viewModel.category, .comfort)
    }

    func testConfirmAfterCategoryChangeInAppIsRejected() async throws {
        let (service, viewModel) = try makeService(places: stubPlaces())
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .comfort) { $0[0] }
        viewModel.selectCategory(.aurora)
        do {
            _ = try await service.confirm(prepared)
            XCTFail("Expected requestChanged")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .requestChanged)
        }
        XCTAssertEqual(viewModel.status, .quoted)
    }

    func testDoubleConfirmIsRejected() async throws {
        let (service, _) = try makeService(places: stubPlaces())
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .comfort) { $0[0] }
        _ = try await service.confirm(prepared)
        do {
            _ = try await service.confirm(prepared)
            XCTFail("Expected requestChanged")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .requestChanged)
        }
    }

    func testSecondConcurrentPrepareIsRejected() async throws {
        let (service, _) = try makeService(places: stubPlaces())
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .comfort) { $0[0] }
        do {
            _ = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .aurora) { $0[0] }
            XCTFail("Expected rideInProgress")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .rideInProgress)
        }
        service.cancel(prepared)
    }

    func testPrepareRejectsWhitespaceAndMapsNetworkFailure() async throws {
        let places = stubPlaces()
        let (service, _) = try makeService(places: places)
        do {
            _ = try await service.prepare(destinationQuery: "   \n", category: .comfort) { $0[0] }
            XCTFail("Expected destinationNotFound")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .destinationNotFound)
        }
        XCTAssertEqual(places.suggestionCalls, 0)
        places.suggestionsResult = .failure(VoyaError.network)
        do {
            _ = try await service.prepare(destinationQuery: "Shopping", category: .comfort) { $0[0] }
            XCTFail("Expected networkFailed")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .networkFailed)
        }
    }

    func testPrepareTrimsQueryBeforeSearching() async throws {
        let places = stubPlaces()
        let (service, _) = try makeService(places: places)
        let prepared = try await service.prepare(destinationQuery: "  Shopping Iguatemi Campinas  ", category: .comfort) { $0[0] }
        XCTAssertEqual(places.lastQuery, "Shopping Iguatemi Campinas")
        service.cancel(prepared)
    }

    func testStopwordsAloneDoNotCreateAMatch() {
        XCTAssertEqual(
            SiriDestinationResolver.choose(query: "Parque de Campinas", suggestions: [suggestion("Mercado de Campinas", "Campinas, SP")]),
            .none
        )
    }

    func testAddressInSecondaryTextMatches() {
        let choice = SiriDestinationResolver.choose(
            query: "Avenida Iguatemi 777",
            suggestions: [suggestion("Shopping Iguatemi Campinas", "Av. Iguatemi, 777, Campinas, SP")]
        )
        guard case .single = choice else {
            return XCTFail("Expected address match")
        }
    }

    func testGenericSingleWordDoesNotPickFirstPlace() {
        XCTAssertEqual(
            SiriDestinationResolver.choose(query: "rua", suggestions: [suggestion("Rua das Flores", "Campinas, SP")]),
            .none
        )
    }

    func testSpokenFareIsFinalForSpokenDestination() {
        let place = Place(id: "iguatemi", title: "Shopping Iguatemi Campinas", address: "Campinas", coordinate: Coordinate(latitude: -22.887, longitude: -47.023))
        let quote = RideQuote(destination: place, route: RoutePath(points: [], distanceMeters: 8000, durationSeconds: 1200), baseFare: 40, discountPercent: 25, minimumFare: 8, category: .comfort).lockingSpokenFare()
        XCTAssertEqual(quote.spokenFare, 30)
        XCTAssertEqual(quote.finalFare(destinationID: "iguatemi", routeChanged: false, recalculated: 55), 30)
    }

    func testChangedDestinationOrRouteRecalculatesFare() {
        let place = Place(id: "iguatemi", title: "Shopping Iguatemi Campinas", address: "Campinas", coordinate: Coordinate(latitude: -22.887, longitude: -47.023))
        let quote = RideQuote(destination: place, route: RoutePath(points: [], distanceMeters: 8000, durationSeconds: 1200), baseFare: 40, discountPercent: 0, minimumFare: 8, category: .comfort).lockingSpokenFare()
        XCTAssertEqual(quote.finalFare(destinationID: "outro", routeChanged: false, recalculated: 55), 55)
        XCTAssertEqual(quote.finalFare(destinationID: "iguatemi", routeChanged: true, recalculated: 55), 55)
    }

    func testCategoryChangeClearsSpokenFareLock() {
        let place = Place(id: "iguatemi", title: "Shopping Iguatemi Campinas", address: "Campinas", coordinate: Coordinate(latitude: -22.887, longitude: -47.023))
        let quote = RideQuote(destination: place, route: RoutePath(points: [], distanceMeters: 8000, durationSeconds: 1200), baseFare: 40, discountPercent: 0, minimumFare: 8, category: .comfort).lockingSpokenFare()
        XCTAssertNil(quote.with(category: .aurora).spokenFare)
        XCTAssertEqual(quote.with(category: .comfort).spokenFare, 40)
    }

    func testLockStateShowsDuringPrepareAndClearsOnCancel() async throws {
        let (service, viewModel) = try makeService(places: stubPlaces())
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .aurora) { $0[0] }
        XCTAssertEqual(viewModel.siriRequest?.destinationTitle, "Shopping Iguatemi Campinas")
        XCTAssertEqual(viewModel.siriRequest?.category, .aurora)
        service.cancel(prepared)
        XCTAssertNil(viewModel.siriRequest)
    }

    func testLockStateClearsAfterConfirm() async throws {
        let (service, viewModel) = try makeService(places: stubPlaces())
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .comfort) { $0[0] }
        XCTAssertNotNil(viewModel.siriRequest)
        _ = try await service.confirm(prepared)
        XCTAssertNil(viewModel.siriRequest)
    }

    private func galleriaPlaces() -> MockPlaces {
        let places = MockPlaces()
        places.suggestionsByQuery["Galleria Shopping"] = .success([
            PlaceSuggestion(id: "galleria", primaryText: "Galleria Shopping", secondaryText: "Campinas, SP")
        ])
        places.suggestionsByQuery["Galleria"] = .success([
            PlaceSuggestion(id: "galleria", primaryText: "Galleria Shopping", secondaryText: "Campinas, SP")
        ])
        places.placeResult = .success(
            Place(id: "galleria", title: "Galleria Shopping", address: "Campinas, SP", coordinate: Coordinate(latitude: -22.852, longitude: -47.034))
        )
        return places
    }

    func testQueryVariantsInvertRemoveGenericAndKeepDistinctiveToken() {
        XCTAssertEqual(
            SiriDestinationQueryVariants.variants(for: "Shopping Galleria"),
            ["Shopping Galleria", "Galleria Shopping", "Galleria"]
        )
        XCTAssertEqual(
            SiriDestinationQueryVariants.variants(for: "Galleria Shopping"),
            ["Galleria Shopping", "Shopping Galleria", "Galleria"]
        )
        XCTAssertEqual(
            SiriDestinationQueryVariants.variants(for: "Shopping Iguatemi Campinas"),
            ["Shopping Iguatemi Campinas", "Iguatemi Campinas Shopping", "Iguatemi Campinas", "Iguatemi"]
        )
        XCTAssertEqual(
            SiriDestinationQueryVariants.variants(for: "Mall Galleria"),
            ["Mall Galleria", "Galleria Mall", "Galleria"]
        )
        XCTAssertEqual(SiriDestinationQueryVariants.variants(for: "Galleria"), ["Galleria"])
        XCTAssertEqual(SiriDestinationQueryVariants.variants(for: "Shopping"), ["Shopping"])
        XCTAssertEqual(SiriDestinationQueryVariants.variants(for: "   "), [])
    }

    func testInvertedOfficialNameMatchesSpokenNameWithoutCity() {
        let choice = SiriDestinationResolver.choose(
            query: "Shopping Galleria",
            suggestions: [suggestion("Galleria Shopping", "Campinas, SP")]
        )
        guard case .single(let chosen) = choice else {
            return XCTFail("Expected the Galleria Shopping destination")
        }
        XCTAssertEqual(chosen.primaryText, "Galleria Shopping")
    }

    func testPrepareResolvesShoppingGalleriaWhenFullPhraseReturnsNothing() async throws {
        let places = galleriaPlaces()
        places.suggestionsByQuery["Shopping Galleria"] = .success([])
        let (service, _) = try makeService(places: places)
        let prepared = try await service.prepare(destinationQuery: "Shopping Galleria", category: .comfort) { $0[0] }
        XCTAssertEqual(prepared.destination.title, "Galleria Shopping")
        XCTAssertEqual(places.queries, ["Shopping Galleria", "Galleria Shopping"])
        service.cancel(prepared)
    }

    func testPrepareRetriesAfterCompleterNoResultsInsteadOfSpeakingNetwork() async throws {
        let places = galleriaPlaces()
        places.suggestionsByQuery["Shopping Galleria"] = .failure(VoyaError.noResults)
        let (service, _) = try makeService(places: places)
        let prepared = try await service.prepare(destinationQuery: "Shopping Galleria", category: .comfort) { $0[0] }
        XCTAssertEqual(prepared.destination.title, "Galleria Shopping")
        XCTAssertEqual(places.queries, ["Shopping Galleria", "Galleria Shopping"])
        service.cancel(prepared)
    }

    func testPrepareResolvesPartialNameWithoutCity() async throws {
        let places = galleriaPlaces()
        places.suggestionsByQuery["Galleria Shop"] = .success([])
        let (service, _) = try makeService(places: places)
        let prepared = try await service.prepare(destinationQuery: "Galleria Shop", category: .comfort) { $0[0] }
        XCTAssertEqual(prepared.destination.title, "Galleria Shopping")
        XCTAssertEqual(places.queries, ["Galleria Shop", "Galleria"])
        service.cancel(prepared)
    }

    func testPrepareResolvesDistinctiveNameAloneWithoutCity() async throws {
        let places = galleriaPlaces()
        let (service, _) = try makeService(places: places)
        let prepared = try await service.prepare(destinationQuery: "Galleria", category: .comfort) { $0[0] }
        XCTAssertEqual(prepared.destination.title, "Galleria Shopping")
        XCTAssertEqual(places.queries, ["Galleria"])
        service.cancel(prepared)
    }

    func testCompleterNoResultsOnEveryVariantIsNotFoundNotNetwork() async throws {
        let places = MockPlaces()
        places.suggestionsResult = .failure(VoyaError.noResults)
        let (service, _) = try makeService(places: places)
        do {
            _ = try await service.prepare(destinationQuery: "Shopping Galleria", category: .comfort) { $0[0] }
            XCTFail("Expected destinationNotFound")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .destinationNotFound)
        }
        XCTAssertEqual(places.queries, ["Shopping Galleria", "Galleria Shopping", "Galleria"])
    }

    func testCompleterNetworkFailureOnFirstVariantStillRetriesAndResolves() async throws {
        let places = galleriaPlaces()
        places.suggestionsByQuery["Shopping Galleria"] = .failure(VoyaError.network)
        let (service, _) = try makeService(places: places)
        let prepared = try await service.prepare(destinationQuery: "Shopping Galleria", category: .comfort) { $0[0] }
        XCTAssertEqual(prepared.destination.title, "Galleria Shopping")
        XCTAssertEqual(places.queries, ["Shopping Galleria", "Galleria Shopping"])
        service.cancel(prepared)
    }

    func testPlaceNetworkErrorIsSpokenAsNetworkNotNotFound() async throws {
        let places = galleriaPlaces()
        places.placeResult = .failure(VoyaError.network)
        let (service, _) = try makeService(places: places)
        do {
            _ = try await service.prepare(destinationQuery: "Galleria", category: .comfort) { $0[0] }
            XCTFail("Expected networkFailed")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .networkFailed)
        }
    }

    func testPlaceNoResultsErrorIsSpokenAsNotFoundNotNetwork() async throws {
        let places = galleriaPlaces()
        places.placeResult = .failure(VoyaError.noResults)
        let (service, _) = try makeService(places: places)
        do {
            _ = try await service.prepare(destinationQuery: "Galleria", category: .comfort) { $0[0] }
            XCTFail("Expected destinationNotFound")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .destinationNotFound)
        }
    }
    func testSpokenFillerAndNearMissStillResolveDestination() {
        XCTAssertEqual(
            SiriDestinationQueryVariants.variants(for: "para o Shopping Galleria").first,
            "Shopping Galleria"
        )
        let choice = SiriDestinationResolver.choose(
            query: "para o Shopping Galeria",
            suggestions: [suggestion("Galleria Shopping", "Campinas, SP")]
        )
        guard case .single(let chosen) = choice else {
            return XCTFail("Expected near-miss destination")
        }
        XCTAssertEqual(chosen.primaryText, "Galleria Shopping")
    }

    func testPossibleOptionsListsPlausibleDestinationsWhenExactMatchFails() {
        let options = SiriDestinationResolver.possibleOptions(
            query: "Shopping Galeria Campinas",
            suggestions: [
                suggestion("Galleria Shopping", "Campinas, SP"),
                suggestion("Mercado Municipal", "Campinas, SP"),
                suggestion("Parque Ibirapuera", "São Paulo, SP")
            ]
        )
        XCTAssertEqual(options.first?.primaryText, "Galleria Shopping")
        XCTAssertLessThanOrEqual(options.count, 4)
    }

    func testPossibleOptionsNeverListsForGenericWordAlone() {
        XCTAssertTrue(
            SiriDestinationResolver.possibleOptions(
                query: "shopping",
                suggestions: [suggestion("Galleria Shopping", "Campinas, SP")]
            ).isEmpty
        )
    }
}
