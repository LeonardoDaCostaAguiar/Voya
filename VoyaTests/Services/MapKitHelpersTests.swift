import XCTest
import MapKit
@testable import Voya

final class MapKitHelpersTests: XCTestCase {
    func testPolylineCoordinatesRoundTrip() {
        let original = [
            CLLocationCoordinate2D(latitude: -23.5614, longitude: -46.6559),
            CLLocationCoordinate2D(latitude: -23.5874, longitude: -46.6576),
            CLLocationCoordinate2D(latitude: -23.6261, longitude: -46.6564)
        ]
        let polyline = MKPolyline(coordinates: original, count: original.count)
        let decoded = polyline.coordinates
        XCTAssertEqual(decoded.count, 3)
        for (a, b) in zip(original, decoded) {
            XCTAssertEqual(a.latitude, b.latitude, accuracy: 0.000001)
            XCTAssertEqual(a.longitude, b.longitude, accuracy: 0.000001)
        }
    }

    func testEmptyPolylineHasNoCoordinates() {
        XCTAssertTrue(MKPolyline().coordinates.isEmpty)
    }

    func testCoordinateConversionRoundTrip() {
        let coordinate = Coordinate(latitude: -23.5, longitude: -46.6)
        XCTAssertEqual(Coordinate(coordinate.clCoordinate), coordinate)
    }

    func testAddressFormatterFullAddress() {
        XCTAssertEqual(
            AddressFormatter.string(street: "Av. Paulista", number: "1000", district: "Bela Vista", city: "São Paulo"),
            "Av. Paulista, 1000 - Bela Vista, São Paulo"
        )
    }

    func testAddressFormatterWithoutNumber() {
        XCTAssertEqual(
            AddressFormatter.string(street: "Av. Paulista", number: nil, district: nil, city: "São Paulo"),
            "Av. Paulista - São Paulo"
        )
    }

    func testAddressFormatterSkipsDuplicatesAndBlanks() {
        XCTAssertEqual(
            AddressFormatter.string(street: "  Rua A ", number: " ", district: "São Paulo", city: "São Paulo"),
            "Rua A - São Paulo"
        )
        XCTAssertEqual(AddressFormatter.string(street: nil, number: nil, district: nil, city: nil), "")
        XCTAssertEqual(AddressFormatter.string(street: nil, number: "10", district: nil, city: "Campinas"), "Campinas")
    }

    func testMapErrorMapping() {
        XCTAssertEqual(VoyaError.from(mapError: MKError(.directionsNotFound)), .noRoute)
        XCTAssertEqual(VoyaError.from(mapError: MKError(.placemarkNotFound)), .noResults)
        XCTAssertEqual(VoyaError.from(mapError: MKError(.serverFailure)), .network)
        XCTAssertEqual(VoyaError.from(mapError: MKError(.loadingThrottled)), .network)
        XCTAssertEqual(VoyaError.from(mapError: MKError(.unknown)), .unknown)
        XCTAssertEqual(VoyaError.message(for: MKError(.directionsNotFound)), .errorNoRoute)
    }

    func testFramingReturnsNilWithoutTargets() {
        XCTAssertNil(MapFraming.frame(for: [], topInset: 0.2, bottomInset: 0.4))
    }

    func testFramingSinglePointUsesMinimumDelta() throws {
        let point = Coordinate(latitude: -23.56, longitude: -46.65)
        let frame = try XCTUnwrap(MapFraming.frame(for: [point], topInset: 0.2, bottomInset: 0.4))
        XCTAssertGreaterThanOrEqual(frame.latitudeDelta, MapFraming.minimumDelta)
        XCTAssertEqual(frame.longitudeDelta, MapFraming.minimumDelta, accuracy: 0.000001)
        XCTAssertEqual(frame.center.longitude, point.longitude, accuracy: 0.000001)
    }

