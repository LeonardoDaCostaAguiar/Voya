import XCTest
@testable import Voya

final class CoordinateTests: XCTestCase {
    func testDistanceOfOneDegreeOfLatitude() {
        let a = Coordinate(latitude: 0, longitude: 0)
        let b = Coordinate(latitude: 1, longitude: 0)
        XCTAssertEqual(a.distance(to: b), 111_195, accuracy: 100)
    }

    func testDistanceToSelfIsZero() {
        let a = Coordinate(latitude: -23.5, longitude: -46.6)
        XCTAssertEqual(a.distance(to: a), 0, accuracy: 0.001)
    }

    func testBearingCardinalDirections() {
        let origin = Coordinate(latitude: 0, longitude: 0)
        XCTAssertEqual(origin.bearing(to: Coordinate(latitude: 1, longitude: 0)), 0, accuracy: 0.01)
        XCTAssertEqual(origin.bearing(to: Coordinate(latitude: 0, longitude: 1)), 90, accuracy: 0.01)
        XCTAssertEqual(origin.bearing(to: Coordinate(latitude: -1, longitude: 0)), 180, accuracy: 0.01)
        XCTAssertEqual(origin.bearing(to: Coordinate(latitude: 0, longitude: -1)), 270, accuracy: 0.01)
    }

    func testOffsetRoundTrip() {
        let origin = Coordinate(latitude: -23.5614, longitude: -46.6559)
        for bearing in stride(from: 0.0, to: 360.0, by: 45.0) {
            let moved = origin.offset(distanceMeters: 1500, bearingDegrees: bearing)
            XCTAssertEqual(origin.distance(to: moved), 1500, accuracy: 1)
        }
    }

    func testQueryValueUsesDotSeparator() {
        let value = Coordinate(latitude: -23.5614, longitude: -46.6559).queryValue
        XCTAssertEqual(value, "-23.561400,-46.655900")
    }

    func testPlaceSuggestionFullText() {
        XCTAssertEqual(PlaceSuggestion(id: "1", primaryText: "A", secondaryText: "B").fullText, "A, B")
        XCTAssertEqual(PlaceSuggestion(id: "1", primaryText: "A", secondaryText: "").fullText, "A")
    }
}
