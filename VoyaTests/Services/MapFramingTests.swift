import XCTest
@testable import Voya

final class MapFramingTests: XCTestCase {
    func testFrameMatchesViewAspectSoMapKitDoesNotExpandLatitude() throws {
        let a = Coordinate(latitude: -23.50, longitude: -46.70)
        let b = Coordinate(latitude: -23.60, longitude: -46.60)
        let frame = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: 0.28, bottomInset: 0.4))
        let cosine = cos(-23.55 * Double.pi / 180)
        let projectedAspect = frame.longitudeDelta * cosine / frame.latitudeDelta
        XCTAssertEqual(projectedAspect, MapFraming.defaultAspectRatio, accuracy: 0.000001)
        let visible = 1 - 0.28 - 0.4
        XCTAssertEqual(frame.latitudeDelta, 0.1 * 1.25 / visible, accuracy: 0.000001)
    }

    func testFramingSpanRatioIsIndependentOfInsets() throws {
        let a = Coordinate(latitude: -23.50, longitude: -46.70)
        let b = Coordinate(latitude: -23.60, longitude: -46.60)
        let light = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: 0.1, bottomInset: 0.1))
        let heavy = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: 0.28, bottomInset: 0.4))
        let cosine = cos(-23.55 * Double.pi / 180)
        let expectedRatio = MapFraming.defaultAspectRatio / cosine
        XCTAssertEqual(light.longitudeDelta / light.latitudeDelta, expectedRatio, accuracy: 0.000001)
        XCTAssertEqual(heavy.longitudeDelta / heavy.latitudeDelta, expectedRatio, accuracy: 0.000001)
    }

    func testEastWestRouteStaysInsideVisibleWidth() throws {
        let a = Coordinate(latitude: -23.55, longitude: -46.70)
        let b = Coordinate(latitude: -23.55, longitude: -46.60)
        let frame = try XCTUnwrap(MapFraming.frame(for: [a, b], topInset: 0.28, bottomInset: 0.4))
        XCTAssertEqual(frame.longitudeDelta, 0.1 * 1.35, accuracy: 0.000001)
        let left = frame.center.longitude - frame.longitudeDelta / 2
        let right = frame.center.longitude + frame.longitudeDelta / 2
        XCTAssertLessThan(left, a.longitude)
        XCTAssertGreaterThan(right, b.longitude)
    }

    func testRouteEndsStayInsideVisibleBandAbovePanel() throws {
        let origin = Coordinate(latitude: -22.90, longitude: -47.06)
        let destination = Coordinate(latitude: -22.92, longitude: -47.04)
        let car = Coordinate(latitude: -22.915, longitude: -47.075)
        let topInset = 0.086
        let bottomInset = 0.61
        let frame = try XCTUnwrap(
            MapFraming.frame(for: [origin, destination, car], topInset: topInset, bottomInset: bottomInset)
        )
        for target in [origin, destination, car] {
            let fractionFromTop = 0.5 - (target.latitude - frame.center.latitude) / frame.latitudeDelta
            XCTAssertGreaterThanOrEqual(fractionFromTop, topInset)
            XCTAssertLessThanOrEqual(fractionFromTop, 1 - bottomInset)
            let fractionFromLeft = 0.5 + (target.longitude - frame.center.longitude) / frame.longitudeDelta
            XCTAssertGreaterThan(fractionFromLeft, 0)
            XCTAssertLessThan(fractionFromLeft, 1)
        }
    }

    func testWideRouteDoesNotSinkBehindPanel() throws {
        let west = Coordinate(latitude: -22.90, longitude: -47.10)
        let east = Coordinate(latitude: -22.905, longitude: -47.02)
        let topInset = 0.086
        let bottomInset = 0.61
        let frame = try XCTUnwrap(
            MapFraming.frame(for: [west, east], topInset: topInset, bottomInset: bottomInset)
        )
        for target in [west, east] {
            let fractionFromTop = 0.5 - (target.latitude - frame.center.latitude) / frame.latitudeDelta
            XCTAssertGreaterThanOrEqual(fractionFromTop, topInset)
            XCTAssertLessThanOrEqual(fractionFromTop, 1 - bottomInset)
        }
    }

    func testRegressionChaseCameraBacksOffAsPanelGrows() {
        let height = 852.0
        let shortPanel = ChaseFraming.behindMeters(bottomInset: 0.3 * height, height: height)
        let screenshotPanel = ChaseFraming.behindMeters(bottomInset: 0.555 * height, height: height)
        let tallPanel = ChaseFraming.behindMeters(bottomInset: 0.7 * height, height: height)
        XCTAssertEqual(shortPanel, ChaseFraming.baseBehindMeters, accuracy: 0.001)
        XCTAssertGreaterThan(screenshotPanel, 240)
        XCTAssertGreaterThan(tallPanel, screenshotPanel)
        XCTAssertLessThanOrEqual(tallPanel, ChaseFraming.maximumBehindMeters)
    }

    func testChaseCameraBehindMetersIsBoundedForExtremePanels() {
        XCTAssertEqual(ChaseFraming.behindMeters(bottomInset: 0, height: 852), ChaseFraming.baseBehindMeters, accuracy: 0.001)
        XCTAssertEqual(ChaseFraming.behindMeters(bottomInset: 500, height: 0), ChaseFraming.baseBehindMeters, accuracy: 0.001)
        XCTAssertLessThanOrEqual(ChaseFraming.behindMeters(bottomInset: 852, height: 852), ChaseFraming.maximumBehindMeters)
        for fraction in stride(from: 0.2, through: 0.85, by: 0.05) {
            let behind = ChaseFraming.behindMeters(bottomInset: fraction * 852, height: 852)
            XCTAssertGreaterThanOrEqual(behind, ChaseFraming.baseBehindMeters)
            XCTAssertLessThanOrEqual(behind, ChaseFraming.maximumBehindMeters)
        }
    }

    func testCarPinScaleIsFivePercentLarger() {
        XCTAssertEqual(CarPinScale.minimumLength, 36 * 1.05, accuracy: 0.000001)
        XCTAssertEqual(CarPinScale.maximumLength, 88 * 1.05, accuracy: 0.000001)
        XCTAssertEqual(CarPinScale.referenceLength, 66 * 1.05, accuracy: 0.000001)
        XCTAssertEqual(Double(TopDownCarView.chaseLength), 28 * 1.05, accuracy: 0.000001)
    }
}
