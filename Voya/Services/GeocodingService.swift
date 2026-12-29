import CoreLocation
import Foundation

protocol GeocodingServicing {
    func address(for coordinate: Coordinate, languageCode: String) async throws -> String
}

struct AppleGeocodingService: GeocodingServicing {
    func address(for coordinate: Coordinate, languageCode: String) async throws -> String {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let placemarks: [CLPlacemark]
        do {
            placemarks = try await AsyncTimeout.run(nanoseconds: 10_000_000_000) {
                try await CLGeocoder().reverseGeocodeLocation(
                    location,
                    preferredLocale: Locale(identifier: languageCode)
                )
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as VoyaError {
            throw error
        } catch {
            throw VoyaError.network
        }
        guard let placemark = placemarks.first(where: {
            BrazilSearchScope.accepts(countryCode: $0.isoCountryCode, coordinate: coordinate)
        }) else {
            throw VoyaError.noResults
        }
        let address = AddressFormatter.string(for: placemark)
        guard !address.isEmpty else {
            throw VoyaError.noResults
        }
        return address
    }
}
