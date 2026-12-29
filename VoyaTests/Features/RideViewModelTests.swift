import XCTest
import Combine
@testable import Voya

private let testUser = Coordinate(latitude: -23.5614, longitude: -46.6559)

@MainActor
final class RideViewModelTests: XCTestCase {
    private let calculator = FareCalculator(policy: .standard)
    private let simulation = SimulationConfig(speedMetersPerSecond: 50, timeScale: 2, tickInterval: 1)
    private let vehicle = Vehicle(
        code: "VY-4242",
        model: "Voya Aurora",
        coordinate: testUser.offset(distanceMeters: 1000, bearingDegrees: 0),
        bearing: 180
    )

    private var destinationPlace: Place {
        Place(id: "dest", title: "Destino Teste", address: "Rua Teste, 100", coordinate: testUser.offset(distanceMeters: 3000, bearingDegrees: 90))
    }

    private var otherPlace: Place {
        Place(id: "other", title: "Outro Destino", address: "Rua Outra, 5", coordinate: testUser.offset(distanceMeters: 2000, bearingDegrees: 0))
    }

    private func makeSUT(
        locationProvider: LocationProviding? = nil,
        location: Result<Coordinate, Error> = .success(testUser),
        geocoder: MockGeocoder = MockGeocoder(),
        places: MockPlaces? = nil,
        directions: any DirectionsServicing = MockDirections(),
        discounts: DiscountProviding = FixedDiscount(percent: 0),
        ticks: TickSource = ImmediateTickSource(),
        repository: TripRepository? = nil,
        points: PointsStoring = InMemoryPointsStore(),
        settings: AppSettings = AppSettings.ephemeral(),
        dispatcher: VehicleDispatching? = nil,
        emergencyDelay: Duration = .zero,
        identificationTimeout: Duration = .seconds(10),
        liveActivity: TripLiveActivityManaging? = nil,
        haptics: HapticFeedbackProviding = NoopHaptics(),
        arrivalNotifier: ArrivalNotifying = NoopArrivalNotifier()
    ) -> RideViewModel {
        RideViewModel(
            location: locationProvider ?? MockLocation(result: location),
            geocoder: geocoder,
            places: places ?? MockPlaces(),
            directions: directions,
            dispatcher: dispatcher ?? FixedDispatcher(vehicle: vehicle),
            fareCalculator: calculator,
            discounts: discounts,
            ticks: ticks,
            trips: repository ?? InMemoryTripRepository(),
            points: points,
            settings: settings,
            liveActivity: liveActivity ?? NoopTripLiveActivity(),
            haptics: haptics,
            arrivalNotifier: arrivalNotifier,
            simulation: simulation,
            emergencyDelay: emergencyDelay,
            identificationTimeout: identificationTimeout,
            languageCode: "pt-BR",
            debounceNanoseconds: 0,
            now: { Date(timeIntervalSince1970: 1_800_000_000) }
        )
    }

    private func approachHandler(
        _ directions: MockDirections,
        approach: @escaping (Int) -> RoutePath?
    ) {
        var approachCalls = 0
        directions.handler = { origin, destination in
            if destination == testUser, origin != testUser {
                approachCalls += 1
                if let route = approach(approachCalls) {
                    return route
                }
            }
            return StraightLineDirectionsService.makeRoute(from: origin, to: destination)
        }
    }

    private func arrive(_ sut: RideViewModel) async {
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        await sut.motionTask?.value
    }

    private func complete(_ sut: RideViewModel) async {
        await arrive(sut)
        sut.startTrip()
        await sut.motionTask?.value
    }

    private func arriveManually(_ sut: RideViewModel, _ ticks: ManualTickSource) async {
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        ticks.fire(60)
        await waitUntil { sut.status == .vehicleArrived }
    }

    private func waitUntil(timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertTrue(condition(), "Timed out waiting for condition after \(timeout) seconds", file: file, line: line)
    }

    func testInitialState() {
        let sut = makeSUT()
        XCTAssertEqual(sut.status, .idle)
        XCTAssertNil(sut.quote)
        XCTAssertNil(sut.vehicle)
        XCTAssertFalse(sut.isLoading)
        XCTAssertTrue(sut.mapState.route.isEmpty)
    }

    func testLoadLocationStoresPickupAndAddress() async {
        let sut = makeSUT()
        await sut.loadLocation()
        XCTAssertEqual(sut.userLocation, testUser)
        XCTAssertEqual(sut.pickup, testUser)
        XCTAssertEqual(sut.originAddress, "Rua Origem, 10")
        XCTAssertEqual(sut.cameraTargets, [testUser])
        XCTAssertEqual(sut.cameraToken, 1)
    }

    func testLoadLocationDeniedSetsError() async {
        let sut = makeSUT(location: .failure(VoyaError.locationDenied))
        await sut.loadLocation()
        XCTAssertNil(sut.userLocation)
        XCTAssertEqual(sut.errorKey, .errorLocationDenied)
    }

    func testGeocoderFailureKeepsLocation() async {
        let sut = makeSUT(geocoder: MockGeocoder(result: .failure(VoyaError.network)))
        await sut.loadLocation()
        XCTAssertEqual(sut.userLocation, testUser)
        XCTAssertNil(sut.originAddress)
        XCTAssertNil(sut.errorKey)
    }

    func testLoadingShowsUntilAddressIdentified() async {
        let sut = makeSUT()
        XCTAssertTrue(sut.isIdentifyingAddress)
        XCTAssertEqual(sut.identificationPhase, .locating)
        await sut.loadLocation()
        XCTAssertFalse(sut.isIdentifyingAddress)
        XCTAssertEqual(sut.identificationPhase, .identifying)
        XCTAssertEqual(sut.originAddress, "Rua Origem, 10")
    }

    func testLoadingHidesWhenLocationDenied() async {
        let sut = makeSUT(location: .failure(VoyaError.locationDenied))
        XCTAssertTrue(sut.isIdentifyingAddress)
        await sut.loadLocation()
        XCTAssertFalse(sut.isIdentifyingAddress)
        XCTAssertEqual(sut.errorKey, .errorLocationDenied)
    }

    func testLoadingHidesWhenGeocodingFails() async {
        let sut = makeSUT(geocoder: MockGeocoder(result: .failure(VoyaError.network)))
        await sut.loadLocation()
        XCTAssertFalse(sut.isIdentifyingAddress)
        XCTAssertEqual(sut.userLocation, testUser)
        XCTAssertNil(sut.originAddress)
    }

    func testLoadingDoesNotReappearAfterIdentification() async {
        let sut = makeSUT()
        await sut.loadLocation()
        XCTAssertFalse(sut.isIdentifyingAddress)
        await sut.loadLocation()
        XCTAssertFalse(sut.isIdentifyingAddress)
        await sut.refreshLocation()
        XCTAssertFalse(sut.isIdentifyingAddress)
    }

    func testLoadingFallsBackOnTimeout() async {
        let sut = makeSUT(locationProvider: HangingLocation(), identificationTimeout: .milliseconds(50))
        XCTAssertTrue(sut.isIdentifyingAddress)
        let loading = Task { await sut.loadLocation() }
        await waitUntil { sut.identificationError != nil }
        XCTAssertTrue(sut.isIdentifyingAddress)
        XCTAssertEqual(sut.identificationError, .errorLocationUnavailable)
        XCTAssertNil(sut.userLocation)
        loading.cancel()
    }

    func testSelectDestinationBuildsQuote() async throws {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let quote = try XCTUnwrap(sut.quote)
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertEqual(quote.destination, destinationPlace)
        XCTAssertEqual(quote.route.distanceMeters, 3000, accuracy: 5)
        XCTAssertEqual(quote.fare, calculator.fare(distanceMeters: quote.route.distanceMeters, durationSeconds: quote.route.durationSeconds), accuracy: 0.001)
    }

    func testSelectDestinationLoadsLocationWhenMissing() async {
        let sut = makeSUT()
        await sut.selectDestination(destinationPlace)
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertEqual(sut.userLocation, testUser)
    }

    func testSelectDestinationFailureKeepsIdle() async {
        let directions = MockDirections()
        directions.handler = { _, _ in throw VoyaError.noRoute }
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        XCTAssertEqual(sut.status, .idle)
        XCTAssertEqual(sut.errorKey, .errorNoRoute)
        XCTAssertFalse(sut.isLoading)
    }

    func testSelectDestinationWithoutLocationDoesNothing() async {
        let sut = makeSUT(location: .failure(VoyaError.locationUnavailable))
        await sut.selectDestination(destinationPlace)
        XCTAssertEqual(sut.status, .idle)
        XCTAssertEqual(sut.errorKey, .errorLocationUnavailable)
    }

