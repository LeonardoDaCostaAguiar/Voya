import XCTest
@testable import Voya

private let sweepUser = Coordinate(latitude: -23.5614, longitude: -46.6559)

private final class DelayedDirections: DirectionsServicing {
    var delayedDestination: Coordinate?
    var delayNanoseconds: UInt64 = 200_000_000

    func route(from origin: Coordinate, to destination: Coordinate) async throws -> RoutePath {
        if destination == delayedDestination {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        return StraightLineDirectionsService.makeRoute(from: origin, to: destination)
    }
}

private final class DelayedPlaces: PlacesServicing {
    var placeResult: Result<Place, Error> = .failure(VoyaError.noResults)
    var delayNanoseconds: UInt64 = 100_000_000

    func suggestions(for query: String, near: Coordinate?, languageCode: String) async throws -> [PlaceSuggestion] {
        []
    }

    func place(for suggestion: PlaceSuggestion, languageCode: String) async throws -> Place {
        try await Task.sleep(nanoseconds: delayNanoseconds)
        return try placeResult.get()
    }
}

private final class DelayedLocation: LocationProviding {
    var delayNanoseconds: UInt64 = 100_000_000

    func currentCoordinate() async throws -> Coordinate {
        try await Task.sleep(nanoseconds: delayNanoseconds)
        return sweepUser
    }
}

@MainActor
final class EngineeringSweepTests: XCTestCase {
    private func makeViewModel(
        directions: any DirectionsServicing = MockDirections(),
        location: LocationProviding = MockLocation(result: .success(sweepUser)),
        ticks: TickSource = ManualTickSource()
    ) -> RideViewModel {
        let vehicle = Vehicle(
            code: "VY-4242",
            model: "Voya Aurora",
            coordinate: sweepUser.offset(distanceMeters: 1000, bearingDegrees: 0),
            bearing: 180
        )
        return RideViewModel(
            location: location,
            geocoder: MockGeocoder(),
            places: MockPlaces(),
            directions: directions,
            dispatcher: FixedDispatcher(vehicle: vehicle),
            fareCalculator: FareCalculator(policy: .standard),
            discounts: FixedDiscount(percent: 0),
            ticks: ticks,
            trips: InMemoryTripRepository(),
            points: InMemoryPointsStore(),
            settings: AppSettings.ephemeral(),
            liveActivity: NoopTripLiveActivity(),
            haptics: NoopHaptics(),
            simulation: SimulationConfig(speedMetersPerSecond: 50, timeScale: 2, tickInterval: 1),
            languageCode: "pt-BR",
            debounceNanoseconds: 0,
            now: { Date(timeIntervalSince1970: 1_800_000_000) }
        )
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

    func testSiriLeaseExpiryOnConfirmRestoresSnapshotAndClearsLock() async throws {
        let viewModel = try AppEnvironment.stubbed().makeRideViewModel()
        var current = Date(timeIntervalSince1970: 1_800_000_000)
        let service = SiriRideService(
            viewModel: viewModel,
            places: stubPlaces(),
            languageCode: "pt-BR",
            leaseDuration: 60,
            now: { current }
        )
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .comfort) { $0[0] }
        XCTAssertNotNil(viewModel.siriRequest)
        current = current.addingTimeInterval(61)
        do {
            _ = try await service.confirm(prepared)
            XCTFail("Expected requestChanged")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .requestChanged)
        }
        XCTAssertNil(viewModel.siriRequest)
        XCTAssertEqual(viewModel.status, .idle)
        XCTAssertNil(viewModel.quote)
    }

