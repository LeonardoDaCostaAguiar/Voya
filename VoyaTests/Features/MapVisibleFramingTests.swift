import XCTest
@testable import Voya

final class MapVisibleFramingTests: XCTestCase {
    private let screenSize = CGSize(width: 390, height: 844)
    private let rescueInsets = MapInsets(top: 59, bottom: 534)

    func testVisibleRectExcludesPanelAndTop() {
        let rect = MapPlaceholderView.visibleRect(for: screenSize, insets: rescueInsets)
        XCTAssertEqual(rect.minY, (59 + 14) / 844 * 844, accuracy: 1)
        XCTAssertEqual(rect.maxY, 844 - (534 + 14), accuracy: 1)
        XCTAssertLessThan(rect.maxY, 844 - 534)
        XCTAssertEqual(rect.minX, 0)
        XCTAssertEqual(rect.width, 390)
    }

    func testVisibleRectUsesFallbackWhenInsetsUnmeasured() {
        let rect = MapPlaceholderView.visibleRect(for: screenSize, insets: MapInsets())
        XCTAssertEqual(rect.minY, 0.28 * 844, accuracy: 0.001)
        XCTAssertEqual(rect.height, 0.32 * 844, accuracy: 0.001)
    }

    func testProjectedRouteStaysInsideVisibleRect() {
        let rect = MapPlaceholderView.visibleRect(for: screenSize, insets: rescueInsets)
        let north = Coordinate(latitude: -23.50, longitude: -46.63)
        let south = Coordinate(latitude: -23.60, longitude: -46.63)
        let points = [north, south]
        let northPoint = MapPlaceholderView.projectedPoint(for: north, fitting: points, in: rect)
        let southPoint = MapPlaceholderView.projectedPoint(for: south, fitting: points, in: rect)
        XCTAssertEqual(northPoint.y, rect.minY + 28, accuracy: 0.5)
        XCTAssertEqual(southPoint.y, rect.maxY - 28, accuracy: 0.5)
        XCTAssertLessThan(southPoint.y, 844 - 534 - 1)
        XCTAssertGreaterThanOrEqual(northPoint.x, rect.minX)
        XCTAssertLessThanOrEqual(northPoint.x, rect.maxX)
    }

    func testProjectedMidpointLandsAtVisibleRectCenter() {
        let rect = MapPlaceholderView.visibleRect(for: screenSize, insets: rescueInsets)
        let north = Coordinate(latitude: -23.50, longitude: -46.60)
        let south = Coordinate(latitude: -23.60, longitude: -46.70)
        let middle = Coordinate(latitude: -23.55, longitude: -46.65)
        let point = MapPlaceholderView.projectedPoint(for: middle, fitting: [north, south], in: rect)
        XCTAssertEqual(point.x, rect.midX, accuracy: 1)
        XCTAssertEqual(point.y, rect.midY, accuracy: 1)
    }

    func testPlaceholderRescueLabelIsSupportCar() {
        let stopped = Vehicle(code: "VYA-1", model: "Comfort", coordinate: Coordinate(latitude: -23.60, longitude: -46.63), bearing: 0)
        let support = Vehicle(code: "SUP-1", model: "Suporte", coordinate: Coordinate(latitude: -23.50, longitude: -46.63), bearing: 0)
        let state = MapState(
            user: nil,
            vehicle: stopped,
            route: [stopped.coordinate, support.coordinate],
            approachRoute: [support.coordinate, stopped.coordinate],
            chase: nil,
            origin: stopped.coordinate,
            destination: nil,
            cameraTargets: [support.coordinate, stopped.coordinate],
            cameraToken: 1,
            rescueVehicle: support
        )
        let view = MapPlaceholderView(state: state, insets: rescueInsets)
        XCTAssertTrue(view.accessibilityState.contains(L10n.emergencySupportCar.localized))
        XCTAssertFalse(view.accessibilityState.contains(L10n.rideCarOnTheWay.localized))
    }

    func testPlaceholderApproachLabelIsCarOnTheWay() {
        let car = Vehicle(code: "VYA-2", model: "Comfort", coordinate: Coordinate(latitude: -23.50, longitude: -46.63), bearing: 0)
        let state = MapState(
            user: Coordinate(latitude: -23.60, longitude: -46.63),
            vehicle: car,
            route: [],
            approachRoute: [car.coordinate],
            chase: nil,
            origin: nil,
            destination: nil,
            cameraTargets: [car.coordinate],
            cameraToken: 1,
            rescueVehicle: nil
        )
        let view = MapPlaceholderView(state: state, insets: rescueInsets)
        XCTAssertTrue(view.accessibilityState.contains(L10n.rideCarOnTheWay.localized))
        XCTAssertFalse(view.accessibilityState.contains(L10n.emergencySupportCar.localized))
    }

    func testStoppedCarPinHasNoTitleDuringRescue() {
        let stopped = Vehicle(code: "VYA-1", model: "Comfort", coordinate: Coordinate(latitude: -23.55, longitude: -46.63), bearing: 0)
        let support = Vehicle(code: "VYA-9", model: "Comfort", coordinate: Coordinate(latitude: -23.54, longitude: -46.63), bearing: 0)
        let state = MapState(
            user: nil,
            vehicle: stopped,
            route: [stopped.coordinate, support.coordinate],
            approachRoute: [support.coordinate, stopped.coordinate],
            chase: nil,
            origin: stopped.coordinate,
            destination: nil,
            cameraTargets: [support.coordinate, stopped.coordinate],
            cameraToken: 1,
            rescueVehicle: support
        )
        let view = AppleMapView(state: state, insets: rescueInsets)
        XCTAssertTrue(view.vehicleAnnotationTitle.isEmpty)
    }

    func testApproachingCarPinHasNoVisibleTitle() {
        let car = Vehicle(code: "VYA-2", model: "Comfort", coordinate: Coordinate(latitude: -23.50, longitude: -46.63), bearing: 0)
        let state = MapState(
            user: Coordinate(latitude: -23.60, longitude: -46.63),
            vehicle: car,
            route: [],
            approachRoute: [car.coordinate],
            chase: nil,
            origin: nil,
            destination: nil,
            cameraTargets: [car.coordinate],
            cameraToken: 1,
            rescueVehicle: nil
        )
        let view = AppleMapView(state: state, insets: rescueInsets)
        XCTAssertTrue(view.vehicleAnnotationTitle.isEmpty)
    }
}
