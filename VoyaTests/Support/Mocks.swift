import Foundation
@testable import Voya

struct MockLocation: LocationProviding {
    var result: Result<Coordinate, Error>

    nonisolated init(result: Result<Coordinate, Error>) {
        self.result = result
    }

    func currentCoordinate() async throws -> Coordinate {
        try result.get()
    }
}

final class MovingLocation: LocationProviding {
    var coordinate: Coordinate
    private(set) var requests = 0

    init(_ coordinate: Coordinate) {
        self.coordinate = coordinate
    }

    func currentCoordinate() async throws -> Coordinate {
        requests += 1
        return coordinate
    }
}

final class RecordingLocation: LocationProviding {
    var coordinate: Coordinate
    private(set) var alwaysRequests = 0
    private(set) var backgroundTrackingStates: [Bool] = []

    init(_ coordinate: Coordinate) {
        self.coordinate = coordinate
    }

    func currentCoordinate() async throws -> Coordinate {
        coordinate
    }

    func setBackgroundRideTracking(_ enabled: Bool) {
        backgroundTrackingStates.append(enabled)
    }

    func requestAlwaysAuthorizationIfNeeded() {
        alwaysRequests += 1
    }
}

struct MockGeocoder: GeocodingServicing {
    var result: Result<String, Error> = .success("Rua Origem, 10")

    func address(for coordinate: Coordinate, languageCode: String) async throws -> String {
        try result.get()
    }
}

final class MockDirections: DirectionsServicing {
    var handler: (Coordinate, Coordinate) throws -> RoutePath = { origin, destination in
        StraightLineDirectionsService.makeRoute(from: origin, to: destination)
    }
    private(set) var requests: [(Coordinate, Coordinate)] = []

    func route(from origin: Coordinate, to destination: Coordinate) async throws -> RoutePath {
        requests.append((origin, destination))
        return try handler(origin, destination)
    }
}

struct FixedDispatcher: VehicleDispatching {
    let vehicle: Vehicle

    func dispatchVehicle(near coordinate: Coordinate) -> Vehicle {
        vehicle
    }
}

final class SequenceDispatcher: VehicleDispatching {
    private let vehicles: [Vehicle]
    private(set) var calls = 0

    init(_ vehicles: [Vehicle]) {
        self.vehicles = vehicles
    }

    func dispatchVehicle(near coordinate: Coordinate) -> Vehicle {
        let index = min(calls, vehicles.count - 1)
        calls += 1
        return vehicles[index]
    }
}

struct FixedDiscount: DiscountProviding {
    var percent: Int

    func nextPercent() -> Int {
        percent
    }
}

final class SequenceDiscount: DiscountProviding {
    private var values: [Int]
    private(set) var calls = 0

    init(_ values: [Int]) {
        self.values = values
    }

    func nextPercent() -> Int {
        calls += 1
        return values.isEmpty ? 0 : values.removeFirst()
    }
}

final class RecordingHaptics: HapticFeedbackProviding {
    private(set) var events: [HapticKind] = []

    func play(_ kind: HapticKind) {
        events.append(kind)
    }
}

final class RecordingArrivalNotifier: ArrivalNotifying {
    private(set) var authorizationRequests = 0
    private(set) var titles: [String] = []
    private(set) var bodies: [String] = []

    func requestAuthorizationIfNeeded() {
        authorizationRequests += 1
    }

    func notifyArrival(title: String, body: String) {
        titles.append(title)
        bodies.append(body)
    }
}

@MainActor
final class RecordingLiveActivity: TripLiveActivityManaging {
    private(set) var updates: [TripActivityUpdate?] = []

    var lastUpdate: TripActivityUpdate? {
        updates.compactMap { $0 }.last
    }

    var endedCount: Int {
        updates.filter { $0 == nil }.count
    }

    func present(_ update: TripActivityUpdate?) {
        updates.append(update)
    }
}

struct ImmediateTickSource: TickSource {
    var count = 20_000

    func ticks(every seconds: Double) -> AsyncStream<Void> {
        let total = count
        return AsyncStream { continuation in
            for _ in 0..<total {
                continuation.yield()
            }
            continuation.finish()
        }
    }
}

final class ManualTickSource: TickSource {
    private var continuation: AsyncStream<Void>.Continuation?

    func ticks(every seconds: Double) -> AsyncStream<Void> {
        AsyncStream { continuation in
            self.continuation = continuation
        }
    }

    func fire(_ times: Int = 1) {
        for _ in 0..<times {
            continuation?.yield()
        }
    }
}

@MainActor
final class InMemoryTripRepository: TripRepository {
    private(set) var saved: [TripSummary] = []

    func save(_ summary: TripSummary) throws {
        saved.append(summary)
    }

    func fetchAll() throws -> [TripSummary] {
        saved.sorted { $0.endedAt > $1.endedAt }
    }

    func delete(id: UUID) throws {
        saved.removeAll { $0.id == id }
    }

    func deleteAll() throws {
        saved.removeAll()
    }

    func updateFeedback(id: UUID, liked: Bool) throws {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        saved[index].liked = liked
    }
}

@MainActor
final class FailingTripRepository: TripRepository {
    func save(_ summary: TripSummary) throws { throw VoyaError.saveFailed }
    func fetchAll() throws -> [TripSummary] { throw VoyaError.unknown }
    func delete(id: UUID) throws { throw VoyaError.unknown }
    func deleteAll() throws { throw VoyaError.unknown }
    func updateFeedback(id: UUID, liked: Bool) throws { throw VoyaError.unknown }
}

final class MockPlaces: PlacesServicing {
    var suggestionsResult: Result<[PlaceSuggestion], Error> = .success([])
    var suggestionsByQuery: [String: Result<[PlaceSuggestion], Error>] = [:]
    var placeResult: Result<Place, Error> = .failure(VoyaError.noResults)
    private(set) var suggestionCalls = 0
    private(set) var queries: [String] = []
    private(set) var lastQuery: String?
    private(set) var lastLanguage: String?
    private(set) var lastNearby: Coordinate?

    func suggestions(for query: String, near: Coordinate?, languageCode: String) async throws -> [PlaceSuggestion] {
        suggestionCalls += 1
        queries.append(query)
        lastQuery = query
        lastLanguage = languageCode
        lastNearby = near
        return try (suggestionsByQuery[query] ?? suggestionsResult).get()
    }

    func place(for suggestion: PlaceSuggestion, languageCode: String) async throws -> Place {
        try placeResult.get()
    }
}

func makeSummary(
    id: UUID = UUID(),
    price: Double = 25,
    endedAt: Date = Date(timeIntervalSince1970: 1_800_000_000),
    status: TripStatus = .completed
) -> TripSummary {
    TripSummary(
        id: id,
        originAddress: "Rua Origem, 10",
        destinationName: "Destino",
        destinationAddress: "Rua Destino, 20",
        origin: Coordinate(latitude: -23.56, longitude: -46.65),
        destination: Coordinate(latitude: -23.58, longitude: -46.66),
        distanceMeters: 4200,
        durationSeconds: 900,
        price: price,
        startedAt: endedAt.addingTimeInterval(-900),
        endedAt: endedAt,
        status: status,
        vehicleCode: "VY-1234",
        reportedProblem: true,
        routeChanged: false
    )
}