    func testRequestCarRequiresQuote() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.requestCar()
        XCTAssertEqual(sut.status, .idle)
    }

    func testVehicleApproachesAndArrives() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertNotNil(sut.vehicle)
        XCTAssertEqual(sut.vehicleDistance, 1000, accuracy: 5)
        await sut.motionTask?.value
        XCTAssertEqual(sut.status, .vehicleArrived)
        XCTAssertEqual(sut.vehicleDistance, 0, accuracy: 0.001)
        XCTAssertEqual(sut.etaSeconds, 0, accuracy: 0.001)
        let finalPosition = sut.vehicle?.coordinate ?? vehicle.coordinate
        XCTAssertEqual(finalPosition.distance(to: testUser), 0, accuracy: 1)
    }

    func testRequestCarFailureReturnsToQuote() async {
        let directions = MockDirections()
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        directions.handler = { _, _ in throw VoyaError.network }
        await sut.requestCar()
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertEqual(sut.errorKey, .errorNetwork)
        XCTAssertNil(sut.vehicle)
    }

    func testRouteIsDrawnAsSoonAsDestinationIsChosen() async throws {
        let sut = makeSUT()
        await sut.loadLocation()
        XCTAssertTrue(sut.mapState.route.isEmpty)
        XCTAssertNil(sut.mapState.destination)
        await sut.selectDestination(destinationPlace)
        let state = sut.mapState
        let quote = try XCTUnwrap(sut.quote)
        XCTAssertEqual(state.route, quote.route.points)
        XCTAssertEqual(state.route.first?.distance(to: testUser) ?? 1, 0, accuracy: 0.5)
        XCTAssertEqual(state.route.last?.distance(to: destinationPlace.coordinate) ?? 1, 0, accuracy: 0.5)
        XCTAssertEqual(state.destination, destinationPlace.coordinate)
        XCTAssertEqual(state.user, testUser)
        XCTAssertTrue(state.approachRoute.isEmpty)
    }

    func testRouteDisappearsWhenQuoteIsCancelled() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.cancel()
        XCTAssertTrue(sut.mapState.route.isEmpty)
        XCTAssertNil(sut.mapState.destination)
    }

    func testRouteStaysVisibleWhileCarComesAndAfterArrival() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let quoteRoute = sut.mapState.route
        await sut.requestCar()
        XCTAssertEqual(sut.mapState.route, quoteRoute)
        XCTAssertEqual(sut.mapState.destination, destinationPlace.coordinate)
        ticks.fire(60)
        await waitUntil { sut.status == .vehicleArrived }
        XCTAssertEqual(sut.mapState.route, quoteRoute)
        XCTAssertNotNil(sut.mapState.user)
        XCTAssertNil(sut.mapState.origin)
    }

    func testRouteBecomesTripRouteWhenTripStarts() async {
        let sut = makeSUT()
        await arrive(sut)
        sut.startTrip()
        let state = sut.mapState
        XCTAssertFalse(state.route.isEmpty)
        XCTAssertEqual(state.origin, testUser)
        XCTAssertEqual(state.destination, destinationPlace.coordinate)
        XCTAssertNil(state.user)
        XCTAssertTrue(state.approachRoute.isEmpty)
        sut.reset()
    }

    func testCarFollowsApproachRouteShownOnMap() async {
        let roadPoint = testUser.offset(distanceMeters: 900, bearingDegrees: 45)
        let directions = MockDirections()
        let route = StraightLineDirectionsService.makeRoute(from: roadPoint, to: testUser)
        approachHandler(directions) { _ in route }
        let ticks = ManualTickSource()
        let sut = makeSUT(directions: directions, ticks: ticks)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertEqual(sut.mapState.approachRoute.first?.distance(to: roadPoint) ?? 1, 0, accuracy: 0.5)
        XCTAssertEqual(sut.mapState.approachRoute.last?.distance(to: testUser) ?? 1, 0, accuracy: 0.5)
        ticks.fire(5)
        await waitUntil { sut.vehicleDistance < 600 }
        let remaining = sut.mapState.approachRoute
        XCTAssertEqual(remaining.first?.distance(to: sut.mapState.vehicle?.coordinate ?? roadPoint) ?? 1, 0, accuracy: 1)
        XCTAssertEqual(remaining.last?.distance(to: testUser) ?? 1, 0, accuracy: 0.5)
        ticks.fire(60)
        await waitUntil { sut.status == .vehicleArrived }
        XCTAssertTrue(sut.mapState.approachRoute.isEmpty)
        sut.cancel()
    }

    func testDisplayVehicleInterpolatesBetweenTicks() async throws {
        let roadPoint = testUser.offset(distanceMeters: 900, bearingDegrees: 45)
        let directions = MockDirections()
        let distance = roadPoint.distance(to: testUser)
        let route = RoutePath(points: [roadPoint, testUser], distanceMeters: distance, durationSeconds: distance / 14)
        approachHandler(directions) { _ in route }
        let ticks = ManualTickSource()
        let sut = makeSUT(directions: directions, ticks: ticks)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        let placed = try XCTUnwrap(sut.vehicle)
        ticks.fire(1)
        await waitUntil { sut.vehicle?.coordinate != placed.coordinate }
        let target = try XCTUnwrap(sut.vehicle)
        let distanceBefore = sut.vehicleDistance
        sut.updateDisplayVehicle(elapsed: 0)
        let initialDisplay = try XCTUnwrap(sut.displayVehicle)
        XCTAssertEqual(initialDisplay.coordinate.latitude, placed.coordinate.latitude, accuracy: 0.00001)
        XCTAssertEqual(initialDisplay.coordinate.longitude, placed.coordinate.longitude, accuracy: 0.00001)
        sut.updateDisplayVehicle(elapsed: 0.5)
        let halfway = try XCTUnwrap(sut.displayVehicle)
        XCTAssertEqual(halfway.coordinate.latitude, (placed.coordinate.latitude + target.coordinate.latitude) / 2, accuracy: 0.00001)
        XCTAssertEqual(halfway.coordinate.longitude, (placed.coordinate.longitude + target.coordinate.longitude) / 2, accuracy: 0.00001)
        sut.updateDisplayVehicle(elapsed: 1)
        let finalDisplay = try XCTUnwrap(sut.displayVehicle)
        XCTAssertEqual(finalDisplay.coordinate, target.coordinate)
        XCTAssertEqual(finalDisplay.bearing, target.bearing, accuracy: 0.001)
        XCTAssertEqual(sut.vehicleDistance, distanceBefore, accuracy: 0.001)
        XCTAssertEqual(sut.mapState.vehicle?.coordinate, target.coordinate)
        sut.cancel()
    }

    func testStartTripOnlyWhenArrived() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.startTrip()
        XCTAssertEqual(sut.status, .quoted)
    }

    func testTripCompletesSavesAndNotifies() async throws {
        let repository = InMemoryTripRepository()
        let sut = makeSUT(repository: repository)
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await complete(sut)
        XCTAssertEqual(sut.status, .completed)
        let summary = try XCTUnwrap(completed)
        XCTAssertEqual(repository.saved, [summary])
        XCTAssertEqual(summary.status, .completed)
        XCTAssertEqual(summary.distanceMeters, 3000, accuracy: 30)
        XCTAssertEqual(summary.price, calculator.fare(distanceMeters: summary.distanceMeters, durationSeconds: summary.durationSeconds), accuracy: 0.001)
        XCTAssertEqual(summary.destinationName, destinationPlace.title)
        XCTAssertEqual(summary.destinationAddress, destinationPlace.address)
        XCTAssertEqual(summary.originAddress, "Rua Origem, 10")
        XCTAssertEqual(summary.vehicleCode, "VY-4242")
        XCTAssertFalse(summary.reportedProblem)
        XCTAssertFalse(summary.routeChanged)
        XCTAssertEqual(summary.startedAt, Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(summary.endedAt, Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertGreaterThan(summary.durationSeconds, 0)
        XCTAssertEqual(summary.origin, testUser)
    }

    func testOriginAddressFallbackIsCurrentLocation() async throws {
        let sut = makeSUT(geocoder: MockGeocoder(result: .failure(VoyaError.network)))
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await complete(sut)
        XCTAssertEqual(try XCTUnwrap(completed).originAddress, L10n.rideCurrentLocation.localized)
    }

    func testFareGrowsDuringTrip() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        let initialFare = sut.currentFare
        XCTAssertEqual(initialFare, calculator.fare(distanceMeters: 0, durationSeconds: 0), accuracy: 0.001)
        ticks.fire(60)
        await waitUntil { sut.elapsedSeconds >= 120 }
        let expected = (0..<60).reduce(0.0) { $0 + SpeedProfile.metersPerSecond(at: Double($1) * 2) * 2 }
        XCTAssertEqual(sut.elapsedSeconds, 120, accuracy: 0.001)
        XCTAssertEqual(sut.traveledMeters, expected, accuracy: 1)
        XCTAssertGreaterThan(sut.currentFare, initialFare)
        XCTAssertEqual(sut.currentFare, calculator.fare(distanceMeters: sut.traveledMeters, durationSeconds: sut.elapsedSeconds), accuracy: 0.001)
        XCTAssertEqual(sut.remainingMeters, 3000 - expected, accuracy: 20)
        sut.reset()
    }
    func testEmergencyStopPausesAndResumes() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(2)
        await waitUntil { sut.elapsedSeconds == 4 }
        sut.emergencyStop()
        XCTAssertEqual(sut.status, .emergencyStopped)
        ticks.fire(3)
        try? await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(sut.elapsedSeconds, 4, accuracy: 0.001)
        XCTAssertFalse(sut.mapState.route.isEmpty)
        sut.resumeTrip()
        XCTAssertEqual(sut.status, .inTrip)
        ticks.fire(1)
        await waitUntil { sut.elapsedSeconds == 6 }
        XCTAssertEqual(sut.elapsedSeconds, 6, accuracy: 0.001)
        sut.reset()
    }

    func testRequestCarRequestsAlwaysLocationAuthorization() async {
        let location = RecordingLocation(testUser)
        let sut = makeSUT(locationProvider: location)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        XCTAssertEqual(location.alwaysRequests, 0)
        await sut.requestCar()
        XCTAssertEqual(location.alwaysRequests, 1)
        sut.reset()
    }


    func testEmergencyStopIgnoredOutsideTrip() async {
        let sut = makeSUT()
        sut.emergencyStop()
        XCTAssertEqual(sut.status, .idle)
        sut.resumeTrip()
        XCTAssertEqual(sut.status, .idle)
    }



    func testChangeDestinationReroutesFromCurrentPosition() async throws {
        let directions = MockDirections()
        let ticks = ManualTickSource()
        let repository = InMemoryTripRepository()
        let sut = makeSUT(directions: directions, ticks: ticks, repository: repository)
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(3)
        await waitUntil { sut.elapsedSeconds == 6 }
        let positionBefore = sut.vehicle?.coordinate
        await sut.changeDestination(otherPlace)
        XCTAssertEqual(sut.destination, otherPlace)
        XCTAssertTrue(sut.routeChanged)
        let request = try XCTUnwrap(directions.requests.last)
        XCTAssertEqual(request.0, positionBefore)
        XCTAssertEqual(request.1, otherPlace.coordinate)
        XCTAssertEqual(sut.mapState.destination, otherPlace.coordinate)
        XCTAssertEqual(sut.status, .inTrip)
        ticks.fire(300)
        await waitUntil { sut.status == .completed }
        let summary = try XCTUnwrap(completed)
        XCTAssertTrue(summary.routeChanged)
        XCTAssertEqual(summary.destinationName, otherPlace.title)
        XCTAssertEqual(summary.destination, otherPlace.coordinate)
    }

    func testChangeDestinationFailureKeepsTrip() async {
        let directions = MockDirections()
        let ticks = ManualTickSource()
        let sut = makeSUT(directions: directions, ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        directions.handler = { _, _ in throw VoyaError.noRoute }
        await sut.changeDestination(otherPlace)
        XCTAssertEqual(sut.status, .inTrip)
        XCTAssertEqual(sut.errorKey, .errorNoRoute)
        XCTAssertFalse(sut.routeChanged)
        XCTAssertEqual(sut.destination, destinationPlace)
        ticks.fire(1)
        await waitUntil { sut.elapsedSeconds == 2 }
        XCTAssertEqual(sut.elapsedSeconds, 2, accuracy: 0.001)
        sut.reset()
    }

    func testChangeDestinationIgnoredOutsideTrip() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.changeDestination(otherPlace)
        XCTAssertFalse(sut.routeChanged)
        XCTAssertNil(sut.destination)
    }

    func testCancelFromQuoteReturnsToIdle() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.cancel()
        XCTAssertEqual(sut.status, .idle)
        XCTAssertNil(sut.quote)
        XCTAssertNil(sut.destination)
    }

    func testCancelFromArrivedReturnsToQuote() async {
        let sut = makeSUT()
        await arrive(sut)
        sut.cancel()
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertNil(sut.vehicle)
        XCTAssertNotNil(sut.quote)
    }

    func testCancelWhileApproachingStopsVehicle() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        ticks.fire(2)
        sut.cancel()
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertNil(sut.vehicle)
        XCTAssertEqual(sut.vehicleDistance, 0)
    }

    func testCancelIgnoredDuringTrip() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.cancel()
        XCTAssertEqual(sut.status, .inTrip)
        sut.reset()
    }

    func testSaveFailureReportsErrorButStillCompletes() async {
        let sut = makeSUT(repository: FailingTripRepository())
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await complete(sut)
        XCTAssertEqual(sut.errorKey, .errorSaveFailed)
        XCTAssertNotNil(completed)
        XCTAssertEqual(sut.status, .completed)
    }

    func testResetReturnsToIdleAndKeepsLocation() async {
        let sut = makeSUT()
        await complete(sut)
        sut.reset()
        XCTAssertEqual(sut.status, .idle)
        XCTAssertNil(sut.quote)
        XCTAssertNil(sut.vehicle)
        XCTAssertNil(sut.destination)
        XCTAssertEqual(sut.currentFare, 0)
        XCTAssertEqual(sut.traveledMeters, 0)
        XCTAssertFalse(sut.reportedProblem)
        XCTAssertFalse(sut.routeChanged)
        XCTAssertEqual(sut.userLocation, testUser)
        XCTAssertTrue(sut.mapState.route.isEmpty)
    }

    private var customOriginPlace: Place {
        Place(id: "origin", title: "Origem Teste", address: "Rua Origem Teste, 7", coordinate: testUser.offset(distanceMeters: 1500, bearingDegrees: 270))
    }

    func testOriginFollowsUserByDefault() async {
        let sut = makeSUT()
        await sut.loadLocation()
        XCTAssertTrue(sut.followsUserLocation)
        XCTAssertNil(sut.customOrigin)
        XCTAssertEqual(sut.originCoordinate, testUser)
        XCTAssertEqual(sut.mapState.user, testUser)
    }

    func testQuoteUsesCustomOrigin() async {
        let directions = MockDirections()
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.setOrigin(customOriginPlace)
        await sut.selectDestination(destinationPlace)
        XCTAssertFalse(sut.followsUserLocation)
        XCTAssertEqual(directions.requests.last?.0, customOriginPlace.coordinate)
        XCTAssertEqual(sut.mapState.user, customOriginPlace.coordinate)
        XCTAssertEqual(sut.quote?.route.distanceMeters ?? 0, customOriginPlace.coordinate.distance(to: destinationPlace.coordinate), accuracy: 5)
    }

    func testChangingOriginRequotesExistingDestination() async {
        let directions = MockDirections()
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let before = sut.quote?.route.distanceMeters ?? 0
        await sut.setOrigin(customOriginPlace)
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertNotEqual(sut.quote?.route.distanceMeters ?? 0, before, accuracy: 1)
        await sut.setOrigin(nil)
        XCTAssertTrue(sut.followsUserLocation)
        XCTAssertEqual(sut.quote?.route.distanceMeters ?? 0, before, accuracy: 5)
    }

    func testCarIsDispatchedToCustomOriginAndTripStartsThere() async throws {
        let directions = MockDirections()
        let sut = makeSUT(directions: directions)
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await sut.loadLocation()
        await sut.setOrigin(customOriginPlace)
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertEqual(directions.requests.last?.1, customOriginPlace.coordinate)
        await sut.motionTask?.value
        sut.startTrip()
        XCTAssertEqual(sut.mapState.origin, customOriginPlace.coordinate)
        await sut.motionTask?.value
        let summary = try XCTUnwrap(completed)
        XCTAssertEqual(summary.origin, customOriginPlace.coordinate)
        XCTAssertEqual(summary.originAddress, customOriginPlace.address)
    }

    func testSetOriginIgnoredDuringTrip() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        await sut.setOrigin(customOriginPlace)
        XCTAssertNil(sut.customOrigin)
        sut.reset()
    }

    func testResetRestoresFollowingUser() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.setOrigin(customOriginPlace)
        sut.reset()
        XCTAssertTrue(sut.followsUserLocation)
    }

    func testOriginFollowsUserMovementWhenQuoting() async {
        let moving = MovingLocation(testUser)
        let sut = makeSUT(locationProvider: moving)
        await sut.loadLocation()
        let moved = testUser.offset(distanceMeters: 400, bearingDegrees: 0)
        moving.coordinate = moved
        await sut.selectDestination(destinationPlace)
        XCTAssertEqual(sut.userLocation, moved)
        XCTAssertEqual(sut.originCoordinate, moved)
    }

    func testSmallMovementDoesNotRefreshOrigin() async {
        let moving = MovingLocation(testUser)
        let sut = makeSUT(locationProvider: moving)
        await sut.loadLocation()
        moving.coordinate = testUser.offset(distanceMeters: 5, bearingDegrees: 0)
        await sut.refreshLocation()
        XCTAssertEqual(sut.userLocation, testUser)
    }

    func testRequestCarRequotesWhenUserMoved() async {
        let moving = MovingLocation(testUser)
        let directions = MockDirections()
        let sut = makeSUT(locationProvider: moving, directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let moved = testUser.offset(distanceMeters: 600, bearingDegrees: 180)
        moving.coordinate = moved
        await sut.requestCar()
        XCTAssertEqual(sut.originCoordinate, moved)
        XCTAssertEqual(directions.requests.last?.1, moved)
        XCTAssertTrue(directions.requests.contains { $0.0 == moved && $0.1 == destinationPlace.coordinate })
        sut.cancel()
    }

    func testCustomOriginIgnoresUserMovement() async {
        let moving = MovingLocation(testUser)
        let sut = makeSUT(locationProvider: moving)
        await sut.loadLocation()
        await sut.setOrigin(customOriginPlace)
        moving.coordinate = testUser.offset(distanceMeters: 900, bearingDegrees: 0)
        await sut.refreshLocation()
        XCTAssertEqual(sut.userLocation, testUser)
        XCTAssertEqual(sut.originCoordinate, customOriginPlace.coordinate)
    }

    func testOriginFieldStartsFilledWithCurrentAddress() async {
        let sut = makeSUT()
        await sut.loadLocation()
        XCTAssertEqual(sut.originField.text, "Rua Origem, 10")
        XCTAssertFalse(sut.originField.hasUserEdits)
        XCTAssertEqual(sut.destinationField.text, "")
    }

    func testOriginFieldFallsBackToCurrentLocationLabel() async {
        let sut = makeSUT(geocoder: MockGeocoder(result: .failure(VoyaError.network)))
        await sut.loadLocation()
        XCTAssertEqual(sut.originField.text, L10n.rideCurrentLocation.localized)
    }

    func testAddressArrivalDoesNotOverwriteUserTyping() async {
        let sut = makeSUT()
        sut.originField.text = "Av"
        await sut.loadLocation()
        XCTAssertEqual(sut.originField.text, "Av")
        XCTAssertTrue(sut.originField.hasUserEdits)
    }

    func testOriginFieldFollowsUserAddressWhenMoving() async {
        let moving = MovingLocation(testUser)
        let sut = makeSUT(locationProvider: moving, geocoder: MockGeocoder(result: .success("Rua Nova, 99")))
        await sut.loadLocation()
        moving.coordinate = testUser.offset(distanceMeters: 500, bearingDegrees: 90)
        await sut.refreshLocation()
        XCTAssertEqual(sut.originField.text, "Rua Nova, 99")
    }

    func testDestinationFieldSelectionRequestsQuote() async {
        let places = MockPlaces()
        places.placeResult = .success(destinationPlace)
        let sut = makeSUT(places: places)
        await sut.loadLocation()
        await sut.destinationField.select(PlaceSuggestion(id: "dest", primaryText: "Destino Teste", secondaryText: ""))
        await sut.selectionTask?.value
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertEqual(sut.quote?.destination, destinationPlace)
        XCTAssertEqual(sut.destinationField.text, "Destino Teste")
    }

    func testOriginFieldSelectionSetsCustomOrigin() async {
        let places = MockPlaces()
        places.placeResult = .success(customOriginPlace)
        let sut = makeSUT(places: places)
        await sut.loadLocation()
        await sut.originField.select(PlaceSuggestion(id: "origin", primaryText: "Origem Teste", secondaryText: ""))
        await sut.selectionTask?.value
        XCTAssertEqual(sut.customOrigin, customOriginPlace)
        XCTAssertFalse(sut.followsUserLocation)
        XCTAssertEqual(sut.originField.text, "Origem Teste")
    }

    func testUseCurrentLocationRestoresOriginText() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.setOrigin(customOriginPlace)
        XCTAssertEqual(sut.originField.text, "Origem Teste")
        await sut.useCurrentLocation()
        XCTAssertTrue(sut.followsUserLocation)
        XCTAssertEqual(sut.originField.text, "Rua Origem, 10")
    }

    func testEditingEndedRestoresExpectedTexts() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.originField.text = "Abc"
        sut.destinationField.text = "Xyz"
        sut.originEditingEnded()
        sut.destinationEditingEnded()
        XCTAssertEqual(sut.originField.text, "Rua Origem, 10")
        XCTAssertEqual(sut.destinationField.text, "Destino Teste")
    }

    func testDestinationEditingEndedClearsWhenNoDestination() async {
        let sut = makeSUT()
        sut.destinationField.text = "Abc"
        sut.destinationEditingEnded()
        XCTAssertEqual(sut.destinationField.text, "")
    }

    func testFailedQuoteRestoresDestinationField() async {
        let directions = MockDirections()
        directions.handler = { _, _ in throw VoyaError.noRoute }
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        sut.destinationField.setText("Destino Teste")
        await sut.selectDestination(destinationPlace)
        XCTAssertNil(sut.destination)
        XCTAssertEqual(sut.destinationField.text, "")
        XCTAssertEqual(sut.errorKey, .errorNoRoute)
    }

    func testCancelQuoteClearsDestinationField() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.cancel()
        XCTAssertEqual(sut.destinationField.text, "")
    }

    func testResetClearsFields() async {
        let sut = makeSUT()
        await complete(sut)
        sut.reset()
        XCTAssertEqual(sut.destinationField.text, "")
        XCTAssertEqual(sut.originField.text, "Rua Origem, 10")
        XCTAssertFalse(sut.isChangingRoute)
    }

    func testRouteChangeSearchFlow() async {
        let places = MockPlaces()
        places.placeResult = .success(otherPlace)
        let ticks = ManualTickSource()
        let sut = makeSUT(places: places, ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.beginRouteChange()
        XCTAssertTrue(sut.isChangingRoute)
        await sut.routeField.select(PlaceSuggestion(id: "other", primaryText: "Outro Destino", secondaryText: ""))
        await sut.selectionTask?.value
        XCTAssertEqual(sut.destination, otherPlace)
        XCTAssertTrue(sut.routeChanged)
        XCTAssertFalse(sut.isChangingRoute)
        XCTAssertEqual(sut.routeField.text, "")
        sut.reset()
    }

    func testRouteChangeCanBeCancelled() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.beginRouteChange()
        XCTAssertFalse(sut.isChangingRoute)
        sut.startTrip()
        sut.beginRouteChange()
        sut.routeField.text = "Ou"
        sut.cancelRouteChange()
        XCTAssertFalse(sut.isChangingRoute)
        XCTAssertEqual(sut.routeField.text, "")
        sut.reset()
    }

    func testEmergencyStopClosesRouteChange() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.beginRouteChange()
        sut.emergencyStop()
        XCTAssertFalse(sut.isChangingRoute)
        sut.reset()
    }

    func testDispatchRetriesWhenApproachRouteFails() async {
        let directions = MockDirections()
        var calls = 0
        directions.handler = { origin, destination in
            calls += 1
            if calls == 2 || calls == 3 {
                throw VoyaError.noRoute
            }
            return StraightLineDirectionsService.makeRoute(from: origin, to: destination)
        }
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertEqual(sut.status, .vehicleApproaching)
        XCTAssertEqual(directions.requests.count, 4)
        sut.cancel()
    }

    func testDispatchGivesUpAfterEightAttempts() async {
        let directions = MockDirections()
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        directions.handler = { _, _ in throw VoyaError.noRoute }
        await sut.requestCar()
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertEqual(sut.errorKey, .errorNoRoute)
        XCTAssertEqual(directions.requests.count, 9)
    }

    func testSecondDestinationSelectionCancelsTheFirst() async throws {
        let directions = HangingDirections()
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        sut.destinationField.onSelect?(destinationPlace)
        await waitUntil { directions.requests.count == 1 }
        sut.destinationField.onSelect?(otherPlace)
        await waitUntil { directions.requests.count == 2 }
        directions.releaseAll()
        await waitUntil { sut.status == .quoted }
        XCTAssertEqual(sut.destination?.id, otherPlace.id)
        XCTAssertEqual(sut.quote?.destination.id, otherPlace.id)
        sut.reset()
    }

    func testResetCancelsPendingDestinationSelection() async {
        let directions = HangingDirections()
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        sut.destinationField.onSelect?(destinationPlace)
        await waitUntil { directions.requests.count == 1 }
        sut.reset()
        directions.releaseAll()
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(sut.status, .idle)
        XCTAssertNil(sut.quote)
    }

    func testReplacementFailureClearsReportedProblem() async {
        let directions = MockDirections()
        let ticks = ManualTickSource()
        let sut = makeSUT(directions: directions, ticks: ticks)
        await arriveManually(sut, ticks)
        directions.handler = { _, _ in throw VoyaError.noRoute }
        sut.reportProblem(.dirtyInterior)
        await sut.replacementTask?.value
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertFalse(sut.reportedProblem)
        XCTAssertFalse(sut.requiresCancellationFee)
    }

    func testVehicleSpawnsOnRoadPointNotOnRawRandomPoint() async {
        let roadPoint = testUser.offset(distanceMeters: 900, bearingDegrees: 45)
        let directions = MockDirections()
        approachHandler(directions) { _ in
            StraightLineDirectionsService.makeRoute(from: roadPoint, to: testUser)
        }
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertEqual(sut.status, .vehicleApproaching)
        XCTAssertEqual(sut.vehicle?.coordinate, roadPoint)
        XCTAssertNotEqual(sut.vehicle?.coordinate, vehicle.coordinate)
        sut.cancel()
    }

    func testVehicleFollowsApproachRouteUntilArrival() async {
        let roadPoint = testUser.offset(distanceMeters: 900, bearingDegrees: 45)
        let directions = MockDirections()
        let route = StraightLineDirectionsService.makeRoute(from: roadPoint, to: testUser)
        approachHandler(directions) { _ in route }
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        await sut.motionTask?.value
        XCTAssertEqual(sut.status, .vehicleArrived)
        XCTAssertEqual(sut.vehicle?.coordinate.distance(to: route.points.last ?? testUser) ?? 1, 0, accuracy: 1)
    }

    func testRouteStartingOutsideRadiusIsRejectedAndRetried() async {
        let farPoint = testUser.offset(distanceMeters: 2600, bearingDegrees: 0)
        let goodPoint = testUser.offset(distanceMeters: 800, bearingDegrees: 180)
        let directions = MockDirections()
        approachHandler(directions) { call in
            StraightLineDirectionsService.makeRoute(from: call < 3 ? farPoint : goodPoint, to: testUser)
        }
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertEqual(sut.status, .vehicleApproaching)
        XCTAssertEqual(sut.vehicle?.coordinate, goodPoint)
        XCTAssertEqual(directions.requests.count, 4)
        sut.cancel()
    }

    func testTooLongApproachRouteIsRejected() async {
        let roadPoint = testUser.offset(distanceMeters: 900, bearingDegrees: 90)
        let directions = MockDirections()
        approachHandler(directions) { call in
            let route = StraightLineDirectionsService.makeRoute(from: roadPoint, to: testUser)
            if call == 1 {
                return RoutePath(points: route.points, distanceMeters: 9000, durationSeconds: 900)
            }
            return route
        }
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertEqual(sut.status, .vehicleApproaching)
        XCTAssertEqual(directions.requests.count, 3)
        sut.cancel()
    }

    func testNoCarIsCreatedWhenEveryCandidateIsOffRoad() async {
        let farPoint = testUser.offset(distanceMeters: 3500, bearingDegrees: 0)
        let directions = MockDirections()
        approachHandler(directions) { _ in
            StraightLineDirectionsService.makeRoute(from: farPoint, to: testUser)
        }
        let sut = makeSUT(directions: directions)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertNil(sut.vehicle)
        XCTAssertEqual(sut.errorKey, .errorNoRoute)
    }

    func testTabBarIsVisibleOnlyWhenIdle() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        XCTAssertTrue(sut.showsTabBar)
        await sut.loadLocation()
        XCTAssertTrue(sut.showsTabBar)
        await sut.selectDestination(destinationPlace)
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertFalse(sut.showsTabBar)
        await sut.requestCar()
        XCTAssertEqual(sut.status, .vehicleApproaching)
        XCTAssertFalse(sut.showsTabBar)
        ticks.fire(60)
        await waitUntil { sut.status == .vehicleArrived }
        XCTAssertFalse(sut.showsTabBar)
        sut.startTrip()
        XCTAssertFalse(sut.showsTabBar)
        sut.emergencyStop()
        XCTAssertFalse(sut.showsTabBar)
        sut.reset()
        XCTAssertTrue(sut.showsTabBar)
    }

    func testTabBarReturnsAfterCancellingQuote() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        XCTAssertFalse(sut.showsTabBar)
        sut.cancel()
        XCTAssertTrue(sut.showsTabBar)
    }

    func testCameraTokenIncreasesOnTransitions() async {
        let sut = makeSUT()
        await sut.loadLocation()
        let afterLocation = sut.cameraToken
        await sut.selectDestination(destinationPlace)
        XCTAssertGreaterThan(sut.cameraToken, afterLocation)
        XCTAssertEqual(sut.cameraTargets, sut.quote?.route.points)
        XCTAssertGreaterThan(sut.cameraTargets.count, 2)
    }

    func testCameraFocusesApproachRouteWhenCarIsRequested() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let afterQuote = sut.cameraToken
        await sut.requestCar()
        XCTAssertGreaterThan(sut.cameraToken, afterQuote)
        XCTAssertEqual(sut.cameraTargets, sut.mapState.approachRoute + (sut.quote?.route.points ?? []) + [testUser])
        sut.cancel()
        XCTAssertEqual(sut.cameraTargets, sut.quote?.route.points)
    }

    func testCameraFocusesTripRouteWhenTripStarts() async {
        let sut = makeSUT()
        await arrive(sut)
        sut.startTrip()
        XCTAssertEqual(sut.cameraTargets, sut.quote?.route.points)
        sut.reset()
    }

    func testCancellationFeeIsRequiredOnlyAfterCarWasRequested() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        XCTAssertFalse(sut.requiresCancellationFee)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        XCTAssertFalse(sut.requiresCancellationFee)
        await sut.requestCar()
        XCTAssertEqual(sut.status, .vehicleApproaching)
        XCTAssertTrue(sut.requiresCancellationFee)
        ticks.fire(60)
        await waitUntil { sut.status == .vehicleArrived }
        XCTAssertTrue(sut.requiresCancellationFee)
        XCTAssertEqual(sut.cancellationFee, calculator.minimumFare)
        sut.cancel()
    }

    func testPayingCancellationFeeSavesCanceledTripAndResets() async throws {
        let repository = InMemoryTripRepository()
        let sut = makeSUT(discounts: FixedDiscount(percent: 40), repository: repository)
        await arrive(sut)
        sut.cancelPayingFee()
        XCTAssertEqual(sut.status, .idle)
        XCTAssertNil(sut.quote)
        XCTAssertNil(sut.vehicle)
        XCTAssertTrue(sut.mapState.route.isEmpty)
        let trip = try XCTUnwrap(repository.saved.first)
        XCTAssertEqual(repository.saved.count, 1)
        XCTAssertEqual(trip.status, .canceled)
        XCTAssertEqual(trip.price, calculator.minimumFare, accuracy: 0.001)
        XCTAssertEqual(trip.destinationName, destinationPlace.title)
        XCTAssertEqual(trip.distanceMeters, 0)
    }

    func testPayingCancellationFeeWhileCarApproaches() async throws {
        let repository = InMemoryTripRepository()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, repository: repository)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        sut.cancelPayingFee()
        XCTAssertEqual(sut.status, .idle)
        XCTAssertEqual(repository.saved.map(\.status), [.canceled])
    }

    func testCancellationFeeSaveFailureShowsError() async {
        let sut = makeSUT(repository: FailingTripRepository())
        await arrive(sut)
        sut.cancelPayingFee()
        XCTAssertEqual(sut.errorKey, .errorSaveFailed)
        XCTAssertEqual(sut.status, .idle)
    }

    func testPlainCancelDoesNotChargeAnything() async {
        let repository = InMemoryTripRepository()
        let sut = makeSUT(repository: repository)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.cancel()
        XCTAssertTrue(repository.saved.isEmpty)
    }

    func testNoDiscountQuoteHasFullPrice() async throws {
        let sut = makeSUT(discounts: FixedDiscount(percent: 0))
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let quote = try XCTUnwrap(sut.quote)
        XCTAssertFalse(quote.hasDiscount)
        XCTAssertEqual(quote.fare, quote.originalFare, accuracy: 0.0001)
    }

    func testQuoteAppliesDiscountAndKeepsOriginalFare() async throws {
        let sut = makeSUT(discounts: FixedDiscount(percent: 25))
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let quote = try XCTUnwrap(sut.quote)
        let original = calculator.fare(distanceMeters: quote.route.distanceMeters, durationSeconds: quote.route.durationSeconds)
        XCTAssertEqual(quote.discountPercent, 25)
        XCTAssertEqual(quote.originalFare, original, accuracy: 0.001)
        XCTAssertEqual(quote.fare, PriceDiscount.apply(original, percent: 25), accuracy: 0.001)
        XCTAssertLessThan(quote.fare, quote.originalFare)
    }

    func testDiscountStaysTheSameWhenSameDestinationIsRequoted() async {
        let discounts = SequenceDiscount([20, 55])
        let sut = makeSUT(discounts: discounts)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.setOrigin(customOriginPlace)
        XCTAssertEqual(sut.quote?.discountPercent, 20)
        XCTAssertEqual(discounts.calls, 1)
    }

    func testNewDestinationRollsANewDiscount() async {
        let discounts = SequenceDiscount([20, 55])
        let sut = makeSUT(discounts: discounts)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.selectDestination(otherPlace)
        XCTAssertEqual(sut.quote?.discountPercent, 55)
        sut.cancel()
        await sut.selectDestination(destinationPlace)
        XCTAssertEqual(discounts.calls, 3)
    }

    func testTripPriceUsesDiscount() async throws {
        let sut = makeSUT(discounts: FixedDiscount(percent: 40))
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await complete(sut)
        let summary = try XCTUnwrap(completed)
        let full = calculator.fare(distanceMeters: summary.distanceMeters, durationSeconds: summary.durationSeconds)
        XCTAssertEqual(summary.price, PriceDiscount.apply(full, percent: 40, minimumFare: calculator.minimumFare), accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(summary.price, calculator.minimumFare)
        XCTAssertLessThan(summary.price, full)
    }

    func testLiveFareUsesDiscount() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(discounts: FixedDiscount(percent: 50), ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        XCTAssertEqual(sut.currentFare, calculator.minimumFare, accuracy: 0.001)
        sut.reset()
    }

    func testEstimatedArrivalWhileCarApproachesIncludesWaitAndTrip() async throws {
        let sut = makeSUT(ticks: ManualTickSource())
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let quote = try XCTUnwrap(sut.quote)
        let reference = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(sut.estimatedArrival(from: reference), reference.addingTimeInterval(quote.route.durationSeconds))
        await sut.requestCar()
        let waiting = sut.etaSeconds
        XCTAssertGreaterThan(waiting, 0)
        XCTAssertEqual(sut.estimatedArrival(from: reference), reference.addingTimeInterval(waiting + quote.route.durationSeconds))
        sut.cancel()
    }

    func testEstimatedArrivalAfterCarArrivedIsTripDurationOnly() async throws {
        let sut = makeSUT()
        await arrive(sut)
        let quote = try XCTUnwrap(sut.quote)
        let reference = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(sut.estimatedArrival(from: reference), reference.addingTimeInterval(quote.route.durationSeconds))
    }

    func testEstimatedArrivalIsNilWithoutQuote() {
        XCTAssertNil(makeSUT().estimatedArrival(from: Date()))
    }

    func testSpeedIsShownOnlyWhileTheCarMoves() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        XCTAssertEqual(sut.speedKmh, 0)
        sut.startTrip()
        XCTAssertEqual(sut.speedKmh, SpeedProfile.kmh(at: 0), accuracy: 0.001)
        sut.emergencyStop()
        XCTAssertEqual(sut.speedKmh, 0)
        sut.resumeTrip()
        XCTAssertEqual(sut.speedKmh, SpeedProfile.kmh(at: sut.elapsedSeconds), accuracy: 0.001)
        sut.emergencyStop()
        XCTAssertEqual(sut.speedKmh, 0)
        sut.reset()
    }

    func testSpeedOscillatesBetweenFiftyAndEightyKilometersPerHour() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        var samples = [sut.speedKmh]
        for step in 1...40 {
            ticks.fire(1)
            await waitUntil { sut.elapsedSeconds >= Double(step) * 2 }
            samples.append(sut.speedKmh)
        }
        XCTAssertTrue(samples.allSatisfy { $0 >= 50 - 0.001 && $0 <= 80 + 0.001 })
        XCTAssertLessThan(samples.min() ?? 100, 55)
        XCTAssertGreaterThan(samples.max() ?? 0, 75)
        XCTAssertGreaterThanOrEqual(Set(samples.map { Int($0.rounded()) }).count, 9)
        sut.reset()
    }

    func testTimeToDestinationShrinksAsTheTripProgresses() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        let initial = sut.timeToDestinationSeconds
        XCTAssertEqual(initial, sut.remainingMeters / SpeedProfile.averageMetersPerSecond, accuracy: 0.001)
        XCTAssertGreaterThan(initial, 0)
        ticks.fire(20)
        await waitUntil { sut.elapsedSeconds >= 40 }
        XCTAssertLessThan(sut.timeToDestinationSeconds, initial)
        sut.reset()
    }
    func testDefaultCategoryIsComfortAndAuroraIsThirtyPercentPricier() async throws {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let quote = try XCTUnwrap(sut.quote)
        XCTAssertEqual(sut.category, .comfort)
        XCTAssertEqual(quote.originalFare(for: .aurora), (quote.originalFare(for: .comfort) * 1.3 * 100).rounded() / 100, accuracy: 0.0001)
        sut.selectCategory(.aurora)
        XCTAssertEqual(sut.category, .aurora)
        XCTAssertEqual(sut.quote?.originalFare, quote.originalFare(for: .aurora))
        XCTAssertGreaterThan(try XCTUnwrap(sut.quote).fare, quote.fare)
        sut.selectCategory(.comfort)
        XCTAssertEqual(sut.quote?.fare, quote.fare)
    }

    func testCategoryKeepsDiscountAndIsLockedAfterRequestingCar() async {
        let sut = makeSUT(discounts: FixedDiscount(percent: 20), ticks: ManualTickSource())
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.selectCategory(.aurora)
        XCTAssertEqual(sut.quote?.discountPercent, 20)
        await sut.requestCar()
        sut.selectCategory(.comfort)
        XCTAssertEqual(sut.category, .aurora)
        sut.cancel()
    }

    func testCategoryCannotBeChosenWithoutQuote() {
        let sut = makeSUT()
        sut.selectCategory(.aurora)
        XCTAssertEqual(sut.category, .comfort)
        XCTAssertNil(sut.quote)
    }

    func testRequestedVehicleCarriesSelectedCategory() async {
        let sut = makeSUT(ticks: ManualTickSource())
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.selectCategory(.aurora)
        await sut.requestCar()
        XCTAssertEqual(sut.vehicle?.category, .aurora)
        XCTAssertEqual(sut.vehicle?.model, "Voya Aurora")
        XCTAssertEqual(sut.mapState.vehicle?.category, .aurora)
        sut.cancel()
    }

    func testAuroraTripCostsThirtyPercentMore() async throws {
        let comfort = makeSUT()
        var comfortSummary: TripSummary?
        comfort.onTripCompleted = { comfortSummary = $0 }
        await complete(comfort)
        let aurora = makeSUT()
        var auroraSummary: TripSummary?
        aurora.onTripCompleted = { auroraSummary = $0 }
        await aurora.loadLocation()
        await aurora.selectDestination(destinationPlace)
        aurora.selectCategory(.aurora)
        await aurora.requestCar()
        await aurora.motionTask?.value
        aurora.startTrip()
        await aurora.motionTask?.value
        let base = try XCTUnwrap(comfortSummary)
        let premium = try XCTUnwrap(auroraSummary)
        XCTAssertEqual(premium.category, .aurora)
        XCTAssertEqual(base.category, .comfort)
        XCTAssertEqual(premium.price, VehicleCategory.aurora.price(fromComfort: base.price), accuracy: 0.011)
    }

    func testAuroraCancellationFeeIsThirtyPercentHigher() async {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.selectCategory(.aurora)
        XCTAssertEqual(sut.cancellationFee, VehicleCategory.aurora.price(fromComfort: calculator.minimumFare), accuracy: 0.0001)
        sut.cancel()
    }

    func testVoyaCardIsTheDefaultPaymentMethod() {
        XCTAssertEqual(makeSUT().paymentMethod, PaymentCatalog.voyaCard)
    }

    func testPaymentMethodCanBeChangedOnlyToAcceptedMethods() async {
        let sut = makeSUT(ticks: ManualTickSource())
        sut.selectPaymentMethod(PaymentCatalog.visa)
        XCTAssertEqual(sut.paymentMethod, PaymentCatalog.visa)
        sut.selectPaymentMethod(PaymentMethod(id: "pix", kind: .creditCard, brand: "Pix", lastFour: "0000"))
        XCTAssertEqual(sut.paymentMethod, PaymentCatalog.visa)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.selectPaymentMethod(PaymentCatalog.mastercard)
        XCTAssertEqual(sut.paymentMethod, PaymentCatalog.mastercard)
        await sut.requestCar()
        sut.selectPaymentMethod(PaymentCatalog.voyaCard)
        XCTAssertEqual(sut.paymentMethod, PaymentCatalog.mastercard)
        sut.cancel()
    }

    func testQuotePointsOnlyForVoyaCard() async throws {
        let sut = makeSUT()
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let quote = try XCTUnwrap(sut.quote)
        XCTAssertEqual(sut.pointsForCurrentQuote, PointsPolicy.points(for: quote.fare))
        XCTAssertGreaterThan(sut.pointsForCurrentQuote, 0)
        sut.selectPaymentMethod(PaymentCatalog.visa)
        XCTAssertEqual(sut.pointsForCurrentQuote, 0)
        sut.cancel()
    }

    func testPaidTripWithVoyaCardEarnsPoints() async throws {
        let store = InMemoryPointsStore(balance: 100)
        let sut = makeSUT(points: store)
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await complete(sut)
        let summary = try XCTUnwrap(completed)
        XCTAssertEqual(summary.pointsEarned, PointsPolicy.points(for: summary.price))
        XCTAssertGreaterThan(summary.pointsEarned, 0)
        XCTAssertEqual(store.balance, 100 + summary.pointsEarned)
        XCTAssertEqual(sut.pointsBalance, store.balance)
        XCTAssertEqual(summary.paymentTitle, PaymentCatalog.voyaCard.summaryTitle)
    }

    func testCreditCardTripEarnsNoPoints() async throws {
        let store = InMemoryPointsStore()
        let sut = makeSUT(points: store)
        sut.selectPaymentMethod(PaymentCatalog.visa)
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await complete(sut)
        let summary = try XCTUnwrap(completed)
        XCTAssertEqual(summary.pointsEarned, 0)
        XCTAssertEqual(store.balance, 0)
        XCTAssertEqual(summary.paymentTitle, PaymentCatalog.visa.summaryTitle)
    }

    func testCancellationFeeEarnsNoPoints() async {
        let store = InMemoryPointsStore()
        let sut = makeSUT(points: store)
        await arrive(sut)
        sut.cancelPayingFee()
        XCTAssertEqual(store.balance, 0)
    }

    func testFeedbackIsRequestedWhenTripEnds() async {
        let sut = makeSUT()
        XCTAssertFalse(sut.awaitingFeedback)
        await complete(sut)
        XCTAssertEqual(sut.status, .completed)
        XCTAssertTrue(sut.awaitingFeedback)
        XCTAssertNotNil(sut.completedSummary)
    }

    func testLikingTheTripSavesFeedbackAndFinishes() async throws {
        let repository = InMemoryTripRepository()
        let sut = makeSUT(repository: repository)
        var finished: TripSummary?
        sut.onFeedbackFinished = { finished = $0 }
        await complete(sut)
        XCTAssertNil(finished)
        sut.submitFeedback(liked: true)
        XCTAssertFalse(sut.awaitingFeedback)
        XCTAssertNil(sut.completedSummary)
        XCTAssertEqual(try XCTUnwrap(finished).liked, true)
        XCTAssertEqual(repository.saved.first?.liked, true)
    }

    func testDislikingTheTripSavesFeedback() async throws {
        let repository = InMemoryTripRepository()
        let sut = makeSUT(repository: repository)
        var finished: TripSummary?
        sut.onFeedbackFinished = { finished = $0 }
        await complete(sut)
        sut.submitFeedback(liked: false)
        XCTAssertEqual(try XCTUnwrap(finished).liked, false)
        XCTAssertEqual(repository.saved.first?.liked, false)
    }

    func testFeedbackCanOnlyBeGivenOnce() async {
        let sut = makeSUT()
        var finished = 0
        sut.onFeedbackFinished = { _ in finished += 1 }
        await complete(sut)
        sut.submitFeedback(liked: true)
        sut.submitFeedback(liked: false)
        XCTAssertEqual(finished, 1)
    }

    func testFeedbackIgnoredBeforeTripEnds() async {
        let sut = makeSUT()
        var finished = 0
        sut.onFeedbackFinished = { _ in finished += 1 }
        sut.submitFeedback(liked: true)
        XCTAssertEqual(finished, 0)
    }

    func testFeedbackSaveFailureStillFinishesAndReportsError() async {
        let sut = makeSUT(repository: FailingTripRepository())
        var finished: TripSummary?
        sut.onFeedbackFinished = { finished = $0 }
        await complete(sut)
        sut.submitFeedback(liked: true)
        XCTAssertEqual(finished?.liked, true)
        XCTAssertEqual(sut.errorKey, .errorSaveFailed)
    }

    func testResetClearsFeedbackAndCategory() async {
        let sut = makeSUT()
        await complete(sut)
        sut.reset()
        XCTAssertFalse(sut.awaitingFeedback)
        XCTAssertNil(sut.completedSummary)
        XCTAssertEqual(sut.category, .comfort)
        XCTAssertEqual(sut.status, .idle)
    }

    func testAuroraQuoteHasNoDiscountEvenWhenComfortDoes() async throws {
        let sut = makeSUT(discounts: FixedDiscount(percent: 40))
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        let comfort = try XCTUnwrap(sut.quote)
        XCTAssertTrue(comfort.hasDiscount)
        XCTAssertLessThan(comfort.fare, comfort.originalFare)
        sut.selectCategory(.aurora)
        let aurora = try XCTUnwrap(sut.quote)
        XCTAssertFalse(aurora.hasDiscount)
        XCTAssertEqual(aurora.appliedDiscountPercent, 0)
        XCTAssertEqual(aurora.fare, aurora.originalFare, accuracy: 0.0001)
        XCTAssertEqual(aurora.fare, VehicleCategory.aurora.price(fromComfort: comfort.baseFare), accuracy: 0.0001)
        sut.selectCategory(.comfort)
        XCTAssertTrue(try XCTUnwrap(sut.quote).hasDiscount)
        sut.cancel()
    }

    func testAuroraTripIsChargedWithoutDiscountAndSavesNothing() async throws {
        let sut = makeSUT(discounts: FixedDiscount(percent: 50))
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.selectCategory(.aurora)
        await sut.requestCar()
        await sut.motionTask?.value
        sut.startTrip()
        await sut.motionTask?.value
        let summary = try XCTUnwrap(completed)
        let full = VehicleCategory.aurora.price(fromComfort: calculator.fare(distanceMeters: summary.distanceMeters, durationSeconds: summary.durationSeconds))
        XCTAssertEqual(summary.price, full, accuracy: 0.001)
        XCTAssertEqual(summary.savedAmount, 0, accuracy: 0.0001)
    }

    func testComfortTripRecordsHowMuchWasSaved() async throws {
        let sut = makeSUT(discounts: FixedDiscount(percent: 50))
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await complete(sut)
        let summary = try XCTUnwrap(completed)
        let full = calculator.fare(distanceMeters: summary.distanceMeters, durationSeconds: summary.durationSeconds)
        XCTAssertEqual(summary.savedAmount, full - summary.price, accuracy: 0.011)
        XCTAssertGreaterThan(summary.savedAmount, 0)
    }

    func testPaymentMethodComesFromSavedSettings() {
        let settings = AppSettings.ephemeral()
        settings.preferredPaymentID = PaymentCatalog.mastercard.id
        let sut = makeSUT(settings: settings)
        XCTAssertEqual(sut.paymentMethod, PaymentCatalog.mastercard)
    }

    func testChoosingPaymentMethodSavesItInSettings() {
        let settings = AppSettings.ephemeral()
        let sut = makeSUT(settings: settings)
        sut.selectPaymentMethod(PaymentCatalog.visa)
        XCTAssertEqual(settings.preferredPaymentID, PaymentCatalog.visa.id)
        XCTAssertEqual(sut.paymentMethod, PaymentCatalog.visa)
    }

    func testChangingSavedPaymentInSettingsNotifiesTheRideViewModel() {
        let settings = AppSettings.ephemeral()
        let sut = makeSUT(settings: settings)
        var notifications = 0
        let cancellable = sut.objectWillChange.sink { notifications += 1 }
        settings.preferredPaymentID = PaymentCatalog.visa.id
        XCTAssertGreaterThan(notifications, 0)
        cancellable.cancel()
    }

    private func fleet(_ codes: [String]) -> SequenceDispatcher {
        SequenceDispatcher(codes.enumerated().map { index, code in
            Vehicle(
                code: code,
                model: "Voya Comfort",
                coordinate: testUser.offset(distanceMeters: 800 + Double(index) * 50, bearingDegrees: 0),
                bearing: 180
            )
        })
    }

    func testProblemReportOnlyWorksWhenTheCarHasArrived() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        sut.reportProblem(.dirtyInterior)
        XCTAssertFalse(sut.reportedProblem)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.reportProblem(.dirtyInterior)
        XCTAssertFalse(sut.reportedProblem)
        await sut.requestCar()
        sut.reportProblem(.dirtyInterior)
        XCTAssertFalse(sut.reportedProblem)
        XCTAssertFalse(sut.isReplacingVehicle)
        sut.cancel()
    }

    func testProblemThatBlocksBoardingBringsAnotherCar() async throws {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]))
        await arriveManually(sut, ticks)
        XCTAssertEqual(sut.vehicle?.code, "VY-1111")
        sut.reportProblem(.doorNotUnlocked)
        XCTAssertTrue(sut.reportedProblem)
        XCTAssertTrue(sut.isReplacingVehicle)
        XCTAssertEqual(sut.status, .requesting)
        XCTAssertNil(sut.vehicle)
        await sut.replacementTask?.value
        XCTAssertEqual(sut.status, .vehicleApproaching)
        XCTAssertFalse(sut.isReplacingVehicle)
        XCTAssertEqual(sut.vehicle?.code, "VY-2222")
        XCTAssertEqual(sut.mapState.vehicle?.code, "VY-2222")
        ticks.fire(200)
        await waitUntil { sut.status == .vehicleArrived }
        sut.startTrip()
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        ticks.fire(400)
        await waitUntil { sut.status == .completed }
        XCTAssertEqual(completed?.vehicleCode, "VY-2222")
        XCTAssertEqual(completed?.reportedProblem, true)
    }

    func testEveryReportedProblemBringsAnotherCar() async {
        for issue in ProblemIssue.allCases {
            let ticks = ManualTickSource()
            let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]))
            await arriveManually(sut, ticks)
            sut.reportProblem(issue)
            XCTAssertTrue(sut.reportedProblem, issue.rawValue)
            XCTAssertEqual(sut.status, .requesting, issue.rawValue)
            XCTAssertTrue(sut.isReplacingVehicle, issue.rawValue)
            await sut.replacementTask?.value
            XCTAssertEqual(sut.status, .vehicleApproaching, issue.rawValue)
            XCTAssertEqual(sut.vehicle?.code, "VY-2222", issue.rawValue)
            sut.cancel()
        }
    }
    func testReplacementCarKeepsTheChosenCategory() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]))
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.selectCategory(.aurora)
        await sut.requestCar()
        ticks.fire(60)
        await waitUntil { sut.status == .vehicleArrived }
        sut.reportProblem(.dirtyInterior)
        await sut.replacementTask?.value
        XCTAssertEqual(sut.vehicle?.category, .aurora)
        XCTAssertEqual(sut.vehicle?.model, "Voya Aurora")
        sut.cancel()
    }

    func testReplacementNeverReusesTheReportedCarCode() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-1111", "VY-1111", "VY-2222"]))
        await arriveManually(sut, ticks)
        sut.reportProblem(.vehicleMoved)
        await sut.replacementTask?.value
        XCTAssertEqual(sut.vehicle?.code, "VY-2222")
        sut.cancel()
    }

    func testCancellingWhileTheReplacementIsBeingFoundClearsEverything() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.reportProblem(.unsafeStop)
        sut.cancel()
        await sut.replacementTask?.value
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertFalse(sut.isReplacingVehicle)
        XCTAssertNil(sut.vehicle)
    }

    func testNoCancellationFeeAfterReportingAProblem() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.reportProblem(.doorOperation)
        await sut.replacementTask?.value
        XCTAssertEqual(sut.status, .vehicleApproaching)
        XCTAssertFalse(sut.requiresCancellationFee)
        sut.cancelPayingFee()
        XCTAssertEqual(sut.status, .vehicleApproaching)
        sut.cancel()
        XCTAssertFalse(sut.reportedProblem)
        XCTAssertEqual(sut.status, .quoted)
        XCTAssertNotNil(sut.quote)
    }

    func testEmergencyStopStartsASafeStopAndThenOffersAssistance() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        XCTAssertEqual(sut.status, .emergencyStopped)
        XCTAssertEqual(sut.emergencyStage, .stopping)
        XCTAssertEqual(sut.speedKmh, 0)
        await sut.emergencyTask?.value
        XCTAssertEqual(sut.emergencyStage, .assistance)
        sut.reset()
    }

    func testAssistanceIsNotOfferedBeforeTheSafeStopEnds() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, emergencyDelay: .seconds(30))
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        sut.selectEmergencyNature(.vehicleDanger)
        XCTAssertNil(sut.emergencyNature)
        XCTAssertEqual(sut.emergencyStage, .stopping)
        sut.resumeTrip()
        XCTAssertEqual(sut.status, .inTrip)
        sut.reset()
    }

    func testEmergencyNatureSelection() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        await sut.emergencyTask?.value
        sut.selectEmergencyNature(.cabinDiscomfort)
        XCTAssertEqual(sut.emergencyNature, .cabinDiscomfort)
        XCTAssertTrue(sut.helpOnWay)
        sut.reset()
    }

    func testSelectingEmergencyNatureShowsHelpOnWay() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        XCTAssertFalse(sut.helpOnWay)
        await sut.emergencyTask?.value
        XCTAssertEqual(sut.emergencyStage, .assistance)
        XCTAssertFalse(sut.helpOnWay)
        sut.selectEmergencyNature(.vehicleDanger)
        XCTAssertTrue(sut.helpOnWay)
        sut.selectEmergencyNature(.medicalOrSafety)
        XCTAssertEqual(sut.emergencyNature, .medicalOrSafety)
        XCTAssertTrue(sut.helpOnWay)
        sut.reset()
    }

    func testRescueApproachesStoppedPassengerAndFinishesWithAccruedFare() async {
        let ticks = ManualTickSource()
        let repository = InMemoryTripRepository()
        let sut = makeSUT(ticks: ticks, repository: repository, dispatcher: fleet(["VY-1111", "VY-2222"]), emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(2)
        await waitUntil { sut.traveledMeters > 0 }
        sut.emergencyStop()
        await sut.emergencyTask?.value
        let stoppedCar = sut.vehicle
        let fare = sut.currentFare
        let distance = sut.traveledMeters
        sut.selectEmergencyNature(.vehicleDanger)
        XCTAssertTrue(sut.helpOnWay)
        XCTAssertEqual(sut.status, .emergencyStopped)
        await sut.rescueDispatchTask?.value
        XCTAssertNotNil(sut.mapState.rescueVehicle)
        XCTAssertEqual(sut.mapState.vehicle, stoppedCar)
        XCTAssertNotEqual(sut.mapState.rescueVehicle?.code, stoppedCar?.code)
        XCTAssertNil(sut.mapState.chase)
        XCTAssertFalse(sut.mapState.approachRoute.isEmpty)
        XCTAssertTrue(sut.mapState.route.isEmpty)
        XCTAssertNil(sut.mapState.destination)
        XCTAssertNil(sut.mapState.origin)
        if let destination = sut.destination?.coordinate {
            XCTAssertFalse(sut.cameraTargets.contains(destination))
        }
        XCTAssertEqual(sut.traveledMeters, distance)
        XCTAssertNil(sut.completedSummary)
        ticks.fire(60)
        await waitUntil { sut.status == .completed }
        XCTAssertEqual(sut.completedSummary?.status, .emergencyStopped)
        XCTAssertEqual(sut.completedSummary?.price, fare)
        XCTAssertEqual(sut.completedSummary?.distanceMeters, distance)
        XCTAssertEqual(sut.completedSummary?.vehicleCode, stoppedCar?.code)
        XCTAssertEqual(repository.saved.count, 1)
        XCTAssertEqual(repository.saved.first?.status, .emergencyStopped)
        XCTAssertEqual(repository.saved.first?.price, fare)
    }

    func testSelectingEmergencyNatureFramesStoppedCarImmediately() async throws {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(2)
        await waitUntil { sut.traveledMeters > 0 }
        sut.emergencyStop()
        await sut.emergencyTask?.value
        sut.selectEmergencyNature(.vehicleDanger)
        let stop = try XCTUnwrap(sut.stopCoordinate)
        XCTAssertTrue(sut.helpOnWay)
        XCTAssertNil(sut.mapState.chase)
        XCTAssertEqual(sut.cameraTargets, [stop])
        XCTAssertNil(sut.mapState.origin)
        await sut.rescueDispatchTask?.value
        sut.reset()
    }

    func testRescueDispatchFramesRescueRouteWithBothCars() async throws {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(2)
        await waitUntil { sut.traveledMeters > 0 }
        sut.emergencyStop()
        await sut.emergencyTask?.value
        let stoppedCar = sut.vehicle
        sut.selectEmergencyNature(.vehicleDanger)
        let tokenBeforeDispatch = sut.cameraToken
        await sut.rescueDispatchTask?.value
        let stop = try XCTUnwrap(sut.stopCoordinate)
        XCTAssertTrue(sut.helpOnWay)
        XCTAssertNil(sut.mapState.chase)
        XCTAssertGreaterThan(sut.cameraToken, tokenBeforeDispatch)
        XCTAssertEqual(sut.cameraTargets, sut.mapState.approachRoute)
        XCTAssertEqual(sut.cameraTargets.count, StraightLineDirectionsService.steps + 1)
        XCTAssertEqual(sut.cameraTargets.first, sut.rescueVehicle?.coordinate)
        XCTAssertEqual(sut.cameraTargets.last, stop)
        XCTAssertTrue(sut.cameraTargets.contains(stop))
        XCTAssertNil(sut.mapState.origin)
        XCTAssertEqual(sut.mapState.vehicle, stoppedCar)
        XCTAssertNotNil(sut.mapState.rescueVehicle)
        XCTAssertFalse(sut.mapState.approachRoute.isEmpty)
        sut.reset()
    }

    func testRescueApproachKeepsBothCarsInFrameWhileMoving() async throws {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(2)
        await waitUntil { sut.traveledMeters > 0 }
        sut.emergencyStop()
        await sut.emergencyTask?.value
        let stoppedCar = sut.vehicle
        sut.selectEmergencyNature(.vehicleDanger)
        await sut.rescueDispatchTask?.value
        let stop = try XCTUnwrap(sut.stopCoordinate)
        let distanceAfterDispatch = sut.vehicleDistance
        ticks.fire(3)
        await waitUntil { sut.vehicleDistance < distanceAfterDispatch }
        XCTAssertEqual(sut.cameraTargets.count, StraightLineDirectionsService.steps + 1)
        XCTAssertEqual(sut.cameraTargets.last, stop)
        XCTAssertTrue(sut.cameraTargets.contains(stop))
        let latitudes = sut.cameraTargets.map(\.latitude)
        let longitudes = sut.cameraTargets.map(\.longitude)
        let rescueCoordinate = try XCTUnwrap(sut.rescueVehicle?.coordinate)
        XCTAssertTrue((latitudes.min() ?? 0)...(latitudes.max() ?? 0) ~= rescueCoordinate.latitude)
        XCTAssertTrue((longitudes.min() ?? 0)...(longitudes.max() ?? 0) ~= rescueCoordinate.longitude)
        XCTAssertEqual(sut.mapState.vehicle, stoppedCar)
        XCTAssertNil(sut.mapState.origin)
        XCTAssertNotNil(sut.mapState.rescueVehicle)
        XCTAssertFalse(sut.mapState.approachRoute.isEmpty)
        sut.reset()
    }

    func testRescueReusesApproachPanelData() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        await sut.emergencyTask?.value
        let stoppedCar = sut.vehicle
        sut.selectEmergencyNature(.vehicleDanger)
        await sut.rescueDispatchTask?.value
        XCTAssertNotNil(sut.rescueVehicle)
        XCTAssertEqual(sut.displayRescueVehicle?.code, sut.rescueVehicle?.code)
        XCTAssertNotEqual(sut.rescueVehicle?.code, stoppedCar?.code)
        XCTAssertGreaterThan(sut.vehicleDistance, 0)
        XCTAssertGreaterThan(sut.etaSeconds, 0)
        XCTAssertTrue(sut.helpOnWay)
        XCTAssertEqual(sut.mapState.rescueVehicle?.code, sut.rescueVehicle?.code)
        sut.reset()
    }

    func testResumingTripCancelsRescue() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        await sut.emergencyTask?.value
        sut.selectEmergencyNature(.vehicleDanger)
        await sut.rescueDispatchTask?.value
        XCTAssertNotNil(sut.rescueVehicle)
        sut.resumeTrip()
        XCTAssertEqual(sut.status, .inTrip)
        XCTAssertNil(sut.rescueVehicle)
        sut.reset()
    }

    func testSelectingAnotherNatureDoesNotCancelRescue() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        await sut.emergencyTask?.value
        sut.selectEmergencyNature(.vehicleDanger)
        await sut.rescueDispatchTask?.value
        XCTAssertNotNil(sut.rescueVehicle)
        sut.selectEmergencyNature(.medicalOrSafety)
        XCTAssertEqual(sut.emergencyNature, .medicalOrSafety)
        XCTAssertNotNil(sut.rescueVehicle)
        XCTAssertTrue(sut.helpOnWay)
        sut.reset()
    }

    func testRescueRouteFailureIsReportedAndCanBeRetried() async {
        let ticks = ManualTickSource()
        let directions = MockDirections()
        let sut = makeSUT(directions: directions, ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]))
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        await sut.emergencyTask?.value
        directions.handler = { _, _ in throw VoyaError.network }
        sut.selectEmergencyNature(.vehicleDanger)
        await sut.rescueDispatchTask?.value
        XCTAssertEqual(sut.errorKey, .errorNetwork)
        XCTAssertFalse(sut.helpOnWay)
        XCTAssertEqual(sut.status, .emergencyStopped)
        directions.handler = { origin, destination in
            StraightLineDirectionsService.makeRoute(from: origin, to: destination)
        }
        sut.selectEmergencyNature(.vehicleDanger)
        await sut.rescueDispatchTask?.value
        XCTAssertTrue(sut.helpOnWay)
        sut.reset()
    }

    func testRescueDoesNotReuseStoppedVehicle() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        await sut.emergencyTask?.value
        sut.selectEmergencyNature(.vehicleDanger)
        await sut.rescueDispatchTask?.value
        XCTAssertNil(sut.rescueVehicle)
        XCTAssertEqual(sut.errorKey, .errorGeneric)
        XCTAssertEqual(sut.status, .emergencyStopped)
        sut.reset()
    }

    func testMedicalEmergencyDispatchesRescue() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), emergencyDelay: .milliseconds(40))
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        await sut.emergencyTask?.value
        sut.selectEmergencyNature(.medicalOrSafety)
        XCTAssertEqual(sut.emergencyNature, .medicalOrSafety)
        await sut.rescueDispatchTask?.value
        XCTAssertNotNil(sut.rescueVehicle)
        XCTAssertTrue(sut.helpOnWay)
        sut.reset()
    }

    func testNewEmergencyStartsFromAFreshStateAfterResuming() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        await sut.emergencyTask?.value
        sut.selectEmergencyNature(.medicalOrSafety)
        sut.resumeTrip()
        sut.emergencyStop()
        XCTAssertEqual(sut.emergencyStage, .stopping)
        XCTAssertNil(sut.emergencyNature)
        sut.reset()
    }

    func testEmergencyNatureSelectionIsIgnoredOutsideAnEmergency() {
        let sut = makeSUT()
        sut.selectEmergencyNature(.vehicleDanger)
        XCTAssertNil(sut.emergencyNature)
        XCTAssertFalse(sut.helpOnWay)
    }

    func testResetClearsVoyaCenterSettings() async {
        let sut = makeSUT()
        sut.center.increaseTemperature()
        sut.center.selectedService = .spotify
        sut.center.syncPlaylist()
        sut.reset()
        XCTAssertEqual(sut.center.temperature, VoyaCenterViewModel.defaultTemperature)
        XCTAssertEqual(sut.center.selectedService, .appleMusic)
        XCTAssertNil(sut.center.syncedService)
    }

    private var reference: Date {
        Date(timeIntervalSince1970: 1_800_000_000)
    }

    func testLiveActivityStartsWhenTheCarIsOnTheWay() async throws {
        let recorder = RecordingLiveActivity()
        let sut = makeSUT(ticks: ManualTickSource(), liveActivity: recorder)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        XCTAssertTrue(recorder.updates.isEmpty)
        await sut.requestCar()
        let quote = try XCTUnwrap(sut.quote)
        let update = try XCTUnwrap(recorder.lastUpdate)
        XCTAssertEqual(update.state.phase, .approaching)
        XCTAssertEqual(update.state.progress, 0)
        XCTAssertEqual(update.state.percent, 0)
        XCTAssertEqual(update.state.destinationTitle, destinationPlace.title)
        XCTAssertEqual(update.state.destinationAddress, destinationPlace.address)
        XCTAssertEqual(update.attributes.categoryTitle, "Voya Comfort")
        XCTAssertEqual(update.attributes.topCarImageName, "TopCarComfort")
        XCTAssertFalse(update.state.statusText.isEmpty)
        XCTAssertFalse(update.attributes.arrivalLabel.isEmpty)
        XCTAssertEqual(update.state.estimatedArrival, reference.addingTimeInterval(sut.etaSeconds + quote.route.durationSeconds))
        sut.cancel()
    }

    func testLiveActivityShowsApproachProgressWhileTheCarIsOnTheWay() async throws {
        let recorder = RecordingLiveActivity()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, liveActivity: recorder)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        ticks.fire(1)
        await waitUntil { (recorder.lastUpdate?.state.progress ?? 0) > 0 }
        let update = try XCTUnwrap(recorder.lastUpdate)
        XCTAssertEqual(update.state.phase, .approaching)
        XCTAssertGreaterThan(update.state.progress, 0)
        XCTAssertLessThan(update.state.progress, 1)
        XCTAssertEqual(update.attributes.topCarImageName, "TopCarComfort")
        sut.cancel()
    }

    func testLiveActivityFollowsTheCarThroughArrivalAndTheTrip() async throws {
        let recorder = RecordingLiveActivity()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, liveActivity: recorder)
        await arriveManually(sut, ticks)
        XCTAssertEqual(recorder.lastUpdate?.state.phase, .arrived)
        sut.startTrip()
        XCTAssertEqual(recorder.lastUpdate?.state.phase, .inTrip)
        XCTAssertEqual(recorder.lastUpdate?.state.progress ?? 1, 0, accuracy: 0.0001)
        ticks.fire(40)
        await waitUntil { sut.elapsedSeconds >= 80 }
        let update = try XCTUnwrap(recorder.lastUpdate)
        XCTAssertEqual(update.state.phase, .inTrip)
        XCTAssertGreaterThan(update.state.progress, 0)
        XCTAssertLessThan(update.state.progress, 1)
        XCTAssertEqual(update.state.progress, sut.tripProgress, accuracy: 0.011)
        sut.reset()
    }

    func testTripProgressGrowsMonotonicallyAndEndsAtOneHundredPercent() async throws {
        let recorder = RecordingLiveActivity()
        let sut = makeSUT(liveActivity: recorder)
        await complete(sut)
        let tripStates = recorder.updates.compactMap { $0?.state }.filter { $0.phase == .inTrip || $0.phase == .completed }
        XCTAssertFalse(tripStates.isEmpty)
        let percents = tripStates.map(\.percent)
        XCTAssertEqual(percents, percents.sorted())
        XCTAssertEqual(percents.first, 0)
        XCTAssertEqual(tripStates.last?.phase, .completed)
        XCTAssertEqual(tripStates.last?.percent, 100)
        XCTAssertEqual(tripStates.last?.progress, 1)
        XCTAssertLessThanOrEqual(recorder.updates.count, 260)
    }

    func testLiveActivityIsNotUpdatedWhenNothingVisibleChanged() async {
        let recorder = RecordingLiveActivity()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, liveActivity: recorder)
        await arriveManually(sut, ticks)
        sut.startTrip()
        let before = recorder.updates.count
        sut.startTrip()
        XCTAssertEqual(recorder.updates.count, before)
        sut.reset()
    }

    func testLiveActivityShowsTheEmergencyPauseAndResumes() async throws {
        let recorder = RecordingLiveActivity()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, liveActivity: recorder)
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(30)
        await waitUntil { sut.elapsedSeconds >= 60 }
        let progress = sut.tripProgress
        sut.emergencyStop()
        let paused = try XCTUnwrap(recorder.lastUpdate)
        XCTAssertEqual(paused.state.phase, .paused)
        XCTAssertEqual(paused.state.progress, progress, accuracy: 0.011)
        sut.resumeTrip()
        XCTAssertEqual(recorder.lastUpdate?.state.phase, .inTrip)
        sut.reset()
    }

    func testLiveActivityEstimatedArrivalUsesTheTimeToDestination() async throws {
        let recorder = RecordingLiveActivity()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, liveActivity: recorder)
        await arriveManually(sut, ticks)
        sut.startTrip()
        let update = try XCTUnwrap(recorder.lastUpdate)
        XCTAssertEqual(update.state.estimatedArrival, reference.addingTimeInterval(sut.timeToDestinationSeconds))
        sut.reset()
    }

    func testLiveActivityEndsWhenTheRideIsCancelled() async {
        let recorder = RecordingLiveActivity()
        let sut = makeSUT(ticks: ManualTickSource(), liveActivity: recorder)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        XCTAssertNotNil(recorder.lastUpdate)
        sut.cancel()
        XCTAssertNil(recorder.updates.last ?? nil)
        XCTAssertEqual(recorder.endedCount, 1)
    }

    func testLiveActivityEndsAfterTheFeedbackIsGiven() async {
        let recorder = RecordingLiveActivity()
        let sut = makeSUT(liveActivity: recorder)
        await complete(sut)
        XCTAssertEqual(recorder.lastUpdate?.state.phase, .completed)
        XCTAssertNotNil(recorder.updates.last ?? nil)
        sut.submitFeedback(liked: true)
        sut.reset()
        XCTAssertNil(recorder.updates.last ?? nil)
    }

    func testLiveActivityFollowsTheNewDestinationWhenTheRouteChanges() async throws {
        let recorder = RecordingLiveActivity()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, liveActivity: recorder)
        await arriveManually(sut, ticks)
        sut.startTrip()
        await sut.changeDestination(otherPlace)
        let update = try XCTUnwrap(recorder.lastUpdate)
        XCTAssertEqual(update.state.destinationTitle, otherPlace.title)
        XCTAssertEqual(update.state.destinationAddress, otherPlace.address)
        sut.reset()
    }

    func testLiveActivityNamesTheChosenCategory() async throws {
        let recorder = RecordingLiveActivity()
        let sut = makeSUT(ticks: ManualTickSource(), liveActivity: recorder)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.selectCategory(.aurora)
        await sut.requestCar()
        XCTAssertEqual(recorder.lastUpdate?.attributes.categoryTitle, "Voya Aurora")
        sut.cancel()
    }

    func testLiveActivityIsNotCreatedBeforeTheCarIsRequested() async {
        let recorder = RecordingLiveActivity()
        let sut = makeSUT(liveActivity: recorder)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.cancel()
        XCTAssertTrue(recorder.updates.isEmpty)
    }

    func testSkippingFeedbackFinishesWithoutAnAnswer() async throws {
        let repository = InMemoryTripRepository()
        let sut = makeSUT(repository: repository)
        var finished: TripSummary?
        sut.onFeedbackFinished = { finished = $0 }
        await complete(sut)
        sut.skipFeedback()
        XCTAssertFalse(sut.awaitingFeedback)
        XCTAssertNil(sut.completedSummary)
        XCTAssertNil(try XCTUnwrap(finished).liked)
        XCTAssertNil(repository.saved.first?.liked)
    }

    func testFeedbackCannotBeSkippedAfterItWasAnswered() async {
        let sut = makeSUT()
        var finished = 0
        sut.onFeedbackFinished = { _ in finished += 1 }
        await complete(sut)
        sut.submitFeedback(liked: true)
        sut.skipFeedback()
        XCTAssertEqual(finished, 1)
    }

    func testSkippingFeedbackIsIgnoredBeforeTheTripEnds() {
        let sut = makeSUT()
        var finished = 0
        sut.onFeedbackFinished = { _ in finished += 1 }
        sut.skipFeedback()
        XCTAssertEqual(finished, 0)
    }

    func testChaseCameraStartsWithTheTripAndFollowsTheCar() async throws {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        XCTAssertFalse(sut.isChaseCameraEnabled)
        XCTAssertNil(sut.mapState.chase)
        sut.startTrip()
        XCTAssertTrue(sut.isChaseCameraEnabled)
        let chase = try XCTUnwrap(sut.mapState.chase)
        XCTAssertEqual(chase.coordinate, sut.vehicle?.coordinate)
        XCTAssertEqual(chase.heading, sut.vehicle?.bearing ?? -1, accuracy: 0.001)
        let before = chase.coordinate
        ticks.fire(10)
        await waitUntil { sut.elapsedSeconds >= 20 }
        let after = try XCTUnwrap(sut.mapState.chase)
        XCTAssertNotEqual(after.coordinate, before)
        sut.reset()
    }

    func testSmoothedBearingEasesTowardTarget() {
        XCTAssertEqual(RideViewModel.smoothedBearing(current: 0, target: 90), 36, accuracy: 0.001)
        XCTAssertEqual(RideViewModel.smoothedBearing(current: 0, target: 0), 0, accuracy: 0.001)
        XCTAssertEqual(RideViewModel.smoothedBearing(current: 90, target: 90), 90, accuracy: 0.001)
    }

    func testSmoothedBearingTakesTheShortestWayAround() {
        XCTAssertEqual(RideViewModel.smoothedBearing(current: 350, target: 10), 358, accuracy: 0.001)
        XCTAssertEqual(RideViewModel.smoothedBearing(current: 10, target: 350), 2, accuracy: 0.001)
        XCTAssertEqual(RideViewModel.smoothedBearing(current: 180, target: -170), 184, accuracy: 0.001)
    }

    func testChaseCameraStaysDuringEmergencyStopAndEndsWithTheRide() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        sut.emergencyStop()
        XCTAssertNotNil(sut.mapState.chase)
        sut.reset()
        XCTAssertFalse(sut.isChaseCameraEnabled)
        XCTAssertNil(sut.mapState.chase)
    }

    func testHapticsMarkTheMainMomentsOfTheRide() async {
        let haptics = RecordingHaptics()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, haptics: haptics)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        XCTAssertTrue(haptics.events.isEmpty)
        await sut.requestCar()
        XCTAssertEqual(haptics.events, [.medium])
        ticks.fire(60)
        await waitUntil { sut.status == .vehicleArrived }
        XCTAssertEqual(haptics.events, [.medium, .success])
        sut.startTrip()
        XCTAssertEqual(haptics.events.last, .heavy)
        sut.emergencyStop()
        XCTAssertEqual(haptics.events.last, .warning)
        sut.resumeTrip()
        XCTAssertEqual(haptics.events.last, .medium)
        sut.reset()
    }

    func testHapticsConfirmCategoryPaymentAndCamera() async {
        let haptics = RecordingHaptics()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, haptics: haptics)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        sut.selectCategory(.aurora)
        sut.selectPaymentMethod(PaymentCatalog.visa)
        XCTAssertEqual(haptics.events, [.selection, .selection])
        sut.cancel()
    }

    func testHapticsSignalCompletionAndProblems() async {
        let haptics = RecordingHaptics()
        let sut = makeSUT(haptics: haptics)
        await complete(sut)
        XCTAssertEqual(haptics.events.last, .success)
        let problems = RecordingHaptics()
        let ticks = ManualTickSource()
        let other = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), haptics: problems)
        await arriveManually(other, ticks)
        other.reportProblem(.cabinClimate)
        XCTAssertTrue(problems.events.contains(.warning))
        other.cancel()
    }

    func testHapticsSignalCancellation() async {
        let haptics = RecordingHaptics()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, haptics: haptics)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        await sut.requestCar()
        sut.cancel()
        XCTAssertEqual(haptics.events.last, .light)
    }

    func testPointsSurviveDeletingTheTripHistory() async throws {
        let store = InMemoryPointsStore(balance: 10)
        let repository = InMemoryTripRepository()
        let sut = makeSUT(repository: repository, points: store)
        var completed: TripSummary?
        sut.onTripCompleted = { completed = $0 }
        await complete(sut)
        let earned = try XCTUnwrap(completed).pointsEarned
        XCTAssertGreaterThan(earned, 0)
        XCTAssertEqual(store.balance, 10 + earned)
        for trip in try repository.fetchAll() {
            try repository.delete(id: trip.id)
        }
        XCTAssertTrue(try repository.fetchAll().isEmpty)
        XCTAssertEqual(store.balance, 10 + earned)
        XCTAssertEqual(sut.pointsBalance, 10 + earned)
        try repository.deleteAll()
        XCTAssertEqual(store.balance, 10 + earned)
    }

    func testArrivalAlertFiresOnceWhenTripNearsDestination() async {
        let notifier = RecordingArrivalNotifier()
        let haptics = RecordingHaptics()
        let sut = makeSUT(haptics: haptics, arrivalNotifier: notifier)
        await complete(sut)
        XCTAssertEqual(sut.status, .completed)
        XCTAssertEqual(notifier.authorizationRequests, 1)
        XCTAssertEqual(notifier.bodies.count, 1)
        XCTAssertFalse(notifier.bodies.first?.isEmpty ?? true)
        XCTAssertEqual(haptics.events.filter { $0 == .success }.count, 3)
    }

    func testArrivalAlertFiresAtStartWhenDestinationIsWithinThreshold() async {
        let notifier = RecordingArrivalNotifier()
        let sut = makeSUT(arrivalNotifier: notifier)
        let nearby = Place(
            id: "nearby",
            title: "Destino Perto",
            address: "Rua Perto, 1",
            coordinate: testUser.offset(distanceMeters: 150, bearingDegrees: 90)
        )
        await sut.loadLocation()
        await sut.selectDestination(nearby)
        await sut.requestCar()
        await sut.motionTask?.value
        XCTAssertEqual(sut.status, .vehicleArrived)
        XCTAssertTrue(notifier.bodies.isEmpty)
        sut.startTrip()
        XCTAssertEqual(notifier.bodies.count, 1)
        await sut.motionTask?.value
        XCTAssertEqual(sut.status, .completed)
        XCTAssertEqual(notifier.bodies.count, 1)
    }

    func testArrivalAlertDoesNotFireBeforeTripStarts() async {
        let notifier = RecordingArrivalNotifier()
        let sut = makeSUT(arrivalNotifier: notifier)
        await arrive(sut)
        XCTAssertEqual(sut.status, .vehicleArrived)
        XCTAssertEqual(notifier.authorizationRequests, 0)
        XCTAssertTrue(notifier.bodies.isEmpty)
        sut.cancel()
    }

    func testRegressionFullJourneyFromRequestToReceipt() async {
        let repository = InMemoryTripRepository()
        let liveActivity = RecordingLiveActivity()
        let notifier = RecordingArrivalNotifier()
        let sut = makeSUT(repository: repository, liveActivity: liveActivity, arrivalNotifier: notifier)
        await sut.loadLocation()
        await sut.selectDestination(destinationPlace)
        XCTAssertEqual(sut.status, .quoted)
        await sut.requestCar()
        await sut.motionTask?.value
        XCTAssertEqual(sut.status, .vehicleArrived)
        sut.startTrip()
        await sut.motionTask?.value
        XCTAssertEqual(sut.status, .completed)
        XCTAssertTrue(sut.awaitingFeedback)
        XCTAssertEqual(repository.saved.count, 1)
        XCTAssertEqual(repository.saved.first?.status, .completed)
        XCTAssertGreaterThan(repository.saved.first?.price ?? 0, 0)
        XCTAssertEqual(notifier.bodies.count, 1)
        XCTAssertEqual(notifier.authorizationRequests, 1)
        let phases = liveActivity.updates.compactMap { $0?.state.phase }
        XCTAssertTrue(phases.contains(.approaching))
        XCTAssertTrue(phases.contains(.arrived))
        XCTAssertTrue(phases.contains(.inTrip))
        XCTAssertEqual(phases.last, .completed)
        let percents = liveActivity.updates.compactMap { $0 }.filter { $0.state.phase == .inTrip }.map { $0.state.percent }
        XCTAssertEqual(percents, percents.sorted())
    }

    func testRegressionEmergencyJourneyEndsWithRescueAndNoReturn() async {
        let repository = InMemoryTripRepository()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, repository: repository, dispatcher: fleet(["VY-1111", "VY-2222"]))
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(5)
        await waitUntil { sut.elapsedSeconds == 10 }
        sut.emergencyStop()
        XCTAssertEqual(sut.status, .emergencyStopped)
        await waitUntil { sut.emergencyStage == .assistance }
        sut.selectEmergencyNature(.vehicleDanger)
        await waitUntil { sut.rescueVehicle != nil }
        ticks.fire(300)
        await waitUntil { sut.status == .completed }
        XCTAssertEqual(repository.saved.first?.status, .emergencyStopped)
    }

    func testRegressionCancelAfterArrivalRecordsMinimumFeeOnce() async {
        let repository = InMemoryTripRepository()
        let sut = makeSUT(repository: repository)
        await arrive(sut)
        XCTAssertTrue(sut.requiresCancellationFee)
        sut.cancelPayingFee()
        XCTAssertEqual(sut.status, .idle)
        XCTAssertEqual(repository.saved.count, 1)
        XCTAssertEqual(repository.saved.first?.status, .canceled)
        XCTAssertEqual(repository.saved.first?.price ?? 0, sut.cancellationFee, accuracy: 0.001)
        sut.cancelPayingFee()
        XCTAssertEqual(repository.saved.count, 1)
    }

    func testRegressionTripRouteStartsAtDisplayedVehicle() async {
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks)
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(10)
        await waitUntil { sut.elapsedSeconds == 20 }
        let route = sut.mapState.route
        XCTAssertGreaterThan(route.count, 1)
        XCTAssertEqual(route.first?.latitude ?? 0, sut.mapState.vehicle?.coordinate.latitude ?? -1, accuracy: 0.000001)
        XCTAssertEqual(route.first?.longitude ?? 0, sut.mapState.vehicle?.coordinate.longitude ?? -1, accuracy: 0.000001)
        sut.reset()
    }


    func testRegressionLiveActivityFollowsSupportCarDuringRescue() async throws {
        let recorder = RecordingLiveActivity()
        let ticks = ManualTickSource()
        let sut = makeSUT(ticks: ticks, dispatcher: fleet(["VY-1111", "VY-2222"]), liveActivity: recorder)
        await arriveManually(sut, ticks)
        sut.startTrip()
        ticks.fire(5)
        await waitUntil { sut.elapsedSeconds == 10 }
        sut.emergencyStop()
        XCTAssertEqual(recorder.lastUpdate?.state.phase, .paused)
        await waitUntil { sut.emergencyStage == .assistance }
        sut.selectEmergencyNature(.vehicleDanger)
        await waitUntil { sut.rescueVehicle != nil }
        XCTAssertEqual(recorder.lastUpdate?.state.phase, .rescue)
        XCTAssertEqual(recorder.lastUpdate?.state.percent, 0)
        ticks.fire(20)
        await waitUntil { (recorder.lastUpdate?.state.percent ?? 0) > 0 }
        let rescuePercents = recorder.updates.compactMap { $0?.state }.filter { $0.phase == .rescue }.map(\.percent)
        XCTAssertGreaterThan(rescuePercents.count, 1)
        XCTAssertEqual(rescuePercents, rescuePercents.sorted())
        XCTAssertGreaterThan(rescuePercents.last ?? 0, rescuePercents.first ?? 0)
        ticks.fire(400)
        await waitUntil { sut.status == .completed }
        XCTAssertEqual(recorder.lastUpdate?.state.phase, .completed)
    }
}

