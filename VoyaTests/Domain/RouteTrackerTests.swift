import XCTest
@testable import Voya

final class RouteTrackerTests: XCTestCase {
    private let start = Coordinate(latitude: 0, longitude: 0)
    private let end = Coordinate(latitude: 0, longitude: 0.02)

    func testTotalDistance() {
        let sut = RouteTracker(points: [start, end])
        XCTAssertEqual(sut.totalDistance, start.distance(to: end), accuracy: 0.001)
    }

    func testAdvanceMovesPosition() {
        var sut = RouteTracker(points: [start, end])
        sut.advance(by: sut.totalDistance / 2)
        XCTAssertEqual(sut.position.longitude, 0.01, accuracy: 0.0001)
        XCTAssertEqual(sut.bearing, 90, accuracy: 0.01)
        XCTAssertFalse(sut.isFinished)
        XCTAssertEqual(sut.progress, 0.5, accuracy: 0.001)
    }

    func testAdvanceClampsAtEnd() {
        var sut = RouteTracker(points: [start, end])
        sut.advance(by: 1_000_000)
        XCTAssertTrue(sut.isFinished)
        XCTAssertEqual(sut.remaining, 0)
        XCTAssertEqual(sut.position, end)
    }

    func testNegativeAdvanceIsIgnored() {
        var sut = RouteTracker(points: [start, end])
        sut.advance(by: -50)
        XCTAssertEqual(sut.traveled, 0)
    }

    func testMultiSegmentRoute() {
        let middle = Coordinate(latitude: 0.01, longitude: 0)
        var sut = RouteTracker(points: [start, middle, Coordinate(latitude: 0.01, longitude: 0.01)])
        sut.advance(by: start.distance(to: middle) + 10)
        XCTAssertEqual(sut.bearing, 90, accuracy: 0.5)
        XCTAssertEqual(sut.position.latitude, 0.01, accuracy: 0.0001)
    }

    func testEmptyRouteIsFinished() {
        let sut = RouteTracker(points: [])
        XCTAssertTrue(sut.isFinished)
        XCTAssertEqual(sut.totalDistance, 0)
        XCTAssertEqual(sut.progress, 1)
    }

    func testSinglePointRoute() {
        let sut = RouteTracker(points: [start])
        XCTAssertTrue(sut.isFinished)
        XCTAssertEqual(sut.position, start)
        XCTAssertEqual(sut.bearing, 0)
    }

    func testRemainingPointsStartAtCurrentPosition() throws {
        let middle = Coordinate(latitude: 0.01, longitude: 0)
        let finish = Coordinate(latitude: 0.01, longitude: 0.01)
        var sut = RouteTracker(points: [start, middle, finish])
        XCTAssertEqual(sut.remainingPoints, [start, middle, finish])
        sut.advance(by: start.distance(to: middle) / 2)
        let halfway = sut.remainingPoints
        XCTAssertEqual(halfway.count, 3)
        XCTAssertEqual(try XCTUnwrap(halfway.first).latitude, 0.005, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(halfway.dropFirst().first), middle)
        XCTAssertEqual(try XCTUnwrap(halfway.last), finish)
        sut.advance(by: 1_000_000)
        XCTAssertEqual(sut.remainingPoints.last, finish)
        XCTAssertEqual(sut.remainingPoints.first, finish)
    }

    func testRemainingPointsOfSinglePointRoute() {
        XCTAssertEqual(RouteTracker(points: [start]).remainingPoints, [start])
    }

    func testSegmentBoundaryCrossed() {
        let middle = Coordinate(latitude: 0.01, longitude: 0)
        let finish = Coordinate(latitude: 0.01, longitude: 0.01)
        var sut = RouteTracker(points: [start, middle, finish])
        XCTAssertNil(sut.segmentBoundaryCrossed(from: 0))
        sut.advance(by: start.distance(to: middle) + 10)
        XCTAssertEqual(sut.segmentBoundaryCrossed(from: 0), middle)
        XCTAssertNil(sut.segmentBoundaryCrossed(from: start.distance(to: middle) + 10))
    }

    func testMotionInterpolatorLinear() {
        let from = Coordinate(latitude: 0, longitude: 0)
        let to = Coordinate(latitude: 0, longitude: 0.02)
        let sut = MotionInterpolator(from: from, to: to, control: nil, fromBearing: 90, toBearing: 90, duration: 1)
        let atStart = sut.interpolated(at: 0)
        XCTAssertEqual(atStart.coordinate, from)
        XCTAssertEqual(atStart.bearing, 90, accuracy: 0.001)
        let halfway = sut.interpolated(at: 0.5)
        XCTAssertEqual(halfway.coordinate.longitude, 0.01, accuracy: 0.0001)
        XCTAssertEqual(halfway.coordinate.latitude, 0, accuracy: 0.0001)
        let atEnd = sut.interpolated(at: 1)
        XCTAssertEqual(atEnd.coordinate, to)
        let pastEnd = sut.interpolated(at: 5)
        XCTAssertEqual(pastEnd.coordinate, to)
        let beforeStart = sut.interpolated(at: -1)
        XCTAssertEqual(beforeStart.coordinate, from)
    }