    func testFramingContainsAllTargetsInsideVisibleArea() throws {
        let a = Coordinate(latitude: -23.50, longitude: -46.70)
        let b = Coordinate(latitude: -23.60, longitude: -46.60)
        let frame = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: 0.28, bottomInset: 0.4))
        let top = frame.center.latitude + frame.latitudeDelta / 2
        let bottom = frame.center.latitude - frame.latitudeDelta / 2
        XCTAssertGreaterThan(top, a.latitude)
        XCTAssertLessThan(bottom, b.latitude)
        let visibleTop = top - 0.28 * frame.latitudeDelta
        let visibleBottom = bottom + 0.4 * frame.latitudeDelta
        XCTAssertGreaterThanOrEqual(visibleTop, a.latitude)
        XCTAssertLessThanOrEqual(visibleBottom, b.latitude)
        XCTAssertGreaterThan(frame.longitudeDelta, 0.1)
    }

    func testFramingShiftsCenterTowardLargerBottomInset() throws {
        let a = Coordinate(latitude: -23.50, longitude: -46.70)
        let b = Coordinate(latitude: -23.60, longitude: -46.60)
        let balanced = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: 0.3, bottomInset: 0.3))
        let heavyBottom = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: 0.1, bottomInset: 0.5))
        XCTAssertEqual(balanced.center.latitude, -23.55, accuracy: 0.000001)
        XCTAssertLessThan(heavyBottom.center.latitude, -23.55)
    }

    func testFrameRegionMatchesValues() throws {
        let frame = try XCTUnwrap(MapFraming.frame(for: [Coordinate(latitude: -23.5, longitude: -46.6)], topInset: 0.2, bottomInset: 0.4))
        XCTAssertEqual(frame.region.span.latitudeDelta, frame.latitudeDelta, accuracy: 0.000001)
        XCTAssertEqual(frame.region.center.longitude, frame.center.longitude, accuracy: 0.000001)
    }

    func testInsetsFallBackToDefaultsWhenNothingIsMeasured() {
        let fractions = MapInsets().fractions(forHeight: 800)
        XCTAssertEqual(fractions.top, MapInsets.fallbackTop)
        XCTAssertEqual(fractions.bottom, MapInsets.fallbackBottom)
        let unknownHeight = MapInsets(top: 100, bottom: 300).fractions(forHeight: 0)
        XCTAssertEqual(unknownHeight.bottom, MapInsets.fallbackBottom)
    }

    func testInsetsConvertPanelHeightIntoFractions() {
        let fractions = MapInsets(top: 100, bottom: 300).fractions(forHeight: 800)
        XCTAssertEqual(fractions.top, (100 + MapInsets.margin) / 800, accuracy: 0.0001)
        XCTAssertEqual(fractions.bottom, (300 + MapInsets.margin) / 800, accuracy: 0.0001)
    }

    func testTallerPanelPushesRouteFurtherUp() throws {
        let a = Coordinate(latitude: -23.50, longitude: -46.70)
        let b = Coordinate(latitude: -23.60, longitude: -46.60)
        let short = MapInsets(top: 120, bottom: 200).fractions(forHeight: 800)
        let tall = MapInsets(top: 120, bottom: 420).fractions(forHeight: 800)
        let shortFrame = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: short.top, bottomInset: short.bottom))
        let tallFrame = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: tall.top, bottomInset: tall.bottom))
        XCTAssertLessThan(tallFrame.center.latitude, shortFrame.center.latitude)
        XCTAssertGreaterThan(tallFrame.latitudeDelta, shortFrame.latitudeDelta)
    }

    func testInsetsNeverLeaveLessThanTwentyPercentVisible() {
        let fractions = MapInsets(top: 500, bottom: 700).fractions(forHeight: 800)
        XCTAssertLessThanOrEqual(fractions.top + fractions.bottom, 0.8 + 0.000001)
    }

    func testCarPinIsAtLeastThirtyPercentLargerThanBefore() {
        XCTAssertGreaterThanOrEqual(CarPinScale.minimumLength, 26 * 1.3)
        XCTAssertGreaterThanOrEqual(CarPinScale.maximumLength, 64 * 1.3)
        XCTAssertGreaterThanOrEqual(CarPinScale.referenceLength, 48 * 1.3)
    }

    func testCarPinScaleStaysWithinBounds() {
        for delta in [0.0001, 0.001, 0.004, 0.02, 0.1, 1.0] {
            let length = CarPinScale.length(forLatitudeDelta: delta)
            XCTAssertGreaterThanOrEqual(length, CarPinScale.minimumLength)
            XCTAssertLessThanOrEqual(length, CarPinScale.maximumLength)
        }
        XCTAssertEqual(CarPinScale.length(forLatitudeDelta: 0), CarPinScale.maximumLength)
    }

    func testCarPinGrowsWhenZoomingIn() {
        XCTAssertGreaterThan(CarPinScale.length(forLatitudeDelta: 0.002), CarPinScale.length(forLatitudeDelta: 0.008))
        XCTAssertEqual(CarPinScale.length(forLatitudeDelta: CarPinScale.referenceDelta), CarPinScale.referenceLength, accuracy: 0.001)
    }

    func testMapShowsOnlyImportantPlaces() {
        let categories = MapAppearance.importantCategories
        for expected in [MKPointOfInterestCategory.museum, .library, .university, .hospital, .nationalPark, .police, .fireStation, .postOffice] {
            XCTAssertTrue(categories.contains(expected))
        }
        for excluded in [MKPointOfInterestCategory.restaurant, .cafe, .store, .bakery, .nightlife, .hotel, .bank, .gasStation, .brewery, .winery, .fitnessCenter, .foodMarket, .pharmacy] {
            XCTAssertFalse(categories.contains(excluded))
        }
    }

    func testTopDownCarSpriteAspectMatchesAssetDimensions() {
        XCTAssertEqual(TopDownCarView.spriteAspect, 380.0 / 860.0, accuracy: 0.001)
    }
}
