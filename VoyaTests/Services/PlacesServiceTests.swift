import XCTest
import MapKit
@testable import Voya

@MainActor
final class PlacesServiceTests: XCTestCase {
    func testCacheKeyIgnoresSmallMoves() {
        let near = Coordinate(latitude: -23.5614, longitude: -46.6559)
        let moved = Coordinate(latitude: -23.5620, longitude: -46.6565)
        XCTAssertEqual(
            MapKitPlacesService.cacheKey(query: "Av Paulista", near: near),
            MapKitPlacesService.cacheKey(query: "Av Paulista", near: moved)
        )
    }

    func testCacheKeyChangesWhenRegionMoves() {
        let near = Coordinate(latitude: -23.5614, longitude: -46.6559)
        let far = Coordinate(latitude: -22.9068, longitude: -43.1729)
        XCTAssertNotEqual(
            MapKitPlacesService.cacheKey(query: "Av Paulista", near: near),
            MapKitPlacesService.cacheKey(query: "Av Paulista", near: far)
        )
    }

    func testCacheKeyChangesWithQuery() {
        let near = Coordinate(latitude: -23.5614, longitude: -46.6559)
        XCTAssertNotEqual(
            MapKitPlacesService.cacheKey(query: "Av Paulista", near: near),
            MapKitPlacesService.cacheKey(query: "Shopping", near: near)
        )
    }

    func testCacheKeyWithoutLocationIsJustTheQuery() {
        XCTAssertEqual(MapKitPlacesService.cacheKey(query: "Av Paulista", near: nil), "Av Paulista")
    }

    func testBrazilScopeAcceptsBrazilianCountryCode() {
        let campinas = Coordinate(latitude: -22.9056, longitude: -47.0608)
        XCTAssertTrue(BrazilSearchScope.accepts(countryCode: "BR", coordinate: campinas))
        XCTAssertTrue(BrazilSearchScope.accepts(countryCode: "br", coordinate: campinas))
    }

    func testBrazilScopeRejectsForeignCountryCode() {
        let lisbon = Coordinate(latitude: 38.7223, longitude: -9.1393)
        let campinas = Coordinate(latitude: -22.9056, longitude: -47.0608)
        XCTAssertFalse(BrazilSearchScope.accepts(countryCode: "PT", coordinate: lisbon))
        XCTAssertFalse(BrazilSearchScope.accepts(countryCode: "US", coordinate: campinas))
    }

    func testBrazilScopeWithoutCountryCodeFallsBackToBounds() {
        let manaus = Coordinate(latitude: -3.1190, longitude: -60.0217)
        let buenosAires = Coordinate(latitude: -34.6037, longitude: -58.3816)
        XCTAssertTrue(BrazilSearchScope.accepts(countryCode: nil, coordinate: manaus))
        XCTAssertTrue(BrazilSearchScope.accepts(countryCode: "", coordinate: manaus))
        XCTAssertFalse(BrazilSearchScope.accepts(countryCode: nil, coordinate: buenosAires))
    }

    func testBrazilRegionCoversNationalExtremes() {
        let region = BrazilSearchScope.region
        let extremes = [
            Coordinate(latitude: 4.2150, longitude: -60.0000),
            Coordinate(latitude: -33.7000, longitude: -53.4000),
            Coordinate(latitude: -9.9700, longitude: -67.8000),
            Coordinate(latitude: -8.0500, longitude: -34.9000)
        ]
        for coordinate in extremes {
            XCTAssertTrue(BrazilSearchScope.contains(coordinate))
            XCTAssertLessThanOrEqual(
                abs(coordinate.latitude - region.center.latitude),
                region.span.latitudeDelta / 2
            )
            XCTAssertLessThanOrEqual(
                abs(coordinate.longitude - region.center.longitude),
                region.span.longitudeDelta / 2
            )
        }
    }

    func testSearchRegionStaysLocalInsideBrazilAndNationalOutside() {
        let saoPaulo = Coordinate(latitude: -23.5614, longitude: -46.6559)
        let local = BrazilSearchScope.searchRegion(near: saoPaulo)
        XCTAssertEqual(local.center.latitude, saoPaulo.latitude, accuracy: 0.0001)
        XCTAssertLessThan(local.span.latitudeDelta, 2)

        let lisbon = Coordinate(latitude: 38.7223, longitude: -9.1393)
        let national = BrazilSearchScope.searchRegion(near: lisbon)
        XCTAssertEqual(national.center.latitude, BrazilSearchScope.region.center.latitude, accuracy: 0.0001)
        XCTAssertEqual(national.center.longitude, BrazilSearchScope.region.center.longitude, accuracy: 0.0001)

        let noLocation = BrazilSearchScope.searchRegion(near: nil)
        XCTAssertEqual(noLocation.span.latitudeDelta, BrazilSearchScope.region.span.latitudeDelta, accuracy: 0.0001)
    }

    func testClassifiedKeepsNoResultsDistinctFromNetwork() {
        XCTAssertEqual(VoyaError.classified(MKError(.placemarkNotFound)), .noResults)
        XCTAssertEqual(VoyaError.classified(MKError(.serverFailure)), .network)
        XCTAssertEqual(VoyaError.classified(MKError(.loadingThrottled)), .network)
        XCTAssertEqual(VoyaError.classified(URLError(.timedOut)), .network)
        XCTAssertEqual(VoyaError.classified(VoyaError.noResults), .noResults)
        XCTAssertEqual(VoyaError.classified(VoyaError.network), .network)
        XCTAssertEqual(VoyaError.classified(NSError(domain: "x", code: 1)), .unknown)
    }
}