    func testMotionInterpolatorBearingTakesShortestPath() {
        let from = Coordinate(latitude: 0, longitude: 0)
        let to = Coordinate(latitude: 0, longitude: 0.01)
        let sut = MotionInterpolator(from: from, to: to, control: nil, fromBearing: 350, toBearing: 10, duration: 1)
        XCTAssertEqual(sut.interpolated(at: 0.5).bearing, 0, accuracy: 0.001)
        XCTAssertEqual(sut.interpolated(at: 1).bearing, 10, accuracy: 0.001)
        let reverse = MotionInterpolator(from: from, to: to, control: nil, fromBearing: 10, toBearing: 350, duration: 1)
        XCTAssertEqual(reverse.interpolated(at: 0.5).bearing, 0, accuracy: 0.001)
    }

    func testMotionInterpolatorRoundsCorners() {
        let from = Coordinate(latitude: 0, longitude: 0)
        let corner = Coordinate(latitude: 0.01, longitude: 0)
        let to = Coordinate(latitude: 0.01, longitude: 0.01)
        let sut = MotionInterpolator(from: from, to: to, control: corner, fromBearing: 0, toBearing: 90, duration: 1)
        XCTAssertEqual(sut.interpolated(at: 0).bearing, 0, accuracy: 0.5)
        XCTAssertEqual(sut.interpolated(at: 1).bearing, 90, accuracy: 0.5)
        let mid = sut.interpolated(at: 0.5)
        XCTAssertLessThan(mid.coordinate.latitude, 0.01)
        XCTAssertGreaterThan(mid.coordinate.longitude, 0)
        XCTAssertGreaterThan(mid.coordinate.distance(to: corner), 0)
        XCTAssertLessThan(mid.bearing, 90)
        XCTAssertGreaterThan(mid.bearing, 0)
        XCTAssertEqual(sut.interpolated(at: 1).coordinate, to)
    }

    func testMotionInterpolatorAdvancesMonotonically() {
        let from = Coordinate(latitude: 0, longitude: 0)
        let to = Coordinate(latitude: 0, longitude: 0.02)
        let sut = MotionInterpolator(from: from, to: to, control: nil, fromBearing: 90, toBearing: 90, duration: 1)
        var previous = -1.0
        for step in 0...10 {
            let sample = sut.interpolated(at: Double(step) / 10)
            XCTAssertGreaterThanOrEqual(sample.coordinate.longitude, previous)
            previous = sample.coordinate.longitude
        }
    }

    func testRegressionSupportCarInterpolationStaysOnRoute() {
        let corner = Coordinate(latitude: 0.01, longitude: 0)
        let finish = Coordinate(latitude: 0.01, longitude: 0.01)
        var tracker = RouteTracker(points: [start, corner, finish])
        let leg = start.distance(to: corner)
        tracker.advance(by: leg + 200)
        let sut = MotionInterpolator(
            route: tracker,
            fromTraveled: leg - 200,
            toTraveled: leg + 200,
            fromBearing: 0,
            toBearing: 90,
            duration: 1
        )
        for step in 0...20 {
            let sample = sut.interpolated(at: Double(step) / 20)
            let onFirstLeg = abs(sample.coordinate.longitude) < 0.000001 && sample.coordinate.latitude <= 0.01
            let onSecondLeg = abs(sample.coordinate.latitude - 0.01) < 0.000001 && sample.coordinate.longitude >= 0
            XCTAssertTrue(onFirstLeg || onSecondLeg, "sample off route at step \(step): \(sample.coordinate)")
        }
        XCTAssertEqual(sut.interpolated(at: 0.5).coordinate, corner)
        XCTAssertEqual(sut.interpolated(at: 0).coordinate.latitude, 0.01 - 200 / 111_320, accuracy: 0.0005)
        XCTAssertEqual(sut.interpolated(at: 1).coordinate.latitude, 0.01, accuracy: 0.000001)
    }

    func testRegressionSampleAtTraveledMatchesTrackerPosition() {
        let corner = Coordinate(latitude: 0.01, longitude: 0)
        var tracker = RouteTracker(points: [start, corner, Coordinate(latitude: 0.01, longitude: 0.01)])
        tracker.advance(by: 500)
        XCTAssertEqual(tracker.sample(atTraveled: tracker.traveled).coordinate, tracker.position)
        XCTAssertEqual(tracker.sample(atTraveled: 0).coordinate, start)
        XCTAssertEqual(tracker.sample(atTraveled: -10).coordinate, start)
        XCTAssertEqual(tracker.sample(atTraveled: 1_000_000).coordinate, tracker.points.last)
    }
}