private struct HangingLocation: LocationProviding {
    nonisolated init() {}

    func currentCoordinate() async throws -> Coordinate {
        try await Task.sleep(for: .seconds(60))
        return testUser
    }
}

final class BackgroundRideTrackingTests: XCTestCase {
    func testActiveRidePhasesKeepTheAppRunningInBackground() {
        XCTAssertTrue(RideViewModel.keepsRunningInBackground(.vehicleApproaching))
        XCTAssertTrue(RideViewModel.keepsRunningInBackground(.vehicleArrived))
        XCTAssertTrue(RideViewModel.keepsRunningInBackground(.inTrip))
        XCTAssertTrue(RideViewModel.keepsRunningInBackground(.emergencyStopped))
    }

    func testInactivePhasesStopBackgroundTracking() {
        XCTAssertFalse(RideViewModel.keepsRunningInBackground(.idle))
        XCTAssertFalse(RideViewModel.keepsRunningInBackground(.quoted))
        XCTAssertFalse(RideViewModel.keepsRunningInBackground(.requesting))
        XCTAssertFalse(RideViewModel.keepsRunningInBackground(.completed))
    }

    func testCatchUpStepsReplaysTicksMissedWhileSuspended() {
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: 0.25, tickInterval: 0.25), 1)
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: 10, tickInterval: 0.25), 40)
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: 0, tickInterval: 0.25), 1)
    }

    func testCatchUpStepsIsCapped() {
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: 3600, tickInterval: 0.25), 480)
    }
}

