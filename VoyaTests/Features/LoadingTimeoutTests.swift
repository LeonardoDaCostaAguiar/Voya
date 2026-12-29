import XCTest
@testable import Voya

private let testUser = Coordinate(latitude: -23.5614, longitude: -46.6559)

@MainActor
final class LoadingTimeoutTests: XCTestCase {
    private let calculator = FareCalculator(policy: .standard)
    private let simulation = SimulationConfig(speedMetersPerSecond: 50, timeScale: 2, tickInterval: 1)
    private let vehicle = Vehicle(
        code: "VY-4242",
        model: "Voya Aurora",
        coordinate: testUser.offset(distanceMeters: 1000, bearingDegrees: 0),
        bearing: 180
    )

    private func makeSUT(
        locationProvider: LocationProviding,
        identificationTimeout: Duration = .milliseconds(50)
    ) -> RideViewModel {
        RideViewModel(
            location: locationProvider,
            geocoder: MockGeocoder(),
            places: MockPlaces(),
            directions: MockDirections(),
            dispatcher: FixedDispatcher(vehicle: vehicle),
            fareCalculator: calculator,
            discounts: FixedDiscount(percent: 0),
            ticks: ImmediateTickSource(),
            trips: InMemoryTripRepository(),
            points: InMemoryPointsStore(),
            settings: AppSettings.ephemeral(),
            liveActivity: NoopTripLiveActivity(),
            haptics: NoopHaptics(),
            simulation: simulation,
            emergencyDelay: .zero,
            identificationTimeout: identificationTimeout,
            languageCode: "pt-BR",
            debounceNanoseconds: 0,
            now: { Date(timeIntervalSince1970: 1_800_000_000) }
        )
    }

    private func waitUntil(timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertTrue(condition(), "Timed out waiting for condition after \(timeout) seconds", file: file, line: line)
    }

    func testTimeoutExposesIdentificationError() async {
        let sut = makeSUT(locationProvider: HangingLocation())
        XCTAssertNil(sut.identificationError)
        let loading = Task { await sut.loadLocation() }
        await waitUntil { sut.identificationError != nil }
        XCTAssertEqual(sut.identificationError, .errorLocationUnavailable)
        XCTAssertNil(sut.errorKey)
        loading.cancel()
        await loading.value
    }

    func testTimeoutKeepsLoadingVisible() async {
        let sut = makeSUT(locationProvider: HangingLocation())
        XCTAssertTrue(sut.isIdentifyingAddress)
        let loading = Task { await sut.loadLocation() }
        await waitUntil { sut.identificationError != nil }
        XCTAssertTrue(sut.isIdentifyingAddress)
        XCTAssertNil(sut.userLocation)
        loading.cancel()
        await loading.value
    }

    func testCancelAfterTimeoutDismissesLoading() async {
        let sut = makeSUT(locationProvider: HangingLocation())
        let loading = Task { await sut.loadLocation() }
        await waitUntil { sut.identificationError != nil }
        sut.cancelIdentification()
        XCTAssertNil(sut.identificationError)
        XCTAssertFalse(sut.isIdentifyingAddress)
        loading.cancel()
        await loading.value
    }

    func testCancelIdentificationIsIgnoredWhenNotIdentifying() async {
        let sut = makeSUT(locationProvider: MockLocation(result: .success(testUser)))
        await sut.loadLocation()
        XCTAssertFalse(sut.isIdentifyingAddress)
        sut.cancelIdentification()
        XCTAssertFalse(sut.isIdentifyingAddress)
        XCTAssertEqual(sut.userLocation, testUser)
    }

    func testRetryAfterTimeoutClearsErrorAndIdentifies() async {
        let location = HangingThenSucceedingLocation(coordinate: testUser)
        let sut = makeSUT(locationProvider: location)
        let loading = Task { await sut.loadLocation() }
        await waitUntil { sut.identificationError != nil }
        sut.retryIdentification()
        XCTAssertNil(sut.identificationError)
        XCTAssertTrue(sut.isIdentifyingAddress)
        await waitUntil { sut.userLocation != nil }
        XCTAssertEqual(sut.userLocation, testUser)
        XCTAssertFalse(sut.isIdentifyingAddress)
        XCTAssertNil(sut.identificationError)
        loading.cancel()
        await loading.value
    }

    func testRetryIsIgnoredWithoutError() async {
        let sut = makeSUT(locationProvider: MockLocation(result: .success(testUser)))
        await sut.loadLocation()
        XCTAssertFalse(sut.isIdentifyingAddress)
        sut.retryIdentification()
        XCTAssertFalse(sut.isIdentifyingAddress)
        XCTAssertEqual(sut.userLocation, testUser)
    }

    func testSuccessfulIdentificationHasNoError() async {
        let sut = makeSUT(locationProvider: MockLocation(result: .success(testUser)))
        await sut.loadLocation()
        XCTAssertNil(sut.identificationError)
        XCTAssertFalse(sut.isIdentifyingAddress)
        XCTAssertEqual(sut.userLocation, testUser)
    }
}

private struct HangingLocation: LocationProviding {
    nonisolated init() {}

    func currentCoordinate() async throws -> Coordinate {
        try await Task.sleep(for: .seconds(60))
        return testUser
    }
}

private final class HangingThenSucceedingLocation: LocationProviding {
    private let coordinate: Coordinate
    private var calls = 0

    init(coordinate: Coordinate) {
        self.coordinate = coordinate
    }

    func currentCoordinate() async throws -> Coordinate {
        calls += 1
        if calls == 1 {
            try await Task.sleep(for: .seconds(60))
        }
        return coordinate
    }
}
