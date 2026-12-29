import Foundation
import MapKit

protocol DirectionsServicing {
    func route(from origin: Coordinate, to destination: Coordinate) async throws -> RoutePath
}

struct MapKitDirectionsService: DirectionsServicing {
    func route(from origin: Coordinate, to destination: Coordinate) async throws -> RoutePath {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.clCoordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination.clCoordinate))
        request.transportType = .automobile
        request.requestsAlternateRoutes = false
        do {
            let response = try await AsyncTimeout.run(nanoseconds: 15_000_000_000) {
                try await MKDirections(request: request).calculate()
            }
            guard let route = response.routes.first else {
                throw VoyaError.noRoute
            }
            let points = route.polyline.coordinates.map { Coordinate($0) }
            guard points.count > 1, route.distance.isFinite, route.distance > 0,
                  route.expectedTravelTime.isFinite, route.expectedTravelTime >= 0 else {
                throw VoyaError.noRoute
            }
            return RoutePath(
                points: points,
                distanceMeters: route.distance,
                durationSeconds: route.expectedTravelTime
            )
        } catch let error as MKError {
            throw VoyaError.from(mapError: error)
        } catch let error as URLError {
            if error.code == .cancelled {
                throw CancellationError()
            }
            throw VoyaError.network
        }
    }
}