private final class HangingDirections: DirectionsServicing {
    private(set) var requests: [(Coordinate, Coordinate)] = []
    private var continuations: [(Coordinate, Coordinate, CheckedContinuation<RoutePath, Error>)] = []

    func route(from origin: Coordinate, to destination: Coordinate) async throws -> RoutePath {
        return try await withCheckedThrowingContinuation { continuation in
            continuations.append((origin, destination, continuation))
            requests.append((origin, destination))
        }
    }

    func releaseAll() {
        let pending = continuations
        continuations = []
        for (origin, destination, continuation) in pending {
            continuation.resume(returning: StraightLineDirectionsService.makeRoute(from: origin, to: destination))
        }
    }
}

final class ArrivalAlertPolicyTests: XCTestCase {
    func testFiresAtAndBelowThreshold() {
        XCTAssertFalse(ArrivalAlertPolicy.shouldFire(remainingMeters: 301, alreadyFired: false))
        XCTAssertTrue(ArrivalAlertPolicy.shouldFire(remainingMeters: 300, alreadyFired: false))
        XCTAssertTrue(ArrivalAlertPolicy.shouldFire(remainingMeters: 299, alreadyFired: false))
        XCTAssertTrue(ArrivalAlertPolicy.shouldFire(remainingMeters: 0, alreadyFired: false))
    }