    func testSiriWatchdogClearsLockAndAllowsNextRequest() async throws {
        let viewModel = try AppEnvironment.stubbed().makeRideViewModel()
        let service = SiriRideService(
            viewModel: viewModel,
            places: stubPlaces(),
            languageCode: "pt-BR",
            leaseDuration: 1
        )
        _ = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .comfort) { $0[0] }
        XCTAssertNotNil(viewModel.siriRequest)
        for _ in 0..<100 where viewModel.siriRequest != nil {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertNil(viewModel.siriRequest)
        XCTAssertEqual(viewModel.status, .idle)
        let next = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .aurora) { $0[0] }
        service.cancel(next)
        XCTAssertNil(viewModel.siriRequest)
    }

    func testSiriRejectedPrepareDoesNotClearActiveLock() async throws {
        let viewModel = try AppEnvironment.stubbed().makeRideViewModel()
        let service = SiriRideService(viewModel: viewModel, places: stubPlaces(), languageCode: "pt-BR")
        let prepared = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .comfort) { $0[0] }
        do {
            _ = try await service.prepare(destinationQuery: "Shopping Iguatemi Campinas", category: .aurora) { $0[0] }
            XCTFail("Expected rideInProgress")
        } catch let error as SiriRideError {
            XCTAssertEqual(error, .rideInProgress)
        }
        XCTAssertNotNil(viewModel.siriRequest)
        service.cancel(prepared)
        XCTAssertNil(viewModel.siriRequest)
    }

    func testAsyncTimeoutReturnsFastResult() async throws {
        let value = try await AsyncTimeout.run(nanoseconds: 1_000_000_000) { 42 }
        XCTAssertEqual(value, 42)
    }

    func testAsyncTimeoutThrowsNetworkWhenOperationHangs() async {
        do {
            _ = try await AsyncTimeout.run(nanoseconds: 20_000_000) { () async throws -> Int in
                try await Task.sleep(nanoseconds: 5_000_000_000)
                return 42
            }
            XCTFail("Expected network error")
        } catch let error as VoyaError {
            XCTAssertEqual(error, .network)
        } catch {
            XCTFail("Unexpected error \(error)")
        }
    }

    func testAsyncTimeoutPropagatesCancellation() async {
        let task = Task {
            try await AsyncTimeout.run(nanoseconds: 5_000_000_000) { () async throws -> Int in
                try await Task.sleep(nanoseconds: 5_000_000_000)
                return 42
            }
        }
        try? await Task.sleep(nanoseconds: 20_000_000)
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Expected cancellation")
        } catch is CancellationError {
        } catch {
            XCTFail("Unexpected error \(error)")
        }
    }

    func testLocationFixPolicyRejectsInvalidAndStaleFixes() {
        XCTAssertTrue(LocationFixPolicy.isAcceptable(horizontalAccuracy: 10, ageSeconds: 5))
        XCTAssertFalse(LocationFixPolicy.isAcceptable(horizontalAccuracy: -1, ageSeconds: 5))
        XCTAssertFalse(LocationFixPolicy.isAcceptable(horizontalAccuracy: .nan, ageSeconds: 5))
        XCTAssertFalse(LocationFixPolicy.isAcceptable(horizontalAccuracy: 10, ageSeconds: 301))
        XCTAssertFalse(LocationFixPolicy.isAcceptable(horizontalAccuracy: 10, ageSeconds: -61))
        XCTAssertTrue(LocationFixPolicy.isTransient(errorCode: .locationUnknown))
        XCTAssertTrue(LocationFixPolicy.isTransient(errorCode: .network))
        XCTAssertFalse(LocationFixPolicy.isTransient(errorCode: .denied))
    }

    func testLocationFixFreshnessSeparatesCachedFixFromCurrentFix() {
        XCTAssertTrue(LocationFixPolicy.isFresh(horizontalAccuracy: 10, ageSeconds: 5))
        XCTAssertTrue(LocationFixPolicy.isFresh(horizontalAccuracy: 100, ageSeconds: 15))
        XCTAssertFalse(LocationFixPolicy.isFresh(horizontalAccuracy: 10, ageSeconds: 16))
        XCTAssertFalse(LocationFixPolicy.isFresh(horizontalAccuracy: 101, ageSeconds: 5))
        XCTAssertTrue(LocationFixPolicy.isAcceptable(horizontalAccuracy: 10, ageSeconds: 120))
        XCTAssertFalse(LocationFixPolicy.isFresh(horizontalAccuracy: 10, ageSeconds: 120))
        XCTAssertFalse(LocationFixPolicy.isFresh(horizontalAccuracy: .nan, ageSeconds: 5))
    }

    func testAutocompleteStaleSelectDoesNotFireAfterSetText() async {
        let places = DelayedPlaces()
        let place = Place(id: "1", title: "Parque", address: "Rua A", coordinate: sweepUser)
        places.placeResult = .success(place)
        let sut = AutocompleteFieldViewModel(places: places, languageCode: "pt", debounceNanoseconds: 0)
        var selected: Place?
        sut.onSelect = { selected = $0 }
        let task = Task { await sut.select(PlaceSuggestion(id: "1", primaryText: "Parque", secondaryText: "SP")) }
        try? await Task.sleep(nanoseconds: 20_000_000)
        sut.setText("outro destino")
        let didSelect = await task.value
        XCTAssertFalse(didSelect)
        XCTAssertNil(selected)
        XCTAssertEqual(sut.text, "outro destino")
    }

    func testAutocompleteSubmitReturnsFalseWhenPlaceLookupFails() async {
        let places = MockPlaces()
        let suggestion = PlaceSuggestion(id: "1", primaryText: "Parque", secondaryText: "SP")
        places.suggestionsResult = .success([suggestion])
        places.placeResult = .failure(VoyaError.network)
        let sut = AutocompleteFieldViewModel(places: places, languageCode: "pt", debounceNanoseconds: 0)
        sut.text = "par"
        await sut.searchTask?.value
        let didSelect = await sut.submit()
        XCTAssertFalse(didSelect)
        XCTAssertEqual(sut.errorKey, .errorNetwork)
    }

    func testStaleDestinationSelectionDoesNotOverwriteNewerQuote() async {
        let directions = DelayedDirections()
        let slow = Place(id: "slow", title: "Lento", address: "Rua Lenta", coordinate: sweepUser.offset(distanceMeters: 3000, bearingDegrees: 90))
        let fast = Place(id: "fast", title: "Rapido", address: "Rua Rapida", coordinate: sweepUser.offset(distanceMeters: 2000, bearingDegrees: 0))
        directions.delayedDestination = slow.coordinate
        let sut = makeViewModel(directions: directions)
        await sut.loadLocation()
        let slowTask = Task { await sut.selectDestination(slow) }
        try? await Task.sleep(nanoseconds: 20_000_000)
        await sut.selectDestination(fast)
        await slowTask.value
        XCTAssertEqual(sut.quote?.destination.id, "fast")
        XCTAssertEqual(sut.destination?.id, "fast")
        XCTAssertEqual(sut.status, .quoted)
    }

    func testCancelledDispatchReturnsToQuoted() async {
        let directions = DelayedDirections()
        directions.delayedDestination = sweepUser
        let sut = makeViewModel(directions: directions)
        let destination = Place(id: "dest", title: "Destino", address: "Rua Teste", coordinate: sweepUser.offset(distanceMeters: 3000, bearingDegrees: 90))
        await sut.loadLocation()
        await sut.selectDestination(destination)
        let task = Task { await sut.requestCar() }
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(sut.status, .requesting)
        task.cancel()
        await task.value
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertNotNil(sut.quote)
    }

    func testCancelledRouteChangeRestartsTripMotion() async {
        let directions = DelayedDirections()
        let ticks = ManualTickSource()
        let sut = makeViewModel(directions: directions, ticks: ticks)
        let destination = Place(id: "dest", title: "Destino", address: "Rua Teste", coordinate: sweepUser.offset(distanceMeters: 3000, bearingDegrees: 90))
        let other = Place(id: "other", title: "Outro", address: "Rua Outra", coordinate: sweepUser.offset(distanceMeters: 2000, bearingDegrees: 0))
        await sut.loadLocation()
        await sut.selectDestination(destination)
        await sut.requestCar()
        for _ in 0..<30 where sut.status != .vehicleArrived {
            ticks.fire()
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertEqual(sut.status, .vehicleArrived)
        sut.startTrip()
        XCTAssertEqual(sut.status, .inTrip)
        directions.delayedDestination = other.coordinate
        let task = Task { await sut.changeDestination(other) }
        try? await Task.sleep(nanoseconds: 50_000_000)
        task.cancel()
        await task.value
        XCTAssertEqual(sut.status, .inTrip)
        XCTAssertEqual(sut.destination?.id, "dest")
        let traveledBefore = sut.traveledMeters
        ticks.fire(3)
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertGreaterThan(sut.traveledMeters, traveledBefore)
    }

    func testCancelledIdentificationDoesNotApplyLateLocation() async {
        let sut = makeViewModel(location: DelayedLocation())
        let task = Task { await sut.loadLocation() }
        try? await Task.sleep(nanoseconds: 20_000_000)
        sut.cancelIdentification()
        await task.value
        XCTAssertNil(sut.userLocation)
        XCTAssertFalse(sut.isIdentifyingAddress)
    }

    func testPointsStoresAreSafeUnderConcurrentAdds() {
        let memory = InMemoryPointsStore()
        DispatchQueue.concurrentPerform(iterations: 200) { _ in
            memory.add(1)
        }
        XCTAssertEqual(memory.balance, 200)
        let suite = "voya.points.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        let stored = UserDefaultsPointsStore(defaults: defaults)
        DispatchQueue.concurrentPerform(iterations: 200) { _ in
            stored.add(1)
        }
        XCTAssertEqual(stored.balance, 200)
        defaults.removePersistentDomain(forName: suite)
    }

    func testPlacesShortQueryReturnsNoSuggestions() async throws {
        let service = MapKitPlacesService()
        let results = try await service.suggestions(for: " a ", near: sweepUser, languageCode: "pt-BR")
        XCTAssertTrue(results.isEmpty)
        XCTAssertEqual(MapKitPlacesService.maximumCachedCompletions, 60)
    }
}
