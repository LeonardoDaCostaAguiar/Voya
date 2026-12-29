import Foundation

struct FixedLocationService: LocationProviding {
    let coordinate: Coordinate

    nonisolated init(coordinate: Coordinate) {
        self.coordinate = coordinate
    }

    static let paulista = FixedLocationService(
        coordinate: Coordinate(latitude: -23.5614, longitude: -46.6559)
    )

    func currentCoordinate() async throws -> Coordinate {
        coordinate
    }
}

struct StraightLineDirectionsService: DirectionsServicing {
    static let steps = 24
    static let speedMetersPerSecond = 10.0

    func route(from origin: Coordinate, to destination: Coordinate) async throws -> RoutePath {
        Self.makeRoute(from: origin, to: destination)
    }

    static func makeRoute(from origin: Coordinate, to destination: Coordinate) -> RoutePath {
        let points = (0...steps).map { index -> Coordinate in
            let fraction = Double(index) / Double(steps)
            return Coordinate(
                latitude: origin.latitude + (destination.latitude - origin.latitude) * fraction,
                longitude: origin.longitude + (destination.longitude - origin.longitude) * fraction
            )
        }
        let distance = origin.distance(to: destination)
        return RoutePath(
            points: points,
            distanceMeters: distance,
            durationSeconds: distance / speedMetersPerSecond
        )
    }
}

struct StubPlacesService: PlacesServicing {
    nonisolated init() {}

    nonisolated static let places: [Place] = [
        Place(
            id: "stub-ibirapuera",
            title: "Parque Ibirapuera",
            address: "Av. Pedro Álvares Cabral, São Paulo",
            coordinate: Coordinate(latitude: -23.5874, longitude: -46.6576)
        ),
        Place(
            id: "stub-congonhas",
            title: "Aeroporto de Congonhas",
            address: "Av. Washington Luís, São Paulo",
            coordinate: Coordinate(latitude: -23.6261, longitude: -46.6564)
        ),
        Place(
            id: "stub-mercadao",
            title: "Mercado Municipal de São Paulo",
            address: "R. da Cantareira, São Paulo",
            coordinate: Coordinate(latitude: -23.5413, longitude: -46.6294)
        )
    ]

    func suggestions(for query: String, near: Coordinate?, languageCode: String) async throws -> [PlaceSuggestion] {
        Self.places.map {
            PlaceSuggestion(id: $0.id, primaryText: $0.title, secondaryText: $0.address)
        }
    }

    func place(for suggestion: PlaceSuggestion, languageCode: String) async throws -> Place {
        guard let place = Self.places.first(where: { $0.id == suggestion.id }) else {
            throw VoyaError.noResults
        }
        return place
    }
}

struct StubGeocodingService: GeocodingServicing {
    func address(for coordinate: Coordinate, languageCode: String) async throws -> String {
        "Avenida Paulista, 1000, São Paulo"
    }
}

final class StubVehicleDispatcher: VehicleDispatching {
    static let distanceMeters = 300.0

    private var nextCode = 4242

    func dispatchVehicle(near coordinate: Coordinate) -> Vehicle {
        defer { nextCode += 1 }
        return Vehicle(
            code: "VY-\(nextCode)",
            model: "Voya Aurora",
            coordinate: coordinate.offset(distanceMeters: Self.distanceMeters, bearingDegrees: 0),
            bearing: 180
        )
    }
}

struct StubDiscountProvider: DiscountProviding {
    let percent: Int

    func nextPercent() -> Int {
        min(max(percent, 0), 100)
    }
}