    func testNeverFiresTwiceInTheSameTrip() {
        XCTAssertFalse(ArrivalAlertPolicy.shouldFire(remainingMeters: 300, alreadyFired: true))
        XCTAssertFalse(ArrivalAlertPolicy.shouldFire(remainingMeters: 50, alreadyFired: true))
        XCTAssertFalse(ArrivalAlertPolicy.shouldFire(remainingMeters: 0, alreadyFired: true))
    }

    func testRearmedAlertFiresAgainOnTheNextTrip() {
        var alreadyFired = false
        XCTAssertTrue(ArrivalAlertPolicy.shouldFire(remainingMeters: 180, alreadyFired: alreadyFired))
        alreadyFired = true
        XCTAssertFalse(ArrivalAlertPolicy.shouldFire(remainingMeters: 120, alreadyFired: alreadyFired))
        alreadyFired = false
        XCTAssertTrue(ArrivalAlertPolicy.shouldFire(remainingMeters: 180, alreadyFired: alreadyFired))
    }

    func testDayPeriodBoundaries() {
        XCTAssertEqual(DayPeriod.period(hour: 4), .night)
        XCTAssertEqual(DayPeriod.period(hour: 5), .morning)
        XCTAssertEqual(DayPeriod.period(hour: 11), .morning)
        XCTAssertEqual(DayPeriod.period(hour: 12), .afternoon)
        XCTAssertEqual(DayPeriod.period(hour: 17), .afternoon)
        XCTAssertEqual(DayPeriod.period(hour: 18), .night)
        XCTAssertEqual(DayPeriod.period(hour: 23), .night)
        XCTAssertEqual(DayPeriod.period(hour: 0), .night)
    }

    func testDayPeriodFromDateUsesLocalHour() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Sao_Paulo"))
        func date(hour: Int, minute: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: hour, minute: minute)))
        }
        XCTAssertEqual(DayPeriod.period(for: try date(hour: 4, minute: 59), calendar: calendar), .night)
        XCTAssertEqual(DayPeriod.period(for: try date(hour: 5, minute: 0), calendar: calendar), .morning)
        XCTAssertEqual(DayPeriod.period(for: try date(hour: 11, minute: 59), calendar: calendar), .morning)
        XCTAssertEqual(DayPeriod.period(for: try date(hour: 12, minute: 0), calendar: calendar), .afternoon)
        XCTAssertEqual(DayPeriod.period(for: try date(hour: 17, minute: 59), calendar: calendar), .afternoon)
        XCTAssertEqual(DayPeriod.period(for: try date(hour: 18, minute: 0), calendar: calendar), .night)
    }

    func testEachDayPeriodHasItsOwnMessageKey() {
        XCTAssertEqual(DayPeriod.morning.messageKey, .arrivalAlertMorning)
        XCTAssertEqual(DayPeriod.afternoon.messageKey, .arrivalAlertAfternoon)
        XCTAssertEqual(DayPeriod.night.messageKey, .arrivalAlertNight)
    }
}
